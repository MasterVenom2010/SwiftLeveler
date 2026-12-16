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
IsInInstance = IsInInstance or function() return false, "none" end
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
now = now + 5
local C, B = NS2.Core, NS2.EngineBridge
assert(B and B.On(), "engine not on")
local Eng = SwiftLevelerEngineNS.Engine
print("engine guide:", Eng.GetGuide() and Eng.GetGuide().id, "step", Eng.GetStepIndex(), "/", Eng.GetStepCount())
C.Replan(true)
print("guideName:", C.guideName)
for i, s in ipairs(C.steps or {}) do print(" step", i, s.kind, s.id, s.name, s.target and s.target.pt and "pt" or "-", s.dist and math.floor(s.dist) or "") end
assert(C.steps and #C.steps > 0, "no steps")
assert(C.guideName and C.guideName:find("Leveling"), "no guide name")
assert(rawget(_G, "Polestar") == nil, "touched the global Polestar")
for _, line in ipairs(B.Status()) do print("status:", line) end
local items = B.MenuItems()
local folders = 0 for _, it in ipairs(items) do if it.submenu then folders = folders + 1 local sub = it.submenu() print(" folder", it.text, #sub - 1) end end
assert(folders >= 2, "guide folders missing")
-- Go to: services
local Sv = NS2.Services
local before = #ALLFRAMES
Sv.Scan()
for k = before + 1, #ALLFRAMES do
  local d = ALLFRAMES[k]
  local n = 0
  while rawget(d, "_OnUpdate") and n < 20000 do rawget(d, "_OnUpdate")(d, 0.01) n = n + 1 end
end
assert(Sv.data, "services not scanned")
GetNumSkillLines = function() return 2 end
GetSkillLineInfo = function(i) if i == 1 then return "Professions", true end return "Cooking", false end
for _, it in ipairs(Sv.MenuItems()) do
  print(" goto:", it.text, it.right or "", it.disabled and "(disabled)" or "")
  if it.submenu then for _, x in ipairs(it.submenu()) do print("    ", x.text, x.right or "") end end
end
-- Alt-click on the map
IsAltKeyDown = function() return true end
WorldMapFrame.IsShown = function() return true end
fireAll("GLOBAL_MOUSE_DOWN", "LeftButton")
fireAll("GLOBAL_MOUSE_UP", "LeftButton")
print("map click ->", SwiftLevelerCharDB.point and SwiftLevelerCharDB.point.label, C.steps[1] and C.steps[1].name)
assert(SwiftLevelerCharDB.point and C.steps[1].name:find("45.0"), "alt-click didn't lead there")
-- the arrow: turns and says what to do
GetPlayerFacing = function() return 0.3 end
GetUnitSpeed = function() return 7 end
local okA, errA = pcall(NS2.UI.UpdateArrow)
assert(okA, "arrow: " .. tostring(errA))
print("arrow what:", NS2.UI.ArrowWhat(C.steps[1]))
-- Settings pages (the simple layout) open without errors
for _, pg in ipairs({ "basics", "cards", "more", "profiles", "about", "line", "screen" }) do
  local okS, errS = pcall(NS2.Settings.Toggle, pg)
  assert(okS, "settings " .. pg .. ": " .. tostring(errS))
  if NS2.Settings.IsShown() then pcall(NS2.Settings.Toggle) end
end
print("Settings pages ok")
local okH, errH = pcall(NS2.Hub.Toggle, "guides")
assert(okH, "hub: " .. tostring(errH))
local okM, errM = pcall(NS2.Menus.Main, UIParent)
assert(okM, "menu: " .. tostring(errM))
-- RestedXP: its steps show in Swift Leveler while it runs
SwiftLevelerCharDB.point = nil
local goto1 = { tag = "goto", zone = 1413, x = 52.0, y = 30.5 }
local acc = { tag = "accept", questId = 869, text = "Accept Raptor Thieves" }
local comp = { tag = "complete", questId = 844, text = "Kill Plainstriders" }
local mobEl = { tag = "mob", textOnly = true, mobs = { "Laughing Sister" } }
local colEl = { tag = "collect", id = 5000, qty = 1, itemName = "Etched Phial", text = "Etched Phial: 0/1" }
local step1 = { index = 5, active = true, elements = { goto1, acc, mobEl, colEl } }
goto1.step, acc.step = step1, step1
local step2 = { index = 6, active = false, elements = { comp } }
RXP = { currentGuide = { name = "14-20 The Barrens", steps = { {index=1},{index=2},{index=3},{index=4}, step1, step2 } },
  RXPFrame = { activeSteps = { step1 } }, arrowFrame = { element = goto1 } }
RXPCData = { currentStep = 5 }
RXP.SetStep = function(n) RXP._setTo = n end
assert(NS2.RXP.On(), "RestedXP not seen")
do local okF, errF = pcall(NS2.RXP.FeedMarkers) assert(okF, "markers from guide: " .. tostring(errF)) end
do
  local Sv = NS2.Services
  Sv.data = Sv.data or { vendors = {}, repair = {}, inn = {}, flight = {}, class = {}, prof = {}, riding = {}, weapon = {},
    reagents = {}, bank = {}, auction = {}, mailbox = {}, stable = {}, battle = {}, transmog = {} }
  local items = Sv.MenuItems()
  local wm
  for _, it in ipairs(items) do if it.text == "Weapon master" then wm = it end end
  assert(wm and wm.submenu, "no weapon master submenu")
  local okW, sub = pcall(wm.submenu)
  assert(okW, "weapon submenu: " .. tostring(sub))
  local names = {}
  for _, it in ipairs(sub) do names[#names + 1] = it.text .. (it.right and ("=" .. it.right) or "") end
  print("weapons:", table.concat(names, ", "))
  assert(#sub > 1, "no weapons listed")
end
do
  local okT, errT = pcall(NS2.Menus.HandInTrip, { { id = 869, name = "Raptor Thieves" }, { id = 844, name = "Plainstrider Menace" } })
  assert(okT, "hand-in trip: " .. tostring(errT))
  local cp = SwiftLevelerCharDB.point
  print("hand-in trip:", cp and cp.label, cp and cp.total, C.current and C.current.name)
  assert(cp and cp.goal and cp.goal.type == "handin", "no hand-in trip")
  -- far stop stored first: the next replan moves the nearest one to the front
  local far = { pt = { c = 99, x = 0, y = 0 }, label = "Far stop", goal = { type = "handin", quests = { 869 } } }
  table.insert(cp.queue, 1, { pt = cp.pt, label = cp.label, goal = cp.goal })
  cp.pt, cp.label, cp.goal = far.pt, far.label, far.goal
  C.Replan(true)
  print("after reorder:", SwiftLevelerCharDB.point and SwiftLevelerCharDB.point.label)
  assert(SwiftLevelerCharDB.point.label ~= "Far stop", "far stop still first")
  SwiftLevelerCharDB.point = nil
  C.current = nil
end
do
  local oldLS = LibStub
  LibStub = setmetatable({}, { __call = function(_, name) if name == "HereBeDragons-2.0" then
    return { GetPlayerWorldPosition = function() return 0, 0, 1 end, GetWorldVector = function(_, i, x, y, wx, wy) return 1.25, 240 end } end
    return oldLS and oldLS(name, true) end })
  goto1.wx, goto1.wy, goto1.instance = 10, 10, 1
  local a2, d2 = NS2.RXP.ArrowVector()
  assert(a2 == 1.25 and d2 == 240, "arrow vector not from RestedXP")
  LibStub = oldLS
end
do local pt = { c = 1, x = 5000, y = 5000, m = 1413 } assert(NS2.Paths.Steer(pt) == pt, "arrow not straight to RestedXP's spot") end
RXP.isHidden = true
NS2.RXP.KeepAwake()
assert(RXP.isHidden == false, "RestedXP left asleep while its window is hidden")
C.Replan(true)
print("rxp guide:", C.guideName)
for i, s in ipairs(C.steps) do print("  rxp step", i, s.kind, s.id, s.name, s.target and "pt" or "-") end
assert(C.guideName == "RestedXP · 14-20 The Barrens", "no RestedXP label")
assert(C.steps[1].kind == "pickup" and C.steps[1].id == 869 and C.steps[1].target, "arrow step wrong")
assert(C.steps[1].action:find("Accept Raptor Thieves", 1, true), "RestedXP's words missing")
NS2.UI.Update()
local ci = NS2.UI.cardInfo
assert(ci and ci.kind:find("Step 5", 1, true), "no step number: " .. tostring(ci and ci.kind))
for i,u in ipairs(ci.upcoming or {}) do print("UP",i,u.kind,u.name,u.lines and #u.lines) end
assert(ci.upcoming[1] and ci.upcoming[1].lines and ci.upcoming[1].lines[1]:find("Kill Plainstriders", 1, true), "next card has no lines")
print("next card:", ci.upcoming[1].kind, ci.upcoming[1].lines[1])
if NS2.Cards and NS2.Cards.Refresh then NS2.Cards.Refresh() end
goto1.skip, goto1.completed = true, true
RXP.arrowFrame.element = nil
C.Replan(true)
assert(C.steps[1].target, "reached spot lost the step's map spot")
for i, s in ipairs(C.steps) do print("  after reach", i, s.kind, s.name, s.target and "pt" or "-") end
assert(C.steps[2].target, "kill step without spot got no quest spot")
goto1.skip, goto1.completed = nil, nil
RXP.arrowFrame.element = goto1
C.Replan(true)
C.SkipCurrent()
assert(acc.completed and acc.skip and step1.completed, "skip didn't tick RestedXP's step")
assert(RXP._setTo == 6, "skip didn't move RestedXP on: " .. tostring(RXP._setTo))
SwiftLevelerDB.followRXP = false
C.Replan(true)
assert(not (C.guideName or ""):find("RestedXP"), "switch off didn't work")
SAVED_RXP = RXP RXP = nil SwiftLevelerDB.followRXP = nil

do
  RXP = SAVED_RXP
  SwiftLevelerDB.followRXP = true
  goto1.x, goto1.y = 52.0, 95.0  -- ~650 yd south
  goto1.skip, goto1.completed = nil, nil
  RXP.arrowFrame.element = goto1
  C.Replan(true)
  local pos, tp = C.state.pos, C.steps[1].target and C.steps[1].target.pt
  print("POS", pos.c, pos.x, pos.y, "FIRST", C.steps[1].kind, C.steps[1].name, tp and tp.x, tp and tp.y)
  local tgt = C.steps[1].target.pt
  SwiftLevelerCharDB.flights = {
    ["Here"] = { c = pos.c, x = pos.x + 5, y = pos.y, m = 1413, mx = 0.52, my = 0.30 },
    ["There"] = { c = tgt.c, x = tgt.x + 5, y = tgt.y, m = 1413, mx = 0.52, my = 0.95 },
  }
  C.noTravelUntil = 0 NS2.Travel.ResetCache()
  C.Replan(true)
  for i, st in ipairs(C.steps) do if i < 4 then print("STEP", i, st.kind, st.name) end end
  assert(C.steps[1].kind == "fly", "no flight offered with RestedXP on")
  -- skip the flight: it stays off for this step only
  C.SkipCurrent()
  assert(C.steps[1].kind ~= "fly", "skipped flight came back at once")
  -- kept steady: after a fresh choice, a re-plan where walking edges ahead keeps the flight
  C.noTravelUntil = 0 C.noTravelFor = nil NS2.Travel.ResetCache()
  C.Replan(true)
  assert(C.steps[1].kind == "fly", "flight not offered again")
  local saveFlights = SwiftLevelerCharDB.flights
  SwiftLevelerCharDB.flights = {} NS2.Travel.ResetCache()
  C.Replan(true)
  print("STEADY", C.steps[1].kind)
  assert(C.steps[1].kind == "fly", "flight flickered off on one re-plan")
  SwiftLevelerCharDB.flights = saveFlights NS2.Travel.ResetCache()
  SlashCmdList["SWIFTLEVELER"]("travel")
  print("BEST", NS2.Travel.Best(C.state.pos, tgt, C.state.speed), "speed", C.state.speed, "noTravel", C.noTravelUntil, "taxi", UnitOnTaxi and UnitOnTaxi("player"))
end
print("SMOKE56 OK")
