-- Swift Leveler: dungeon quest briefing. As soon as you're inside a dungeon that has quests in
-- your log, a bright panel lists what each quest needs here: which monsters and bosses to kill,
-- what to loot and who drops it, and what to pick up or click. A banner flashes on the way in,
-- and the panel flashes again whenever an objective is done. Leaving the dungeon hides it.
-- /sl dungeon shows or hides it.

local ADDON, NS = ...
local B = {}
NS.DungeonBrief = B

local GOLD, RED, GREEN, CYAN, ORANGE, DIM = "|cffffd100", "|cffff5a4a", "|cff5ae07a", "|cff5ad6e8", "|cffff9a3c", "|cff9aa8b8"
local panel, banner, lines = nil, nil, {}
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "
local lastKey, lastDoneCount, shownFor

local function P() return NS.Planner end
local function get(db, id, key) return P().get(db, id, key) end
local function dbs()
  if P() and P().Entities then return P().Entities() end
end

-- Is this NPC a boss of this dungeon?
local function bossSet(d)
  local set = {}
  local ok, bosses = pcall(P().DungeonDetails, d)
  if ok and type(bosses) == "table" then for _, b in ipairs(bosses) do if b.id then set[b.id] = true end end end
  return set
end

local function nameIn(text, name)
  return type(text) == "string" and type(name) == "string" and name ~= "" and text:lower():find(name:lower(), 1, true)
end

