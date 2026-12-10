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
  if UnitOnTaxi and NS.Open(UnitOnTaxi("player")) then last = nil return end
  if IsFlying and IsFlying() then last = nil return end
  if UnitIsDeadOrGhost and NS.Open(UnitIsDeadOrGhost("player")) then last = nil return end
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

-- The height of the spot a step goes to, when it's a quest giver, quest object or objective
-- whose spawn height we know (Heights.lua: CMaNGOS's spawn heights). -> z or nil.
local goalZCache = setmetatable({}, { __mode = "k" })
local function nearestSpawn(list, c, ex, ey, within)
  local best, bd
  for sc, sx, sy, sz in list:gmatch("(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)") do
    if tonumber(sc) == c then
      local dx, dy = tonumber(sx) - ex, tonumber(sy) - ey
      local d = math.sqrt(dx * dx + dy * dy)
      if d <= within and (not bd or d < bd) then best, bd = tonumber(sz), d end
    end
  end
  return best
end
function W.GoalZ(pt)
  if not pt then return nil end
  if pt.z then return pt.z end
  local H = SwiftLevelerHeights
  if not (H and pt.hk and pt.hid and H[pt.hk]) then return nil end
  local known = goalZCache[pt]
  if known ~= nil then return known or nil end
  local list = H[pt.hk][pt.hid]
  if not list then goalZCache[pt] = false return nil end
  local q = toEngine({ x = pt.x, y = pt.y })
  if nav.swap == nil then return nil end           -- which way the axes run isn't settled yet
  local z = nearestSpawn(list, pt.c, q.x, q.y, 25)
  goalZCache[pt] = z or false
  return z
end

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
  -- With the spot's real height: it's underground when ground lies well above that height.
  local gz = W.GoalZ(to)
  if gz then
    local near, nd, above = nil, nil, false
    for i = 1, n do
      local z = surf[i]
      if z > gz + 15 then above = true end
      local d = math.abs(z - gz)
      if not nd or d < nd then near, nd = z, d end
    end
    local result = (above and near and nd <= 10) and near or false
    underCache[to] = result
    return result
  end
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
  underCache[to] = under or false
  return under or false
end

---------------------------------------------------------------------------------------------
-- Your floor. Forever doesn't give addons the player's height, so we follow the walkable
-- surface under you as you move (the walking maps list every floor at a spot):
--   * known floor: the next reading is the surface nearest it that is no more than 4 yd above
--     it (a ramp, stairs, a jump); dropping down any amount is fine (a ledge, a hole);
--   * unknown floor (after logging in, a loading screen, a flight, a hearth): one surface means
--     that's it; with several, every one stays a candidate and each step drops the ones that
--     can't continue, until one is left. Indoors (the game says so) only the indoor surfaces count;
--   * a quest giver or object you talk to, whose height we know, settles it at once;
--   * spots the maps have no surface for keep the floor for 25 yd.
---------------------------------------------------------------------------------------------
local RISE, FLOOR_MOVE, FLOOR_EVERY, FLOOR_JUMP, FLOOR_KEEP = 4, 1, 0.25, 30, 25
local fl = { z = nil, cands = nil, x = nil, y = nil, c = nil, at = -1e9, onX = nil, onY = nil }
local fsurf = {}

local function readSurfaces(c, x, y)
  local e = navEngine()
  if not e or type(e.SurfacesAt) ~= "function" then return nil end
  local q = toEngine({ x = x, y = y })
  local ok, n = pcall(e.SurfacesAt, c, q.x, q.y, fsurf)
  if not ok then return 0 end
  return n
end

-- Height of the ground at a world point: the walking maps' surface there nearest to refZ (the
-- height you expect: the route's, or the last mark's), within 6 yards of it. nil when the maps
-- don't cover it, the part is still being read, or no surface is near refZ (then keep your own).
-- Kept per 1.5-yard square, so the line's marks can ask every frame.
local gcache, gcount = {}, 0
local gsurf = {}
local GCELL = 1.5
function W.GroundAt(c, x, y, refZ)
  if not c or not x or not y then return nil end
  local cx, cy = floor(x / GCELL), floor(y / GCELL)
  local byC = gcache[c]
  if not byC then byC = {} gcache[c] = byC end
  local col = byC[cx]
  if not col then col = {} byC[cx] = col end
  local hs = col[cy]
  if hs == nil then
    local e = navEngine()
    if not e or type(e.SurfacesAt) ~= "function" then return nil end
    local q = toEngine({ x = x, y = y })
    local ok, n = pcall(e.SurfacesAt, c, q.x, q.y, gsurf)
    if not ok then return nil end
    if n == nil then return nil end                    -- still being read: ask again later
    hs = {}
    for i = 1, n do hs[i] = gsurf[i] end
    if gcount > 4000 then
      gcache, gcount = {}, 0
      byC = {} gcache[c] = byC
      col = {} byC[cx] = col
    end
    col[cy], gcount = hs, gcount + 1
  end
  if #hs == 0 then return nil end
  if not refZ then
    -- nothing to go by: the open ground on top
    local top
    for i = 1, #hs do if not top or hs[i] > top then top = hs[i] end end
    return top
  end
  local best, bestD
  for i = 1, #hs do
    local d = math.abs(hs[i] - refZ)
    if not bestD or d < bestD then best, bestD = hs[i], d end
  end
  if bestD and bestD <= 6 then return best end
  return nil
end

