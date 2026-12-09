-- Swift Leveler: learning and helpers.
--  * Learned quest spots: where you made progress on a quest's objectives is remembered, so a
--    quest the data has no spot for gets one (shared by all your characters).
--  * XP per hour by zone and by hub (the part of the zone you're in), and how this session
--    compares with your usual pace.
--  * Grind spots: when quests run short, the best mobs nearby with XP per hour and the time to
--    your next level.
--  * First-run setup: three questions and a short tour.
--  * /sl perf: what the addon costs (memory, and milliseconds per call of its busiest parts).

local ADDON, NS = ...
local G = {}
NS.Growth = G
NS_SwiftLevelerGrowth = G   -- for Bindings.xml

local GOLD, DIM, GREEN = "|cffffd100", "|cff8899aa", "|cff33ff66"
local function msg(t) NS.Core.msg(t) end
local function db() return SwiftLevelerDB end

---------------------------------------------------------------------------------------------
-- Learned quest spots
---------------------------------------------------------------------------------------------

local progress = {}   -- quest id -> objective counts, to see what just went up

local function spots()
  db().learnedSpots = db().learnedSpots or {}
  return db().learnedSpots
end

local function learn(id, objText, pos)
  local list = spots()[id] or {}
  spots()[id] = list
  local P = NS.Planner
  for _, s in ipairs(list) do
    if s.c == pos.c and math.abs(s.x - pos.x) < 30 and math.abs(s.y - pos.y) < 30 then
      s.n = (s.n or 1) + 1
      return
    end
  end
  if #list >= 25 then table.remove(list, 1) end
  list[#list + 1] = { c = pos.c, x = math.floor(pos.x), y = math.floor(pos.y), m = pos.m, mx = pos.mx, my = pos.my, o = objText, n = 1 }
end

local function checkProgress()
  local st = NS.Core.state
  if not (st and st.log) then return end
  local pos = NS.Core.PlayerPoint and NS.Core.PlayerPoint()
  for id in pairs(st.log) do
    local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
    if objs then
      local old = progress[id]
      local now = {}
      for i, o in ipairs(objs) do
        now[i] = o.numFulfilled or 0
        if old and old[i] and now[i] > old[i] and pos then learn(id, o.text, pos) end
      end
      progress[id] = now
    end
  end
end

-- For the planner: the spots learned for a quest, as points.
function NS.Planner.LearnedPoints(id, openTexts)
  local list = spots()[id]
  if not list or #list == 0 then return nil end
  local out = {}
  for _, s in ipairs(list) do
    local use = true
    if openTexts and s.o then
      use = false
      local name = s.o:gsub("%s*:%s*%d+%s*/%s*%d+%s*$", ""):lower()
      for _, t in ipairs(openTexts) do if t:lower():find(name, 1, true) then use = true break end end
    end
    if use then
      out[#out + 1] = { pt = { c = s.c, x = s.x, y = s.y, m = s.m, mx = s.mx, my = s.my }, label = "Where you made progress", learned = true }
    end
  end
  return out
end

---------------------------------------------------------------------------------------------
-- XP per hour by zone and hub
---------------------------------------------------------------------------------------------

local lastXP, lastMax, lastLevel
local function stats()
  local c = SwiftLevelerCharDB
  c.xpStats = c.xpStats or { zones = {}, hubs = {}, xp = 0, secs = 0 }
  return c.xpStats
end

local function here()
  local zone = (GetRealZoneText and GetRealZoneText()) or "?"
  local sub = (GetSubZoneText and GetSubZoneText()) or ""
  return zone, sub ~= "" and (zone .. ": " .. sub) or zone
end

local function addXP(amount)
  if amount <= 0 then return end
  local s = stats()
  local zone, hub = here()
  s.xp = s.xp + amount
  s.zones[zone] = s.zones[zone] or { xp = 0, secs = 0 }
  s.zones[zone].xp = s.zones[zone].xp + amount
  s.hubs[hub] = s.hubs[hub] or { xp = 0, secs = 0 }
  s.hubs[hub].xp = s.hubs[hub].xp + amount
end

local function onXP()
  local xp, max, level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
  if lastXP then
    if level > (lastLevel or level) then addXP((lastMax - lastXP) + xp)
    else addXP(xp - lastXP) end
  end
  lastXP, lastMax, lastLevel = xp, max, level
end

-- Time counts while you play (not while away; flights count toward your pace, not a zone's).
local function tick(secs)
  if UnitIsAFK and NS.Open(UnitIsAFK("player")) then return end
  if UnitIsDeadOrGhost and NS.Open(UnitIsDeadOrGhost("player")) then stats().secs = stats().secs + secs return end
  if UnitOnTaxi and NS.Open(UnitOnTaxi("player")) then
    stats().secs = stats().secs + secs   -- flights count toward your pace, not a zone's
    return
  end
  local s = stats()
  local zone, hub = here()
  s.secs = s.secs + secs
  s.zones[zone] = s.zones[zone] or { xp = 0, secs = 0 }
  s.zones[zone].secs = s.zones[zone].secs + secs
  s.hubs[hub] = s.hubs[hub] or { xp = 0, secs = 0 }
  s.hubs[hub].secs = s.hubs[hub].secs + secs
end

function G.AveragePerHour()
  local s = stats()
  if s.secs < 1800 then return nil end
  return s.xp / s.secs * 3600
end

-- "12% faster than your usual pace" for the guide window's bottom line.
function G.CompareText(perHour)
  local avg = G.AveragePerHour()
  if not (perHour and avg and avg > 0) then return nil end
  local pct = math.floor((perHour / avg - 1) * 100 + 0.5)
  if math.abs(pct) < 5 then return DIM .. "your usual pace|r" end
  if pct > 0 then return ("%s%d%% faster than usual|r"):format(GREEN, pct) end
  return ("|cffff9933%d%% slower than usual|r"):format(-pct)
end

function G.ZoneRates()
  local out = {}
  for name, z in pairs(stats().zones) do
    if z.secs >= 300 then out[#out + 1] = { name = name, rate = z.xp / z.secs * 3600, mins = z.secs / 60 } end
  end
  table.sort(out, function(a, b) return a.rate > b.rate end)
  return out
end

function G.HubRates()
  local out = {}
  for name, z in pairs(stats().hubs) do
    if z.secs >= 180 and name:find(": ") then out[#out + 1] = { name = name, rate = z.xp / z.secs * 3600, mins = z.secs / 60 } end
  end
  table.sort(out, function(a, b) return a.rate > b.rate end)
  return out
end

---------------------------------------------------------------------------------------------
-- Grind spots
---------------------------------------------------------------------------------------------

local function fmtK(x) return x >= 1000 and ("%.1fk"):format(x / 1000) or tostring(math.floor(x)) end

-- One line for the guide card: the best spot, its XP per hour and the time to your next level.
function G.GrindNote()
  local st = NS.Core.state
  local list = NS.Planner.GrindSpots and NS.Planner.GrindSpots(st, 1) or {}
  local g = list[1]
  if not g then return nil end
  local need = UnitXPMax("player") - UnitXP("player")
  local mins = g.xpHour > 0 and math.ceil(need / g.xpHour * 60) or nil
  return ("%sOr grind:|r %s (%d-%d), %s nearby, ~%s XP/hr%s. %s/sl grind|r to go."):format(GOLD, g.label or "mobs", g.lo, g.hi, g.count > 30 and "30+" or tostring(g.count),
    fmtK(g.xpHour), mins and (", level up in ~" .. mins .. " min") or "", DIM)
end

function G.GoGrind()
  local list = NS.Planner.GrindSpots and NS.Planner.GrindSpots(NS.Core.state, 1) or {}
  local g = list[1]
  if not g then msg("No good grind spot around here for your level.") return end
  NS.Core.GoToPoint(g.pt, ("Grind: %s (%d-%d)"):format(g.label or "mobs", g.lo, g.hi))
end

-- The Stats page: your XP per hour by zone and by hub.
function G.StatsInto(items)
  local GRAY = "|cff9d9d9d"
  local avg = G.AveragePerHour()
  items[#items + 1] = { header = "Your XP per hour", right = avg and (GRAY .. "average " .. fmtK(avg) .. "|r") or (GRAY .. "measuring|r") }
  local z = G.ZoneRates()
  if #z == 0 then items[#items + 1] = { text = GRAY .. "Play a while: zones show up after 5 minutes in them.|r", small = true } end
  for i = 1, math.min(8, #z) do
    items[#items + 1] = { text = z[i].name, right = ("%s/hr  ·  %d min"):format(fmtK(z[i].rate), z[i].mins) }
  end
  local h = G.HubRates()
  if #h > 0 then
    items[#items + 1] = { header = "Best hubs for you" }
    for i = 1, math.min(6, #h) do
      items[#items + 1] = { text = h[i].name, right = ("%s/hr  ·  %d min"):format(fmtK(h[i].rate), h[i].mins) }
    end
  end
end

-- The Grind page: the best spots near you.
function G.GrindInto(items)
  local GRAY = "|cff9d9d9d"
  local list = NS.Planner.GrindSpots and NS.Planner.GrindSpots(NS.Core.state, 5) or {}
  items[#items + 1] = { header = "Grind spots near you", right = GRAY .. "mobs around your level|r" }
  if #list == 0 then
    items[#items + 1] = { text = GRAY .. "Nothing good around here for your level (or the data is still loading).|r" }
    return
  end
  local need = UnitXPMax("player") - UnitXP("player")
  for _, g in ipairs(list) do
    local mins = g.xpHour > 0 and math.ceil(need / g.xpHour * 60) or nil
    items[#items + 1] = { text = ("%s (%d-%d)"):format(g.label or "Mobs", g.lo, g.hi),
      right = ("~%s/hr  ·  %d yd"):format(fmtK(g.xpHour), math.floor((g.dist or 0) / 10) * 10),
      tip = ("%s mobs close together. About %s XP an hour here%s. Click to go."):format(g.count > 30 and "30+" or tostring(g.count), fmtK(g.xpHour),
        mins and (", level up in ~" .. mins .. " min") or ""),
      onClick = function()
        NS.Core.GoToPoint(g.pt, ("Grind: %s (%d-%d)"):format(g.label or "mobs", g.lo, g.hi))
        if NS.Tracker and NS.Tracker.ShowOnMap then NS.Tracker.ShowOnMap({ pt = g.pt }, { { pt = g.pt } }, g.label or "Grind here") end
      end }
  end
end

---------------------------------------------------------------------------------------------
-- First-run setup
---------------------------------------------------------------------------------------------

local setup
function G.ShowSetup()
  if setup then setup:Show() return end
  setup = CreateFrame("Frame", "SwiftLevelerSetup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  setup:SetSize(420, 330)
  setup:SetPoint("CENTER")
  setup:SetFrameStrata("DIALOG")
  setup:EnableMouse(true)
  setup:SetMovable(true)
  setup:RegisterForDrag("LeftButton")
  setup:SetScript("OnDragStart", setup.StartMoving)
  setup:SetScript("OnDragStop", setup.StopMovingOrSizing)
  if NS.UI.setBackdrop then pcall(NS.UI.setBackdrop, setup) end
  if setup.SetBackdropColor then setup:SetBackdropColor(0.04, 0.05, 0.08, 0.97) end
  local title = setup:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOP", 0, -14)
  title:SetText("|cff33ccffSwift|r Leveler: quick setup")
  local y = -48
  local function question(text, key, a, b, aVal, bVal)
    local q = setup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    q:SetPoint("TOPLEFT", 18, y)
    q:SetText(text)
    local btns = {}
    local function paint()
      for _, bt in ipairs(btns) do
        local on = db()[key] == bt.val or (db()[key] == nil and bt.val == aVal)
        bt.text:SetTextColor(on and 1 or 0.7, on and 0.85 or 0.7, on and 0.2 or 0.7)
        if bt.SetBackdropColor then bt:SetBackdropColor(on and 0.2 or 0.08, on and 0.25 or 0.1, on and 0.35 or 0.14, 1) end
      end
    end
    for i, opt in ipairs({ { a, aVal }, { b, bVal } }) do
      local bt = NS.UI.FlatButton(setup, opt[1], 180, { 0.8, 0.8, 0.8 })
      bt:SetPoint("TOPLEFT", 18 + (i - 1) * 192, y - 20)
      bt.val = opt[2]
      bt:SetScript("OnClick", function() db()[key] = opt[2] paint() end)
      btns[#btns + 1] = bt
    end
    paint()
    y = y - 58
  end
  question("How do you like to level?", "hubLoops", "Fastest (hub loops)", "One quest at a time", true, false)
  question("Use flight paths and your Hearthstone?", "useFlights", "Yes, whatever's fastest", "No, I'll walk", true, false)
  question("Accept and hand in quests for you?", "autoAccept", "Yes (hold Shift to stop)", "No, I'll click", true, false)
  local tour = setup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  tour:SetPoint("TOPLEFT", 18, y)
  tour:SetPoint("RIGHT", -18, 0)
  tour:SetJustifyH("LEFT")
  tour:SetSpacing(3)
  tour:SetText(
    GOLD .. "Guide window|r: your next step. The arrow and the line on the ground take you there.\n" ..
    GOLD .. "Swift Quests|r (right): the guide's steps on top, then your other quests. Click one to see it on the map.\n" ..
    GOLD .. "Guides|r button: the speed-leveling guide, your class guide, or one you import.\n" ..
    GOLD .. "!|r button: something wrong? It makes a report to send.")
  local done = NS.UI.FlatButton(setup, "Let's go", 120, { 0.45, 0.9, 0.55 })
  done:SetPoint("BOTTOM", 0, 14)
  done:SetScript("OnClick", function()
    db().autoTurnIn = db().autoAccept
    db().useHearth = db().useFlights
    db().setupDone = true
    setup:Hide()
    NS.Core.Replan(true)
    msg("All set. Change any of this later in Settings (or /sl setup-guide to see this again).")
  end)
end

---------------------------------------------------------------------------------------------
-- Performance
---------------------------------------------------------------------------------------------

local perf = {}
local function wrap(tbl, name, label)
  local f = tbl and tbl[name]
  if type(f) ~= "function" then return end
  local timer = debugprofilestop
  if not timer then return end
  local rec = { n = 0, ms = 0, max = 0 }
  perf[label] = rec
  tbl[name] = function(...)
    local t0 = timer()
    local a, b, c, d = f(...)
    local dt = timer() - t0
    rec.n, rec.ms = rec.n + 1, rec.ms + dt
    if dt > rec.max then rec.max = dt end
    return a, b, c, d
  end
end

function G.Perf()
  if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage() end
  local kb = GetAddOnMemoryUsage and GetAddOnMemoryUsage(ADDON) or 0
  msg(("Memory: %.1f MB."):format(kb / 1024))
  local rows = {}
  for label, r in pairs(perf) do if r.n > 0 then rows[#rows + 1] = { label, r } end end
  table.sort(rows, function(a, b) return a[2].ms > b[2].ms end)
  for _, x in ipairs(rows) do
    local r = x[2]
    msg(("  %s: %d calls, %.2f ms each, slowest %.1f ms, %.0f ms in all"):format(x[1], r.n, r.ms / r.n, r.max, r.ms))
  end
  if #rows == 0 then msg("  No timings yet: play a minute, then /sl perf again.") end
end

---------------------------------------------------------------------------------------------
-- Keys (Key Bindings, Swift Leveler)
---------------------------------------------------------------------------------------------

BINDING_NAME_SWIFTLEVELER_MAP = "Show the current step on the map"
BINDING_NAME_SWIFTLEVELER_TRACKER = "Fold or open the quest tracker"
BINDING_NAME_SWIFTLEVELER_GRIND = "Go to the best grind spot"

function G.ShowCurrentOnMap()
  local cur = NS.Core.current
  if not (cur and cur.target and cur.target.pt) then msg("No step to show.") return end
  local p = { pt = cur.target.pt, label = cur.target.label }
  if NS.Tracker and NS.Tracker.ShowOnMap then NS.Tracker.ShowOnMap(p, { p }, cur.name or cur.target.label or "There") end
end

function G.ToggleTracker()
  db().trackerFolded = not db().trackerFolded
  if NS.Tracker then NS.Tracker.Refresh(true) end
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_XP_UPDATE")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:SetScript("OnEvent", function(_, event, name)
  if event == "ADDON_LOADED" then
    -- before anything marks this character as seen
    if name == ADDON then G.isNew = not (SwiftLevelerCharDB and SwiftLevelerCharDB.welcomed) end
  elseif event == "PLAYER_LOGIN" then
    lastXP, lastMax, lastLevel = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
    C_Timer.After(3, function()
      wrap(NS.Core, "Replan", "Planning")
      wrap(NS.UI, "Update", "Guide window")
      wrap(NS.Tracker, "Refresh", "Quest tracker")
      wrap(NS.MapPins, "UpdateWorldMap", "World map pins")
      wrap(NS.MapPins, "UpdateMinimap", "Minimap pin")
      checkProgress()
    end)
    if NS.Hub and NS.Hub.AddSection then NS.Hub.AddSection("grind", "Grind spots", function(items) G.GrindInto(items) end) end
    if not db().setupDone then
      if G.isNew and NS.Assist and NS.Assist.ShowWelcome then
        -- a new player: the quick setup (with its short tour) takes the welcome's place, once
        local orig = NS.Assist.ShowWelcome
        NS.Assist.ShowWelcome = function()
          NS.Assist.ShowWelcome = orig
          G.ShowSetup()
        end
      else
        db().setupDone = true   -- players who already know their way around
      end
    end
  elseif event == "PLAYER_XP_UPDATE" then
    onXP()
  elseif event == "QUEST_LOG_UPDATE" then
    checkProgress()
  end
end)
local acc = 0
ev:SetScript("OnUpdate", NS.Guard("growth", function(_, e)
  acc = acc + e
  if acc >= 5 then tick(acc) acc = 0 end
end, 1))
