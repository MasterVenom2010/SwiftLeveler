-- Swift Leveler: walking paths. The addon learns where you (and your other characters) walk and
-- where you cross from one zone into another, and steers the line along those paths instead of
-- straight over mountains. It can also hand the walking route to Shortest Path Forever.

local ADDON, NS = ...
local W = {}
NS.Paths = W

local CELL = 25           -- yards per grid cell
local MAX_CELLS = 60000   -- per continent; oldest learning stops past this
local floor, sqrt = math.floor, math.sqrt

local function db()
  SwiftLevelerDB.paths = SwiftLevelerDB.paths or {}
  SwiftLevelerDB.gates = SwiftLevelerDB.gates or {}
  return SwiftLevelerDB.paths, SwiftLevelerDB.gates
end

local function key(cx, cy) return cx .. ":" .. cy end
local function cellOf(p) return floor(p.x / CELL), floor(p.y / CELL) end
local function dist(a, b)
  if not a or not b or a.c ~= b.c then return nil end
  local dx, dy = a.x - b.x, a.y - b.y
  return sqrt(dx * dx + dy * dy)
end

---------------------------------------------------------------------------------------------
-- Learning: every second on foot, remember the cell you're in and how you got there.
-- Each continent is stored as cell -> "neighbour keys" so only walked steps become paths.
---------------------------------------------------------------------------------------------

local last = nil
local counts = {}

local function learn()
  if SwiftLevelerDB.learnPaths == false then return end
  if UnitOnTaxi and UnitOnTaxi("player") then last = nil return end
  if IsFlying and IsFlying() then last = nil return end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then last = nil return end
  local p = NS.Core.PlayerPoint()
  if not p then last = nil return end
  local paths, gates = db()
  local cont = paths[p.c]
  if not cont then cont = {} paths[p.c] = cont end
  local cx, cy = cellOf(p)
  local k = key(cx, cy)
  if last and last.c == p.c then
    local d = dist(last, p)
    -- Only a normal step counts (not a teleport, boat or summon).
    if d and d < CELL * 3 and d > 1 then
      local lk = last.k
      if lk ~= k then
        if not cont[lk] then
          counts[p.c] = (counts[p.c] or 0) + 1
          if counts[p.c] > MAX_CELLS then return end
          cont[lk] = ""
        end
        if not cont[k] then cont[k] = "" end
        if not cont[lk]:find("|" .. k .. "|", 1, true) then cont[lk] = cont[lk] .. "|" .. k .. "|" end
        if not cont[k]:find("|" .. lk .. "|", 1, true) then cont[k] = cont[k] .. "|" .. lk .. "|" end
      end
      -- Crossing into another zone on foot: that spot is a pass between the two zones.
      if last.m and p.m and last.m ~= p.m then
        local a, b = math.min(last.m, p.m), math.max(last.m, p.m)
        local gk = a .. ":" .. b
        gates[p.c] = gates[p.c] or {}
        local list = gates[p.c][gk] or {}
        gates[p.c][gk] = list
        local near = false
        for _, g in ipairs(list) do if math.abs(g[1] - p.x) + math.abs(g[2] - p.y) < 80 then near = true break end end
        if not near and #list < 12 then list[#list + 1] = { floor(p.x), floor(p.y) } end
      end
    end
  end
  last = { c = p.c, x = p.x, y = p.y, m = p.m, k = k }
end

---------------------------------------------------------------------------------------------
-- Steering: a path over learned cells (A*), or through a learned pass between zones.
---------------------------------------------------------------------------------------------

