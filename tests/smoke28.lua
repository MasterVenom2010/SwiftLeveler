time = os.time; date = os.date
GetItemCount = nil; IsSpellKnown = nil; GetCVarBool = nil
C_Item = { GetItemCount = function() return 1 end, GetItemIconByID = function() return 1 end }
local function V(x,y) return CreateVector2D(x,y) end
local stubMT
local function newStub()
  local f = setmetatable({}, stubMT); if ALLFRAMES then ALLFRAMES[#ALLFRAMES+1]=f end return f
end
stubMT = { __index = function(t,k)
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
UnitRace = function() return "Troll","Troll",8 end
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
for _, f in ipairs({"Locale.lua","DungeonData.lua","Planner.lua","UI.lua","Markers.lua","MapPins.lua","GroundLine.lua","Dungeons.lua","Travel.lua","Paths.lua","ProfData.lua","MapExtras.lua","Extras.lua","Settings.lua","Hub.lua","Assist.lua","Tabs.lua","Tools.lua","Routes.lua","Goals.lua","Plus.lua","Plus2.lua","Plus3.lua","RecordedGuides.lua","Plus4.lua","Compat.lua","Core.lua"}) do assert(loadfile("/home/claude/build/SwiftLeveler/"..f))("SwiftLeveler", NS2) end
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
CreateFrame = function() local f = realCreate() mev = mev or f return f end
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
NS2.UI.UpdateArrow()
-- simulate turning in 844
logq = { logq[1] }
fire(evf, "QUEST_TURNED_IN", 844)
for _, fn in ipairs(timers) do fn() end timers = {}
print("after turn-in current:", C.current.kind, C.current.name)
SlashCmdList.SWIFTLEVELER("skip")
SlashCmdList.SWIFTLEVELER("")
SlashCmdList.SWIFTLEVELER("help")
AcceptQuest=function() print("ACCEPTED") end; GetQuestID=function() return 848 end; fire(evf, "QUEST_DETAIL"); GetQuestID=function() return 6365 end; fire(evf, "QUEST_DETAIL")

-- add a second quest to the log and pick it
logq = { {questID=869, title="Raptor Thieves"}, {questID=855, title="Centaur Bracers"} }
fire(evf, "QUEST_LOG_UPDATE")
now = now + 10
-- simulate mouse down
for _, fr in ipairs(ALLFRAMES) do local h = rawget(fr, "_OnEvent") if h and fr ~= evf then h(fr, "GLOBAL_MOUSE_DOWN") end end
HOOKS.SetSelectedQuest(855)
print("focused:", SwiftLevelerCharDB.focus, C.current.kind, C.current.name, C.current.focused, C.current.target and C.current.target.label)
now = now + 5; C.Replan(false)
print("still:", C.current.name)
-- selection without click (game auto-select) is ignored
now = now + 5
HOOKS.SetSelectedQuest(869)
print("after auto-select:", SwiftLevelerCharDB.focus)
SlashCmdList.SWIFTLEVELER("best")
print("after best:", SwiftLevelerCharDB.focus, C.current.kind, C.current.name)
-- focus again then turn in
for _, fr in ipairs(ALLFRAMES) do local h = rawget(fr, "_OnEvent") if h and fr ~= evf then h(fr, "GLOBAL_MOUSE_DOWN") end end
HOOKS.SetSelectedQuest(855)
logq = { {questID=869, title="Raptor Thieves"} }
fire(evf, "QUEST_TURNED_IN", 855)
for _, fn in ipairs(timers) do fn() end timers = {}
print("after turn-in:", SwiftLevelerCharDB.focus, C.current.name)

-- markers: find a raptor npc that drops the Raptor Head
local Q,N,O,I = NS2.Planner.Entities()
logq = { {questID=869, title="Raptor Thieves"} }
C_QuestLog.GetQuestObjectives = function(id) return {{text="Raptor Head: 2/12", finished=false, numRequired=12, numFulfilled=2}} end
fire(evf, "QUEST_LOG_UPDATE"); now = now + 5; NS2.Core.Replan(true)
local obj = Q.Get(869, "objectives")
local item = obj[3] and obj[3][1] and obj[3][1][1]
local npc = item and I.Get(item, "npcDrops")[1]
print("raptor head item", item, "npc", npc, N.Get(npc,"name"))
PLATES.nameplate1 = newStub(); GUIDS.nameplate1 = "Creature-0-1-2-3-"..npc.."-0000"
PLATES.nameplate2 = newStub(); GUIDS.nameplate2 = "Creature-0-1-2-3-99999-0000"
local h = rawget(mev, "_OnEvent")
h(mev, "NAME_PLATE_UNIT_ADDED", "nameplate1")
h(mev, "NAME_PLATE_UNIT_ADDED", "nameplate2")
print("active markers", NS2.Markers.ActiveCount()); NS2.Markers.RefreshMap()
NS2.MapPins.Init(); NS2.MapPins.UpdateMinimap(); NS2.MapPins.UpdateWorldMap()
SlashCmdList.SWIFTLEVELER("far off")

-- Dungeons
local P = NS2.Planner
local list = P.BuildDungeons()
print("dungeons:", #list, P.DebugInfo())
for i, d in ipairs(list) do if i <= 40 then io.write(d.name, " ", d.minLvl, "-", d.maxLvl, " q", #d.quests, "; ") end end print()
local st = NS2.Core.state
for _, d in ipairs(list) do
  if d.name == "Wailing Caverns" then
    print("WC status", P.DungeonStatus(d, st))
    NS2.Core.SetDungeon(d.id)
    print("current:", NS2.Core.current and NS2.Core.current.kind, NS2.Core.current and NS2.Core.current.name)
    for i, s in ipairs(NS2.Core.steps) do print("  ", s.kind, s.name, s.dist and math.floor(s.dist), s.target and s.target.label) end
  end
end
NS2.Dungeons.Toggle()
NS2.UI.Update()
SlashCmdList.SWIFTLEVELER("best")
print("after best, dungeon:", SwiftLevelerCharDB.dungeon, NS2.Core.current and NS2.Core.current.name)


print("=== 1.5 features")
tinsert = table.insert; UISpecialFrames = {}; Minimap = Minimap or newStub()
GetCursorPosition = function() return 0,0 end
InCombatLockdown = function() return false end
GetItemCount = GetItemCount or function() return 0 end
GetBindingKey = function() return nil end
GetItemSpell = function() return nil end

GetInventoryItemDurability = function() return 50, 50 end
UnitOnTaxi = function() return false end
GetItemCooldown = function() return 0, 0 end
UnitIsDead = function() return false end
issecretvalue = nil
SOUNDKIT = { RAID_WARNING = 8959 }; PlaySound = function() print("SOUND") end
RaidWarningFrame = newStub(); RaidNotice_AddMessage = function(_, t) print("RAIDWARN", t) end
ChatTypeInfo = {}
local C, E, T = NS2.Core, NS2.Extras, NS2.Travel
-- settings + minimap
NS2.Settings.Toggle(); NS2.Settings.Refresh(); NS2.Settings.Toggle()
print("settings ok, autoReward default", SwiftLevelerDB.autoReward, "useFlights", SwiftLevelerDB.useFlights)
-- services scan
local drv = {}
local rc = CreateFrame
CreateFrame = function(...) local f = rc(...) drv[#drv+1] = f return f end
E.ScanServices()
CreateFrame = rc
for _, d in ipairs(drv) do local u = rawget(d,"_OnUpdate") local n=0 while u and n < 100000 do u(d) n=n+1 u = rawget(d,"_OnUpdate") end end
print("trainers", E.trainers and #E.trainers, "repairs", E.repairs and #E.repairs)
for i=1,math.min(5,#E.trainers) do io.write(NS2.Planner.get(LibQuestieDB.Npc, E.trainers[i], "name") or "?", "; ") end print()
-- level 18 -> train step
UnitLevel = function() return 18 end
SwiftLevelerCharDB.trainedLevel = 16
now = now + 10; C.Replan(true)
for i=1,4 do local s=C.steps[i] if s then print(" ", s.kind, s.name, s.dist and math.floor(s.dist), s.target and s.target.label, s.soft) end end
-- repair
GetInventoryItemDurability = function(slot) if slot == 5 then return 1, 80 end return 50, 50 end
now = now + 10; C.Replan(true)
print("first after low durability:", C.current.kind, C.current.name, C.current.target and C.current.target.label, "then", C.steps[2].kind)
NS2.UI.Update()
GetInventoryItemDurability = function() return 50, 50 end
SwiftLevelerCharDB.trainedLevel = 18
now = now + 10; C.Replan(true)
print("now:", C.current.kind, C.current.name)
-- skip a non-quest step
-- flight: dungeon far away
local list = NS2.Planner.BuildDungeons()
for _, d in ipairs(list) do if d.name == "Ragefire Chasm" then C.SetDungeon(d.id) end end
local tgt = C.steps[2] and C.steps[2].target or C.current.target
print("before flights first:", C.current.kind, C.current.name, C.current.dist and math.floor(C.current.dist))
local p = C.state.pos
SwiftLevelerCharDB.flights = {
  ["Crossroads, The Barrens"] = { c = p.c, x = p.x + 20, y = p.y, m = p.m, mx = p.mx, my = p.my },
}
-- far target: find last step target (entrance)
local last = C.steps[#C.steps]
local lp = last.target.pt
SwiftLevelerCharDB.flights["Orgrimmar, Durotar"] = { c = lp.c, x = lp.x + 30, y = lp.y, m = lp.m, mx = lp.mx, my = lp.my }
print("Best to entrance:", T.Best(p, lp, 7))
-- make the far step first by moving the planner: focus via direct check of travel step
local secs, mode, info = T.Best(p, lp, 7)
print("mode", mode, info and info.toName)
-- hearth
C_Item.GetItemCount = function(id) return id == 6948 and 1 or 0 end
GetItemCooldown = function() return 0, 0 end
if C_Container then C_Container.GetItemCooldown = function() return 0,0 end end
SwiftLevelerCharDB.home = { c = lp.c, x = lp.x, y = lp.y + 10, m = lp.m, mx = lp.mx, my = lp.my, name = "Orgrimmar" }
SwiftLevelerCharDB.flights = nil
print("hearth ready", T.HearthReady(), "best", T.Best(p, lp, 7))
now = now + 10; C.Replan(true)
print("with hearth home near RFC, first:", C.current.kind, C.current.name, C.current.note)
SwiftLevelerCharDB.home = nil
SwiftLevelerCharDB.flights = { A = { c = p.c, x = p.x + 20, y = p.y, m = p.m, mx = p.mx, my = p.my }, B = { c = lp.c, x = lp.x + 30, y = lp.y, m = lp.m, mx = lp.mx, my = lp.my } }
now = now + 10; C.Replan(true)
print("with flights, first:", C.current.kind, C.current.name, C.current.note)
SlashCmdList.SWIFTLEVELER("skip")
print("after skipping travel:", C.current.kind, C.current.name)
C.ClearFocus()
-- rewards
GetNumQuestChoices = function() return 2 end
GetQuestItemLink = function(_, i) return "item:" .. (100 + i) end
GetItemInfo = function(link)
  local id = tonumber(tostring(link):match("(%d+)"))
  if id == 101 then return "Plate Helm", link, 2, 20, 15, "Armor", "Plate", 1, "INVTYPE_HEAD", 1, 500, 4, 4 end
  if id == 102 then return "Cloth Robe", link, 2, 20, 15, "Armor", "Cloth", 1, "INVTYPE_CHEST", 1, 300, 4, 1 end
  if id == 103 then return "Old Shirt", link, 1, 10, 1, "Armor", "Cloth", 1, "INVTYPE_CHEST", 1, 5, 4, 1 end
end
GetItemStats = function(link)
  local id = tonumber(tostring(link):match("(%d+)"))
  if id == 101 then return { ITEM_MOD_STRENGTH_SHORT = 10, RESISTANCE0_NAME = 300 } end
  if id == 102 then return { ITEM_MOD_INTELLECT_SHORT = 5, ITEM_MOD_SPIRIT_SHORT = 4 } end
  return {}
end
GetInventoryItemLink = function(_, slot) if slot == 5 then return "item:103" end end
print("reward pick:", E.PickReward())
GetQuestReward = function(i) print("GOT REWARD", i) end
fire(evf, "QUEST_COMPLETE")
-- item button for hearth step
E.UpdateItemButton({ kind = "hearth" })
print("item button item:", SwiftLevelerItemButton and SwiftLevelerItemButton.itemID)
-- rare
UnitClassification = function() return "rare" end
UnitName = function() return "Ghost Howl" end
UIParent = UIParent
for _, fr in ipairs(ALLFRAMES) do local h = rawget(fr, "_OnEvent") if h then pcall(h, fr, "NAME_PLATE_UNIT_ADDED", "nameplate1") end end
-- trainer closed
TRAINER_UNIT = true
SlashCmdList.SWIFTLEVELER("settings")
NS2.UI.Update()
for _, lv in ipairs({24, 30}) do
  UnitLevel = function() return lv end
  SwiftLevelerCharDB.trainedLevel = lv
  now = now + 10; C.Replan(true)
  print("level", lv, "first:", C.current and C.current.kind, C.current and C.current.name, C.current and C.current.count, C.current and C.current.danger)
  for i=2,4 do local s=C.steps[i] if s then print("   ", s.kind, s.name, s.dist and math.floor(s.dist), s.danger) end end
end
do
  local st = C.state
  local _, w = C_Map.GetWorldPosFromMapPos(1411, CreateVector2D(0.43, 0.68))
  st.pos = { c = 1, x = w.x, y = w.y, m = 1411, mx = 0.43, my = 0.68 }
  st.level = 30
  st.pickupRange = 300
  local steps = NS2.Planner.Plan(st)
  print("valley lvl30 steps", #steps)
  for i=1,4 do local s=steps[i] if s then print("   ", s.kind, s.name, s.count, s.dist and math.floor(s.dist), s.xp) end end
end
print("=== 1.6")
GetNumTalentTabs = function() return 3 end
GetNumTalents = function(tab) return 3 end
local TAL = { {"Unbreakable Will","Wand Specialization","Inner Focus"}, {"Healing Focus","Holy Specialization","Spiritual Healing"}, {"Spirit Tap","Blackout","Mind Flay"} }
RANKS = {}
GetTalentInfo = function(tab, i) local n = TAL[tab][i] local tier = (i == 3) and 3 or 1
  return n, 1, tier, i, RANKS[n] or 0, (n:find("Mind Flay") or n:find("Inner")) and 1 or 5, nil, true end
UnitCharacterPoints = function() return 1 end
UnitLevel = function() return 18 end
print("next talent:", NS2.More.NextTalent())
RANKS["Wand Specialization"] = 5
print("next talent:", NS2.More.NextTalent())
RANKS["Spirit Tap"] = 5; RANKS["Blackout"]=0
print("next talent (mind flay needs 10 in shadow, only 5):", NS2.More.NextTalent())
SwiftLevelerCharDB.trainedLevel = 18
now = now + 10; C.Replan(true)
for i=1,3 do local s=C.steps[i] if s then print("  ", s.kind, s.name) end end
NS2.UI.Update()
-- junk
C_Container = { GetContainerNumSlots = function(b) return b == 0 and 2 or 0 end,
  GetContainerItemInfo = function(b, s) if s == 1 then return { hyperlink = "item:999", quality = 0, stackCount = 3 } end return { hyperlink = "item:101", quality = 2, stackCount = 1 } end,
  UseContainerItem = function(b, s) print("SELL", b, s) end,
  GetContainerNumFreeSlots = function(b) return b == 0 and 1 or 0, 0 end }
local gii = GetItemInfo
GetItemInfo = function(l) if tostring(l):find("999") then return "Junk", l, 0, 1, 1, "", "", 1, "", 1, 25 end return gii(l) end
CanMerchantRepair = function() return true end; GetRepairAllCost = function() return 1234, true end
GetMoney = function() return 100000 end; RepairAllItems = function() print("REPAIRED") end
IsShiftKeyDown = function() return false end
for _, fr in ipairs(ALLFRAMES) do local h = rawget(fr, "_OnEvent") if h then pcall(h, fr, "MERCHANT_SHOW") end end
print("free bag slots", NS2.More.FreeBagSlots())
-- party
IsInGroup = function() return true end; IsInRaid = function() return false end
C_ChatInfo = { SendAddonMessage = function(p, t, ch) print("ADDONMSG", p, t, ch) end }
UnitInParty = function() return true end; UnitInRaid = function() return false end
NS2.More.SendStep({ kind = "do", id = 869 })
for _, fr in ipairs(ALLFRAMES) do local h = rawget(fr, "_OnEvent") if h then pcall(h, fr, "CHAT_MSG_ADDON", "SWIFTLVL", "do:869", "PARTY", "Bob-Server") end end
print("party on 869:", table.concat(NS2.More.PartyOn(869) or {}, ","))
-- taxi
TaxiNodeName = function(i) return i == 1 and "Thunder Bluff" or "Crossroads" end
NumTaxiNodes = function() return 2 end; TaxiNodeGetType = function(i) return i == 1 and "CURRENT" or "REACHABLE" end
print("=== 1.7")
GetLocale = function() return "enUS" end
local Pl = NS2.Planner
-- chains
local any = 0
for _, e in ipairs(Pl.index) do local c = Pl.ChainXP(e.id, 16) if c > 0 then any = any + 1 end end
print("quests with chain value at 16:", any, "e.g. 869 chain", Pl.ChainXP(869, 16), "ChainTo 855", table.concat(Pl.ChainTo(855), ","))
-- lookup build
ODB_ALL = true
local drv2 = {}
local rc2 = CreateFrame
CreateFrame = function(...) local f = rc2(...) drv2[#drv2+1] = f return f end
Pl.BuildLookup(function() print("lookup built") end)
CreateFrame = rc2
for _, d in ipairs(drv2) do local u = rawget(d,"_OnUpdate") local n=0 while u and n < 200000 do u(d) n=n+1 u = rawget(d,"_OnUpdate") end end
print("names", Pl.names and #Pl.names, "rares", Pl.rares and #Pl.rares)
local r, total = Pl.Search("raptor", 5)
for _, x in ipairs(r) do print("  found", x.kind, x.id, x.name) end
print("total raptor", total)
-- class quests, reps, attunements
print("class quests", #Pl.ClassQuests())
local nrep = 0 for k in pairs(Pl.RepQuests()) do nrep = nrep + 1 end
print("rep factions", nrep)
for _, a in ipairs(Pl.Attunements()) do print("  attune", a.name, #a.quests) end
-- dungeon details
for _, d in ipairs(Pl.BuildDungeons()) do if d.name == "Wailing Caverns" then
  local b, q = Pl.DungeonDetails(d)
  io.write("WC bosses: ") for _, x in ipairs(b) do io.write(x.name, "; ") end print()
  print("WC quests", #q, q[1] and q[1].name, q[1] and q[1].rewards and #q[1].rewards)
end end
-- guides via Core
UnitLevel = function() return 16 end
C.SetGuide("Priest quests", Pl.ClassQuests())
print("guide current:", C.current and C.current.kind, C.current and C.current.name, C.guideName)
NS2.UI.Update()
SlashCmdList.SWIFTLEVELER("best")
-- go to point
local pts = Pl.npcPoints(3254)
C.GoToPoint(pts[1].pt, "Sunscale Lashtail")
print("point current:", C.current.kind, C.current.name)
SlashCmdList.SWIFTLEVELER("best")
-- hub sections
GetFactionInfoByID = function(id) return "Faction " .. id end
GetNumSkillLines = function() return 3 end
GetSkillLineInfo = function(i) if i == 1 then return "Professions", true end if i == 2 then return "Herbalism", false, nil, 75, 0, 0, 75 end return "Alchemy", false, nil, 60, 0, 0, 150 end
for _, sec in ipairs({"guides","lookup","dungeons","rares","professions","talents"}) do
  NS2.Hub.Toggle(sec)
  local its = NS2.Hub.Items()
  print("hub", sec, #its)
  for i = 1, math.min(6, #its) do local it = its[i] print("   ", it.header or it.text, it.right) end
end
NS2.Hub.Toggle("lookup")
SlashCmdList.SWIFTLEVELER("lookup raptor")
-- travel with zeppelin: player in Durotar near tower, target in Tirisfal
local p0 = { c = 1, x = 0, y = 0 }
local _, w = C_Map.GetWorldPosFromMapPos(1411, CreateVector2D(0.508, 0.14))
local _, w2 = C_Map.GetWorldPosFromMapPos(1420, CreateVector2D(0.5, 0.5))
print("travel:", NS2.Travel.Best({c=1,x=w.x,y=w.y,m=1411}, {c=1,x=w2.x,y=w2.y,m=1420}, 7))
-- assist bits
NS2.Assist.ShowWelcome()
NS2.Assist.UpdateButtons()
NS2.Settings.Toggle(); NS2.Settings.Toggle()
SwiftLevelerDB.skin = "blizzard"; NS2.UI.ApplySkin()
SlashCmdList.SWIFTLEVELER("skip"); SlashCmdList.SWIFTLEVELER("undo")
print("upgrade gain", NS2.Extras.UpgradeGain("item:102"))
print("=== 1.8")
local Pl = NS2.Planner
local walkPos
local realPP = C.PlayerPoint
C.PlayerPoint = function() return walkPos end
UnitOnTaxi = function() return false end; UnitIsDeadOrGhost = function() return false end
NS2.Paths.Init()
local learnTick = TICK
local _, a = C_Map.GetWorldPosFromMapPos(1413, CreateVector2D(0.30, 0.30))
-- walk east 600 yd, then north 600 yd, crossing into a "zone" 1440 halfway north
for i = 0, 40 do walkPos = { c = 1, x = a.x + i * 15, y = a.y, m = 1413 } learnTick() end
for i = 1, 40 do walkPos = { c = 1, x = a.x + 600, y = a.y - i * 15, m = i > 20 and 1440 or 1413 } learnTick() end
print("learned:", NS2.Paths.Stats())
-- steer from start to end: should point along the east leg, not diagonally
C.state.pos = { c = 1, x = a.x, y = a.y, m = 1413 }
local goal = { c = 1, x = a.x + 600, y = a.y - 600, m = 1440 }
local s1 = NS2.Paths.Steer(goal)
print(("steer: dx %.0f dy %.0f (goal dx 600 dy -600)"):format(s1.x - a.x, s1.y - a.y))
C.PlayerPoint = realPP
-- professions
print("prof step alchemy 120:", NS2.ProfStep and table.concat(NS2.ProfStep("Alchemy", 120), " "))
-- hub new pages
for _, sec in ipairs({"collect","explore","guides","professions"}) do
  NS2.Hub.Toggle(sec)
  local its = NS2.Hub.Items()
  print("hub", sec, #its)
  for i = 1, math.min(5, #its) do local it = its[i] print("   ", it.header or it.text, it.right) end
end
-- community guide
print("register:", SwiftLevelerAPI.RegisterGuide({ name = "Test route", author = "me", quests = { 869, 855 } }))
NS2.Hub.Toggle("guides")
-- point tour
local pts = { { pt = Pl.npcPoints(3254)[1].pt, label = "A" }, { pt = Pl.npcPoints(3254)[2].pt, label = "B" } }
C.GoToPoints("Tour", pts)
print("tour current:", C.current.kind, C.current.name)
SlashCmdList.SWIFTLEVELER("best")
SlashCmdList.SWIFTLEVELER("paths")
GetMinimapShape = function() return "SQUARE" end
GetCVar = function() return "0" end
GetPlayerFacing = function() return 0 end
NS2.MapPins.UpdateTrail(0.1); NS2.MapPins.UpdateTrail(0.1)
print("trail ok")
print("=== 1.9")
time = os.time; date = os.date
GetBuildInfo = function() return "1.60.1", "5465", "", 16001 end
C_Map.GetMapInfo = C_Map.GetMapInfo or function(m) return { name = "Map " .. m, mapType = 3 } end
print("zones", #NS2.Planner.Zones(), "levels 1413", NS2.Planner.ZoneLevels(1413) and table.concat(NS2.Planner.ZoneLevels(1413), "-"))
local st = C.state
print("pickups on 1413", #NS2.Planner.PickupsOnMap(st, 1413))
NS2.Tools.StepChanged(C.current); now = now + 40; NS2.Tools.StepChanged(C.current)
NS2.Tools.QuestAccepted(869); now = now + 300; NS2.Tools.CheckCompleted({ [869] = { complete = true } })
print("quest time 869", NS2.Tools.QuestTime(869))
print(NS2.Tools.ReportText())
NS2.Tools.ShowReport()
for _, fr in ipairs(ALLFRAMES) do local u = rawget(fr, "_OnUpdate") local n = 0 while u and n < 300000 and not NS2.Planner.names do pcall(u, fr, 0.01) n = n + 1 end end
print("names after drive", NS2.Planner.names and #NS2.Planner.names, "treasure", NS2.Planner.treasure and #NS2.Planner.treasure)
for _, sec in ipairs({"stats","lookup","rares"}) do NS2.Hub.Toggle(sec) local its = NS2.Hub.Items() print("hub", sec, #its) for i=1,math.min(4,#its) do print("   ", its[i].header or its[i].text, its[i].right) end end
NS2.Hub.Toggle("lookup")
-- spec weights
print("spec weights", NS2.More.SpecWeights() and "yes" or "none")
NS2.UI.ApplyStyle(); SwiftLevelerDB.windowStyle = "transparent"; SwiftLevelerDB.font = "clean"; NS2.UI.ApplyStyle()
C.SetDungeon(NS2.Planner.BuildDungeons()[1].id); NS2.Tabs.Refresh()
print("tabs", #SwiftLevelerCharDB.tabs, SwiftLevelerCharDB.tabs[1] and SwiftLevelerCharDB.tabs[1].name)
SlashCmdList.SWIFTLEVELER("best")
NS2.Settings.Toggle(); NS2.Settings.Toggle()
NS2.Hub.Toggle("lookup")
for _, fr in ipairs(ALLFRAMES) do local h = rawget(fr, "_OnTextChanged") if h then rawset(fr, "GetText", function() return "barrens" end) h(fr) end end
local its = NS2.Hub.Items()
print("lookup barrens", #its) for i=1,math.min(6,#its) do print("   ", its[i].header or its[i].text, its[i].right) end
print("=== 2.0")
debugprofilestop = function() return os.clock() * 1000 end
UnitPosition = function() return 0, 0, 0, 1 end
local made = {}
local rc = CreateFrame
CreateFrame = function(...) local f = rc(...) made[#made+1] = f return f end
NS2.Routes.Build(true, 20)
CreateFrame = rc
local t0 = os.clock()
for _, d in ipairs(made) do local u = rawget(d, "_OnUpdate") local n = 0 while u and n < 100000 do u(d) n = n + 1 u = rawget(d, "_OnUpdate") end end
print("route build secs", os.clock() - t0)
local key, r = next(SwiftLevelerDB.routes)
print("route", key, r and r.name, r and #r.steps, r and r.hours)
for i = 1, math.min(8, #r.steps) do local x = r.steps[i] print("   ", x[1], x[2], x[3], NS2.Planner.QuestName(x[2])) end
C.SetRoute(key)
print("route current:", C.current and C.current.kind, C.current and C.current.name, C.guideName)
NS2.UI.Update()
NS2.Hub.Toggle("guides") local its = NS2.Hub.Items() for i=1,5 do print("   ", its[i].header or its[i].text, its[i].right) end
SlashCmdList.SWIFTLEVELER("best")
print("=== 2.1")
CombatLogGetCurrentEventInfo = function() return 0, "PARTY_KILL", false, "Player-1", "", 0, 0, "Creature-0-1-2-3-3254-0000" end
GetMoney = function() return 50000 end
local Pl = NS2.Planner
local p1 = Pl.npcPoints(3254)[1]
local p2 = Pl.npcPoints(3254)[2]
C.GoToPoints("Test goals", { { pt = p1.pt, label = "Kill 2 raptors", goal = { type = "kill", npc = 3254, count = 2 } },
  { pt = p2.pt, label = "Have gold", goal = { type = "gold", amount = 10000 } } })
NS2.UI.Update()
print("goal step:", C.current.name, C.current.note)
for _, fr in ipairs(ALLFRAMES) do local h = rawget(fr, "_OnEvent") if h then pcall(h, fr, "COMBAT_LOG_EVENT_UNFILTERED") pcall(h, fr, "COMBAT_LOG_EVENT_UNFILTERED") end end
now = now + 10; C.Replan(true)
print("after kills:", C.current.name, C.current.note)
now = now + 10; C.Replan(true)
print("after gold:", C.current and C.current.name, SwiftLevelerCharDB.point)
-- collect guide click
NS2.Hub.Toggle("collect") local its = NS2.Hub.Items()
for i = 1, #its do if its[i].onClick and its[i].right and its[i].right:find("Sold by") then its[i].onClick() break end end
print("mount guide:", C.current and C.current.name, C.current and C.current.note)
SlashCmdList.SWIFTLEVELER("skip")
print("after skip:", C.current and C.current.name)
SlashCmdList.SWIFTLEVELER("best")
-- route variants
SwiftLevelerDB.routes = {}
local made = {}
local rc = CreateFrame
CreateFrame = function(...) local f = rc(...) made[#made+1] = f return f end
NS2.Routes.Build(true, 20)
CreateFrame = rc
for _, d in ipairs(made) do local u = rawget(d, "_OnUpdate") local n = 0 while u and n < 200000 do u(d) n = n + 1 u = rawget(d, "_OnUpdate") end end
local key, r = next(SwiftLevelerDB.routes)
print("route", r and r.name, r and #r.steps, r and r.hours)
NS2.UI.TogglePadFocus()
-- 2.2: bundled walking engine
print("=== 2.2")
local calls = {}
SwiftLeveler_NavPolicy = { SetEnds = function(m, f, t) calls.ends = { m, f, t } end }
SwiftLeveler_NavEngine = {
  Available = function() return true end,
  FindCoarse = function(m, f, t, cb) calls.coarse = (calls.coarse or 0) + 1 cb({ { x = f.x, y = f.y }, { x = t.x, y = t.y } }, 1) return {} end,
  Find = function(m, f, t, cb, o) calls.find = (calls.find or 0) + 1 calls.opts = o calls.cb = cb return {} end,
  Cancel = function() end,
}
C_AddOns = C_AddOns or {}
C_AddOns.LoadAddOn = function() return true end
C_AddOns.IsAddOnLoaded = function() return false end
local W = NS2.Paths
local pos = { c = 1, x = 100, y = 100, m = 1413, mx = 0.5, my = 0.5 }
C.state.pos = pos
local realPP2 = C.PlayerPoint
C.PlayerPoint = function() return { c = 1, x = 100, y = 100 } end
UnitPosition = function() return 100, 100, 0, 1 end
local to = { c = 1, x = 100, y = 700 }
local s1 = W.Steer(to)
print("source", W.NavSource(), "coarse", calls.coarse, "find", calls.find, "style", calls.opts and calls.opts.style, "ends", calls.ends and calls.ends[1])
print("coarse route points", W.Route(to) and #W.Route(to))
calls.cb({ { x = 100, y = 100 }, { x = 400, y = 100 }, { x = 400, y = 700 }, { x = 100, y = 700 } }, 900)
print("full route points", #W.Route(to), "yards left", math.floor(W.RouteYards(to)))
local s2 = W.Steer(to)
print("steer", s2.x, s2.y)
-- staying on the route: no new search
now = now + 10
W.Steer(to)
print("searches after staying on route", calls.find)
-- leaving it: a new search after 2 s off the route
pos.x, pos.y = 300, 500
W.Steer(to) now = now + 3 W.Steer(to)
print("searches after leaving route", calls.find)
SwiftLevelerDB.routeStyle = "roads" W.ResetRoute() W.Steer(to)
print("style after change", calls.opts.style)
C.PlayerPoint = realPP2
print("report line", (NS2.Tools.ReportText():match("Walking routes: [^\n]*")))
-- 2.3
print("=== 2.3")
GetRealmName = GetRealmName or function() return "Forever" end
UnitRace = function() return "Troll", "Troll" end
GetXPExhaustion = function() return 1200 end
IsResting = function() return true end
GetMoney = function() return 123456 end
GetRealZoneText = function() return "Orgrimmar" end
GetSubZoneText = function() return "Valley of Spirits" end
GetBindLocation = function() return "Orgrimmar" end
IsShiftKeyDown = function() return false end
local X = NS2.Plus
X.SaveAlt()
SwiftLevelerDB.alts["Forever|Oldalt"] = { name = "Oldalt", class = "MAGE", level = 30, xp = 100, xpMax = 10000, rested = 0, resting = true, money = 5000, zone = "Barrens", seen = (GetServerTime and GetServerTime() or os.time()) - 16 * 3600 }
local items = {}
X.AltsPage(items)
for _, it in ipairs(items) do print("alts:", it.header or it.text, it.right) end
print("rested oldalt", math.floor(X.RestedNow(SwiftLevelerDB.alts["Forever|Oldalt"])))
-- transport learning
local list = NS2.Travel.Transports()
print("transports", #list, list[1] and list[1].a.name)
local n = list[1]
local t0 = (GetServerTime and GetServerTime() or os.time())
local base = 1000000
local fake = base
GetServerTime = function() return fake end
local function at(p) C.PlayerPoint = function() return { c = p.c, x = p.x, y = p.y, m = p.m, mx = 0.5, my = 0.5 } end end
for trip = 1, 3 do
  at(n.a) for i = 1, 5 do fake = fake + 1 X._tick() end
  C.PlayerPoint = function() return nil end
  for i = 1, 60 do fake = fake + 1 X._tick() end
  at(n.b) fake = fake + 1 X._tick()
  C.PlayerPoint = function() return { c = 9, x = 0, y = 0 } end
  fake = base + trip * 300 + (trip == 3 and 300 or 0) - 5
end
local key = n.a.name .. " > " .. n.b.name
print("deps", #(SwiftLevelerDB.transit[key].deps), "ride", SwiftLevelerDB.transit[key].ride, "period", X.Period(key))
fake = SwiftLevelerDB.transit[key].deps[#SwiftLevelerDB.transit[key].deps] + 100
print("next in", X.NextDeparture(n.a.name, n.b.name))
print("note:", X.TransportNote(n.a.name, n.b.name))
items = {} X.TravelPage(items) print("travel rows", #items, items[2] and items[2].text, items[2] and items[2].right)
-- zone route
SwiftLevelerCharDB.zoneRoute = true
local set, first = X.ZoneFocus(18)
local ks = {} for k in pairs(set) do ks[#ks+1] = k end table.sort(ks)
print("zone focus 18:", table.concat(ks, ","), first)
items = {} X.ZonesPage(items) print("zones rows", #items, items[3] and items[3].text)
NS2.Core.Replan(true)
print("plan ok with zone route", C.current and C.current.name)
SwiftLevelerCharDB.zoneRoute = false
-- share/import
SwiftLevelerDB.questTimes = { [840] = 300, [786] = 420 }
X.ShareTimes()
print("import n", X._importTimes("SLT1:840=200,999=100"), SwiftLevelerDB.sharedTimes[999], NS2.Tools.QuestTime(999))
print("guide", X._importGuide("Guide: My test\nquest 840\nmap 1411 52.1 43.2 Talk to someone"))
-- names
print("locname en", X.LocName(nil, 1, "Fallback"))
-- game
X.Game()
for i = 1, 200 do X._gameTick(0.03) end
print("game score > 0", X._gameScore() > 0)
-- ready xp, timed
print("ready", X.ReadyXP())
print("timed", X.TimedNote())
-- gear page (lookup may be empty in the harness)
items = {} X.GearPage(items) print("gear rows", #items, items[1] and (items[1].header or items[1].text))
print("=== 2.3b")
local P2 = NS2.Plus
local scale, err = P2.ParsePawn('( Pawn: v1: "Shadow lvl": Class=Priest, Intellect=1.5, Spirit=1.1, Stamina=0.8, SpellDamage=1.3, Mp5=2, Weird=3 )')
print("pawn", scale and scale.name, scale and scale.class, scale and scale.mapped, scale and scale.weights.SP, scale and table.concat(scale.ignored, ","), err)
print("bad pawn", P2.ParsePawn("hello"))
print("source no flb", P2.GearSource(), P2.GearSourceName())
SwiftLevelerDB.pawnScales = { PRIEST = scale }
UnitClass = function() return "Priest", "PRIEST", 5 end
print("source pawn", P2.GearSource(), P2.Weights() and P2.Weights().INT)
ForeverLevelingBiS_API = { version = 5, UPGRADE_GAIN = 0.05, GetGain = function(link) if link == "up" then return 0.3 elseif link == "tiny" then return 0.01 end return nil, false end }
print("source flb", P2.GearSource(), P2.GearSourceName())
print("gain up", NS2.Extras.UpgradeGain("up"), "tiny", NS2.Extras.UpgradeGain("tiny"), "none", NS2.Extras.UpgradeGain("x"))
SwiftLevelerDB.gearSource = "swift"
print("forced swift", P2.GearSource())
SwiftLevelerDB.gearSource = "auto"
local items = {} P2.GearPage(items) print("gear head", items[1].header, items[1].right, #items)
-- bag glow wanted()
print("wanted nil", P2.BagWanted(nil), "wanted 1", P2.BagWanted(1))
-- tracker
SwiftLevelerDB.tracker = true
C.state.log[840] = { title = "Test quest", complete = true, open = {} }
C.state.log[786] = { title = "Other", complete = false, open = { "Kill 3/8 boars" } }
P2.UpdateTracker()
print("tracker ok")
-- banner
P2._showBanner()
print("banner ok")
print("=== 2.5")
local P3 = NS2.Plus
-- flight step
NS2.Extras.flightMasters = { 3310 }
local dp = NS2.Planner.npcPoints(3310)[1]
print("doras", dp and dp.pt.m, dp and math.floor(dp.pt.x))
if dp then C.state.pos = { c = dp.pt.c, x = dp.pt.x + 100, y = dp.pt.y, m = dp.pt.m, mx = 0.5, my = 0.5 } end
SwiftLevelerCharDB.flights = {}
local fm = P3.MissingFlights(C.state.pos, nil)
print("missing flights", #fm)
local fs = P3.FlightStep(C.state)
print("flight step", fs and fs.name, fs and math.floor(fs.dist or -1))
SwiftLevelerCharDB.flights = { Orgrimmar = { c = dp.pt.c, x = dp.pt.x + 10, y = dp.pt.y } }
print("after learning", P3.FlightStep(C.state))
-- party
IsInGroup = function() return true end
UnitInParty = function() return true end
P3._onPartyMessage("i|17|pickup|840|840,786,1000", "Friend-Realm")
SwiftLevelerDB.partyPanel = true
P3.UpdatePartyPanel()
print("party", P3._party.Friend and P3._party.Friend.level, #P3._party.Friend.quests)
IsInGroup = function() return false end
-- runs
local inInst = true
IsInInstance = function() return inInst, "party" end
GetInstanceInfo = function() return "Ragefire Chasm" end
P3._runCheck()
now = now + 900
inInst = false
UnitXP = function() return 5000 end
P3._runCheck()
local items = {} P3._runsInto(items) print("runs", items[2] and items[2].text, items[2] and items[2].right)
-- profiles
P3.SaveProfile("solo")
SwiftLevelerDB.skin = "glass"
P3.LoadProfile("solo")
print("profile restored skin", SwiftLevelerDB.skin)
items = {} P3._profilesInto(items) print("profiles rows", #items)
-- shopping page without Auctionator
items = {} P3.ShoppingPage(items) print("shopping rows", #items, items[1].header)
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return 1234 end, CreateShoppingList = function() end } } }
items = {} P3.ShoppingPage(items) print("shopping with AH", #items)
-- trainer spells
SwiftLevelerDB.trainerSpells = { PRIEST = { { name = "Mind Blast", rank = "Rank 3", level = 18 }, { name = "Renew", rank = "Rank 3", level = 18 }, { name = "Heal", level = 20 } } }
P3._newSpellsAt(18)
-- XP mark (no bar in harness)
P3._updateXPMark()
-- merchant
GetMerchantNumItems = function() return 2 end
GetMerchantItemLink = function(i) return "|Hitem:" .. (i == 1 and 159 or 4540) .. ":|h" end
GetMerchantItemInfo = function(i) return "x", 1, 25, 1 end
GetItemSpell = function(id) return id == 159 and "Drink" or "Food" end
NS2.API.GetItemSpell = GetItemSpell
P3._onMerchant()
print("merchant ok")
-- stats page includes runs
NS2.Hub.Toggle("stats")
print("stats ok")
print("=== 2.6")
local P4 = NS2.Plus
UnitRace = function() return "Troll", "Troll", 8 end
SwiftLevelerDB.recordJourney = true
SwiftLevelerCharDB.journal = nil
P4._record("go", 0, { 1411, 433, 685 })
local qs = { 4641, 788, 789, 790, 4402, 792, 794, 805, 1499, 1500 }
for _, q in ipairs(qs) do P4._record("pickup", q) P4._record("do", q) P4._record("turnin", q) end
P4._record("pickup", 9999)
P4._journal().dropped[9999] = true
P4._record("go", 0, { 1413, 500, 300 })
print("journal", #P4._journal().steps, "cleaned", #P4._cleaned(P4._journal()))
local key = P4.SaveJourneyAsGuide()
local r = SwiftLevelerDB.routes[key]
print("saved", r and r.name, r and #r.steps)
local text = P4.EncodeGuide(r)
print("encoded", #text, text:sub(1, 60))
local back = P4.DecodeGuide(text)
print("decoded", back.name, #back.steps, back.steps[1][1], back.steps[1][4][1], back.steps[2][1], back.steps[2][2])
-- import via the dialog path
print("import", P4.ImportGuideText(text) ~= nil)
-- shipped guides
NS2.RecordedGuides = { text }
P4._loadShipped()
local items = {} P4.RecordedGuidesInto(items)
for _, it in ipairs(items) do print("guides:", it.header or it.text, it.right) end
-- follow it
for k, rr in pairs(SwiftLevelerDB.routes) do if rr.shipped then NS2.Core.SetRoute(k) break end end
print("following", C.current and C.current.kind, C.current and C.current.name)
NS2.Core.ClearFocus()
-- hub guides page has the section
NS2.Hub.Toggle("guides")
print("doom installed?", P4.HasDoom())
P4.OpenDoom()
-- zone art
local fr = CreateFrame("Frame")
print("art", P4.ZoneArt(fr, 1413))
assert(loadfile("/home/claude/swiftleveler/SwiftLeveler_Nav/Nav/Chokepoints.lua"))()
local W = NS2.Paths
-- the game: this spot is inside The Grizzled Den's own small map
C_Map.GetMapInfoAtPosition = function(m, x, y) return { mapID = 9999, name = "The Grizzled Den", mapType = 5 } end
local playerMap = 27
C_Map.GetBestMapForUnit = function() return playerMap end
UnitPosition = function() return NS2.Core.state.pos.x, NS2.Core.state.pos.y, 380, 0 end
NS2.Core.PlayerPoint = function() return NS2.Core.state.pos end
SwiftLevelerDB.usePaths = true
local target = { c = 0, x = -5650, y = -310, m = 27, mx = 0.4, my = 0.5 }
NS2.Core.state.pos = { c = 0, x = -5450, y = -420, m = 27, mx = 0.45, my = 0.45 }
local cave = W.CaveEntrance(target)
print("cave entrance:", cave and cave.name, cave and math.floor(cave.x), cave and math.floor(cave.y), "z", cave and cave.z)
local s = W.Steer(target)
print("outside, far: steering to", s == cave and "the cave entrance" or (s == target and "the spot (over the hill)" or "a route point"))
NS2.Core.state.pos = { c = 0, x = -5640, y = -300, m = 27, mx = 0.4, my = 0.5 }
s = W.Steer(target)
print("outside, standing right above it: steering to", s == cave and "the cave entrance" or (s == target and "the spot" or "a route point"), "yards from entrance:", math.floor(NS2.Planner.dist(s, cave) or -1), "from the spot:", math.floor(NS2.Planner.dist(s, target) or -1))
local r = W.Route(target)
print("route points:", r and #r, "last two = entrance then spot:", r and #r >= 2 and math.floor(NS2.Planner.dist(r[#r-1], cave) or -1), r and math.floor(NS2.Planner.dist(r[#r], target) or -1))
playerMap = 9999
s = W.Steer(target)
print("inside the cave: steering to", s == target and "the spot" or "elsewhere")
-- a spot that's not in a cave
C_Map.GetMapInfoAtPosition = function(m, x, y) return { mapID = 27, name = "Dun Morogh", mapType = 3 } end
local open = { c = 0, x = -5660, y = -320, m = 27, mx = 0.41, my = 0.5 }
print("open-air spot near a cave:", W.CaveEntrance(open) and "routed via cave (wrong)" or "no cave (right)")
print("=== underground (no cave map): Wailing Caverns' outer cave")
C_Map.GetMapInfoAtPosition = function(m, x, y) return { mapID = 1413, name = "The Barrens", mapType = 3 } end
playerMap = 1413
local asked
local loading = 2
do local E = SwiftLeveler_NavEngine for k, v in pairs({
  Available = function() return true end,
  SurfacesAt = function(map, x, y, out)
    if loading > 0 then loading = loading - 1 return nil end
    if math.abs(x + 617) < 5 then out[1], out[-1] = 148, 0; out[2], out[-2] = 28, 2; out[3], out[-3] = 62, 2; return 3 end
    out[1], out[-1] = 96, 0; return 1
  end,
  ReleaseSurfaces = function() end,
  Find = function(map, f, t, cb) asked = t
    cb({ {x=f.x,y=f.y,z=f.z}, {x=-790,y=-2031,z=79}, {x=-700,y=-2100,z=60}, {x=-606,y=-2331,z=27}, {x=t.x,y=t.y,z=28} }, 100) end,
  Cancel = function() end,
}) do E[k] = v end E.FindCoarse = nil end
W.ResetRoute()
local book = { c = 1, x = -617.1, y = -2372.8, m = 1413, mx = 0.493, my = 0.33 }
local zNow = 82
UnitPosition = function() return NS2.Core.state.pos.x, NS2.Core.state.pos.y, zNow, 1 end
NS2.Core.state.pos = { c = 1, x = -831, y = -2035, m = 1413, mx = 0.46, my = 0.36 }
print("source", W.NavSource(), Polestar_NavEngine, SwiftLevelerDB.usePolestarNav) print("underground first read:", W.Underground(book))
local s = W.Steer(book)
print("while the map loads, asked yet?", asked ~= nil)
now = now + 3
s = W.Steer(book)
print("underground:", W.Underground(book), "walk asked to end at z", asked and asked.z, "steer ->", s and math.floor(s.x), s and math.floor(s.y))
-- standing on the hill right above the book (2D 10 yd away)
zNow = 150
NS2.Core.state.pos = { c = 1, x = -627, y = -2370, m = 1413, mx = 0.493, my = 0.33 }
now = now + 60
s = W.Steer(book)
print("on the hill above: steer ->", s == book and "the spot (WRONG)" or (s and math.floor(s.x)..","..math.floor(s.y)))
-- down on the cave floor next to it
zNow = 30
s = W.Steer(book)
print("down in the cave: steer ->", s == book and "the spot" or "elsewhere")
-- open ground spot: no z
local xr = { c = 1, x = -450, y = -2650, m = 1413, mx = 0.52, my = 0.37 }
print("open spot underground?", W.Underground(xr))
print("SMOKE OK")
