-- Swift Leveler: fixed routes. The live planner plays through leveling in the background, on
-- the game's real map, and saves every step as a route you can follow in order (like a
-- hand-written guide): your race from level 1, or from where you are now.

local ADDON, NS = ...
local R = {}
NS.Routes = R

-- Classic experience per level.
local XP = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000, 17700,
  19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, 50800, 54500, 58600, 62800,
  67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500, 123200, 129100, 135100, 141200, 147500,
  153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800 }

-- Where each race starts.
local STARTS = {
  [1] = { 1429, 48.2, 42.9, "Northshire" }, [2] = { 1411, 43.3, 68.5, "Valley of Trials" },
  [3] = { 1426, 29.9, 71.2, "Coldridge Valley" }, [4] = { 1438, 58.7, 44.3, "Shadowglen" },
  [5] = { 1420, 30.2, 71.6, "Deathknell" }, [6] = { 1412, 44.9, 77.0, "Camp Narache" },
  [7] = { 1426, 29.9, 71.2, "Coldridge Valley" }, [8] = { 1411, 43.3, 68.5, "Valley of Trials" },
}

local function routes()
  SwiftLevelerDB.routes = SwiftLevelerDB.routes or {}
  return SwiftLevelerDB.routes
end

function R.List()
  local out = {}
  local _, _, raceID = UnitRace("player")
  local _, _, classID = UnitClass("player")
  for key, r in pairs(routes()) do
    if r.race == raceID and r.class == classID and not r.recorded then out[#out + 1] = r end
  end
  table.sort(out, function(a, b) return a.from < b.from end)
  return out
end

R.building = nil

-- Play through leveling with the planner. fromHere: start at your position and level.
function R.Build(fromHere, toLevel, onDone)
  if R.building then NS.Core.msg("A route is already being worked out.") return end
  local P = NS.Planner
  if not P.index then NS.Core.msg("The quest data isn't ready yet. Try again in a moment.") return end
  local _, _, raceID = UnitRace("player")
  local _, _, classID = UnitClass("player")
  local live = NS.Core.state
  local st = {
    level = 1, faction = live.faction, done = {}, log = {}, ignored = {}, trivialRange = 8, skipElite = true,
    worthyOnly = true, minXPPct = 0.05, xpMax = XP[1], speed = 7, avoidDanger = true, suggestZones = true,
    notOffered = {},
  }
  local startName
  if fromHere then
    st.level = UnitLevel("player")
    for id in pairs(live.done) do st.done[id] = true end
    for id, e in pairs(live.log) do st.log[id] = { title = e.title, complete = e.complete, open = {}, remaining = e.remaining or 3 } end
    st.pos = live.pos
    startName = "From level " .. st.level
  else
    local s = STARTS[raceID]
    if not s then NS.Core.msg("I don't know where your race starts, so I'll start from where you are.") return R.Build(true, toLevel, onDone) end
    st.pos = P.makePoint(s[1], s[2], s[3])
    startName = s[4]
  end
  if not st.pos then NS.Core.msg("Can't see your position here.") return end
  toLevel = toLevel or 60
  local startLevel = st.level
  local xp = 0
  local steps, seconds = {}, 0
  -- Several ways of playing: how far a quest hub reaches, how far to walk for a pickup, and
  -- how much XP makes a quest worth it. Each is played through; the fastest is kept.
  local VARIANTS = {
    { hub = 600, pickup = 3000, pct = 0.05 }, { hub = 900, pickup = 4500, pct = 0.04 },
    { hub = 400, pickup = 2000, pct = 0.06 }, { hub = 750, pickup = 3500, pct = 0.03 },
  }
  local base = st
  local function copyState()
    local c = {}
    for k, v in pairs(base) do c[k] = v end
    c.done, c.log, c.ignored, c.notOffered = {}, {}, {}, {}
    for id in pairs(base.done) do c.done[id] = true end
    for id, e in pairs(base.log) do c.log[id] = { title = e.title, complete = e.complete, open = {}, remaining = e.remaining or 3 } end
    return c
  end
  local best
  local steps, seconds = {}, 0
  R.building = { level = st.level, steps = 0, variant = 1, of = #VARIANTS }
  local co = coroutine.create(function()
    for vi, v in ipairs(VARIANTS) do
      R.building.variant = vi
      local st = copyState()
      st.hubRange, st.pickupRange, st.minXPPct = v.hub, v.pickup, v.pct
      local xp = 0
      local steps, seconds = {}, 0
      local function count() local n = 0 for _ in pairs(st.log) do n = n + 1 end return n end
      local stuck = 0
      while st.level < toLevel and #steps < 2500 do
        st.xpMax = XP[st.level] or 209800
        st.logFull = count() >= 20
        local plan = P.Plan(st)
        local s = plan[1]
        if not s then
          stuck = stuck + 1
          if stuck > 2 then break end
          st.worthyOnly = false
        else
          stuck = 0
          st.worthyOnly = true
          local d = (s.dist or 0)
          seconds = seconds + d / 7 + (s.kind == "do" and math.min(600, math.max(40, (st.log[s.id] and st.log[s.id].remaining or 3) * 25)) or 10)
          if s.kind == "pickup" then
            st.log[s.id] = { title = s.name, complete = false, open = {}, remaining = 3 }
          elseif s.kind == "do" then
            if st.log[s.id] then st.log[s.id].complete = true end
          elseif s.kind == "turnin" then
            st.log[s.id] = nil
            st.done[s.id] = true
            xp = xp + P.QuestXP(s.id, st.level)
            while st.level < 60 and xp >= (XP[st.level] or math.huge) do
              xp = xp - XP[st.level]
              st.level = st.level + 1
            end
          elseif s.kind ~= "zone" then
            st.ignored[s.id or 0] = true
          end
          if s.id or s.kind == "zone" then
            steps[#steps + 1] = { s.kind == "zone" and "go" or s.kind, s.id or 0, st.level,
              s.kind == "zone" and { s.target.pt.m, math.floor(s.target.pt.mx * 1000), math.floor(s.target.pt.my * 1000) } or nil }
          end
          if s.target and s.target.pt then st.pos = s.target.pt end
          R.building.level, R.building.steps = st.level, #steps
        end
        coroutine.yield()
      end
      -- Fastest to the target level wins; if none gets there, the one that got furthest.
      local score = (st.level >= toLevel) and seconds or (1e9 - st.level * 1e6 + seconds)
      if not best or score < best.score then best = { score = score, steps = steps, seconds = seconds, level = st.level } end
    end
  end)
  local driver = CreateFrame("Frame")
  local budget = 0
  driver:SetScript("OnUpdate", function(self)
    local t0 = debugprofilestop and debugprofilestop() or 0
    repeat
      local ok, err = coroutine.resume(co)
      if not ok then
        self:SetScript("OnUpdate", nil)
        R.building = nil
        NS.Core.msg("Couldn't work out the route: " .. tostring(err))
        return
      end
    until coroutine.status(co) == "dead" or not debugprofilestop or debugprofilestop() - t0 > 12
    if coroutine.status(co) == "dead" then
      self:SetScript("OnUpdate", nil)
      R.building = nil
      local race = (UnitRace("player"))
      local key = ("%d:%d:%s"):format(raceID, classID, fromHere and ("lvl" .. startLevel) or "start")
      local name = fromHere and ("Swift route: level %d to %d"):format(startLevel, best.level) or ("Swift route: %s %d-%d"):format(race, startLevel, best.level)
      steps, seconds = best.steps, best.seconds
      routes()[key] = { name = name, race = raceID, class = classID, from = startLevel, to = best.level, steps = steps,
        hours = seconds / 3600, made = time(), start = startName }
      NS.Core.msg(("|cffffd100%s|r is ready: tried %d ways and kept the fastest, %d steps, about %.0f hours of questing (not counting kills on the way). Open Guides to follow it.")
        :format(name, #VARIANTS, #steps, seconds / 3600))
      if onDone then onDone() end
    end
  end)
  NS.Core.msg("Working out your route in the background. It takes a minute or two; you can keep playing.")
end

---------------------------------------------------------------------------------------------
-- Following a route: the next steps in order, each done when the game says so.
---------------------------------------------------------------------------------------------

-- a quest in your log, also when it's there under another ID (same name)
local function logOf(st, id)
  local P = NS.Planner
  if P and P.LogEntry then return P.LogEntry(st, id) end
  return st.log[id], id
end

local function satisfied(step, st)
  local kind, id = step[1], step[2]
  local entry = logOf(st, id)
  if kind == "pickup" then return st.done[id] or entry ~= nil
  elseif kind == "do" then return st.done[id] or (entry and entry.complete) or false
  elseif kind == "turnin" then return st.done[id] or false
  elseif kind == "go" then return false end
  return true
end

-- Steps for the planner's list: the next few route steps with places to go.
function R.Plan(st, route, cursor)
  local P = NS.Planner
  local i = cursor.i or 1
  while route.steps[i] do
    local step = route.steps[i]
    if step[1] == "go" then
      local pt = P.makePoint(step[4][1], step[4][2] / 10, step[4][3] / 10)
      -- Passed once you're there, or once you've already done the quest step after it.
      local j = i + 1
      while route.steps[j] and route.steps[j][1] == "go" do j = j + 1 end
      local after = route.steps[j]
      if not pt or (P.dist(st.pos, pt) or 1e9) < 120 or (after and satisfied(after, st)) then i = i + 1 else break end
    elseif satisfied(step, st) or (step[1] == "pickup" and not P.IsAvailable({ id = step[2], req = 1, lvl = 1 }, st, true)) and not logOf(st, step[2])
      -- Can't do or hand in a quest you never picked up (skipped, or not for your race or class).
      or (step[1] ~= "pickup" and not logOf(st, step[2]) and not st.done[step[2]])
      or (route.imported and step[1] == "pickup" and NS.GuideImport and not NS.GuideImport.Usable(step[2])) then
      i = i + 1
    else
      break
    end
  end
  cursor.i = i
  -- where you are on the Polestar route, to come back to after a detour (a dungeon, a quest you picked)
  if route.polestar and SwiftLevelerCharDB and SwiftLevelerCharDB.route then
    SwiftLevelerCharDB.polestarAt = { key = SwiftLevelerCharDB.route.key, i = i }
  end
  local out = {}
  for j = i, math.min(#route.steps, i + 12) do
    local step = route.steps[j]
    local kind, id = step[1], step[2]
    -- Later steps already done (a quest finished early, or handed in) aren't shown: a finished
    -- "do" stayed in the list and could end up on top as if there were still work to do.
    if #out < 6 and not (j > i and kind ~= "go" and satisfied(step, st)) then
    -- the quest as it is in your log (its ID there can differ from the guide's)
    local entry, logId = logOf(st, id)
    local pts
    if kind == "pickup" then pts = P.starterPoints(id, st.faction)
    elseif kind == "do" then pts = P.objectivePoints(id, entry and entry.open)
    elseif kind == "turnin" then pts = P.finisherPoints(id)
    elseif kind == "go" then
      local pt = P.makePoint(step[4][1], step[4][2] / 10, step[4][3] / 10)
      pts = pt and { { pt = pt, label = "Next area" } } or {}
    end
    local best, d
    if kind == "do" and pts and #pts > 0 and P.areaTarget then
      -- Far away: head for where the targets are bunched together, not one stray spawn.
      -- Close by: the nearest one.
      best, d = P.nearest(pts, st.pos)
      if best and d and d > 150 then
        local b2, d2 = P.areaTarget("route:" .. tostring(id), pts, st.pos)
        if b2 then best, d = b2, d2 end
      end
    else
      best, d = P.nearest(pts or {}, st.pos)
    end
    -- No places for this objective in our data: use the guide's last "go to" point before it.
    if kind == "do" and (not pts or #pts == 0) then
      for k = j - 1, math.max(1, j - 12), -1 do
        local g = route.steps[k]
        if g[1] == "go" and g[4] then
          local pt = P.makePoint(g[4][1], g[4][2] / 10, g[4][3] / 10)
          if pt then
            pts = { { pt = pt, label = "Objective area" } }
            best, d = P.nearest(pts, st.pos)
            best = best or pts[1]
          end
          break
        elseif g[1] ~= "do" and g[1] ~= "pickup" and g[1] ~= "turnin" then break end
      end
    end
    -- On another continent: no straight-line distance, so take the quickest to reach by
    -- boat, zeppelin or flight. (Without this the route went quiet across the sea and the
    -- best route took over without a word.)
    if not best and pts and #pts > 0 then
      local bt
      for _, p in ipairs(pts) do
        local t = st.travelTime and st.travelTime(p.pt)
        if t and t < math.huge and (not bt or t < bt) then best, bt = p, t end
      end
      best = best or pts[1]
    end
    if best then
      out[#out + 1] = {
        kind = kind == "go" and "zone" or kind, id = id ~= 0 and (logId or id) or nil, name = kind == "go" and ((step[5] and NS.PolestarGuides and NS.PolestarGuides.Text(step[5])) or (C_Map.GetMapInfo(best.pt.m) or {}).name or "Next area")
          or (P.QuestName(id) or "Quest"), xp = id ~= 0 and P.QuestXP(id, st.level) or nil, target = best, dist = d,
        open = entry and entry.open, count = 0, routeStep = j,
        workable = kind == "do" and entry ~= nil and not entry.complete or nil,
        -- the guide's own note for this step (Polestar's route), names filled in from our data
        note = step[6] and NS.PolestarGuides and NS.PolestarGuides.Text(step[6]) or nil,
      }
    end
    end
  end
  -- Several objectives to do one after the other: start with the closest one, so you don't
  -- walk past one to reach another. (The next ones stay in the list in route order.)
  if out[1] and out[1].kind == "do" then
    local bestK, bestD = 1, out[1].dist
    for k = 2, #out do
      local o = out[k]
      if o.kind ~= "do" or not o.workable then break end
      if o.dist and (not bestD or o.dist < bestD - 40) then bestK, bestD = k, o.dist end
    end
    if bestK > 1 then table.insert(out, 1, table.remove(out, bestK)) end
  end
  return out, i > #route.steps
end
