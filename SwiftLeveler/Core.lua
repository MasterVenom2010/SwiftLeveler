-- Swift Leveler: events, game state, auto accept/turn-in and slash commands.

local ADDON, NS = ...
local GetItemCount, GetItemInfo, GetItemIcon, GetItemSpell = NS.API.GetItemCount, NS.API.GetItemInfo, NS.API.GetItemIcon, NS.API.GetItemSpell
local P = NS.Planner
local floor = math.floor
local Core = {}
NS.Core = Core

local defaults = {
  autoAccept = true,
  autoTurnIn = true,
  turnInAll = true,
  dungeonBrief = true,
  skipElite = true,
  worthyOnly = true,
  minXPPct = 4,
  maxAbove = 2,
  showArrow = false,
  blizzardPin = false,
  locked = false,
  scale = 1.291,
  markers = true,
  guide = "line",
  markerScale = 1,
  far = true,
  mapPins = true,
  mapDots = true,
  useFlights = true,
  useHearth = true,
  avoidDanger = true,
  suggestZones = true,
  autoReward = true,
  trainReminder = true,
  repairReminder = true,
  rareAlerts = true,
  itemButton = true,
  minimapButton = true,
  talentAdvice = true,
  flightTimer = true,
  sellJunk = true,
  autoRepair = true,
  partySync = true,
  bagWarning = true,
  instantText = true,
  fastLoot = true,
  craftHelper = true,
  useBoats = true,
  useTeleports = true,
  deathHelper = true,
  tomtom = true,
  tooltips = true,
  gearAdvice = true,
  extraButtons = true,
  acceptSummons = true,
  acceptRes = true,
  acceptInvites = true,
  compact = false,
  declineInvites = false,
  declineDuels = false,
  declineGuild = false,
  skin = "blizzard",
  scheme = "graphite",
  opacity = 0.5,
  learnPaths = true,
  usePaths = true,
  useSPF = false,
  miniTrail = true,
  questMarkers = true,
  miniMarkers = false,
  mapServices = false,
  mapRares = false,
  mapTreasure = false,
  mapCoords = true,
  skipGossip = true,
  hideErrors = true,
  bgRelease = true,
  guildRepair = false,
  recorder = true,
  reduceMotion = false,
  showBorder = true,
  showHeader = true,
  guideTabs = true,
  windowStyle = "transparent",
  layout = "cards",
  frameWidth = 300,
  font = "game",
  lineStyle = "wisp",
  wispDistance = "normal",
  arrowScale = 1,
  usePolestarNav = true,
  lineEta = true,
  avoidEnemyTowns = true,
  routeStyle = "fastest",
  transitAlerts = true,
  equipOffer = true,
  localNames = true,
  gameOnFlights = true,
  bagGlow = true,
  tracker = true,
  zoneBanner = true,
  autoRoute = true,
  gearSource = "flb",
  getFlightPaths = true,
  restock = true,
  xpBarMark = true,
  disenchantButton = true,
  partyPanel = true,
  markQuestMobs = false,
  recordJourney = true,
  zoneArt = true,
  lineTilt = 0,
  lineDist = 1,
  hideLineInArea = true,
  acceptOnGuide = true,
  objectiveFlash = true,
  suggestDrop = true,
  autoDrop = false,
  followEUI = false,
  revealMap = false,
  hubLoops = true,
  cardOpacity = 0.45,
  showRewards = true,
}

local ready = false
local state = { done = {}, log = {}, ignored = {} }
Core.state = state
Core.steps = {}
Core.current = nil

local function msg(text)
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffSwift Leveler:|r " .. text)
end
Core.msg = msg

---------------------------------------------------------------------------------------------
-- Game state
---------------------------------------------------------------------------------------------

local function readCompleted()
  wipe(state.done)
  if C_QuestLog.GetAllCompletedQuestIDs then
    for _, id in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do state.done[id] = true end
  elseif GetQuestsCompleted then
    GetQuestsCompleted(state.done)
  end
  -- quests you handed in under the server's own ID count as done under the data's ID too
  local alias = SwiftLevelerCharDB and SwiftLevelerCharDB.doneAlias
  if alias then for id in pairs(alias) do state.done[id] = true end end
end

local function readLog()
  wipe(state.log)
  local count = 0
  local n = C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or GetNumQuestLogEntries()
  for i = 1, n do
    local id, title, isHeader, isComplete, failed
    if C_QuestLog.GetInfo then
      local info = C_QuestLog.GetInfo(i)
      if info then
        id, title, isHeader = info.questID, info.title, info.isHeader
        isComplete = info.isComplete
      end
    else
      local t, _, _, hdr, _, comp, _, qid = GetQuestLogTitle(i)
      id, title, isHeader, isComplete = qid, t, hdr, comp
    end
    if id and id > 0 and not isHeader then
      count = count + 1
      if C_QuestLog.IsComplete then isComplete = C_QuestLog.IsComplete(id) end
      if C_QuestLog.IsFailed then failed = C_QuestLog.IsFailed(id) end
      if isComplete == -1 then failed, isComplete = true, false end
      local open, remaining, kills = {}, 0, 0
      local objectives = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
      if objectives then
        for _, o in ipairs(objectives) do
          if not o.finished and o.text then
            open[#open + 1] = o.text
            local left = math.max(1, (o.numRequired or 1) - (o.numFulfilled or 0))
            remaining = remaining + left
            -- mobs still to kill: their XP counts too (and rested XP doubles it)
            if o.type == "monster" then kills = kills + left end
          end
        end
        if #objectives > 0 and #open == 0 and isComplete == nil then isComplete = true end
      end
      state.log[id] = {
        title = title, complete = isComplete and isComplete ~= 0 or false, failed = failed,
        open = open, remaining = remaining, kills = kills,
      }
    end
  end
  local maxQuests = (C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()) or 20
  state.logFull = count >= maxQuests
  state.logCount, state.logMax = count, maxQuests
end

local function readPlayer()
  state.level = UnitLevel("player")
  state.rested = (GetXPExhaustion and GetXPExhaustion()) or 0
  state.faction = UnitFactionGroup("player") == "Alliance" and "A" or "H"
  local range = 8
  if UnitQuestTrivialLevelRange then
    range = UnitQuestTrivialLevelRange("player") or range
  elseif GetQuestGreenRange then
    range = GetQuestGreenRange() or range
  end
  state.trivialRange = range
  state.skipElite = SwiftLevelerDB.skipElite
  state.skipDungeonQuests = SwiftLevelerDB.dungeonQuests ~= true
  state.ignored = SwiftLevelerCharDB.ignored
  SwiftLevelerCharDB.notOffered = SwiftLevelerCharDB.notOffered or {}
  state.notOffered = SwiftLevelerCharDB.notOffered
  state.worthyOnly = SwiftLevelerDB.worthyOnly
  state.minXPPct = (SwiftLevelerDB.minXPPct or 5) / 100
  state.maxAbove = tonumber(SwiftLevelerDB.maxAbove) or 2
  state.hubLoops = SwiftLevelerDB.hubLoops ~= false
  state.zoneFirst = SwiftLevelerDB.zoneFirst ~= false
  state.xpMax = UnitXPMax("player")
  state.speed = 7
  if IsMounted and IsMounted() then state.speed = 10.5 end
  state.avoidDanger = SwiftLevelerDB.avoidDanger
  state.suggestZones = SwiftLevelerDB.suggestZones and not state.suggestZonesOff
  if NS.Plus then state.zoneFocus, state.routeZone = NS.Plus.ZoneFocus(state.level) end
  if NS.Travel and not state.travelTime then
    state.travelTime = function(pt) return (NS.Travel.Best(state.pos, pt, state.speed)) end
  end
end

-- Before a far trip: take a flight path or use the Hearthstone when that is faster.
-- The flight (or boat) we last chose, kept steady: re-planning every few seconds must not
-- flip the card between flying and walking (or between two flight masters) as you move.
local lastTravel
local function travelKey(step)
  return (step.rxpStep and ("rxp" .. step.rxpStep)) or (step.kind .. (step.id or step.name or ""))
end

local travelStepCore
local function travelStep(step)
  if not NS.Travel or not step or not step.target or not state.pos then return nil end
  if UnitOnTaxi and NS.Open(UnitOnTaxi("player")) then lastTravel = nil return nil end
  local key = travelKey(step)
  local fresh = travelStepCore(step)
  local now = GetTime()
  if fresh then
    -- a new choice for this step only replaces the kept one if it's a different kind of trip
    -- that's clearly decided (seen twice in a row)
    if lastTravel and lastTravel.key == key and lastTravel.step.kind == fresh.kind and lastTravel.step.name == fresh.name then
      lastTravel.t, lastTravel.at, lastTravel.pending = now, state.pos, nil
      lastTravel.step.note = fresh.note
      lastTravel.step.after = step
      return lastTravel.step
    end
    if fresh.kind == "fly" or fresh.kind == "boat" then
      if lastTravel and lastTravel.key == key and (lastTravel.step.kind == "fly" or lastTravel.step.kind == "boat")
        and not (lastTravel.pending == fresh.name) then
        lastTravel.pending = fresh.name -- different flight master: wait for the next re-plan to confirm
        lastTravel.step.after = step
        return lastTravel.step
      end
      lastTravel = { key = key, step = fresh, t = now, at = state.pos }
    else
      lastTravel = nil
    end
    return fresh
  end
  -- walking came out best this time: keep a kept flight for up to 45 s while you head for its
  -- flight master, unless you jumped (hearth, teleport) or the guide moved on
  if lastTravel and lastTravel.key == key and now - lastTravel.t < 45
    and (lastTravel.step.kind == "fly" or lastTravel.step.kind == "boat") then
    -- a jump much farther than you could run means a hearth or teleport: drop it
    local moved = lastTravel.at and NS.Planner.dist(lastTravel.at, state.pos)
    if moved and moved < (now - lastTravel.t) * 15 + 150 then
      lastTravel.step.after = step
      return lastTravel.step
    end
  end
  lastTravel = nil
  return nil
end

function travelStepCore(step)
  local secs, mode, info = NS.Travel.Best(state.pos, step.target.pt, state.speed)
  local mins = math.ceil(secs / 60)
  if mode == "fly" then
    return {
      kind = "fly", name = "Fly to " .. (info.toName or "the flight master near it"),
      target = { pt = info.from, label = info.fromName and ("Flight master: " .. info.fromName) or "Flight master" },
      note = ("Faster than walking to %s. About %d min in all."):format(step.name or "your next stop", mins),
      after = step,
    }
  elseif mode == "boat" then
    return {
      kind = "boat", name = ("Take the %s to %s"):format((info.kind or "boat"):lower(), (info.toName or "the other side"):gsub(" docks", ""):gsub(" zeppelin tower", "")),
      target = { pt = info.from, label = info.fromName },
      note = ("Fastest way to %s. About %d min in all, with the wait."):format(step.name or "your next stop", mins)
        .. (NS.Plus and NS.Plus.TransportNote(info.fromName, info.toName) or ""),
      after = step,
    }
  elseif mode == "teleport" then
    return {
      kind = "hearth", name = "Cast " .. (info.name or "your teleport"), spell = info.spell,
      note = ("The fastest way to %s. About %d min in all."):format(step.name or "your next stop", mins),
      after = step,
    }
  elseif mode == "hearth" then
    local home = SwiftLevelerCharDB.home
    return {
      kind = "hearth", name = "Use your Hearthstone", hearth = true,
      note = ("Home to %s is the fastest way to %s."):format(home and home.name or "your inn", step.name or "your next stop"),
      after = step,
    }
  end
  return nil
end

-- Player position as a planner point, or nil (for example inside a dungeon).
-- Where you are right now (state.pos is only refreshed when the plan is, every few seconds):
-- read once a frame, for the arrow, the line and the route follower.
local liveAt, livePos
function Core.LivePos()
  local now = GetTime()
  if now ~= liveAt then
    liveAt = now
    livePos = Core.PlayerPoint() or state.pos
  end
  return livePos
end

function Core.PlayerPoint()
  local mapID = C_Map.GetBestMapForUnit("player")
  -- in a cave or building with its own little map, that map may have no position or no
  -- world coordinates: try the zone map around it (up to the zone, not the continent)
  for _ = 1, 3 do
    if not mapID then return nil end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if pos then
      local x, y = pos:GetXY()
      local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, pos)
      if ok and cont and world then
        return { c = cont, x = world.x, y = world.y, m = mapID, mx = x, my = y }
      end
    end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    if not info or not info.parentMapID or info.parentMapID == 0 then return nil end
    if Enum and Enum.UIMapType and info.mapType and info.mapType <= (Enum.UIMapType.Continent or 2) then return nil end
    mapID = info.parentMapID
  end
  return nil
