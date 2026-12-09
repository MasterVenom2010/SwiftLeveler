-- Swift Leveler: time and pace. How long to the next level and to 60, how you're doing
-- against the speed route's plan, a session timer that sends you to an inn before you stop
-- (so you log out rested), and a summary of your last session.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local SE = {}
NS.Session = SE

-- XP to go from each level to the next (Classic's table; Forever's is the same or close).
local XP_TO_NEXT = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400,
  16000, 17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, 50800,
  54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500, 123200,
  129100, 135100, 141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800 }
SE.XP_TO_NEXT = XP_TO_NEXT

local function msg(t) if NS.Core and NS.Core.msg then NS.Core.msg(t) end end

-- XP from where you are to level 60.
function SE.XPTo60()
  local L = UnitLevel("player") or 1
  if L >= 60 then return 0 end
  local left = (UnitXPMax("player") or 0) - (UnitXP("player") or 0)
  for l = L + 1, 59 do left = left + (XP_TO_NEXT[l] or 0) end
  return left
end

-- Your XP an hour: this session if it's long enough, otherwise your average over time.
function SE.Rate()
  local perHour = NS.Core and NS.Core.XPRate and NS.Core.XPRate()
  if perHour then return perHour, "session" end
  local s = SwiftLevelerCharDB and SwiftLevelerCharDB.xpStats
  if s and (s.secs or 0) > 900 and (s.xp or 0) > 0 then return s.xp / s.secs * 3600, "average" end
end

-- The speed route's plan at your level: XP an hour it expects here.
function SE.PlanRate()
  local cdb = SwiftLevelerCharDB
  local r = cdb and cdb.route and SwiftLevelerDB.routes and SwiftLevelerDB.routes[cdb.route.key]
  local lh = r and r.levelHours
  if not lh then
    local _, _, race = UnitRace("player")
    local d = NS.SpeedRouteData and race and NS.SpeedRouteData[race]
    lh = d and d.levelHours
  end
  local L = UnitLevel("player") or 1
  if not lh or not lh[L] or not lh[L + 1] or lh[L + 1] <= lh[L] then return nil end
  return (XP_TO_NEXT[L] or 0) / (lh[L + 1] - lh[L])
end

local function fmtHours(h)
  if h < 1 then return ("%d min"):format(math.max(1, math.floor(h * 60 + 0.5))) end
  if h < 10 then return ("%.1f h"):format(h) end
  return ("%d h"):format(math.floor(h + 0.5))
end
SE.FmtHours = fmtHours