-- The surface that continues from height z: nearest to it, at most RISE above it.
local function continueFrom(z, n, onlyIndoor, moved, hint)
  -- you can climb RISE yd at once, plus a stair's worth for every yard you moved since the last look
  local up = RISE + 1.2 * math.max(1, moved or 1)
  local best, bd, near, nd, onRoute, rd
  for i = 1, n do
    local h, marks = fsurf[i], fsurf[-i] or 0
    if h and (not onlyIndoor or marks % 4 >= 2) then
      local d = math.abs(h - z)
      if h <= z + up and (not bd or d < bd) then best, bd = h, d end
      if not nd or d < nd then near, nd = h, d end
      -- walking the route: the surface at the route's own height (a ramp or stair over a floor
      -- below it reads both; the one the route is on is the one you're on)
      if hint and h <= z + up + 3 and h >= z - 12 then
        local dh = math.abs(h - hint)
        if dh <= 3 and (not rd or dh < rd) then onRoute, rd = h, dh end
      end
    end
  end
  if onRoute then return onRoute end
  -- nothing you could have stepped onto: the nearest surface within 10 yd, rather than holding on
  -- to a floor that's no longer under you
  if not best and nd and nd <= 10 then best = near end
  return best
end

function W.ForgetFloor() fl.z, fl.cands, fl.x = nil, nil, nil end

