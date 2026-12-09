-- Swift Leveler: helpers. Tooltip lines and gear advice, instant quest text, fast loot, summons,
-- resurrections and invites from friends, death helper, flight map helper, Hearthstone and target
-- buttons, crafting helper, TomTom, the welcome and new-version notice.

local ADDON, NS = ...
local GetItemCount, GetItemInfo, GetItemIcon, GetItemSpell = NS.API.GetItemCount, NS.API.GetItemInfo, NS.API.GetItemIcon, NS.API.GetItemSpell
local A = {}
NS.Assist = A

local VERSION = "2.8.0"
local function msg(t) NS.Core.msg(t) end
local function on(key) return SwiftLevelerDB and SwiftLevelerDB[key] ~= false end

---------------------------------------------------------------------------------------------
-- Tooltips: which quest needs this enemy or item, and whether gear is an upgrade.
---------------------------------------------------------------------------------------------

local function npcIDFromGUID(guid)
  if not guid or (issecretvalue and issecretvalue(guid)) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end

local function questName(id)
  return (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)) or NS.Planner.QuestName(id) or "a quest"
end

local function onUnitTooltip(tt)
  if not on("tooltips") then return end
  local _, unit = tt:GetUnit()
  if not unit then return end
  local ok, guid = pcall(UnitGUID, unit)
  local npc = ok and npcIDFromGUID(guid)
  if npc and SwiftLevelerDB.rareLoot and SwiftLevelerDB.rareLoot[npc] then
    tt:AddLine("|cff33ccffSwift Leveler:|r" .. A.RareDropsText(npc):gsub("\n", " "), 1, 1, 1, true)
  end
  local t = ok and NS.Markers.Target(npc)
  if t then
    tt:AddLine(("|cff33ccffSwift Leveler:|r %s for %s%s"):format(t.kind == "loot" and "loot" or "kill", questName(t.quest),
      t.progress and (" (" .. t.progress .. ")") or ""), 1, 1, 1)
  end
end

local function onItemTooltip(tt)
  local _, link = tt:GetItem()
  if not link then return end
  local id = tonumber(link:match("item:(%d+)"))
  if on("tooltips") then
    local need = NS.Markers.NeededItem(id)
    if need then
      tt:AddLine(("|cff33ccffSwift Leveler:|r needed for %s%s"):format(questName(need.quest),
        need.progress and (" (" .. need.progress .. ")") or ""), 1, 1, 1)
    end
  end
  if on("gearAdvice") and NS.Extras.UpgradeGain then
    local gain = NS.Extras.UpgradeGain(link)
    if gain and gain > 0.5 then
      tt:AddLine(("|cff33ff66Swift Leveler: upgrade for you (+%d)|r"):format(math.floor(gain + 0.5)))
    elseif gain and gain < -0.5 then
      tt:AddLine("|cff888888Swift Leveler: worse than what you wear|r")
    end
  end
end

local function hookTooltips()
  if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) if tt == GameTooltip then pcall(onUnitTooltip, tt) end end)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt) pcall(onItemTooltip, tt) end)
  else
    GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(onUnitTooltip, tt) end)
    GameTooltip:HookScript("OnTooltipSetItem", function(tt) pcall(onItemTooltip, tt) end)
    if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", function(tt) pcall(onItemTooltip, tt) end) end
  end
end

---------------------------------------------------------------------------------------------
-- Friends and guild
---------------------------------------------------------------------------------------------

local function plain(name) return name and name:match("^[^-]+") or name end

