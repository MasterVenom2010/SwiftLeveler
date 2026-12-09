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
    from = r.from, to = r.to, steps = steps, hours = r.hours, sections = r.sections, levelHours = r.levelHours }
end

function S.For(raceID)
  local data = NS.SpeedRouteData
  return data and data[raceID], key(raceID)
end

-- Follow it from where you are: the first step planned at your level (a level 24 character starts
-- with the route's level 24 part, not back in the starting zone).
-- The first step planned at your level (or the last one, past the route's end).
local function stepForLevel(r, lvl)
  -- Polestar's route: the start of the first zone guide made for your level (so a zone you're
  -- part way through is finished, not skipped); steps you've done are passed over as you go.
  -- The guide for your level is the first that starts at or below it and still goes past it
  -- (at 25: The Barrens (24-27), not Hillsbrad (23-25), which ends at 25). At the very top,
  -- the last guide that reaches your level.
  if r.polestar and r.sections then
    for _, sec in ipairs(r.sections) do
      if (sec.from or 0) <= lvl and (sec.to or 0) > lvl then return sec.i end
    end
    local last
    for _, sec in ipairs(r.sections) do if (sec.to or 0) >= lvl then last = last or sec.i end end
    if last then return last end
  end
  local start = 1
  for i, s in ipairs(r.steps) do
    if (s[3] or 0) >= lvl then return i end
    start = i
  end
  return start
end

function S.StartFor(r) return stepForLevel(r, UnitLevel and UnitLevel("player") or 1) end

function S.Follow(k, quiet)
  local r = SwiftLevelerDB.routes and SwiftLevelerDB.routes[k]
  if not r then return end
  if SwiftLevelerCharDB then SwiftLevelerCharDB.speedOff = nil end
  if quiet then
    local c = SwiftLevelerCharDB
    c.route, c.guideList, c.dungeon, c.focus, c.point = { key = k, i = 1 }, nil, nil, nil, nil
  else
    NS.Core.SetRoute(k)
  end
  local lvl = UnitLevel and UnitLevel("player") or 1
  local start = stepForLevel(r, lvl)
  local c = SwiftLevelerCharDB
  if c and c.route and c.route.key == k and start > 1 then
    c.route.i = start
  end
  NS.Core.current = nil
  NS.Core.Replan(true)
end

-- The part of the route you're in, for the guide window and the tracker:
-- "Speed route · Hillsbrad Foothills (26-28)".
function S.Label(route, i)
  local secs = route and route.sections
  local what = (route and route.label) or "Speed route"
  if not secs or #secs == 0 then return what end
  local cur = secs[1]
  for _, sec in ipairs(secs) do
    if sec.i <= (i or 1) then cur = sec else break end
  end
  local lv = cur.from == cur.to and tostring(cur.from) or (cur.from .. "-" .. cur.to)
  return ("%s · %s (%s)"):format(what, cur.zone, lv)
end

-- Automatic: on login and at each level, follow your race's speed route from your level, unless you
-- chose something else (another guide, a dungeon, a quest you picked) or turned it off. While you
-- follow it, a level-up that leaves you ahead of the route moves it on to your level.
function S.Sync()
  local db, c = SwiftLevelerDB, SwiftLevelerCharDB
  if not db or not c or db.speedAuto == false or not NS.Core or not NS.Core.SetRoute then return end
  local _, _, raceID = UnitRace("player")
  -- Polestar's route (its guides, for your race and class) when it's there; else the speed route
  local route, k
  if NS.PolestarGuides and db.polestarRoute ~= false then route, k = NS.PolestarGuides.Build() end
  if route and not c.polestarSwitched then
    -- once: move this character onto the Polestar route from its level
    c.polestarSwitched = true
    c.speedOff = nil
    if not (c.dungeon or c.point) then c.route, c.guideList, c.focus = nil, nil, nil end
  end
  if not route then
    local r, k2 = S.For(raceID or 0)
    if not r then return end
    S.Install()
    k = k2
    route = db.routes and db.routes[k]
    if not route then return end
  end
  local lvl = UnitLevel and UnitLevel("player") or 1
  if lvl >= (route.to or 60) then return end
  if c.route and c.route.key == k then
    local s = route.steps[c.route.i or 1]
    -- behind: the step is 2+ levels under you, or (Polestar) the guide you're in ends at or
    -- below your level; then on to the guide for your level (only ever forward)
    local behind = s and (s[3] or 0) < lvl - 1 and not (route.polestar and c.polestarPinned)
    if route.polestar and NS.PolestarGuides and not c.polestarPinned then
      local sec = NS.PolestarGuides.SectionAt(route, c.route.i or 1)
      if sec and (sec.to or 0) <= lvl then behind = true end
    end
    if behind and stepForLevel(route, lvl) > (c.route.i or 1) then
      c.route.i = stepForLevel(route, lvl)
      if route.polestar and NS.PolestarGuides and NS.Core.msg then
        NS.Core.msg(("On to |cffffd100%s|r, the guide for your level."):format(
          NS.PolestarGuides.GuideLabel(NS.PolestarGuides.SectionAt(route, c.route.i))))
      end
      NS.Core.current = nil
      NS.Core.Replan(true)
    end
    return
  end
  if c.speedOff or c.route or c.guideList or c.dungeon or c.focus or c.point then return end
  S.Follow(k, true)
  if NS.Core.msg and c.route then
    NS.Core.msg(("Following the |cffffd100%s|r. Best route (or /sl best) goes back to the live planner."):format(S.Label(route, c.route.i)))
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
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then pcall(S.Install) end
  -- a moment later: after Swift Leveler has read your quests (and the new level has arrived)
  if C_Timer and C_Timer.After then
    C_Timer.After(e == "PLAYER_LOGIN" and 6 or 1, function() pcall(S.Sync) end)
  else
    pcall(S.Sync)
  end
end)
