-- Swift Leveler: glowing markers over enemies you still need to kill or loot,
-- and glowing dots on the world map where your quest objectives are.

local ADDON, NS = ...
local M = {}
NS.Markers = M

local MEDIA = "Interface\\AddOns\\SwiftLeveler\\media\\"
local KILL_COLOR = { 1, 0.28, 0.15 }
local LOOT_COLOR = { 1, 0.82, 0.2 }

local targets = {}   -- npcID -> { kind = "kill"|"loot", quest = id, label = text, progress = "3/10" }
local neededItems = {} -- itemID -> { quest = id, label = text }
-- From your RestedXP guide's current steps (RXPBridge.lua): enemies to kill or loot that the
-- quest log doesn't name, such as an item that starts a quest. By NPC ID, or by name.
local guideTargets, guideNames = {}, {}
function M.SetGuideTargets(byId, byName)
  local changed = false
  local function same(a, b)
    for k, v in pairs(a) do local w = b[k] if not w or w.kind ~= v.kind or w.progress ~= v.progress then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
  end
  byId, byName = byId or {}, byName or {}
  if not same(byId, guideTargets) or not same(byName, guideNames) then changed = true end
  guideTargets, guideNames = byId, byName
  if changed then M.RefreshAll() end
end
function M.Target(npcID) return npcID and (targets[npcID] or guideTargets[npcID]) end
function M.NeededItem(itemID) return itemID and neededItems[itemID] end
local markers = {}   -- unit token -> marker frame
local pool = {}

---------------------------------------------------------------------------------------------
-- Which enemies count for your quests
---------------------------------------------------------------------------------------------

local function findOpen(name, open)
  if not name or not open then return nil end
  local lname = name:lower()
  for _, t in ipairs(open) do
    if t:lower():find(lname, 1, true) then return t end
  end
  return nil
end

local function progressOf(text)
  if not text then return nil end
  local a, b = text:match("(%d+)%s*/%s*(%d+)")
  if a then return a .. "/" .. b end
  return nil
end

