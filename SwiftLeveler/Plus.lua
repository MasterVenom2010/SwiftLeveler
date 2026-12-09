-- Swift Leveler: alts, boat and zeppelin times, gear near you, names in your language, the zone
-- route, sharing quest times and community guides, safety warnings, and a small game for flights.

local ADDON, NS = ...
local GetItemCount, GetItemInfo = NS.API.GetItemCount, NS.API.GetItemInfo
local X = {}
NS.Plus = X

local GOLD, BLUE, GRAY, GREEN, RED = "|cffffd100", "|cff66ccff", "|cff8899aa", "|cff33ff66", "|cffff6655"
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local function now() return (GetServerTime and GetServerTime()) or time() end
local function msg(t) if NS.Core and NS.Core.msg then NS.Core.msg(t) end end
local function db() return SwiftLevelerDB end

local function money(c)
  c = c or 0
  local g, s = floor(c / 10000), floor(c % 10000 / 100)
  if g > 0 then return ("%d|cffffd100g|r %d|cffc7c7cfs|r"):format(g, s) end
  return ("%d|cffc7c7cfs|r %d|cffeda55fc|r"):format(s, c % 100)
end
X.Money = money

local function ago(t)
  local d = now() - (t or 0)
  if d < 90 then return "just now" end
  if d < 3600 then return ("%d min ago"):format(d / 60) end
  if d < 86400 then return ("%d h ago"):format(d / 3600) end
  return ("%d days ago"):format(d / 86400)
end

local function clock(secs)
  secs = max(0, floor(secs + 0.5))
  if secs >= 60 then return ("%d:%02d"):format(secs / 60, secs % 60) end
  return secs .. "s"
end
X.Clock = clock

---------------------------------------------------------------------------------------------
-- Alts: every character you log in, with what it is doing and how much rested XP it has by now.
---------------------------------------------------------------------------------------------

local function charKey() return (GetRealmName and GetRealmName() or "?") .. "|" .. (UnitName("player") or "?") end

function X.SaveAlt()
  if not db() or not UnitName("player") then return end
  db().alts = db().alts or {}
  local a = db().alts[charKey()] or {}
  local _, class = UnitClass("player")
  a.name, a.realm, a.class = UnitName("player"), GetRealmName and GetRealmName(), class
  a.race = UnitRace("player")
  a.faction = UnitFactionGroup("player")
  a.level = UnitLevel("player")
  a.xp, a.xpMax = UnitXP("player"), UnitXPMax("player")
  a.rested = GetXPExhaustion and GetXPExhaustion() or 0
  a.resting = IsResting and IsResting() and true or false
  a.money = GetMoney and GetMoney() or 0
  a.zone = GetRealZoneText and GetRealZoneText() or nil
  a.sub = GetSubZoneText and GetSubZoneText() or nil
  a.home = GetBindLocation and GetBindLocation() or nil
  local st = NS.Core and NS.Core.state
  a.quests = st and st.logCount or a.quests
  a.profs = NS.API.GetProfessions()
  local cur = NS.Core and NS.Core.current
  a.step = cur and cur.name or a.step
  a.seen = now()
  db().alts[charKey()] = a
end

-- Rested XP grows by 5% of a level every 8 hours in an inn or city (a quarter of that
-- outside), up to a level and a half.
function X.RestedNow(a)
  if not a or not a.xpMax or a.xpMax == 0 then return a and a.rested or 0 end
  local hours = (now() - (a.seen or now())) / 3600
  local rate = a.xpMax * 0.05 / 8 * (a.resting and 1 or 0.25)
  if (a.level or 0) >= 60 then return 0 end
  return min(a.xpMax * 1.5, (a.rested or 0) + hours * rate)
end

local CLASS_COLORS = RAID_CLASS_COLORS or {}