local function parseNeighbours(s, out)
  for k in s:gmatch("|([^|]+)|") do out[#out + 1] = k end
end

local function cellCenter(k, c)
  local x, y = k:match("^(-?%d+):(-?%d+)$")
  return { c = c, x = (tonumber(x) + 0.5) * CELL, y = (tonumber(y) + 0.5) * CELL }
end

-- Nearest learned cell to a point, searching outward up to `rings` cells.
local function nearestCell(cont, p, rings)
  local cx, cy = cellOf(p)
  for r = 0, rings do
    local best, bestD
    for dx = -r, r do
      for dy = -r, r do
        if math.abs(dx) == r or math.abs(dy) == r then
          local k = key(cx + dx, cy + dy)
          if cont[k] then
            local d = dx * dx + dy * dy
            if not bestD or d < bestD then best, bestD = k, d end
          end
        end
      end
    end
    if best then return best end
  end
end

local function astar(cont, c, startK, goalK, limit)
  local goal = cellCenter(goalK, c)
  local open, came, g = { startK }, {}, { [startK] = 0 }
  local f = { [startK] = dist(cellCenter(startK, c), goal) }
  local inOpen = { [startK] = true }
  local n = 0
  while #open > 0 do
    n = n + 1
    if n > limit then return nil end
    local bi, bk, bf = 1, open[1], f[open[1]]
    for i = 2, #open do local k = open[i] if f[k] < bf then bi, bk, bf = i, k, f[k] end end
    if bk == goalK then
      local path = { bk }
      while came[bk] do bk = came[bk] table.insert(path, 1, bk) end
      return path
    end
    table.remove(open, bi)
    inOpen[bk] = nil
    local nb = {}
    parseNeighbours(cont[bk] or "", nb)
    local here = cellCenter(bk, c)
    for _, k in ipairs(nb) do
      local ng = g[bk] + dist(here, cellCenter(k, c))
      if not g[k] or ng < g[k] then
        came[k], g[k] = bk, ng
        f[k] = ng + dist(cellCenter(k, c), goal)
        if not inOpen[k] then open[#open + 1] = k inOpen[k] = true end
      end
    end
  end
end

local cache = { target = nil, time = 0, path = nil, gate = nil }

local function gateVia(from, to)
  local _, gates = db()
  local list = gates[from.c] and from.m and to.m and from.m ~= to.m and gates[from.c][math.min(from.m, to.m) .. ":" .. math.max(from.m, to.m)]
  if not list or #list == 0 then return nil end
  local straight = dist(from, to)
  local best, bestD
  for _, g in ipairs(list) do
    local gp = { c = from.c, x = g[1], y = g[2] }
    local d = dist(from, gp) + dist(gp, to)
    if not bestD or d < bestD then best, bestD = gp, d end
  end
  -- Only worth it when the pass isn't a big detour (the straight line may cross a mountain).
  if best and bestD < straight * 2.5 and dist(from, best) > 40 then return best end
end

---------------------------------------------------------------------------------------------
-- Walking router. Swift Leveler ships its own copy (SwiftLeveler_Nav, GPL-3.0: Polestar's router
-- and walking maps, which started from Shortest Path Forever by Cillian Berragan and Leffe's
-- navigation maps). When Polestar is installed and already loaded, its engine is used instead so
-- the two never hold the maps in memory twice.
---------------------------------------------------------------------------------------------

local nav = { engine = nil, tried = false, job = nil, path = nil, target = nil, asked = 0, from = nil, swap = nil, coarse = nil, offAt = nil }

local function usable(e) return type(e) == "table" and type(e.Find) == "function" end

local function navEngine()
  if nav.engine then return nav.engine end
  if SwiftLevelerDB.usePolestarNav == false then return nil end
  if not nav.tried then
    nav.tried = true
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if load and isLoaded then
      if usable(Polestar_NavEngine) then
        -- already there
      elseif isLoaded("Polestar") then
        pcall(load, "Polestar_Nav")
      end
      if not usable(Polestar_NavEngine) and not usable(SwiftLeveler_NavEngine) then
        pcall(load, "SwiftLeveler_Nav")
      end
    end
  end
  if usable(Polestar_NavEngine) then
    nav.engine, nav.source = Polestar_NavEngine, "Polestar"
  elseif usable(SwiftLeveler_NavEngine) then
    nav.engine, nav.source = SwiftLeveler_NavEngine, "Swift Leveler"
  end
  return nav.engine
end
function W.NavSource() navEngine() return nav.source end

-- Our world points use C_Map world coordinates; the engine uses UnitPosition's. Check once
-- which way round they are.
local function toEngine(p)
  if nav.swap == nil then
    local uy, ux = UnitPosition("player")
    local me = NS.Core.PlayerPoint()
    if uy and me then
      nav.swap = math.abs(uy - me.x) + math.abs(ux - me.y) > math.abs(uy - me.y) + math.abs(ux - me.x)
    end
  end
  if nav.swap then return { x = p.y, y = p.x, z = p.z } end
  return { x = p.x, y = p.y, z = p.z }
end
local function fromEngine(q, c)
  if nav.swap then return { c = c, x = q.y, y = q.x, z = q.z } end
  return { c = c, x = q.x, y = q.y, z = q.z }
end

-- Caves: a stop inside a cave (the game gives the cave its own small map) is reached through
-- its entrance, not by walking to the spot on the map, which can be the hill on top of it.
-- The walking maps list cave entrances (SwiftLevelerNavChokepoints, kind "cave"/"tunnel").
local caveCache = setmetatable({}, { __mode = "k" })
function W.CaveEntrance(to)
  if not to or not to.m or not to.mx or not to.c then return nil end
  local cached = caveCache[to]
  if cached ~= nil then return cached or nil end
  local result = false
  local list = type(SwiftLevelerNavChokepoints) == "table" and SwiftLevelerNavChokepoints[to.c]
  local ok, info = pcall(function() return C_Map.GetMapInfoAtPosition and C_Map.GetMapInfoAtPosition(to.m, to.mx, to.my) end)
  if list and ok and info and info.mapID and info.mapID ~= to.m then
    local T = Enum and Enum.UIMapType or {}
    local inside = info.mapType == (T.Micro or 5) or info.mapType == (T.Dungeon or 4)
    if inside then
      toEngine({ x = 0, y = 0 })           -- settles which way the engine's axes run
      local best, bestScore
      for _, k in ipairs(list) do
        if (k.kind == "cave" or k.kind == "tunnel") and k.wx and k.wy then
          local p = fromEngine({ x = k.wx, y = k.wy }, to.c)
          local d = dist(p, to)
          local named = info.name and k.name == info.name
          if d and d < 450 and (named or d < 250) then
            local score = d - (named and 1000 or 0)
            if not bestScore or score < bestScore then
              best, bestScore = { c = to.c, x = p.x, y = p.y, z = k.z, name = k.name, caveMap = info.mapID, caveName = info.name }, score
            end
          end
        end
      end
      result = best or false
    end
  end
  caveCache[to] = result
  return result or nil
end

local function insideCave(cave)
  if not cave then return false end
  local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  return m == cave.caveMap
end
W.InsideCave = insideCave

-- Caves the game gives no map of their own (the Wailing Caverns' outer cave, many tunnels):
-- the walking maps still know the ground there is indoors. A stop whose spot has open ground
-- on top and an indoor floor well below it is in the cave under the hill, so the walk is
-- asked to end on that floor (it then goes in through the cave's mouth) instead of on top.
-- -> the floor's height, false when the spot is in the open, nil while the map is still loading.
local underCache = setmetatable({}, { __mode = "k" })
local surf = {}
function W.Underground(to)
  if not to or not to.c or not to.x then return false end
  local known = underCache[to]
  if known ~= nil then return known end
  local e = navEngine()
  if not e or type(e.SurfacesAt) ~= "function" or not W.NavAvailable(to.c) then
    underCache[to] = false
    return false
  end
  local q = toEngine({ x = to.x, y = to.y })
  local ok, n = pcall(e.SurfacesAt, to.c, q.x, q.y, surf)
  if not ok then underCache[to] = false return false end
  if n == nil then return nil end           -- that part of the map is being read
  local top, topOpen, under = nil, false, nil
  for i = 1, n do
    local z, marks = surf[i], surf[-i] or 0
    if z and (not top or z > top) then top, topOpen = z, marks % 4 < 2 end
  end
  if top and topOpen then
    for i = 1, n do
      local z, marks = surf[i], surf[-i] or 0
      if z and marks % 4 >= 2 and z < top - 15 and (not under or z < under) then under = z end
    end
  end
  if e.ReleaseSurfaces then pcall(e.ReleaseSurfaces) end
  underCache[to] = under or false
  return under or false
end

-- Are you down in that cave (rather than on the hill above it)?
local function downThere(under)
  local _, _, uz; if UnitPosition then _, _, uz = UnitPosition("player") end
  return under and uz and uz < under + 15
end

function W.NavAvailable(c)
  local e = navEngine()
  if not e then return false end
  if e.Available then
    local ok, yes = pcall(e.Available, c)
    return ok and yes
  end
  return true
end

-- Distance from p to the route (yards), and the index of the nearest segment.
local function offRoute(route, p)
  local best, bi = math.huge, 1
  for i = 1, #route - 1 do
    local a, b = route[i], route[i + 1]
    local dx, dy = b.x - a.x, b.y - a.y
    local L2 = dx * dx + dy * dy
    local t = L2 > 0 and (((p.x - a.x) * dx + (p.y - a.y) * dy) / L2) or 0
    t = t < 0 and 0 or (t > 1 and 1 or t)
    local ex, ey = a.x + dx * t - p.x, a.y + dy * t - p.y
    local d = math.sqrt(ex * ex + ey * ey)
    if d < best then best, bi = d, i end
  end
  return best, bi
end

-- Better than asking once and waiting: a rough line (entrance graph only) shows at once while
-- the full walk is searched; the route is kept while you follow it and searched again only
-- when you leave it (30 yd off for 2 s), the stop changes, or it is old (45 s).
local function askNav(from, to)
  local e = navEngine()
  if not e or not W.NavAvailable(from.c) then return end
  local now = GetTime()
  if nav.target == to and nav.path ~= nil then
    if nav.path == false then
      if now - nav.asked < 10 then return end
    else
      local off = (#nav.path > 1) and offRoute(nav.path, from) or 0
      if off > 30 then
        nav.offAt = nav.offAt or now
      else
        nav.offAt = nil
      end
      local stale = now - nav.asked > 45
      if not (nav.offAt and now - nav.offAt > 2) and not stale then return end
      if now - nav.asked < 3 then return end
    end
  elseif nav.target == to and now - nav.asked < 3 then
    return
  end
  -- Wait (a moment) to learn whether the stop is down in a cave, so the first walk is the right one.
  local under = W.Underground(to)
  if under == nil then
    if nav.underFor ~= to then nav.underFor, nav.underWait = to, now end
    if now - nav.underWait < 2 then return end
  end
  if nav.job and e.Cancel then pcall(e.Cancel, nav.job) end
  if nav.coarseJob and e.Cancel then pcall(e.Cancel, nav.coarseJob) end
  if nav.target ~= to then nav.path, nav.coarse = nil, nil end
  nav.target, nav.asked, nav.from, nav.offAt = to, now, { c = from.c, x = from.x, y = from.y }, nil
  local uy, ux, uz = UnitPosition("player")
  local f = toEngine({ x = from.x, y = from.y, z = uz })
  -- A stop in a cave: walk to its entrance (at the entrance's height), then straight in.
  local cave = W.CaveEntrance(to)
  local viaCave = cave and not insideCave(cave)
  local goal = viaCave and cave or to
  local t = toEngine({ x = goal.x, y = goal.y, z = goal.z or (not viaCave and under or nil) })
  t.reach = viaCave and 6 or 40
  local faction = UnitFactionGroup("player")
  local opts = { profile = faction, style = SwiftLevelerDB.routeStyle or "fastest", walkLevel = UnitLevel("player") }
  if e == SwiftLeveler_NavEngine and SwiftLeveler_NavPolicy then
    -- Keep out of the other faction's towns, except one the walk starts or ends in.
    SwiftLeveler_NavPolicy.enabled = SwiftLevelerDB.avoidEnemyTowns ~= false
    pcall(SwiftLeveler_NavPolicy.SetEnds, from.c, f, t)
  end
  local function convert(points)
    local list = {}
    for i, q in ipairs(points) do list[i] = fromEngine(q, from.c) end
    if viaCave then list[#list + 1] = { c = from.c, x = to.x, y = to.y } end
    return list
  end
  if e.FindCoarse and nav.path == nil then
    local okc, cj = pcall(e.FindCoarse, from.c, f, t, function(points)
      if nav.target ~= to or type(nav.path) == "table" then return end
      if type(points) == "table" and #points > 1 then nav.coarse = convert(points) end
    end, opts)
    if okc then nav.coarseJob = cj end
  end
  local ok, job = pcall(e.Find, from.c, f, t, function(points, cost)
    if nav.target ~= to then return end
    if type(points) == "table" and #points > 1 then
      nav.path, nav.coarse = convert(points), nil
    else
      nav.path = false
    end
  end, opts)
  if ok then nav.job = job end
end

-- The walking route, as world points from near you to the stop (the full one, or the rough
-- one while the full one is being searched).
function W.Route(to)
  if nav.target ~= to then return end
  if type(nav.path) == "table" then return nav.path end
  if type(nav.coarse) == "table" then return nav.coarse end
end

-- Forget the current walk so the next frame searches it again (after a setting changes).
function W.ResetRoute()
  nav.target, nav.path, nav.coarse, nav.asked = nil, nil, nil, 0
end

-- Yards left along the route from where you are (nil when there is no route).
function W.RouteYards(to)
  local route = W.Route(to)
  local from = NS.Core.state.pos
  if not route or not from or #route < 2 then return end
  local _, i = offRoute(route, from)
  local total = dist(from, route[i + 1])
  for k = i + 1, #route - 1 do total = total + dist(route[k], route[k + 1]) end
  return total
end

-- The point to steer toward on the way to `to`: the next bend of a walking route, a learned
-- path or zone pass, or `to` itself.
function W.Steer(to)
  if not to or SwiftLevelerDB.usePaths == false then return to end
  local from = NS.Core.state.pos
  if not from or from.c ~= to.c then return to end
  local straight = dist(from, to)
  local cave = W.CaveEntrance(to)
  local viaCave = cave and not insideCave(cave) and (dist(from, cave) or 0) > 12
  local under = not cave and W.Underground(to)
  local above = under and not downThere(under)     -- on the hill over the cave: follow the walk in
  if not straight or (straight < 30 and not viaCave and not above) then return to end
  askNav(from, to)
  local route = W.Route(to)
  if route then
    -- Outside a cave the walk ends at its entrance (the spot inside comes last): don't let
    -- the arrow skip ahead to the spot when you're standing on the hill above it.
    local lastI = (viaCave and #route > 2) and (#route - 1) or #route
    -- Above the cave, its floor under your feet isn't where you are: only the walk's points on
    -- your own level count as "here".
    local _, _, uz; if UnitPosition then _, _, uz = UnitPosition("player") end
    local function level(p) return not above or not p.z or not uz or math.abs(p.z - uz) < 20 end
    local nearestI, nearestD = 1, math.huge
    for i = 1, lastI do
      local d = dist(from, route[i])
      if d < nearestD and level(route[i]) then nearestI, nearestD = i, d end
    end
    for i = nearestI, lastI do
      local p = route[i]
      if dist(from, p) >= 18 or (above and not level(p)) then return p end
    end
    return viaCave and cave or to
  end
  if viaCave then return cave end
  if straight < 80 then return to end
  local now = GetTime()
  if cache.target ~= to or now - cache.time > 4 then
    cache.target, cache.time, cache.path, cache.gate = to, now, nil, nil
    local paths = db()
    local cont = paths[from.c]
    if cont then
      local s = nearestCell(cont, from, 2)
      local e = nearestCell(cont, to, 4)
      if s and e and s ~= e then
        local path = astar(cont, from.c, s, e, 2500)
        if path then
          local len = 0
          for i = 2, #path do len = len + dist(cellCenter(path[i - 1], from.c), cellCenter(path[i], from.c)) end
          if len < straight * 2 then cache.path = path end
        end
      end
    end
    if not cache.path then cache.gate = gateVia(from, to) end
  end
  if cache.path then
    -- First cell on the path that's at least 40 yards ahead.
    local c = from.c
    local nearestI, nearestD = 1, math.huge
    for i, k in ipairs(cache.path) do
      local d = dist(from, cellCenter(k, c))
      if d < nearestD then nearestI, nearestD = i, d end
    end
    for i = nearestI, #cache.path do
      local p = cellCenter(cache.path[i], c)
      if dist(from, p) >= 40 then return p end
    end
    return to
  end
  return cache.gate or to
end

function W.Stats()
  local paths, gates = db()
  local cells, passes = 0, 0
  for _, cont in pairs(paths) do for _ in pairs(cont) do cells = cells + 1 end end
  for _, cont in pairs(gates) do for _, list in pairs(cont) do passes = passes + #list end end
  return cells, passes
end

---------------------------------------------------------------------------------------------
-- Shortest Path Forever: hand it the walking route (its /path way command).
---------------------------------------------------------------------------------------------

local spfKey
function W.SPFInstalled()
  if spfKey ~= nil then return spfKey ~= false end
  spfKey = false
  for k in pairs(SlashCmdList) do
    for i = 1, 4 do
      local cmd = _G["SLASH_" .. k .. i]
      if cmd and cmd:lower() == "/path" then spfKey = k end
    end
  end
  return spfKey ~= false
end

function W.SPFActive()
  return SwiftLevelerDB.useSPF ~= false and W.SPFInstalled()
end

local lastSent
function W.SendToSPF(step)
  if not W.SPFActive() then return end
  local pt = step and step.target and step.target.pt
  if not pt or not pt.m then return end
  local info = C_Map.GetMapInfo(pt.m)
  if not info then return end
  local text = ("way %s %.1f %.1f %s"):format(info.name, pt.mx * 100, pt.my * 100, step.name or "Swift Leveler")
  if text == lastSent then return end
  lastSent = text
  pcall(SlashCmdList[spfKey], text)
end

---------------------------------------------------------------------------------------------

local ticker
function W.Init()
  local paths = db()
  for c, cont in pairs(paths) do local n = 0 for _ in pairs(cont) do n = n + 1 end counts[c] = n end
  ticker = C_Timer.NewTicker(1, function() pcall(learn) end)
end