-- "60 in ~92 h  ·  +8% vs plan" (or nil when there's nothing to say yet)
function SE.PaceText()
  local rate = SE.Rate()
  if not rate or rate <= 0 then return nil end
  local parts = {}
  local to60 = SE.XPTo60()
  local T = NS.Style and NS.Style.T or function(x) return x end
  if to60 > 0 then parts[#parts + 1] = (T("60 in ~%s")):format(fmtHours(to60 / rate)) end
  local plan = SE.PlanRate()
  if plan and plan > 0 then
    local pct = math.floor((rate / plan - 1) * 100 + 0.5)
    if pct >= 3 then parts[#parts + 1] = ("|cff33ff66+%d%% " .. T("vs plan") .. "|r"):format(pct)
    elseif pct <= -3 then parts[#parts + 1] = ("|cffff9955%d%% " .. T("vs plan") .. "|r"):format(pct)
    else parts[#parts + 1] = T("on plan") end
  end
  if #parts == 0 then return nil end
  return table.concat(parts, "  ·  ")
end

---------------------------------------------------------------------------------------------
-- Session timer: "I have N minutes". When it's time, the guide takes you to the nearest inn.
---------------------------------------------------------------------------------------------
local timer = CreateFrame("Frame")
local acc = 0

local function nearestInn()
  local E, P = NS.Extras, NS.Planner
  local pos = NS.Core.state and NS.Core.state.pos
  if not (E and E.inns and P and pos) then return end
  local best, bestT
  for _, id in ipairs(E.inns) do
    for _, p in ipairs(P.npcPoints(id) or {}) do
      local t = NS.Travel and NS.Travel.Best(pos, p.pt, NS.Core.state.speed or 7)
      if not t or t == math.huge then local d = P.dist(pos, p.pt) t = d and d / 7 end
      if t and (not bestT or t < bestT) then best, bestT = p, t end
    end
  end
  return best, bestT
end

function SE.Start(minutes)
  local cdb = SwiftLevelerCharDB
  cdb.sessionEnd = time() + minutes * 60
  cdb.sessionSent = nil
  msg(("Session: %d minutes. Swift Leveler will send you to an inn in time to log out rested."):format(minutes))
  if NS.Cards then NS.Cards.Refresh() end
end
function SE.Stop()
  SwiftLevelerCharDB.sessionEnd, SwiftLevelerCharDB.sessionSent = nil, nil
  msg("Session timer off.")
  if NS.Cards then NS.Cards.Refresh() end
end
function SE.Left()
  local e = SwiftLevelerCharDB and SwiftLevelerCharDB.sessionEnd
  if not e then return nil end
  return math.max(0, e - time())
end

timer:SetScript("OnUpdate", NS.Guard("session", function(_, el)
  acc = acc + el
  if acc < 10 then return end
  acc = 0
  local cdb = SwiftLevelerCharDB
  local left = SE.Left()
  if not left or cdb.sessionSent then return end
  local inn, t = nearestInn()
  if not inn then return end
  if left <= (t or 0) + 120 then
    cdb.sessionSent = true
    msg(("Time to head in: %s is %s away. Log out there to keep earning rested XP."):format(inn.label or "the inn", fmtHours((t or 0) / 3600)))
    NS.Core.GoToPoints(inn.label or "Inn", { { pt = inn.pt, label = inn.label or "Inn" } })
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
  end
end, 1))

function SE.AskStart()
  local S = NS.Style
  S.Prompt("Plan a session", "How many minutes do you have? The guide sends you to an inn in time, so you log out rested.", "60", function(t)
    local n = tonumber(t)
    if n and n >= 5 then SE.Start(math.floor(n)) end
  end)
end

---------------------------------------------------------------------------------------------
-- Session summary: kept at logout, shown at the next login (and on the Home page).
---------------------------------------------------------------------------------------------
local cur = { zones = {} }
local function zoneName() return (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or "?" end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_XP_UPDATE")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:SetScript("OnEvent", function(_, event, a1)
  if event == "PLAYER_LOGIN" then
    cur.start, cur.level, cur.xp, cur.gained, cur.quests = time(), UnitLevel("player"), UnitXP("player"), 0, 0
    local last = SwiftLevelerCharDB.lastSession
    if last and not last.shown then
      last.shown = true
      C_Timer.After(8, function() msg(SE.SummaryText(last)) end)
    end
  elseif event == "PLAYER_XP_UPDATE" then
    local xp = UnitXP("player")
    if cur.xp and xp > cur.xp then
      local d = xp - cur.xp
      cur.gained = (cur.gained or 0) + d
      local z = zoneName()
      cur.zones[z] = (cur.zones[z] or 0) + d
    end
    cur.xp = xp
  elseif event == "PLAYER_LEVEL_UP" then
    -- the bar starts again from 0: count what was left of the old level
    local L = (a1 or UnitLevel("player")) - 1
    local before = cur.xp or 0
    local d = math.max(0, (XP_TO_NEXT[L] or 0) - before)
    cur.gained = (cur.gained or 0) + d
    local z = zoneName()
    cur.zones[z] = (cur.zones[z] or 0) + d
    cur.xp = 0
  elseif event == "QUEST_TURNED_IN" then
    cur.quests = (cur.quests or 0) + 1
  elseif event == "PLAYER_LOGOUT" then
    local secs = time() - (cur.start or time())
    if secs < 300 then return end
    local best, bestXP
    for z, x in pairs(cur.zones) do if not bestXP or x > bestXP then best, bestXP = z, x end end
    SwiftLevelerCharDB.lastSession = { secs = secs, xp = cur.gained or 0, levels = (UnitLevel("player") or 1) - (cur.level or 1),
      quests = cur.quests or 0, best = best, bestXP = bestXP, at = time() }
  end
end)

function SE.SummaryText(s)
  s = s or SwiftLevelerCharDB.lastSession
  if not s then return nil end
  local h = s.secs / 3600
  local rate = h > 0 and s.xp / h or 0
  local t = ("Last session: %s, %s XP (%.1fk an hour), %d quest%s"):format(fmtHours(h), s.xp >= 1000 and ("%.1fk"):format(s.xp / 1000) or tostring(s.xp),
    rate / 1000, s.quests or 0, (s.quests or 0) == 1 and "" or "s")
  if (s.levels or 0) > 0 then t = t .. (", %d level%s"):format(s.levels, s.levels == 1 and "" or "s") end
  if s.best then t = t .. (". Best zone: %s"):format(s.best) end
  return t .. "."
end
