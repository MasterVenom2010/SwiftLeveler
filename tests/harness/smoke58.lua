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
local logq = { {questID=914, title="Leaders of the Fang"}, {questID=1486, title="Deviate Hides"}, {questID=962, title="Serpentbloom"} }
C_QuestLog = {
  GetNumQuestLogEntries = function() return #logq end,
  GetInfo = function(i) return logq[i] end,
  IsComplete = function(id) return false end,
  IsFailed = function() return false end,
  GetQuestObjectives = function(id)
    if id == 914 then return {
      {text="Gem of Cobrahn: 1/1", type="item", finished=true, numRequired=1, numFulfilled=1},
      {text="Gem of Anacondra: 0/1", type="item", finished=false, numRequired=1, numFulfilled=0},
      {text="Gem of Pythas: 0/1", type="item", finished=false, numRequired=1, numFulfilled=0},
      {text="Gem of Serpentis: 0/1", type="item", finished=false, numRequired=1, numFulfilled=0}} end
    if id == 1486 then return {{text="Deviate Hide: 6/20", type="item", finished=false, numRequired=20, numFulfilled=6}} end
    if id == 962 then return {{text="Serpentbloom: 3/10", type="item", finished=false, numRequired=10, numFulfilled=3}} end
    return {}
  end,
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
MAPHOOKS = {}
WorldMapFrame.ScrollContainer = { Child = newStub(), HookScript = function(self, n, fn) MAPHOOKS[n] = fn end,
  GetNormalizedCursorPosition = function() return 0.45, 0.58 end, IsMouseOver = function() return true end }
WorldMapFrame.GetMapID = function() return 1413 end
-- every file in the toc's order (the engine first)
local toc = {}
for line in io.lines("/home/claude/build/SwiftLeveler/SwiftLeveler.toc") do
  line = line:gsub("\r", "")
  if line ~= "" and not line:find("^#") then toc[#toc + 1] = (line:gsub("\\", "/")) end
end
C_Timer.NewTimer = function(_, fn) timers[#timers+1] = fn return { Cancel = function() end } end
C_Timer.NewTicker = function(_, fn) return { Cancel = function() end } end
geterrorhandler = function() return function(e) print("ERRH", e) end end
IsInInstance = function() return INSIDE or false, INSIDE and "party" or "none" end
GetInstanceInfo = function() return INSIDE and "Wailing Caverns" or "Kalimdor" end
UnitName = UnitName or function() return "Tester", nil end
UnitIsGhost = UnitIsGhost or function() return false end
UnitIsDeadOrGhost = UnitIsDeadOrGhost or function() return false end
UnitExists = UnitExists or function(u) return u == "player" end
GetRealmName = GetRealmName or function() return "Test" end
UnitAffectingCombat = UnitAffectingCombat or function() return false end
GetBindLocation = GetBindLocation or function() return "Crossroads" end
IsLoggedIn = function() return LOGGEDIN end
debugprofilestop = debugprofilestop or function() return GetTime() * 1000 end
GetBuildInfo = GetBuildInfo or function() return "1.60.1", "1", "Dec 1 2026", 16001 end
for _, f in ipairs(toc) do
  local fn, err = loadfile("/home/claude/build/SwiftLeveler/" .. f)
  if not fn then error(f .. ": " .. tostring(err)) end
  local ok, e = pcall(fn, "SwiftLeveler", NS2)
  if not ok then error(f .. ": " .. tostring(e)) end
end
print("toc files:", #toc)
local function fireAll(ev, ...)
  for _, f in ipairs(ALLFRAMES) do
    local h = rawget(f, "_OnEvent")
    if h then local ok, e = pcall(h, f, ev, ...) if not ok then print("EVERR", ev, e) end end
  end
end
fireAll("ADDON_LOADED", "SwiftLeveler")
LOGGEDIN = true
fireAll("PLAYER_LOGIN")
fireAll("PLAYER_ENTERING_WORLD", true, false)
for _ = 1, 4 do local t = timers timers = {} for _, fn in ipairs(t) do local ok, e = pcall(fn) if not ok then print("TIMERERR", e) end end end
fireAll("QUEST_LOG_UPDATE")
for _ = 1, 4 do local t = timers timers = {} for _, fn in ipairs(t) do local ok, e = pcall(fn) if not ok then print("TIMERERR", e) end end end

-- the quest index builds in the background (frames with OnUpdate)
for _ = 1, 3 do
  for _, d in ipairs(ALLFRAMES) do
    local n = 0
    local u = rawget(d, "_OnUpdate")
    while u and n < 5000 and d.__indexer ~= false do
      local ok = pcall(u, d, 0.01) n = n + 1
      if not ok then break end
      local u2 = rawget(d, "_OnUpdate") if u2 ~= u then u = u2 end
      if NS2.Planner.index then break end
    end
    if NS2.Planner.index then break end
  end
  local t = timers timers = {} for _, fn in ipairs(t) do pcall(fn) end
end
print("index:", NS2.Planner.index ~= nil, "ready")

INSIDE = true
NS2.Core.Replan(true)
fireAll("ZONE_CHANGED_NEW_AREA")
for _ = 1, 4 do local t = timers timers = {} for _, fn in ipairs(t) do local ok, e = pcall(fn) if not ok then print("TIMERERR", e) end end end
local ok, e = pcall(NS2.DungeonBrief.Refresh)
print("REFRESH", ok, e)
local p = NS2.DungeonBrief.panel
print("SHOWN", p and p:IsShown())
print("TITLE", p and p.title:GetText())
print("BODY\n" .. tostring(NS2.DungeonBrief.lastBody))
print("BANNER", NS2.DungeonBrief.lastBanner)
print("CURRENT", NS2.Core.current and NS2.Core.current.kind, NS2.Core.current and NS2.Core.current.name)
INSIDE = false
pcall(NS2.DungeonBrief.Refresh)
print("HIDDEN AFTER LEAVING", p and not p:IsShown())
print("SMOKE58 OK")
INSIDE = true
print("DB", SwiftLevelerDB.dungeonBrief, _G.LibQuestieDB ~= nil, NS2.Core.state ~= nil)
local okI, inside = pcall(NS2.Planner.DungeonInside, NS2.Core.state)
print("INSIDE", okI, inside and inside.name, inside and inside.d ~= nil, inside and inside.quests and #inside.quests)
