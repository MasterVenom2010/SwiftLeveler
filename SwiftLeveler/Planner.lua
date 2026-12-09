-- Swift Leveler: route planner.
-- Reads quest, NPC, object and item data from the QuestieDB addon at runtime and picks the
-- next step by estimated XP per second of travel and work.

local _, NS = ...
local P = {}
NS.Planner = P

local floor, sqrt, min, max = math.floor, math.sqrt, math.min, math.max
local pairs, ipairs, type, pcall = pairs, ipairs, type, pcall

local LQ, QDB, NDB, ODB, IDB
local area2map = {}
local xpdb = {}

---------------------------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------------------------

-- Holiday, world event, raid-attunement and other special quest categories.
local SKIP_SORT = {
  [-1] = true, [-22] = true, [-284] = true, [-344] = true, [-364] = true, [-365] = true,
  [-366] = true, [-367] = true, [-368] = true, [-369] = true, [-370] = true, [-374] = true,
  [-375] = true, [-376] = true, [-641] = true, [-666] = true, [-1001] = true, [-1002] = true,
  [-1003] = true, [-1005] = true,
}

local function hasBit(mask, bitIndex)
  return floor(mask / 2 ^ bitIndex) % 2 == 1
end

-- QuestieDB may answer 0 or an empty table for a field that isn't set; treat those as unset.
local function isBlank(v)
  if v == nil or v == 0 or v == false or v == "" then return true end
  if type(v) == "table" then
    for _, x in pairs(v) do
      if not isBlank(x) then return false end
    end
    return true
  end
  return false
end

local function get(entity, id, key)
  if not entity or not id then return nil end
  local ok, v = pcall(entity.Get, id, key)
  if ok and not isBlank(v) then
    if key == "name" and NS.Plus and NS.Plus.LocName then return NS.Plus.LocName(entity, id, v) end
    return v
  end
  return nil
end
P.get = get

local function loadMapTable(src)
  if type(src) == "table" then return src end
  if type(src) ~= "string" then return nil end
  local fn = loadstring(src)
  if not fn then return nil end
  local ok, t = pcall(fn)
  if ok and type(t) == "table" then return t end
  return nil
end

---------------------------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------------------------

function P.Init()
  LQ = _G.LibQuestieDB
  if not LQ then return false, "Swift Leveler needs the QuestieDB addon. Install QuestieDB (CurseForge app, search \"QuestieDB\"), tick it in the AddOns list at character select, then restart the game." end
  if LQ.RequireContract then
    local ok, msg = LQ.RequireContract(5)
    if not ok then return false, msg end
  end
  QDB, NDB, ODB, IDB = LQ.Quest, LQ.Npc, LQ.Object, LQ.Item
  if not QDB or not NDB then return false, "QuestieDB has no quest data loaded." end

  local zone = LQ.Support and LQ.Support.Get and LQ.Support.Get("ZoneDB")
  if zone and zone.private then
    local base = loadMapTable(zone.private.areaIdToUiMapId) or {}
    local over = loadMapTable(zone.private.areaIdToUiMapIdOverride) or {}
    for k, v in pairs(base) do area2map[k] = v end
    for k, v in pairs(over) do area2map[k] = v end
    if type(zone.private.dungeons) == "table" then P.rawDungeons = zone.private.dungeons end
  end
  local xp = LQ.Support and LQ.Support.Get and LQ.Support.Get("QuestXP")
  if xp and xp.db then xpdb = xp.db end
  return true
end

---------------------------------------------------------------------------------------------
-- Positions. A "point" is {c = continentID, x = worldX, y = worldY, m = uiMapID, mx, my}.
---------------------------------------------------------------------------------------------

local pointCache = {}

local function makePoint(uiMap, x, y)
  if not uiMap or uiMap == 0 or not x or not y then return nil end
  local key = uiMap * 1e8 + floor(x * 100) * 1e4 + floor(y * 100)
  local cached = pointCache[key]
  if cached ~= nil then return cached or nil end
  local pt = false
  local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, uiMap, CreateVector2D(x / 100, y / 100))
  if ok and cont and world then
    pt = { c = cont, x = world.x, y = world.y, m = uiMap, mx = x / 100, my = y / 100 }
  end
  pointCache[key] = pt
  return pt or nil
end