function X.AltsPage(items)
  X.SaveAlt()
  local list, total = {}, 0
  for key, a in pairs(db().alts or {}) do
    list[#list + 1] = { key = key, a = a }
    total = total + (a.money or 0)
  end
  table.sort(list, function(x, y)
    if (x.a.level or 0) ~= (y.a.level or 0) then return (x.a.level or 0) > (y.a.level or 0) end
    return (x.a.name or "") < (y.a.name or "")
  end)
  items[#items + 1] = { header = "Your characters", right = #list .. "  ·  " .. money(total) }
  for _, e in ipairs(list) do
    local a = e.a
    local c = CLASS_COLORS[a.class or ""]
    local color = c and ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "|cffffffff"
    local pct = (a.xpMax and a.xpMax > 0) and floor((a.xp or 0) / a.xpMax * 100) or 0
    local rested = X.RestedNow(a)
    local restPct = (a.xpMax and a.xpMax > 0) and floor(rested / a.xpMax * 100) or 0
    local me = e.key == charKey()
    local text = ("%s%s|r  %d (%d%%)%s"):format(color, a.name or "?", a.level or 0, pct,
      restPct > 0 and ("  " .. BLUE .. "+" .. restPct .. "% rested|r") or "")
    if me then text = text .. "  " .. GREEN .. "(you)|r" end
    local profs = {}
    for _, p in ipairs(a.profs or {}) do profs[#profs + 1] = ("%s %d"):format(p.name, p.rank or 0) end
    items[#items + 1] = {
      text = text, right = money(a.money),
      tip = table.concat({
        (a.race or "") .. "  ·  " .. (a.realm or ""),
        "Where: " .. (a.sub and a.sub ~= "" and (a.sub .. ", ") or "") .. (a.zone or "?"),
        "Hearthstone: " .. (a.home or "?"),
        "Quests in log: " .. (a.quests or "?"),
        #profs > 0 and ("Professions: " .. table.concat(profs, ", ")) or "No professions",
        a.step and ("Next step: " .. a.step) or "",
        "Last played: " .. ago(a.seen),
        not me and "Shift-click to forget this character." or "",
      }, "\n"),
      onClick = function()
        if IsShiftKeyDown() and not me then db().alts[e.key] = nil NS.Hub.Refresh() end
      end,
    }
    items[#items + 1] = { text = GRAY .. "   " .. (a.zone or "?") .. "  ·  " .. ago(a.seen) .. (a.step and ("  ·  next: " .. a.step) or "") .. "|r", small = true }
  end
  items[#items + 1] = { text = GRAY .. "Rested XP is worked out from when each character logged out. Log in each character once to add it.|r", small = true }
end

---------------------------------------------------------------------------------------------
-- Boats, zeppelins and the tram: departure times are learned from your trips (and from guild
-- and party members using Swift Leveler), then the next departure is predicted.
---------------------------------------------------------------------------------------------

local PREFIX = "SWIFTLVLT"
local DOCK_R, ARRIVE_R = 35, 60
local dock = nil     -- { cands, key, since, lastNear }
local riding = nil   -- { cands, dep }
local warned = {}

local function transit() db().transit = db().transit or {} return db().transit end
local function routeKey(fromName, toName) return (fromName or "?") .. " > " .. (toName or "?") end

local function addDeparture(key, t, ride)
  local r = transit()[key] or { deps = {} }
  for _, d in ipairs(r.deps) do if abs(d - t) < 20 then return false end end
  r.deps[#r.deps + 1] = t
  table.sort(r.deps)
  while #r.deps > 16 do table.remove(r.deps, 1) end
  if ride and ride > 20 and ride < 900 then r.ride = r.ride and floor((r.ride * 3 + ride) / 4) or floor(ride) end
  transit()[key] = r
  return true
end

-- The time between departures, from the gaps between the ones seen (each gap is a whole number
-- of trips). Returns period, and how well the gaps agree (0 = perfectly).
function X.Period(key)
  local r = transit()[key]
  if not r or #r.deps < 2 then return nil end
  local gaps = {}
  for i = 2, #r.deps do
    local g = r.deps[i] - r.deps[i - 1]
    if g > 45 then gaps[#gaps + 1] = g end
  end
  if #gaps == 0 then return nil end
  local base = math.huge
  for _, g in ipairs(gaps) do base = min(base, g) end
  local sum, n, err = 0, 0, 0
  for _, g in ipairs(gaps) do
    local k = max(1, floor(g / base + 0.5))
    local est = g / k
    sum, n = sum + est, n + 1
    err = max(err, abs(est - base) / base)
  end
  return sum / n, err
end

-- Seconds until the next departure on a route, and whether it's a confident guess.
function X.NextDeparture(fromName, toName)
  local key = routeKey(fromName, toName)
  local r = transit()[key]
  if not r or #r.deps == 0 then return nil end
  local period, err = X.Period(key)
  if not period then
    -- The way back shares the same ship, so its period helps.
    period, err = X.Period(routeKey(toName, fromName))
  end
  if not period or err > 0.1 then return nil end
  local last = r.deps[#r.deps]
  local t = now()
  local k = math.ceil((t - last) / period)
  return last + k * period - t, err < 0.04, r.ride
end

function X.TransportNote(fromName, toName)
  local secs, sure, ride = X.NextDeparture(fromName, toName)
  if secs then
    return (" Next one leaves in %s%s%s."):format(sure and "" or "about ", clock(secs), ride and (", the trip takes " .. clock(ride)) or "")
  end
  return " Departure times are learned after you ride it a couple of times."
end

local function nodes()
  return NS.Travel and NS.Travel.Transports and NS.Travel.Transports() or {}
end

local function share(key, t, ride)
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
  local text = ("dep|%s|%d|%d"):format(key, t, ride or 0)
  if #text > 250 then return end
  if IsInGroup and IsInGroup() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, IsInRaid() and "RAID" or "PARTY") end
  if IsInGuild and IsInGuild() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, "GUILD") end
end

local function transportTick()
  if not db() or not NS.Core then return end
  local p = NS.Core.PlayerPoint()
  local t = now()
  local onTaxi = UnitOnTaxi and NS.Open(UnitOnTaxi("player"))
  -- Every route that leaves from a dock you're standing on (Orgrimmar's tower has two).
  local cands = {}
  if p and not onTaxi then
    for _, n in ipairs(nodes()) do
      for _, side in ipairs({ "a", "b" }) do
        local d = NS.Travel.dist(p, n[side])
        if d and d < DOCK_R then
          local other = side == "a" and "b" or "a"
          cands[#cands + 1] = { node = n, from = n[side], to = n[other], key = routeKey(n[side].name, n[other].name), d = d }
        end
      end
    end
    table.sort(cands, function(x, y) return x.d < y.d end)
  end
  -- Arrived at the far side of a ride?
  if riding and p then
    for _, c in ipairs(riding.cands) do
      local d = NS.Travel.dist(p, c.to)
      if d and d < ARRIVE_R then
        local ride = t - riding.dep
        if ride > 20 and ride < (c.node.time or 200) * 3 then
          if addDeparture(c.key, riding.dep, ride) then share(c.key, riding.dep, ride) end
        end
        riding = nil
        break
      end
    end
    if riding and t - riding.dep > 900 then riding = nil end
  end
  if #cands > 0 then
    if not dock or dock.key ~= cands[1].key then dock = { cands = cands, key = cands[1].key, since = t } end
    dock.cands = cands
    dock.lastNear = t
    -- Heads-up before it leaves.
    for _, c in ipairs(cands) do
      local secs = X.NextDeparture(c.from.name, c.to.name)
      if secs and secs <= 30 and secs > 3 and SwiftLevelerDB.transitAlerts ~= false and (not warned[c.key] or t - warned[c.key] > 120) then
        warned[c.key] = t
        msg(("The %s to %s leaves in about %s."):format(c.node.kind:lower(), (c.to.name or "?"):gsub(" docks", ""):gsub(" zeppelin tower", ""), clock(secs)))
        if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
      end
    end
  elseif dock and not onTaxi then
    -- Left the dock: if this turns out to be a ride, it left when we were last on the dock.
    if t - (dock.lastNear or t) < 30 and t - dock.since > 3 then
      riding = { cands = dock.cands, dep = dock.lastNear }
    end
    dock = nil
  end
end

function X.TravelPage(items)
  local list = nodes()
  local st = NS.Core.state
  items[#items + 1] = { header = "Boats, zeppelins and the tram" }
  if #list == 0 then items[#items + 1] = { text = GRAY .. "Nothing known yet.|r" } return end
  for _, n in ipairs(list) do
    for _, dir in ipairs({ { "a", "b" }, { "b", "a" } }) do
      local from, to = n[dir[1]], n[dir[2]]
      local secs, sure, ride = X.NextDeparture(from.name, to.name)
      local right
      if secs then right = (sure and "" or "~") .. clock(secs) .. (ride and ("  ·  " .. clock(ride) .. " trip") or "")
      else
        local r = transit()[routeKey(from.name, to.name)]
        right = GRAY .. ((r and #r.deps > 0) and "seen once" or "not learned") .. "|r"
      end
      local d = st.pos and NS.Travel.dist(st.pos, from)
      items[#items + 1] = {
        text = ("%s: %s to %s"):format(n.kind, (from.name or "?"):gsub(" docks", ""):gsub(" zeppelin tower", ""), (to.name or "?"):gsub(" docks", ""):gsub(" zeppelin tower", "")),
        right = right,
        tip = (d and ("%d yd away. "):format(d) or "") .. "Click to be guided to the dock. Times are learned from your trips and from guild and party members using Swift Leveler.",
        onClick = function() NS.Core.GoToPoint(from, from.name) end,
      }
    end
  end
  -- The trip the guide is planning right now.
  local cur = NS.Core.current
  if cur and cur.after then
    items[#items + 1] = { header = "Your trip" }
    items[#items + 1] = { text = "1. " .. (cur.name or "?"), right = cur.note and "" or "" }
    items[#items + 1] = { text = "2. " .. (cur.after.name or "?") }
    if cur.note then items[#items + 1] = { text = GRAY .. cur.note .. "|r", small = true } end
  end
end

---------------------------------------------------------------------------------------------
-- Gear near you: quest rewards you can still get around your level that are upgrades for your
-- spec, best first. Prices from Auctionator when you have it.
---------------------------------------------------------------------------------------------

function X.AHPrice(link)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not api or not link then return nil end
  local ok, v = pcall(api.GetAuctionPriceByItemLink, "SwiftLeveler", link)
  if ok and type(v) == "number" then return v end
  return nil
end

local requested = {}
function X.GearPage(items)
  local Pl = NS.Planner
  if not Pl.rewards or not next(Pl.rewards) then
    items[#items + 1] = { text = GRAY .. "Reading the quest rewards..." .. "|r" }
    Pl.BuildLookup(function() if NS.Hub.IsShown() then NS.Hub.Refresh() end end)
    return
  end
  local st = NS.Core.state
  local lvl = UnitLevel("player")
  local found, waiting = {}, 0
  local byId = {}
  for _, e in ipairs(Pl.index or {}) do byId[e.id] = e end
  for qid, list in pairs(Pl.rewards) do
    local ql = Pl.QuestLevel(qid)
    local entry = byId[qid]
    if ql and ql >= lvl - 3 and ql <= lvl + 6 and not st.done[qid] and (st.log[qid] or (entry and Pl.IsAvailable(entry, st, true))) then
      for _, item in ipairs(list) do
        local name, link = GetItemInfo(item)
        if not name then
          if not requested[item] and waiting < 40 then
            requested[item] = true
            waiting = waiting + 1
            if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
          end
        else
          local gain = NS.Extras.UpgradeGain(link)
          if gain and gain > 0 then found[#found + 1] = { item = item, link = link, gain = gain, quest = qid, level = ql } end
        end
      end
    end
  end
  table.sort(found, function(a, b) return a.gain > b.gain end)
  items[#items + 1] = { header = "Upgrades you can get from quests", right = #found .. " found" }
  if #found == 0 then
    items[#items + 1] = { text = GRAY .. (waiting > 0 and "Loading item details, open this page again in a moment." or "No upgrades from quests near your level right now.") .. "|r" }
  end
  for i, f in ipairs(found) do
    if i > 40 then break end
    local _, _, _, _, _, _, _, _, equipLoc = GetItemInfo(f.link)
    local slot = equipLoc and _G[equipLoc] or ""
    local inLog = st.log[f.quest] and (GREEN .. " (in your log)|r") or ""
    items[#items + 1] = {
      text = f.link .. "  " .. GRAY .. slot .. "|r",
      right = (f.gain < 10 and "+%.2f  ·  [%d] " or "+%.0f  ·  [%d] "):format(f.gain, f.level) .. inLog,
      link = { kind = "item", id = f.item },
      tip = "From: " .. (Pl.QuestName(f.quest) or ("quest " .. f.quest)) .. "\nScore is how much better it is than what you wear, by your spec's stat weights.\nClick to be guided to the quest.",
      onClick = function() NS.Core.SetGuide(Pl.QuestName(f.quest) or "Quest", { f.quest }) end,
    }
  end
  if waiting > 0 and #found > 0 then items[#items + 1] = { text = GRAY .. "More items are loading. Open the page again to see them.|r", small = true } end
end

-- When a quest reward or loot you just got is an upgrade, offer to put it on.
local offer
local function offerEquip(link)
  if InCombatLockdown() or SwiftLevelerDB.equipOffer == false then return end
  local gain = NS.Extras.UpgradeGain(link)
  if not gain or gain <= 0 then return end
  if not offer then
    offer = CreateFrame("Button", "SwiftLevelerEquipOffer", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    offer:SetSize(280, 40)
    offer:SetPoint("TOP", UIParent, "TOP", 0, -170)
    NS.UI.setBackdrop(offer, { 0.04, 0.06, 0.09, 0.95 }, { 0.2, 0.9, 0.4, 1 })
    offer.text = offer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    offer.text:SetPoint("CENTER")
    offer:SetScript("OnClick", function(self)
      if not InCombatLockdown() and self.link then
        local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
        if equip then pcall(equip, self.link) end
      end
      self:Hide()
    end)
    offer:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") GameTooltip:SetHyperlink(self.link) GameTooltip:Show() end)
    offer:SetScript("OnLeave", GameTooltip_Hide)
  end
  offer.link = link
  offer.text:SetText(("Upgrade: %s  " .. GREEN .. "click to wear|r"):format(link))
  offer:SetWidth(max(260, offer.text:GetStringWidth() + 30))
  offer:Show()
  C_Timer.After(20, function() if offer.link == link then offer:Hide() end end)
end

---------------------------------------------------------------------------------------------
-- Names in your language. The quest database is in English; names the game shows you (your
-- quest log, quest windows, NPCs you meet, items) are kept, so the guide uses them next time.
---------------------------------------------------------------------------------------------

local LOCALE = GetLocale and GetLocale() or "enUS"
local english = LOCALE == "enUS" or LOCALE == "enGB"

local function locTable(kind)
  db().loc = db().loc or {}
  local l = db().loc[LOCALE] or {}
  db().loc[LOCALE] = l
  l[kind] = l[kind] or {}
  return l[kind]
end

function X.Learn(kind, id, name)
  if english or not db() or not id or not name or name == "" then return end
  locTable(kind)[id] = name
end

local QDB, NDB, IDB
function X.LocName(entity, id, fallback)
  if english or not db() or SwiftLevelerDB.localNames == false then return fallback end
  if not QDB then QDB, NDB, _, IDB = NS.Planner.Entities() end
  local kind = (entity == QDB and "q") or (entity == NDB and "n") or (entity == IDB and "i")
  if not kind then return fallback end
  local l = db().loc and db().loc[LOCALE]
  return (l and l[kind] and l[kind][id]) or fallback
end

local wanted, wantQ = {}, {}
-- Ask the game for the names of quests the guide is about to show.
function X.Want(steps)
  if english or not steps then return end
  for i, s in ipairs(steps) do
    if i > 12 then break end
    if s.id and (s.kind == "pickup" or s.kind == "turnin" or s.kind == "do") and not wanted[s.id] then
      wanted[s.id] = true
      wantQ[#wantQ + 1] = s.id
    end
  end
end

local function pumpNames()
  if english or #wantQ == 0 or not db() then return end
  local id = table.remove(wantQ, 1)
  if C_QuestLog and C_QuestLog.GetTitleForQuestID then
    local ok, title = pcall(C_QuestLog.GetTitleForQuestID, id)
    if ok and title and title ~= "" then X.Learn("q", id, title) return end
    if C_QuestLog.RequestLoadQuestByID then pcall(C_QuestLog.RequestLoadQuestByID, id) end
  end
end

local function npcIdOf(unit)
  local guid = UnitGUID and NS.Open(UnitGUID(unit))
  if type(guid) ~= "string" then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Creature" then return tonumber(id) end
end

local function learnUnit(unit)
  if english then return end
  local id = npcIdOf(unit)
  local name = NS.Open(UnitName(unit))
  if id and name then X.Learn("n", id, name) end
end

---------------------------------------------------------------------------------------------
-- The zone route: a written order of zones for your faction. The planner still picks the best
-- quests, but keeps you in the route's zones for your level and sends you on to the next one.
---------------------------------------------------------------------------------------------

local ZONES = {
  H = {
    { 1411, 1, 10, race = { Orc = true, Troll = true } }, { 1412, 1, 10, race = { Tauren = true } }, { 1420, 1, 10, race = { Scourge = true, Undead = true } },
    { 1413, 10, 20 }, { 1421, 10, 20, race = { Scourge = true, Undead = true } }, { 1442, 15, 25 }, { 1440, 18, 30 }, { 1424, 20, 30 },
    { 1441, 25, 35 }, { 1417, 30, 40 }, { 1443, 30, 40 }, { 1434, 30, 45 }, { 1445, 35, 45 }, { 1418, 35, 45 },
    { 1435, 35, 45 }, { 1446, 40, 50 }, { 1444, 40, 50 }, { 1425, 40, 50 }, { 1427, 43, 50 }, { 1447, 45, 55 },
    { 1449, 48, 55 }, { 1448, 48, 55 }, { 1428, 50, 58 }, { 1422, 51, 58 }, { 1423, 53, 60 }, { 1452, 53, 60 }, { 1451, 55, 60 },
  },
  A = {
    { 1429, 1, 10, race = { Human = true } }, { 1426, 1, 10, race = { Dwarf = true, Gnome = true } }, { 1438, 1, 10, race = { NightElf = true } },
    { 1436, 10, 20, race = { Human = true } }, { 1432, 10, 20, race = { Dwarf = true, Gnome = true } }, { 1439, 10, 20, race = { NightElf = true } },
    { 1433, 15, 25 }, { 1440, 20, 30 }, { 1431, 18, 30 }, { 1437, 20, 30 }, { 1424, 20, 30 },
    { 1441, 25, 35 }, { 1417, 30, 40 }, { 1443, 30, 40 }, { 1434, 30, 45 }, { 1445, 35, 45 }, { 1418, 35, 45 },
    { 1435, 35, 45 }, { 1446, 40, 50 }, { 1444, 40, 50 }, { 1425, 40, 50 }, { 1427, 43, 50 }, { 1447, 45, 55 },
    { 1449, 48, 55 }, { 1448, 48, 55 }, { 1419, 45, 55 }, { 1428, 50, 58 }, { 1422, 51, 58 }, { 1423, 53, 60 }, { 1452, 53, 60 }, { 1451, 55, 60 },
  },
}
X.ZONES = ZONES

local function routeZones()
  local faction = UnitFactionGroup("player") == "Alliance" and "A" or "H"
  local _, race = UnitRace("player")
  local out = {}
  for _, z in ipairs(ZONES[faction]) do
    if not z.race or z.race[race or ""] then out[#out + 1] = z end
  end
  return out
end

-- Zones the route has for your level now: a set of map ids, and the first of them.
function X.ZoneFocus(level)
  if not SwiftLevelerCharDB or not SwiftLevelerCharDB.zoneRoute then return nil end
  local set, first = {}, nil
  local n = 0
  for _, z in ipairs(routeZones()) do
    if level >= z[2] - 1 and level < z[3] - 1 then
      set[z[1]] = true
      first = first or z[1]
      n = n + 1
      if n >= 2 then break end
    end
  end
  if not first then return nil end
  return set, first
end

function X.ZonesPage(items)
  local on = SwiftLevelerCharDB.zoneRoute
  local lvl = UnitLevel("player")
  local set = X.ZoneFocus(lvl) or {}
  items[#items + 1] = { header = "Zone route", right = on and (GREEN .. "on|r") or (GRAY .. "off|r") }
  items[#items + 1] = {
    text = GOLD .. (on and "Stop following the zone route" or "Follow the zone route") .. "|r",
    tip = "The usual zone order for your faction. The guide still picks the best quests, but keeps you in the zones for your level and takes you to the next zone when they're done.",
    onClick = function()
      SwiftLevelerCharDB.zoneRoute = not SwiftLevelerCharDB.zoneRoute
      NS.Core.Replan(true)
      NS.Hub.Refresh()
    end,
  }
  local here = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _, z in ipairs(routeZones()) do
    local info = C_Map.GetMapInfo(z[1])
    local mark = ""
    if on and set[z[1]] then mark = GREEN .. "  < now|r" end
    if here == z[1] then mark = mark .. BLUE .. "  (you're here)|r" end
    local done = lvl >= z[3]
    items[#items + 1] = {
      text = (done and GRAY or "") .. (info and info.name or ("Zone " .. z[1])) .. (done and "|r" or "") .. mark,
      right = ("%d-%d"):format(z[2], z[3]),
      onClick = function()
        local p = NS.Planner.ZoneLevels and nil
        local pt
        local ok, cont, w = pcall(C_Map.GetWorldPosFromMapPos, z[1], CreateVector2D(0.5, 0.5))
        if ok and cont and w then pt = { c = cont, x = w.x, y = w.y, m = z[1], mx = 0.5, my = 0.5 } end
        if pt then NS.Core.GoToPoint(pt, info and info.name or "Zone") end
      end,
    }
  end
end

---------------------------------------------------------------------------------------------
-- Sharing: your measured quest times as text to paste on GitHub or to a friend, and importing
-- times or community guides from such text.
---------------------------------------------------------------------------------------------

local dialog
local function textDialog(title, hint, text, onAccept)
  if not dialog then
    dialog = CreateFrame("Frame", "SwiftLevelerTextDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    dialog:SetSize(520, 300)
    dialog:SetPoint("CENTER")
    dialog:SetFrameStrata("DIALOG")
    dialog:EnableMouse(true)
    dialog:SetMovable(true)
    dialog:SetClampedToScreen(true)
    dialog:RegisterForDrag("LeftButton")
    dialog:SetScript("OnDragStart", dialog.StartMoving)
    dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
    NS.UI.setBackdrop(dialog, { 0.035, 0.045, 0.065, 0.97 }, { 0.2, 0.6, 0.9, 1 })
    tinsert(UISpecialFrames, "SwiftLevelerTextDialog")
    dialog.title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    dialog.title:SetPoint("TOPLEFT", 12, -10)
    dialog.hint = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dialog.hint:SetPoint("TOPLEFT", 12, -32)
    dialog.hint:SetPoint("RIGHT", -30, 0)
    dialog.hint:SetJustifyH("LEFT")
    local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    local scroll = CreateFrame("ScrollFrame", nil, dialog, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -60)
    scroll:SetPoint("BOTTOMRIGHT", -30, 44)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetFontObject("ChatFontNormal")
    box:SetWidth(470)
    box:SetAutoFocus(true)
    box:SetScript("OnEscapePressed", function() dialog:Hide() end)
    scroll:SetScrollChild(box)
    dialog.box = box
    dialog.ok = NS.UI.FlatButton(dialog, "Import", 100)
    dialog.ok:SetPoint("BOTTOMRIGHT", -12, 10)
  end
  dialog.title:SetText("|cff33ccffSwift Leveler|r " .. title)
  dialog.hint:SetText(hint)
  dialog.box:SetText(text or "")
  dialog.ok:SetShown(onAccept ~= nil)
  dialog.ok:SetScript("OnClick", function() if onAccept then onAccept(dialog.box:GetText() or "") end dialog:Hide() end)
  dialog:Show()
  dialog.box:SetFocus()
  if text and text ~= "" then dialog.box:HighlightText() end
end
X.TextDialog = textDialog

function X.ShareTimes()
  local parts = {}
  for id, secs in pairs(db().questTimes or {}) do parts[#parts + 1] = id .. "=" .. secs end
  table.sort(parts)
  local text = "SLT1:" .. table.concat(parts, ",")
  textDialog("share quest times", ("%d quest times. Press Ctrl+C, then paste them in a new GitHub issue (Share quest times) or send them to a friend."):format(#parts), text)
end

local function importTimes(text)
  local body = text:match("SLT1:([%d=,]+)")
  if not body then return 0 end
  db().sharedTimes = db().sharedTimes or {}
  local n = 0
  for id, secs in body:gmatch("(%d+)=(%d+)") do
    id, secs = tonumber(id), tonumber(secs)
    if id and secs and secs > 10 and secs < 5400 then
      local old = db().sharedTimes[id]
      db().sharedTimes[id] = old and floor((old + secs) / 2) or secs
      n = n + 1
    end
  end
  return n
end

-- Community guide text: a title line, then one line per stop: "quest 1234" or
-- "map 1413 52.1 30.4 Text for the stop" (kill/loot/level goals as in SwiftLevelerAPI).
local function importGuide(text)
  local name = text:match("^%s*[Gg]uide:%s*([^\n]+)")
  if not name then return nil end
  local quests, points = {}, {}
  for line in text:gmatch("[^\n]+") do
    local q = line:match("^%s*quest%s+(%d+)")
    if q then quests[#quests + 1] = tonumber(q) end
    local m, x, y, label = line:match("^%s*map%s+(%d+)%s+([%d%.]+)%s+([%d%.]+)%s*(.*)$")
    if m then points[#points + 1] = { map = tonumber(m), x = tonumber(x), y = tonumber(y), text = label ~= "" and label or nil } end
  end
  if #quests == 0 and #points == 0 then return nil end
  db().importedGuides = db().importedGuides or {}
  db().importedGuides[name] = { name = name, quests = #quests > 0 and quests or nil, points = #points > 0 and points or nil }
  if SwiftLevelerAPI and SwiftLevelerAPI.RegisterGuide then pcall(SwiftLevelerAPI.RegisterGuide, db().importedGuides[name]) end
  return name, #quests + #points
end

function X.Import()
  textDialog("import", "Paste a recorded guide (SLG1:...), shared quest times (SLT1:...) or a guide (first line \"Guide: name\", then lines like \"quest 1234\" or \"map 1413 52.1 30.4 Talk to Gornek\").", "", function(text)
    if text:find("SLG1:", 1, true) and X.ImportGuideText then
      local count = 0
      for chunk in text:gmatch("SLG1:[^%s]+") do if X.ImportGuideText(chunk) then count = count + 1 end end
      if count > 0 then msg(("Added %d recorded guide(s). Find them under Guides, Guides from real play."):format(count)) return end
    end
    local n = importTimes(text)
    if n > 0 then msg(("Imported %d quest times. The planner uses them for quests you haven't timed yourself."):format(n)) return end
    local name, count = importGuide(text)
    if name then msg(("Added the guide |cffffd100%s|r (%d stops). Find it under Guides, Community guides."):format(name, count)) return end
    if NS.GuideImport and NS.GuideImport.Preview(text) then return end
    msg("That text isn't quest times or a guide I can read.")
  end)
end

---------------------------------------------------------------------------------------------
-- Safety warnings: before selling or deleting an item a quest in your log still needs, and the
-- time left on timed quests. Also instance resets (5 an hour).
---------------------------------------------------------------------------------------------

local function questNeeds(itemID)
  if not itemID then return nil end
  local st = NS.Core and NS.Core.state
  if not st then return nil end
  local Pl = NS.Planner
  for qid in pairs(st.log or {}) do
    local objs = Pl.get and Pl.get(select(1, Pl.Entities()), qid, "objectives")
    local items = type(objs) == "table" and objs[3]
    if type(items) == "table" then
      for _, it in pairs(items) do
        if type(it) == "table" and it[1] == itemID then return qid end
      end
    end
    local start = Pl.get and Pl.get(select(1, Pl.Entities()), qid, "sourceItemId")
    if start == itemID then return qid end
  end
end
X.QuestNeeds = questNeeds

local function itemIdOf(link) return link and tonumber(link:match("item:(%d+)")) end

local function hookWarnings()
  if StaticPopupDialogs and StaticPopupDialogs.DELETE_ITEM and hooksecurefunc then
    hooksecurefunc("StaticPopup_Show", function(which)
      if which ~= "DELETE_ITEM" and which ~= "DELETE_GOOD_ITEM" and which ~= "DELETE_QUEST_ITEM" then return end
      local _, id, link = GetCursorInfo()
      local q = questNeeds(id or itemIdOf(link))
      if q then msg(RED .. "Careful:|r that item is needed for " .. GOLD .. (NS.Planner.QuestName(q) or "a quest") .. "|r in your log.") end
    end)
  end
  if hooksecurefunc and C_Container and C_Container.UseContainerItem then
    hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot)
      if not (MerchantFrame and MerchantFrame:IsShown()) then return end
      local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
      local q = info and questNeeds(info.itemID)
      if q then msg(RED .. "You just sold an item needed for|r " .. GOLD .. (NS.Planner.QuestName(q) or "a quest") .. "|r. Buy it back from the vendor's Buyback tab.") end
    end)
  end
end

function X.TimedNote()
  local st = NS.Core and NS.Core.state
  if not st or not C_QuestLog or not C_QuestLog.GetTimeAllowed then return nil end
  local best
  for qid in pairs(st.log or {}) do
    local ok, total, elapsed = pcall(C_QuestLog.GetTimeAllowed, qid)
    if ok and total and elapsed and total > 0 then
      local left = total - elapsed
      if left > 0 and (not best or left < best.left) then best = { id = qid, left = left } end
    end
  end
  if best then return ("Timed quest: %s, %s left."):format(st.log[best.id] and st.log[best.id].title or "?", clock(best.left)) end
end

local entries = {}
local function instanceEntered()
  local inInstance, kind = IsInInstance()
  if not inInstance or (kind ~= "party" and kind ~= "raid") then return end
  local t = now()
  local name = GetInstanceInfo and GetInstanceInfo() or "?"
  if entries[#entries] and t - entries[#entries].t < 60 and entries[#entries].name == name then return end
  entries[#entries + 1] = { t = t, name = name }
  local n = 0
  for _, e in ipairs(entries) do if t - e.t < 3600 then n = n + 1 end end
  if n >= 4 then msg(("You've entered %d instances in the last hour. The limit is 5."):format(n)) end
end

---------------------------------------------------------------------------------------------
-- XP waiting: what turning in your finished quests would give.
---------------------------------------------------------------------------------------------

function X.ReadyXP()
  local st = NS.Core and NS.Core.state
  if not st or not st.log then return 0, 0 end
  local total, n = 0, 0
  for qid, e in pairs(st.log) do
    if e.complete then
      local xp = NS.Planner.QuestXP and NS.Planner.QuestXP(qid, st.level) or 0
      total, n = total + (xp or 0), n + 1
    end
  end
  return total, n
end

---------------------------------------------------------------------------------------------
-- Wyvern Run: a little game for long flights. Move with the mouse, dodge the storm clouds and
-- catch the coins. Best score is kept.
---------------------------------------------------------------------------------------------

local game
local W, Hh = 360, 220

local function newGame()
  local g = game
  g.y, g.score, g.speed, g.t, g.over, g.spawn = Hh / 2, 0, 120, 0, false, 0
  for _, o in ipairs(g.objs) do o.tex:Hide() o.live = false end
  g.status:SetText("")
end

local function gameTick(self, elapsed)
  local g = game
  if g.over then return end
  elapsed = min(elapsed, 0.05)
  g.t = g.t + elapsed
  g.speed = 120 + g.t * 6
  -- Follow the mouse up and down.
  local _, cy = GetCursorPosition()
  local s = self:GetEffectiveScale()
  local bottom = self:GetBottom() or 0
  local want = cy / s - bottom
  if want > 0 and want < Hh then g.y = g.y + (want - g.y) * min(1, elapsed * 10) end
  g.y = max(14, min(Hh - 14, g.y))
  g.me:SetPoint("CENTER", self, "BOTTOMLEFT", 50, g.y)
  g.spawn = g.spawn - elapsed
  if g.spawn <= 0 then
    g.spawn = max(0.35, 1.1 - g.t * 0.02)
    for _, o in ipairs(g.objs) do
      if not o.live then
        o.live = true
        o.coin = math.random() < 0.35
        o.x, o.y = W + 20, math.random(16, Hh - 16)
        o.tex:SetTexture(o.coin and "Interface\\Icons\\INV_Misc_Coin_01" or "Interface\\Icons\\Spell_Nature_StormReach")
        o.tex:Show()
        break
      end
    end
  end
  for _, o in ipairs(g.objs) do
    if o.live then
      o.x = o.x - g.speed * elapsed
      o.tex:SetPoint("CENTER", self, "BOTTOMLEFT", o.x, o.y)
      if o.x < -20 then o.live = false o.tex:Hide()
      elseif abs(o.x - 50) < 20 and abs(o.y - g.y) < 20 then
        if o.coin then
          g.score = g.score + 10
          o.live = false o.tex:Hide()
        else
          g.over = true
          local best = SwiftLevelerDB.gameBest or 0
          if g.score > best then SwiftLevelerDB.gameBest = g.score best = g.score end
          g.status:SetText(("Crashed!  Score %d  ·  Best %d\nClick to fly again"):format(g.score, best))
        end
      end
    end
  end
  if not g.over then g.score = g.score + elapsed * 2 end
  g.scoreText:SetText(("Score %d   Best %d"):format(g.score, SwiftLevelerDB.gameBest or 0))
end

function X.Game(show)
  if not game then
    local f = CreateFrame("Frame", "SwiftLevelerGame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(W, Hh)
    f:SetPoint("CENTER", 0, 120)
    f:SetFrameStrata("HIGH")
    f:SetClipsChildren(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    NS.UI.setBackdrop(f, { 0.05, 0.08, 0.14, 0.92 }, { 0.2, 0.6, 0.9, 1 })
    tinsert(UISpecialFrames, "SwiftLevelerGame")
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 8, -6)
    title:SetText("|cff33ccffWyvern Run|r  " .. GRAY .. "move with the mouse|r")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    game = { frame = f, objs = {} }
    game.scoreText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    game.scoreText:SetPoint("TOPRIGHT", -30, -8)
    game.status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    game.status:SetPoint("CENTER")
    game.me = f:CreateTexture(nil, "ARTWORK")
    game.me:SetSize(28, 28)
    local horde = UnitFactionGroup("player") ~= "Alliance"
    game.me:SetTexture(horde and "Interface\\Icons\\Ability_Mount_Wyvern_01" or "Interface\\Icons\\Ability_Mount_Gryphon_01")
    for i = 1, 14 do
      local t = f:CreateTexture(nil, "ARTWORK")
      t:SetSize(26, 26)
      t:Hide()
      game.objs[i] = { tex = t }
    end
    f:SetScript("OnUpdate", NS.Guard("game", gameTick, 1))
    f:SetScript("OnMouseUp", function() if game.over then newGame() end end)
    newGame()
  end
  if show == false then game.frame:Hide() return end
  if game.frame:IsShown() and show == nil then game.frame:Hide() return end
  newGame()
  game.frame:Show()
end

---------------------------------------------------------------------------------------------
-- What's new, and the game's addon drawer.
---------------------------------------------------------------------------------------------

X.NEWS = {
  ["2.7.5"] = {
    "Clearer quest card: one plain sentence says what to do now (\"Click the Locked ball and chain to rescue Drull.\", \"Kill Bristleback Geomancers (8 more).\"), then the checklist, the quest's own words, and one small line with the step, the chain and where to hand it in.",
    "The quest giver you're heading to gets a big red glowing ! (or ? to hand in) over their head once you're close. Settings, Quests to turn it off.",
    "Quest tracker follows the guide: its current step and the next ones on top, in the guide's order, then your other quests.",
    "Grind spots: when quests run short, the guide card suggests the best mobs nearby with XP per hour and the time to your next level (/sl grind to go there, or the Grind spots page).",
    "XP per hour by zone and hub on the Stats page, and the guide window says how this session compares with your usual pace.",
    "Quests the data has no spot for learn one: where you make progress is remembered and used next time (on every character).",
    "Class quests (pets, spells, class items) come up as soon as you can take them.",
    "Quick setup for new players: three questions and a short tour (/sl quicksetup to see it again). New keys: show the current step on the map, fold the tracker, go to the best grind spot.",
    "The ! report now includes what the guide and the arrow were doing. /sl perf shows what the addon costs. Tracker words in German, French, Spanish, Portuguese and Russian.",
    "New quest tracker in place of Questie's: what's left on every quest with distance and a little direction arrow, grouped as Now (your current quest, in red), Hand in now, Here, This zone, other zones and gray quests (folded). Bigger, bold text (Small, Normal or Large in Settings, Screen & maps). Click a quest to follow it, an objective to open the map with every spot for it marked in red and the arrow pointing there, the hand-in line to go to the quest giver; Shift-click links it, right-click to skip, open in the log or abandon. Quest item buttons beside quests that need one. \"worth it\" marks the best XP for your time. Questie's own tracker is switched off while ours is on (it asks to reload once). Settings, Screen & maps to switch back.",
    "Quest card shows where you are in the quest: Step 2 of 3 (pick up, do it, hand in), the part of its chain, the objective the arrow is taking you to with how many are left, and who to hand it in to and where. Picking up shows what the quest will ask; handing in shows the next part of the chain. Settings, Quests to turn it off.",
    "Ground arrow in cities, caves and buildings: it follows ramps and stairs that pass over another floor (it used to think you were still on the floor below), stays on your loop of a spiral stair, and never points at your feet.",
    "Getting out of a city is smooth: drops on the way (off a ledge, down a shaft) point you over the edge with \"Jump down here\", lifts say \"Take the lift up/down\", and floor changes say \"Go up in 20 yd\" or \"It's upstairs\".",
    "When you end up on another floor than the walk (a roof, a ledge, a fall), a new walk is worked out from where you are, even if you stand still.",
    "Import a guide (Guides page): paste a leveling guide from a website (Guidelime, RestedXP-style text or plain steps like \"Accept Raptor Thieves\") and follow it step by step. A second option next to our own guides; quests your race or class can't take are passed over.",
    "Imported guides: right-click one to Follow, Rename or Delete it (Delete asks first). With more than 5 imported guides a search box appears: type a name, a zone or a level. More than 3 fold into one row: click \"Imported guides\" to open or close the list (the one you're following stays in view). \"Delete all imported guides\" at the bottom of the open list clears them all (asks first).",
    "Guide files: put .txt or .lua guides in a \"Swift Leveler Guides\" folder next to your Interface folder and run the \"Add my guides\" helper (on the Swift Leveler GitHub page; CurseForge doesn't allow helper programs in addons), then /reload. Installed Guidelime guide packs are picked up too.",
    "Simpler Settings in pages, a Settings button on the Guides page, the Guides page cut down to the speed-leveling and class guides, a resizable guide window and a Reload button.",
  },
  ["2.7.4"] = {
    "Hub loops, like speed-levelling guides: take every good quest at a hub, do them in one planned loop (the shortest order through their spots), hand them in together, then go to the best next hub (Settings: Quest in hub loops).",
    "The quest you're on is marked in the Questie Tracker with a gold band (Settings: Mark the quest I'm on in the Questie Tracker).",
    "The arrow knows which floor you're on (Forever doesn't tell addons your height, so it follows the ground under you as you walk) and which floor the quest giver or object is on, so walks in caves, buildings and cities end on the right floor.",
    "The arrow follows the walking route much more steadily: it slides round corners, looks ahead to where you can walk straight, catches up when a new route arrives late, and never aims at your feet.",
  },
  ["2.7.3"] = {
    "A steadier arrow: it slides along the walking route instead of hopping from corner to corner, looks ahead to the furthest point you can walk to in a straight line, straightens the route's zigzags, and keeps to your own floor (caves under you, bridges over you).",
    "Caves without their own map (like the Wailing Caverns' outer cave): a spot down in the cave under a hill is reached through the cave's mouth, not on top of the hill.",
    "No more getting stuck at a quest giver that isn't there: after 20 seconds near it without the quest, the guide moves on (and tries again when you level up).",
  },
  ["2.7.2"] = {
    "Fixed Lookup: clicking a quest always guides you now (its first quest, its quest giver, or on another continent), and says why when it can't be taken yet.",
    "Caves: a stop inside a cave is reached through the cave's entrance, not over the hill on top of it.",
  },
  ["2.7.1"] = {
    "Faster route: quests now count the XP of the mobs you kill for them, and rested XP (which doubles kill XP, not quest XP) makes kill quests rank higher while you're rested.",
    "Quests whose areas overlap are done in one trip; the guide window says what else to do there.",
  },
  ["2.7.0"] = {
    "Auto accept takes only quests on the guide (the fastest ones for your level). Others you can still accept yourself.",
    "Quests that aren't worth it any more (gray, little XP, leading nowhere) are listed at login and level up to drop in one click (/sl cleanup); or let it drop them by itself in settings.",
    "The guide window spells out what to do: Kill, Loot or Use, how many are left, and a tick for what's done.",
    "Reaching a quest area shows what to do there in big letters in the middle of the screen.",
  },
  ["2.6.8"] = {
    "On a flight path the ground line and the arrow go away; they come back when you land.",
  },
  ["2.6.7"] = {
    "Fixed: the world map pin drifted away from your stop when the map was zoomed; it now sits exactly on it at every zoom.",
    "Map pins keep their size on OpenMap's stitched map and show above its art.",
  },
  ["2.6.6"] = {
    "Quest objectives point to the middle of the area where the mobs or items are, and the map pin stays put instead of hopping between single spawns.",
    "The world map shades the whole objective area.",
    "The map pin, path and area show on OpenMap's stitched world map too, above its map art.",
  },
  ["2.6.5"] = {
    "Moves on to the next stop within about a second after you loot, pick up, accept or hand in, instead of up to several seconds.",
  },
  ["2.6.4"] = {
    "At a quest's objectives the ground line steps aside so only the marked targets show; it comes back when you leave the area (setting: Hide the line at quest objectives).",
  },
  ["2.6.3"] = {
    "Setup check at login: switches on what Swift Leveler needs (QuestieDB, walking routes, enemy name plates) and warns about addons that get in the way, with one-click fixes (/sl check).",
  },
  ["2.6.2"] = {
    "Swift Leveler's own ground line is on by default, also when another addon uses /path (Shortest Path Forever only if you turn it on).",
    "/sl why tells you why the ground line isn't showing.",
    "Skin, colours and opacity work with EllesmereUI installed; menus stay solid.",
    "Swift Leveler loads without QuestieDB and says how to get it; it warns when walking-route folders are missing.",
  },
  ["2.6.1"] = {
    "The ground line now fits every screen: any resolution, ultrawide, 4K, UI scale, and UIs that move or rescale the game's interface.",
    "It follows your field of view and over-the-shoulder camera; in first person the arrow takes over.",
    "Line too high or too low for your camera? Settings > Line height, or /sl tilt.",
    "Windows that end up off screen after a resolution change come back, and big windows shrink to fit small screens.",
    "On pixel-perfect UIs (tiny text at 1440p/4K) the windows grow to the usual size; /sl scale sets your own.",
  },
  ["2.6.0"] = {
    "Guides from real play: your leveling is recorded as you go and can be saved as a guide for your race (Guides page).",
    "Share a recorded guide with /sl share guide; friends paste it in /sl import.",
    "Freedoom Arcade by petllama now comes with Swift Leveler: /sl freedoom on long flights.",
    "Zone pictures from the game's own maps behind the zone banner.",
    "/sl record shows what has been recorded so far.",
  },
  ["2.5.0"] = {
    "Flight paths you don't have yet: the guide sends you to pick them up when you're close.",
    "Shopping page: quest items to buy at the auction house (Auctionator prices) and your next crafting materials, as an Auctionator list.",
    "Restocking: a button at vendors for the best food, drink and ammo for your level, and a note when you're low near an inn.",
    "Party panel: party members' levels, what they're doing and quests you share.",
    "Dungeon runs: time and XP per run, on the Stats page. Settings profiles on the Alts page.",
    "Finished quests' XP on the XP bar, a disenchant button for enchanters, new trainer spells by name on level up.",
    "Banks, auction houses and mailboxes on the map; Ember colours; /sl keys for quick key binding.",
    "Quest names in your language are read from the game in the background.",
  },
  ["2.4.0"] = {
    "Gear scores from ForeverLevelingBiS when you have it, or from a Pawn scale you import (/sl pawn).",
    "Quest items glow in your bags, in the game's bags and in Baganator.",
    "Swift quest tracker: your quests in the order the guide will do them (/sl tracker).",
    "Zone banner with the zone's levels, your quests there and the zone route.",
    "Your race's written route is worked out on its own, ready in Guides.",
    "Also new since 2.2: alts page, boat and zeppelin times, gear page, zone route, names in your language, sharing, warnings and Wyvern Run.",
  },
  ["2.3.0"] = {
    "Alts page: every character's level, rested XP by now, gold, zone, professions and next step.",
    "Boat and zeppelin times: learned from your trips and shared with guild and party; a warning 30 s before it leaves.",
    "Gear page: quest rewards near your level that are upgrades for your spec, best first, and an offer to wear upgrades.",
    "Zone route: follow the usual zone order for your faction while the guide still picks the best quests.",
    "Names in your language, learned from what the game shows you.",
    "Share and import quest times and community guides.",
    "Warnings before selling or deleting quest items, timed quests, and the 5 instances an hour limit.",
    "Wyvern Run, a small game for long flights.",
  },
}

local function whatsNew(version)
  if NS.WhatsNew and NS.WhatsNew.Show(version) then SwiftLevelerDB.seenNews = version return end
  local news = X.NEWS[version]
  if not news or (SwiftLevelerDB.seenNews or "") == version then return end
  SwiftLevelerDB.seenNews = version
  textDialog("what's new in " .. version, "Thanks for using Swift Leveler.", "- " .. table.concat(news, "\n- "))
end

function SwiftLeveler_OnAddonCompartmentClick(_, button)
  if button == "RightButton" then
    if NS.Settings and NS.Settings.Toggle then NS.Settings.Toggle() end
  elseif IsShiftKeyDown() then
    NS.Hub.Toggle()
  elseif SlashCmdList and SlashCmdList.SWIFTLEVELER then
    SlashCmdList.SWIFTLEVELER("")
  end
end
function SwiftLeveler_OnAddonCompartmentEnter(_, frame)
  GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
  GameTooltip:SetText("|cff33ccffSwift|r Leveler")
  GameTooltip:AddLine("Click: show or hide the guide", 1, 1, 1)
  GameTooltip:AddLine("Shift-click: guides and pages", 1, 1, 1)
  GameTooltip:AddLine("Right-click: settings", 1, 1, 1)
  GameTooltip:Show()
end
function SwiftLeveler_OnAddonCompartmentLeave() GameTooltip:Hide() end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "ZONE_CHANGED_NEW_AREA",
  "PLAYER_UPDATE_RESTING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "GOSSIP_SHOW", "PLAYER_TARGET_CHANGED",
  "UPDATE_MOUSEOVER_UNIT", "CHAT_MSG_ADDON", "PLAYER_ENTERING_WORLD", "CHAT_MSG_LOOT", "QUEST_DATA_LOAD_RESULT", "PLAYER_CONTROL_LOST" }) do
  pcall(ev.RegisterEvent, ev, e)
end

local saveAt = 0
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
  if not SwiftLevelerDB then return end
  if event == "PLAYER_LOGIN" then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    hookWarnings()
    C_Timer.After(5, X.SaveAlt)
    if C_Timer.NewTicker then
      C_Timer.NewTicker(1, function() pcall(transportTick) end)
      C_Timer.NewTicker(0.25, function() pcall(pumpNames) end)
    end
    C_Timer.After(8, function() if NS.Assist and NS.Assist.VERSION then whatsNew(NS.Assist.VERSION) end end)
  elseif event == "PLAYER_LOGOUT" then
    X.SaveAlt()
  elseif event == "PLAYER_LEVEL_UP" or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_UPDATE_RESTING" or event == "PLAYER_MONEY" then
    if GetTime() > saveAt then saveAt = GetTime() + 10 C_Timer.After(1, X.SaveAlt) end
  elseif event == "PLAYER_ENTERING_WORLD" then
    instanceEntered()
  elseif event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
    local id = GetQuestID and GetQuestID()
    if id and id > 0 and GetTitleText then X.Learn("q", id, GetTitleText()) end
    learnUnit("npc")
  elseif event == "GOSSIP_SHOW" then
    learnUnit("npc")
  elseif event == "PLAYER_TARGET_CHANGED" then
    learnUnit("target")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    learnUnit("mouseover")
  elseif event == "QUEST_DATA_LOAD_RESULT" then
    if a1 and NS.Core.QuestLoaded then NS.Core.QuestLoaded(a1, a2) end
    if a2 and a1 and C_QuestLog.GetTitleForQuestID then
      local ok, title = pcall(C_QuestLog.GetTitleForQuestID, a1)
      if ok and title then X.Learn("q", a1, title) end
    end
  elseif event == "CHAT_MSG_LOOT" then
    local full = a1 and a1:match("(|c%x+|Hitem:.-|h.-|h|r)")
    local mine = false
    for _, pat in ipairs({ LOOT_ITEM_SELF, LOOT_ITEM_PUSHED_SELF, LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM_PUSHED_SELF_MULTIPLE }) do
      local head = type(pat) == "string" and pat:match("^(.-)%%s")
      if head and head ~= "" and a1:sub(1, #head) == head then mine = true end
    end
    if full and mine then C_Timer.After(0.5, function() offerEquip(full) end) end
  elseif event == "CHAT_MSG_ADDON" and a1 == PREFIX then
    local key, t, ride = (a2 or ""):match("^dep|(.+)|(%d+)|(%d+)$")
    if key and a4 ~= UnitName("player") then addDeparture(key, tonumber(t), tonumber(ride)) end
  elseif event == "PLAYER_CONTROL_LOST" then
    C_Timer.After(1.5, function()
      if UnitOnTaxi and NS.Open(UnitOnTaxi("player")) and SwiftLevelerDB.gameOnFlights ~= false then
        msg("Long flight? Type |cffffd100/sl play|r for Wyvern Run" .. ((X.HasDoom and X.HasDoom()) and " or |cffffd100/sl freedoom|r for Freedoom Arcade." or "."))
      end
    end)
  end
end)

-- For tests.
X._tick = transportTick
X._importTimes = importTimes
X._importGuide = importGuide
X._gameTick = function(e) if game then gameTick(game.frame, e) end end
X._gameScore = function() return game and game.score or 0 end

-- Hub pages.
NS.Hub.AddSection("alts", "Alts", X.AltsPage)
NS.Hub.AddSection("gear", "Gear", X.GearPage)
NS.Hub.AddSection("travel", "Travel", X.TravelPage)
NS.Hub.AddSection("zones", "Zone route", X.ZonesPage)
