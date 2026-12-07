-- Swift Leveler Nav: which walks are safe for the player.
-- Copyright (C) 2026 soul3ater_. GPL-3.0-or-later (see LICENSE).
--
-- The router asks a policy whether a stretch of walk may be used (Routing/Path.lua, Safe.setup).
-- This one keeps you out of the other faction's towns and camps: the map data lists each
-- settlement as a set of disks (SwiftLevelerPathData[map].hubs), and a stretch that crosses a
-- disk of a settlement of the other side is refused. A settlement that holds the start or the
-- goal of the walk is allowed, so a quest inside one can still be reached.

local Policy = {}
SwiftLeveler_NavPolicy = Policy

local CELL = 200 -- yd, size of the lookup buckets
local index = {}  -- map -> { [bucketKey] = { disk, ... } }, disks: { x, y, r, side, name, hub }
local exempt = {} -- map -> { [hub] = true } for the current walk's ends

local function key(bx, by) return bx * 65536 + by end

local function build(map)
  local D = SwiftLevelerPathData and SwiftLevelerPathData[map]
  local hubs = D and D.hubs
  local buckets = {}
  if type(hubs) == "table" then
    for _, hub in ipairs(hubs) do
      if hub.side and type(hub.disks) == "table" then
        for _, d in ipairs(hub.disks) do
          local disk = { x = d[1], y = d[2], r = d[3] or 25, side = hub.side, name = hub.name, hub = hub }
          local x0, x1 = math.floor((disk.x - disk.r) / CELL), math.floor((disk.x + disk.r) / CELL)
          local y0, y1 = math.floor((disk.y - disk.r) / CELL), math.floor((disk.y + disk.r) / CELL)
          for bx = x0, x1 do
            for by = y0, y1 do
              local k = key(bx, by)
              local list = buckets[k]
              if not list then list = {} buckets[k] = list end
              list[#list + 1] = disk
            end
          end
        end
      end
    end
  end
  index[map] = buckets
  return buckets
end

local function bucketsOf(map) return index[map] or build(map) end

-- Squared distance from point (px, py) to the segment (x, y)-(X, Y).
local function segDist2(px, py, x, y, X, Y)
  local dx, dy = X - x, Y - y
  local L2 = dx * dx + dy * dy
  local t = L2 > 0 and ((px - x) * dx + (py - y) * dy) / L2 or 0
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  local ex, ey = x + dx * t - px, y + dy * t - py
  return ex * ex + ey * ey
end

local function hubsAt(map, x, y)
  local found = {}
  local list = bucketsOf(map)[key(math.floor(x / CELL), math.floor(y / CELL))]
  if list then
    for _, d in ipairs(list) do
      local ex, ey = x - d.x, y - d.y
      if ex * ex + ey * ey <= d.r * d.r then found[d.hub] = true end
    end
  end
  return found
end

-- Called before a walk is searched: settlements around its two ends are allowed for it.
function Policy.SetEnds(map, from, to)
  local ex = {}
  if from then for h in pairs(hubsAt(map, from.x, from.y)) do ex[h] = true end end
  if to then for h in pairs(hubsAt(map, to.x, to.y)) do ex[h] = true end end
  exempt[map] = ex
end

-- The settlement's name when the stretch crosses one of the other side's, else nil.
local function Blocked(map, x, y, X, Y, profile)
  if profile ~= "Horde" and profile ~= "Alliance" then return nil end
  if Policy.enabled == false then return nil end
  local buckets = bucketsOf(map)
  local ex = exempt[map]
  local bx0, bx1 = math.floor(math.min(x, X) / CELL), math.floor(math.max(x, X) / CELL)
  local by0, by1 = math.floor(math.min(y, Y) / CELL), math.floor(math.max(y, Y) / CELL)
  for bx = bx0, bx1 do
    for by = by0, by1 do
      local list = buckets[key(bx, by)]
      if list then
        for _, d in ipairs(list) do
          if d.side ~= profile and not (ex and ex[d.hub]) and segDist2(d.x, d.y, x, y, X, Y) <= d.r * d.r then
            return d.name or "hostile settlement"
          end
        end
      end
    end
  end
  return nil
end

Policy.danger = { Blocked = Blocked }
