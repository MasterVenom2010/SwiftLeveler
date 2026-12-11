-- Swift Leveler: travel. Knows the flight paths you have and your hearthstone, so routes use
-- them when they are faster than walking.

local ADDON, NS = ...
local GetItemCount, GetItemInfo, GetItemIcon, GetItemSpell = NS.API.GetItemCount, NS.API.GetItemInfo, NS.API.GetItemIcon, NS.API.GetItemSpell
local T = {}
NS.Travel = T

local HEARTHSTONE = 6948
local FLY_SPEED = 28      -- yards per second, average including detours
local FLY_OVERHEAD = 20   -- seconds to talk to the flight master, take off and land
local HEARTH_CAST = 12    -- seconds to cast and load

local function worldPoint(mapID, x, y)
  if not mapID or not x or not y then return nil end
  local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
  if ok and cont and world then return { c = cont, x = world.x, y = world.y, m = mapID, mx = x, my = y } end
  return nil
end

local function dist(a, b)
  if not a or not b or a.c ~= b.c then return nil end
  local dx, dy = a.x - b.x, a.y - b.y
  return math.sqrt(dx * dx + dy * dy)
end
T.dist = dist

---------------------------------------------------------------------------------------------
-- Flight paths: learned when you open a flight master's map.
---------------------------------------------------------------------------------------------

local function nodes_()
  SwiftLevelerCharDB.flights = SwiftLevelerCharDB.flights or {}
  return SwiftLevelerCharDB.flights
end

function T.RecordTaxiMap()
  if not C_TaxiMap or not C_TaxiMap.GetAllTaxiNodes or not GetTaxiMapID then return end
  local mapID = GetTaxiMapID()
  if not mapID then return end
  local ok, list = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
  if not ok or type(list) ~= "table" then return end
  local known = nodes_()
  local unreachable = Enum and Enum.FlightPathState and Enum.FlightPathState.Unreachable or 2
  local count = 0
  for _, n in ipairs(list) do
    if n.state ~= unreachable and n.position and n.name then
      local x, y = n.position:GetXY()
      local pt = worldPoint(mapID, x, y)
      if pt then
        known[n.name] = { c = pt.c, x = pt.x, y = pt.y, m = pt.m, mx = pt.mx, my = pt.my }
        count = count + 1
      end
    end
  end
  return count
end

local function nearestNode(p, sameAsName)
  local best, bestD, bestName
  for name, n in pairs(nodes_()) do
    if name ~= sameAsName then
      local d = dist(p, n)
      if d and (not bestD or d < bestD) then best, bestD, bestName = n, d, name end
    end
  end
  return best, bestD, bestName
end

---------------------------------------------------------------------------------------------
-- Hearthstone: where it's set is recorded when you set it or land from using it.
---------------------------------------------------------------------------------------------

local hearthCast = false

function T.HearthReady()
  if (GetItemCount(HEARTHSTONE) or 0) == 0 then return false end
  local start, duration = NS.API.GetItemCooldown(HEARTHSTONE)
  start, duration = NS.Open(start), NS.Open(duration)
  return not start or start == 0 or (duration or 0) <= 1.5
end

function T.SetHomeHere()
  local p = NS.Core.PlayerPoint()
  if p then
    SwiftLevelerCharDB.home = { c = p.c, x = p.x, y = p.y, m = p.m, mx = p.mx, my = p.my,
      name = GetBindLocation and GetBindLocation() or "your inn" }
  end
end

---------------------------------------------------------------------------------------------
-- Boats, zeppelins, the tram and class teleports.
-- Map positions are the docks and towers; wait is the average wait plus the ride.
---------------------------------------------------------------------------------------------

local TRANSPORTS = {
  { kind = "Zeppelin", faction = "H", a = { 1411, 0.508, 0.136, "Orgrimmar zeppelin tower" }, b = { 1420, 0.607, 0.588, "Undercity zeppelin tower" }, time = 170 },
  { kind = "Zeppelin", faction = "H", a = { 1411, 0.505, 0.124, "Orgrimmar zeppelin tower" }, b = { 1434, 0.314, 0.296, "Grom'gol zeppelin tower" }, time = 170 },
  { kind = "Zeppelin", faction = "H", a = { 1420, 0.617, 0.591, "Undercity zeppelin tower" }, b = { 1434, 0.316, 0.291, "Grom'gol zeppelin tower" }, time = 170 },
  { kind = "Boat", a = { 1413, 0.637, 0.386, "Ratchet docks" }, b = { 1434, 0.259, 0.731, "Booty Bay docks" }, time = 200 },
  { kind = "Boat", faction = "A", a = { 1437, 0.046, 0.571, "Menethil Harbor docks" }, b = { 1445, 0.716, 0.564, "Theramore docks" }, time = 200 },
  { kind = "Boat", faction = "A", a = { 1437, 0.050, 0.635, "Menethil Harbor docks" }, b = { 1439, 0.324, 0.438, "Auberdine docks" }, time = 200 },
  { kind = "Boat", faction = "A", a = { 1439, 0.306, 0.410, "Auberdine docks" }, b = { 1438, 0.549, 0.968, "Rut'theran Village docks" }, time = 150 },
  { kind = "Tram", faction = "A", a = { 1453, 0.690, 0.310, "Deeprun Tram (Stormwind)" }, b = { 1455, 0.766, 0.512, "Deeprun Tram (Ironforge)" }, time = 150 },
}

