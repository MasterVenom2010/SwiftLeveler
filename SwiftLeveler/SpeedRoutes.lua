-- Swift Leveler: speed routes. One fixed route per start race, found offline by Swift Leveler's
-- route simulator (tools/speedsim): it plays many complete routes through on the real map, with a
-- time model for walking, fighting, flights, zeppelins and the Hearthstone, and keeps the fastest.
-- The hours are the model's estimate, not a measured time.
--
-- The route data itself is in SpeedRouteData.lua (generated: do not edit by hand). Following a
-- route uses the normal guide follower: steps your character can't do are passed over, and when
-- the route is done (or you leave it) the live planner carries on.

local ADDON, NS = ...
local S = {}
NS.SpeedRoutes = S

local GOLD, GRAY, GREEN = "|cffffd100", "|cff8899aa", "|cff33ff66"

local function key(raceID) return "speed:" .. raceID end

-- Put the route for your race among your guides (on every login: a new version replaces the old).
function S.Install()
  local data = NS.SpeedRouteData
  if not data or not SwiftLevelerDB then return end
  SwiftLevelerDB.routes = SwiftLevelerDB.routes or {}
  local _, _, raceID = UnitRace("player")
  local r = raceID and data[raceID]
  if not r then return end
  local steps = {}
  for i, s in ipairs(r.steps) do steps[i] = { s[1], s[2], s[3] } end
  SwiftLevelerDB.routes[key(raceID)] = { name = r.name, race = raceID, speed = true, shipped = true,
    from = r.from, to = r.to, steps = steps, hours = r.hours }
end

function S.For(raceID)
  local data = NS.SpeedRouteData
  return data and data[raceID], key(raceID)
end

-- Follow it from where you are: the first step planned at your level (a level 24 character starts
-- with the route's level 24 part, not back in the starting zone).
function S.Follow(k)
  local r = SwiftLevelerDB.routes and SwiftLevelerDB.routes[k]
  if not r then return end
  NS.Core.SetRoute(k)
  local lvl = UnitLevel and UnitLevel("player") or 1
  local start = 1
  for i, s in ipairs(r.steps) do
    if (s[3] or 0) >= lvl then start = i break end
    start = i
  end
  local c = SwiftLevelerCharDB
  if c and c.route and c.route.key == k and start > 1 then
    c.route.i = start
    NS.Core.current = nil
    NS.Core.Replan(true)
  end
end

-- The Guides page row.
function S.Into(items)
  local _, _, raceID = UnitRace("player")
  local r, k = S.For(raceID or 0)
  if not r then return end
  local c = SwiftLevelerCharDB or {}
  local on = c.route and c.route.key == k
  items[#items + 1] = { text = GOLD .. "Speed route|r  " .. GRAY .. ("levels %d-%d|r"):format(r.from, r.to),
    right = on and (GREEN .. "following|r") or (GRAY .. ("~%d h (estimate)|r"):format(r.hours or 0)),
    tip = ("The fastest whole route from level %d to %d we found for your race, by playing many complete routes "
      .. "through on the real map and keeping the quickest (%d quests). The hours are the model's estimate, "
      .. "not a measured time. Steps you can't do are passed over; when you're off the route, the live "
      .. "planner gets you going again."):format(r.from, r.to, r.quests or 0),
    onClick = function()
      S.Install()
      S.Follow(k)
      if NS.Hub and NS.Hub.Refresh then NS.Hub.Refresh() end
    end }
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() pcall(S.Install) end)
