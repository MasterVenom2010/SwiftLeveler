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
UnitClass = function() return "Warlock","WARLOCK",9 end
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
for _, f in ipairs({"Locale.lua","LocaleUI.lua","DungeonData.lua","Planner.lua","UI.lua","Style.lua","CardUI.lua","Markers.lua","MapPins.lua","GroundLine.lua","Dungeons.lua","Travel.lua","Paths.lua","ProfData.lua","MapExtras.lua","Extras.lua","Settings.lua","Menus.lua","Movers.lua","Profiles.lua","Hub.lua","Assist.lua","Access.lua","Tabs.lua","Tools.lua","Health.lua","Session.lua","Tour.lua","Routes.lua","Goals.lua","Plus.lua","Plus2.lua","Plus3.lua","RecordedGuides.lua","SpeedRouteData.lua","PolestarGuideData.lua","PolestarGuides.lua","SpeedRoutes.lua","Plus4.lua","GuideImport.lua","Tracker.lua","Growth.lua","ImportedGuides.lua","Compat.lua","Core.lua"}) do local fn = loadfile("/home/claude/build/SwiftLeveler/"..f) if fn then fn("SwiftLeveler", NS2) elseif not (f:find("SpeedRouteData") or f:find("RecordedGuides")) then error("missing "..f) end end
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
local PG = NS2.PolestarGuides
assert(PG and NS2.PolestarGuideData, "Polestar route files not loaded")
local route, key = PG.Build()
assert(route, "no route built")
print("route:", route.name, key, "steps:", #route.steps, "sections:", #route.sections)
for i, s in ipairs(route.sections) do if i <= 8 then print(" ", s.i, s.zone, s.from, s.to) end end
assert(route.sections[1].guide == "forever/horde/undead/01-tirisfal-glades", "doesn't start in Tirisfal")
assert(#route.steps > 1500, "route too short")
-- class filter: warlock class quests in, other classes' out
local warlock, priest = false, false
for _, s in ipairs(route.steps) do
  if s[2] == 1470 then warlock = true end
  if s[2] == 3097 then priest = true end
end
assert(warlock and not priest, "class filter wrong")
-- following it from level 25
UnitLevel = function() return 25 end
SwiftLevelerCharDB.speedOff = true
SwiftLevelerCharDB.route = nil
NS2.SpeedRoutes.Sync()
for _, fn in ipairs(timers) do fn() end timers = {}
print("following:", SwiftLevelerCharDB.route and SwiftLevelerCharDB.route.key, SwiftLevelerCharDB.route and SwiftLevelerCharDB.route.i)
assert(SwiftLevelerCharDB.route and SwiftLevelerCharDB.route.key == key, "not switched to the Polestar route")
local at = route.steps[SwiftLevelerCharDB.route.i]
print("starts at step", SwiftLevelerCharDB.route.i, "level", at[3], at[1], at[2])
assert(at[3] >= 22 and at[3] <= 26, "doesn't start at your level")
print("label:", NS2.SpeedRoutes.Label(route, SwiftLevelerCharDB.route.i))
-- a note with names filled in from our own data
local n
for _, s in ipairs(route.steps) do if s[6] and s[6]:find("{npc:") then n = s[6] break end end
local txt = PG.Text(n)
print("note:", n:sub(1, 90)) print("  ->", txt:sub(1, 90))
assert(not txt:find("{"), "a token was left in the note")
local st = C.state
local function sectionNow() return PG.SectionAt(route, SwiftLevelerCharDB.route.i) end
local function find(from, to) for _, s in ipairs(route.sections) do if s.from == from and s.to == to then return s end end end
UnitLevel = function() return 25 end
now = now + 5 C.Replan(true)
-- 1. automatic: on the outlevelled Hillsbrad (23-25) guide, the catch-up moves you on
SwiftLevelerCharDB.polestarPinned = nil
SwiftLevelerDB.speedAuto = false   -- the old account-wide setting that was off on your account
SwiftLevelerCharDB.route = { key = key, i = find(23, 25).i }
now = now + 5 C.Replan(true)
print("1 automatic:", PG.GuideLabel(sectionNow()))
assert(sectionNow().from == 24, "catch-up didn't move on from the outlevelled guide")
-- 2. nothing left in The Barrens (24-27) at level 26: on to the next guide your level reaches
UnitLevel = function() return 26 end
local bar = find(24, 27)
local nxt
for k, s in ipairs(route.sections) do if s.i == bar.i then nxt = route.sections[k + 1] end end
for j = bar.i, nxt.i - 1 do local s = route.steps[j] if s[2] and s[2] ~= 0 then st.done[s[2]] = true end end
now = now + 5 C.Replan(true)
print("2 finished guide:", PG.GuideLabel(sectionNow()))
assert(sectionNow().i == nxt.i, "didn't move past a guide with nothing left")
for j = bar.i, nxt.i - 1 do local s = route.steps[j] if s[2] then st.done[s[2]] = nil end end
-- 3. your pick stays put: back to Hillsbrad by hand
PG.Follow(find(23, 25), true, true)
now = now + 5 C.Replan(true)
NS2.SpeedRoutes.Sync()
print("3 picked:", PG.GuideLabel(sectionNow()), "pinned:", SwiftLevelerCharDB.polestarPinned)
assert(sectionNow().from == 23 and SwiftLevelerCharDB.polestarPinned, "your pick was moved")
-- 4. the menu: automatic, previous/next, folders with their guides
local items = PG.MenuItems()
local auto, prev, nextI, folders = nil, nil, nil, 0
for _, it in ipairs(items) do
  if it.text and it.text:find("Guide for my level") then auto = it end
  if it.text and it.text:find("^Previous:") then prev = it end
  if it.text and it.text:find("^Next:") then nextI = it end
  if it.submenu then folders = folders + 1 local sub = it.submenu() assert(#sub > 1, "empty folder") end
end
print("4 menu:", auto and auto.text, auto and auto.right, prev and prev.text, nextI and nextI.text, "folders:", folders)
assert(auto and prev and nextI and folders == 4, "menu incomplete")
assert(not auto.checked, "automatic shown as on while you picked a guide")
-- 5. back to automatic from the menu
auto.onClick()
print("5 automatic again:", PG.GuideLabel(sectionNow()), "pinned:", SwiftLevelerCharDB.polestarPinned)
assert(not SwiftLevelerCharDB.polestarPinned and sectionNow().from == 24, "automatic didn't return to the guide for your level")
-- 6. the menu opens on the card window's guide name without errors
local okM, errM = pcall(PG.ShowMenu, UIParent)
assert(okM, "menu: " .. tostring(errM))
-- /sl guide prints what it sees
SlashCmdList.SWIFTLEVELER("guide")
for _, line in ipairs(PG.Status()) do print("status:", line) end
print("SMOKE54 OK")