local TELEPORTS = {
  { spell = 3567, name = "Teleport: Orgrimmar", to = { 1454, 0.47, 0.38 } },
  { spell = 3563, name = "Teleport: Undercity", to = { 1458, 0.85, 0.17 } },
  { spell = 3566, name = "Teleport: Thunder Bluff", to = { 1456, 0.22, 0.17 } },
  { spell = 3561, name = "Teleport: Stormwind", to = { 1453, 0.49, 0.87 } },
  { spell = 3562, name = "Teleport: Ironforge", to = { 1455, 0.25, 0.08 } },
  { spell = 3565, name = "Teleport: Darnassus", to = { 1457, 0.40, 0.82 } },
  { spell = 18960, name = "Teleport: Moonglade", to = { 1450, 0.44, 0.45 } },
}

local transportNodes, teleportNodes

local function buildStatic()
  transportNodes, teleportNodes = {}, {}
  local faction = UnitFactionGroup("player") == "Alliance" and "A" or "H"
  for _, t in ipairs(TRANSPORTS) do
    if not t.faction or t.faction == faction then
      local a = worldPoint(t.a[1], t.a[2], t.a[3])
      local b = worldPoint(t.b[1], t.b[2], t.b[3])
      if a and b then
        a.name, b.name = t.a[4], t.b[4]
        transportNodes[#transportNodes + 1] = { a = a, b = b, kind = t.kind, time = t.time }
      end
    end
  end
  for _, t in ipairs(TELEPORTS) do
    local p = worldPoint(t.to[1], t.to[2], t.to[3])
    if p then teleportNodes[#teleportNodes + 1] = { spell = t.spell, name = t.name, pt = p } end
  end
end

-- The boats, zeppelins and tram for your faction, as { a, b, kind, time } (docks have names).
function T.Transports()
  if not transportNodes then buildStatic() end
  return transportNodes
end

local function spellReady(id)
  if not NS.API.IsSpellKnown(id) then return false end
  local start, duration
  if C_Spell and C_Spell.GetSpellCooldown then
    local info = C_Spell.GetSpellCooldown(id)
    if info then start, duration = info.startTime, info.duration end
  elseif GetSpellCooldown then
    start, duration = GetSpellCooldown(id)
  end
  start, duration = NS.Open(start), NS.Open(duration)
  return not start or start == 0 or (duration or 0) <= 1.5
end

---------------------------------------------------------------------------------------------
-- Best way from A to B: walking plus any mix of flights, boats, zeppelins, the tram, your
-- Hearthstone and class teleports. Shortest times from where you are are worked out once
-- (Dijkstra over the stops), then each destination just adds the last walk.
---------------------------------------------------------------------------------------------

local cache = { key = nil, time = 0, nodes = nil }
function T.ResetCache() cache.key = nil end

local function buildGraph(from, speed)
  if not transportNodes then buildStatic() end
  local nodes = { { pt = from, d = 0, first = nil } }
  local function addNode(pt, tag) nodes[#nodes + 1] = { pt = pt, tag = tag, d = math.huge } return #nodes end
  local fl = {}
  if SwiftLevelerDB.useFlights ~= false then
    for name, n in pairs(nodes_()) do fl[#fl + 1] = addNode(n, { flight = name }) end
  end
  local tr = {}
  if SwiftLevelerDB.useBoats ~= false then
    for _, t in ipairs(transportNodes) do
      local ia = addNode(t.a, { dock = t.a.name })
      local ib = addNode(t.b, { dock = t.b.name })
      tr[#tr + 1] = { ia, ib, t }
    end
  end
  -- Edges besides walking: flights, transports, and from the start the hearth and teleports.
  local extra = {}
  local function edge(i, j, cost, how) extra[i] = extra[i] or {} table.insert(extra[i], { j, cost, how }) end
  for x = 1, #fl do
    for y = 1, #fl do
      if x ~= y then
        local a, b = nodes[fl[x]], nodes[fl[y]]
        local d = dist(a.pt, b.pt)
        if d then edge(fl[x], fl[y], FLY_OVERHEAD + d / FLY_SPEED, { mode = "fly", fromName = a.tag.flight, toName = b.tag.flight, from = a.pt }) end
      end
    end
  end
  for _, t in ipairs(tr) do
    edge(t[1], t[2], t[3].time, { mode = "boat", kind = t[3].kind, fromName = t[3].a.name, toName = t[3].b.name, from = t[3].a })
    edge(t[2], t[1], t[3].time, { mode = "boat", kind = t[3].kind, fromName = t[3].b.name, toName = t[3].a.name, from = t[3].b })
  end
  if SwiftLevelerDB.useHearth ~= false and SwiftLevelerCharDB.home and T.HearthReady() and not T.AtHome(from) then
    local h = addNode(SwiftLevelerCharDB.home, { home = true })
    edge(1, h, HEARTH_CAST, { mode = "hearth" })
  end
  if SwiftLevelerDB.useTeleports ~= false then
    for _, t in ipairs(teleportNodes) do
      if spellReady(t.spell) then
        local i = addNode(t.pt, { teleport = t.name })
        edge(1, i, HEARTH_CAST, { mode = "teleport", spell = t.spell, name = t.name })
      end
    end
  end
  -- Dijkstra (the graph is small: a few dozen stops).
  local done = {}
  nodes[1].d = 0
  for _ = 1, #nodes do
    local u, best = nil, math.huge
    for i, n in ipairs(nodes) do if not done[i] and n.d < best then u, best = i, n.d end end
    if not u then break end
    done[u] = true
    local nu = nodes[u]
    local function relax(v, cost, how)
      local nd = nu.d + cost
      if nd < nodes[v].d then
        nodes[v].d = nd
        -- Remember the first special leg of the trip (what to do first).
        nodes[v].first = nu.first or (how and how.mode ~= "walk" and how) or nil
      end
    end
    for v, nv in ipairs(nodes) do
      if not done[v] then
        local d = dist(nu.pt, nv.pt)
        if d then relax(v, d / speed) end
      end
    end
    for _, e in ipairs(extra[u] or {}) do if not done[e[1]] then relax(e[1], e[2], e[3]) end end
  end
  return nodes
end

-- Already at (or right by) your hearthstone's inn: hearthing home gains nothing. By distance,
-- and by name too (in a city the map position can be off from where the inn was saved).
function T.AtHome(from)
  local home = SwiftLevelerCharDB.home
  if not home then return false end
  local d = from and dist(from, home)
  if d and d < 500 then return true end
  local bind = GetBindLocation and GetBindLocation()
  if bind and bind ~= "" then
    for _, f in ipairs({ GetRealZoneText, GetZoneText, GetSubZoneText, GetMinimapZoneText }) do
      local ok, z = pcall(f)
      if ok and z and z ~= "" and (z == bind or bind:find(z, 1, true) or z:find(bind, 1, true)) then return true end
    end
  end
  return false
end

function T.Best(from, to, speed)
  speed = speed or 7
  if not from or not to then return math.huge, "walk" end
  local key = ("%d:%d:%d:%s"):format(from.c or 0, math.floor((from.x or 0) / 20), math.floor((from.y or 0) / 20), speed)
  if cache.key ~= key or GetTime() - cache.time > 5 then
    cache.key, cache.time, cache.nodes = key, GetTime(), buildGraph(from, speed)
  end
  local walk = dist(from, to)
  local best, how = walk and walk / speed or math.huge, nil
  for i = 2, #cache.nodes do
    local n = cache.nodes[i]
    if n.d < best then
      local d = dist(n.pt, to)
      if d then
        local t = n.d + d / speed
        if t < best then best, how = t, n.first end
      end
    end
  end
  -- Only suggest something special when it clearly beats walking.
  if how and walk and walk / speed < best / 0.85 then how = nil best = walk / speed end
  if how and how.mode == "hearth" and walk and best + 60 > walk / speed then how = nil best = walk / speed end
  if not how then return best, "walk", nil end
  if how.mode == "hearth" then return best, "hearth", { home = SwiftLevelerCharDB.home } end
  return best, how.mode, how
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("TAXIMAP_OPENED")
ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
pcall(ev.RegisterEvent, ev, "HEARTHSTONE_BOUND")
pcall(ev.RegisterEvent, ev, "CONFIRM_BINDER")
ev:SetScript("OnEvent", function(_, event, unit, _, spellID)
  if not SwiftLevelerCharDB then return end
  if event == "TAXIMAP_OPENED" then
    local n = T.RecordTaxiMap()
    if n and n > 0 then T.ResetCache() NS.Core.Replan(true) end
  elseif event == "HEARTHSTONE_BOUND" or event == "CONFIRM_BINDER" then
    C_Timer.After(1, T.SetHomeHere)
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if unit == "player" and (spellID == 8690 or spellID == 556) then hearthCast = true end
  elseif hearthCast then
    hearthCast = false
    C_Timer.After(2, function()
      T.SetHomeHere()
      NS.Core.Replan(true)
    end)
  end
end)