-- spawns: {[areaId] = {{x, y, phase?}, ...}}
local function spawnPoints(spawns, out, label)
  if type(spawns) ~= "table" then return end
  for area, list in pairs(spawns) do
    local uiMap = area2map[area]
    if uiMap and uiMap ~= 0 and type(list) == "table" then
      for _, s in pairs(list) do
        if type(s) == "table" and s[1] and s[2] and s[1] >= 0 then
          local pt = makePoint(uiMap, s[1], s[2])
          if pt then out[#out + 1] = { pt = pt, label = label } end
        end
      end
    end
  end
end

local entityPointCache = {}

local function npcPoints(id)
  local key = "n" .. id
  if entityPointCache[key] then return entityPointCache[key] end
  local out = {}
  local name = get(NDB, id, "name")
  spawnPoints(get(NDB, id, "spawns"), out, name)
  -- remember whose spawn each point is, so its height can be looked up (Paths.GoalZ)
  for i, e in ipairs(out) do local q = e.pt out[i] = { pt = { c = q.c, x = q.x, y = q.y, m = q.m, mx = q.mx, my = q.my, hk = "n", hid = id }, label = e.label } end
  if #out == 0 then
    -- Walking NPCs may only have a path; use its points.
    local wps = get(NDB, id, "waypoints")
    if type(wps) == "table" then
      for area, paths in pairs(wps) do
        for _, path in pairs(paths) do
          spawnPoints({ [area] = path }, out, name)
        end
      end
    end
  end
  entityPointCache[key] = out
  return out
end

local function objectPoints(id)
  local key = "o" .. id
  if entityPointCache[key] then return entityPointCache[key] end
  local out = {}
  spawnPoints(get(ODB, id, "spawns"), out, get(ODB, id, "name"))
  for i, e in ipairs(out) do local q = e.pt out[i] = { pt = { c = q.c, x = q.x, y = q.y, m = q.m, mx = q.mx, my = q.my, hk = "o", hid = id }, label = e.label } end
  entityPointCache[key] = out
  return out
end

local function itemPoints(id)
  local key = "i" .. id
  if entityPointCache[key] then return entityPointCache[key] end
  local out = {}
  local drops = get(IDB, id, "npcDrops")
  if type(drops) == "table" then
    for _, npc in pairs(drops) do
      for _, p in ipairs(npcPoints(npc)) do out[#out + 1] = p end
    end
  end
  drops = get(IDB, id, "objectDrops")
  if type(drops) == "table" then
    for _, obj in pairs(drops) do
      for _, p in ipairs(objectPoints(obj)) do out[#out + 1] = p end
    end
  end
  entityPointCache[key] = out
  return out
end

local function dist(a, b)
  if not a or not b or a.c ~= b.c then return nil end
  local dx, dy = a.x - b.x, a.y - b.y
  return sqrt(dx * dx + dy * dy)
end
P.dist = dist

local function nearest(points, from)
  local best, bestD
  for i = 1, #points do
    local d = dist(points[i].pt, from)
    if d and (not bestD or d < bestD) then best, bestD = points[i], d end
  end
  return best, bestD
end

-- Where to go for a quest's objectives: the middle of a group of spawns near you, not the
-- single nearest spawn (which changes with every step you take and makes the map pin hop).
-- The chosen area is kept for the quest until a clearly closer group shows up.
local AREA_R = 90        -- yards: spawns this close together count as one area
local areaMemo = {}
P.areaMemo = areaMemo

local function areaTarget(key, points, from)
  local cand = {}
  for i = 1, #points do
    local d = dist(points[i].pt, from)
    if d then cand[#cand + 1] = { p = points[i], d = d } end
  end
  if #cand == 0 then return nil end
  -- Cheap check first: no group can be much closer than the nearest spawn, so while the
  -- area you're heading to is about that close, keep it without regrouping.
  local old = areaMemo[key]
  if old then
    local minD = math.huge
    for i = 1, #cand do if cand[i].d < minD then minD = cand[i].d end end
    local oldD = dist(old.target.pt, from)
    if oldD and oldD <= minD + 60 then return old.target, oldD end
  end
  table.sort(cand, function(a, b) return a.d < b.d end)
  local n, m = math.min(#cand, 40), math.min(#cand, 160)
  local bestI, bestScore
  for i = 1, n do
    local members = 0
    for j = 1, m do
      local dd = dist(cand[j].p.pt, cand[i].p.pt)
      if dd and dd <= AREA_R then members = members + 1 end
    end
    -- closer is better; a busy spot is worth some extra walking
    local score = cand[i].d - 35 * math.min(members, 10)
    if not bestScore or score < bestScore then bestI, bestScore = i, score end
  end
  -- the middle of that group: the spawn closest to the group's centre
  local seed = cand[bestI].p.pt
  local group, cx, cy = {}, 0, 0
  for j = 1, m do
    local q = cand[j].p
    local dd = dist(q.pt, seed)
    if dd and dd <= AREA_R then group[#group + 1] = q cx = cx + q.pt.x cy = cy + q.pt.y end
  end
  cx, cy = cx / #group, cy / #group
  local mid, midD
  for _, q in ipairs(group) do
    local d2 = (q.pt.x - cx) ^ 2 + (q.pt.y - cy) ^ 2
    if not midD or d2 < midD then mid, midD = q, d2 end
  end
  local r = 0
  for _, q in ipairs(group) do r = math.max(r, dist(q.pt, mid.pt) or 0) end
  local newD = dist(mid.pt, from) or 0
  if old then
    local oldD = dist(old.target.pt, from)
    -- keep the area you're heading to unless another is much closer
    if oldD and oldD <= newD + 150 then return old.target, oldD end
  end
  local target = { pt = mid.pt, label = mid.label, areaR = math.min(120, r), area = #group }
  areaMemo[key] = { target = target }
  return target, newD
end
P.AreaTarget = areaTarget

---------------------------------------------------------------------------------------------
-- Quest index: every quest the character's race and class can take.
---------------------------------------------------------------------------------------------
-- Your quest log, matched by name as well as by ID. Some quests exist under more than one ID
-- (WoW Forever adds its own copies): the one in your log can have a different ID from the one
-- the guide or the quest data knows. Matching by name too means a quest you already have is
-- never offered again, and the guide takes you straight to it.
---------------------------------------------------------------------------------------------

P.byName = nil     -- normalised quest name -> { ids } (quests of your race and class)

function P.NormName(n)
  if type(n) ~= "string" or n == "" then return nil end
  n = n:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  n = n:gsub("[%s%p]+", " "):gsub("^ +", ""):gsub(" +$", "")
  return n ~= "" and n or nil
end

-- The log entry for quest `id`, by ID or by the same name under another ID; and the ID it has
-- in your log.
function P.LogEntry(st, id)
  if not st or not st.log or not id then return nil end
  local e = st.log[id]
  if e then return e, id end
  local other = st.logAlias and st.logAlias[id]
  if other and st.log[other] then return st.log[other], other end
  return nil
end
function P.InLog(st, id) return P.LogEntry(st, id) ~= nil end

-- Two IDs of one name that are steps of a chain (part 1 and part 2 named alike) are not the
-- same quest.
local function listHas(v, id)
  if v == id then return true end
  if type(v) == "table" then for _, x in pairs(v) do if x == id then return true end end end
  return false
end
function P.Chained(a, b)
  local function link(x, y)
    return get(QDB, x, "nextQuestInChain") == y or listHas(get(QDB, y, "preQuestSingle"), x)
      or listHas(get(QDB, y, "preQuestGroup"), x) or get(QDB, y, "parentQuest") == x
  end
  return link(a, b) or link(b, a)
end

-- After reading the log: st.logAlias[dataId] = logId for every quest of the same name under
-- another ID, and entry.dataId for log quests the quest data doesn't know by their own ID.
function P.LinkLog(st)
  st.logAlias = st.logAlias or {}
  wipe(st.logAlias)
  if not st.log or not P.byName then return end
  for logId, entry in pairs(st.log) do
    entry.dataId = nil
    -- Only for a log quest the quest data doesn't know by its own ID (the server's own copy).
    -- Many names are shared by different quests of one chain (Elixir of Agony has five), and
    -- those the data knows by ID exactly.
    local known = get(QDB, logId, "name") ~= nil
    local nm = (not known) and P.NormName(entry.title)
    local ids = nm and P.byName[nm]
    if ids then
      for _, did in ipairs(ids) do
        if did ~= logId and not P.Chained(logId, did) then
          if not st.log[did] then st.logAlias[did] = logId end
          if not entry.dataId then entry.dataId = did end
        end
      end
    end
  end
end

---------------------------------------------------------------------------------------------
P.index = nil      -- array of {id, lvl, req}
P.indexing = false

function P.BuildIndex(raceID, classID, onDone)
  if P.indexing then return end
  P.indexing = true
  local ids = QDB.GetAllIds()
  local list, i = {}, 1
  local byName = {}
  local co = coroutine.create(function()
    while i <= #ids do
      local id = ids[i]
      local races = get(QDB, id, "requiredRaces") or 0
      local classes = get(QDB, id, "requiredClasses") or 0
      local flags = get(QDB, id, "specialFlags") or 0
      if (races == 0 or hasBit(races, raceID - 1))
        and (classes == 0 or hasBit(classes, classID - 1))
        and not hasBit(flags, 0) -- repeatable
        and not get(QDB, id, "requiredSkill")
        and not get(QDB, id, "requiredMinRep")
        and not get(QDB, id, "requiredSpecialization")
        and not get(QDB, id, "requiredRanks")
        and not SKIP_SORT[get(QDB, id, "zoneOrSort") or 0] then
        local nm = P.NormName(get(QDB, id, "name"))
        if nm then
          local b = byName[nm]
          if not b then b = {} byName[nm] = b end
          b[#b + 1] = id
        end
        list[#list + 1] = {
          id = id,
          lvl = get(QDB, id, "questLevel") or 1,
          zone = get(QDB, id, "zoneOrSort") or 0,
          req = get(QDB, id, "requiredLevel") or 1,
        }
      end
      i = i + 1
      if i % 150 == 0 then coroutine.yield() end
    end
  end)
  local driver = CreateFrame("Frame")
  driver:SetScript("OnUpdate", function(self)
    local ok, err = coroutine.resume(co)
    if not ok then
      self:SetScript("OnUpdate", nil)
      P.indexing = false
      geterrorhandler()(err)
      return
    end
    if coroutine.status(co) == "dead" then
      self:SetScript("OnUpdate", nil)
      P.index = list
      P.byName = byName
      P.indexing = false
      if onDone then onDone(#list) end
    end
  end)
end

---------------------------------------------------------------------------------------------
-- XP
---------------------------------------------------------------------------------------------

function P.QuestXP(id, playerLevel)
  local row = xpdb[id]
  local qLevel, xp
  if type(row) == "table" then qLevel, xp = row[1], row[2] end
  qLevel = qLevel or get(QDB, id, "questLevel") or playerLevel
  if not xp then
    -- No recorded value: rough estimate from quest level.
    xp = 40 + qLevel * qLevel * 6
  end
  local diff = playerLevel - qLevel
  if diff >= 10 then xp = xp * 0.1
  elseif diff >= 6 then xp = xp * (1 - 0.2 * (diff - 5)) end
  return floor(xp / 5 + 0.5) * 5
end

---------------------------------------------------------------------------------------------
-- Availability
---------------------------------------------------------------------------------------------

-- state = {
--   level, faction ("H"/"A"), done = {[id]=true}, log = {[id] = logEntry}, ignored = {[id]=true},
--   pos = point, trivialRange, logFull, skipElite
-- }

local function anyIn(list, set)
  if type(list) ~= "table" then return false end
  for _, q in pairs(list) do if set[q] then return true end end
  return false
end

local function allIn(list, set)
  if type(list) ~= "table" then return true end
  for _, q in pairs(list) do if not set[q] then return false end end
  return true
end

local eliteCache = {}
local function hasEliteObjective(id)
  if eliteCache[id] ~= nil then return eliteCache[id] end
  local result = false
  local obj = get(QDB, id, "objectives")
  local creatures = type(obj) == "table" and obj[1]
  if type(creatures) == "table" then
    for _, c in pairs(creatures) do
      local rank = type(c) == "table" and get(NDB, c[1], "rank")
      if rank and rank > 0 then result = true break end
    end
  end
  eliteCache[id] = result
  return result
end

-- Areas inside dungeons: quests there need a group, so the solo route leaves them out.
local dungeonZone
function P.IsDungeonZone(zone)
  if not dungeonZone then
    local source = NS.DungeonData or P.rawDungeons
    if not source then return false end
    dungeonZone = {}
    for did, d in pairs(source) do
      if type(d) == "table" then
        dungeonZone[did] = true
        if type(d[2]) == "table" then for _, a in pairs(d[2]) do dungeonZone[a] = true end end
      end
    end
  end
  return dungeonZone[zone] == true
end

-- What a quest's objectives make you fight: the highest level, and whether any is elite.
local dangerCache = {}
function P.ObjectiveDanger(id)
  if dangerCache[id] then return dangerCache[id][1], dangerCache[id][2] end
  local maxLvl, elite = 0, false
  local obj = get(QDB, id, "objectives")
  local creatures = type(obj) == "table" and obj[1]
  if type(creatures) == "table" then
    for _, c in pairs(creatures) do
      local nid = type(c) == "table" and c[1]
      if nid then
        local lv = get(NDB, nid, "maxLevel") or get(NDB, nid, "minLevel") or 0
        if lv > maxLvl then maxLvl = lv end
        local rank = get(NDB, nid, "rank")
        if rank and rank > 0 then elite = true end
      end
    end
  end
  dangerCache[id] = { maxLvl, elite }
  return maxLvl, elite
end

function P.IsAvailable(entry, st, relaxed)
  local id = entry.id
  if st.done[id] or st.log[id] or st.ignored[id] then return false end
  if st.logAlias and st.logAlias[id] then return false end   -- same quest, other ID, in your log
  -- The giver didn't offer it when you were there: wait until you level up.
  if st.notOffered and st.notOffered[id] and st.notOffered[id] >= (st.level or 0) then return false end
  if not relaxed then
    if entry.req > st.level then return false end
    if entry.lvl < st.level - st.trivialRange then return false end
    if entry.lvl > st.level + (st.maxAbove or 3) then return false end
  end
  local maxLevel = get(QDB, id, "requiredMaxLevel")
  if maxLevel and maxLevel > 0 and st.level > maxLevel then return false end
  if not allIn(get(QDB, id, "preQuestGroup"), st.done) then return false end
  local single = get(QDB, id, "preQuestSingle")
  if type(single) == "table" and next(single) and not anyIn(single, st.done) then return false end
  local excl = get(QDB, id, "exclusiveTo")
  if anyIn(excl, st.done) or anyIn(excl, st.log) then return false end
  local nextQ = get(QDB, id, "nextQuestInChain")
  if nextQ and nextQ ~= 0 and (st.done[nextQ] or st.log[nextQ]) then return false end
  local bc = get(QDB, id, "breadcrumbForQuestId")
  if bc and bc ~= 0 and (st.done[bc] or st.log[bc]) then return false end
  local parent = get(QDB, id, "parentQuest")
  if parent and parent ~= 0 and not st.log[parent] then return false end
  local untilDone = get(QDB, id, "availableUntilCompleted")
  if untilDone and untilDone ~= 0 and st.done[untilDone] then return false end
  local startWith = get(QDB, id, "availableStartingWith")
  if startWith and startWith ~= 0 and not (st.done[startWith] or st.log[startWith]) then return false end
  local spell = get(QDB, id, "requiredSpell")
  if spell and spell ~= 0 then return false end
  if not relaxed and st.skipElite and hasEliteObjective(id) then return false end
  if not relaxed and st.skipDungeonQuests and entry.zone and P.IsDungeonZone(entry.zone) then return false end
  return true
end

---------------------------------------------------------------------------------------------
-- Locations
---------------------------------------------------------------------------------------------

local function starterPoints(id, faction)
  local sb = get(QDB, id, "startedBy")
  local out = {}
  if type(sb) ~= "table" then return out end
  if type(sb[1]) == "table" then
    for _, npc in pairs(sb[1]) do
      local f = get(NDB, npc, "friendlyToFaction")
      -- faction nil: any giver (Lookup's fallback when none of yours is known).
      if not faction or (f and f:find(faction, 1, true)) then
        for _, p in ipairs(npcPoints(npc)) do out[#out + 1] = p end
      end
    end
  end
  if type(sb[2]) == "table" then
    for _, obj in pairs(sb[2]) do
      for _, p in ipairs(objectPoints(obj)) do out[#out + 1] = p end
    end
  end
  return out
end

local function finisherPoints(id)
  local fb = get(QDB, id, "finishedBy")
  local out = {}
  if type(fb) ~= "table" then return out end
  if type(fb[1]) == "table" then
    for _, npc in pairs(fb[1]) do
      for _, p in ipairs(npcPoints(npc)) do out[#out + 1] = p end
    end
  end
  if type(fb[2]) == "table" then
    for _, obj in pairs(fb[2]) do
      for _, p in ipairs(objectPoints(obj)) do out[#out + 1] = p end
    end
  end
  return out
end
P.finisherPoints = finisherPoints

local function textMatches(name, texts)
  if not name or not texts then return false end
  local lname = name:lower()
  for _, t in ipairs(texts) do
    if t:lower():find(lname, 1, true) then return true end
  end
  return false
end

-- Places to work on a quest's objectives. If `openTexts` is given (the unfinished objective
-- lines from the quest log), only sources whose names appear in them are used.
local function objectivePoints(id, openTexts)
  local all, matched = {}, {}
  local function add(points, name)
    local m = openTexts and textMatches(name, openTexts)
    for _, p in ipairs(points) do
      all[#all + 1] = p
      if m then matched[#matched + 1] = p end
    end
  end
  local obj = get(QDB, id, "objectives")
  if type(obj) == "table" then
    if type(obj[1]) == "table" then
      for _, c in pairs(obj[1]) do
        if type(c) == "table" and c[1] then add(npcPoints(c[1]), get(NDB, c[1], "name")) end
      end
    end
    if type(obj[2]) == "table" then
      for _, o in pairs(obj[2]) do
        if type(o) == "table" and o[1] then add(objectPoints(o[1]), (o[2]) or get(ODB, o[1], "name")) end
      end
    end
    if type(obj[3]) == "table" then
      for _, it in pairs(obj[3]) do
        if type(it) == "table" and it[1] then add(itemPoints(it[1]), get(IDB, it[1], "name")) end
      end
    end
    if type(obj[5]) == "table" then
      for _, kc in pairs(obj[5]) do
        if type(kc) == "table" and type(kc[1]) == "table" then
          local label = kc[3] or (kc[2] and get(NDB, kc[2], "name"))
          for _, npc in pairs(kc[1]) do add(npcPoints(npc), label) end
        end
      end
    end
  end
  local te = get(QDB, id, "triggerEnd")
  if type(te) == "table" and type(te[2]) == "table" then
    local pts = {}
    spawnPoints(te[2], pts, te[1])
    add(pts, te[1])
  end
  local extra = get(QDB, id, "extraObjectives")
  if type(extra) == "table" then
    for _, e in pairs(extra) do
      if type(e) == "table" and type(e[1]) == "table" then
        local pts = {}
        spawnPoints(e[1], pts, e[3])
        add(pts, e[3])
      end
    end
  end
  if #matched > 0 then return matched end
  -- Nothing in the quest data: the spots where you (on any character) made progress on it.
  if #all == 0 and P.LearnedPoints then
    local ok, learned = pcall(P.LearnedPoints, id, openTexts)
    if ok and learned and #learned > 0 then return learned end
  end
  return all
end
P.objectivePoints = objectivePoints
P.areaTarget = areaTarget

---------------------------------------------------------------------------------------------
-- Planning
---------------------------------------------------------------------------------------------

local RUN = 7 -- yards per second on foot

local giverWorkCache = {}

-- Rough seconds to finish a quest once you have it, starting from its giver.
local function workFromGiver(id, giverPt)
  local cacheKey = id .. ":" .. floor(giverPt.x) .. ":" .. floor(giverPt.y)
  if giverWorkCache[cacheKey] then return giverWorkCache[cacheKey] end
  local pts = objectivePoints(id, nil)
  local work
  if #pts == 0 then
    work = 20 -- talk-to or deliver quest
    local fin = finisherPoints(id)
    local _, d = nearest(fin, giverPt)
    if d then work = work + d / RUN else work = 600 end
  else
    local _, d = nearest(pts, giverPt)
    if not d then
      work = nil -- objectives are somewhere we can't reach (another continent or a dungeon)
    else
      local nObj = 0
      local obj = get(QDB, id, "objectives")
      if type(obj) == "table" then
        for _, g in pairs(obj) do if type(g) == "table" then for _ in pairs(g) do nObj = nObj + 1 end end end
      end
      work = 150 + 2 * d / RUN + 60 * max(0, nObj - 1)
    end
  end
  giverWorkCache[cacheKey] = work or false
  return work
end

-- Returns a sorted array of candidate steps (best first).
-- Highest level of the enemies a quest has you fight (from its objectives).
local dangerCache = {}
local function dangerLevel(id)
  if dangerCache[id] ~= nil then return dangerCache[id] or nil end
  local top = 0
  local function check(npc)
    local lv = get(NDB, npc, "maxLevel") or get(NDB, npc, "minLevel")
    local rank = get(NDB, npc, "rank")
    if lv and lv < 100 and not (rank and rank >= 1 and rank ~= 4) then
      if lv > top then top = lv end
    end
  end
  local obj = get(QDB, id, "objectives")
  if type(obj) == "table" then
    if type(obj[1]) == "table" then
      for _, c in pairs(obj[1]) do if type(c) == "table" and c[1] then check(c[1]) end end
    end
    if type(obj[5]) == "table" then
      for _, kc in pairs(obj[5]) do
        if type(kc) == "table" and type(kc[1]) == "table" then
          for _, npc in pairs(kc[1]) do check(npc) end
        end
      end
    end
    if type(obj[3]) == "table" then
      for _, it in pairs(obj[3]) do
        local drops = type(it) == "table" and it[1] and get(IDB, it[1], "npcDrops")
        if type(drops) == "table" then
          local n = 0
          for _, npc in pairs(drops) do
            n = n + 1
            if n > 8 then break end
            check(npc)
          end
        end
      end
    end
  end
  dangerCache[id] = top > 0 and top or false
  return top > 0 and top or nil
end
P.DangerLevel = dangerLevel

function P.Plan(st)
  local steps = {}
  st.heldHigh = nil
  local pos = st.pos
  if not pos then return steps end
  local speed = st.speed or RUN
  local function travel(pt, d)
    if st.travelTime then
      local t = st.travelTime(pt)
      if t and t < math.huge then return t end
    end
    return (d or 0) / speed
  end
  local function markDanger(s)
    if st.avoidDanger == false or not s.id then return false end
    local lv = dangerLevel(s.id)
    if lv and lv >= st.level + 3 then
      s.danger = lv
      return lv >= st.level + 5
    end
    return false
  end

  -- Turn-ins and objectives for quests already in the log.
  for id, entry in pairs(st.log) do
    if not st.ignored[id] then
      local did = entry.dataId or id     -- the quest data's ID for it (same quest, other ID)
      local xp = P.QuestXP(did, st.level)
      local name = entry.title or get(QDB, did, "name") or ("Quest " .. id)
      if entry.complete then
        local best, d = nearest(finisherPoints(did), pos)
        if best then
          steps[#steps + 1] = {
            kind = "turnin", id = id, name = name, xp = xp, target = best, dist = d,
            cost = travel(best.pt, d) + 10,
          }
        end
      elseif not entry.failed then
        local okKey, openKey = pcall(function() return id .. ":" .. ((type(entry.open) == "table" and table.concat(entry.open, "|")) or "") end)
        if not okKey then openKey = tostring(id) end
        local best, d = areaTarget(openKey, objectivePoints(did, entry.open), pos)
        if best then
          local remaining = max(1, entry.remaining or 1)
          local work = min(600, max(40, remaining * 25))
          -- Measured on this account: how long the quest really takes.
          local measured = NS.Tools and NS.Tools.QuestTime(id)
          if measured then work = min(900, max(30, (work + measured * 0.7) / 2)) end
          -- Kill XP on top of the quest XP. Rested XP doubles kill XP (not quest XP)
          -- until it runs out, so kill quests are worth more while you're rested.
          local killXP = (entry.kills or 0) * (st.level * 5 + 45)
          if killXP > 0 and (st.rested or 0) > 0 then killXP = killXP + min(killXP, st.rested) end
          local s = {
            kind = "do", id = id, name = name, xp = xp, target = best, dist = d, work = work, killXP = killXP,
            cost = travel(best.pt, d) + work, open = entry.open,
          }
          markDanger(s)
          -- Too high for now: a quest in your log more than your "above your level" setting
          -- over you (2 by default), or whose enemies are 4 or more levels over you, waits until
          -- you've levelled up to it. (A level 29 quest with level 30 mobs at level 25 wasn't
          -- held back before: only quests to pick up were.)
          local qLevel = get(QDB, did, "questLevel")
          local above = st.maxAbove or 2
          if (qLevel and qLevel > st.level + above) or (s.danger and s.danger >= st.level + 4) then
            st.heldHigh = st.heldHigh or {}
            st.heldHigh[#st.heldHigh + 1] = { id = id, name = name, level = qLevel, danger = s.danger }
          else
            steps[#steps + 1] = s
          end
        end
      end
    end
  end

  -- New quests to pick up. Quests further away are grouped by zone, to suggest where to go next.
  local zones = {}
  if not st.logFull and P.index then
    local range = st.pickupRange or 3000
    for _, e in ipairs(P.index) do
      if P.IsAvailable(e, st) then
        local best, d = nearest(starterPoints(e.id, st.faction), pos)
        if best then
          local xp = P.QuestXP(e.id, st.level)
          local s = {
            kind = "pickup", id = e.id, name = get(QDB, e.id, "name") or ("Quest " .. e.id),
            level = e.lvl, xp = xp, target = best, dist = d, chain = P.ChainXP(e.id, st.level),
          }
          if not markDanger(s) then
            if d < range then
              local work = workFromGiver(e.id, best.pt)
              if work then
                -- Picking up is quick; most of the value comes later, so count part of the work.
                s.cost = travel(best.pt, d) + 8 + work * 0.5
                steps[#steps + 1] = s
              end
            else
              local m = best.pt.m
              local z = zones[m]
              if not z then
                z = { xp = 0, n = 0, target = best, dist = d }
                zones[m] = z
              end
              z.xp = z.xp + xp
              z.n = z.n + 1
              if d < z.dist then z.target, z.dist = best, d end
            end
          end
        end
      end
    end
  end

  -- Only worthy quests: drop pickups that give little XP for your level, or that are slow for
  -- what they give compared with the other quests on offer.
  st.worthy = {}
  if st.worthyOnly ~= false then
    local minXP = (st.xpMax or 0) * (st.minXPPct or 0.05)
    local scores = {}
    for _, s in ipairs(steps) do
      if s.kind == "pickup" then scores[#scores + 1] = (s.xp + (s.chain or 0) * 0.5) / max(5, s.cost) end
    end
    table.sort(scores)
    local median = scores[floor((#scores + 1) / 2)] or 0
    local kept = {}
    for _, s in ipairs(steps) do
      local keep = true
      if s.kind == "pickup" then
        -- A quest that opens a valuable chain is worth it even when it gives little itself.
        local worth = s.xp + (s.chain or 0) * 0.7
        local sc = (s.xp + (s.chain or 0) * 0.5) / max(5, s.cost)
        if worth < minXP or sc < median * 0.5 then keep = false end
      elseif s.kind == "do" then
        -- Quests already in your log are judged too: one you've outlevelled (gray or nearly,
        -- its XP cut by the game) isn't worth walking to. Its kills count, and so does a chain
        -- it opens.
        local worth = (s.xp or 0) + (s.killXP or 0) + (P.ChainXP and P.ChainXP(s.id, st.level) or 0) * 0.7
        local qLevel = get(QDB, s.id, "questLevel")
        local gray = qLevel and st.trivialRange and qLevel < st.level - st.trivialRange
        if gray or worth < minXP then keep = false s.lowValue = true end
      elseif s.kind == "turnin" then
        -- A hand-in is quick: kept unless it's worth very little and out of the way.
        local qLevel = get(QDB, s.id, "questLevel")
        local gray = qLevel and st.trivialRange and qLevel < st.level - st.trivialRange
        if (s.xp or 0) < minXP * 0.3 and (gray or (s.dist or 0) > 400) then keep = false s.lowValue = true end
      end
      if keep then kept[#kept + 1] = s end
    end
    steps = kept
  end
  for _, s in ipairs(steps) do
    if s.kind == "pickup" then st.worthy[s.id] = true end
  end

  -- Next zone: when little is left nearby, point to the zone with the most quest XP for the trip.
  local nearbyWork = 0
  for _, s in ipairs(steps) do
    if s.dist and s.dist < 1500 then nearbyWork = nearbyWork + 1 end
  end
  if nearbyWork < 2 and st.suggestZones ~= false then
    local bestZ, bestScore
    for m, z in pairs(zones) do
      if m ~= pos.m and z.n >= 3 then
        local t = travel(z.target.pt, z.dist)
        local sc = z.xp / (t + 900)
        if not bestScore or sc > bestScore then bestZ, bestScore = z, sc end
      end
    end
    -- Following the zone route: the next zone is the route's, not the best-scoring one.
    if st.routeZone and not (st.zoneFocus and st.zoneFocus[pos.m]) then
      local z = zones[st.routeZone]
      if z then bestZ = z
      else
        local ok, cont, w = pcall(C_Map.GetWorldPosFromMapPos, st.routeZone, CreateVector2D(0.5, 0.5))
        if ok and cont and w and cont == pos.c then
          local pt = { c = cont, x = w.x, y = w.y, m = st.routeZone, mx = 0.5, my = 0.5 }
          bestZ = { xp = 0, n = 0, target = { pt = pt, label = (C_Map.GetMapInfo(st.routeZone) or {}).name }, dist = dist(pos, pt) or 0 }
        end
      end
    end
    if bestZ then
      local info = C_Map.GetMapInfo(bestZ.target.pt.m)
      steps[#steps + 1] = {
        kind = "zone", name = info and info.name or "Next zone", xp = bestZ.xp, count = bestZ.n,
        target = bestZ.target, dist = bestZ.dist, cost = 1e6, zoneScore = bestScore,
      }
    end
  end

  -- Pick up every nearby quest (and hand in finished ones, which can unlock more) before
  -- heading out to quest sites. Those come first, nearest first; everything else is ranked
  -- by XP per second.
  local hub = st.hubRange or 600
  for _, s in ipairs(steps) do
    if s.kind == "zone" then
      s.score = 0
    else
      local chain = s.chain or 0
      if s.kind == "turnin" and s.id then chain = P.ChainXP(s.id, st.level) * 0.6 end
      s.score = (s.xp + chain * 0.5) / max(5, s.cost)
      if s.kind == "turnin" then s.score = s.score * 1.3 end
      -- Class quests (pets, spells, class items) are worth more than their XP: take them as soon
      -- as you can.
      if s.id and (s.kind == "pickup" or s.kind == "turnin" or s.kind == "do") then
        local cls = get(QDB, s.id, "requiredClasses")
        if cls and cls ~= 0 then s.score = s.score * 1.8 s.classQuest = true end
      end
      if s.danger then s.score = s.score * 0.4 end
      -- Zone route: keep to the route's zones for your level.
      if st.zoneFocus and s.target and s.target.pt and s.target.pt.m then
        s.score = s.score * (st.zoneFocus[s.target.pt.m] and 1.6 or 0.6)
      end
    end
    s.tier = ((s.kind == "pickup" or s.kind == "turnin") and s.dist <= hub) and 1 or 2
  end
  -- Quests done together: objective areas that overlap are one stop. The stop is worth all
  -- of their XP and takes all of their work, but only one trip.
  local TOGETHER = 130
  for _, s in ipairs(steps) do
    if s.kind == "do" and s.target and s.target.pt then
      local xp, work, with = s.xp + (s.killXP or 0), s.work or 0, {}
      for _, o in ipairs(steps) do
        if o ~= s and o.kind == "do" and o.target and o.target.pt then
          local dd = dist(o.target.pt, s.target.pt)
          if dd and dd <= TOGETHER then
            -- counted at 0.3: tested on simulated maps, that's what saves the most time
            xp, work = xp + (o.xp + (o.killXP or 0)) * 0.3, work + (o.work or 0) * 0.3
            with[#with + 1] = o.name
          end
        end
      end
      local trip = max(0, (s.cost or 0) - (s.work or 0))
      local sc = xp / max(5, trip + work)
      if s.danger then sc = sc * 0.4 end
      if st.zoneFocus and s.target.pt.m then sc = sc * (st.zoneFocus[s.target.pt.m] and 1.6 or 0.6) end
      s.score = max(s.score or 0, sc)
      if #with > 0 then s.together = with end
    end
  end

  table.sort(steps, function(a, b)
    if a.tier ~= b.tier then return a.tier < b.tier end
    if a.tier == 1 then return a.dist < b.dist end
    return a.score > b.score
  end)

  if st.hubLoops ~= false then steps = P.HubLoops(steps, st) end
  return steps
end

---------------------------------------------------------------------------------------------
-- Hub loops, the way speed-levelling guides run a zone: at a quest hub, take every quest worth
-- its walk; then do them all in one planned loop (the shortest order through their spots, kept
-- while you follow it); then hand them in together and move on to the best next hub. Tested on
-- simulated zones against picking the best quest each time: a little faster, and steadier.
---------------------------------------------------------------------------------------------
local loopKeys        -- the loop's order (quest ids), kept between plans
local function loopDist(a, b)
  local d = dist(a, b)
  return d or 1e6
end

-- Shortest order through the spots, from `from`: nearest first, then 2-opt.
local function shortestOrder(items, from)
  local rest, order, p = {}, {}, from
  for i, s in ipairs(items) do rest[i] = s end
  while #rest > 0 do
    local bi, bd = 1, math.huge
    for i, s in ipairs(rest) do
      local d = loopDist(p, s.target.pt)
      if d < bd then bi, bd = i, d end
    end
    local s = table.remove(rest, bi)
    order[#order + 1] = s
    p = s.target.pt
  end
  local n, tries, better = #order, 0, true
  while better and tries < 40 and n > 3 do
    better, tries = false, tries + 1
    for i = 1, n - 1 do
      for j = i + 1, n do
        local a = (i == 1) and from or order[i - 1].target.pt
        local b, c = order[i].target.pt, order[j].target.pt
        local e = order[j + 1] and order[j + 1].target.pt
        local before = loopDist(a, b) + (e and loopDist(c, e) or 0)
        local after = loopDist(a, c) + (e and loopDist(b, e) or 0)
        if after < before - 1 then
          local lo, hi = i, j
          while lo < hi do order[lo], order[hi] = order[hi], order[lo] lo, hi = lo + 1, hi - 1 end
          better = true
        end
      end
    end
  end
  return order
end

function P.HubLoops(steps, st)
  local pos = st.pos
  if not pos then return steps end
  local tier1, dos, turnins, pickups, other = {}, {}, {}, {}, {}
  for _, s in ipairs(steps) do
    local placed = s.target and s.target.pt
    if s.tier == 1 then tier1[#tier1 + 1] = s
    elseif not placed or s.kind == "zone" then other[#other + 1] = s
    elseif s.kind == "do" then dos[#dos + 1] = s
    elseif s.kind == "turnin" then turnins[#turnins + 1] = s
    elseif s.kind == "pickup" then pickups[#pickups + 1] = s
    else other[#other + 1] = s end
  end
  -- Finish the zone you're in first: while it still has quests to do or hand in, the loop is
  -- made of this zone only, and quests in other zones wait until it's done (instead of a loop
  -- across the whole continent that hops between zones and levels). Class quests are exempt.
  local later = {}
  if st.zoneFirst ~= false and pos.m then
    local function here(s) return s.target and s.target.pt and s.target.pt.m == pos.m end
    local work = 0
    for _, s in ipairs(dos) do if here(s) then work = work + 1 end end
    for _, s in ipairs(turnins) do if here(s) then work = work + 1 end end
    if work > 0 then
      local function split(list)
        local keep = {}
        for _, s in ipairs(list) do
          if here(s) or s.classQuest then keep[#keep + 1] = s else later[#later + 1] = s end
        end
        return keep
      end
      dos, turnins, pickups = split(dos), split(turnins), split(pickups)
    end
  end
  -- At the hub: skip quests whose walk and work give less than ~90% of your usual XP per
  -- second (measured while following steps), so the loop isn't stretched by poor quests.
  local perHour = NS.Core and NS.Core.XPRate and select(1, NS.Core.XPRate()) or nil
  local bar = (perHour and perHour > 0) and (perHour / 3600 * 0.9) or nil
  if bar then
    local kept = {}
    for _, s in ipairs(tier1) do
      local ok = true
      if s.kind == "pickup" and s.cost then
        local rate = (s.xp + (s.chain or 0) * 0.5) / math.max(5, (s.cost - (s.dist or 0) / (st.speed or 7)) * 2)
        ok = rate >= bar
      end
      if ok then kept[#kept + 1] = s else pickups[#pickups + 1] = s end
    end
    tier1 = kept
  end
  local out = {}
  for _, s in ipairs(tier1) do out[#out + 1] = s end
  -- The loop through the quests you have: kept in its order while you follow it; new quests
  -- (just picked up) make a fresh loop.
  if #dos > 0 then
    local byId, order, fresh = {}, {}, false
    for _, s in ipairs(dos) do byId[s.id] = s end
    if loopKeys then
      for _, id in ipairs(loopKeys) do
        if byId[id] then order[#order + 1] = byId[id] byId[id] = false end
      end
    end
    for _, s in pairs(byId) do if s then fresh = true end end
    if fresh or #order == 0 then order = shortestOrder(dos, pos) end
    -- a stop on the loop right where you are comes first
    for i, s in ipairs(order) do
      if i > 1 and (s.dist or 1e9) < 60 then table.insert(order, 1, table.remove(order, i)) break end
    end
    loopKeys = {}
    for _, s in ipairs(order) do loopKeys[#loopKeys + 1] = s.id end
    -- hand-ins that lie on the way (within 150 yd of a stop) are done in passing
    local passing = {}
    for _, t in ipairs(turnins) do
      local at
      for i, s in ipairs(order) do
        if loopDist(t.target.pt, s.target.pt) <= 150 then at = i break end
      end
      if at then passing[at] = passing[at] or {} table.insert(passing[at], t) t.inLoop = true end
    end
    for i, s in ipairs(order) do
      s.loop = i
      out[#out + 1] = s
      for _, t in ipairs(passing[i] or {}) do out[#out + 1] = t end
    end
  else
    loopKeys = nil
  end
  -- Then the hand-ins, nearest first, one after another.
  local left, p = {}, (#out > 0 and out[#out].target and out[#out].target.pt) or pos
  for _, t in ipairs(turnins) do if not t.inLoop then left[#left + 1] = t end end
  while #left > 0 do
    local bi, bd = 1, math.huge
    for i, t in ipairs(left) do
      local d = loopDist(p, t.target.pt)
      if d < bd then bi, bd = i, d end
    end
    local t = table.remove(left, bi)
    out[#out + 1] = t
    p = t.target.pt
  end
  -- Then the best next hub: quest givers grouped by place, ranked by the XP they offer for the
  -- walk there and the work.
  if #pickups > 0 then
    local hubs = {}
    for _, s in ipairs(pickups) do
      local h
      for _, g in ipairs(hubs) do
        if loopDist(g.pt, s.target.pt) <= 150 then h = g break end
      end
      if not h then h = { pt = s.target.pt, list = {}, xp = 0, work = 0 } hubs[#hubs + 1] = h end
      h.list[#h.list + 1] = s
      h.xp = h.xp + s.xp + (s.chain or 0) * 0.5
      h.work = h.work + math.max(0, (s.cost or 0) - (s.dist or 0) / (st.speed or 7))
    end
    for _, h in ipairs(hubs) do
      h.value = h.xp / math.max(30, loopDist(p, h.pt) / (st.speed or 7) + h.work)
    end
    table.sort(hubs, function(a, b) return a.value > b.value end)
    for _, h in ipairs(hubs) do
      table.sort(h.list, function(a, b) return (a.dist or 0) < (b.dist or 0) end)
      for _, s in ipairs(h.list) do out[#out + 1] = s end
    end
  end
  -- other zones' quests, once this zone is done: nearest first
  table.sort(later, function(a, b) return (a.dist or 1e9) < (b.dist or 1e9) end)
  for _, s in ipairs(later) do out[#out + 1] = s end
  for _, s in ipairs(other) do out[#out + 1] = s end
  return out
end

function P.QuestLevel(id) return get(QDB, id, "questLevel") end
function P.QuestName(id) return get(QDB, id, "name") end

---------------------------------------------------------------------------------------------
-- Dungeons
---------------------------------------------------------------------------------------------

-- Raids, battlegrounds and places that aren't 5-player dungeons.
local NOT_DUNGEON = {
  ["Zul'Gurub"] = true, ["Onyxia's Lair"] = true, ["Blackwing Lair"] = true, ["Molten Core"] = true,
  ["Temple of Ahn'Qiraj"] = true, ["Ruins of Ahn'Qiraj"] = true, ["Naxxramas"] = true,
  ["Alterac Valley"] = true, ["Warsong Gulch"] = true, ["Arathi Basin"] = true, ["Deeprun Tram"] = true,
  ["Hall of Legends"] = true, ["Champions' Hall"] = true, ["Darkmoon Faire Island"] = true,
  ["Molten Front"] = true, ["Brawl'gar Arena"] = true, ["Bizmo's Brawlpub"] = true,
}

P.dungeons = nil -- array of {id, name, quests = {entries}, minLvl, maxLvl, entrances = {points}}

function P.BuildDungeons()
  local source = NS.DungeonData or P.rawDungeons
  if P.dungeons or not P.index or not source then return P.dungeons end
  local byName = {}
  for did, d in pairs(source) do
    local name = type(d) == "table" and d[1]
    if name and not NOT_DUNGEON[name] then
      local ids = { [did] = true }
      if type(d[2]) == "table" then for _, a in pairs(d[2]) do ids[a] = true end end
      local entry = byName[name]
      if not entry then
        entry = { id = did, name = name, ids = {}, quests = {}, entrances = {} }
        byName[name] = entry
      end
      for k in pairs(ids) do entry.ids[k] = true end
      local locs = NS.DungeonData and d[3] or d[4]
      if type(locs) == "table" then
        for _, loc in pairs(locs) do
          if type(loc) == "table" and loc[1] then
            local pt = (function()
              local uiMap = area2map[loc[1]]
              if not uiMap then return nil end
              local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, uiMap, CreateVector2D(loc[2] / 100, loc[3] / 100))
              if ok and cont and world then
                return { c = cont, x = world.x, y = world.y, m = uiMap, mx = loc[2] / 100, my = loc[3] / 100 }
              end
            end)()
            if pt then entry.entrances[#entry.entrances + 1] = { pt = pt, label = name .. " entrance" } end
          end
        end
      end
    end
  end
  local list = {}
  for _, entry in pairs(byName) do
    for _, e in ipairs(P.index) do
      if entry.ids[e.zone] then entry.quests[#entry.quests + 1] = e end
    end
    if #entry.quests > 0 then
      local lv = {}
      for _, e in ipairs(entry.quests) do lv[#lv + 1] = e.lvl end
      table.sort(lv)
      local lo = lv[math.max(1, math.floor(#lv * 0.2 + 0.5))]
      local hi = lv[math.max(1, math.ceil(#lv * 0.8))]
      entry.minLvl, entry.maxLvl = lo, math.max(lo, hi)
      list[#list + 1] = entry
    end
  end
  table.sort(list, function(a, b)
    if a.minLvl ~= b.minLvl then return a.minLvl < b.minLvl end
    return a.name < b.name
  end)
  P.dungeons = list
  return list
end

function P.DebugInfo()
  local n = 0
  for _ in pairs(area2map) do n = n + 1 end
  local src = NS.DungeonData or P.rawDungeons
  local ns = 0
  if src then for _ in pairs(src) do ns = ns + 1 end end
  return ("index %s, maps %d, dungeon data %d, dungeons %s"):format(
    P.index and #P.index or "not ready", n, ns, P.dungeons and #P.dungeons or "not built")
end

function P.GetDungeon(id)
  for _, d in ipairs(P.BuildDungeons() or {}) do if d.id == id then return d end end
end

-- Counts for the dungeon list: quests you can pick up now, have, need a higher level for.
function P.DungeonStatus(d, st)
  local ready, have, later, done = 0, 0, 0, 0
  for _, e in ipairs(d.quests) do
    if st.done[e.id] then done = done + 1
    elseif st.log[e.id] then have = have + 1
    elseif P.IsAvailable(e, st, true) then
      if e.req <= st.level then ready = ready + 1 else later = later + 1 end
    end
  end
  return ready, have, later, done
end

-- Route for a dungeon: every quest giver you can use now, nearest first, then the entrance.
function P.PlanDungeon(st, d)
  local steps = {}
  local pos = st.pos
  if not pos then return steps end
  local todo = {}
  for _, e in ipairs(d.quests) do
    if e.req <= st.level and P.IsAvailable(e, st, true) then
      local pts = starterPoints(e.id, st.faction)
      if #pts > 0 then todo[#todo + 1] = { e = e, pts = pts } end
    end
  end
  local here = pos
  while #todo > 0 do
    local bestI, bestP, bestD
    for i, t in ipairs(todo) do
      local p, dd = nearest(t.pts, here)
      -- On another continent: still a step (the travel step gets you there), just last.
      if not p then p, dd = t.pts[1], 1e7 + i end
      if p and dd and (not bestD or dd < bestD) then bestI, bestP, bestD = i, p, dd end
    end
    if not bestI then break end
    local t = table.remove(todo, bestI)
    steps[#steps + 1] = {
      kind = "pickup", id = t.e.id, name = get(QDB, t.e.id, "name") or ("Quest " .. t.e.id),
      level = t.e.lvl, xp = P.QuestXP(t.e.id, st.level), target = bestP,
      dist = dist(bestP.pt, pos) or bestD, dungeon = d.id,
    }
    here = bestP.pt
  end
  local ent, dEnt = nearest(d.entrances, pos)
  if ent then
    steps[#steps + 1] = {
      kind = "goto", name = d.name, target = ent, dist = dEnt, dungeon = d.id, xp = nil,
    }
  end
  return steps
end

P.npcPoints = npcPoints
P.nearest = nearest
P.starterPoints = starterPoints
P.objectPoints = objectPoints
P.itemPoints = itemPoints
P.makePoint = makePoint

---------------------------------------------------------------------------------------------
-- Quest chains: what a quest leads to, so a quick starter quest that opens a good chain counts.
---------------------------------------------------------------------------------------------

local followers, indexById
local chainMemo, chainMemoLevel = {}, nil

local function buildChains()
  followers, indexById = {}, {}
  if not P.index then return end
  local function add(from, to)
    if not from or from == 0 or not to or to == 0 or from == to then return end
    local f = followers[from]
    if not f then f = {} followers[from] = f end
    f[#f + 1] = to
  end
  for _, e in ipairs(P.index) do
    indexById[e.id] = e
    local single = get(QDB, e.id, "preQuestSingle")
    if type(single) == "table" then for _, q in pairs(single) do add(q, e.id) end end
    local group = get(QDB, e.id, "preQuestGroup")
    if type(group) == "table" then for _, q in pairs(group) do add(q, e.id) end end
    add(e.id, get(QDB, e.id, "nextQuestInChain"))
    add(e.id, get(QDB, e.id, "breadcrumbForQuestId"))
  end
end

function P.Followers(id)
  if not followers then buildChains() end
  return followers[id]
end

-- XP of the quests this one opens up (counted at 60%, three steps deep).
function P.ChainXP(id, level, depth, seen)
  if not followers then buildChains() end
  depth = depth or 0
  if depth == 0 then
    if chainMemoLevel ~= level then chainMemo, chainMemoLevel = {}, level end
    if chainMemo[id] then return chainMemo[id] end
  end
  local total = 0
  local list = followers[id]
  if list and depth < 3 then
    seen = seen or {}
    for _, f in ipairs(list) do
      local e = indexById[f]
      if e and not seen[f] and e.lvl <= level + 5 and e.lvl >= level - 8 then
        seen[f] = true
        total = total + 0.6 * (P.QuestXP(f, level) + P.ChainXP(f, level, depth + 1, seen))
      end
    end
  end
  if depth == 0 then chainMemo[id] = total end
  return total
end

-- Every quest before this one in its chain, plus the quest itself, first quest first.
function P.ChainTo(id)
  local out, seen = {}, {}
  local function walk(q, d)
    if seen[q] or d > 25 then return end
    seen[q] = true
    local single = get(QDB, q, "preQuestSingle")
    if type(single) == "table" then
      local first = nil
      for _, p in pairs(single) do first = first or p end
      if first then walk(first, d + 1) end
    end
    local group = get(QDB, q, "preQuestGroup")
    if type(group) == "table" then for _, p in pairs(group) do walk(p, d + 1) end end
    out[#out + 1] = q
  end
  walk(id, 0)
  return out
end

-- Where a quest sits in its chain: part, total, and the quest after it (nil when it's alone).
function P.ChainPos(id)
  local before = P.ChainTo(id)
  local after, seen, q = {}, {}, id
  for _ = 1, 25 do
    local nq = get(QDB, q, "nextQuestInChain")
    if not nq or nq == 0 or seen[nq] or not get(QDB, nq, "name") then break end
    seen[nq] = true
    after[#after + 1] = nq
    q = nq
  end
  local total = #before + #after
  if total <= 1 then return nil end
  return #before, total, after[1]
end

-- What a quest asks, in the quest's own words ("Bring 12 Raptor Heads to Gazrog...").
function P.ObjectivesText(id)
  local t = get(QDB, id, "objectivesText")
  if type(t) == "table" then
    local parts = {}
    for _, line in ipairs(t) do if type(line) == "string" and line ~= "" then parts[#parts + 1] = line end end
    t = table.concat(parts, " ")
  end
  if type(t) ~= "string" or t == "" then return nil end
  local me = UnitName and UnitName("player") or "you"
  local cls = UnitClass and UnitClass("player") or "adventurer"
  local race = UnitRace and UnitRace("player") or "adventurer"
  t = t:gsub("%$[Bb]", " "):gsub("%$[Nn]", me):gsub("%$[Cc]", cls):gsub("%$[Rr]", race):gsub("%$[Gg]([^:;]*):([^;]*);", "%1"):gsub("%s+", " ")
  return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Does the quest have anything to do between picking it up and handing it in?
function P.HasObjectives(id)
  local o = get(QDB, id, "objectives")
  if type(o) == "table" then for _ in pairs(o) do return true end end
  return false
end

---------------------------------------------------------------------------------------------
-- Quest lists as guides: class quests, reputation, attunements, anything.
---------------------------------------------------------------------------------------------

-- Route through a list of quests: turn in what's done, work on what you have, pick up what you
-- can, nearest first. Returns steps and how many quests need a higher level.
function P.PlanList(st, ids, tag)
  local steps, later = {}, 0
  local pos = st.pos
  if not pos then return steps, 0 end
  local todo = {}
  for _, id in ipairs(ids) do
    if not st.done[id] then
      local log = st.log[id]
      local pts, kind
      if log then
        if log.complete then pts, kind = finisherPoints(id), "turnin"
        else pts, kind = objectivePoints(id, log.open), "do" end
      else
        local e = (indexById and indexById[id]) or { id = id, req = get(QDB, id, "requiredLevel") or 1, lvl = get(QDB, id, "questLevel") or 1 }
        if P.IsAvailable(e, st, true) then
          if (e.req or 1) <= st.level then pts, kind = starterPoints(id, st.faction), "pickup"
          else later = later + 1 end
        end
      end
      if pts and #pts > 0 then todo[#todo + 1] = { id = id, pts = pts, kind = kind, open = log and log.open } end
    end
  end
  local here = pos
  while #todo > 0 do
    local bestI, bestP, bestD
    for i, t in ipairs(todo) do
      local p, dd = nearest(t.pts, here)
      -- On another continent: still a step (the travel step gets you there), just last.
      if not p then p, dd = t.pts[1], 1e7 + i end
      if p and dd and (not bestD or dd < bestD) then bestI, bestP, bestD = i, p, dd end
    end
    if not bestI then break end
    local t = table.remove(todo, bestI)
    steps[#steps + 1] = {
      kind = t.kind, id = t.id, name = get(QDB, t.id, "name") or ("Quest " .. t.id),
      level = get(QDB, t.id, "questLevel"), xp = P.QuestXP(t.id, st.level), target = bestP,
      dist = dist(bestP.pt, pos) or bestD, open = t.open, guide = tag,
    }
    here = bestP.pt
  end
  return steps, later
end

-- Your class's own quests.
function P.ClassQuests()
  local out = {}
  for _, e in ipairs(P.index or {}) do
    local classes = get(QDB, e.id, "requiredClasses")
    if classes and classes ~= 0 then out[#out + 1] = e.id end
  end
  return out
end

-- Factions you can earn reputation with from quests: {factionID = {quest ids}}.
function P.RepQuests()
  local out = {}
  for _, e in ipairs(P.index or {}) do
    local rr = get(QDB, e.id, "reputationReward")
    if type(rr) == "table" then
      for _, r in pairs(rr) do
        local fid, val = type(r) == "table" and r[1], type(r) == "table" and r[2]
        if fid and val and val > 0 then
          out[fid] = out[fid] or {}
          table.insert(out[fid], e.id)
        end
      end
    end
  end
  return out
end

-- Attunement chains, found by the name of their last quest.
local ATTUNEMENTS = {
  { name = "Molten Core", last = { "Attunement to the Core" } },
  { name = "Onyxia's Lair", last = { "Blood of the Black Dragon Champion", "Drakefire Amulet" } },
  { name = "Upper Blackrock Spire", last = { "Seal of Ascension" } },
  { name = "Blackwing Lair", last = { "Blackhand's Command" } },
  { name = "Scarlet Monastery key", last = { "The Scarlet Key" } },
  { name = "Scholomance key", last = { "The Key to Scholomance" } },
  { name = "Searing Gorge key", last = { "Dark Iron Legacy" } },
}

function P.Attunements()
  local byName = {}
  for _, e in ipairs(P.index or {}) do
    local n = get(QDB, e.id, "name")
    if n then byName[n] = byName[n] or e.id end
  end
  local out = {}
  for _, a in ipairs(ATTUNEMENTS) do
    for _, last in ipairs(a.last) do
      local id = byName[last]
      if id then out[#out + 1] = { name = a.name, quests = P.ChainTo(id) } break end
    end
  end
  return out
end

---------------------------------------------------------------------------------------------
-- Names for Lookup, quest rewards, rares and bosses (read once, in the background).
---------------------------------------------------------------------------------------------

P.names = nil          -- { {kind, id, lower name, name} }
P.rewards = {}         -- quest id -> {item ids}
P.rares = nil          -- { {id, name, minLevel, maxLevel, elite} }
P.zoneElites = {}      -- zone id -> {npc ids}

local lookupWaiting = {}
function P.BuildLookup(onDone)
  if P.names then if onDone then onDone() end return end
  if onDone then lookupWaiting[#lookupWaiting + 1] = onDone end
  if P.lookupBuilding then return end
  P.lookupBuilding = true
  local names, rares, rewards, zoneElites, zoneNpcs, mounts, pets, treasure = {}, {}, {}, {}, {}, {}, {}, {}
  local co = coroutine.create(function()
    local n = 0
    local function step() n = n + 1 if n % 400 == 0 then coroutine.yield() end end
    for _, e in ipairs(P.index or {}) do
      local nm = get(QDB, e.id, "name")
      if nm then names[#names + 1] = { "quest", e.id, nm:lower(), nm } end
      step()
    end
    for _, id in ipairs(NDB.GetAllIds and NDB.GetAllIds() or {}) do
      local nm = get(NDB, id, "name")
      if nm then
        names[#names + 1] = { "npc", id, nm:lower(), nm }
        local rank = get(NDB, id, "rank")
        if rank == 2 or rank == 4 then
          rares[#rares + 1] = { id = id, name = nm, minLevel = get(NDB, id, "minLevel") or 1,
            maxLevel = get(NDB, id, "maxLevel") or 1, elite = rank == 2 }
        end
        local z = get(NDB, id, "zoneID")
        if z then
          if rank and rank >= 1 then zoneElites[z] = zoneElites[z] or {} table.insert(zoneElites[z], id) end
          zoneNpcs[z] = zoneNpcs[z] or {}
          table.insert(zoneNpcs[z], id)
        end
      end
      step()
    end
    if ODB.GetAllIds then
      for _, id in ipairs(ODB.GetAllIds()) do
        local nm = get(ODB, id, "name")
        if nm and get(ODB, id, "spawns") then
          names[#names + 1] = { "object", id, nm:lower(), nm }
          if nm:find("Chest") or nm:find("Strongbox") or nm:find("Treasure") or nm:find("Footlocker") then
            treasure[#treasure + 1] = id
          end
        end
        step()
      end
    end
    if IDB.GetAllIds then
      for _, id in ipairs(IDB.GetAllIds()) do
        local nm = get(IDB, id, "name")
        if nm then names[#names + 1] = { "item", id, nm:lower(), nm } end
        if nm and get(IDB, id, "class") == 15 then
          local req, flags, ilvl = get(IDB, id, "requiredLevel"), get(IDB, id, "flags") or 0, get(IDB, id, "itemLevel")
          local entry = { id = id, name = nm, req = req, vendors = get(IDB, id, "vendors"), drops = get(IDB, id, "npcDrops"),
            quests = get(IDB, id, "questRewards") }
          if (req == 40 or req == 60) and floor(flags / 64) % 2 == 1 then
            mounts[#mounts + 1] = entry
          elseif ilvl == 20 and not req and (nm:find("Carrier") or nm:find("Cage") or nm:find("Crate") or nm:find("Egg")
            or nm:find("Box") or nm:find("Whistle") or nm:find("Hatchling") or nm:find("Bombling") or nm:find("Pup")) then
            pets[#pets + 1] = entry
          end
        end
        local qr = get(IDB, id, "questRewards")
        if type(qr) == "table" then
          for _, q in pairs(qr) do rewards[q] = rewards[q] or {} table.insert(rewards[q], id) end
        end
        step()
      end
    end
  end)
  local driver = CreateFrame("Frame")
  driver:SetScript("OnUpdate", function(self)
    local ok, err = coroutine.resume(co)
    if not ok then self:SetScript("OnUpdate", nil) P.lookupBuilding = false geterrorhandler()(err) return end
    if coroutine.status(co) == "dead" then
      self:SetScript("OnUpdate", nil)
      P.names, P.rares, P.rewards, P.zoneElites = names, rares, rewards, zoneElites
      P.zoneNpcs, P.mounts, P.pets, P.treasure = zoneNpcs, mounts, pets, treasure
      P.lookupBuilding = false
      local waiting = lookupWaiting
      lookupWaiting = {}
      for _, fn in ipairs(waiting) do pcall(fn) end
    end
  end)
end

local KIND_ORDER = { quest = 1, npc = 2, object = 3, item = 4 }

function P.Search(text, limit)
  if not P.names or not text or #text < 2 then return {} end
  local q = text:lower()
  local out = {}
  for _, row in ipairs(P.names) do
    local s, e = row[3]:find(q, 1, true)
    if s then
      out[#out + 1] = { kind = row[1], id = row[2], name = row[4], exact = (s == 1 and e == #row[3]), starts = s == 1 }
    end
  end
  table.sort(out, function(a, b)
    if a.exact ~= b.exact then return a.exact end
    if a.starts ~= b.starts then return a.starts end
    if a.kind ~= b.kind then return KIND_ORDER[a.kind] < KIND_ORDER[b.kind] end
    return a.name < b.name
  end)
  local cut = {}
  for i = 1, math.min(limit or 60, #out) do cut[i] = out[i] end
  return cut, #out
end

-- Where to go for a Lookup result: its points, and (when it has none of its own) a note
-- saying where the points come from instead.
local function ownPoints(kind, id, faction)
  if kind == "npc" then return npcPoints(id)
  elseif kind == "object" then return objectPoints(id)
  elseif kind == "quest" then return starterPoints(id, faction or "H")
  elseif kind == "item" then
    local out = {}
    for _, p in ipairs(itemPoints(id)) do out[#out + 1] = p end
    local vendors = get(IDB, id, "vendors")
    if type(vendors) == "table" then
      for _, v in pairs(vendors) do for _, p in ipairs(npcPoints(v)) do out[#out + 1] = p end end
    end
    return out
  end
  return {}
end

local function copyAll(src, dst) for _, p in ipairs(src or {}) do dst[#dst + 1] = p end return dst end

function P.PointsFor(kind, id, faction)
  local pts = ownPoints(kind, id, faction)
  if #pts > 0 then return pts end
  local out = {}
  if kind == "quest" then
    -- Givers of the other faction or with no faction, an item that starts it, where it's handed in.
    copyAll(starterPoints(id, nil), out)
    if #out > 0 then return out end
    local sb = get(QDB, id, "startedBy")
    if type(sb) == "table" and type(sb[3]) == "table" then
      for _, it in pairs(sb[3]) do copyAll(ownPoints("item", it), out) end
      if #out > 0 then return out, "It starts from an item: showing where that item comes from." end
    end
    copyAll(finisherPoints(id), out)
    if #out > 0 then return out, "Its quest giver isn't in the data: showing where it's handed in." end
  elseif kind == "item" then
    -- Inside another item (a crate, a bag), or a quest reward.
    local inside = get(IDB, id, "itemDrops")
    if type(inside) == "table" then
      for _, it in pairs(inside) do copyAll(ownPoints("item", it), out) end
      if #out > 0 then return out, "It comes out of another item: showing where that one comes from." end
    end
    local qr = get(IDB, id, "questRewards")
    if type(qr) == "table" then
      for _, q in pairs(qr) do
        copyAll(finisherPoints(q), out)
        if #out == 0 then copyAll(starterPoints(q, nil), out) end
      end
      if #out > 0 then return out, ("It's a reward from the quest %s: showing where it's handed in."):format(get(QDB, qr[1], "name") or "") end
    end
  end
  -- Something else with the same name that the data does know a spot for (the same creature
  -- under another id, the object an item comes from, the item a toy summons).
  local lname = (kind == "npc" and get(NDB, id, "name")) or (kind == "object" and get(ODB, id, "name"))
    or (kind == "item" and get(IDB, id, "name")) or (kind == "quest" and get(QDB, id, "name"))
  if lname and P.names then
    if not P.byName or P.byNameFor ~= P.names then
      P.byName, P.byNameFor = {}, P.names
      for _, row in ipairs(P.names) do
        if row[1] ~= "quest" then
          local l = P.byName[row[3]]
          if not l then l = {} P.byName[row[3]] = l end
          l[#l + 1] = row
        end
      end
    end
    local via
    for _, row in ipairs(P.byName[lname:lower()] or {}) do
      if not (row[1] == kind and row[2] == id) then
        local more = ownPoints(row[1], row[2], faction)
        if #more > 0 then copyAll(more, out) via = via or row[1] end
      end
    end
    if #out > 0 then
      return out, via == "item" and "Showing where the item of the same name comes from." or "Showing the spot of the one with the same name."
    end
  end
  return out
end

-- Every zone map the quest data knows, with its name.
local zoneList
function P.Zones()
  if zoneList then return zoneList end
  zoneList = {}
  local seen = {}
  for _, m in pairs(area2map) do
    if not seen[m] then
      seen[m] = true
      local info = C_Map.GetMapInfo(m)
      if info and info.name and info.mapType == (Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3) then
        zoneList[#zoneList + 1] = { id = m, name = info.name }
      end
    end
  end
  table.sort(zoneList, function(a, b) return a.name < b.name end)
  return zoneList
end

-- Level range of a zone, from its quests (middle 80%).
local levelCache = {}
function P.ZoneLevels(mapID)
  if levelCache[mapID] ~= nil then return levelCache[mapID] or nil end
  if C_Map.GetMapLevels then
    local ok, lo, hi = pcall(C_Map.GetMapLevels, mapID)
    if ok and lo and hi and lo > 0 then levelCache[mapID] = { lo, hi } return levelCache[mapID] end
  end
  local lv = {}
  for _, e in ipairs(P.index or {}) do
    local pts = starterPoints(e.id, (NS.Core and NS.Core.state.faction) or "H")
    if pts[1] and pts[1].pt.m == mapID then lv[#lv + 1] = e.lvl end
  end
  if #lv < 4 then levelCache[mapID] = false return nil end
  table.sort(lv)
  levelCache[mapID] = { lv[math.max(1, floor(#lv * 0.1 + 0.5))], lv[math.max(1, math.ceil(#lv * 0.9))] }
  return levelCache[mapID]
end

-- Quests you can pick up whose giver stands on this map (for map markers).
function P.PickupsOnMap(st, mapID)
  local out = {}
  for _, e in ipairs(P.index or {}) do
    if P.IsAvailable(e, st) then
      for _, p in ipairs(starterPoints(e.id, st.faction)) do
        if p.pt.m == mapID then out[#out + 1] = { id = e.id, pt = p.pt, label = p.label, lvl = e.lvl } break end
      end
    end
  end
  return out
end

---------------------------------------------------------------------------------------------
-- Grinding: the best places nearby to kill mobs for XP when quests run short (or you're a
-- little under-level for the next hub). Mobs around your level in the zone you're in, packed
-- close together, not too far.
---------------------------------------------------------------------------------------------

-- XP for one kill (classic formula, no rested bonus).
function P.KillXP(mobLevel, level)
  local base = level * 5 + 45
  if mobLevel >= level then return math.floor(base * (1 + 0.05 * math.min(4, mobLevel - level))) end
  local zd = level <= 7 and 5 or level <= 9 and 6 or level <= 11 and 7 or level <= 15 and 8 or level <= 19 and 9
    or level <= 29 and 11 or level <= 39 and 12 or level <= 44 and 13 or level <= 49 and 14 or level <= 54 and 15 or 16
  local diff = level - mobLevel
  if diff >= zd then return 0 end
  return math.floor(base * (1 - diff / zd))
end

local mapToAreas
local grindCache = { t = 0 }
function P.GrindSpots(st, maxN)
  if not (P.zoneNpcs and st and st.pos and st.pos.m) then return {} end
  local level = st.level or UnitLevel("player") or 1
  local key = st.pos.m .. ":" .. level .. ":" .. floor(st.pos.x / 200) .. ":" .. floor(st.pos.y / 200)
  if grindCache.key == key and GetTime() - grindCache.t < 60 then return grindCache.list end
  if not mapToAreas then
    mapToAreas = {}
    for area, m in pairs(area2map) do mapToAreas[m] = mapToAreas[m] or {} table.insert(mapToAreas[m], area) end
  end
  local myMap = st.pos.m
  local info = C_Map.GetMapInfo(myMap)
  for _ = 1, 3 do
    if not info or info.mapType == 3 or not info.parentMapID or info.parentMapID == 0 then break end
    myMap = info.parentMapID
    info = C_Map.GetMapInfo(myMap)
  end
  local faction = (UnitFactionGroup("player") == "Alliance") and "A" or "H"
  local pts, seenSpawn = {}, {}
  for _, area in ipairs(mapToAreas[myMap] or {}) do
    for _, npc in ipairs(P.zoneNpcs[area] or {}) do
      local lo, hi = get(NDB, npc, "minLevel") or 0, get(NDB, npc, "maxLevel") or 0
      local rank = get(NDB, npc, "rank") or 0
      local friendly = get(NDB, npc, "friendlyToFaction")
      local flags = get(NDB, npc, "npcFlags") or 0
      if lo >= level - 3 and hi <= level + 2 and hi > 0 and rank == 0 and flags == 0
        and not (friendly and friendly:find(faction, 1, true)) then
        local name = get(NDB, npc, "name")
        local xp = P.KillXP(math.floor((lo + hi) / 2), level)
        if xp > 0 then
          for _, p in ipairs(npcPoints(npc)) do
            local d = dist(p.pt, st.pos)
            local k = floor(p.pt.x / 6) .. ":" .. floor(p.pt.y / 6)
            if d and d < 2500 and not seenSpawn[k] then
              seenSpawn[k] = true
              pts[#pts + 1] = { pt = p.pt, name = name, lo = lo, hi = hi, xp = xp, d = d, id = npc }
            end
          end
        end
      end
    end
  end
  -- densest spots: mobs within 70 yd of each point, worth their XP, minus the walk there
  local R = 70
  -- spawns in 70-yard cells, so each spot only looks at its neighbours (not every spawn)
  local cells = {}
  local function cellKey(cx, cy) return cx * 100000 + cy end
  for _, b in ipairs(pts) do
    local k = cellKey(floor(b.pt.x / R), floor(b.pt.y / R))
    cells[k] = cells[k] or {}
    table.insert(cells[k], b)
  end
  local function near(pt, fn)
    local cx, cy = floor(pt.x / R), floor(pt.y / R)
    for dx = -1, 1 do
      for dy = -1, 1 do
        for _, b in ipairs(cells[cellKey(cx + dx, cy + dy)] or {}) do
          local dd = dist(pt, b.pt)
          if dd and dd <= R then fn(b) end
        end
      end
    end
  end
  local scored = {}
  for i, a in ipairs(pts) do
    local n, xp, names = 0, 0, {}
    near(a.pt, function(b) n = n + 1 xp = xp + b.xp names[b.name] = (names[b.name] or 0) + 1 end)
    -- about 60 kills an hour at most, fewer when spawns are thin (they need time to respawn)
    local perHour = math.min(60, n * 8) * (xp / n)
    local walk = a.d / 7 / 60
    scored[#scored + 1] = { pt = a.pt, n = n, xpHour = perHour, score = perHour / (1 + walk / 10), names = names, lo = a.lo, hi = a.hi, d = a.d }
    if i > 1500 then break end
  end
  table.sort(scored, function(x, y) return x.score > y.score end)
  local out = {}
  for _, c in ipairs(scored) do
    local far = true
    for _, o in ipairs(out) do if (dist(o.pt, c.pt) or 1e9) < 250 then far = false break end end
    if far and c.n >= 4 then
      local top, topN = nil, 0
      local lo, hi = 99, 0
      for nm, k in pairs(c.names) do if k > topN then top, topN = nm, k end end
      near(c.pt, function(b) lo, hi = math.min(lo, b.lo), math.max(hi, b.hi) end)
      out[#out + 1] = { pt = c.pt, label = top, count = c.n, xpHour = c.xpHour, lo = lo, hi = hi, dist = c.d }
      if #out >= (maxN or 3) then break end
    end
  end
  grindCache = { key = key, t = GetTime(), list = out }
  return out
end

---------------------------------------------------------------------------------------------
-- Exploration: spots on the zone map you haven't uncovered. The game only lists what you HAVE
-- explored, so spots are a grid over the zone, minus explored areas, kept to places where
-- NPCs live (so the sea and the map's empty corners don't count).
---------------------------------------------------------------------------------------------

function P.UnexploredSpots(mapID)
  if not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then return nil, "no exploration data in this game" end
  if not P.zoneNpcs then return nil, "reading data" end
  if not mapToAreas then
    mapToAreas = {}
    for area, m in pairs(area2map) do mapToAreas[m] = mapToAreas[m] or {} table.insert(mapToAreas[m], area) end
  end
  local land = {}
  for _, area in ipairs(mapToAreas[mapID] or {}) do
    for _, npc in ipairs(P.zoneNpcs[area] or {}) do
      for _, p in ipairs(npcPoints(npc)) do
        if p.pt.m == mapID then land[#land + 1] = { p.pt.mx, p.pt.my } end
      end
    end
  end
  if #land == 0 then return {}, nil end
  local rects = {}
  for _, t in ipairs(C_MapExplorationInfo.GetExploredMapTextures(mapID) or {}) do
    rects[#rects + 1] = { t.offsetX / 1002, t.offsetY / 668, (t.offsetX + t.textureWidth) / 1002, (t.offsetY + t.textureHeight) / 668 }
  end
  local spots = {}
  for gx = 1, 19 do
    for gy = 1, 13 do
      local x, y = gx / 20, gy / 14
      local covered = false
      for _, r in ipairs(rects) do
        if x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4] then covered = true break end
      end
      if not covered then
        for _, l in ipairs(land) do
          if math.abs(l[1] - x) < 0.05 and math.abs(l[2] - y) < 0.05 then
            local pt = makePoint(mapID, x * 100, y * 100)
            if pt then spots[#spots + 1] = { pt = pt, label = "Unexplored area" } end
            break
          end
        end
      end
    end
  end
  return spots, nil, #rects
end

-- Dungeon details: bosses (elites in the dungeon that quests ask for, or boss rank) and rewards.
function P.DungeonDetails(d)
  local bosses, seen = {}, {}
  local wanted = {}   -- npc -> { quest ids that need it }
  local items = {}    -- what to loot inside: { item, name, from = { npc names }, quest }
  local function want(npc, qid)
    wanted[npc] = wanted[npc] or {}
    table.insert(wanted[npc], qid)
  end
  for _, e in ipairs(d.quests) do
    local obj = get(QDB, e.id, "objectives")
    if type(obj) == "table" and type(obj[1]) == "table" then
      for _, c in pairs(obj[1]) do if type(c) == "table" then want(c[1], e.id) end end
    end
    if type(obj) == "table" and type(obj[3]) == "table" then
      for _, it in pairs(obj[3]) do
        local drops = type(it) == "table" and get(IDB, it[1], "npcDrops")
        local from = {}
        if type(drops) == "table" then
          for _, npc in pairs(drops) do
            want(npc, e.id)
            local z = get(NDB, npc, "zoneID")
            if z and d.ids[z] and #from < 3 then from[#from + 1] = get(NDB, npc, "name") end
          end
        end
        if type(it) == "table" and #from > 0 then
          items[#items + 1] = { item = it[1], name = get(IDB, it[1], "name"), from = from, quest = e.id }
        end
      end
    end
  end
  local function spawnCount(npc)
    local sp = get(NDB, npc, "spawns")
    local n = 0
    if type(sp) == "table" then for _, list in pairs(sp) do if type(list) == "table" then n = n + #list end end end
    return n
  end
  for z in pairs(d.ids) do
    for _, npc in ipairs(P.zoneElites[z] or {}) do
      local rank = get(NDB, npc, "rank")
      -- A boss: boss rank, or an elite that stands in one place (one or two spawns).
      if not seen[npc] and (rank == 3 or (rank == 1 and spawnCount(npc) <= 2)) then
        seen[npc] = true
        bosses[#bosses + 1] = { id = npc, name = get(NDB, npc, "name"), level = get(NDB, npc, "maxLevel"), forQuests = wanted[npc] }
      end
    end
  end
  for npc in pairs(wanted) do
    if not seen[npc] and (get(NDB, npc, "rank") or 0) >= 1 and spawnCount(npc) <= 2 then
      local z = get(NDB, npc, "zoneID")
      if z and d.ids[z] then
        seen[npc] = true
        bosses[#bosses + 1] = { id = npc, name = get(NDB, npc, "name"), level = get(NDB, npc, "maxLevel"), forQuests = wanted[npc] }
      end
    end
  end
  -- Trash shares a first word (Deviate Viper, Deviate Adder...); titles like Lord don't count.
  local TITLES = { Lord = 1, Lady = 1, King = 1, Queen = 1, Prince = 1, Princess = 1, Baron = 1, Baroness = 1, High = 1,
    Grand = 1, Highlord = 1, Overlord = 1, Captain = 1, General = 1, Commander = 1, Archmage = 1, Warchief = 1, Chief = 1, Emperor = 1, Ambassador = 1 }
  local firstCount = {}
  for _, b in ipairs(bosses) do
    local w = (b.name or ""):match("^(%S+)")
    if w then firstCount[w] = (firstCount[w] or 0) + 1 end
  end
  local kept = {}
  for _, b in ipairs(bosses) do
    local w = (b.name or ""):match("^(%S+)")
    if (get(NDB, b.id, "rank") == 3) or not w or TITLES[w] or (firstCount[w] or 0) < 3 then kept[#kept + 1] = b end
  end
  bosses = kept
  table.sort(bosses, function(a, b) return (a.level or 0) < (b.level or 0) end)
  local quests = {}
  for _, e in ipairs(d.quests) do
    quests[#quests + 1] = { id = e.id, name = get(QDB, e.id, "name"), level = e.lvl, req = e.req,
      rewards = P.rewards[e.id], chain = #P.ChainTo(e.id) }
  end
  table.sort(quests, function(a, b) return (a.level or 0) < (b.level or 0) end)
  return bosses, quests, items
end

-- Inside a dungeon: which one, your quests for it (done or not), the next boss they need,
-- and whether you can leave. nil outside dungeons.
function P.DungeonInside(st)
  local inInstance, kind = IsInInstance()
  if not inInstance or kind ~= "party" then return nil end
  local name = GetInstanceInfo and GetInstanceInfo() or (GetRealZoneText and GetRealZoneText())
  if not name then return nil end
  local d
  for _, x in ipairs(P.BuildDungeons() or {}) do
    if x.name == name or name:find(x.name, 1, true) or x.name:find(name, 1, true) then d = x break end
  end
  if not d then return { name = name } end
  local bosses = P.DungeonDetails(d)
  local mine, done = {}, 0
  for _, e in ipairs(d.quests) do
    local l = st.log and st.log[e.id]
    if l then
      mine[#mine + 1] = { id = e.id, name = get(QDB, e.id, "name"), complete = l.complete }
      if l.complete then done = done + 1 end
    end
  end
  local open = {}
  for _, q in ipairs(mine) do if not q.complete then open[q.id] = true end end
  local nextBoss
  for _, b in ipairs(bosses) do
    for _, qid in ipairs(b.forQuests or {}) do
      if open[qid] then nextBoss = nextBoss or { name = b.name, level = b.level, quest = get(QDB, qid, "name") } end
    end
  end
  return { name = d.name, d = d, quests = mine, done = done, nextBoss = nextBoss, canLeave = #mine > 0 and done == #mine }
end

-- Inside a dungeon: a step for everything there is to do in it, found from the quest data.
--   pick up : quests you can take inside (from an NPC, an object, or an item that drops inside)
--   do      : quests in your log whose kills, loot or objects are inside
--   turn in : quests in your log whose hand-in is inside
-- Each step points at its spawn on the dungeon's own map. When the game gives your position in
-- the dungeon you get distance and direction; when it doesn't (most dungeons in this client),
-- the step still shows, just without the distance.
function P.PlanInside(st, d, pos)
  local inZone = d.ids
  local function spotsIn(spawns, label, kind, id)
    local out = {}
    if type(spawns) ~= "table" then return out end
    for area, list in pairs(spawns) do
      if inZone[area] and type(list) == "table" then
        local uiMap = area2map[area]
        for _, sp in pairs(list) do
          if type(sp) == "table" and sp[1] and sp[2] then
            -- Inside dungeons the quest data has no coordinates (-1, -1): the spawn is just
            -- "in here". Those, and maps with no world position, get a point that only names
            -- the place (no distance or direction, but the step still shows).
            local pt = sp[1] >= 0 and uiMap and uiMap ~= 0 and makePoint(uiMap, sp[1], sp[2])
            if not pt then
              pt = { c = -1, x = 0, y = 0, m = uiMap or 0, mx = math.max(0, sp[1]) / 100, my = math.max(0, sp[2]) / 100, noMap = true }
            end
            out[#out + 1] = { pt = pt, label = label, hk = kind, hid = id }
          end
        end
      end
    end
    return out
  end
  local function npcIn(npc) return spotsIn(get(NDB, npc, "spawns"), get(NDB, npc, "name"), "n", npc) end
  local function objIn(obj) return spotsIn(get(ODB, obj, "spawns"), get(ODB, obj, "name"), "o", obj) end
  local function dropsIn(item)
    local out = {}
    local drops = get(IDB, item, "npcDrops")
    if type(drops) == "table" then for _, n in pairs(drops) do for _, p in ipairs(npcIn(n)) do out[#out + 1] = p end end end
    local od = get(IDB, item, "objectDrops")
    if type(od) == "table" then for _, o in pairs(od) do for _, p in ipairs(objIn(o)) do out[#out + 1] = p end end end
    return out
  end
  local function pick(points)
    if #points == 0 then return nil end
    if pos then
      local best, bd = nil, nil
      for _, p in ipairs(points) do
        local dd = dist(pos, p.pt)
        if dd and (not bd or dd < bd) then best, bd = p, dd end
      end
      if best then return best, bd end
    end
    return points[1], nil
  end
  local function levelOf(p)
    if p and p.hk == "n" then return get(NDB, p.hid, "maxLevel") or 0 end
    return 0
  end
  local steps = {}
  local function add(kind, id, name, points, extra)
    local best, dd = pick(points)
    if not best then return end
    local s = { kind = kind, id = id, name = name, xp = P.QuestXP(id, st.level), dist = dd, inside = d.name,
      target = { pt = best.pt, label = best.label }, order = levelOf(best) }
    for k, v in pairs(extra or {}) do s[k] = v end
    steps[#steps + 1] = s
  end
  -- your quests
  for id, entry in pairs(st.log or {}) do
    if not (st.ignored and st.ignored[id]) then
      local did = entry.dataId or id
      local name = entry.title or get(QDB, did, "name") or ("Quest " .. id)
      if entry.complete then
        local fb = get(QDB, did, "finishedBy")
        local pts = {}
        if type(fb) == "table" then
          for _, n in pairs(type(fb[1]) == "table" and fb[1] or {}) do for _, p in ipairs(npcIn(n)) do pts[#pts + 1] = p end end
          for _, o in pairs(type(fb[2]) == "table" and fb[2] or {}) do for _, p in ipairs(objIn(o)) do pts[#pts + 1] = p end end
        end
        add("turnin", id, name, pts)
      elseif not entry.failed then
        local all, matched = {}, {}
        local function addPts(points, what)
          local m = what and entry.open and textMatches(what, entry.open)
          for _, p in ipairs(points) do all[#all + 1] = p if m then matched[#matched + 1] = p end end
        end
        local obj = get(QDB, did, "objectives")
        if type(obj) == "table" then
          for _, c in pairs(type(obj[1]) == "table" and obj[1] or {}) do
            if type(c) == "table" and c[1] then addPts(npcIn(c[1]), get(NDB, c[1], "name")) end
          end
          for _, o in pairs(type(obj[2]) == "table" and obj[2] or {}) do
            if type(o) == "table" and o[1] then addPts(objIn(o[1]), o[2] or get(ODB, o[1], "name")) end
          end
          for _, it in pairs(type(obj[3]) == "table" and obj[3] or {}) do
            if type(it) == "table" and it[1] then addPts(dropsIn(it[1]), get(IDB, it[1], "name")) end
          end
        end
        add("do", id, name, #matched > 0 and matched or all, { open = entry.open })
      end
    end
  end
  -- quests you can pick up inside
  for _, e in ipairs(P.index or {}) do
    if P.IsAvailable(e, st) then
      local sb = get(QDB, e.id, "startedBy")
      if type(sb) == "table" then
        local pts = {}
        for _, n in pairs(type(sb[1]) == "table" and sb[1] or {}) do for _, p in ipairs(npcIn(n)) do pts[#pts + 1] = p end end
        for _, o in pairs(type(sb[2]) == "table" and sb[2] or {}) do for _, p in ipairs(objIn(o)) do pts[#pts + 1] = p end end
        local fromItem
        for _, it in pairs(type(sb[3]) == "table" and sb[3] or {}) do
          local dp = dropsIn(it)
          if #dp > 0 then
            fromItem = get(IDB, it, "name")
            for _, p in ipairs(dp) do pts[#pts + 1] = p end
          end
        end
        if #pts > 0 then
          add("pickup", e.id, get(QDB, e.id, "name") or ("Quest " .. e.id), pts, { level = e.lvl,
            note = fromItem and ("Loot %s: it starts the quest."):format(fromItem) or nil })
        end
      end
    end
  end
  -- Order: with your position, nearest first; without it, the way through the dungeon (by the
  -- level of the NPC you need, a good stand-in for how deep it is), pickups before the rest.
  local rank = { pickup = 0, ["do"] = 1, turnin = 2 }
  table.sort(steps, function(a, b)
    if a.dist and b.dist then return a.dist < b.dist end
    if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
    return (rank[a.kind] or 3) < (rank[b.kind] or 3)
  end)
  return steps
end

function P.Entities() return QDB, NDB, ODB, IDB end