local function isFriendOrGuild(name)
  name = plain(name)
  if not name then return false end
  if C_FriendList and C_FriendList.GetNumFriends then
    for i = 1, C_FriendList.GetNumFriends() do
      local info = C_FriendList.GetFriendInfoByIndex(i)
      if info and plain(info.name) == name then return true end
    end
  end
  if IsInGuild and IsInGuild() and GetNumGuildMembers then
    for i = 1, GetNumGuildMembers() do
      if plain(GetGuildRosterInfo(i)) == name then return true end
    end
  end
  if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
    for i = 1, BNGetNumFriends() do
      local acc = C_BattleNet.GetFriendAccountInfo(i)
      local g = acc and acc.gameAccountInfo
      if g and plain(g.characterName) == name then return true end
    end
  end
  return false
end

local function inGroupWith(name)
  name = plain(name)
  return name and ((UnitInParty and UnitInParty(name)) or (UnitInRaid and UnitInRaid(name))) and true or false
end

---------------------------------------------------------------------------------------------
-- What rares drop: recorded when you loot one, shown on the Rares page and its tooltip.
---------------------------------------------------------------------------------------------

local function recordRareLoot()
  local ok, guid = pcall(UnitGUID, "target")
  local npc = ok and npcIDFromGUID(guid)
  if not npc then return end
  local okC, class = pcall(UnitClassification, "target")
  class = okC and NS.Open(class)
  if not class or (class ~= "rare" and class ~= "rareelite") or not NS.Open(UnitIsDead("target")) then return end
  SwiftLevelerDB.rareLoot = SwiftLevelerDB.rareLoot or {}
  local rec = SwiftLevelerDB.rareLoot[npc] or {}
  SwiftLevelerDB.rareLoot[npc] = rec
  for i = 1, GetNumLootItems() do
    local link = GetLootSlotLink and GetLootSlotLink(i)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then rec[id] = (rec[id] or 0) + 1 end
  end
end

