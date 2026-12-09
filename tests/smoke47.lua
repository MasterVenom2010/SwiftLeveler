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
local G = NS2.GroundLine
SwiftLevelerDB.lineStyle = "wisp"
SwiftLevelerDB.guide = "line"
SwiftLevelerCharDB.hidden, SwiftLevelerCharDB.paused = false, false
UIParent.IsShown = function() return true end
WorldFrame = WorldFrame or newStub()
GetCameraZoom = GetCameraZoom or function() return 15 end
local cur = C.current
assert(cur and cur.target, "no step")
-- stand ~150 yd from the stop, so the wisp has room to lead
local tgt = cur.target.pt
local here0 = C.PlayerPoint()
print("stop is", math.floor(NS2.Planner.dist(here0, tgt) or -1), "yd away")
px = px + 0.15 py = py + 0.15
now = now + 5 C.Replan(true)
cur = C.current tgt = cur.target.pt
print("now the stop is", math.floor(NS2.Planner.dist(C.PlayerPoint(), tgt) or -1), "yd away")
local function check(label, indoors)
  IsIndoors = function() return indoors end
  for i = 1, 40 do now = now + 0.05 local ok, err = pcall(G.Update, now) if not ok then error("wisp draw: " .. tostring(err)) end end
  local here = C.PlayerPoint()
  local w = G.wispAt
  assert(w, label .. ": wisp not placed (" .. tostring(G.reason) .. ")")
  local dx, dy = w.x - here.x, w.y - here.y
  local d = math.sqrt(dx * dx + dy * dy)
  local tx, ty = tgt.x - here.x, tgt.y - here.y
  local dot = (dx * tx + dy * ty) / (d * math.sqrt(tx * tx + ty * ty))
  print(label, ("wisp %.1f yd away, toward the stop: %.2f"):format(d, dot))
  return d, dot
end
-- face the stop
do local h = C.PlayerPoint() local a = math.atan2(tgt.y - h.y, tgt.x - h.x) GetPlayerFacing = function() return a end end
local d, dot = check("outdoors", false)
assert(d >= 9.5, "outdoors the wisp sits too close: " .. d)
assert(not G.wispAt.away, "seen as facing away while facing it")
assert(dot > 0.7, "outdoors the wisp isn't ahead toward the stop")
local d2 = check("indoors", true)
assert(d2 >= 2.5 and d2 <= 4.5, "indoors lead wrong: " .. d2)
-- walk 25 yd to the side of the line laid when the step began: still ahead toward the stop
IsIndoors = function() return false end
local h = C.PlayerPoint()
local vx, vy = tgt.x - h.x, tgt.y - h.y
local L = math.sqrt(vx * vx + vy * vy)
-- move sideways (perpendicular) by 25 yd through the map position
local sx, sy = -vy / L * 25, vx / L * 25
C.PlayerPoint = (function(orig) return function() local p = orig() p.x, p.y = p.x + sx, p.y + sy return p end end)(C.PlayerPoint)
NS2.Core.LivePos = C.PlayerPoint
local d3, dot3 = check("off the line", false)
assert(dot3 > 0.9, "off the line, the wisp points sideways (" .. dot3 .. ")")
-- turn your back on it: it moves out and beckons
do local h = C.PlayerPoint() local a = math.atan2(tgt.y - h.y, tgt.x - h.x) + math.pi GetPlayerFacing = function() return a end end
local d4 = check("facing away", false)
assert(G.wispAt.away, "facing away not noticed")
assert(d4 >= 12.5, "facing away: not further out (" .. d4 .. ")")
-- a walk that bends: 6 yd straight on, then a right angle. The wisp waits at the corner.
do
  local h = C.PlayerPoint()
  local vx, vy = tgt.x - h.x, tgt.y - h.y
  local L = math.sqrt(vx * vx + vy * vy) local ux, uy = vx / L, vy / L
  local corner = { c = h.c, x = h.x + ux * 6, y = h.y + uy * 6 }
  local px2, py2 = -uy, ux
  local route = { { c = h.c, x = h.x, y = h.y }, corner, { c = h.c, x = corner.x + px2 * 40, y = corner.y + py2 * 40 } }
  NS2.Paths.Route = function() return route end
  NS2.Paths.RouteKind = function() return "full" end
  NS2.Paths.Untangle = function(r) return r end
  local a = math.atan2(uy, ux) GetPlayerFacing = function() return a end
  for i = 1, 40 do now = now + 0.05 G.Update(now) end
  local w = G.wispAt
  local dc = math.sqrt((w.x - corner.x) ^ 2 + (w.y - corner.y) ^ 2)
  local along = (w.x - corner.x) * px2 + (w.y - corner.y) * py2
  print(("bend: wisp %.1f yd from the corner, %.1f yd into the new way"):format(dc, along))
  assert(dc <= 3 and along > 1, "the wisp doesn't wait at the corner")
  -- you reach the corner: it moves on down the new way
  local cx, cy = corner.x, corner.y
  C.PlayerPoint = function() return { c = h.c, x = cx, y = cy, m = h.m, mx = h.mx, my = h.my } end
  NS2.Core.LivePos = C.PlayerPoint
  for i = 1, 40 do now = now + 0.05 G.Update(now) end
  local w2 = G.wispAt
  local along2 = (w2.x - corner.x) * px2 + (w2.y - corner.y) * py2
  print(("at the corner: wisp %.1f yd down the new way"):format(along2))
  assert(along2 >= 8, "didn't move on after the corner")
end
print("SMOKE47 OK")
