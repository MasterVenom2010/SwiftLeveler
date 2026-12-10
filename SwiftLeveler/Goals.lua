-- Swift Leveler: goals that tick off by themselves, for guides made of places (mount and pet
-- guides, exploration, community guides): get there, kill so many, loot so many, visit the
-- trainer, reach a skill, a reputation, an amount of gold or a level.

local ADDON, NS = ...
local G = {}
NS.Goals = G

G.kills = {}        -- npc id -> kills this session
G.trainedAt = 0     -- GetTime() of the last trainer visit

local STANDINGS = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }

local function money(c)
  local g = math.floor(c / 10000)
  return g > 0 and (g .. "g") or (math.floor(c / 100) .. "s")
end

local function standing(faction)
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local d = C_Reputation.GetFactionDataByID(faction)
    if d then return d.reaction, d.name end
  end
  if GetFactionInfoByID then
    local name, _, standingID = GetFactionInfoByID(faction)
    return standingID, name
  end
end

local function profRank(name)
  for _, p in ipairs(NS.API.GetProfessions()) do if p.name == name then return p.rank end end
  return 0
end

-- Start a goal (remembers counts when it begins).
G.session = tostring(time()) .. tostring(math.random(1000000))
function G.Begin(goal)
  if not goal or (goal.started and goal.session == G.session) then return end
  goal.started, goal.session = GetTime(), G.session
  if goal.type == "kill" then goal.base = G.kills[goal.npc] or 0 end
end

-- done, progress text
function G.Check(goal)
  if not goal then return false end
  G.Begin(goal)
  local t = goal.type
  if t == "kill" then
    local n = (G.kills[goal.npc] or 0) - (goal.base or 0)
    local name = NS.Planner.get(select(2, NS.Planner.Entities()), goal.npc, "name") or "enemies"
    return n >= goal.count, ("Kill %s: %d/%d"):format(name, math.min(n, goal.count), goal.count)
  elseif t == "handin" then
    -- done once none of these quests is in your log any more
    local log = NS.Core.state and NS.Core.state.log or {}
    local left = 0
    for _, q in ipairs(goal.quests or {}) do if log[q] then left = left + 1 end end
    return left == 0, ("Hand in %d finished quest%s here"):format(left, left == 1 and "" or "s")
  elseif t == "loot" then
    local n = NS.API.GetItemCount(goal.item) or 0
    local name = GetItemInfo(goal.item) or NS.Planner.get(select(4, NS.Planner.Entities()), goal.item, "name") or "items"
    return n >= goal.count, ("Get %s: %d/%d"):format(name, math.min(n, goal.count), goal.count)
  elseif t == "train" then
    return G.trainedAt > goal.started, "Talk to the trainer and learn it"
  elseif t == "skill" then
    local r = profRank(goal.prof)
    return r >= goal.level, ("%s skill: %d/%d"):format(goal.prof, r, goal.level)
  elseif t == "rep" then
    local s, name = standing(goal.faction)
    return (s or 0) >= goal.standing, ("%s: reach %s"):format(name or "Reputation", STANDINGS[goal.standing] or "?")
  elseif t == "gold" then
    return GetMoney() >= goal.amount, ("Have %s (you have %s)"):format(money(goal.amount), money(GetMoney()))
  elseif t == "level" then
    return UnitLevel("player") >= goal.level, ("Reach level %d"):format(goal.level)
  elseif t == "item" then
    -- have the item (bought, looted or rewarded)
    local n = NS.API.GetItemCount(goal.item) or 0
    return n > 0, "Get " .. (GetItemInfo(goal.item) or goal.label or "it")
  end
  return false
end

-- A goal from a guide pack's point: kill/loot/train/skill/rep/gold/level fields.
function G.FromSpec(p)
  if p.kill then return { type = "kill", npc = p.kill, count = p.count or 1 } end
  if p.loot then return { type = "loot", item = p.loot, count = p.count or 1 } end
  if p.train then return { type = "train" } end
  if p.skill then return { type = "skill", prof = p.skill[1], level = p.skill[2] } end
  if p.rep then return { type = "rep", faction = p.rep[1], standing = p.rep[2] } end
  if p.gold then return { type = "gold", amount = p.gold } end
  if p.level then return { type = "level", level = p.level } end
  return nil
end

local ev = CreateFrame("Frame")
-- This client keeps the combat log from addons (registering it is forbidden and counts as an
-- error), so kills are counted from your target dying instead.
ev:RegisterEvent("UNIT_HEALTH")
ev:RegisterEvent("TRAINER_CLOSED")
ev:RegisterEvent("TRAINER_SHOW")
local counted = {}
ev:SetScript("OnEvent", function(_, event, unit)
  if event == "UNIT_HEALTH" then
    if unit ~= "target" or not NS.Open(UnitExists("target")) or not NS.Open(UnitIsDead("target")) or NS.Open(UnitIsPlayer("target")) then return end
    if UnitIsTapDenied and NS.Open(UnitIsTapDenied("target")) then return end
    local guid = UnitGUID("target")
    if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) or counted[guid] then return end
    counted[guid] = true
    local kind, _, _, _, _, id = strsplit("-", guid)
    id = tonumber(id)
    if kind == "Creature" and id then G.kills[id] = (G.kills[id] or 0) + 1 end
  elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    if not CombatLogGetCurrentEventInfo then return end
    local ok, _, sub, _, srcGUID, _, _, _, destGUID = pcall(CombatLogGetCurrentEventInfo)
    if not ok or sub ~= "PARTY_KILL" then return end
    if srcGUID ~= UnitGUID("player") and not (UnitInParty and destGUID) then return end
    if type(destGUID) ~= "string" or (issecretvalue and issecretvalue(destGUID)) then return end
    local kind, _, _, _, _, id = strsplit("-", destGUID)
    id = tonumber(id)
    if kind == "Creature" and id then G.kills[id] = (G.kills[id] or 0) + 1 end
  else
    G.trainedAt = GetTime()
  end
end)
