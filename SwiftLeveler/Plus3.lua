-- Swift Leveler: flight paths you still need, shopping (auction house buys for quests and
-- crafting materials), restocking food and drink, a party panel, dungeon runs, settings
-- profiles, quest mob marks, XP on the XP bar, a disenchant button, new spells at your trainer,
-- names in your language read from the game in the background, and bank, auction and mailbox
-- icons on the map.

local ADDON, NS = ...
local GetItemCount, GetItemInfo = NS.API.GetItemCount, NS.API.GetItemInfo
local X = NS.Plus
local GOLD, BLUE, GRAY, GREEN, RED = "|cffffd100", "|cff66ccff", "|cff8899aa", "|cff33ff66", "|cffff6655"
local floor, max, min = math.floor, math.max, math.min
local function msg(t) if NS.Core and NS.Core.msg then NS.Core.msg(t) end end
local function now() return (GetServerTime and GetServerTime()) or time() end

---------------------------------------------------------------------------------------------
-- Flight paths you don't have yet: every flight master of your faction is known from the quest
-- database, so the guide sends you to pick one up when you're near it.
---------------------------------------------------------------------------------------------

local function knownNear(pt)
  for _, n in pairs(SwiftLevelerCharDB.flights or {}) do
    local d = NS.Travel.dist(pt, n)
    if d and d < 90 then return true end
  end
  return false
end