end

---------------------------------------------------------------------------------------------
-- Planning loop
---------------------------------------------------------------------------------------------

local dirtyLog, dirtyDone = true, true
local lastPlan = 0

-- The dungeon you're in (nil outside), and its steps. Returns true when it set the steps.
local insideAnnounced
function Core.PlanDungeonInside()
  local okI, inside = pcall(P.DungeonInside, state)
  if SwiftLevelerDB.dungeonGuide == false then okI = false end
  if not okI or not inside or not inside.d then
    -- a dungeon step left over (you left, or turned it off): drop it
    if Core.current and Core.current.inside then Core.current = nil Core.steps = {} end
    if insideAnnounced then
      insideAnnounced = nil
      Core.insideDungeon = nil
      msg("Out of the dungeon: back to your guide.")
    end
    return false
  end
  local okP, steps = pcall(P.PlanInside, state, inside.d, state.pos)
  if not okP or type(steps) ~= "table" then return false end
  Core.insideDungeon = inside.name
  if insideAnnounced ~= inside.name then
    insideAnnounced = inside.name
    local n = { pickup = 0, ["do"] = 0, turnin = 0 }
    for _, st in ipairs(steps) do n[st.kind] = (n[st.kind] or 0) + 1 end
    if #steps == 0 then
      msg(("In |cffffd100%s|r: none of your quests are in here."):format(inside.name))
    else
      local parts = {}
      if n["do"] > 0 then parts[#parts + 1] = ("%d to do"):format(n["do"]) end
      if n.turnin > 0 then parts[#parts + 1] = ("%d to hand in"):format(n.turnin) end
      if n.pickup > 0 then parts[#parts + 1] = ("%d to pick up"):format(n.pickup) end
      msg(("In |cffffd100%s|r: %s. I'll guide you through them."):format(inside.name, table.concat(parts, ", ")))
    end
  end
  if #steps == 0 then return false end
  Core.steps = steps
  local cur, first = Core.current, steps[1]
  local changed = not cur or cur.kind ~= first.kind or cur.id ~= first.id
  Core.current = first
  if changed then
    pcall(NS.UI.SetWaypoint, first)
    if NS.Markers and NS.Markers.RefreshMap then pcall(NS.Markers.RefreshMap) end
    if NS.Extras then pcall(NS.Extras.UpdateItemButton, first) end
  end
  NS.UI.Update()
  if NS.Dungeons then pcall(NS.Dungeons.Refresh) end
  return true
end

function Core.Replan(force)
  if not ready or not P.index then return end
  local now = GetTime()
  if not force and now - lastPlan < 1 then
    -- Too soon after the last plan: don't drop it, run it as soon as the second is up, so a
    -- finished objective moves you on within a second instead of waiting for the ticker.
    if not Core.replanQueued and C_Timer and C_Timer.After then
      Core.replanQueued = true
      C_Timer.After(1 - (now - lastPlan) + 0.05, function() Core.replanQueued = false Core.Replan(true) end)
    end
    return
  end
  lastPlan = now
  -- Polestar's own engine leads the way (EngineBridge.lua): it picks the guide and the step.
  -- Your RestedXP guide, when RestedXP is running with a guide loaded (RXPBridge.lua), else
  -- the built-in engine.
  local rxpOn = NS.RXP and NS.RXP.On() or false
  local engineOn = rxpOn or (NS.EngineBridge and NS.EngineBridge.On()) or false
  if engineOn and not rxpOn and NS.EngineBridge.Hook then NS.EngineBridge.Hook() end
  if not rxpOn and NS.Markers and NS.Markers.SetGuideTargets then NS.Markers.SetGuideTargets() end
  if dirtyDone then readCompleted(); dirtyDone = false end
  if dirtyLog then
    readLog(); dirtyLog = false
    if NS.Tools then NS.Tools.CheckCompleted(state.log) end
    readPlayer()
    NS.Markers.Rebuild(state)
  end
  readPlayer()
  -- the same quest under another ID counts as in your log (never offered again)
  if P.LinkLog then P.LinkLog(state) end
  if not state.skipsChecked and next(state.log) then state.skipsChecked = true Core.ExpireSkips() end
  -- on the right Polestar guide for your level and quests (unless you picked one yourself)
  if not engineOn and NS.PolestarGuides and NS.PolestarGuides.CatchUp then
    local okC, errC = pcall(NS.PolestarGuides.CatchUp, state)
    if not okC then
      -- say it once, don't fail silently
      if NS.PolestarGuides.lastError ~= errC then msg("Guide check failed: " .. tostring(errC)) end
      NS.PolestarGuides.lastError = errC
    end
  end
  state.pos = Core.PlayerPoint()
  -- Inside a dungeon: its quests and objectives take over until you leave (also when the game
  -- gives no position in there).
  -- (also while following RestedXP or the guide engine: inside, the dungeon's quests come first)
  if Core.PlanDungeonInside() then return end
  if not state.pos then
    Core.steps = {}
    NS.UI.Update()
    return
  end
  local steps
  local cdb = SwiftLevelerCharDB
  -- Dead: back to your body first.
  if Core.corpsePoint then
    local d = P.dist(state.pos, Core.corpsePoint)
    Core.steps = { { kind = "goto", name = "Your body", target = { pt = Core.corpsePoint, label = "Your body" }, dist = d, place = true,
      note = "Run back to your body, or talk to the Spirit Healer if it's far (that costs durability)." } }
    local first = Core.steps[1]
    if not Core.current or Core.current.name ~= "Your body" then
      Core.current = first
      NS.UI.SetWaypoint(first)
      NS.Markers.RefreshMap()
    else
      Core.current = first
    end
    NS.UI.Update()
    return
  end
  -- A place picked in Lookup or Rares: go there, then back to the route.
  -- a hand-in trip: always go to the nearest stop from where you are now, and drop stops
  -- whose quests are already handed in (you may have walked past one on the way)
  if cdb.point and not cdb.dungeon and cdb.point.goal and cdb.point.goal.type == "handin" and NS.Menus and NS.Menus.ReorderTrip then
    pcall(NS.Menus.ReorderTrip, state.pos)
  end
  if cdb.point and not cdb.dungeon then
    local pt = cdb.point.pt
    local d = P.dist(state.pos, pt)
    local goal = cdb.point.goal
    local goalDone, goalText
    if goal and NS.Goals then goalDone, goalText = NS.Goals.Check(goal) end
    if (goal and goalDone) or (not goal and d and d < 25) then
      local q = cdb.point.queue
      if q and #q > 0 then
        local nxt = table.remove(q, 1)
        msg(("|cffffd100%s|r done. Next: %s (%d left)."):format(cdb.point.label or "Spot", nxt.label or "next spot", #q + 1))
        cdb.point = { pt = nxt.pt, label = nxt.label, queue = q, guide = cdb.point.guide, goal = nxt.goal,
          total = cdb.point.total }
        Core.current = nil
        return Core.Replan(true)
      end
      msg(("You're at |cffffd100%s|r. Back to the route."):format(cdb.point.guide or cdb.point.label or "your spot"))
      cdb.point = nil
    else
      local total = cdb.point.total
      local left = cdb.point.queue and #cdb.point.queue or 0
      local progress = total and total > 1 and ("Step %d of %d"):format(total - left, total) or nil
      local note = goalText and (goalText .. (progress and ("  ·  " .. progress) or "")) or progress
      Core.steps = { { kind = "goto", name = cdb.point.label or "Your spot", target = { pt = pt, label = cdb.point.label }, dist = d, place = true,
        note = note, goal = goal } }
      for i, q2 in ipairs(cdb.point.queue or {}) do
        if i > 4 then break end
        Core.steps[#Core.steps + 1] = { kind = "goto", name = q2.label or "Next spot", target = { pt = q2.pt, label = q2.label }, dist = P.dist(state.pos, q2.pt) }
      end
      local tr = travelStep(Core.steps[1])
      if tr then table.insert(Core.steps, 1, tr) end
      local first = Core.steps[1]
      if not Core.current or Core.current.kind ~= first.kind or Core.current.name ~= first.name then
        Core.current = first
        NS.UI.SetWaypoint(first)
        NS.Markers.RefreshMap()
      else
        Core.current = first
      end
      NS.UI.Update()
      if NS.Tabs then NS.Tabs.Remember() NS.Tabs.Refresh() end
      return
    end
  end
  -- The engine's step (as in Polestar).
  if engineOn then
    local Src = rxpOn and NS.RXP or NS.EngineBridge
    local okB, list = pcall(Src.Steps, state)
    if okB and list then
      steps = list
      state.worthy = Src.Worthy()
      Core.guideName = Src.Label()
    elseif not okB and Core.engineError ~= list then
      Core.engineError = list
      msg("Guide engine error: " .. tostring(list))
    end
  end
  -- A fixed route (Routes.lua), followed step by step.
  if not engineOn and cdb.route and not cdb.dungeon and NS.Routes then
    local route = SwiftLevelerDB.routes and SwiftLevelerDB.routes[cdb.route.key]
    if not route then
      cdb.route = nil
    else
      local list, finished = NS.Routes.Plan(state, route, cdb.route)
      if finished then
        msg(("|cffffd100%s|r is finished. Back to the best route."):format(route.name))
        cdb.route = nil
      elseif #list > 0 then
        state.worthy = {}
        for _, s in ipairs(list) do if s.kind == "pickup" and s.id then state.worthy[s.id] = true end end
        steps = list
        if route.speed and NS.SpeedRoutes then
          Core.guideName = NS.SpeedRoutes.Label(route, cdb.route.i)
        else
          Core.guideName = ("%s, step %d/%d"):format(route.name:gsub("^Swift route: ", ""), cdb.route.i or 1, #route.steps)
        end
      end
    end
  end
  -- A guide picked in the hub (class quests, a reputation, an attunement).
  if not engineOn and cdb.guideList and not cdb.dungeon and not steps then
    local list, later = P.PlanList(state, cdb.guideList.ids, cdb.guideList.name)
    if #list == 0 then
      local allDone = true
      for _, id in ipairs(cdb.guideList.ids) do if not state.done[id] then allDone = false break end end
      msg(later > 0 and ("|cffffd100%s|r: nothing more until you level up (%d quests wait for a higher level). Back to the route."):format(cdb.guideList.name, later)
        or allDone and ("|cffffd100%s|r is done. Back to the route."):format(cdb.guideList.name)
        or ("|cffffd100%s|r: nothing in it can be done right now (another quest first, or not for your race or class)."):format(cdb.guideList.name))
      cdb.guideList = nil
    else
      state.worthy = {}
      for _, s in ipairs(list) do if s.kind == "pickup" then state.worthy[s.id] = true end end
      steps = list
      Core.guideName = cdb.guideList.name
    end
  end
  if not engineOn and not cdb.guideList and not cdb.route then Core.guideName = nil end
  local dungeonID = SwiftLevelerCharDB.dungeon
  local dungeon = dungeonID and P.GetDungeon(dungeonID)
  if dungeonID and not dungeon then SwiftLevelerCharDB.dungeon = nil end
  if steps then
    -- following a hub guide
  elseif dungeon then
    steps = P.PlanDungeon(state, dungeon)
    state.worthy = {}
    for _, s in ipairs(steps) do if s.kind == "pickup" then state.worthy[s.id] = true end end
    local first = steps[1]
    if first and first.kind == "goto" and first.dist and first.dist < 40 then
      msg(("You're at |cffffd100%s|r with all its quests. Good luck! Back to the best route."):format(dungeon.name))
      SwiftLevelerCharDB.dungeon = nil
      steps = P.Plan(state)
      dungeon = nil
    end
  else
    steps = P.Plan(state)
  end
  Core.dungeon = dungeon

  -- A quest the player picked in the quest log overrides the planner until it's turned in.
  local cur = Core.current
  local focus = SwiftLevelerCharDB.focus
  if dungeon or engineOn then focus = nil end
  if focus and not state.log[focus] then
    SwiftLevelerCharDB.focus = nil
    if state.done[focus] then
      msg("Your chosen quest is done. Back to the best route.")
    end
    focus = nil
  end
  if focus then
    local found
    for i, s in ipairs(steps) do
      if s.id == focus and (s.kind == "do" or s.kind == "turnin") then
        found = table.remove(steps, i)
        break
      end
    end
    if not found then
      local entry = state.log[focus]
      found = { kind = entry.complete and "turnin" or "do", id = focus, name = entry.title or P.QuestName(focus) or "Quest",
        xp = P.QuestXP(focus, state.level), open = entry.open }
      -- Not in the plan (often: it's on another continent). Its spot from the quest data: the
      -- nearest on your continent, otherwise the first one anywhere (travel gets you there).
      local pts = entry.complete and P.finisherPoints(focus) or P.objectivePoints(focus, entry.open)
      if (not pts or #pts == 0) and not entry.complete then pts = P.finisherPoints(focus) end
      local best, d = P.nearest(pts or {}, state.pos)
      best = best or (pts and pts[1])
      if best then
        found.target = { pt = best.pt, label = best.label }
        found.dist = d
      else
        found.noTarget = true
      end
    end
    found.focused = true
    table.insert(steps, 1, found)
  elseif cur and not force and not dungeon and not Core.guideName then
    -- Keep the current target unless something clearly better shows up, so the arrow doesn't
    -- flip between two similar choices.
    for i, s in ipairs(steps) do
      if s.kind == cur.kind and s.id == cur.id then
        if i > 1 and steps[1].tier == s.tier and s.tier == 2 and steps[1].score < s.score * 1.25 then
          table.remove(steps, i)
          table.insert(steps, 1, s)
        end
        break
      end
    end
  end
  -- Training and repairs come first; a far trainer waits in Up next.
  if NS.Extras and not dungeon and not Core.guideName then
    local special = NS.Extras.SpecialSteps(state)
    if NS.More and GetTime() > (Core.noTalentUntil or 0) then
      local ts = NS.More.TalentStep()
      if ts then special[#special + 1] = ts end
    end
    for i = #special, 1, -1 do
      local sp = special[i]
      table.insert(steps, sp.soft and math.min(2, #steps + 1) or 1, sp)
    end
  end
  -- a skipped flight or hearth only stays off for the trip it was for (5 minutes)
  local skipKey = steps[1] and ((steps[1].rxpStep and ("rxp" .. steps[1].rxpStep)) or (steps[1].kind .. (steps[1].id or steps[1].name or "")))
  local travelOff = GetTime() < (Core.noTravelUntil or 0) and Core.noTravelFor == skipKey
  local tr = (not travelOff) and travelStep(steps[1]) or nil
  if tr then table.insert(steps, 1, tr) end
  Core.steps = steps
  if NS.Plus then NS.Plus.Want(steps) end
  if not engineOn then Core.VerifyPickups(steps) end
  -- quests in your log held back as too high: say so once each
  Core.heldSaid = Core.heldSaid or {}
  for _, h in ipairs(state.heldHigh or {}) do
    if not Core.heldSaid[h.id] then
      Core.heldSaid[h.id] = true
      msg(("Holding |cffffd100%s|r (level %s%s) until you're closer to its level."):format(h.name or "?",
        tostring(h.level or "?"), h.danger and (", enemies level " .. h.danger) or ""))
    end
  end
  local first = steps[1]
  if not cur or not first or cur.kind ~= first.kind or cur.id ~= first.id or (cur.target and cur.target.pt) ~= (first.target and first.target.pt) then
    Core.current = first
    NS.UI.SetWaypoint(first)
    NS.Markers.RefreshMap()
    if NS.Extras then NS.Extras.UpdateItemButton(first) end
    if NS.More then NS.More.SendStep(first) end
  else
    Core.current = first
  end
  NS.UI.Update()
  if NS.Dungeons then NS.Dungeons.Refresh() end
  if NS.Tabs then NS.Tabs.Remember() NS.Tabs.Refresh() end
end

-- Follow a quest the player picked, until it's turned in.
function Core.Focus(questID)
  if not questID or questID == 0 or not ready then return end
  if questID == SwiftLevelerCharDB.focus then return end
  local inLog = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questID)
  if C_QuestLog.GetLogIndexForQuestID and not inLog then return end
  SwiftLevelerCharDB.focus = questID
  SwiftLevelerCharDB.dungeon = nil
  local name = (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)) or P.QuestName(questID) or "that quest"
  msg(("Following |cffffd100%s|r until it's turned in. Type |cffffd100/sl best|r to go back to your guide."):format(name))
  dirtyLog = true
  Core.Replan(true)
end

-- Follow a fixed route, step by step.
function Core.SetRoute(key)
  local route = SwiftLevelerDB.routes and SwiftLevelerDB.routes[key]
  if not route then return end
  local c = SwiftLevelerCharDB
  c.route, c.guideList, c.dungeon, c.focus, c.point = { key = key, i = 1 }, nil, nil, nil, nil
  -- a speed or Polestar route starts at the part for your level, however you open it
  if route.speed and NS.SpeedRoutes and NS.SpeedRoutes.StartFor then
    c.route.i = NS.SpeedRoutes.StartFor(route)
    c.speedOff = nil
  end
  msg(("Following |cffffd100%s|r."):format(route.name))
  Core.current = nil
  dirtyLog = true
  Core.Replan(true)
end

-- Follow a list of quests from the hub.
function Core.SetGuide(name, ids)
  if not ids or #ids == 0 then return end
  local c = SwiftLevelerCharDB
  c.guideList, c.dungeon, c.focus, c.point, c.route = { name = name, ids = ids }, nil, nil, nil, nil
  msg(("Following |cffffd100%s|r. Type |cffffd100/sl best|r to go back to your guide."):format(name))
  Core.current = nil
  dirtyLog = true
  Core.Replan(true)
end

-- Go to a place (from Lookup or Rares), then back to the route.
local function copyPt(pt) return { c = pt.c, x = pt.x, y = pt.y, m = pt.m, mx = pt.mx, my = pt.my } end

-- A list of places to visit in order (exploration, community guides).
function Core.GoToPoints(name, list)
  if not list or #list == 0 then return end
  local q = {}
  for i = 2, #list do q[#q + 1] = { pt = copyPt(list[i].pt), label = list[i].label, goal = list[i].goal } end
  local c = SwiftLevelerCharDB
  c.point = { pt = copyPt(list[1].pt), label = list[1].label, queue = q, guide = name, goal = list[1].goal, total = #list }
  c.dungeon, c.guideList = nil, nil
  msg(("Following |cffffd100%s|r: %d stops. Type |cffffd100/sl best|r to go back to your guide."):format(name, #list))
  Core.current = nil
  Core.Replan(true)
end

function Core.GoToPoint(pt, label)
  if not pt then return end
  local c = SwiftLevelerCharDB
  c.point = { pt = copyPt(pt), label = label }
  c.dungeon = nil
  msg(("Going to |cffffd100%s|r. Type |cffffd100/sl best|r to go back to your guide."):format(label or "your spot"))
  Core.current = nil
  Core.Replan(true)
end

function Core.SetDungeon(id)
  local d = P.GetDungeon(id)
  if not d then return end
  SwiftLevelerCharDB.guideList, SwiftLevelerCharDB.point, SwiftLevelerCharDB.route = nil, nil, nil
  SwiftLevelerCharDB.dungeon = id
  SwiftLevelerCharDB.focus = nil
  msg(("Getting the quests for |cffffd100%s|r, then heading to the entrance. Type |cffffd100/sl best|r to go back to your guide."):format(d.name))
  Core.current = nil
  dirtyLog = true
  Core.Replan(true)
end

function Core.ClearFocus()
  local c = SwiftLevelerCharDB
  if not c.focus and not c.dungeon and not c.guideList and not c.point and not c.route then return end
  -- leaving the speed route: it stays off until you pick it again (Guides page)
  local r = c.route and SwiftLevelerDB.routes and SwiftLevelerDB.routes[c.route.key]
  if r and r.speed and not r.polestar then c.speedOff = true end
  c.focus, c.dungeon, c.guideList, c.point, c.route = nil, nil, nil, nil, nil
  -- back to the Polestar route, where you were on it
  if NS.PolestarGuides and SwiftLevelerDB.polestarRoute ~= false and NS.PolestarGuides.Follow(nil, true) then
    msg(("Back to |cffffd100%s|r."):format(NS.PolestarGuides.CurrentLabel() or "the leveling route"))
    return
  end
  msg("Back to the best route.")
  Core.current = nil
  Core.Replan(true)
end

-- Skips of quests in your log last until your next level. Skips from before this rule (they
-- never ended, so quests in the log were left out for good) end once, with a note.
function Core.ExpireSkips()
  local c = SwiftLevelerCharDB
  if not c or not c.ignored then return end
  local lvl = UnitLevel("player") or 1
  local back = {}
  for id, v in pairs(c.ignored) do
    if type(v) == "number" and v < lvl then c.ignored[id] = nil back[#back + 1] = id end
  end
  if not c.skipsMigrated and next(state.log) then
    c.skipsMigrated = true
    -- quests already missed once count as one miss
    c.notOfferedN = c.notOfferedN or {}
    for id in pairs(c.notOffered or {}) do c.notOfferedN[id] = math.max(1, c.notOfferedN[id] or 0) end
    for id, v in pairs(c.ignored) do
      if v == true and state.log[id] then c.ignored[id] = nil back[#back + 1] = id end
    end
  end
  if #back > 0 then
    local names = {}
    for _, id in ipairs(back) do
      local e = state.log[id]
      names[#names + 1] = "|cffffd100" .. ((e and e.title) or P.QuestName(id) or ("Quest " .. id)) .. "|r"
    end
    msg(("Back on the guide (you skipped them before): %s."):format(table.concat(names, ", ")))
  end
end

function Core.UndoSkip()
  local id = Core.lastSkipped
  if not id or not SwiftLevelerCharDB.ignored[id] then msg("Nothing to undo.") return end
  SwiftLevelerCharDB.ignored[id] = nil
  Core.lastSkipped = nil
  msg(("|cffffd100%s|r is back."):format(P.QuestName(id) or "That quest"))
  Core.current = nil
  Core.Replan(true)
end

-- You're at the quest giver but the quest isn't offered (a hidden requirement): drop it until
-- you level up.
-- The NPCs that start quest `id` (from the quest data).
local function giversOf(id)
  local sb = P.get(P.Entities(), id, "startedBy")
  local out = {}
  if type(sb) == "table" and type(sb[1]) == "table" then
    for _, n in pairs(sb[1]) do if type(n) == "number" then out[n] = true end end
  end
  return out
end
Core.GiversOf = giversOf

-- Every quest the guide could send you to at these NPCs (open for your level, not in your log,
-- not done, not already marked).
local function pendingFrom(npcs)
  local out = {}
  if not P.index or not next(npcs) then return out end
  for _, e in ipairs(P.index) do
    if P.IsAvailable(e, state) then
      for n in pairs(giversOf(e.id)) do
        if npcs[n] then out[#out + 1] = e.id break end
      end
    end
  end
  return out
end
Core.PendingFrom = pendingFrom

function Core.NotOffered(id, why, quiet)
  if not id then return end
  SwiftLevelerCharDB.notOffered = SwiftLevelerCharDB.notOffered or {}
  if SwiftLevelerCharDB.notOffered[id] and SwiftLevelerCharDB.notOffered[id] >= UnitLevel("player") then return end
  -- Missed once: try again next level. Missed at two different levels: the server doesn't have
  -- it for you (some quests in the data never show up on this server), so it stays out for good.
  local c = SwiftLevelerCharDB
  c.notOfferedN = c.notOfferedN or {}
  c.notOfferedN[id] = (c.notOfferedN[id] or 0) + 1
  local forGood = c.notOfferedN[id] >= 2
  c.notOffered[id] = forGood and 999 or UnitLevel("player")
  if quiet then return forGood end
  if forGood then
    msg(("|cffffd100%s|r still isn't offered%s. It looks like this server doesn't have it for you, so I'll leave it out."):format(P.QuestName(id) or "That quest", why or ""))
  else
    msg(("|cffffd100%s|r isn't offered to you yet%s. I'll try it again when you level up."):format(P.QuestName(id) or "That quest", why or ""))
  end
  Core.current = nil
  Core.Replan(true)
end

-- Ask the game whether the quests we'd send you to pick up exist on this server at all. The
-- quest data comes from other versions of the game (Season of Discovery and others), and some of
-- its quests aren't on this server. The answer comes back as QUEST_DATA_LOAD_RESULT (Plus.lua
-- passes it to Core.QuestLoaded). A quest the game says it doesn't have is left out, so you're
-- never sent to a giver for it.
local asked, known = {}, {}
function Core.VerifyPickups(steps)
  if not (C_QuestLog and C_QuestLog.RequestLoadQuestByID) then return end
  local n = 0
  for _, s in ipairs(steps or {}) do
    if s.kind == "pickup" and s.id and known[s.id] == nil and not asked[s.id] then
      asked[s.id] = GetTime()
      pcall(C_QuestLog.RequestLoadQuestByID, s.id)
      n = n + 1
      if n >= 8 then break end
    end
  end
end
function Core.QuestLoaded(id, success)
  if not asked[id] then return end
  asked[id] = nil
  known[id] = success and true or false
  if success then return end
  -- The game has no such quest: out for good, without a trip to the giver.
  local c = SwiftLevelerCharDB
  c.notOffered = c.notOffered or {}
  c.notOfferedN = c.notOfferedN or {}
  c.notOffered[id], c.notOfferedN[id] = 999, 2
  msg(("|cffffd100%s|r isn't on this server, so I've left it out."):format(P.QuestName(id) or ("Quest " .. id)))
  local cur = Core.current
  if cur and cur.id == id then Core.current = nil end
  Core.Replan(true)
end
Core._questKnown = known

-- Several quests from one giver at once, with one message.
function Core.NotOfferedMany(ids, why)
  if #ids == 0 then return end
  if #ids == 1 then return Core.NotOffered(ids[1], why) end
  local names, gone = {}, 0
  for _, id in ipairs(ids) do
    if Core.NotOffered(id, why, true) then gone = gone + 1 end
    names[#names + 1] = "|cffffd100" .. (P.QuestName(id) or ("Quest " .. id)) .. "|r"
  end
  msg(("Not offered to you%s: %s. %s"):format(why or "", table.concat(names, ", "),
    gone == #ids and "This server doesn't seem to have them for you, so I'll leave them out."
      or "I'll try them again when you level up."))
  Core.current = nil
  Core.Replan(true)
end

local arrivedAt, arrivedFor
local function checkPickupArrival()
  local cur = Core.current
  if not cur or cur.kind ~= "pickup" or not cur.id or not cur.target or not state.pos then arrivedAt = nil return end
  local d = P.dist(state.pos, cur.target.pt)
  -- Map spots are rough (and a spot over a cave counts only once you're down in it).
  local under = NS.Paths and NS.Paths.Underground and NS.Paths.Underground(cur.target.pt)
  local uz = NS.Paths and NS.Paths.PlayerZ and NS.Paths.PlayerZ()
  local onTop = under and uz and uz > under + 15
  if d and d < 15 and not onTop then
    if arrivedFor ~= cur.id then arrivedAt, arrivedFor = GetTime(), cur.id end
    -- At the giver for 20 seconds without getting the quest: it isn't there for you (yet).
    if GetTime() - arrivedAt > 20 and not P.InLog(state, cur.id) and GetTime() - (Core.lastQuestWindow or 0) > 30 then
      arrivedAt, arrivedFor = nil, nil
      -- None of this giver's quests came your way: leave them all for now (not one by one,
      -- which sent you back to the same giver for the next one).
      local ids = pendingFrom(giversOf(cur.id))
      local has = false
      for _, id in ipairs(ids) do if id == cur.id then has = true end end
      if not has then table.insert(ids, 1, cur.id) end
      Core.NotOfferedMany(ids, (" by %s"):format(cur.target.label or "that giver"))
    end
  else
    arrivedAt, arrivedFor = nil, nil
  end
end
Core.CheckPickupArrival = checkPickupArrival

-- Talking to the giver: if the quest isn't in what they offer, it isn't available yet.
function Core.CheckOffered(offeredIDs, offeredTitles)
  -- Who you're talking to.
  local npc
  local ok, guid = pcall(UnitGUID, "npc")
  if ok and guid and not (issecretvalue and issecretvalue(guid)) then
    local kind, _, _, _, _, npcID = strsplit("-", guid)
    if kind == "Creature" then npc = tonumber(npcID) end
  end
  local offered, titles = {}, {}
  for _, id in ipairs(offeredIDs or {}) do offered[id] = true end
  for _, t in ipairs(offeredTitles or {}) do titles[t] = true end
  local function isOffered(id)
    if offered[id] then return true end
    local name = P.QuestName(id)
    return name and titles[name] or false
  end
  local missing = {}
  if npc then
    -- What this giver really offers you, against everything the guide would send you here for.
    for _, id in ipairs(pendingFrom({ [npc] = true })) do
      if not isOffered(id) then missing[#missing + 1] = id end
    end
  else
    -- Giver unknown (hidden in combat): judge only the step you came for, if you're at its spot.
    local cur = Core.current
    if not cur or cur.kind ~= "pickup" or not cur.id or not cur.target or not state.pos then return end
    local d = P.dist(state.pos, cur.target.pt)
    if not d or d > 12 then return end
    if not isOffered(cur.id) then missing[1] = cur.id end
  end
  Core.NotOfferedMany(missing, " by this quest giver")
end

function Core.SkipCurrent()
  local cur = Core.current
  if not cur then msg("Nothing to skip.") return end
  -- following a RestedXP guide: tick off its step there, RestedXP moves on
  if cur.rxpStep and NS.RXP and NS.RXP.On() then
    local ok = NS.RXP.Skip(cur.rxpStep)
    Core.current = nil
    Core.Replan(true)
    if ok then msg("Skipped this step.") end
    return
  end
  -- following the guide engine: skip its step, as Polestar's Skip does
  if cur.engineStep and NS.EngineBridge and NS.EngineBridge.On() then
    local Eng = SwiftLevelerEngineNS.Engine
    local ok = pcall(Eng.Skip)
    Core.current = nil
    Core.Replan(true)
    if ok then msg("Skipped this step.") end
    return
  end
  if not cur.id then
    -- Not a quest: training, repairs, travel or zone suggestions are snoozed for this session.
    local cp = SwiftLevelerCharDB.point
    if cur.place and cp then
      -- Skip this stop of a guide made of places.
      local q = cp.queue
      if q and #q > 0 then
        local nxt = table.remove(q, 1)
        SwiftLevelerCharDB.point = { pt = nxt.pt, label = nxt.label, queue = q, guide = cp.guide, goal = nxt.goal, total = cp.total }
      else
        SwiftLevelerCharDB.point = nil
      end
      Core.current = nil
      Core.Replan(true)
      return
    end
    if cur.kind == "talent" then Core.noTalentUntil = GetTime() + 600
    elseif cur.kind == "train" then SwiftLevelerCharDB.trainedLevel = UnitLevel("player")
    elseif cur.kind == "repair" then SwiftLevelerDB.repairReminder = false msg("Repair reminders off. Turn them back on in settings.")
    elseif cur.kind == "fly" or cur.kind == "hearth" or cur.kind == "boat" then
      Core.noTravelUntil = GetTime() + 300
      local a = cur.after
      Core.noTravelFor = a and ((a.rxpStep and ("rxp" .. a.rxpStep)) or (a.kind .. (a.id or a.name or ""))) or nil
    elseif cur.kind == "zone" then state.suggestZonesOff = true end
    Core.current = nil
    Core.Replan(true)
    return
  end
  -- A quest you have: skipped until your next level (then it's guided again). One you don't
  -- have yet: left out until you take it back.
  SwiftLevelerCharDB.ignored[cur.id] = P.InLog(state, cur.id) and UnitLevel("player") or true
  Core.lastSkipped = cur.id
  if SwiftLevelerCharDB.focus == cur.id then SwiftLevelerCharDB.focus = nil end
  msg(("Skipping |cffffd100%s|r. Type |cffffd100/sl undo|r to take it back."):format(cur.name))
  Core.current = nil
  Core.Replan(true)
end

---------------------------------------------------------------------------------------------
-- Auto accept and turn in (hold Shift to do it yourself)
---------------------------------------------------------------------------------------------

local function autoOK(setting)
  -- following a RestedXP guide: RestedXP accepts and hands in by its own rules, except that
  -- "Hand in every finished quest" still hands in whatever is finished
  if NS.RXP and NS.RXP.On() then
    if setting == "autoTurnIn" and SwiftLevelerDB.turnInAll then
      return not IsShiftKeyDown() and not SwiftLevelerCharDB.paused
    end
    return false
  end
  return SwiftLevelerDB[setting] and not IsShiftKeyDown() and not SwiftLevelerCharDB.paused
end

-- Pause: the line, the arrow and quest automation stop until you go on. The window stays.
function Core.TogglePause(on)
  if on == nil then on = not SwiftLevelerCharDB.paused end
  SwiftLevelerCharDB.paused = on or nil
  msg(on and "Paused: no line, arrow or automation until you go on (/sl pause again)." or "Going on.")
  if NS.UI and NS.UI.ApplyVisibility then NS.UI.ApplyVisibility() end
  if NS.Cards and NS.Cards.Refresh then NS.Cards.Refresh() end
end
Core.DEFAULTS = defaults

-- Stop a trip (hand-ins, a picked place) and go back to the guide.
function Core.BackToGuide()
  if not SwiftLevelerCharDB.point then msg("You're already on your guide.") return end
  SwiftLevelerCharDB.point = nil
  Core.current = nil
  Core.Replan(true)
  msg("Back to your guide.")
end

local function isIgnored(id) return id and SwiftLevelerCharDB.ignored[id] end

-- Auto accept only takes quests that are on the guide: the ones the planner picked for the
-- fastest leveling (state.worthy). Others are left for you to accept yourself.
-- "acceptOnGuide" off goes back to taking every quest that isn't gray.
local function worthAccepting(id)
  if not id or isIgnored(id) then return false end
  if SwiftLevelerDB.acceptOnGuide == false and not SwiftLevelerDB.worthyOnly then return true end
  return state.worthy and state.worthy[id] or false
end
Core.WorthAccepting = worthAccepting

local questEvents = {}

function questEvents.QUEST_DETAIL()
  Core.lastQuestWindow = GetTime()
  if not autoOK("autoAccept") then return end
  -- Quests the game accepts by itself (escorts shared with you) only need a nod.
  if QuestGetAutoAccept and QuestGetAutoAccept() then
    if AcknowledgeAutoAcceptQuest then AcknowledgeAutoAcceptQuest() end
    return
  end
  local id = GetQuestID and GetQuestID()
  if not worthAccepting(id) then
    if id and SwiftLevelerDB.acceptOnGuide ~= false and not (state.log and state.log[id]) then
      msg(("Not on the guide, so not taken: |cffffd100%s|r. Accept it yourself if you want it."):format((GetTitleText and GetTitleText()) or "this quest"))
    end
    return
  end
  AcceptQuest()
end

function questEvents.QUEST_PROGRESS()
  if autoOK("autoTurnIn") and IsQuestCompletable() then CompleteQuest() end
end

function questEvents.QUEST_COMPLETE()
  if not autoOK("autoTurnIn") then return end
  local choices = GetNumQuestChoices()
  if choices <= 1 then
    GetQuestReward(choices)
  elseif SwiftLevelerDB.autoReward and NS.Extras then
    local pick, why = NS.Extras.PickReward()
    if pick then
      local link = GetQuestItemLink("choice", pick)
      msg(("Took %s: %s."):format(link or "a reward", why))
      GetQuestReward(pick)
    else
      msg("Pick your reward.")
    end
  else
    msg("Pick your reward.")
  end
end

function questEvents.GOSSIP_SHOW()
  if not C_GossipInfo then return end
  local offered, titles = {}, {}
  for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
    if q.questID then offered[#offered + 1] = q.questID end
    if q.title then titles[#titles + 1] = q.title end
  end
  Core.lastQuestWindow = GetTime()
  C_Timer.After(0.2, function() Core.CheckOffered(offered, titles) end)
  if autoOK("autoTurnIn") then
    for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
      if q.isComplete and q.questID then
        C_GossipInfo.SelectActiveQuest(q.questID)
        return
      end
    end
  end
  if autoOK("autoAccept") then
    for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
      if q.questID and worthAccepting(q.questID) and not q.isTrivial and not q.repeatable then
        C_GossipInfo.SelectAvailableQuest(q.questID)
        return
      end
    end
  end
end

function questEvents.QUEST_GREETING()
  local titles = {}
  for i = 1, (GetNumAvailableQuests() or 0) do titles[#titles + 1] = GetAvailableTitle(i) end
  Core.lastQuestWindow = GetTime()
  C_Timer.After(0.2, function() Core.CheckOffered(nil, titles) end)
  if autoOK("autoTurnIn") then
    for i = 1, GetNumActiveQuests() do
      local _, complete = GetActiveTitle(i)
      if complete then SelectActiveQuest(i) return end
    end
  end
  if autoOK("autoAccept") then
    for i = 1, GetNumAvailableQuests() do
      local trivial = IsAvailableQuestTrivial and IsAvailableQuestTrivial(i)
      local id = GetAvailableQuestInfo and select(5, GetAvailableQuestInfo(i))
      if not trivial and worthAccepting(id) then
        SelectAvailableQuest(i) return
      end
    end
  end
end

---------------------------------------------------------------------------------------------
-- XP rate
---------------------------------------------------------------------------------------------

local session = { start = nil, gained = 0, lastXP = nil }

function Core.XPRate()
  if not session.start then return nil end
  local elapsed = GetTime() - session.start
  if elapsed < 120 or session.gained <= 0 then return nil end
  local perHour = session.gained / elapsed * 3600
  local left = UnitXPMax("player") - UnitXP("player")
  return perHour, left / perHour * 60
end

local function onXP()
  local xp = UnitXP("player")
  if session.lastXP and xp > session.lastXP then
    session.gained = session.gained + (xp - session.lastXP)
  end
  session.lastXP = xp
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")

local function startIndex()
  local _, _, raceID = UnitRace("player")
  local _, _, classID = UnitClass("player")
  NS.UI.SetStatus("Reading quest data...")
  P.BuildIndex(raceID, classID, function()
    ready = true
    P.BuildDungeons()
    Core.Replan(true)
    if NS.Extras then NS.Extras.ScanServices(function()
      Core.Replan(true)
      if NS.MapExtras then NS.MapExtras.Invalidate() end
    end) end
    -- Rewards, rares, treasure and Lookup data, read slowly in the background.
    C_Timer.After(15, function() P.BuildLookup() end)
  end)
end

local onEvent
f:SetScript("OnEvent", function(self, event, arg1, arg2)
  local ok, err = xpcall(function() return onEvent(self, event, arg1, arg2) end,
    function(e) return tostring(e) .. "\n" .. (debugstack and debugstack(2, 4, 0) or "") end)
  if not ok then
    DEFAULT_CHAT_FRAME:AddMessage("|cffff5544Swift Leveler error (" .. event .. "):|r " .. tostring(err) .. " |cff8899aa(/sl report to send it)|r")
    if NS.Tools then NS.Tools.AddError(event .. ": " .. tostring(err)) end
  end
end)
onEvent = (function(_, event, arg1, arg2)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    SwiftLevelerDB = SwiftLevelerDB or {}
    for k, v in pairs(defaults) do
      if SwiftLevelerDB[k] == nil then SwiftLevelerDB[k] = v end
    end
    -- 2.9.0: everyone starts from the author's own settings once (change them again any time).
    -- beacons over far-away objectives: off again (only the markers up close), once for everyone
    if not SwiftLevelerDB.beaconsOff then SwiftLevelerDB.objectiveBeacons = nil SwiftLevelerDB.beaconsOff = true end
    if not SwiftLevelerDB.preset290 then
      for k, v in pairs({ followEUI = false, frameWidth = 300, gearSource = "flb", hubLoops = true, lineStyle = "wisp", minXPPct = 4, opacity = 0.5, scale = 1.291, scheme = "graphite", showArrow = false, skin = "blizzard", tracker = true, windowStyle = "transparent", cardOpacity = 0.45, showRewards = true }) do SwiftLevelerDB[k] = v end
      SwiftLevelerDB.scaleSet = true
      SwiftLevelerDB.preset290 = true
    end
    -- 1.4.3: the game's waypoint pin is off by default; switch it off for existing settings once.
    if not SwiftLevelerDB.pinOff143 then
      SwiftLevelerDB.blizzardPin = false
      SwiftLevelerDB.pinOff143 = true
      -- Remove the pin older versions left behind.
      if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false) end
    end
    -- 2.6.2: Swift Leveler's own ground line comes first; Shortest Path Forever only when asked.
    if not SwiftLevelerDB.spfOff262 then
      SwiftLevelerDB.useSPF = false
      SwiftLevelerDB.spfOff262 = true
    end
    SwiftLevelerCharDB = SwiftLevelerCharDB or {}
    SwiftLevelerCharDB.ignored = SwiftLevelerCharDB.ignored or {}
    if SwiftLevelerCharDB.hidden == nil then SwiftLevelerCharDB.hidden = false end
  elseif event == "PLAYER_LOGIN" then
    NS.UI.Create()
    -- Install check: the walking maps are separate folders and easy to leave behind.
    local missing = {}
    for _, name in ipairs({ "SwiftLeveler_Nav", "SwiftLeveler_Nav_EK", "SwiftLeveler_Nav_Kalimdor" }) do
      local ok, exists = pcall(function()
        if C_AddOns and C_AddOns.DoesAddOnExist then return C_AddOns.DoesAddOnExist(name) end
        local getInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
        if not getInfo then return true end
        local _, _, _, _, reason = getInfo(name)
        return reason ~= "MISSING"
      end)
      if ok and exists == false then missing[#missing + 1] = name end
    end
    if #missing > 0 then
      msg("Walking routes are missing: copy these folders into Interface\\AddOns too: " .. table.concat(missing, ", ") .. ". Then restart the game.")
    end
    local ok, err = P.Init()
    if not ok then
      NS.UI.SetStatus(err)
      msg(err)
      return
    end
    session.start, session.lastXP = GetTime(), UnitXP("player")
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
      "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "PLAYER_XP_UPDATE", "QUEST_DETAIL",
      "QUEST_PROGRESS", "QUEST_COMPLETE", "GOSSIP_SHOW", "QUEST_GREETING",
      "PLAYER_MOUNT_DISPLAY_CHANGED", "UI_INFO_MESSAGE", "QUEST_WATCH_UPDATE", "UNIT_QUEST_LOG_CHANGED",
      "LOOT_CLOSED" }) do
      pcall(f.RegisterEvent, f, e)
    end
    Core.HookQuestSelection()
    NS.Markers.Init()
    NS.MapPins.Init()
    NS.GroundLine.Init()
    if NS.Settings then NS.Settings.Init() end
    if NS.Paths then NS.Paths.Init() end
    if NS.MapExtras then NS.MapExtras.Init() end
    C_Timer.After(2, startIndex)
    C_Timer.NewTicker(3, function()
      Core.Replan(false)
      checkPickupArrival()
      if NS.More then NS.More.CheckTaxi() end
    end)
  elseif questEvents[event] then
    questEvents[event]()
  elseif event == "SUPER_TRACKING_CHANGED" then
    Core.OnSuperTrack()
  elseif event == "PLAYER_XP_UPDATE" then
    onXP()
  elseif event == "QUEST_LOG_UPDATE" then
    dirtyLog = true
    Core.Replan(false)
  elseif event == "UI_INFO_MESSAGE" or event == "QUEST_WATCH_UPDATE" or event == "LOOT_CLOSED"
    or (event == "UNIT_QUEST_LOG_CHANGED" and arg1 == "player") then
    -- "Item: 1/1", a looted quest item, a tracker update: the quest log changes a moment
    -- later, so read it right after that and once more to be sure.
    dirtyLog = true
    C_Timer.After(0.2, function() dirtyLog = true Core.Replan(true) end)
    C_Timer.After(0.9, function() dirtyLog = true Core.Replan(true) end)
  elseif event == "QUEST_TURNED_IN" then
    if arg1 then
      state.done[arg1] = true
      local entry = state.log[arg1]
      if entry and entry.dataId and SwiftLevelerCharDB then
        SwiftLevelerCharDB.doneAlias = SwiftLevelerCharDB.doneAlias or {}
        SwiftLevelerCharDB.doneAlias[entry.dataId] = true
        state.done[entry.dataId] = true
      end
    end
    dirtyLog = true
    C_Timer.After(0.3, function() Core.Replan(true) end)
    C_Timer.After(1.2, function() dirtyLog = true Core.Replan(true) end)
  elseif event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" then
    if event == "QUEST_ACCEPTED" then
      Core.MarkAccepted()
      if NS.Tools then NS.Tools.QuestAccepted((arg2 and arg2 > 0) and arg2 or arg1) end
    end
    dirtyLog = true
    C_Timer.After(0.2, function() Core.Replan(true) end)
    C_Timer.After(1.2, function() dirtyLog = true Core.Replan(true) end)
  elseif event == "PLAYER_LEVEL_UP" then
    C_Timer.After(1, function() Core.ExpireSkips() Core.Replan(true) end)
  else
    Core.Replan(false)
  end
end)

---------------------------------------------------------------------------------------------
-- Noticing when the player picks a quest (quest log click or quest tracker click).
-- The game also selects quests on its own, for example when the log opens, so a selection only
-- counts when it comes right after a mouse click.
---------------------------------------------------------------------------------------------

local lastClick = 0
local ourPinUntil = 0

function Core.MarkOwnPin() ourPinUntil = GetTime() + 0.5 end

local lastAccept = 0
function Core.MarkAccepted() lastAccept = GetTime() end

local function playerPicked(questID)
  if GetTime() - lastClick > 0.6 then return end
  if GetTime() - lastAccept < 1.5 then return end -- the game may select a quest you just accepted
  Core.Focus(questID)
end

function Core.OnSuperTrack()
  if GetTime() > ourPinUntil then
    local id = C_SuperTrack.GetSuperTrackedQuestID()
    if id and id > 0 then playerPicked(id) end
  end
end

function Core.HookQuestSelection()
  local clicks = CreateFrame("Frame")
  if pcall(clicks.RegisterEvent, clicks, "GLOBAL_MOUSE_DOWN") then
    clicks:SetScript("OnEvent", function() lastClick = GetTime() end)
  else
    -- Older clients: accept any selection made while the quest log is open.
    lastClick = math.huge
  end
  if C_QuestLog.SetSelectedQuest then
    hooksecurefunc(C_QuestLog, "SetSelectedQuest", function(questID) playerPicked(questID) end)
  end
  if SelectQuestLogEntry then
    hooksecurefunc("SelectQuestLogEntry", function(index)
      local id
      if C_QuestLog.GetInfo then
        local info = C_QuestLog.GetInfo(index)
        id = info and not info.isHeader and info.questID
      elseif GetQuestLogTitle then
        id = select(8, GetQuestLogTitle(index))
      end
      playerPicked(id)
    end)
  end
  if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
    pcall(f.RegisterEvent, f, "SUPER_TRACKING_CHANGED")
  end
end

---------------------------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------------------------

local function onOff(v, default)
  if v == "on" then return true elseif v == "off" then return false end
  return default
end

local function help()
  msg("commands:")
  print("  /sl  - show or hide the guide")
  print("  /sl settings  - open the settings window")
  print("  /sl guides  - the hub: guides, lookup, dungeons, rares, professions, talents")
  print("  /sl lookup [name]  - find a quest, NPC, item or object and go there")
  print("  /sl rares | professions | talents  - open that page of the hub")
  print("  /sl undo  - take back the last skip")
  print("  /sl report  - a bug report to copy and send")
  print("  /sl check   - check that everything works")
  print("  /sl tour    - a tour of the card window")
  print("  /sl session 60 - play 60 minutes, then go to an inn to log out rested")
  print("  /sl grind  - go to the best grind spot near you")
  print("  /sl perf  - what the addon costs (memory and time)")
  print("  /sl quicksetup  - the three setup questions again")
  print("  /sl route  - work out a fixed 1-60 route for your race (/sl route here: the next 10 levels)")
  print("  /sl stats  - your recorded step times and XP per hour")
  print("  /sl alts | gear | travel | zones  - your characters, upgrades near you, boat times, the zone route")
  print("  /sl share | import  - share your quest times, or import times or a community guide")
  print("  /sl share guide  - share your recorded guides  ·  /sl record  - save your leveling as a guide")
  print("  /sl freedoom  - play Freedoom Arcade by petllama (its own addon, if you have it)")
  print("  /sl play  - Wyvern Run, a small game for flights")
  print("  /sl tracker  - the Swift quest tracker on or off")
  print("  /sl pawn  - import a Pawn scale for gear scores")
  print("  /sl shopping  - quest items to buy and crafting materials")
  print("  /sl profile save NAME | load NAME  - settings profiles")
  print("  /sl keys  - quick key binding")
  print("  /sl paths  - how much of the world the addon has learned to walk")
  print("  /sl welcome  - show the welcome again")
  print("  /sl skip  - skip the current quest")
  print("  /sl best  - stop following the quest you picked and go back to the best route")
  print("  /sl dungeons  - pick a dungeon and get guided to all its quests")
  print("  /sl unskip  - bring back every skipped quest")
  print("  /sl auto on|off  - auto accept and turn in quests (hold Shift to stop it)")
  print("  /sl worthy [5]  - only high-XP quests (at least 5% of a level, the default)")
  print("  /sl all  - show every quest, even low-XP ones")
  print("  /sl elite on|off  - skip quests with elite enemies")
  print("  /sl markers on|off  - glowing markers over enemies to kill or loot")
  print("  /sl markersize 1.5  - make the enemy markers bigger or smaller")
  print("  /sl far on|off  - show enemy name plates from farther away")
  print("  /sl map on|off  - your next stop and quest areas on the world map and minimap")
  print("  /sl guide line|arrow|both  - line on the ground in front of you, the arrow, or both")
  print("  /sl arrow on|off  - show or hide the arrow")
  print("  /sl pin on|off  - also place the game's own map pin")
  print("  /sl lock | unlock  - lock or move the windows")
  print("  /sl scale 0.8  - resize the windows")
  print("  /sl why  - why the ground line isn't showing")
  print("  /sl cleanup  - list quests that aren't worth it any more and drop them in one click")
  print("  /sl check  - switch on what Swift Leveler needs and list addons that get in the way")
  print("  /sl calibrate  - line off the ground? fit it to your camera in a few clicks")
  print("  /sl linecheck  - show how far the line is from the game's own marker, in pixels")
  print("  /sl reset  - put the windows back in the middle")
end

SLASH_SWIFTLEVELER1 = "/sl"
SLASH_SWIFTLEVELER2 = "/swift"
SlashCmdList.SWIFTLEVELER = function(input)
  local cmd, arg = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  local db = SwiftLevelerDB
  if cmd == "__apply" then
    NS.UI.ApplyVisibility()
  elseif cmd == "__pad" then
    NS.UI.TogglePadFocus()
  elseif cmd == "" then
    SwiftLevelerCharDB.hidden = not SwiftLevelerCharDB.hidden
    NS.UI.ApplyVisibility()
  elseif cmd == "travel" then
    -- why a flight, boat or hearth is (or isn't) offered for the step you're on
    local s = Core.current and (Core.current.after or Core.current)
    local pos = state.pos
    local fl = 0
    for _ in pairs(SwiftLevelerCharDB.flights or {}) do fl = fl + 1 end
    msg(("Flight paths known: %d. Flights %s, hearth %s."):format(fl, SwiftLevelerDB.useFlights ~= false and "on" or "off",
      SwiftLevelerDB.useHearth ~= false and "on" or "off"))
    if not pos then msg("Can't read where you are right now.") return end
    if not (s and s.target and s.target.pt) then msg("This step has no spot to travel to.") return end
    if NS.Travel.ResetCache then NS.Travel.ResetCache() end
    local secs, mode, info = NS.Travel.Best(pos, s.target.pt, state.speed)
    local walk = NS.Travel.dist(pos, s.target.pt)
    msg(("To %s: walking %s, best: %s (%s)."):format(s.name or "the step",
      walk and ("%d yd, about %d min"):format(walk, math.ceil(walk / state.speed / 60)) or "another continent",
      mode or "?", secs and secs < math.huge and ("about %d min"):format(math.ceil(secs / 60)) or "no way found"))
    if info and info.fromName then msg(("Via %s to %s."):format(info.fromName, info.toName or "?")) end
    if GetTime() < (Core.noTravelUntil or 0) then
      msg(("A skipped trip is off for %d s more (only for that step)."):format(math.ceil((Core.noTravelUntil or 0) - GetTime())))
    end
  elseif cmd == "back" then
    Core.BackToGuide()
  elseif cmd == "skip" then
    Core.SkipCurrent()
  elseif cmd == "best" then
    local c = SwiftLevelerCharDB
    if c.focus or c.dungeon or c.guideList or c.point or c.route then Core.ClearFocus() else msg("Already on the best route.") end
  elseif cmd == "settings" or cmd == "options" or cmd == "config" then
    NS.Settings.Toggle()
  elseif cmd == "guides" or cmd == "hub" then
    NS.Hub.Toggle("guides")
  elseif cmd == "lookup" or cmd == "find" then
    NS.Hub.Toggle("lookup")
    if arg ~= "" and SwiftLevelerHubSearch then SwiftLevelerHubSearch:SetText(arg) end
  elseif cmd == "rares" then
    NS.Hub.Toggle("rares")
  elseif cmd == "professions" or cmd == "prof" then
    NS.Hub.Toggle("professions")
  elseif cmd == "talents" then
    NS.Hub.Toggle("talents")
  elseif cmd == "paths" then
    local cells, passes = NS.Paths.Stats()
    msg(("Learned %d path spots and %d zone passes. Shortest Path Forever: %s."):format(cells, passes,
      NS.Paths.SPFInstalled() and (NS.Paths.SPFActive() and "doing the walking route" or "installed, not used") or "not installed"))
  elseif cmd == "tour" then
    if NS.Tour then NS.Tour.Start() end
  elseif cmd == "session" then
    local n = tonumber(arg)
    if n and n >= 5 then NS.Session.Start(math.floor(n)) elseif NS.Session.Left() then NS.Session.Stop() else NS.Session.AskStart() end
  elseif cmd == "engine" then
    -- /sl engine on|off: follow the built-in guide engine (as Polestar) or Swift Leveler's own planner
    if arg == "off" then SwiftLevelerDB.engine = false elseif arg == "on" then SwiftLevelerDB.engine = nil end
    msg("Guide engine: " .. ((NS.EngineBridge and NS.EngineBridge.On()) and "on" or "off") .. ".")
    Core.current = nil
    Core.Replan(true)
  elseif cmd == "enginedebug" then
    local ens = SwiftLevelerEngineNS
    if ens then ens.verbose = not ens.verbose msg("Engine messages: " .. (ens.verbose and "on" or "off") .. ".") end
  elseif NS.PolestarGuides and (cmd == "polestar" or (cmd == "guide" and (arg == "" or arg == "fix" or arg == "status"))) then
    -- what the Polestar guide sees and decides; "/sl guide fix" moves you to the guide for your level
    if arg == "fix" then NS.PolestarGuides.Auto() end
    for _, line in ipairs(NS.PolestarGuides.Status()) do msg(line) end
  elseif cmd == "check" or cmd == "health" then
    if NS.Health then NS.Health.Check(true) end
  elseif cmd == "report" or cmd == "bug" then
    NS.Tools.ShowReport()
  elseif cmd == "alts" then
    NS.Hub.Toggle("alts")
  elseif cmd == "gear" then
    NS.Hub.Toggle("gear")
  elseif cmd == "travel" or cmd == "boats" then
    NS.Hub.Toggle("travel")
  elseif cmd == "zones" or cmd == "zoneroute" then
    NS.Hub.Toggle("zones")
  elseif cmd == "share" then
    if (arg or ""):find("guide") then NS.Plus.ShareGuide() else NS.Plus.ShareTimes() end
  elseif cmd == "doom" or cmd == "freedoom" then
    NS.Plus.OpenDoom()
  elseif cmd == "record" then
    NS.Plus.SaveJourneyAsGuide()
  elseif cmd == "import" then
    NS.Plus.Import()
  elseif cmd == "tracker" then
    SwiftLevelerDB.tracker = not SwiftLevelerDB.tracker
    if NS.Tracker then NS.Tracker.Apply() end
    msg("Quest tracker " .. (SwiftLevelerDB.tracker and "on." or "off."))
  elseif cmd == "shopping" or cmd == "shop" then
    NS.Hub.Toggle("shopping")
  elseif cmd == "profile" then
    local sub, name = (arg or ""):match("^(%S*)%s*(.-)%s*$")
    if sub == "save" and name ~= "" then NS.Plus.SaveProfile(name)
    elseif sub == "load" and name ~= "" then NS.Plus.LoadProfile(name)
    else NS.Hub.Toggle("alts") end
  elseif cmd == "keys" then
    if QuickKeybindFrame then pcall(ShowUIPanel, QuickKeybindFrame)
    elseif KeyBindingFrame_LoadUI then pcall(KeyBindingFrame_LoadUI) pcall(ShowUIPanel, KeyBindingFrame) end
  elseif cmd == "pawn" then
    NS.Plus.ImportPawn()
  elseif cmd == "play" or cmd == "game" then
    NS.Plus.Game()
  elseif cmd == "stats" then
    NS.Hub.Toggle("stats")
  elseif cmd == "route" or cmd == "routes" then
    if arg == "here" then NS.Routes.Build(true, math.min(60, UnitLevel("player") + 10))
    else NS.Routes.Build(false, 60) end
  elseif cmd == "exportmaps" then
    -- Corners of every map in world yards, for the route simulations on GitHub.
    local out, n = {}, 0
    for id = 1, 3000 do
      local info = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
      if info and info.mapType and info.mapType >= 3 then
        local okA, cA, a = pcall(C_Map.GetWorldPosFromMapPos, id, CreateVector2D(0, 0))
        local okB, cB, b = pcall(C_Map.GetWorldPosFromMapPos, id, CreateVector2D(1, 1))
        if okA and okB and a and b and cA == cB then
          local ax, ay = a:GetXY()
          local bx, by = b:GetXY()
          out[id] = { c = cA, x0 = ax, y0 = ay, x1 = bx, y1 = by, name = info.name, type = info.mapType, parent = info.parentMapID }
          n = n + 1
        end
      end
    end
    SwiftLevelerDB.mapBounds = out
    print(("|cff33ccffSwift Leveler|r: saved %d maps. They are written to the SavedVariables file when you /reload or log out."):format(n))
  elseif cmd == "grind" then
    if NS.Growth then NS.Growth.GoGrind() end
  elseif cmd == "mapdump" then
    local maps, taxis = NS.Tools.MapDump()
    msg(("Saved %d maps and %d flight points. Type /reload to write them to disk."):format(maps, taxis))
  elseif cmd == "perf" then
    if NS.Growth then NS.Growth.Perf() end
  elseif cmd == "setup-guide" or cmd == "quicksetup" then
    if NS.Growth then NS.Growth.ShowSetup() end
  elseif cmd == "undo" then
    Core.UndoSkip()
  elseif cmd == "welcome" then
    if NS.Assist then NS.Assist.ShowWelcome() end
  elseif cmd == "debug" then
    msg(P.DebugInfo())
    local parts = {}
    for _, n in ipairs({ "GetNumTalentTabs", "GetTalentInfo", "GetTalentTabInfo", "GetUnspentTalentPoints", "UnitCharacterPoints",
      "GetSpecialization", "LearnTalent", "GetNumTalents", "GetActiveTalentGroup" }) do
      parts[#parts + 1] = n .. "=" .. (type(_G[n]) == "function" and "y" or "n")
    end
    for _, n in ipairs({ "C_ClassTalents", "C_Traits", "C_SpecializationInfo", "C_Talent", "C_TalentFrame" }) do
      parts[#parts + 1] = n .. "=" .. (type(_G[n]) == "table" and "y" or "n")
    end
    msg("talent api: " .. table.concat(parts, " "))
    if NS.More and NS.More.DebugTalents then
      local ok, t = pcall(NS.More.DebugTalents)
      msg(tostring(t))
    end
    if GetNumTalentTabs then
      local ok, tabs = pcall(GetNumTalentTabs)
      local ok2, a1, a2, a3, a4, a5, a6, a7, a8 = pcall(GetTalentInfo, 1, 1)
      msg(("tabs %s; talent(1,1): %s %s %s %s %s %s %s %s; talents in tab1 %s"):format(tostring(tabs), tostring(a1), tostring(a2), tostring(a3),
        tostring(a4), tostring(a5), tostring(a6), tostring(a7), tostring(a8), tostring(GetNumTalents and select(2, pcall(GetNumTalents, 1)))))
      if type(a1) == "table" then
        local keys = {}
        for k, v in pairs(a1) do keys[#keys + 1] = k .. "=" .. tostring(v) end
        msg("talent table: " .. table.concat(keys, ", "))
      end
    end
    local b = _G.SwiftLevelerMinimapButton
    local mx, my = Minimap:GetCenter()
    local bx, by
    if b then bx, by = b:GetCenter() end
    msg(("minimap button: %s, shown %s, at %s,%s; minimap at %s,%s size %s, shape %s"):format(
      b and "made" or "missing", tostring(b and b:IsVisible()), tostring(bx and floor(bx)), tostring(by and floor(by)),
      tostring(mx and floor(mx)), tostring(my and floor(my)), tostring(floor(Minimap:GetWidth() or 0)),
      tostring(GetMinimapShape and GetMinimapShape())))
  elseif cmd == "dungeons" or cmd == "d" then
    NS.Hub.Toggle("dungeons")
  elseif cmd == "dungeon" or cmd == "brief" then
    -- inside a dungeon: the quest briefing; outside: the dungeons list
    if IsInInstance() and NS.DungeonBrief then NS.DungeonBrief.Toggle() else NS.Hub.Toggle("dungeons") end
  elseif cmd == "unskip" then
    wipe(SwiftLevelerCharDB.ignored)
    if SwiftLevelerCharDB.notOffered then wipe(SwiftLevelerCharDB.notOffered) end
    msg("All skipped quests are back.")
    Core.Replan(true)
  elseif cmd == "auto" then
    local v = onOff(arg, not db.autoAccept)
    db.autoAccept, db.autoTurnIn = v, v
    msg("Auto accept and turn in: " .. (v and "on" or "off"))
  elseif cmd == "elite" then
    db.skipElite = onOff(arg, not db.skipElite)
    msg("Skip elite quests: " .. (db.skipElite and "on" or "off"))
    Core.Replan(true)
  elseif cmd == "all" then
    db.worthyOnly = false
    msg("Showing every quest, including low-XP ones. |cffffd100/sl worthy|r to go back.")
    Core.Replan(true)
  elseif cmd == "worthy" then
    db.worthyOnly = true
    local pct = tonumber(arg)
    if pct and pct >= 0 and pct <= 50 then db.minXPPct = pct end
    msg(("Only worthy quests: at least %d%% of a level in XP, and not slow for the XP."):format(db.minXPPct))
    Core.Replan(true)
  elseif cmd == "markers" then
    db.markers = onOff(arg, not db.markers)
    NS.Markers.RefreshAll()
    msg("Enemy markers: " .. (db.markers and "on" or "off"))
  elseif cmd == "markersize" then
    local s = tonumber(arg)
    if s and s >= 0.5 and s <= 3 then db.markerScale = s NS.Markers.RefreshAll() end
  elseif cmd == "far" then
    db.far = onOff(arg, not db.far)
    NS.Markers.ApplyFar()
    msg(db.far and "Enemy name plates now show from farther away." or "Name plate distance set back to how it was.")
  elseif cmd == "map" then
    db.mapPins = onOff(arg, not db.mapPins)
    db.mapDots = db.mapPins
    NS.Markers.RefreshMap()
    msg("Map and minimap markers: " .. (db.mapPins and "on" or "off"))
  elseif cmd == "arrow" then
    db.showArrow = onOff(arg, not db.showArrow)
    if db.showArrow and db.guide == "line" then db.guide = "both" end
    NS.UI.ApplyVisibility()
  elseif cmd == "guide" or cmd == "line" then
    if cmd == "line" then arg = "line" end
    if arg == "line" or arg == "arrow" or arg == "both" then
      db.guide = arg
      if arg ~= "line" then db.showArrow = true end
      NS.UI.ApplyVisibility()
      msg(({ line = "Showing the line on the ground.", arrow = "Showing the arrow.", both = "Showing the ground line and the arrow." })[arg])
    else
      msg("Type /sl guide line, /sl guide arrow or /sl guide both.")
    end
  elseif cmd == "pin" then
    db.blizzardPin = onOff(arg, not db.blizzardPin)
    NS.UI.SetWaypoint(Core.current)
    msg("Map pin: " .. (db.blizzardPin and "on" or "off"))
  elseif cmd == "lock" or cmd == "unlock" then
    db.locked = cmd == "lock"
    msg(db.locked and "Windows locked." or "Windows unlocked. Drag them where you want.")
  elseif cmd == "pause" or cmd == "resume" then
    Core.TogglePause(cmd == "pause" and true or (cmd == "resume" and false or nil))
  elseif cmd == "cleanup" or cmd == "drop" then
    if NS.Plus and NS.Plus.CheckDrops then NS.Plus.CheckDrops(true) end
  elseif cmd == "check" or cmd == "setup" then
    if NS.Compat then NS.Compat.Run(true) end
  elseif cmd == "why" then
    local G = NS.GroundLine
    if G and G.reason then
      msg("Ground line is off because " .. G.reason .. ".")
    elseif G then
      msg("The ground line is on. It starts at your feet and runs toward the next stop. Can't see it? Zoom the camera out a little; if it sits too high or low, use /sl calibrate.")
      if G.CalReport then msg(G.CalReport()) end
    end
    if db.guide == "line" then msg("Tip: /sl guide both shows the arrow at the top of the screen too.") end
  elseif cmd == "calibrate" or cmd == "calibrateline" then
    if NS.GroundLine then NS.GroundLine.OpenCalibrate() end
  elseif cmd == "linecheck" then
    local on = NS.GroundLine and NS.GroundLine.ToggleCheck()
    msg(on and "Accuracy check on: the game's own waypoint marker shows, with a cyan ring where the line thinks it is and the gap in pixels. Type /sl linecheck again to stop."
      or "Accuracy check off.")
    if on and NS.GroundLine.CalReport then msg(NS.GroundLine.CalReport()) end
  elseif cmd == "tilt" then
    local t = tonumber(arg)
    if t and t >= -15 and t <= 25 then
      db.lineTilt = t
      msg(("Ground line tilt: %d (0 is normal; higher numbers move the line up the screen)."):format(t))
    else
      msg("Type /sl tilt and a number from -15 to 25. 0 is normal; higher moves the line up the screen.")
    end
  elseif cmd == "scale" then
    local s = tonumber(arg)
    if s and s >= 0.5 and s <= 2 then db.scale = s db.scaleSet = true NS.UI.ApplyScale()
    elseif arg == "auto" then db.scale = 1 db.scaleSet = nil NS.UI.ApplyScale() msg("Window size follows your screen again.") end
  elseif cmd == "reset" then
    db.framePos, db.arrowPos = nil, nil
    NS.UI.ResetPositions()
  else
    help()
  end
end
