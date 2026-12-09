GetLocale = function() return "deDE" end
tinsert = table.insert; UISpecialFrames = {}
time = os.time; date = os.date
GetItemCount = nil; IsSpellKnown = nil; GetCVarBool = nil
C_Item = { GetItemCount = function() return 1 end, GetItemIconByID = function() return 1 end }
local function V(x,y) return CreateVector2D(x,y) end
local stubMT
local function newStub()
  local f = setmetatable({}, stubMT); if ALLFRAMES then ALLFRAMES[#ALLFRAMES+1]=f end return f
end
stubMT = { __index = function(t,k)
  if type(k) == "string" and k:match("^%l") then return nil end
  if k=="GetStringHeight" then return function() return 12 end end
  if k=="GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
  if k=="CreateFontString" or k=="CreateTexture" then return function() return newStub() end end
  if k:match("^Create") then return function() return newStub() end end
  if k=="GetWidth" or k=="GetHeight" then return function() return 140 end end
  if k=="GetEffectiveScale" then return function() return 1 end end
  if k=="GetFrameLevel" or k=="GetZoom" then return function() return 2 end end
  if k=="IsShown" or k=="IsVisible" then return function() return true end end
  if k=="GetMapID" then return function() return 1413 end end
  if k=="SetScript" then return function(self,n,fn) rawset(self,"_"..n,fn) end end
  if k=="RegisterEvent" then return function() end end
  return function() end
end }
CreateFrame = function() return newStub() end
UIParent = newStub(); GameTooltip = newStub(); GameTooltip_Hide = function() end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) print("CHAT", m) end }
wipe = function(t) for k in pairs(t) do t[k]=nil end return t end
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers+1]=fn end, NewTicker = function(_, fn) TICK=fn end }
local now = 100
GetTime = function() return now end
UnitRace = function() return "Undead","Scourge",5 end
UnitClass = function() return "Priest","PRIEST",5 end
UnitLevel = function() return 16 end
UnitFactionGroup = function() return "Horde" end
UnitXP = function() return 5000 end
UnitXPMax = function() return 13000 end
IsMounted = function() return false end
IsShiftKeyDown = function() return false end
GetPlayerFacing = function() return 0.5 end
UnitQuestTrivialLevelRange = function() return 8 end
local logq = { {questID=869, title="Raptor Thieves"}, {questID=844, title="Plainstrider Menace"} }
C_QuestLog = {
  GetNumQuestLogEntries = function() return #logq end,
  GetInfo = function(i) return logq[i] end,
  IsComplete = function(id) return id == 844 end,
  IsFailed = function() return false end,
  GetQuestObjectives = function(id) if id==869 then return {{text="Raptor Head: 2/12", finished=false, numRequired=12, numFulfilled=2}} end return {{text="Plainstrider Beak: 7/7", finished=true}} end,
  GetAllCompletedQuestIDs = function() return {} end,
  GetMaxNumQuestsCanAccept = function() return 20 end,
}
local px, py = 0.52, 0.30
C_Map.GetBestMapForUnit = function() return 1413 end
C_Map.GetPlayerMapPosition = function() return V(px, py) end
C_Map.GetMapPosFromWorldPos = function(c, w, m) local o=OFF[m] return m, V((w.x-o[1])/1000, (w.y-o[2])/1000) end
C_Map.GetMapWorldSize = function() return 1000, 1000 end
C_Map.GetMapInfo = function(m) return {name = m==1413 and "The Barrens" or "Zone"} end
C_Map.SetUserWaypoint = function(p) print("PIN", p.m, p.x, p.y) end
C_Map.CanSetUserWaypointOnMap = function() return true end
UiMapPoint = { CreateFromCoordinates = function(m,x,y) return {m=m,x=x,y=y} end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
SlashCmdList = {}
HOOKS = {}
hooksecurefunc = function(a, b, c) if type(a)=="table" then HOOKS[b]=c else HOOKS[a]=b end end
C_QuestLog.SetSelectedQuest = function() end
C_QuestLog.GetLogIndexForQuestID = function(id) for i,q in ipairs(logq) do if q.questID==id then return i end end end
C_QuestLog.GetTitleForQuestID = function(id) for i,q in ipairs(logq) do if q.questID==id then return q.title end end end
C_SuperTrack.GetSuperTrackedQuestID = function() return 0 end
ALLFRAMES = {}
NS2 = {}
WorldMapFrame = newStub(); WorldMapFrame.ScrollContainer = { Child = newStub() }
Minimap = newStub()
GetCVar = function() return "0" end
IsIndoors = function() return false end
InCombatLockdown = function() return false end
CVARS = {}
C_CVar = { GetCVar = function(k) return CVARS[k] or "40" end, SetCVar = function(k,v) CVARS[k]=v print("CVAR",k,v) end }
strsplit = function(sep, s) local t={} for p in (s..sep):gmatch("(.-)%"..sep) do t[#t+1]=p end return unpack(t) end
UnitCanAttack = function() return true end
UnitIsDead = function() return false end
PLATES = {}
C_NamePlate = { GetNamePlateForUnit = function(u) return PLATES[u] end, GetNamePlates = function() local r={} for u,p in pairs(PLATES) do r[#r+1]=p end return r end }
GUIDS = {}
UnitGUID = function(u) return GUIDS[u] end
for _, f in ipairs({"Locale.lua","LocaleUI.lua","DungeonData.lua","Planner.lua","UI.lua","Style.lua","CardUI.lua","Markers.lua","MapPins.lua","GroundLine.lua","Dungeons.lua","Travel.lua","Paths.lua","ProfData.lua","MapExtras.lua","Extras.lua","Settings.lua","Menus.lua","Movers.lua","Profiles.lua","Hub.lua","Assist.lua","Access.lua","Tabs.lua","Tools.lua","Health.lua","Session.lua","Tour.lua","Routes.lua","Goals.lua","Plus.lua","Plus2.lua","Plus3.lua","RecordedGuides.lua","SpeedRouteData.lua","SpeedRoutes.lua","Plus4.lua","GuideImport.lua","Tracker.lua","Growth.lua","ImportedGuides.lua","Compat.lua","Core.lua"}) do local fn = loadfile("/home/claude/build/SwiftLeveler/"..f) if fn then fn("SwiftLeveler", NS2) elseif not (f:find("SpeedRouteData") or f:find("RecordedGuides")) then error("missing "..f) end end
-- capture event frame: Core created the frame first among CreateFrame calls in Core; find it via OnEvent
local evf
local realCreate = CreateFrame
-- re-run Core to capture its frame
CreateFrame = function() local f = realCreate() evf = evf or f return f end
evf = nil
assert(loadfile("/home/claude/build/SwiftLeveler/Core.lua"))("SwiftLeveler", NS2)
CreateFrame = realCreate
-- capture Markers event frame: reload Markers to grab its frame
local mev
CreateFrame = function(...) local f = realCreate(...) local oe = f.SetScript f.SetScript = function(self, n, fn) if n == "OnEvent" and not mev then mev = self end return oe(self, n, fn) end return f end
assert(loadfile("/home/claude/build/SwiftLeveler/Markers.lua"))("SwiftLeveler", NS2)
CreateFrame = realCreate
local fire = rawget(evf, "_OnEvent")
fire(evf, "ADDON_LOADED", "SwiftLeveler")
fire(evf, "PLAYER_LOGIN")
-- run timers (startIndex), then drive indexer frame
local drivers = {}
CreateFrame = function() local f = realCreate() drivers[#drivers+1]=f return f end
for _, fn in ipairs(timers) do fn() end timers = {}
CreateFrame = realCreate
for _, d in ipairs(drivers) do local u = rawget(d,"_OnUpdate") while u do u(d) u = rawget(d,"_OnUpdate") end end
now = now + 5
local C = NS2.Core
print("current:", C.current and (C.current.kind.." "..C.current.name))
for i=1,5 do local s=C.steps[i] if s then print(" ", s.kind, s.name, math.floor(s.dist)) end end


-- card layout: default, one window, tracker merged
assert(NS2.Cards.On(), "cards not the default")
-- a quest in the log besides the current one
C.state.log[99901] = C.state.log[99901] or { complete = false }
NS2.Planner.QuestName = NS2.Planner.QuestName or function() end
NS2.UI.Update()
local info = NS2.UI.cardInfo
assert(info and info.name and info.kind, "no card info")
print("card:", info.kind, info.name, "|", info.where, "| up:", #info.upcoming, "| rate:", info.rate)
NS2.Cards.Refresh()
local cf = NS2.Cards.Frame()
assert(cf, "no card window")
local shownLog = 0
for _, b in ipairs(cf.log) do if b.e then shownLog = shownLog + 1 end end
print("log rows:", shownLog, cf.logTitle and "title")
local ou = rawget(cf, "_OnUpdate")
for k = 1, 20 do ou(cf, 0.05) end
-- a new step: the old card slides away
NS2.UI.cardInfo.key = "x-other" NS2.Cards.Refresh()
assert(cf.anim == 0, "no slide on a new step")
for k = 1, 20 do ou(cf, 0.05) end
assert(cf.anim == 1, "slide didn't finish")
print("ring:", cf.now.ring.target, cf.now.ring.shown, "| header:", NS2.Core.guideName)
-- the right-side tracker stays away in the card layout
NS2.Tracker.Refresh(true)
-- clicking a log row focuses it
local row = cf.log[1]
if row.e then
  local fid
  local of = C.Focus C.Focus = function(id) fid = id end
  rawget(row, "_OnClick")(row, "LeftButton")
  C.Focus = of
  assert(fid == row.e.id, "row click didn't focus")
  print("row click focuses", fid)
end
-- status case
NS2.UI.SetStatus("Testing status")
NS2.Cards.Refresh()
-- switching to classic hides it
SwiftLevelerDB.layout = "classic"
NS2.Cards.Apply()
assert(not NS2.Cards.On())
SwiftLevelerDB.layout = "cards"
NS2.Cards.Apply()
print("CARDS OK")
-- new settings window: pages, rows, switches
NS2.Settings.Toggle("basics")
local before = SwiftLevelerDB.autoAccept
NS2.Settings.Toggle("quests")
NS2.Settings.Relayout()
NS2.Settings.Refresh()
for _, pg in ipairs({ "basics", "quests", "route", "look", "items", "screen", "group" }) do NS2.Settings.Toggle(pg) end
print("settings pages ok")
UnitName = UnitName or function() return "Pirata" end
GetRealmName = GetRealmName or function() return "Shanks" end
-- guides menu: every section draws
NS2.Hub.Toggle("guides")
for _, k in ipairs({ "guides", "lookup", "dungeons", "rares", "professions", "talents", "collect", "explore", "stats", "zones", "gear", "travel", "alts", "shopping" }) do
  NS2.Hub.Toggle(k)
  local its = NS2.Hub.Items()
  for _, it in ipairs(its) do if it.text and tostring(it.text):find("Error:") then error("hub section " .. k .. ": " .. it.text) end end
end
print("hub sections ok")
NS2.Hub.Toggle("home")
NS2.Tour.Start() for k = 1, 8 do NS2.Tour.Go(k) end NS2.Tour.Stop()
SwiftLevelerDB.colors = "safe" NS2.UI.ApplyColors() NS2.UI.Update() SwiftLevelerDB.colors = nil NS2.UI.ApplyColors()
print("tour ok")
local its = NS2.Hub.Items()
print("home rows:", #its)
-- settings v2: every page, a jump, changes, undo, reset
local SS = NS2.Settings
for _, pg in ipairs({ "basics", "quests", "route", "cards", "line", "screen", "classic", "items", "group", "profiles", "bindings", "integrations", "about" }) do SS.Toggle(pg) end
SS.JumpTo("autoAccept")
SS.JumpTo("minXPPct")
local specs = SS.Specs()
assert(specs.minXPPct.kind == "slider" and specs.accent.kind == "color" and specs.lineStyle.kind == "choice", "spec kinds")
local was = SwiftLevelerDB.skipElite
SwiftLevelerDB.skipElite = not was
SS.Refresh()
SS.Undo()
print("settings v2 ok")
-- profiles: save, export, import
local PR = NS2.Profiles
PR.Save("Test")
SwiftLevelerDB.autoAccept = false
local text = PR.Export(nil, { quests = true, cards = true })
assert(text:find("^!SwiftLeveler:"), "export")
SwiftLevelerDB.autoAccept = true
local vals, cats = PR.Import(text)
assert(vals and vals.autoAccept == false and cats.quests, "import: " .. tostring(cats))
PR.ApplyImport(vals, cats)
assert(SwiftLevelerDB.autoAccept == false)
PR.UndoImport()
assert(SwiftLevelerDB.autoAccept == true, "undo import")
PR.Use("Test")
PR.SetFor("Test", "class")
print("profiles ok", #text)
-- menus, quick settings, steps, movers, setup, what's new, command box, launcher
NS2.Menus.Main(UIParent)
NS2.Menus.ShowQuick(UIParent)
NS2.Menus.ShowSteps()
local sv = NS2.Menus.Services()
print("services:", #sv)
NS2.Movers.Start() NS2.Movers.Revert() NS2.Movers.Stop()
NS2.Setup.Show() for i = 1, 6 do NS2.Setup.Go(i) end
assert(NS2.WhatsNew.Show("2.8.0", true))
NS2.CommandBox.Show("skip")
SwiftLevelerDB.launcher = true NS2.Launcher.Apply()
NS2.Core.TogglePause() NS2.Cards.Refresh() NS2.Core.TogglePause()
NS2.Cards.Restyle()
-- Guides <-> Settings slide into each other's place
local hubF = NS2.Hub.Ensure()
NS2.Hub.Toggle("home")
NS2.Settings.OpenFrom(hubF, "quests")
NS2.Settings.BackToGuides()
NS2.Settings.Toggle("route")
NS2.Hub.Toggle("guides")
print("access ok")
NS2.Health.Check(true)
print("to 60:", NS2.Session.XPTo60(), "pace:", tostring(NS2.Session.PaceText()), "plan rate:", tostring(NS2.Session.PlanRate()))
NS2.Session.Start(30) print("left:", NS2.Session.Left()) NS2.Cards.Refresh() NS2.Menus.Main(UIParent) NS2.Session.Stop()
SwiftLevelerCharDB.lastSession = { secs = 5400, xp = 18000, levels = 1, quests = 9, best = "Silverpine Forest", bestXP = 9000 }
print(NS2.Session.SummaryText())
NS2.Hub.Toggle("home")
for _, l in ipairs(NS2.Health.PerfLines()) do print(l) end
-- the solo route leaves dungeon quests out
local P2 = NS2.Planner
print("SFK zone is a dungeon:", P2.IsDungeonZone(209), "Silverpine:", P2.IsDungeonZone(130))
local function countDungeon()
  local n = 0
  for _, s in ipairs(NS2.Core.steps or {}) do
    if s.kind == "pickup" and s.id then
      for _, e in ipairs(P2.index) do if e.id == s.id and P2.IsDungeonZone(e.zone) then n = n + 1 end end
    end
  end
  return n
end
NS2.Core.Replan(true)
print("dungeon pickups in plan (off):", countDungeon())
SwiftLevelerDB.dungeonQuests = true NS2.Core.Replan(true)
print("dungeon pickups in plan (on):", countDungeon())
SwiftLevelerDB.dungeonQuests = nil
print("SMOKE OK (speed route checks retired: Polestar route, see smoke52/53)")