function X.MissingFlights(pos, range)
  local E, P = NS.Extras, NS.Planner
  local out = {}
  if not E.flightMasters or not pos then return out end
  for _, id in ipairs(E.flightMasters) do
    for _, p in ipairs(P.npcPoints(id)) do
      local d = NS.Travel.dist(pos, p.pt)
      if d and (not range or d <= range) and not knownNear(p.pt) then
        out[#out + 1] = { id = id, pt = p.pt, label = p.label, dist = d }
      end
    end
  end
  table.sort(out, function(a, b) return a.dist < b.dist end)
  return out
end

function X.FlightStep(st)
  if SwiftLevelerDB.getFlightPaths == false or not st.pos or (st.level or 1) < 4 then return nil end
  local list = X.MissingFlights(st.pos, 450)
  local f = list[1]
  if not f then return nil end
  return { kind = "goto", name = "Get the flight path", target = { pt = f.pt, label = f.label or "Flight master" }, dist = f.dist,
    note = (f.label or "The flight master") .. " is close and you don't have this flight path yet. Talk to them once.", place = true, soft = f.dist > 200 }
end

---------------------------------------------------------------------------------------------
-- Names in your language, read from the game in the background: quests around your level, a
-- few a second, so the guide shows them in your language before you meet them.
---------------------------------------------------------------------------------------------

local crawled = false
local function crawlNames()
  if crawled or (GetLocale and (GetLocale() == "enUS" or GetLocale() == "enGB")) then return end
  if not NS.Planner.index then return end
  crawled = true
  local lvl = UnitLevel("player")
  local steps = {}
  for _, e in ipairs(NS.Planner.index) do
    if e.lvl and e.lvl >= lvl - 2 and e.lvl <= lvl + 12 then steps[#steps + 1] = { kind = "pickup", id = e.id } end
  end
  -- X.Want takes the first dozen; feed it in slices.
  local i = 1
  local t = C_Timer.NewTicker and C_Timer.NewTicker(3, function(self)
    local slice = {}
    for k = i, min(#steps, i + 11) do slice[#slice + 1] = steps[k] end
    i = i + 12
    X.Want(slice)
    if i > #steps then self:Cancel() end
  end)
end

---------------------------------------------------------------------------------------------
-- Shopping: quest items you could buy on the auction house instead of farming (Auctionator
-- prices), and the materials for your next profession steps.
---------------------------------------------------------------------------------------------

local function ahPriceById(id)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not api or not api.GetAuctionPriceByItemID then return nil end
  local ok, v = pcall(api.GetAuctionPriceByItemID, "SwiftLeveler", id)
  return ok and type(v) == "number" and v or nil
end

function X.QuestBuys()
  local st = NS.Core.state
  local P = NS.Planner
  local QDB = P.Entities()
  local out = {}
  for qid, e in pairs(st.log or {}) do
    if not e.complete then
      local objs = P.get(QDB, qid, "objectives")
      local items = type(objs) == "table" and objs[3]
      if type(items) == "table" then
        for _, it in pairs(items) do
          local id = type(it) == "table" and it[1]
          if id then
            local price = ahPriceById(id)
            if price then
              out[#out + 1] = { id = id, quest = qid, price = price, name = GetItemInfo(id) or P.get(select(4, P.Entities()), id, "name") or ("Item " .. id) }
            end
          end
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.price < b.price end)
  return out
end

-- Read what the open profession window needs for the recipe the route uses now.
local TRADE_RATE = 1.4 -- crafts per skill point, as recipes turn yellow and green
function X.ReadTradeSkill()
  if not GetNumTradeSkills or not GetTradeSkillLine then return end
  local prof, rank = GetTradeSkillLine()
  local route = prof and NS.ProfRoutes and NS.ProfRoutes[prof]
  if not route or not rank then return end
  local step
  for _, s in ipairs(route) do if rank >= s[1] and rank < s[2] then step = s break end end
  if not step then return end
  for i = 1, GetNumTradeSkills() do
    local name, kind = GetTradeSkillInfo(i)
    if name == step[3] and kind ~= "header" then
      local crafts = math.ceil((step[2] - rank) * TRADE_RATE)
      local mats = {}
      for r = 1, (GetTradeSkillNumReagents(i) or 0) do
        local rname, _, count, have = GetTradeSkillReagentInfo(i, r)
        local link = GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, r)
        local id = link and tonumber(link:match("item:(%d+)"))
        if rname and count then mats[#mats + 1] = { name = rname, id = id, need = count * crafts, have = have or 0 } end
      end
      SwiftLevelerCharDB.shopping = SwiftLevelerCharDB.shopping or {}
      SwiftLevelerCharDB.shopping[prof] = { recipe = step[3], from = rank, to = step[2], crafts = crafts, mats = mats, at = now() }
      return
    end
  end
end

local function makeAuctionatorList(names)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not api or not api.CreateShoppingList then msg("Auctionator isn't installed, so there's no list to make.") return end
  local ok, err = pcall(api.CreateShoppingList, "SwiftLeveler", "Swift Leveler", names)
  if ok then msg("Made the Auctionator shopping list " .. GOLD .. "Swift Leveler|r. Open it at the auction house.")
  else msg("Auctionator didn't take the list: " .. tostring(err)) end
end

function X.ShoppingPage(items)
  local names = {}
  local buys = X.QuestBuys()
  items[#items + 1] = { header = "Quest items you could buy", right = Auctionator and "Auctionator prices" or (GRAY .. "needs Auctionator|r") }
  if not Auctionator then
    items[#items + 1] = { text = GRAY .. "With Auctionator, items your quests need show here with their auction price.|r", small = true }
  elseif #buys == 0 then
    items[#items + 1] = { text = GRAY .. "None of the items your quests need have an auction price. Scan the auction house with Auctionator to fill prices.|r", small = true }
  end
  for _, b in ipairs(buys) do
    names[#names + 1] = b.name
    items[#items + 1] = { text = b.name .. GRAY .. "  for " .. (NS.Planner.QuestName(b.quest) or "a quest") .. "|r", right = X.Money(b.price) .. " each",
      link = { kind = "item", id = b.id } }
  end
  for prof, s in pairs(SwiftLevelerCharDB.shopping or {}) do
    local rank
    for _, p in ipairs(NS.API.GetProfessions()) do if p.name == prof then rank = p.rank end end
    if not rank or rank < s.to then
      items[#items + 1] = { header = prof .. ": " .. s.recipe, right = ("%d-%d  ·  ~%d crafts"):format(s.from, s.to, s.crafts) }
      for _, m in ipairs(s.mats) do
        local have = m.id and GetItemCount(m.id, true) or m.have
        local left = max(0, m.need - have)
        local price = m.id and ahPriceById(m.id)
        if left > 0 then names[#names + 1] = m.name end
        items[#items + 1] = { text = (left == 0 and GREEN or "") .. m.name .. (left == 0 and "|r" or ""),
          right = ("%d / %d"):format(have, m.need) .. (price and left > 0 and ("  ·  " .. X.Money(price * left)) or ""),
          link = m.id and { kind = "item", id = m.id } or nil }
      end
    end
  end
  if not next(SwiftLevelerCharDB.shopping or {}) then
    items[#items + 1] = { header = "Crafting materials" }
    items[#items + 1] = { text = GRAY .. "Open a profession window once and its next materials show here.|r", small = true }
  end
  if #names > 0 then
    items[#items + 1] = { text = GOLD .. "Make an Auctionator shopping list of these|r", onClick = function() makeAuctionatorList(names) end }
  end
end

---------------------------------------------------------------------------------------------
-- Restocking: at a vendor, the best food and drink for your level (and arrows or bullets for
-- hunters) with a button to buy a stack; out in the world, a warning when you're low near an inn.
---------------------------------------------------------------------------------------------

local MANA = { PRIEST = true, MAGE = true, WARLOCK = true, DRUID = true, SHAMAN = true, PALADIN = true, HUNTER = true }

local function itemKind(id)
  local name, _, _, _, minLevel, _, _, _, _, _, _, classID, subclassID = GetItemInfo(id)
  if not name then return nil end
  if classID == 0 and (subclassID == 5 or subclassID == 0) then
    local spell = GetItemSpell and GetItemSpell(id)
    local s = (spell or ""):lower()
    if s:find("drink") then return "drink", minLevel or 0 end
    if s:find("food") or s:find("eat") then return "food", minLevel or 0 end
  end
  if classID == 6 then return "ammo", minLevel or 0, subclassID end
  return nil
end

local function bagCount(kind, lvl)
  local total = 0
  if not C_Container then return 0 end
  for bag = 0, 4 do
    for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and info.itemID then
        local k, req = itemKind(info.itemID)
        if k == kind and (req or 0) <= lvl then total = total + (info.stackCount or 1) end
      end
    end
  end
  return total
end

local restock
local function restockButton()
  if restock then return restock end
  restock = CreateFrame("Frame", "SwiftLevelerRestock", MerchantFrame or UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  restock:SetSize(230, 30)
  if MerchantFrame then restock:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, -60) else restock:SetPoint("CENTER") end
  NS.UI.setBackdrop(restock, { 0.04, 0.06, 0.09, 0.95 }, { 0.2, 0.6, 0.9, 1 })
  restock.title = restock:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  restock.title:SetPoint("TOPLEFT", 8, -6)
  restock.title:SetText("|cff33ccffSwift|r restock")
  restock.buttons = {}
  return restock
end

local function onMerchant()
  if SwiftLevelerDB.restock == false or not GetMerchantNumItems then return end
  local lvl = UnitLevel("player")
  local _, class = UnitClass("player")
  local best = {}
  for i = 1, GetMerchantNumItems() do
    local link = GetMerchantItemLink(i)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then
      local kind, req, sub = itemKind(id)
      if kind and (req or 0) <= lvl and (kind ~= "drink" or MANA[class]) and (kind ~= "ammo" or class == "HUNTER") then
        local _, _, price, quantity = GetMerchantItemInfo(i)
        -- Higher required level is better food; among the same, the cheaper one.
        local cur = best[kind]
        if not cur or req > cur.req or (req == cur.req and (price or 0) < cur.price) then
          best[kind] = { index = i, id = id, req = req, price = price or 0, quantity = quantity or 1, link = link }
        end
      end
    end
  end
  local f = restockButton()
  for _, b in ipairs(f.buttons) do b:Hide() end
  local n = 0
  for _, kind in ipairs({ "drink", "food", "ammo" }) do
    local b = best[kind]
    if b then
      local have = bagCount(kind, lvl)
      local want = kind == "ammo" and 1000 or 20
      if have < want then
        n = n + 1
        local btn = f.buttons[n]
        if not btn then
          btn = NS.UI.FlatButton(f, "", 214)
          btn:SetHeight(22)
          f.buttons[n] = btn
        end
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", 8, -22 - (n - 1) * 24)
        local buy = kind == "ammo" and 200 or min(20, want - have)
        if btn.text then btn.text:SetText(("Buy %d %s  (%d in bags)"):format(buy, (GetItemInfo(b.id)) or kind, have)) end
        btn:SetScript("OnClick", function()
          local per = max(1, b.quantity or 1)
          if per > 1 then
            for _ = 1, math.ceil(buy / per) do BuyMerchantItem(b.index) end
          else
            local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(b.index)) or buy
            local left = buy
            while left > 0 do
              local n2 = min(left, max(1, maxStack))
              BuyMerchantItem(b.index, n2)
              left = left - n2
            end
          end
          C_Timer.After(0.5, onMerchant)
        end)
        btn:Show()
      end
    end
  end
  f:SetHeight(28 + n * 24)
  f:SetShown(n > 0)
end

local lowWarned = 0
function X.CheckSupplies()
  if SwiftLevelerDB.restock == false or GetTime() - lowWarned < 600 then return end
  local _, class = UnitClass("player")
  local lvl = UnitLevel("player")
  local low = {}
  if MANA[class] and bagCount("drink", lvl) < 5 then low[#low + 1] = "drink" end
  if bagCount("food", lvl) < 5 then low[#low + 1] = "food" end
  if #low == 0 then return end
  local st = NS.Core.state
  local inn, d = NS.Extras.NearestOf(NS.Extras.inns, st.pos)
  if inn and d and d < 250 then
    lowWarned = GetTime()
    msg(("You're low on %s. %s is %d yd away and sells it."):format(table.concat(low, " and "), inn.label or "The innkeeper", d))
  end
end

---------------------------------------------------------------------------------------------
-- Party panel: each party member using Swift Leveler, their level, what they're doing, and how
-- many quests you share.
---------------------------------------------------------------------------------------------

local PPREFIX = "SWIFTLVLP"
local party = {}
local panel

local function sendInfo()
  if not IsInGroup or not IsInGroup() or SwiftLevelerDB.partySync == false then return end
  local st = NS.Core.state
  local ids = {}
  for id in pairs(st.log or {}) do ids[#ids + 1] = id if #ids >= 30 then break end end
  local cur = NS.Core.current
  local text = ("i|%d|%s|%s|%s"):format(UnitLevel("player"), cur and cur.kind or "", cur and cur.id or "", table.concat(ids, ","))
  if #text > 250 then text = text:sub(1, 250):gsub(",%d*$", "") end
  pcall(C_ChatInfo.SendAddonMessage, PPREFIX, text, IsInRaid() and "RAID" or "PARTY")
end

-- Groupmates with Swift Leveler: [name] = { level, kind, id, quests = {...}, time }
function X.PartyInfo()
  local out = {}
  for name, p in pairs(party) do
    if GetTime() - p.time < 300 and UnitInParty and (UnitInParty(name) or (UnitInRaid and UnitInRaid(name))) then out[name] = p end
  end
  return out
end

function X.UpdatePartyPanel()
  if SwiftLevelerDB.partyPanel == false or not IsInGroup or not IsInGroup() or not next(party) or (NS.Cards and NS.Cards.On()) then
    if panel then panel:Hide() end
    return
  end
  if not panel then
    panel = CreateFrame("Frame", "SwiftLevelerPartyPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    panel:SetSize(260, 40)
    local pos = SwiftLevelerDB.partyPos
    if pos then panel:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else panel:SetPoint("LEFT", UIParent, "LEFT", 20, 120) end
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) if not SwiftLevelerDB.locked then self:StartMoving() end end)
    panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() local a, _, b, x, y = self:GetPoint() SwiftLevelerDB.partyPos = { a, b, x, y } end)
    NS.KeepOnScreen(panel, function()
      SwiftLevelerDB.partyPos = nil
      panel:ClearAllPoints()
      panel:SetPoint("LEFT", UIParent, "LEFT", 20, 120)
    end)
    NS.UI.setBackdrop(panel, { 0.03, 0.04, 0.06, 0.7 }, { 0.16, 0.2, 0.28, 0.8 })
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.title:SetPoint("TOPLEFT", 8, -6)
    panel.title:SetText("|cff33ccffSwift|r Party")
    panel.lines = {}
  end
  local st = NS.Core.state
  local n = 0
  for name, p in pairs(party) do
    if GetTime() - p.time < 300 then
      n = n + 1
      local fs = panel.lines[n]
      if not fs then
        fs = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", 8, -24 - (n - 1) * 30)
        fs:SetPoint("RIGHT", -8, 0)
        fs:SetJustifyH("LEFT")
        panel.lines[n] = fs
      end
      local shared = 0
      for _, id in ipairs(p.quests or {}) do if st.log and st.log[id] then shared = shared + 1 end end
      local doing = p.id and (NS.Planner.QuestName(p.id) or ("quest " .. p.id)) or "between steps"
      local verb = ({ pickup = "Picking up", turnin = "Turning in", ["do"] = "Doing" })[p.kind or ""] or "On"
      fs:SetText(("%s  %s%d|r  ·  %d shared\n%s%s: %s|r"):format(name, GRAY, p.level or 0, shared, GRAY, verb, doing))
      fs:Show()
    end
  end
  for i = n + 1, #panel.lines do panel.lines[i]:Hide() end
  panel:SetHeight(28 + n * 30)
  panel:SetShown(n > 0)
end

local function onPartyMessage(text, sender)
  local name = sender and sender:match("^[^-]+") or sender
  if not name or name == UnitName("player") then return end
  local lvl, kind, id, list = text:match("^i|(%d+)|(%a*)|(%d*)|(.*)$")
  if not lvl then return end
  local quests = {}
  for q in (list or ""):gmatch("%d+") do quests[#quests + 1] = tonumber(q) end
  party[name] = { level = tonumber(lvl), kind = kind ~= "" and kind or nil, id = tonumber(id), quests = quests, time = GetTime() }
  X.UpdatePartyPanel()
  -- Follow the group leader: do the quest the leader is on, when you have it too.
  local qid = tonumber(id)
  if SwiftLevelerDB.partyFollow and qid and UnitIsGroupLeader and UnitIsGroupLeader(name) then
    local st = NS.Core.state
    local cur = NS.Core.current
    if st and st.log and st.log[qid] and not (cur and cur.id == qid) then
      NS.Core.Focus(qid)
      NS.Core.msg(("Following %s: %s."):format(name, NS.Planner.QuestName(qid) or ("quest " .. qid)))
    end
  end
  if NS.Cards and NS.Cards.Refresh then NS.Cards.Refresh() end
end

---------------------------------------------------------------------------------------------
-- Dungeon runs: time and XP for every run, on the Stats page.
---------------------------------------------------------------------------------------------

local run
local function runCheck()
  local inInstance, kind = IsInInstance()
  if inInstance and kind == "party" then
    if not run then
      local name = GetInstanceInfo and GetInstanceInfo() or "?"
      run = { name = name, start = GetTime(), xp = UnitXP("player"), xpMax = UnitXPMax("player"), level = UnitLevel("player"), at = now() }
    end
  elseif run then
    local secs = GetTime() - run.start
    local xp = (UnitLevel("player") > run.level) and (run.xpMax - run.xp + UnitXP("player")) or (UnitXP("player") - run.xp)
    if secs > 120 then
      SwiftLevelerDB.runs = SwiftLevelerDB.runs or {}
      table.insert(SwiftLevelerDB.runs, 1, { name = run.name, secs = floor(secs), xp = max(0, xp), level = run.level, at = run.at })
      while #SwiftLevelerDB.runs > 40 do table.remove(SwiftLevelerDB.runs) end
      msg(("%s run: %d min, %s XP (%.1fk XP/hr)."):format(run.name, secs / 60, xp, xp / secs * 3.6))
    end
    run = nil
  end
end

local function runsInto(items)
  local runs = SwiftLevelerDB.runs or {}
  items[#items + 1] = { header = "Dungeon runs", right = #runs .. "" }
  if #runs == 0 then items[#items + 1] = { text = GRAY .. "Runs show here after you finish one.|r", small = true } return end
  for i, r in ipairs(runs) do
    if i > 15 then break end
    items[#items + 1] = { text = ("%s  " .. GRAY .. "(level %d)|r"):format(r.name, r.level or 0),
      right = ("%dm  ·  %.1fk XP  ·  %.1fk/hr"):format(r.secs / 60, r.xp / 1000, r.xp / max(1, r.secs) * 3.6) }
  end
end

---------------------------------------------------------------------------------------------
-- Settings profiles: save your settings under a name and switch between them.
---------------------------------------------------------------------------------------------

local SKIP = { alts = true, transit = true, loc = true, questTimes = true, sharedTimes = true, recLog = true, routes = true,
  paths = true, profiles = true, runs = true, rareSeen = true, rareLoot = true, pawnScales = true, importedGuides = true,
  mapBounds = true, seenNews = true, gameBest = true }

local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end

function X.SaveProfile(name)
  if not name or name == "" then return end
  local p = {}
  for k, v in pairs(SwiftLevelerDB) do if not SKIP[k] and type(v) ~= "function" then p[k] = copy(v) end end
  SwiftLevelerDB.profiles = SwiftLevelerDB.profiles or {}
  SwiftLevelerDB.profiles[name] = p
  msg("Saved your settings as " .. GOLD .. name .. "|r.")
end

function X.LoadProfile(name)
  local p = SwiftLevelerDB.profiles and SwiftLevelerDB.profiles[name]
  if not p then msg("There's no profile called " .. tostring(name) .. ".") return end
  for k, v in pairs(p) do SwiftLevelerDB[k] = copy(v) end
  if NS.UI.ApplySkin then pcall(NS.UI.ApplySkin) end
  if NS.UI.ApplyStyle then pcall(NS.UI.ApplyStyle) end
  NS.Core.Replan(true)
  msg("Loaded the profile " .. GOLD .. name .. "|r.")
end

local function profilesInto(items)
  items[#items + 1] = { header = "Settings profiles" }
  items[#items + 1] = { text = GOLD .. "Save my settings as a profile|r", small = true, onClick = function()
    X.TextDialog("save a profile", "Type a name for these settings, then click Save.", "", function(text)
      local name = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
      if name ~= "" then X.SaveProfile(name) if NS.Hub.IsShown() then NS.Hub.Refresh() end end
    end)
  end }
  for name in pairs(SwiftLevelerDB.profiles or {}) do
    items[#items + 1] = { text = name, right = GRAY .. "click: load  ·  shift-click: delete|r", small = true, onClick = function()
      if IsShiftKeyDown() then SwiftLevelerDB.profiles[name] = nil NS.Hub.Refresh() else X.LoadProfile(name) end
    end }
  end
end

---------------------------------------------------------------------------------------------
-- Raid marks on quest mobs (off by default): your target or mouseover gets a skull when it's
-- an enemy a quest in your log still needs.
---------------------------------------------------------------------------------------------

local function questMob(unit)
  if not NS.Open(UnitExists(unit)) or NS.Open(UnitIsPlayer(unit)) or NS.Open(UnitIsDead(unit)) or not NS.Open(UnitCanAttack("player", unit)) then return false end
  if C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest then
    local ok, yes = pcall(C_QuestLog.UnitIsRelatedToActiveQuest, unit)
    if ok then return yes end
  end
  return NS.Markers and NS.Markers.IsQuestUnit and NS.Markers.IsQuestUnit(unit) or false
end

local function markUnit(unit)
  if SwiftLevelerDB.markQuestMobs ~= true or not SetRaidTarget then return end
  if IsInGroup() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return end
  if GetRaidTargetIndex(unit) then return end
  if questMob(unit) then SetRaidTarget(unit, 8) end
end

---------------------------------------------------------------------------------------------
-- XP from finished quests shown on the XP bar.
---------------------------------------------------------------------------------------------

local xpMark
local function updateXPMark()
  local bar = MainMenuExpBar or (StatusTrackingBarManager and StatusTrackingBarManager.MainStatusTrackingBarContainer)
  if not bar or SwiftLevelerDB.xpBarMark == false or UnitLevel("player") >= 60 then if xpMark then xpMark:Hide() end return end
  if not xpMark then
    xpMark = bar:CreateTexture(nil, "OVERLAY")
    xpMark:SetColorTexture(0.2, 1, 0.4, 0.45)
  end
  local ready = X.ReadyXP()
  local cur, total = UnitXP("player"), UnitXPMax("player")
  local w = bar:GetWidth() or 0
  if ready <= 0 or total <= 0 or w <= 0 then xpMark:Hide() return end
  local x0 = w * cur / total
  local x1 = w * min(1, (cur + ready) / total)
  xpMark:ClearAllPoints()
  xpMark:SetPoint("TOPLEFT", bar, "TOPLEFT", x0, 0)
  xpMark:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", x0, 0)
  xpMark:SetWidth(max(1, x1 - x0))
  xpMark:Show()
end

---------------------------------------------------------------------------------------------
-- Disenchant button (Enchanting): disenchants the next green or better item in your bags that
-- isn't an upgrade. A real button you click, as the game requires.
---------------------------------------------------------------------------------------------

local deBtn
local function nextDisenchant()
  if not C_Container then return nil end
  for bag = 0, 4 do
    for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and info.hyperlink and (info.quality or 0) >= 2 and (info.quality or 0) <= 4 then
        local _, _, _, _, _, _, _, _, equipLoc, _, _, classID = GetItemInfo(info.hyperlink)
        if (classID == 2 or classID == 4) and equipLoc and equipLoc ~= "" then
          local gain = NS.Extras.UpgradeGain(info.hyperlink)
          if not gain or gain <= 0 then return bag, slot, info.hyperlink end
        end
      end
    end
  end
end

function X.UpdateDisenchant()
  if InCombatLockdown() then return end
  local knows = NS.API.IsSpellKnown(13262)
  if not knows or SwiftLevelerDB.disenchantButton == false then if deBtn then deBtn:Hide() end return end
  if not deBtn then
    deBtn = CreateFrame("Button", "SwiftLevelerDisenchant", UIParent, "SecureActionButtonTemplate, BackdropTemplate")
    deBtn:SetSize(220, 26)
    deBtn:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 180)
    deBtn:RegisterForClicks("AnyUp", "AnyDown")
    NS.UI.setBackdrop(deBtn, { 0.08, 0.05, 0.12, 0.95 }, { 0.6, 0.3, 0.9, 1 })
    deBtn.text = deBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    deBtn.text:SetPoint("CENTER")
    deBtn:SetAttribute("type", "macro")
    deBtn:SetMovable(true)
    deBtn:SetClampedToScreen(true)
  end
  local bag, slot, link = nextDisenchant()
  if not bag or not (ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() or (ContainerFrame1 and ContainerFrame1:IsShown())) then deBtn:Hide() return end
  deBtn:SetAttribute("macrotext", ("/cast Disenchant\n/use %d %d"):format(bag, slot))
  deBtn.text:SetText("Disenchant " .. link)
  deBtn:Show()
end

---------------------------------------------------------------------------------------------
-- New spells at your trainer: what the trainer offers is kept when you visit, so on level up
-- you see the names of the spells waiting for you.
---------------------------------------------------------------------------------------------

local function readTrainer()
  if not GetNumTrainerServices then return end
  local _, class = UnitClass("player")
  local list = {}
  for i = 1, GetNumTrainerServices() do
    local name, rank, kind = GetTrainerServiceInfo(i)
    local req = GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i)
    if name and req and kind ~= "header" then list[#list + 1] = { name = name, rank = rank, level = req, kind = kind } end
  end
  if #list > 5 then
    SwiftLevelerDB.trainerSpells = SwiftLevelerDB.trainerSpells or {}
    SwiftLevelerDB.trainerSpells[class] = list
  end
end

local function newSpellsAt(level)
  local _, class = UnitClass("player")
  local list = SwiftLevelerDB.trainerSpells and SwiftLevelerDB.trainerSpells[class]
  if not list then return end
  local names = {}
  for _, s in ipairs(list) do
    if s.level == level then names[#names + 1] = s.name .. ((s.rank and s.rank ~= "") and (" (" .. s.rank .. ")") or "") end
  end
  if #names > 0 then msg("New at your trainer: " .. GOLD .. table.concat(names, ", ") .. "|r") end
end

---------------------------------------------------------------------------------------------
-- Banks, auction houses and mailboxes on the map (with the map services setting).
---------------------------------------------------------------------------------------------

function X.ScanCityServices(onDone)
  local LQ = _G.LibQuestieDB
  if not LQ or not LQ.Npc or not LQ.Npc.GetAllIds then return end
  local flags = (LQ.Enum and LQ.Enum.npcFlags) or {}
  local BANK, AH = flags.BANKER, flags.AUCTIONEER
  local faction = UnitFactionGroup("player") == "Alliance" and "A" or "H"
  local get = NS.Planner.get
  local banks, auctions, mail = {}, {}, {}
  local npcs = LQ.Npc.GetAllIds()
  local objs = LQ.Object and LQ.Object.GetAllIds and LQ.Object.GetAllIds() or {}
  local function has(m, f) return m and f and f > 0 and floor(m / f) % 2 == 1 end
  local co = coroutine.create(function()
    for i, id in ipairs(npcs) do
      local f = get(LQ.Npc, id, "npcFlags")
      if f and (has(f, BANK) or has(f, AH)) then
        local friendly = get(LQ.Npc, id, "friendlyToFaction")
        if friendly and friendly:find(faction, 1, true) then
          if has(f, BANK) then banks[#banks + 1] = id end
          if has(f, AH) then auctions[#auctions + 1] = id end
        end
      end
      if i % 400 == 0 then coroutine.yield() end
    end
    for i, id in ipairs(objs) do
      local n = get(LQ.Object, id, "name")
      if n == "Mailbox" then mail[#mail + 1] = id end
      if i % 400 == 0 then coroutine.yield() end
    end
  end)
  local driver = CreateFrame("Frame")
  driver:SetScript("OnUpdate", function(self)
    local ok = coroutine.resume(co)
    if not ok or coroutine.status(co) == "dead" then
      self:SetScript("OnUpdate", nil)
      X.banks, X.auctions, X.mailboxes = banks, auctions, mail
      if NS.MapExtras and NS.MapExtras.Invalidate then NS.MapExtras.Invalidate() end
      if onDone then onDone() end
    end
  end)
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED", "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE",
  "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_TARGET_CHANGED",
  "UPDATE_MOUSEOVER_UNIT", "PLAYER_XP_UPDATE", "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "TRAINER_SHOW", "PLAYER_LEVEL_UP",
  "PLAYER_REGEN_ENABLED" }) do
  pcall(ev.RegisterEvent, ev, e)
end

local sendAt = 0
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
  if not SwiftLevelerDB then return end
  if event == "PLAYER_LOGIN" then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PPREFIX) end
    C_Timer.After(20, function() pcall(X.ScanCityServices) end)
    C_Timer.After(60, function() pcall(crawlNames) end)
    if C_Timer.NewTicker then
      C_Timer.NewTicker(5, function()
        pcall(X.CheckSupplies)
        if GetTime() > sendAt then sendAt = GetTime() + 15 pcall(sendInfo) end
        pcall(X.UpdatePartyPanel)
      end)
    end
  elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
    C_Timer.After(0.3, function() pcall(onMerchant) end)
  elseif event == "MERCHANT_CLOSED" then
    if restock then restock:Hide() end
  elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then
    pcall(X.ReadTradeSkill)
  elseif event == "CHAT_MSG_ADDON" and a1 == PPREFIX then
    onPartyMessage(a2 or "", a4)
  elseif event == "GROUP_ROSTER_UPDATE" then
    for name in pairs(party) do if not UnitInParty(name) and not UnitInRaid(name) then party[name] = nil end end
    sendAt = 0
    X.UpdatePartyPanel()
  elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    runCheck()
  elseif event == "PLAYER_TARGET_CHANGED" then
    markUnit("target")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    markUnit("mouseover")
  elseif event == "PLAYER_XP_UPDATE" or event == "QUEST_LOG_UPDATE" then
    pcall(updateXPMark)
  elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_REGEN_ENABLED" then
    pcall(X.UpdateDisenchant)
  elseif event == "TRAINER_SHOW" then
    pcall(readTrainer)
  elseif event == "PLAYER_LEVEL_UP" then
    C_Timer.After(2, function() pcall(newSpellsAt, a1) end)
  end
end)

-- Hub: shopping page; dungeon runs on Stats; profiles on Alts.
NS.Hub.AddSection("shopping", "Shopping", X.ShoppingPage)
local altsPage = X.AltsPage
NS.Hub.AddSection("alts", "Alts", function(items) altsPage(items) profilesInto(items) end)

-- For tests.
X._onMerchant = onMerchant
X._onPartyMessage = onPartyMessage
X._runCheck = runCheck
X._runsInto = runsInto
X.RunsInto = runsInto
X._profilesInto = profilesInto
X._updateXPMark = updateXPMark
X._newSpellsAt = newSpellsAt
X._party = party