-- The lines for one quest: what to kill, loot, pick up, and where to hand it in.
local function questLines(qid, d, bosses, QDB, NDB, ODB, IDB)
  local out = {}
  local obj = get(QDB, qid, "objectives")
  local creatures = type(obj) == "table" and type(obj[1]) == "table" and obj[1] or {}
  local objects = type(obj) == "table" and type(obj[2]) == "table" and obj[2] or {}
  local items = type(obj) == "table" and type(obj[3]) == "table" and obj[3] or {}
  local list = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(qid) or {}
  local used = { m = 0, i = 0, o = 0 }
  local allDone = #list > 0
  for _, o in ipairs(list) do
    local text = o.text or ""
    local have, need = o.numFulfilled or 0, o.numRequired or 1
    local done = o.finished
    if not done then allDone = false end
    local count = (need > 1 or have > 0) and (" %d/%d"):format(have, need) or ""
    local mark = done and CHECK or ""
    if o.type == "monster" then
      -- which creature: the one whose name is in the text, else the next in order
      local npc
      for _, c in pairs(creatures) do
        local id = type(c) == "table" and c[1]
        if id and (nameIn(text, get(NDB, id, "name")) or nameIn(text, c[2])) then npc = id break end
      end
      if not npc then used.m = used.m + 1 local c = creatures[used.m] npc = type(c) == "table" and c[1] or nil end
      local nm = npc and get(NDB, npc, "name") or text:gsub(":.*$", ""):gsub(" slain$", "")
      local boss = npc and (bosses[npc] or get(NDB, npc, "rank") == 3)
      out[#out + 1] = mark .. (done and GREEN or RED) .. "KILL|r  " .. (boss and (ORANGE .. "BOSS|r ") or "")
        .. (done and DIM or "|cffffffff") .. nm .. "|r" .. (done and "" or (GOLD .. count .. "|r"))
    elseif o.type == "item" then
      local item
      for _, it in pairs(items) do
        local id = type(it) == "table" and it[1]
        if id and nameIn(text, get(IDB, id, "name")) then item = id break end
      end
      if not item then used.i = used.i + 1 local it = items[used.i] item = type(it) == "table" and it[1] or nil end
      local nm = item and get(IDB, item, "name") or text:gsub(":.*$", "")
      -- who drops it in here (bosses first), or what to click for it
      -- bosses that drop it, and ordinary monsters that drop it (in this dungeon)
      local fromBoss, fromMob, seenName = {}, {}, {}
      local drops = item and get(IDB, item, "npcDrops")
      if type(drops) == "table" then
        for _, npc in pairs(drops) do
          local z = get(NDB, npc, "zoneID")
          local nm = get(NDB, npc, "name")
          if nm and not seenName[nm] and (not z or d.ids[z]) then
            seenName[nm] = true
            if bosses[npc] or get(NDB, npc, "rank") == 3 then fromBoss[#fromBoss + 1] = nm
            else fromMob[#fromMob + 1] = nm fromMob.lastId = npc end
          end
        end
      end
      -- the only one who drops it, and an elite: that's a boss too (Lady Anacondra and the like)
      if #fromBoss == 0 and #fromMob == 1 and (get(NDB, fromMob.lastId, "rank") or 0) >= 1 then
        fromBoss[1] = fromMob[1]
        fromMob = {}
      end
      -- dropped by lots of ordinary monsters: name a few of them; else the bosses first
      local from = {}
      if #fromMob >= 3 then
        for i = 1, 3 do from[#from + 1] = fromMob[i] end
        local more = #fromMob + #fromBoss - 3
        if more > 0 then from[#from + 1] = ("%d more"):format(more) end
      else
        for _, nm in ipairs(fromBoss) do from[#from + 1] = ORANGE .. "BOSS|r " .. nm end
        for _, nm in ipairs(fromMob) do from[#from + 1] = nm end
      end
      local od = item and get(IDB, item, "objectDrops")
      local click
      if type(od) == "table" then for _, ob in pairs(od) do click = click or get(ODB, ob, "name") end end
      local where = ""
      if #from > 0 then where = DIM .. "  from " .. table.concat(from, DIM .. ", |r") .. "|r"
      elseif click then where = DIM .. "  from " .. CYAN .. click .. "|r" .. DIM .. " (click it)|r" end
      out[#out + 1] = mark .. (done and GREEN or GOLD) .. (click and #from == 0 and "PICK UP|r  " or "LOOT|r  ")
        .. (done and DIM or "|cffffffff") .. nm .. "|r" .. (done and "" or (GOLD .. count .. "|r" .. where))
    elseif o.type == "object" then
      local ob
      for _, x in pairs(objects) do
        local id = type(x) == "table" and x[1]
        if id and nameIn(text, get(ODB, id, "name")) then ob = id break end
      end
      if not ob then used.o = used.o + 1 local x = objects[used.o] ob = type(x) == "table" and x[1] or nil end
      local nm = ob and get(ODB, ob, "name") or text:gsub(":.*$", "")
      out[#out + 1] = mark .. (done and GREEN or CYAN) .. "USE|r  " .. (done and DIM or "|cffffffff") .. nm .. "|r"
        .. (done and "" or (GOLD .. count .. "|r"))
    else
      -- events, escorts and the like: the game's own words
      out[#out + 1] = mark .. (done and GREEN or CYAN) .. "DO|r  " .. (done and DIM or "|cffffffff") .. text .. "|r"
    end
  end
  if allDone or C_QuestLog.IsComplete and C_QuestLog.IsComplete(qid) then
    local fb = get(QDB, qid, "finishedBy")
    local who = type(fb) == "table" and type(fb[1]) == "table" and fb[1][1] and get(NDB, fb[1][1], "name")
    out[#out + 1] = GREEN .. "DONE|r  " .. DIM .. "hand it in" .. (who and (" to |r|cffffffff" .. who .. "|r") or "|r")
  end
  return out, allDone
end

local function makeFont(parent, size, flags)
  local f = parent:CreateFontString(nil, "OVERLAY")
  f:SetFont(STANDARD_TEXT_FONT, size, flags or "")
  f:SetJustifyH("LEFT")
  f:SetWordWrap(true)
  return f
end

local function create()
  panel = CreateFrame("Frame", "SwiftLevelerDungeonBrief", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  panel:SetSize(360, 120)
  panel:SetFrameStrata("MEDIUM")
  if NS.UI and NS.UI.setBackdrop then NS.UI.setBackdrop(panel, { 0.03, 0.035, 0.05, 0.92 }, { 1, 0.82, 0.2, 1 }) end
  local pos = SwiftLevelerDB.dungeonBriefPos
  if pos then panel:SetPoint(pos[1], UIParent, pos[3], pos[4], pos[5])
  else panel:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -180) end
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", function(self) if not SwiftLevelerDB.locked then self:StartMoving() end end)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    SwiftLevelerDB.dungeonBriefPos = { p, nil, rp, x, y }
  end)
  -- the bright part: a gold glow around the panel that pulses
  local glow = panel:CreateTexture(nil, "BACKGROUND", nil, -1)
  glow:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\softglow")
  glow:SetPoint("TOPLEFT", -22, 22)
  glow:SetPoint("BOTTOMRIGHT", 22, -22)
  glow:SetVertexColor(1, 0.78, 0.15)
  glow:SetBlendMode("ADD")
  glow:SetAlpha(0)
  panel.glow = glow
  local ag = glow:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(0.15) a:SetToAlpha(0.95) a:SetDuration(0.6)
  panel.pulse = ag
  panel.title = makeFont(panel, 15, "OUTLINE")
  panel.title:SetPoint("TOPLEFT", 12, -10)
  panel.title:SetPoint("RIGHT", -30, 0)
  panel.sub = makeFont(panel, 11)
  panel.sub:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -2)
  panel.sub:SetPoint("RIGHT", -12, 0)
  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() shownFor = "closed:" .. (lastKey or "") panel:Hide() end)
  panel.body = makeFont(panel, 12)
  panel.body:SetPoint("TOPLEFT", panel.sub, "BOTTOMLEFT", 0, -8)
  panel.body:SetPoint("RIGHT", -12, 0)
  panel.body:SetSpacing(3)
  panel:Hide()
end

local function flash(seconds)
  if not panel then return end
  panel.pulse:Play()
  C_Timer.After(seconds or 6, function() if panel then panel.pulse:Stop() panel.glow:SetAlpha(0.25) end end)
end

-- big text in the middle of the screen for a few seconds
local function showBanner(title, text)
  B.lastBanner = title .. " | " .. text
  if not banner then
    banner = CreateFrame("Frame", nil, UIParent)
    banner:SetSize(900, 90)
    banner:SetPoint("TOP", UIParent, "TOP", 0, -150)
    banner:SetFrameStrata("HIGH")
    banner.big = banner:CreateFontString(nil, "OVERLAY")
    banner.big:SetFont(STANDARD_TEXT_FONT, 30, "THICKOUTLINE")
    banner.big:SetPoint("TOP")
    banner.small = banner:CreateFontString(nil, "OVERLAY")
    banner.small:SetFont(STANDARD_TEXT_FONT, 17, "OUTLINE")
    banner.small:SetPoint("TOP", banner.big, "BOTTOM", 0, -6)
    local ag = banner:CreateAnimationGroup()
    local fin = ag:CreateAnimation("Alpha") fin:SetFromAlpha(0) fin:SetToAlpha(1) fin:SetDuration(0.4) fin:SetOrder(1)
    local hold = ag:CreateAnimation("Alpha") hold:SetFromAlpha(1) hold:SetToAlpha(1) hold:SetDuration(5) hold:SetOrder(2)
    local fout = ag:CreateAnimation("Alpha") fout:SetFromAlpha(1) fout:SetToAlpha(0) fout:SetDuration(1.2) fout:SetOrder(3)
    ag:SetScript("OnFinished", function() banner:Hide() end)
    banner.anim = ag
  end
  banner.big:SetText(GOLD .. title .. "|r")
  banner.small:SetText(text)
  banner:Show()
  banner.anim:Stop()
  banner.anim:Play()
  if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
end

function B.Refresh()
  if SwiftLevelerDB.dungeonBrief == false then if panel then panel:Hide() end return end
  local st = NS.Core and NS.Core.state
  if not st or not P() then return end
  local okI, inside = pcall(P().DungeonInside, st)
  if not okI or not inside or not inside.d or not inside.quests or #inside.quests == 0 then
    if panel and panel:IsShown() then panel:Hide() end
    lastKey, lastDoneCount, shownFor = nil, nil, nil
    return
  end
  local QDB, NDB, ODB, IDB = dbs()
  if not QDB then return end
  local d = inside.d
  local bosses = bossSet(d)
  if not panel then create() B.panel = panel end
  local text, doneCount, total, kills, loots, bossNames = {}, 0, 0, 0, 0, {}
  for _, q in ipairs(inside.quests) do
    total = total + 1
    local okQ, qlines, qdone = pcall(questLines, q.id, d, bosses, QDB, NDB, ODB, IDB)
    if not okQ then qlines, qdone = { DIM .. "(couldn't read this quest)|r" }, false end
    if qdone or q.complete then doneCount = doneCount + 1 end
    text[#text + 1] = (qdone and GREEN or GOLD) .. (q.name or ("Quest " .. q.id)) .. "|r"
    for _, l in ipairs(qlines) do
      text[#text + 1] = "   " .. l
      if l:find("KILL", 1, true) and not l:find(CHECK, 1, true) then kills = kills + 1 end
      if l:find("LOOT", 1, true) and not l:find(CHECK, 1, true) then loots = loots + 1 end
      if not l:find(CHECK, 1, true) then
        for bn in l:gmatch("BOSS|r |?c?f?f?f?f?f?f?f?f?([^|,]+)") do
          bn = bn:gsub("^cffffffff", "")
          local dup
          for _, x in ipairs(bossNames) do if x == bn then dup = true end end
          if not dup then bossNames[#bossNames + 1] = bn end
        end
      end
    end
    text[#text + 1] = " "
  end
  panel.title:SetText(GOLD .. "Dungeon quests|r  ·  |cffffffff" .. inside.name .. "|r")
  panel.sub:SetText(DIM .. ("%d of %d quest%s done here"):format(doneCount, total, total == 1 and "" or "s")
    .. "  ·  kill and loot marks are on the enemies' nameplates|r")
  B.lastBody = table.concat(text, "\n")
  panel.body:SetText(B.lastBody)
  panel:SetHeight(math.max(90, 10 + panel.title:GetStringHeight() + panel.sub:GetStringHeight() + 18 + panel.body:GetStringHeight() + 12))
  local key = inside.name
  if shownFor ~= "closed:" .. key then panel:Show() end
  if lastKey ~= key then
    -- just came in: banner, sound, and the panel flashes
    lastKey, lastDoneCount = key, doneCount
    local parts = {}
    if #bossNames > 0 then parts[#parts + 1] = "bosses: " .. table.concat(bossNames, ", ") end
    if kills > 0 then parts[#parts + 1] = ("%d to kill"):format(kills) end
    if loots > 0 then parts[#parts + 1] = ("%d to loot"):format(loots) end
    showBanner(("%s: %d quest%s"):format(inside.name, total, total == 1 and "" or "s"),
      #parts > 0 and table.concat(parts, "  ·  ") or "all done, hand them in")
    flash(8)
    shownFor = key
  elseif lastDoneCount and doneCount > lastDoneCount then
    lastDoneCount = doneCount
    flash(4)
    if PlaySound and SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 then pcall(PlaySound, SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01) end
  end
end

function B.Toggle()
  if panel and panel:IsShown() then
    shownFor = "closed:" .. (lastKey or "")
    panel:Hide()
  else
    shownFor = nil
    B.Refresh()
    if not (panel and panel:IsShown()) then NS.Core.msg("You're not in a dungeon with quests from your log.") end
  end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("UNIT_QUEST_LOG_CHANGED")
local pending
ev:SetScript("OnEvent", function()
  if pending then return end
  pending = true
  -- a moment after the event, so the quest log and the instance info are up to date
  C_Timer.After(1.5, function() pending = false pcall(B.Refresh) end)
end)