function A.RareDropsText(npc)
  local rec = SwiftLevelerDB.rareLoot and SwiftLevelerDB.rareLoot[npc]
  if not rec then return "" end
  local names = {}
  for id in pairs(rec) do names[#names + 1] = GetItemInfo(id) or NS.Planner.get(select(4, NS.Planner.Entities()), id, "name") or ("item " .. id) end
  if #names == 0 then return "" end
  return "\nDrops you've seen: " .. table.concat(names, ", ")
end

---------------------------------------------------------------------------------------------
-- Community guides: other addons can add guides to the Guides page.
--   SwiftLevelerAPI.RegisterGuide({ name = "My route", author = "Me", category = "Leveling",
--     description = "...", quests = { 1234, 5678 } })          -- quests, in order
--   or points = { { map = 1413, x = 52.0, y = 30.0, text = "Crossroads" }, ... }
--   A point can also have a goal that ticks off by itself: kill = npcID, count = 10 / loot = itemID, count = 5 /
--   train = true / skill = { "Mining", 75 } / rep = { factionID, 5 } (5 = Friendly) / gold = copper / level = 20
---------------------------------------------------------------------------------------------

NS.CommunityGuides = NS.CommunityGuides or {}
SwiftLevelerAPI = SwiftLevelerAPI or {}
function SwiftLevelerAPI.RegisterGuide(g)
  if type(g) ~= "table" or type(g.name) ~= "string" then return false end
  local guide = { name = g.name, author = g.author, category = g.category, description = g.description }
  if type(g.quests) == "table" then
    guide.quests = {}
    for _, q in ipairs(g.quests) do if tonumber(q) then guide.quests[#guide.quests + 1] = tonumber(q) end end
  elseif type(g.points) == "table" then
    guide.points = {}
    for _, p in ipairs(g.points) do
      local pt = p.map and p.x and p.y and NS.Planner.makePoint(p.map, p.x, p.y)
      if pt then guide.points[#guide.points + 1] = { pt = pt, label = p.text or g.name, goal = NS.Goals and NS.Goals.FromSpec(p) } end
    end
  else
    return false
  end
  table.insert(NS.CommunityGuides, guide)
  return true
end
SwiftLevelerAPI.version = "2.1.0"

---------------------------------------------------------------------------------------------
-- Instant quest text and fast loot
---------------------------------------------------------------------------------------------

local function applyQuestText()
  if on("instantText") then
    QUEST_FADING_DISABLE = "1"
    if C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("instantQuestText") then pcall(C_CVar.SetCVar, "instantQuestText", "1") end
  end
end

local lastLoot = 0
local function fastLoot()
  if not on("fastLoot") then return end
  if GetTime() - lastLoot < 0.3 then return end
  local auto = NS.API.GetCVarBool("autoLootDefault")
  if auto == (IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE")) then return end
  lastLoot = GetTime()
  for i = GetNumLootItems(), 1, -1 do LootSlot(i) end
end

---------------------------------------------------------------------------------------------
-- Single-option gossip, error spam, battleground release
---------------------------------------------------------------------------------------------

local UNSAFE = { "home", "bind", "unlearn", "reset", "forget", "abandon", "sure", "dual", "talent" }

local function singleGossip()
  if not on("skipGossip") or IsShiftKeyDown() or not C_GossipInfo then return end
  if #(C_GossipInfo.GetAvailableQuests() or {}) > 0 or #(C_GossipInfo.GetActiveQuests() or {}) > 0 then return end
  local opts = C_GossipInfo.GetOptions() or {}
  if #opts ~= 1 then return end
  local o = opts[1]
  local text = (o.name or ""):lower()
  for _, w in ipairs(UNSAFE) do if text:find(w, 1, true) then return end end
  if o.gossipOptionID then C_GossipInfo.SelectOption(o.gossipOptionID) end
end

local spam
local function buildSpam()
  spam = {}
  for _, k in ipairs({ "ERR_OUT_OF_RAGE", "ERR_OUT_OF_ENERGY", "ERR_OUT_OF_MANA", "ERR_OUT_OF_FOCUS", "ERR_ABILITY_COOLDOWN",
    "ERR_SPELL_COOLDOWN", "ERR_ITEM_COOLDOWN", "ERR_NO_ATTACK_TARGET", "ERR_OUT_OF_RANGE", "ERR_SPELL_OUT_OF_RANGE",
    "SPELL_FAILED_NOT_READY", "SPELL_FAILED_SPELL_IN_PROGRESS", "SPELL_FAILED_NO_COMBO_POINTS", "ERR_GENERIC_NO_TARGET",
    "SPELL_FAILED_TARGETS_DEAD", "ERR_BADATTACKFACING", "ERR_BADATTACKPOS", "SPELL_FAILED_UNIT_NOT_INFRONT",
    "SPELL_FAILED_LINE_OF_SIGHT", "ERR_NOT_IN_COMBAT", "SPELL_FAILED_MOVING", "ERR_INVALID_ATTACK_TARGET" }) do
    if type(_G[k]) == "string" then spam[_G[k]] = true end
  end
end

local errorsHooked = false
local function hookErrors()
  if errorsHooked or not UIErrorsFrame then return end
  errorsHooked = true
  buildSpam()
  UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
  local f = CreateFrame("Frame")
  f:RegisterEvent("UI_ERROR_MESSAGE")
  f:SetScript("OnEvent", function(_, _, errType, message)
    message = message or errType
    if on("hideErrors") and type(message) == "string" and spam[message] then return end
    local handler = UIErrorsFrame:GetScript("OnEvent")
    if handler then handler(UIErrorsFrame, "UI_ERROR_MESSAGE", errType, message)
    elseif type(message) == "string" then UIErrorsFrame:AddMessage(message, 1, 0.1, 0.1) end
  end)
end

local function bgRelease()
  if not on("bgRelease") then return end
  local _, kind = IsInInstance()
  if kind == "pvp" then C_Timer.After(0.5, function() if NS.Open(UnitIsDead("player")) and not NS.Open(UnitIsGhost("player")) then RepopMe() end end) end
end

---------------------------------------------------------------------------------------------
-- Death helper
---------------------------------------------------------------------------------------------

local function corpsePoint()
  if not C_DeathInfo or not C_DeathInfo.GetCorpseMapPosition then return nil end
  local mapID = C_Map.GetBestMapForUnit("player")
  if not mapID then return nil end
  local pos = C_DeathInfo.GetCorpseMapPosition(mapID)
  if not pos then return nil end
  local x, y = pos:GetXY()
  local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, pos)
  if ok and cont and world then return { c = cont, x = world.x, y = world.y, m = mapID, mx = x, my = y } end
end

local function updateCorpse()
  if not on("deathHelper") then NS.Core.corpsePoint = nil return end
  if NS.Open(UnitIsGhost("player")) then
    NS.Core.corpsePoint = corpsePoint() or NS.Core.corpsePoint
  else
    NS.Core.corpsePoint = nil
  end
  NS.Core.Replan(true)
end

---------------------------------------------------------------------------------------------
-- Flight map: make the stop the guide wants glow.
---------------------------------------------------------------------------------------------

local taxiGlow
local function flightHelper()
  local cur = NS.Core.current
  if not cur or cur.kind ~= "fly" or not TaxiNodeName or not NumTaxiNodes then return end
  local want = cur.name:gsub("^Fly to ", "")
  for i = 1, NumTaxiNodes() do
    if TaxiNodeName(i) == want then
      local b = _G["TaxiButton" .. i]
      if b and b:IsShown() then
        if not taxiGlow then
          taxiGlow = CreateFrame("Frame", nil, UIParent)
          local t = taxiGlow:CreateTexture(nil, "OVERLAY")
          t:SetAllPoints()
          t:SetTexture("Interface\\Buttons\\CheckButtonHilight")
          t:SetBlendMode("ADD")
          t:SetVertexColor(0.3, 1, 0.4)
        end
        taxiGlow:SetParent(b)
        taxiGlow:SetFrameStrata("TOOLTIP")
        taxiGlow:ClearAllPoints()
        taxiGlow:SetPoint("TOPLEFT", b, -10, 10)
        taxiGlow:SetPoint("BOTTOMRIGHT", b, 10, -10)
        taxiGlow:Show()
      end
      msg(("Fly to |cff33ff66%s|r (it glows on the map)."):format(want))
      return
    end
  end
end

---------------------------------------------------------------------------------------------
-- Hearthstone and target buttons
---------------------------------------------------------------------------------------------

BINDING_NAME_SWIFTLEVELER_TOGGLE = "Show or hide the guide"
BINDING_NAME_SWIFTLEVELER_HUB = "Open the hub"
BINDING_NAME_SWIFTLEVELER_SKIP = "Skip the current step"
BINDING_NAME_SWIFTLEVELER_BEST = "Back to the best route"
BINDING_NAME_SWIFTLEVELER_SETTINGS = "Settings"
BINDING_NAME_SWIFTLEVELER_PAD = "Control the guide window with the gamepad"
_G["BINDING_NAME_CLICK SwiftLevelerHearthButton:LeftButton"] = "Use Hearthstone"
_G["BINDING_NAME_CLICK SwiftLevelerTargetButton:LeftButton"] = "Target the next quest enemy"

local hearthBtn, targetBtn
local function makeButton(name, tip)
  local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
  b:SetSize(32, 32)
  b:RegisterForClicks("AnyUp", "AnyDown")
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  b.icon = icon
  local border = b:CreateTexture(nil, "BACKGROUND")
  border:SetPoint("TOPLEFT", -2, 2)
  border:SetPoint("BOTTOMRIGHT", 2, -2)
  border:SetColorTexture(0.2, 0.6, 0.9, 0.4)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(tip, 1, 1, 1)
    if self.extra then GameTooltip:AddLine(self.extra, 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)
  return b
end

local function createButtons()
  hearthBtn = makeButton("SwiftLevelerHearthButton", "Hearthstone")
  hearthBtn:SetAttribute("type", "item")
  hearthBtn:SetAttribute("item", "item:6948")
  hearthBtn.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(6948)) or 134414)
  hearthBtn:SetPoint("TOPRIGHT", SwiftLevelerFrame, "BOTTOMRIGHT", 0, -6)
  targetBtn = makeButton("SwiftLevelerTargetButton", "Target the next quest enemy")
  targetBtn:SetAttribute("type", "macro")
  targetBtn.icon:SetTexture("Interface\\Icons\\Ability_Hunter_SniperShot")
  targetBtn:SetPoint("RIGHT", hearthBtn, "LEFT", -6, 0)
end

local pendingButtons = false
function A.UpdateButtons()
  if InCombatLockdown() then pendingButtons = true return end
  pendingButtons = false
  if not SwiftLevelerFrame then return end
  if not hearthBtn then createButtons() end
  local show = on("extraButtons") and SwiftLevelerFrame:IsShown()
  hearthBtn:SetShown(show and (GetItemCount(6948) or 0) > 0)
  -- Target: the first enemy the current quest needs.
  local cur = NS.Core.current
  local name
  if cur and cur.kind == "do" and cur.id then
    local QDB, NDB = NS.Planner.Entities()
    local obj = NS.Planner.get(QDB, cur.id, "objectives")
    if type(obj) == "table" and type(obj[1]) == "table" then
      for _, c in pairs(obj[1]) do
        if type(c) == "table" and c[1] then name = NS.Planner.get(NDB, c[1], "name") break end
      end
    end
    if not name and type(obj) == "table" and type(obj[3]) == "table" then
      for _, it in pairs(obj[3]) do
        local drops = type(it) == "table" and NS.Planner.get(select(4, NS.Planner.Entities()), it[1], "npcDrops")
        if type(drops) == "table" then
          for _, npc in pairs(drops) do name = NS.Planner.get(NDB, npc, "name") break end
        end
        if name then break end
      end
    end
  end
  if name then
    targetBtn:SetAttribute("macrotext", "/targetexact " .. name)
    targetBtn.extra = name
  end
  targetBtn:SetShown(show and name ~= nil)
end

---------------------------------------------------------------------------------------------
-- Crafting helper: pick the recipe that's most likely to raise your skill.
---------------------------------------------------------------------------------------------

local RANK = { optimal = 4, medium = 3, easy = 2, trivial = 1 }

local function bestRecipe(num, info, reagents)
  local best, bestKey
  for i = 1, num do
    local name, kind, avail = info(i)
    local r = RANK[kind or ""]
    if name and r and r >= 3 then
      local missing = 0
      if reagents then missing = reagents(i) end
      -- Prefer orange over yellow, then ones you can make now, then fewest missing materials.
      local key = r * 1000 + ((avail or 0) > 0 and 500 or 0) - missing
      if not bestKey or key > bestKey then best, bestKey = { i = i, name = name, kind = kind, avail = avail or 0, missing = missing }, key end
    end
  end
  return best
end

-- The guide's recipe for your skill, when you know it and it still gives skill.
local function routePick(num, info, profName, rank)
  if not profName or not NS.ProfRoutes or not NS.ProfRoutes[profName] then return nil end
  local byName = {}
  for i = 1, num do
    local n, kind, avail = info(i)
    if n and RANK[kind or ""] and RANK[kind] >= 2 then byName[n] = { i = i, name = n, kind = kind, avail = avail or 0, missing = 0 } end
  end
  for _, step in ipairs(NS.ProfRoutes[profName]) do
    if rank < step[2] and byName[step[3]] then
      local r = byName[step[3]]
      r.route = ("%d-%d"):format(step[1], step[2])
      return r
    end
  end
end

local lastCraftMsg
local function craftHelper(isCraft)
  if not on("craftHelper") then return end
  local best
  local profName, rank
  if isCraft and GetCraftDisplaySkillLine then profName, rank = GetCraftDisplaySkillLine()
  elseif GetTradeSkillLine then profName, rank = GetTradeSkillLine() end
  rank = rank or 0
  if isCraft and GetNumCrafts then
    best = routePick(GetNumCrafts(), function(i) local n, _, k, a = GetCraftInfo(i) return n, k, a end, profName, rank)
  elseif GetNumTradeSkills then
    best = routePick(GetNumTradeSkills(), function(i) local n, k, a = GetTradeSkillInfo(i) return n, k, a end, profName, rank)
  end
  if best then
    if isCraft and CraftFrame_SetSelection then pcall(CraftFrame_SetSelection, best.i)
    elseif TradeSkillFrame_SetSelection then pcall(TradeSkillFrame_SetSelection, best.i) if TradeSkillFrame_Update then pcall(TradeSkillFrame_Update) end end
    local text = ("Guide (%s): craft |cff33ff66%s|r%s."):format(best.route, best.name, best.avail > 0 and (" (you can make %d)"):format(best.avail) or ", get the materials")
    if text ~= lastCraftMsg then lastCraftMsg = text msg(text) end
    return
  end
  if isCraft and GetNumCrafts then
    best = bestRecipe(GetNumCrafts(), function(i) local n, _, k, a = GetCraftInfo(i) return n, k, a end, function(i)
      local miss = 0
      for r = 1, (GetCraftNumReagents(i) or 0) do local _, _, need, have = GetCraftReagentInfo(i, r) if have and need and have < need then miss = miss + (need - have) end end
      return miss
    end)
    if best and CraftFrame_SetSelection then pcall(CraftFrame_SetSelection, best.i) end
  elseif GetNumTradeSkills then
    best = bestRecipe(GetNumTradeSkills(), function(i) local n, k, a = GetTradeSkillInfo(i) return n, k, a end, function(i)
      local miss = 0
      for r = 1, (GetTradeSkillNumReagents(i) or 0) do local _, _, need, have = GetTradeSkillReagentInfo(i, r) if have and need and have < need then miss = miss + (need - have) end end
      return miss
    end)
    if best and TradeSkillFrame_SetSelection then pcall(TradeSkillFrame_SetSelection, best.i) if TradeSkillFrame_Update then pcall(TradeSkillFrame_Update) end end
  end
  if not best then return end
  local text
  if best.avail > 0 then
    text = ("Craft |cff33ff66%s|r next (%s, you can make %d)."):format(best.name, best.kind == "optimal" and "|cffff8040orange|r" or "|cffffff00yellow|r", best.avail)
  else
    text = ("Next skill-up: |cff33ff66%s|r (%s). You need %d more materials."):format(best.name, best.kind == "optimal" and "|cffff8040orange|r" or "|cffffff00yellow|r", best.missing)
  end
  if text ~= lastCraftMsg then lastCraftMsg = text msg(text) end
end

---------------------------------------------------------------------------------------------
-- TomTom: also place a TomTom waypoint at the next stop.
---------------------------------------------------------------------------------------------

local tomUID
local function tomtom(step)
  if not on("tomtom") or not TomTom or not TomTom.AddWaypoint then return end
  if tomUID and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, tomUID) tomUID = nil end
  local pt = step and step.target and step.target.pt
  if pt and pt.m then
    local ok, uid = pcall(TomTom.AddWaypoint, TomTom, pt.m, pt.mx, pt.my, { title = step.name, persistent = false, minimap = true, world = true })
    if ok then tomUID = uid end
  end
