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
for _, f in ipairs({"Locale.lua","LocaleUI.lua","DungeonData.lua","Planner.lua","UI.lua","Style.lua","CardUI.lua","Markers.lua","MapPins.lua","GroundLine.lua","Dungeons.lua","Travel.lua","Paths.lua","ProfData.lua","MapExtras.lua","Extras.lua","Settings.lua","Menus.lua","Movers.lua","Profiles.lua","Hub.lua","Assist.lua","Access.lua","Tabs.lua","Tools.lua","Health.lua","Session.lua","Tour.lua","Routes.lua","Goals.lua","Plus.lua","Plus2.lua","Plus3.lua","RecordedGuides.lua","SpeedRouteData.lua","SpeedRoutes.lua","Plus4.lua","GuideImport.lua","Tracker.lua","Growth.lua","ImportedGuides.lua","Compat.lua","Core.lua"}) do assert(loadfile("/home/claude/build/SwiftLeveler/"..f))("SwiftLeveler", NS2) end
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
local st = C.state
UnitLevel = function() return 22 end
now = now + 5; C.Replan(true)
for _, fn in ipairs(timers) do fn() end timers = {}
assert(st.level == 22, "level not read: " .. tostring(st.level))
local P = NS2.Planner
for _, id in ipairs({78142, 78147, 79092}) do
  print(id, P.IsAvailable({ id = id, req = 1, lvl = 20 }, st))
end
for _, id in ipairs({78142, 78147, 79092}) do table.insert(P.index, { id = id, lvl = 20, req = 1, zone = 1497 }) end
local inIdx = {} for _, e in ipairs(P.index) do inIdx[e.id] = true end print("in index:", inIdx[78142], inIdx[78147], inIdx[79092]) local g = C.GiversOf(78142) for k in pairs(g) do print("giver", k, type(k)) end
local pend = C.PendingFrom({ [211022] = true })
print("pending from Owen Thadd:", #pend)
assert(#pend >= 3, "Owen Thadd's quests not found")
-- talking to him: he offers nothing
UnitGUID = function(u) if u == "npc" then return "Creature-0-0-0-0-211022-0000" end end
C.CheckOffered({}, {})
for _, id in ipairs({78142, 78147, 79092}) do
  assert(SwiftLevelerCharDB.notOffered[id], "not marked: " .. id)
end
assert(#C.PendingFrom({ [211022] = true }) == 0, "still pending after the giver offered nothing")
-- next level: back once; missed again: out for good
UnitLevel = function() return 23 end
now = now + 5; C.Replan(true)
assert(#C.PendingFrom({ [211022] = true }) >= 3, "not retried at the next level")
C.CheckOffered({}, {})
for _, id in ipairs({78142, 78147, 79092}) do assert(SwiftLevelerCharDB.notOffered[id] == 999, "not out for good: " .. id) end
UnitLevel = function() return 24 end
now = now + 5; C.Replan(true)
assert(#C.PendingFrom({ [211022] = true }) == 0, "came back after two misses")
-- a giver that does offer one: only the others are marked
SwiftLevelerCharDB.notOffered, SwiftLevelerCharDB.notOfferedN = {}, {}
now = now + 5; C.Replan(true)
C.CheckOffered({ 78147 }, {})
assert(not SwiftLevelerCharDB.notOffered[78147], "offered quest marked")
assert(SwiftLevelerCharDB.notOffered[78142], "missing quest not marked")
-- standing at the giver for 20 s without his window: all three are left, not one at a time
SwiftLevelerCharDB.notOffered, SwiftLevelerCharDB.notOfferedN = {}, {}
now = now + 5; C.Replan(true)
local sp = P.starterPoints(78142, st.faction)
assert(sp and sp[1], "no starter point")
C.current = { kind = "pickup", id = 79092, name = "x", target = sp[1] }
C.PlayerPoint = function() return sp[1].pt end
st.pos = sp[1].pt
C.lastQuestWindow = -100
C.CheckPickupArrival()
now = now + 25
C.current = { kind = "pickup", id = 79092, name = "x", target = sp[1] }
st.pos = sp[1].pt
C.CheckPickupArrival()
for _, id in ipairs({78142, 78147, 79092}) do assert(SwiftLevelerCharDB.notOffered[id], "walk-away: not marked " .. id) end
-- the game says a quest doesn't exist: left out without a visit
SwiftLevelerCharDB.notOffered, SwiftLevelerCharDB.notOfferedN = {}, {}
local requested = {}
C_QuestLog.RequestLoadQuestByID = function(id) requested[id] = true end
now = now + 5; C.Replan(true)
C.VerifyPickups({ { kind = "pickup", id = 79092 }, { kind = "pickup", id = 78142 } })
assert(requested[79092] and requested[78142], "not asked")
C.QuestLoaded(79092, false)
C.QuestLoaded(78142, true)
assert(SwiftLevelerCharDB.notOffered[79092] == 999, "missing quest not left out")
assert(not SwiftLevelerCharDB.notOffered[78142], "existing quest left out")
-- asked once only
requested = {}
C.VerifyPickups({ { kind = "pickup", id = 78142 } })
assert(not requested[78142], "asked twice")
print("SMOKE45 OK")