function M.Rebuild(state)
  wipe(targets)
  wipe(neededItems)
  local P = NS.Planner
  local QDB, NDB, _, IDB = P.Entities()
  if not QDB then return end
  local get = P.get
  for id, entry in pairs(state.log) do
    if not entry.complete and not entry.failed and not state.ignored[id] then
      local obj = get(QDB, id, "objectives")
      local open = entry.open or {}
      if type(obj) == "table" then
        local candidates = {}
        local anyMatch = false
        local function add(npc, kind, name)
          local text = findOpen(name, open)
          if text then anyMatch = true end
          candidates[#candidates + 1] = { npc = npc, kind = kind, name = name, text = text }
        end
        if type(obj[1]) == "table" then
          for _, c in pairs(obj[1]) do
            if type(c) == "table" and c[1] then add(c[1], "kill", get(NDB, c[1], "name")) end
          end
        end
        if type(obj[3]) == "table" then
          for _, it in pairs(obj[3]) do
            if type(it) == "table" and it[1] then
              local itemName = get(IDB, it[1], "name")
              neededItems[it[1]] = { quest = id, label = itemName, progress = progressOf(findOpen(itemName, open)) }
              local drops = get(IDB, it[1], "npcDrops")
              if type(drops) == "table" then
                for _, npc in pairs(drops) do add(npc, "loot", itemName) end
              end
            end
          end
        end
        if type(obj[5]) == "table" then
          for _, kc in pairs(obj[5]) do
            if type(kc) == "table" and type(kc[1]) == "table" then
              local label = kc[3] or (kc[2] and get(NDB, kc[2], "name"))
              for _, npc in pairs(kc[1]) do add(npc, "kill", label) end
            end
          end
        end
        for _, c in ipairs(candidates) do
          -- When the log text names some objectives, only mark the ones still open.
          if c.text or not anyMatch then
            local prev = targets[c.npc]
            if not prev or (prev.kind == "loot" and c.kind == "kill") then
              targets[c.npc] = { kind = c.kind, quest = id, label = c.name, progress = progressOf(c.text) }
            end
          end
        end
      end
    end
  end
  M.RefreshAll()
  M.RefreshMap()
end

---------------------------------------------------------------------------------------------
-- Nameplate markers
---------------------------------------------------------------------------------------------

local function isSecret(v)
  return issecretvalue and issecretvalue(v)
end

local function npcIDFor(unit)
  local ok, guid = pcall(UnitGUID, unit)
  if not ok or not guid or isSecret(guid) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end

-- Backup when the unit ID is hidden: the game's own tooltip lists open quest objectives.
local function tooltipObjective(unit)
  if not C_TooltipInfo or not C_TooltipInfo.GetUnit or not Enum or not Enum.TooltipDataLineType then return nil end
  local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
  if not ok or not data or not data.lines then return nil end
  for _, line in ipairs(data.lines) do
    if not isSecret(line.type) and line.type == Enum.TooltipDataLineType.QuestObjective and not isSecret(line.completed) and line.completed == false then
      local text = line.leftText
      if text and not isSecret(text) then
        return { kind = text:find("slain") and "kill" or "loot", progress = progressOf(text) }
      end
    end
  end
  return nil
end

local function newMarker()
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(64, 64)
  f:SetFrameStrata("MEDIUM")
  f:EnableMouse(false)

  local glow = f:CreateTexture(nil, "BACKGROUND")
  glow:SetTexture(MEDIA .. "glow")
  glow:SetPoint("CENTER")
  glow:SetSize(120, 120)
  glow:SetBlendMode("ADD")
  f.glow = glow

  local rays = f:CreateTexture(nil, "BORDER")
  rays:SetTexture(MEDIA .. "rays")
  rays:SetPoint("CENTER")
  rays:SetSize(110, 110)
  rays:SetBlendMode("ADD")
  f.rays = rays

  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("CENTER")
  icon:SetSize(46, 46)
  f.icon = icon

  local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  text:SetPoint("TOP", icon, "BOTTOM", 0, -1)
  text:SetShadowOffset(1, -1)
  f.text = text

  -- Spinning rays
  local spin = rays:CreateAnimationGroup()
  local rot = spin:CreateAnimation("Rotation")
  rot:SetDegrees(-360)
  rot:SetDuration(6)
  spin:SetLooping("REPEAT")
  spin:Play()

  -- Pulsing glow
  local pulse = glow:CreateAnimationGroup()
  local a1 = pulse:CreateAnimation("Alpha")
  a1:SetFromAlpha(0.55) a1:SetToAlpha(1) a1:SetDuration(0.7) a1:SetSmoothing("IN_OUT")
  pulse:SetLooping("BOUNCE")
  pulse:Play()

  -- Gentle bob
  local bob = f:CreateAnimationGroup()
  local tr = bob:CreateAnimation("Translation")
  tr:SetOffset(0, 8) tr:SetDuration(0.7) tr:SetSmoothing("IN_OUT")
  bob:SetLooping("BOUNCE")
  bob:Play()
  return f
end

local function release(unit)
  local f = markers[unit]
  if f then
    if rawget(f, "giver") then
      f.giver = nil
      local mk = rawget(f, "mark")
      if mk then mk:Hide() end
      f.glow:SetSize(120, 120)
    end
    f:Hide()
    f:ClearAllPoints()
    markers[unit] = nil
    pool[#pool + 1] = f
  end
end

---------------------------------------------------------------------------------------------
-- The quest giver you're heading to: a big red glowing "!" (or "?" to hand in) over them.
-- Friendly NPC name plates are switched on while you're close, so the marker has somewhere to
-- sit, and switched back to how you had them when you leave.
---------------------------------------------------------------------------------------------

local GIVER_COLOR = { 1, 0.15, 0.1 }

-- The NPC the current step wants you to talk to: its id (when known) and name.
-- The quest's own givers (to take it) or finishers (to hand it in), from the quest data: for
-- guide steps that don't name the NPC (the built-in guide, RestedXP).
local function questNpcs(qid, kind)
  local P = NS.Planner
  if not (qid and P and P.Entities and P.get) then return nil end
  local QDB = P.Entities()
  if not QDB then return nil end
  local by = P.get(QDB, qid, kind == "turnin" and "finishedBy" or "startedBy")
  if type(by) ~= "table" or type(by[1]) ~= "table" then return nil end
  local set, any = {}, false
  for _, npc in pairs(by[1]) do set[npc] = true any = true end
  return any and set or nil
end

local function giverWanted()
  local cur = NS.Core and NS.Core.current
  if not cur or (cur.kind ~= "pickup" and cur.kind ~= "turnin") then return nil end
  local pt = cur.target and cur.target.pt
  local id = pt and pt.hk == "n" and pt.hid or nil
  local name = cur.target and cur.target.label
  if name then name = name:gsub("^Flight master: ", "") end
  local ids = not id and questNpcs(cur.id, cur.kind) or nil
  if not (pt or id or ids) then return nil end
  return id, name, cur.kind, pt, ids
end

local function isGiver(unit)
  local id, name, kind, _, ids = giverWanted()
  if not kind then return nil end
  local npc = npcIDFor(unit)
  if id and npc then return npc == id and kind or nil end
  if ids and npc then return ids[npc] and kind or nil end
  local ok, uname = pcall(UnitName, unit)
  if ok and uname and not isSecret(uname) and name and uname == name then return kind end
  return nil
end

local function showGiver(unit, kind)
  local plate = C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then return end
  local f = table.remove(pool) or newMarker()
  local ok = pcall(f.SetPoint, f, "BOTTOM", plate, "TOP", 0, 18)
  if not ok then pool[#pool + 1] = f return end
  local c = GIVER_COLOR
  f.icon:SetTexture(nil)
  if not rawget(f, "mark") then
    f.mark = f:CreateFontString(nil, "OVERLAY")
    f.mark:SetFont("Fonts\\FRIZQT__.TTF", 52, "THICKOUTLINE")
    f.mark:SetPoint("CENTER", 0, 2)
  end
  f.mark:SetText(kind == "turnin" and "?" or "!")
  f.mark:SetTextColor(c[1], c[2], c[3])
  f.mark:Show()
  f.glow:SetVertexColor(c[1], c[2], c[3])
  f.rays:SetVertexColor(c[1], c[2], c[3])
  f.glow:SetSize(150, 150)
  f.text:SetText(kind == "turnin" and "Hand in" or "Quest")
  f.text:SetTextColor(1, 0.35, 0.3)
  f:SetScale((SwiftLevelerDB.markerScale or 1) * 1.1)
  f:Show()
  f.giver = true
  markers[unit] = f
end

local function show(unit)
  release(unit)
  if not SwiftLevelerDB.markers then return end
  if SwiftLevelerDB.giverMarker ~= false and not NS.Open(UnitCanAttack("player", unit)) then
    local kind = isGiver(unit)
    if kind then showGiver(unit, kind) end
    return
  end
  if not NS.Open(UnitCanAttack("player", unit)) or NS.Open(UnitIsDead(unit)) then return end
  local plate = C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then return end
  local npc = npcIDFor(unit)
  local t = npc and (targets[npc] or guideTargets[npc])
  if not t and next(guideNames) then
    local okN, nm = pcall(UnitName, unit)
    if okN and nm and not isSecret(nm) then t = guideNames[nm] end
  end
  if not t and not npc then t = tooltipObjective(unit) end
  if not t then return end
  local f = table.remove(pool) or newMarker()
  local ok = pcall(f.SetPoint, f, "BOTTOM", plate, "TOP", 0, 24)
  if not ok then pool[#pool + 1] = f return end
  local c = t.kind == "kill" and KILL_COLOR or LOOT_COLOR
  f.icon:SetTexture(MEDIA .. (t.kind == "kill" and "kill" or "loot"))
  f.icon:SetVertexColor(c[1], c[2], c[3])
  f.glow:SetVertexColor(c[1], c[2], c[3])
  f.rays:SetVertexColor(c[1], c[2], c[3])
  f.text:SetText(t.progress or "")
  f.text:SetTextColor(c[1], c[2], c[3])
  f:SetScale(SwiftLevelerDB.markerScale or 1)
  f:Show()
  markers[unit] = f
end

function M.RefreshAll()
  for unit in pairs(markers) do release(unit) end
  if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
  for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit then show(unit) end
  end
end

---------------------------------------------------------------------------------------------
-- Seeing quest enemies from far away
---------------------------------------------------------------------------------------------

local FAR = { nameplateMaxDistance = "60", nameplateShowEnemies = "1" }

function M.ApplyFar()
  if InCombatLockdown() then M.pendingFar = true return end
  M.pendingFar = nil
  local db = SwiftLevelerDB
  if db.far then
    db.savedCVars = db.savedCVars or {}
    for k, v in pairs(FAR) do
      local cur = C_CVar.GetCVar(k)
      if cur and db.savedCVars[k] == nil then db.savedCVars[k] = cur end
      pcall(C_CVar.SetCVar, k, v)
    end
  elseif db.savedCVars then
    for k, v in pairs(db.savedCVars) do pcall(C_CVar.SetCVar, k, v) end
    db.savedCVars = nil
  end
end

---------------------------------------------------------------------------------------------
-- World map: glowing dots where your objectives are
---------------------------------------------------------------------------------------------

local dots, usedDots = {}, 0

local function getDot(canvas)
  usedDots = usedDots + 1
  local d = dots[usedDots]
  if not d then
    d = CreateFrame("Frame", nil, canvas)
    d:SetSize(14, 14)
    local glow = d:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(MEDIA .. "glow")
    glow:SetPoint("CENTER")
    glow:SetSize(30, 30)
    glow:SetBlendMode("ADD")
    d.glow = glow
    local t = d:CreateTexture(nil, "ARTWORK")
    t:SetTexture(MEDIA .. "dot")
    t:SetAllPoints()
    d.tex = t
    dots[usedDots] = d
  end
  d:SetParent(canvas)
  d:SetFrameLevel(canvas:GetFrameLevel() + 2000)
  return d
end

function M.RefreshMap()
  usedDots = 0
  for _, d in ipairs(dots) do d:Hide() end
  if not SwiftLevelerDB.mapDots or not WorldMapFrame or not WorldMapFrame:IsShown() then return end
  local mapID = WorldMapFrame:GetMapID()
  local canvas = WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  if not mapID or not canvas then return end
  local w, h = canvas:GetWidth(), canvas:GetHeight()
  local state = NS.Core.state
  local cur = NS.Core.current
  for id, entry in pairs(state.log or {}) do
    if not entry.complete and not entry.failed then
      local pts = NS.Planner.objectivePoints(id, entry.open)
      local isCurrent = cur and cur.id == id
      local step = math.max(1, math.floor(#pts / 80))
      for i = 1, #pts, step do
        local pt = pts[i].pt
        if pt.m == mapID then
          local d = getDot(canvas)
          d:ClearAllPoints()
          d:SetPoint("CENTER", canvas, "TOPLEFT", pt.mx * w, -pt.my * h)
          local c = isCurrent and KILL_COLOR or LOOT_COLOR
          d.tex:SetVertexColor(c[1], c[2], c[3])
          d.glow:SetVertexColor(c[1], c[2], c[3])
          d:SetScale(isCurrent and 1.4 or 1)
          d:Show()
        end
      end
    end
  end
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------

-- Friendly NPC name plates while you're near the quest giver (out of combat only).
local plateCVar, savedPlate, lastGiver
local function wantFriendlyPlates(on)
  if InCombatLockdown() or not C_CVar then return end
  plateCVar = plateCVar or (C_CVar.GetCVar("nameplateShowFriendlyNPCs") and "nameplateShowFriendlyNPCs")
    or (C_CVar.GetCVar("nameplateShowFriends") and "nameplateShowFriends")
  if not plateCVar then return end
  local db = SwiftLevelerDB
  if on then
    if db.savedFriendPlates == nil then
      db.savedFriendPlates = C_CVar.GetCVar(plateCVar) or "0"
      if db.savedFriendPlates ~= "1" then pcall(C_CVar.SetCVar, plateCVar, "1") end
    end
  elseif db.savedFriendPlates ~= nil then
    if db.savedFriendPlates ~= "1" then pcall(C_CVar.SetCVar, plateCVar, db.savedFriendPlates) end
    db.savedFriendPlates = nil
  end
end

local giverTick = CreateFrame("Frame")
local acc = 0
giverTick:SetScript("OnUpdate", NS.Guard("markers", function(_, e)
  acc = acc + e
  if acc < 0.5 then return end
  acc = 0
  if not SwiftLevelerDB or not NS.Core then return end
  local id, name, kind, pt = giverWanted()
  local cur = NS.Core.current
  local key = kind and (tostring(id) .. ":" .. tostring(name) .. ":" .. tostring(cur and cur.id)) or nil
  local near = false
  if kind and pt and SwiftLevelerDB.giverMarker ~= false and SwiftLevelerDB.markers then
    local here = NS.Core.LivePos and NS.Core.LivePos()
    local d = here and NS.Planner.dist(here, pt)
    near = d ~= nil and d < 90
  end
  wantFriendlyPlates(near)
  -- the step changed: put the marker on the new quest giver
  if key ~= lastGiver then
    lastGiver = key
    M.RefreshAll()
  end
end, 1.5))

local ev = CreateFrame("Frame")
ev:RegisterEvent("NAME_PLATE_UNIT_ADDED")
ev:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
ev:RegisterEvent("UNIT_FLAGS")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, unit)
  if not SwiftLevelerDB then return end
  if event == "NAME_PLATE_UNIT_ADDED" then
    show(unit)
  elseif event == "NAME_PLATE_UNIT_REMOVED" then
    release(unit)
  elseif event == "UNIT_FLAGS" then
    if unit and markers[unit] and NS.Open(UnitIsDead(unit)) then release(unit) end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if M.pendingFar then M.ApplyFar() end
    lastGiver = nil
  end
end)

function M.Init()
  M.ApplyFar()
  if WorldMapFrame then
    WorldMapFrame:HookScript("OnShow", function() C_Timer.After(0, M.RefreshMap) end)
    if WorldMapFrame.OnMapChanged then
      hooksecurefunc(WorldMapFrame, "OnMapChanged", function() M.RefreshMap() end)
    end
  end
end

function M.ActiveCount()
  local n = 0
  for _ in pairs(markers) do n = n + 1 end
  return n
end