end

---------------------------------------------------------------------------------------------
-- Welcome and new-version notice
---------------------------------------------------------------------------------------------

local welcome
function A.ShowWelcome()
  if not welcome then
    welcome = CreateFrame("Frame", "SwiftLevelerWelcome", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    welcome:SetSize(400, 230)
    welcome:SetPoint("CENTER", 0, 120)
    welcome:SetFrameStrata("DIALOG")
    NS.UI.setBackdrop(welcome, { 0.035, 0.045, 0.065, 0.97 }, { 0.2, 0.6, 0.9, 1 })
    welcome.themed = true
    local logo = welcome:CreateTexture(nil, "ARTWORK")
    logo:SetSize(40, 40)
    logo:SetPoint("TOPLEFT", 14, -14)
    logo:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\logo")
    local title = welcome:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    title:SetText("Welcome to |cff33ccffSwift|r Leveler")
    local body = welcome:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT", 16, -66)
    body:SetPoint("RIGHT", -16, 0)
    body:SetJustifyH("LEFT")
    body:SetSpacing(4)
    body:SetText("1. Follow the line on the ground: it always leads to the quest worth the most XP right now.\n"
      .. "2. Click a quest in your quest log to do that one first. Best route brings you back.\n"
      .. "3. Guides opens dungeons, class quests, Lookup, rares, professions and talents.\n"
      .. "|cff8899aaRight-click the minimap button (or /sl settings) for every option.|r")
    local hubBtn = NS.UI.FlatButton(welcome, "Open Guides", 120)
    hubBtn:SetPoint("BOTTOMLEFT", 16, 14)
    hubBtn:SetScript("OnClick", function() welcome:Hide() NS.Hub.Toggle("guides") end)
    local ok = NS.UI.FlatButton(welcome, "Got it", 90, { 0.3, 1, 0.45 })
    ok:SetPoint("BOTTOMRIGHT", -16, 14)
    ok:SetScript("OnClick", function() welcome:Hide() end)
  end
  welcome:Show()
end

local function versionNum(v)
  local a, b, c = (v or ""):match("(%d+)%.(%d+)%.?(%d*)")
  return (tonumber(a) or 0) * 10000 + (tonumber(b) or 0) * 100 + (tonumber(c) or 0)
end

local told = false
local function sendVersion(channel)
  local send = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if send then pcall(send, "SWIFTLVL", "VER:" .. VERSION, channel) end
end

local function onAddonMessage(prefix, text)
  if prefix ~= "SWIFTLVL" or not text then return end
  local v = text:match("^VER:(.+)$")
  if v and not told and versionNum(v) > versionNum(VERSION) then
    told = true
    msg(("A newer Swift Leveler (%s) is out. You have %s. Double-click \"Update Swift Leveler.bat\" in your AddOns folder (or update in the CurseForge app), then /reload."):format(v, VERSION))
  end
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "LOOT_READY", "CONFIRM_SUMMON", "RESURRECT_REQUEST", "PARTY_INVITE_REQUEST",
  "DUEL_REQUESTED", "GUILD_INVITE_REQUEST", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "TAXIMAP_OPENED",
  "TAXIMAP_CLOSED", "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE", "PLAYER_REGEN_ENABLED",
  "QUEST_DETAIL", "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE", "BAG_UPDATE_DELAYED", "GOSSIP_SHOW" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a1, a2)
  if not SwiftLevelerDB then return end
  if event == "PLAYER_LOGIN" then
    hookTooltips()
    pcall(hookErrors)
    applyQuestText()
    -- Follow every change of the next stop: buttons and TomTom.
    local orig = NS.UI.SetWaypoint
    NS.UI.SetWaypoint = function(step, ...)
      orig(step, ...)
      tomtom(step)
      if NS.Tools then NS.Tools.StepChanged(step) end
      if NS.Paths then NS.Paths.SendToSPF(step) end
      A.UpdateButtons()
    end
    local origVis = NS.UI.ApplyVisibility
    NS.UI.ApplyVisibility = function(...)
      origVis(...)
      if A.UpdateButtons then A.UpdateButtons() end
      if NS.Tabs then NS.Tabs.Refresh() end
    end
    if not SwiftLevelerCharDB.welcomed then
      SwiftLevelerCharDB.welcomed = true
      C_Timer.After(6, A.ShowWelcome)
    end
    C_Timer.After(10, function()
      if IsInGuild and IsInGuild() then sendVersion("GUILD") end
      if NS.Open(UnitIsGhost("player")) then updateCorpse() end
    end)
  elseif event == "LOOT_READY" then
    pcall(recordRareLoot)
    fastLoot()
  elseif event == "CONFIRM_SUMMON" then
    if on("acceptSummons") and not NS.Open(UnitAffectingCombat("player")) then
      C_Timer.After(1, function()
        if C_SummonInfo and C_SummonInfo.ConfirmSummon then C_SummonInfo.ConfirmSummon() elseif ConfirmSummon then ConfirmSummon() end
        StaticPopup_Hide("CONFIRM_SUMMON")
        msg("Accepted the summon. Hold Shift next time to stop it.")
      end)
    end
  elseif event == "RESURRECT_REQUEST" then
    if on("acceptRes") and not IsShiftKeyDown() and (isFriendOrGuild(a1) or inGroupWith(a1)) then
      AcceptResurrect()
      StaticPopup_Hide("RESURRECT")
      StaticPopup_Hide("RESURRECT_NO_SICKNESS")
      StaticPopup_Hide("RESURRECT_NO_TIMER")
      msg(("Accepted the resurrection from %s."):format(plain(a1) or "a friend"))
    end
  elseif event == "PARTY_INVITE_REQUEST" then
    if on("acceptInvites") and isFriendOrGuild(a1) then
      AcceptGroup()
      StaticPopup_Hide("PARTY_INVITE")
      msg(("Joined %s's group."):format(plain(a1)))
    elseif SwiftLevelerDB.declineInvites then
      DeclineGroup()
      StaticPopup_Hide("PARTY_INVITE")
      msg(("Declined a group invite from %s."):format(plain(a1) or "a stranger"))
    end
  elseif event == "DUEL_REQUESTED" then
    if SwiftLevelerDB.declineDuels then CancelDuel() StaticPopup_Hide("DUEL_REQUESTED") msg(("Declined a duel from %s."):format(a1 or "someone")) end
  elseif event == "GUILD_INVITE_REQUEST" then
    if SwiftLevelerDB.declineGuild then DeclineGuild() StaticPopup_Hide("GUILD_INVITE") msg(("Declined a guild invite from %s."):format(a1 or "someone")) end
  elseif event == "PLAYER_DEAD" then
    bgRelease()
    local _, kind = IsInInstance()
    if on("deathHelper") and kind ~= "pvp" then msg("You died. Release, and the line takes you back to your body.") end
  elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
    C_Timer.After(0.5, updateCorpse)
  elseif event == "TAXIMAP_OPENED" then
    C_Timer.After(0.1, flightHelper)
  elseif event == "TAXIMAP_CLOSED" then
    if taxiGlow then taxiGlow:Hide() end
  elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then
    C_Timer.After(0.1, function() craftHelper(false) end)
  elseif event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
    C_Timer.After(0.1, function() craftHelper(true) end)
  elseif event == "PLAYER_REGEN_ENABLED" or event == "BAG_UPDATE_DELAYED" then
    if pendingButtons or event == "BAG_UPDATE_DELAYED" then A.UpdateButtons() end
  elseif event == "QUEST_DETAIL" then
    applyQuestText()
  elseif event == "GOSSIP_SHOW" then
    C_Timer.After(0.05, singleGossip)
  elseif event == "CHAT_MSG_ADDON" then
    onAddonMessage(a1, a2)
  elseif event == "GROUP_ROSTER_UPDATE" then
    if IsInGroup and IsInGroup() then sendVersion(IsInRaid() and "RAID" or "PARTY") end
  end
end)

A.VERSION = VERSION