-- Settle the floor from a known height near you (a quest giver's spawn, a landing).
function W.SeedFloor(z)
  local pos = (NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos)
  if not z or not pos then return end
  local n = readSurfaces(pos.c, pos.x, pos.y)
  if not n or n == 0 then fl.z, fl.cands = z, nil return end
  local best, bd
  for i = 1, n do
    local d = math.abs(fsurf[i] - z)
    if d <= 10 and (not bd or d < bd) then best, bd = fsurf[i], d end
  end
  if best then fl.z, fl.cands, fl.onX, fl.onY = best, nil, pos.x, pos.y end
end

-- Within 8 yd of a lift's landing (the walking maps' chokepoints of kind "lift")?
local liftCache = {}
function W.NearLift(pos)
  local list = type(SwiftLevelerNavChokepoints) == "table" and SwiftLevelerNavChokepoints[pos.c]
  if not list then return false end
  local lifts = liftCache[pos.c]
  if not lifts then
    lifts = {}
    for _, k in ipairs(list) do if k.kind == "lift" and k.wx then lifts[#lifts + 1] = k end end
    liftCache[pos.c] = lifts
  end
  if #lifts == 0 then return false end
  local q = toEngine({ x = pos.x, y = pos.y })
  for _, k in ipairs(lifts) do
    local dx, dy = k.wx - q.x, k.wy - q.y
    if dx * dx + dy * dy <= 64 then return k end
  end
  return false
end

-- -> your floor's height, or nil while it isn't known (several floors could be yours).
function W.PlayerZ()
  if UnitPosition then
    local _, _, z = UnitPosition("player")
    if type(z) == "number" and z ~= 0 then return z end      -- a client that does say
  end
  local pos = (NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos)
  if not pos or not pos.x then return nil end
  local now = GetTime()
  local moved = fl.x and fl.c == pos.c and (dist(pos, { c = fl.c, x = fl.x, y = fl.y }) or 0) or math.huge
  if fl.c ~= pos.c or moved > FLOOR_JUMP then W.ForgetFloor() end
  if fl.x and moved < FLOOR_MOVE and now - fl.at < FLOOR_EVERY then return fl.z end
  -- On or by a lift your floor changes without you walking: read it afresh there.
  if W.NearLift(pos) then fl.z = nil fl.cands = nil end
  local n = readSurfaces(pos.c, pos.x, pos.y)
  if n == nil then return fl.z end                     -- that part of the map is still being read
  fl.c, fl.x, fl.y, fl.at = pos.c, pos.x, pos.y, now
  if n == 0 then                                       -- no surface here on the maps
    if fl.z and fl.onX and (dist(pos, { c = pos.c, x = fl.onX, y = fl.onY }) or 99) > FLOOR_KEEP then fl.z = nil end
    return fl.z
  end
  local indoors = IsIndoors and IsIndoors() or false
  local stepped = (moved ~= math.huge) and moved or 1
  if fl.z then
    local z = continueFrom(fl.z, n, false, stepped, W.RouteHeightHere and W.RouteHeightHere(pos))
    if z then fl.z, fl.onX, fl.onY = z, pos.x, pos.y end
    return fl.z
  end
  -- Unknown: narrow the candidates down.
  if not fl.cands then
    fl.cands = {}
    for i = 1, n do
      if not indoors or (fsurf[-i] or 0) % 4 >= 2 then fl.cands[#fl.cands + 1] = fsurf[i] end
    end
    if #fl.cands == 0 then for i = 1, n do fl.cands[#fl.cands + 1] = fsurf[i] end end
  else
    local keep = {}
    for _, c in ipairs(fl.cands) do
      local z = continueFrom(c, n, indoors, stepped)
      if z then
        local dup = false
        for _, k in ipairs(keep) do if math.abs(k - z) < 2 then dup = true break end end
        if not dup then keep[#keep + 1] = z end
      end
    end
    fl.cands = #keep > 0 and keep or nil
  end
  if fl.cands and #fl.cands == 1 then
    fl.z, fl.cands, fl.onX, fl.onY = fl.cands[1], nil, pos.x, pos.y
  elseif fl.cands and not indoors then
    -- Outdoors with several surfaces (under a bridge, by a cave): the open ground on top is the
    -- usual case; a candidate list still corrects it as you move.
    local top
    for i = 1, n do if (fsurf[-i] or 0) % 4 < 2 and (not top or fsurf[i] > top) then top = fsurf[i] end end
    return top
  end
  return fl.z
end

-- Are you down in that cave (rather than on the hill above it)?
local function downThere(under)
  local uz = W.PlayerZ()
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
      -- off the route by your place on it (the follower's), not by its nearest piece anywhere
      if W.FollowOff then off = math.max(off, W.FollowOff()) end
      if off > 25 and not (W.FollowHeld and W.FollowHeld()) then
        nav.offAt = nav.offAt or now
      else
        nav.offAt = nil
      end
      local stale = now - nav.asked > 600
      local movedFromAsk = not nav.from or (dist(from, nav.from) or 99) > 5
        -- on another floor than the route (dropped off a ledge, up on a roof): ask again from here,
        -- moved or not, but not more than every 10 s
        or (W.FollowOffFloor and W.FollowOffFloor() and now - nav.asked >= 10)
      if not (nav.offAt and now - nav.offAt >= 0 and movedFromAsk) and not stale then return end
      if now - nav.asked < 2 then return end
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
  local f = toEngine({ x = from.x, y = from.y, z = W.PlayerZ() })
  -- A stop in a cave: walk to its entrance (at the entrance's height), then straight in.
  local cave = W.CaveEntrance(to)
  local viaCave = cave and not insideCave(cave)
  local goal = viaCave and cave or to
  local t = toEngine({ x = goal.x, y = goal.y, z = viaCave and goal.z or (W.GoalZ(goal) or under or nil) })
  t.reach = viaCave and 6 or 40
  local faction = UnitFactionGroup("player")
  local opts = { profile = faction, style = SwiftLevelerDB.routeStyle or "fastest", walkLevel = UnitLevel("player") }
  if e == SwiftLeveler_NavEngine and SwiftLeveler_NavPolicy then
    -- Keep out of the other faction's towns, except one the walk starts or ends in.
    SwiftLeveler_NavPolicy.enabled = SwiftLevelerDB.avoidEnemyTowns ~= false
    pcall(SwiftLeveler_NavPolicy.SetEnds, from.c, f, t)
  end
  local function convert(points, full)
    local list = {}
    for i, q in ipairs(points) do
      local p = fromEngine(q, from.c)
      if q.rideFrom then
        -- a lift ride ends here (the engine's ride from the point before)
        local b = type(q.boarding) == "table" and q.boarding or nil
        p.ride = true
        p.lift = b and (b.lift or b.name) or nil
      end
      list[i] = p
    end
    if full and W.Straighten then list = W.Straighten(list, from.c) end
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
      nav.path, nav.coarse = convert(points, true), nil
    else
      nav.path = false
    end
  end, opts)
  if ok then nav.job = job end
end

---------------------------------------------------------------------------------------------
-- Following the walk. The arrow aims at a point that slides along the route instead of hopping
-- from corner to corner:
--   * where you are on the route is your projection onto its pieces (not the nearest corner),
--     it only moves forward, and a later piece takes over only when it's clearly nearer;
--   * the aim is the furthest point along the route within 35 yd of you and 45 yd along it,
--     stopping at a real corner (a turn over 60 degrees) or where the floor changes;
--   * in the open it looks further: the furthest point along the route (40 yd on it, up to 150
--     yd when you're off to the side) you can walk to in a straight line (the walking maps' line
--     check: no wall, cliff, water or enemy town), held until you pass it;
--   * a fresh route is straightened once: corners a straight walkable line skips are dropped,
--     so the grid's little zigzags don't swing the arrow;
--   * pieces on another floor (a cave under you, a bridge over you) never count as "here".
---------------------------------------------------------------------------------------------
local RADIUS, AHEAD, WINDOW, HYST, LEAD, REACH = 35, 45, 60, 4, 10, 5
local PAD, SHORT, JOIN, STRAY, CORNER_PAD, NEAR_AIM = 20, 8, 50, 25, 10, 8
local BODY, OPEN, LOOK, SIGHT_AHEAD, SIGHT_GAP, SIGHT_MOVE, SIGHT_HOLD, SIGHT_NEAR = 15, 100, 40, 150, 8, 2, 12, 10
local REACH_MOVE, SHUT_LOOKS = 1, 4
local FLOOR, CORNER = 6, math.cos(math.rad(60))
local DBL_ACROSS, DBL_ALONG = 15, 80
local fo = {}   -- follower state for the current route

local function playerZ() return W.PlayerZ() end
local function outdoors() return not (IsIndoors and IsIndoors()) end

-- Another floor between two points: more than 6 yd up or down. Outdoors it must also be
-- steeper than 45 degrees (a hillside between two far corners is no floor change); indoors the
-- same, except where the route doubles back over itself (spiral stairs, ramps over ramps), where
-- any 6 yd is another floor.
local function steep(a, b, strict)
  if not (a.z and b.z) then return false end
  local dz = math.abs(a.z - b.z)
  if dz <= FLOOR then return false end
  return strict or dz > (dist(a, b) or 0)
end

-- The walking maps' straight-line check, in our frame; nil when there is none. With `walls`, only
-- walls, cliffs, floor changes, water and enemy towns block (indoor and city ground is fine).
local function sightCheck(c, walls)
  local e = navEngine()
  if not e or type(e.Sight) ~= "function" then return nil end
  local profile = UnitFactionGroup and UnitFactionGroup("player") or nil
  return function(a, az, b)
    if not az then return nil end
    local p, q = toEngine({ x = a.x, y = a.y }), toEngine({ x = b.x, y = b.y })
    local ok, yes = pcall(e.Sight, c, p.x, p.y, az, q.x, q.y, (not walls) and b.z or nil, profile, walls)
    if not ok then return nil end
    return yes
  end
end

-- Drop corners a straight walkable line skips (at most 64 line checks a route). Points where the
-- floor changes stay.
-- Balanced and Roads routes are shaped by the ground they keep to (roads cost less there), so
-- only Fastest is straightened and cut by sight: a straight line would leave the road.
local function keepsShape()
  local style = SwiftLevelerDB and SwiftLevelerDB.routeStyle or "fastest"
  return style ~= "fastest"
end

local function straighten(list, c)
  if keepsShape() then return list end
  local see = sightCheck(c)
  if not see or #list < 3 then return list end
  local out, i, reads, n = { list[1] }, 1, 0, #list
  while i < n do
    local far = i + 1
    for j = i + 2, n do
      if list[j].ride or steep(list[j - 1], list[j]) or (dist(list[i], list[j]) or 0) > 150 then break end
      far = j
    end
    local best, j = i + 1, far
    while j > i + 1 and reads < 64 do
      reads = reads + 1
      if see(list[i], list[i].z, list[j]) == true then best = j break end
      local nj = i + 1 + math.floor((j - i - 1) * 0.6)
      if nj >= j then nj = j - 1 end
      j = nj
    end
    out[#out + 1] = list[best]
    i = best
  end
  return out
end
W.Straighten = straighten

local function lerp(a, b, t)
  local z = (a.z and b.z) and (a.z + (b.z - a.z) * t) or (t < 0.5 and a.z or b.z)
  return { c = a.c, x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = z }
end

-- A fresh route: yards along it, its floor changes and where it doubles back over itself.
local function setRoute(route)
  local cum, n = { 0 }, #route
  for i = 2, n do cum[i] = cum[i - 1] + (dist(route[i - 1], route[i]) or 0) end
  local dbl = {}
  for i = 1, n do
    local p = route[i]
    if p.z then
      for j = i + 1, n do
        local along = cum[j] - cum[i]
        if along > DBL_ALONG then break end
        local q = route[j]
        local across = dist(p, q) or 99
        if q.z and across < DBL_ACROSS and math.abs(q.z - p.z) > FLOOR and along - across > DBL_ACROSS then
          dbl[i], dbl[j] = true, true
        end
      end
    end
  end
  fo.route, fo.cum, fo.dbl = route, cum, dbl
  fo.idx, fo.s, fo.fresh, fo.passed, fo.placeZ = 2, 0, true, -1, nil
  fo.held, fo.heldSeen, fo.lookAt = nil, nil, nil
  fo.reachAt, fo.reachAimS, fo.reachS, fo.shut = nil, nil, nil, 0
  fo.lastAimS, fo.ended, fo.off, fo.sighted = nil, false, 0, false
  fo.at = nil
end

-- The point s yards along the route (and the piece it's on).
local function pointAt(s)
  local route, cum = fo.route, fo.cum
  if s <= 0 then return route[1], 2 end
  for i = 2, #route do
    if cum[i] >= s then
      local len = cum[i] - cum[i - 1]
      return lerp(route[i - 1], route[i], len > 0 and (s - cum[i - 1]) / len or 1), i
    end
  end
  return route[#route], #route
end

-- Is point j a floor change (the floor changes on the piece into it or out of it)?
local function floorAt(j, out)
  local route = fo.route
  if (route[j] and route[j].ride) or (route[j + 1] and route[j + 1].ride) then return true end
  local strict = (not out) or fo.dbl[j]
  return (route[j - 1] and steep(route[j - 1], route[j], strict)) or (route[j + 1] and steep(route[j], route[j + 1], strict))
end

-- Your place on the route: the nearest point on a piece from the current one to WINDOW yards on,
-- never past a floor change you haven't come within REACH of; a later piece takes over only when
-- HYST yards nearer, except once you reach the last aim, when the pieces up to it take over at once.
local function project(from, uz, out)
  local route, cum = fo.route, fo.cum
  local n = #route
  local startI = fo.idx
  local window = fo.fresh and (STRAY + WINDOW + (fo.catchUpto or 0)) or WINDOW
  local reachedAim = fo.lastAimS and (dist(from, pointAt(fo.lastAimS)) or 99) <= REACH
  local aimI = reachedAim and select(2, pointAt(fo.lastAimS)) or nil
  local curD, bestI, bestD, bestT
  for i = startI, n do
    if cum[i - 1] - math.max(fo.s or 0, cum[startI - 1]) > window then break end
    local a, b = route[i - 1], route[i]
    local twisty = fo.dbl[i] or fo.dbl[i - 1]          -- where the route doubles back over itself
    local tol = (twisty or not out) and FLOOR or 10
    local dx, dy = b.x - a.x, b.y - a.y
    local L2 = dx * dx + dy * dy
    local t = L2 > 0 and (((from.x - a.x) * dx + (from.y - a.y) * dy) / L2) or 0
    t = t < 0 and 0 or (t > 1 and 1 or t)
    -- your own floor (when it's known) against the route's height right there
    local other = uz and a.z and b.z and math.abs(uz - (a.z + (b.z - a.z) * t)) > tol
    -- measured against your place on the route: more than 6 yd up or down, steeper than 45 degrees
    -- along the route (or anywhere it doubles back), is another floor, not where you are
    if not other and fo.placeZ and a.z and b.z and i > startI then
      local zc = a.z + (b.z - a.z) * t
      local dz = math.abs(zc - fo.placeZ)
      local along = (cum[i - 1] + (cum[i] - cum[i - 1]) * t) - (fo.s or 0)
      if dz > FLOOR and (twisty or dz > along) then other = true end
    end
    if not other then
      local ex, ey = a.x + dx * t - from.x, a.y + dy * t - from.y
      local d = math.sqrt(ex * ex + ey * ey)
      if i == startI then curD = d end
      local hyst = (bestI and not (aimI and i <= aimI)) and HYST or 0
      if not bestD or d + hyst < bestD then bestI, bestD, bestT = i, d, t end
    end
    -- a floor change at the end of this piece, not yet reached, blocks the pieces after it
    if i < n and cum[i] > fo.passed and floorAt(i, out) then
      if (dist(from, route[i]) or 99) <= REACH then
        fo.passed = cum[i]
      else
        break
      end
    end
  end
  -- Ahead of your place on the route (a shortcut, a fast mount, a late route): when the nearest
  -- piece in the window is more than BODY yd away, look along the rest of the route, forward
  -- only and on your floor, and catch up to the nearest piece there.
  if not fo.fresh and (not bestD or bestD > BODY) then
    local cd, ci, ct
    for i = startI + 1, n do
      local a, b = route[i - 1], route[i]
      local dx, dy = b.x - a.x, b.y - a.y
      local L2 = dx * dx + dy * dy
      local t = L2 > 0 and (((from.x - a.x) * dx + (from.y - a.y) * dy) / L2) or 0
      t = t < 0 and 0 or (t > 1 and 1 or t)
      local zc = (a.z and b.z) and (a.z + (b.z - a.z) * t) or nil
      -- never onto a loop of a spiral (the one over or under you looks just as near)
      if not (fo.dbl[i] or fo.dbl[i - 1]) and not (uz and zc and math.abs(uz - zc) > 10) then
        local ex, ey = a.x + dx * t - from.x, a.y + dy * t - from.y
        local d = math.sqrt(ex * ex + ey * ey)
        if not cd or d < cd then cd, ci, ct = d, i, t end
      end
    end
    -- only a piece near you (not the far end of the route when nothing here is on your floor)
    if cd and cd <= STRAY and (not bestD or cd < bestD - HYST) then bestI, bestD, bestT = ci, cd, ct end
  end
  if fo.fresh then
    -- a route that landed late: start from your place on it, if you're near it
    if not bestD or bestD > STRAY then bestI, bestT, bestD = 2, 0, dist(from, route[1]) or 0 end
  end
  if not bestI then bestI, bestT, bestD = startI, 0, curD or (dist(from, route[startI - 1]) or 0) end
  local s = cum[bestI - 1] + (cum[bestI] - cum[bestI - 1]) * bestT
  if not fo.fresh and s < fo.s then s = fo.s end         -- never back
  -- Where the route doubles back over itself (spiral stairs, ramps over ramps) the spot over or
  -- under you is a different loop: your place moves on no faster than you walk.
  local moved = fo.at and (dist(from, fo.at) or 0) or 0
  if not fo.fresh and s > fo.s + 0.5 then
    local twisty = false
    for k = math.max(1, fo.idx - 1), bestI do
      if cum[k] >= fo.s - 2 and fo.dbl[k] then twisty = true break end
      if cum[k] > s then break end
    end
    if twisty then
      local cap = fo.s + moved * 1.3 + 3
      if s > cap then
        s = cap
        local _, pi = pointAt(s)
        bestI = pi
        bestD = dist(from, pointAt(s)) or bestD
      end
    end
  end
  fo.at = { c = from.c, x = from.x, y = from.y }
  fo.idx, fo.s, fo.off, fo.fresh = bestI, s, bestD, false
  local here = pointAt(s)
  fo.placeZ = here and here.z or fo.placeZ
  -- fallen off (a bridge, a ledge) or climbed off it: you're off the route, whatever the map says
  fo.offFloor = (uz and here and here.z and math.abs(uz - here.z) > 10) and true or false
  if fo.offFloor then fo.off = math.max(fo.off, STRAY + 5) end
  return s, bestI, bestD
end

-- How far along the aim may go: the first floor change ahead you haven't reached, or `lastS`.
local function limitAfter(i, s, lastS, out, from)
  local route, cum = fo.route, fo.cum
  for k = math.max(i - 1, 1), #route - 1 do
    if cum[k] > s + 0.5 and cum[k] > fo.passed and floorAt(k, out) then return math.min(cum[k], lastS) end
    -- a point on another floor than your place (a loop of a spiral above you): aim no further
    local p = route[k]
    if cum[k] > s + 0.5 and fo.placeZ and p.z then
      local dz = math.abs(p.z - fo.placeZ)
      -- (over or under you: much higher than it is far from you, or where the route doubles back;
      -- not a steep stair ahead)
      if dz > FLOOR and (fo.dbl[k] or dz > 2 * (dist(from, p) or 0)) then
        -- the furthest spot before it still on your floor
        local prevS = cum[k - 1] or s
        return math.max(s, math.min(lastS, prevS > s and prevS or s + (cum[k] - s) * 0.5))
      end
    end
    if cum[k] >= lastS then break end
  end
  return lastS
end

-- The corridor's aim from your place s: the furthest spot ahead within RADIUS of you and AHEAD
-- along, whose way keeps the route within PAD yards of the line to it, stopping at a real corner
-- (the route turning more than 60 degrees from the line to it, for SHORT yards or more). Outdoors
-- the first turn within JOIN yards of the route's start (joining a road) is no corner.
local function corridorAim(from, s, i, limit, out)
  local route, cum = fo.route, fo.cum
  local P = pointAt(s)
  -- nothing ahead within reach: back to the route, a little ahead of your place on it
  local nearAhead = false
  for k = i, #route do
    if cum[k] - s > AHEAD then break end
    if (dist(from, route[k]) or 99) <= RADIUS then nearAhead = true break end
  end
  if not nearAhead and (dist(from, P) or 99) > RADIUS then return math.min(s + LEAD, limit) end
  local maxS = math.min(s + AHEAD, limit)
  local function fits(t)
    local q = pointAt(t)
    if (dist(from, q) or 99) > RADIUS then return false end
    -- the route's points between stay near the line from your place to it
    local dx, dy = q.x - P.x, q.y - P.y
    local L = math.sqrt(dx * dx + dy * dy)
    if L < 1 then return true end
    for k = i, #route do
      if cum[k] >= t then break end
      local p = route[k]
      local across = math.abs((p.x - P.x) * dy - (p.y - P.y) * dx) / L
      if across > (keepsShape() and 6 or PAD) then return false end
    end
    return true
  end
  local joined = false
  local aimS = s
  for k = i, #route do
    local ks = math.min(cum[k], maxS)
    if not fits(ks) then
      local lo, hi = aimS, ks
      for _ = 1, 8 do
        local mid = (lo + hi) / 2
        if fits(mid) then lo = mid else hi = mid end
      end
      return lo
    end
    aimS = ks
    if ks >= maxS then return ks end
    -- a real corner at point k?
    local q, nx = route[k], route[k + 1]
    if nx then
      local vx, vy = q.x - from.x, q.y - from.y
      local wx, wy = nx.x - q.x, nx.y - q.y
      local lv, lw = math.sqrt(vx * vx + vy * vy), math.sqrt(wx * wx + wy * wy)
      if lv > REACH and lw >= SHORT and (vx * wx + vy * wy) / (lv * lw) < CORNER then
        if out and not joined and cum[k] <= JOIN then
          joined = true                      -- merging onto the road: aim on past it
        else
          -- round the corner as you come to it: the aim slides along the next piece as far as
          -- the line from you to it passes no more than CORNER_PAD yd inside the corner
          local hiS = math.min(cum[k + 1], maxS)
          local function cuts(t)
            local c = pointAt(t)
            local ax, ay = c.x - from.x, c.y - from.y
            local L = math.sqrt(ax * ax + ay * ay)
            if L < 1 or (dist(from, c) or 99) > RADIUS then return false end
            local across = math.abs((q.x - from.x) * ay - (q.y - from.y) * ax) / L
            return across <= CORNER_PAD
          end
          local lo, hi = ks, hiS
          if hi > lo and cuts(lo + 0.01) then
            for _ = 1, 8 do
              local mid = (lo + hi) / 2
              if cuts(mid) then lo = mid else hi = mid end
            end
          end
          return lo
        end
      end
    end
  end
  return aimS
end

-- The corridor's aim past the next point must be walkable straight from you (walls, cliffs); a
-- spot found so stays for a few looks even when a lamp post or fence shuts it once.
local function keepReachable(from, uz, s, i, aimS)
  local cum = fo.cum
  if aimS <= cum[i] + 0.5 or not uz then fo.reachS, fo.shut = nil, 0 return aimS end
  local moved = not fo.reachAt or (dist(from, fo.reachAt) or 0) >= REACH_MOVE or math.abs((fo.reachAimS or 0) - aimS) >= REACH_MOVE
  if not moved then return fo.reachS and math.min(aimS, fo.reachS) or aimS end
  fo.reachAt, fo.reachAimS = { c = from.c, x = from.x, y = from.y }, aimS
  local walls = sightCheck(from.c, true)
  if not walls then return aimS end
  if walls(from, uz, pointAt(aimS)) ~= false then fo.reachS, fo.shut = aimS, 0 return aimS end
  -- blocked: the furthest spot back toward the next point that is walkable
  local lo, hi = cum[i], aimS
  local best = cum[i]
  for _ = 1, 4 do
    local mid = (lo + hi) / 2
    if walls(from, uz, pointAt(mid)) ~= false then best, lo = mid, mid else hi = mid end
  end
  fo.shut = (fo.shut or 0) + 1
  if fo.reachS and fo.reachS > best and fo.shut < SHUT_LOOKS then return math.min(aimS, fo.reachS) end
  fo.reachS = best
  return best
end

-- Outdoors with your floor known: further ahead by sight. Beside the route (BODY to OPEN yards off,
-- or joining it near its start) up to SIGHT_AHEAD along; on it, up to LOOK along (not in the last
-- LOOK yards, which keep the corridor's aim into the stop). Held until passed or a further one is
-- found, or you move SIGHT_HOLD yards without seeing it again.
local function sightAim(from, uz, s, i, off, limit, corrS)
  fo.sighted = false
  if keepsShape() then fo.held = nil return nil end
  local see = sightCheck(from.c)
  if not see or not uz then fo.held = nil return nil end
  local total = fo.cum[#fo.route]
  if fo.held and (s >= fo.held - 0.5 or fo.held > limit) then fo.held = nil end
  local beside = (off > BODY and off <= OPEN) or (s <= JOIN and off > REACH)
  local reach = beside and SIGHT_AHEAD or LOOK
  local moved = not fo.lookAt or (dist(from, fo.lookAt) or 0) >= SIGHT_MOVE
  if moved and off <= OPEN and (beside or total - s > LOOK) then
    fo.lookAt = { c = from.c, x = from.x, y = from.y }
    local hi = math.min(s + reach, limit)
    local first = math.min(fo.cum[i], hi)
    local cand, tries, found = hi, 0, nil
    while tries < 10 do
      tries = tries + 1
      if cand <= s + 0.5 then break end
      if see(from, uz, pointAt(cand)) == true then found = cand break end
      if cand <= first then break end
      cand = math.max(first, cand - math.max(SIGHT_GAP, (cand - s) / 3))
    end
    if found then
      if not fo.held or found > fo.held then fo.held = found end
      if found >= fo.held then fo.heldSeen = { c = from.c, x = from.x, y = from.y } end
    end
  end
  if fo.held and fo.heldSeen and (dist(from, fo.heldSeen) or 0) > SIGHT_HOLD then fo.held = nil end
  if not fo.held then return nil end
  -- near the route the corridor's aim wins when it lies further along
  if off <= SIGHT_NEAR and corrS >= fo.held then return nil end
  fo.sighted = off > BODY
  return fo.held
end

-- Where to aim on `route` (lastI: don't aim past this point). -> point (nil: from here, straight
-- at the stop), your place on it.
local function followAim(route, from, lastI)
  if fo.route ~= route then
    setRoute(route)
    fo.catchUpto = nav.from and dist(nav.from, from) or 0   -- you walked on while it was searched
  end
  local uz = playerZ()
  local out = outdoors()
  local s, i, off = project(from, uz, out)
  local lastS = fo.cum[lastI]
  fo.place, fo.placeI = pointAt(s), i
  if (dist(from, route[lastI]) or 99) <= REACH and lastS - s < REACH + 2 then fo.ended = true end
  if fo.ended then return nil end
  local limit = limitAfter(i, s, lastS, out, from)
  local aimS = corridorAim(from, s, i, limit, out)
  aimS = keepReachable(from, uz, s, i, aimS)
  local reachS = aimS
  local held = out and sightAim(from, uz, s, i, off, limit, aimS) or nil
  if held and held > aimS then aimS = held end
  -- An aim at your feet swings with every step: while more of the route lies ahead on your floor,
  -- keep it at least NEAR_AIM yd away along the route.
  -- A spot steeper than 45 degrees from you (a loop of a spiral stair above you, a ledge below)
  -- isn't where to head: on the stairs, aim at the next step you can actually reach.
  -- A drop on the route (off a ledge, down a shaft: the next point straight below this one): at
  -- its top, aim past the edge along the route below, so you step off the right way.
  fo.drop = nil
  for k = i, math.min(#route, i + 3) do
    local a, b = route[k - 1], route[k]
    if a and b and a.z and b.z and a.z - b.z > FLOOR and not b.ride and (dist(a, b) or 0) < (a.z - b.z) then
      if (dist(from, a) or 99) <= REACH + 1 then
        for j = k + 1, #route do
          if (dist(from, route[j]) or 0) >= NEAR_AIM or j == #route then
            fo.drop, fo.lastAimS = true, fo.cum[k]
            local q = route[j]
            local dx, dy = q.x - from.x, q.y - from.y
            local L = math.sqrt(dx * dx + dy * dy)
            if L > 0.5 then
              local r = math.min(L, NEAR_AIM)
              return { c = from.c, x = from.x + dx / L * r, y = from.y + dy / L * r, z = b.z }
            end
            break
          end
        end
      end
      break
    end
    if fo.cum[k] - s > 15 then break end
  end
  local zref = uz or fo.placeZ
  local function climbable(t)
    if not zref then return true end
    local q = pointAt(t)
    if not q.z then return true end
    local dz = math.abs(q.z - zref)
    return dz <= 3 or dz <= (dist(from, q) or 0)
  end
  local capS = math.min(lastS, limit)
  if (dist(from, pointAt(aimS)) or 0) < NEAR_AIM and capS > aimS + 0.5 then
    local t, step = aimS, 2
    while t < capS and (dist(from, pointAt(t)) or 0) < NEAR_AIM and climbable(math.min(capS, t + step)) do
      t = math.min(capS, t + step)
    end
    aimS = t
  end
  if not climbable(aimS) then
    local t = aimS
    while t > s + 0.5 and not climbable(t) do t = math.max(s, t - 1) end
    if t > s + 0.5 then
      aimS = t
    else
      -- nothing on the way is reachable straight: the route's next point at least 3 yd from you
      -- (never your feet, which would spin the arrow)
      local k = i
      while k < lastI and fo.cum[k] <= s + 0.5 or (k < lastI and (dist(from, route[k]) or 0) < 3) do k = k + 1 end
      aimS = math.min(aimS > s + 0.5 and aimS or fo.cum[k], fo.cum[k])
    end
  end
  -- Steady: the last aim stays while it's still ahead of you, within reach and on your way
  -- (two near-equal choices mustn't flip the arrow from one frame to the next).
  local prev = fo.lastAimS
  if prev and prev > aimS + 0.5 and prev > s + 0.5 and prev <= capS and prev <= reachS + 2 and climbable(prev)
    and (dist(from, pointAt(prev)) or 99) <= RADIUS and math.abs(prev - aimS) < 15 then
    aimS = prev
  end
  fo.lastAimS = aimS
  return pointAt(aimS)
end

-- The route from your place on it onward (for the line on the ground).
function W.RouteAhead(to)
  local route = W.Route(to)
  if not route or fo.route ~= route or not fo.place then return route end
  local out = { fo.place }
  for k = fo.placeI, #route do out[#out + 1] = route[k] end
  return out
end
W.FollowHeld = function() return fo.sighted == true end
-- The route's height where you are, while you're walking on it (within 4 yd of your place).
function W.RouteHeightHere(pos)
  if not (fo.route and fo.place and fo.place.z and fo.at) then return nil end
  if (fo.off or 99) > 4 or (dist(pos, fo.place) or 99) > 6 then return nil end
  return fo.place.z
end
W.FollowOff = function() return fo.off or 0 end
W.FollowOffFloor = function() return fo.offFloor == true end

-- What to tell you about floors on the way to `to`, in plain words, or nil:
--   a lift ride ahead ("Take the lift up"), a climb or drop of more than a floor within 60 yd
--   along the route ("Go up ahead, 20 yd"), or, close to the stop, that it's on another floor.
function W.FloorHint(to)
  if not to then return nil end
  local uz = W.PlayerZ()
  local route = W.Route(to)
  if route and fo.route == route and fo.cum then
    local s = fo.s or 0
    local zref = uz or fo.placeZ
    for k = math.max(2, fo.idx or 2), #route do
      local a, b = route[k - 1], route[k]
      local ahead = math.max(0, fo.cum[k - 1] - s)
      if ahead > 60 then break end
      if fo.drop and k <= (fo.idx or 2) + 3 and a.z and b.z and a.z - b.z > FLOOR and (dist(a, b) or 0) < (a.z - b.z) then
        return "Jump down here", ahead
      end
      if b.ride then
        local up = (b.z or 0) > (a.z or 0)
        return (up and "Take the lift up" or "Take the lift down"), ahead
      end
      -- a real floor change (stairs, a ramp steeper than 45 degrees, a spiral), not a hillside
      if zref and b.z and math.abs(b.z - zref) > FLOOR and (steep(a, b, fo.dbl[k] or fo.dbl[k - 1]) or not outdoors()) then
        local up = b.z > zref
        local words = up and "Go up" or "Go down"
        if ahead < 4 then return words .. " here", ahead end
        return ("%s in %d yd"):format(words, ahead), ahead
      end
    end
  end
  local gz = W.GoalZ(to) or W.Underground(to) or nil
  local pos = (NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos)
  if gz and uz and pos and (dist(pos, to) or 99) < 40 and math.abs(gz - uz) > FLOOR and (dist(pos, to) or 99) < math.abs(gz - uz) * 3 then
    return gz > uz and "It's upstairs" or "It's downstairs"
  end
end

-- The walking route, as world points from near you to the stop (the full one, or the rough
-- one while the full one is being searched).
function W.Route(to)
  if nav.target ~= to then return end
  if type(nav.path) == "table" then return nav.path end
  if type(nav.coarse) == "table" then return nav.coarse end
end

-- "full" once the walk is worked out, "rough" while only the first rough line (entrance graph)
-- is known, nil when there is no walk to `to`.
function W.RouteKind(to)
  if nav.target ~= to then return nil end
  if type(nav.path) == "table" then return "full" end
  if type(nav.coarse) == "table" then return "rough" end
end

-- The walk without its out-and-back loops: where the route wanders off and comes back close to a
-- point it already passed (3 times the walking for the distance gained, or worse), and the
-- walking maps say the straight line between is walkable (no wall, cliff, water or floor change),
-- the loop is cut. Same floor only, so spiral stairs stay. Worked out once per route.
local untangled = setmetatable({}, { __mode = "k" })
W.untangleCut = 0
function W.Untangle(route)
  if type(route) ~= "table" then return route end
  local done = untangled[route]
  if done then return done end
  local n = #route
  local c = route[1] and route[1].c
  local sight = c and sightCheck(c, true)
  -- indoors (cities, caves, buildings) the walking maps can't tell floors and walls apart well
  -- enough to cut corners safely: keep the walk exactly as worked out
  if n < 4 or not sight or not outdoors() then untangled[route] = route return route end
  local cum = { 0 }
  for k = 2, n do cum[k] = cum[k - 1] + (dist(route[k - 1], route[k]) or 0) end
  local out, cut, checks = {}, 0, 0
  local i = 1
  while i <= n do
    out[#out + 1] = route[i]
    local a, jump = route[i], nil
    if a.x then
      for j = n, i + 2, -1 do                          -- the farthest return first
        local len = cum[j] - cum[i]
        if len <= 120 and len > 12 then
          local b = route[j]
          local d = b.x and dist(a, b)
          if d and d < len * 0.35 and (not (a.z and b.z) or math.abs(a.z - b.z) < 3) then
            if checks >= 24 then break end
            checks = checks + 1
            if sight(a, a.z, b) == true then jump = j break end
          end
        end
      end
    end
    if jump then cut = cut + 1 i = jump else i = i + 1 end
  end
  W.untangleCut = cut
  untangled[route] = out
  return out
end

-- Forget the current walk so the next frame searches it again (after a setting changes).
function W.ResetRoute()
  nav.target, nav.path, nav.coarse, nav.asked = nil, nil, nil, 0
end

-- Yards left along the route from where you are (nil when there is no route).
function W.RouteYards(to)
  local route = W.Route(to)
  local from = (NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos)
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
  -- following a RestedXP guide: point straight at RestedXP's spot, as its own arrow does
  -- (old learned paths and zone passes sent the arrow off in another direction)
  if NS.RXP and NS.RXP.On() then return to end
  local from = (NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos)
  if not from or from.c ~= to.c then return to end
  local straight = dist(from, to)
  local cave = W.CaveEntrance(to)
  local viaCave = cave and not insideCave(cave) and (dist(from, cave) or 0) > 12
  local under = not cave and W.Underground(to)
  local above = under and not downThere(under)     -- on the hill over the cave: follow the walk in
  if not straight then return to end
  -- Near the stop, a walking route still counts (the last yards can be a ramp up to it, or stairs).
  local close = straight < 30 and not viaCave and not above
  if close and not (nav.target == to and type(nav.path) == "table") then return to end
  askNav(from, to)
  local route = W.Route(to)
  if route then
    -- Outside a cave the walk ends at its entrance (the spot inside comes last): don't let
    -- the arrow skip ahead to the spot when you're standing on the hill above it.
    local lastI = (viaCave and #route > 2) and (#route - 1) or #route
    local aim = followAim(route, from, lastI)
    if aim then return aim end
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
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_DETAIL", "QUEST_GREETING", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "MERCHANT_SHOW", "TRAINER_SHOW", "TAXIMAP_OPENED", "BANKFRAME_OPENED", "PLAYER_ENTERING_WORLD" }) do
    pcall(f.RegisterEvent, f, ev)
  end
  f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then W.ForgetFloor() return end
    -- You're standing at the NPC whose window just opened: its spawn height is your floor.
    local H = SwiftLevelerHeights
    local ok, guid = pcall(UnitGUID, "npc")
    if not (H and ok and type(guid) == "string") or (issecretvalue and issecretvalue(guid)) then return end
    local kind, _, _, _, _, id = strsplit("-", guid)
    local list = (kind == "Creature" and H.n or kind == "GameObject" and H.o or {})[tonumber(id or "")]
    local pos = (NS.Core.LivePos and NS.Core.LivePos() or NS.Core.state.pos)
    if not list or not pos then return end
    local q = toEngine({ x = pos.x, y = pos.y })
    local z = nearestSpawn(list, pos.c, q.x, q.y, 12)
    if z then W.SeedFloor(z) end
  end)
end
