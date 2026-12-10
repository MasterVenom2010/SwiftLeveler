-- Swift Leveler: quest tracker, in place of Questie's (Questie keeps its data and map pins).
-- What's left on every quest, where it is and how far, grouped by what you can do now: the quest
-- you're on (red), quests to hand in, quests here, the rest of this zone, other zones (folded) and
-- gray quests (folded). Click a quest to follow it, an objective to head for it, Shift-click to link.

local ADDON, NS = ...
local T = {}
NS.Tracker = T

local GOLD, DIM, GREEN, GRAY, WHITE, ORANGE = "|cffffd100", "|cff8899aa", "|cff33ff66", "|cff9d9d9d", "|cffffffff", "|cffff9933"
local WIDTH = 270

local frame, header, rows = nil, nil, {}
local dirty, lastBuild = true, 0

local function db() return SwiftLevelerDB end
local function cards() return NS.Cards and NS.Cards.On() end
local function enabled()
  return db() and (db().tracker == true or cards()) and not (SwiftLevelerCharDB and SwiftLevelerCharDB.hidden)
end

local function levelColor(lvl)
  local me = UnitLevel("player") or 1
  local d = (lvl or me) - me
  if d >= 5 then return "|cffff3333" elseif d >= 3 then return "|cffff8040" elseif d >= -2 then return "|cffffff00"
  elseif d >= -((NS.Core.state and NS.Core.state.trivialRange) or 5) then return "|cff40c040" end
  return GRAY
end

local function strip(t) return (t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end

---------------------------------------------------------------------------------------------
-- Questie's tracker: hidden while ours is on, back as soon as ours is off.
---------------------------------------------------------------------------------------------

local hooked = {}
local function hideOther()
  for _, name in ipairs({ "Questie_BaseFrame", "QuestWatchFrame" }) do
    local f = _G[name]
    if f then
      if not hooked[f] then
        hooked[f] = true
        f:HookScript("OnShow", function(self) if enabled() and not InCombatLockdown() then self:Hide() end end)
      end
      if enabled() and f:IsShown() and not InCombatLockdown() then f:Hide() end
    end
  end
end

local function showOther()
  local q = _G.Questie_BaseFrame
  if q and not q:IsShown() then
    q:Show()
    local ok, tracker = pcall(function() return QuestieLoader and QuestieLoader:ImportModule("QuestieTracker") end)
    if ok and tracker and tracker.Update then pcall(tracker.Update, tracker) end
  elseif not q and _G.QuestWatchFrame then
    _G.QuestWatchFrame:Show()
  end
end

-- Switch Questie's own tracker setting off (and back on when ours is turned off). Questie reads
-- it when it loads, so it takes a reload; we offer one. Its tracked quests are kept.
local function questieDB()
  local Q = _G.Questie
  return Q and Q.db and Q.db.profile
end

local function askReload(text)
  if not (StaticPopupDialogs and StaticPopup_Show) then NS.Core.msg(text .. " Type /reload when you're ready.") return end
  StaticPopupDialogs.SWIFTLEVELER_TRACKER_RELOAD = {
    text = "%s", button1 = "Reload now", button2 = "Later",
    OnAccept = function() NS.Reload() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopup_Show("SWIFTLEVELER_TRACKER_RELOAD", text)
end

function T.SyncQuestie(offer)
  local prof = questieDB()
  if not prof then return end
  -- the setting itself, not whether the window is hidden for now
  if db().tracker == true then
    if prof.trackerEnabled ~= false then
      prof.trackerEnabled = false
      db().questieTrackerOff = true
      hideOther()
      if offer then askReload("Swift Leveler turned off Questie's quest tracker (its map icons and quest data stay). Reload now to finish?") end
    end
  elseif db().questieTrackerOff then
    db().questieTrackerOff = nil
    if prof.trackerEnabled == false then
      prof.trackerEnabled = true
      if offer then askReload("Questie's quest tracker is back on. Reload now to show it?") end
    end
  end
end

---------------------------------------------------------------------------------------------
-- The list: what's left on every quest, where it is and how far, grouped by what you can do
-- about it right now.
---------------------------------------------------------------------------------------------

local HERE_YD = 350          -- objectives this close count as "here"
local RED = "|cffff5555"

local ptsCache = {}          -- quest id -> { sig, points }

-- What's left on a quest: { name, have, need } for each unfinished objective.
local function openObjectives(id)
  local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
  local out, sig = {}, {}
  for _, o in ipairs(objs or {}) do
    local have, need = o.numFulfilled or 0, o.numRequired or 0
    sig[#sig + 1] = (o.finished and "f" or "") .. have
    if not o.finished then
      local name = (o.text or ""):gsub("%s*:%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%d+%s*/%s*%d+%s*", "")
      if name == "" then name = o.text or "" end
      out[#out + 1] = { name = name, have = have, need = need, type = o.type }
    end
  end
  return out, table.concat(sig, ",")
end

-- Where to go for a quest: its objectives while it's open, the quest giver who takes it once done.
local function pointsFor(id, complete, sig)
  local c = ptsCache[id]
  local key = (complete and "done" or "open") .. ":" .. sig
  if c and c.sig == key then return c.pts end
  local Pl, st = NS.Planner, NS.Core.state
  local pts
  if complete then
    pts = Pl.finisherPoints(id) or {}
  else
    local open = st.log[id] and st.log[id].open
    pts = Pl.objectivePoints(id, open) or {}
    if #pts == 0 then pts = Pl.finisherPoints(id) or {} end
  end
  ptsCache[id] = { sig = key, pts = pts }
  return pts
end

local function zoneName(m)
  local info = m and C_Map.GetMapInfo(m)
  return info and info.name or "Somewhere"
end

local function playerZone()
  local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  -- a city or cave counts as the zone it's in
  for _ = 1, 4 do
    local info = m and C_Map.GetMapInfo(m)
    if not info or info.mapType == 3 or not info.parentMapID or info.parentMapID == 0 then break end
    m = info.parentMapID
  end
  return m
end

local function zoneOf(m)
  for _ = 1, 4 do
    local info = m and C_Map.GetMapInfo(m)
    if not info or info.mapType == 3 or not info.parentMapID or info.parentMapID == 0 then break end
    m = info.parentMapID
  end
  return m
end

-- The objective's own spot: points whose name is in the objective ("Bristleback Water Seeker").
local function pointFor(e, objName, pos)
  local Pl = NS.Planner
  local lname = objName:lower()
  local mine = {}
  for _, p in ipairs(e.pts) do
    local l = p.label and p.label:lower()
    if l and (lname:find(l, 1, true) or l:find(lname, 1, true)) then mine[#mine + 1] = p end
  end
  if #mine == 0 then return e.best, e.dist end
  return Pl.nearest(mine, pos)
end

local function collect()
  local C, Pl = NS.Core, NS.Planner
  local st = C.state
  local pos = (C.LivePos and C.LivePos()) or st.pos
  local xpOf = {}
  for _, s in ipairs(C.steps or {}) do if s.id and s.xp and not xpOf[s.id] then xpOf[s.id] = s.xp end end
  local myZone = playerZone()
  local curId = C.current and C.current.id and st.log[C.current.id] and C.current.id
  local list = {}
  for id, q in pairs(st.log) do
    local name = (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)) or Pl.QuestName(id) or ("Quest " .. id)
    local lvl = Pl.QuestLevel(id) or UnitLevel("player")
    local objs, sig = openObjectives(id)
    local e = { id = id, name = name, level = lvl, complete = q.complete, failed = q.failed, objs = objs,
      gray = lvl < (UnitLevel("player") or 1) - (st.trivialRange or 5), current = id == curId,
      xp = xpOf[id] or (Pl.QuestXP and Pl.QuestXP(id, UnitLevel("player"))) or 0 }
    e.pts = pointsFor(id, q.complete, sig)
    if pos then e.best, e.dist = Pl.nearest(e.pts, pos) end
    e.best = e.best or e.pts[1]
    e.map = e.best and e.best.pt and zoneOf(e.best.pt.m)
    e.zone = e.map and zoneName(e.map) or "No known spot"
    -- time to do it: walking there plus about a minute per thing left
    local left = 0
    for _, o in ipairs(objs) do left = left + math.max(1, (o.need or 1) - (o.have or 0)) end
    e.minutes = ((e.dist or 600) / 7 + left * 20) / 60
    e.rate = e.xp > 0 and e.xp / math.max(0.5, e.minutes) or 0
    if e.current then e.section = "current"
    elseif e.complete then e.section = "turnin"
    elseif e.gray then e.section = "gray"
    elseif e.dist and e.dist <= HERE_YD then e.section = "here"
    elseif e.map and e.map == myZone then e.section = "zone"
    else e.section = "z:" .. e.zone end
    list[#list + 1] = e
  end
  table.sort(list, function(a, b)
    if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
    if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
    return a.name < b.name
  end)
  -- the best XP for the time, marked on the few that stand out
  local rates = {}
  for _, e in ipairs(list) do if not e.complete and not e.gray and e.rate > 0 then rates[#rates + 1] = e.rate end end
  table.sort(rates, function(x, y) return x > y end)
  local cut = rates[math.min(3, #rates)]
  local avg = 0
  for _, r in ipairs(rates) do avg = avg + r end
  avg = #rates > 0 and avg / #rates or 0
  for _, e in ipairs(list) do e.worth = cut and #rates >= 4 and e.rate >= cut and e.rate >= avg * 1.3 and not e.complete end
  return list, pos
end
---------------------------------------------------------------------------------------------
-- Clicks.
---------------------------------------------------------------------------------------------

local function logIndex(id)
  if C_QuestLog.GetLogIndexForQuestID then return C_QuestLog.GetLogIndexForQuestID(id) end
  for i = 1, (GetNumQuestLogEntries() or 0) do
    local _, _, _, hdr, _, _, _, qid = GetQuestLogTitle(i)
    if not hdr and qid == id then return i end
  end
end

local function linkQuest(e)
  local idx = logIndex(e.id)
  local link = (GetQuestLink and idx and select(2, pcall(GetQuestLink, idx))) or nil
  if type(link) ~= "string" then
    local ok, l2 = pcall(GetQuestLink, e.id)
    link = ok and type(l2) == "string" and l2 or ("[" .. e.name .. "]")
  end
  if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then ChatEdit_InsertLink(link)
  elseif ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end

local function openLog(e)
  local idx = logIndex(e.id)
  if QuestLogFrame and idx then
    ShowUIPanel(QuestLogFrame)
    if QuestLog_SetSelection then QuestLog_SetSelection(idx) end
    if QuestLog_Update then QuestLog_Update() end
  end
end

local function abandon(e)
  local idx = logIndex(e.id)
  if not idx then return end
  -- this client has the newer quest log API; older clients the old one
  if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest then
    C_QuestLog.SetSelectedQuest(e.id)
    C_QuestLog.SetAbandonQuest()
  elseif SelectQuestLogEntry and SetAbandonQuest then
    SelectQuestLogEntry(idx)
    SetAbandonQuest()
  else
    return
  end
  -- the game's own "Abandon quest?" asks before anything happens
  StaticPopup_Show("ABANDON_QUEST", GetAbandonQuestName and GetAbandonQuestName() or e.name)
end

local menu
local function openMenu(e)
  local C = NS.Core
  local entries = {
    { "Follow this quest", function() C.Focus(e.id) end },
    { "Skip it for now", function() SwiftLevelerCharDB.ignored[e.id] = UnitLevel("player") C.lastSkipped = e.id
        if SwiftLevelerCharDB.focus == e.id then SwiftLevelerCharDB.focus = nil end
        C.msg(("Skipping |cffffd100%s|r. Type |cffffd100/sl undo|r to take it back."):format(e.name)) C.Replan(true) end },
    { "Open in quest log", function() openLog(e) end },
    { "|cffff6655Abandon...|r", function() abandon(e) end },
  }
  if MenuUtil and MenuUtil.CreateContextMenu then
    MenuUtil.CreateContextMenu(frame, function(_, root)
      root:CreateTitle(e.name)
      for _, x in ipairs(entries) do root:CreateButton(x[1], x[2]) end
    end)
    return
  end
  if not menu then
    menu = CreateFrame("Frame", "SwiftLevelerTrackerMenu", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetSize(170, 5 * 20 + 12)
    if NS.UI.setBackdrop then NS.UI.setBackdrop(menu) elseif menu.SetBackdrop then
      menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
      menu:SetBackdropColor(0.06, 0.07, 0.1, 0.97)
      menu:SetBackdropBorderColor(0.3, 0.35, 0.45, 1)
    end
    menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    menu.title:SetPoint("TOPLEFT", 8, -7)
    menu.title:SetPoint("RIGHT", -8, 0)
    menu.title:SetJustifyH("LEFT")
    menu.title:SetWordWrap(false)
    menu.buttons = {}
    for i = 1, 4 do
      local b = CreateFrame("Button", nil, menu)
      b:SetSize(158, 20)
      b:SetPoint("TOPLEFT", 6, -6 - i * 20)
      local hl = b:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      hl:SetColorTexture(0.3, 0.6, 1, 0.2)
      b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      b.text:SetPoint("LEFT", 6, 0)
      b:SetScript("OnClick", function(self) menu:Hide() if self.fn then self.fn() end end)
      menu.buttons[i] = b
    end
    menu:SetScript("OnShow", function(self) self.shownAt = GetTime() end)
    menu:SetScript("OnUpdate", function(self)
      if GetTime() - (self.shownAt or 0) > 0.2 and not self:IsMouseOver(20, -20, -20, 20)
        and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton") or GetTime() - (self.shownAt or 0) > 6) then
        self:Hide()
      end
    end)
  end
  menu.title:SetText(e.name)
  for i, x in ipairs(entries) do menu.buttons[i].text:SetText(x[1]) menu.buttons[i].fn = x[2] end
  local x, y = GetCursorPosition()
  local sc = UIParent:GetEffectiveScale()
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / sc - 4, y / sc + 4)
  menu:Show()
end

---------------------------------------------------------------------------------------------
-- The window.
---------------------------------------------------------------------------------------------

-- Text sizes (and row heights) for Small, Normal and Large; Large is the default.
local SIZES = {
  small = { width = 270, section = 12, quest = 12, obj = 11, h = { section = 17, quest = 16, obj = 14, turnin = 14, drop = 14 } },
  normal = { width = 300, section = 14, quest = 14, obj = 12.5, h = { section = 20, quest = 19, obj = 16, turnin = 16, drop = 16 } },
  large = { width = 330, section = 15, quest = 15.5, obj = 14, h = { section = 22, quest = 21, obj = 18, turnin = 18, drop = 18 } },
}
local FONT = "Fonts\\FRIZQT__.TTF"
local function size() return SIZES[db().trackerSize or "large"] or SIZES.large end

local SECTION_ORDER = { "current", "turnin", "here", "zone" }
-- ("current" stays empty now: the quest you're on is shown in the guide block on top.)
local function L(t) return NS.UI and NS.UI.L and NS.UI.L(t) or t end
local SECTION_NAME = { current = "Now", turnin = "Hand in now", here = "Here", zone = "This zone", gray = "Gray quests" }
local items, itemBtns = {}, {}
local spotsFor
local layoutSig, pendingLayout = nil, false

local function fmtDist(d)
  if not d then return "" end
  if d >= 1000 then return ("%.1fk yd"):format(d / 1000) end
  return ("%d yd"):format(math.floor(d / 5 + 0.5) * 5)
end

local function fmtXP(x) return x >= 1000 and ("%.1fk"):format(x / 1000) or tostring(math.floor(x)) end

local function folded(key)
  db().trackerFold = db().trackerFold or {}
  local v = db().trackerFold[key]
  if v == nil then return key == "gray" or key:find("^z:") ~= nil end
  return v
end

local function savePos()
  local l, t = frame:GetLeft(), frame:GetTop()
  if l and t then db().trackerPos2 = { l, t } end
end

-- Direction from you to a point, for the little arrow (0 = straight ahead).
local function turnTo(pt, pos)
  if not (pt and pos and pt.c == pos.c) then return nil end
  local facing = GetPlayerFacing and GetPlayerFacing()
  if not facing then return nil end
  return math.atan2(pt.y - pos.y, pt.x - pos.x) - facing
end

local function goTo(p, label)
  if p and p.pt then NS.Core.GoToPoint(p.pt, label) end
end

-- Every spot for one objective (all its mobs, objects or items), for the map.
function spotsFor(e, objName)
  local lname = objName:lower()
  local mine = {}
  for _, p in ipairs(e.pts) do
    local l = p.label and p.label:lower()
    if l and (lname:find(l, 1, true) or l:find(lname, 1, true)) then mine[#mine + 1] = p end
  end
  return #mine > 0 and mine or e.pts
end

-- Open the world map on the spot, with every spot for it marked (red, pulsing) and the arrow
-- already pointing there. Not in combat: the map can't be opened by an addon then.
function T.ShowOnMap(p, all, label)
  if NS.MapPins and NS.MapPins.ShowSpots then NS.MapPins.ShowSpots(all, label, p) end
  if InCombatLockdown() then
    NS.Core.msg(("Heading to |cffffd100%s|r. Open the map after the fight to see it."):format(label))
    return
  end
  if not WorldMapFrame then return end
  local m = p.pt and p.pt.m
  local opened = false
  if not WorldMapFrame:IsShown() then
    if OpenWorldMap and m then opened = pcall(OpenWorldMap, m) and WorldMapFrame:IsShown() end
    if not opened and ToggleWorldMap then pcall(ToggleWorldMap) end
    if not WorldMapFrame:IsShown() then pcall(ShowUIPanel, WorldMapFrame) end
  end
  if m and WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, m) end
  NS.Core.msg(("Marked |cffffd100%s|r on your map. The arrow points there."):format(label))
end

local function newRow(i)
  local b = CreateFrame("Button", nil, frame)
  b:SetWidth(WIDTH - 12)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bar = b:CreateTexture(nil, "ARTWORK")
  b.bar:SetPoint("TOPLEFT")
  b.bar:SetPoint("BOTTOMLEFT")
  b.bar:SetWidth(3)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(0.3, 0.6, 1, 0.10)
  b.arrow = b:CreateTexture(nil, "OVERLAY")
  b.arrow:SetSize(11, 11)
  b.arrow:SetPoint("RIGHT", -2, 0)
  b.arrow:SetTexture("Interface\\AddOns\\SwiftLeveler\\arrow")
  b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.right:SetPoint("RIGHT", b.arrow, "LEFT", -3, 0)
  b.right:SetJustifyH("RIGHT")
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("LEFT", 7, 0)
  b.text:SetPoint("RIGHT", b.right, "LEFT", -4, 0)
  b.text:SetJustifyH("LEFT")
  b.text:SetWordWrap(false)
  b:SetScript("OnClick", function(self, button)
    local it = self.item
    if not it then return end
    if it.kind == "section" then
      if it.foldable then
        db().trackerFold = db().trackerFold or {}
        db().trackerFold[it.key] = not folded(it.key)
        T.Refresh(true)
      end
      return
    end
    if it.kind == "drop" then
      if NS.Plus and NS.Plus.CheckDrops then NS.Plus.CheckDrops(true) end
      return
    end
    local e = it.e
    if button == "RightButton" then if e then openMenu(e) end return end
    if it.kind == "step" or it.kind == "steptarget" then
      local st = it.st
      if e then
        if IsShiftKeyDown() then linkQuest(e) return end
        NS.Core.Focus(e.id)
        if e.best then T.ShowOnMap(e.best, e.pts, e.complete and ("Hand in: " .. e.name) or e.name) end
      elseif st and st.target and st.target.pt then
        local p = { pt = st.target.pt, label = st.target.label }
        T.ShowOnMap(p, { p }, st.target.label or st.name or "There")
      end
      return
    end
    if it.kind == "quest" then
      if IsShiftKeyDown() then linkQuest(e) return end
      NS.Core.Focus(e.id)
      -- and show it: every spot for what's left (or the quest giver once it's done)
      if e.best then T.ShowOnMap(e.best, e.pts, e.complete and ("Hand in: " .. e.name) or e.name) end
    elseif it.kind == "obj" then
      local pos = (NS.Core.LivePos and NS.Core.LivePos()) or NS.Core.state.pos
      local p = pointFor(e, it.o.name, pos)
      if p then
        goTo(p, it.o.name)
        T.ShowOnMap(p, spotsFor(e, it.o.name), it.o.name .. " (" .. e.name .. ")")
      end
    elseif it.kind == "turnin" then
      goTo(e.best, e.best and e.best.label or e.name)
      if e.best then T.ShowOnMap(e.best, { e.best }, "Hand in: " .. e.name) end
    end
  end)
  b:SetScript("OnEnter", function(self)
    local it = self.item
    if it and it.st and not it.e then
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText(it.st.name or "", 1, 0.82, 0)
      if it.st.target and it.st.target.label then GameTooltip:AddLine(it.st.target.label, 1, 1, 1, true) end
      if it.st.note then GameTooltip:AddLine(it.st.note, 0.8, 0.8, 0.8, true) end
      GameTooltip:AddLine("Click: show it on the map.", 0.5, 0.5, 0.5, true)
      GameTooltip:Show()
      return
    end
    if not it or not it.e then return end
    local e = it.e
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(e.name, 1, 0.82, 0)
    for _, l in ipairs((NS.UI.ObjectiveLines(e.id))) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    local where = NS.UI.FinisherWhere and NS.UI.FinisherWhere(e.id)
    if where then GameTooltip:AddLine("Hand in: " .. where, 0.6, 0.7, 0.8, true) end
    if e.xp and e.xp > 0 then GameTooltip:AddLine(("%s XP  ·  about %d min"):format(fmtXP(e.xp), math.ceil(e.minutes or 1)), 0.6, 0.9, 0.6) end
    if it.kind == "obj" then GameTooltip:AddLine("Click: show it on the map and point the arrow there.", 0.5, 0.5, 0.5, true)
    elseif it.kind == "turnin" then GameTooltip:AddLine("Click: show the quest giver on the map and point the arrow there.", 0.5, 0.5, 0.5, true)
    else GameTooltip:AddLine("Click: follow it and show it on the map.  Shift-click: link it.  Right-click: more.", 0.5, 0.5, 0.5, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = b
  return b
end

-- Quest item buttons next to quests that need an item used (secure: placed out of combat only).
local function itemButton(i)
  local b = itemBtns[i]
  if b then return b end
  b = CreateFrame("Button", "SwiftLevelerTrackerItem" .. i, frame, "SecureActionButtonTemplate")
  b:SetSize(18, 18)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type", "item")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetAllPoints()
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.25)
  b:SetScript("OnEnter", function(self)
    if not self.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetItemByID(self.itemID)
    GameTooltip:AddLine("Click to use. The current quest's item also has a key: Key Bindings, Swift Leveler, Use quest item.", 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  itemBtns[i] = b
  return b
end

local function questItem(e)
  local E = NS.Extras
  if not (E and E.FindQuestItem) or e.complete then return nil end
  local ok, item = pcall(E.FindQuestItem, { id = e.id, kind = "do" })
  return ok and type(item) == "number" and item or nil
end

local function create()
  frame = CreateFrame("Frame", "SwiftLevelerTracker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetWidth(size().width)
  frame:SetHeight(40)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if not db().locked then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePos() end)
  local p = db().trackerPos2
  if p then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
  else frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -230) end
  if NS.UI.setBackdrop then pcall(NS.UI.setBackdrop, frame) end
  if frame.SetBackdropColor then frame:SetBackdropColor(0.03, 0.04, 0.07, (db().trackerAlpha or 0.55)) end

  header = CreateFrame("Button", nil, frame)
  header:SetPoint("TOPLEFT", 6, -4)
  header:SetPoint("TOPRIGHT", -6, -4)
  header:SetHeight(18)
  header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() if not db().locked then frame:StartMoving() end end)
  header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() savePos() end)
  header.title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  header.title:SetPoint("LEFT", 2, 0)
  header.count = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  header.count:SetPoint("RIGHT", -18, 0)
  header.fold = header:CreateTexture(nil, "OVERLAY")
  header.fold:SetSize(14, 14)
  header.fold:SetPoint("RIGHT", 0, 0)
  header:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      if NS.Settings and NS.Settings.Toggle then NS.Settings.Toggle("screen") end
      return
    end
    db().trackerFolded = not db().trackerFolded
    T.Refresh(true)
  end)
  header:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Swift Leveler quests", 1, 0.82, 0)
    GameTooltip:AddLine("Click: fold to the current quest, or open.  Drag: move.  Right-click: settings.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  header:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Rows to show, from the quests: sections, quests, what's left, where to hand in.
local function buildItems(list, pos)
  wipe(items)
  local by = {}
  local zones, zoneOrder = {}, {}
  for _, e in ipairs(list) do
    if e.section:find("^z:") then
      if not zones[e.section] then zones[e.section] = {} zoneOrder[#zoneOrder + 1] = e.section end
      table.insert(zones[e.section], e)
    else
      by[e.section] = by[e.section] or {}
      table.insert(by[e.section], e)
    end
  end
  local function addQuest(e, opened)
    local cur = e.current
    local tag
    if e.failed then tag = RED .. "failed|r"
    elseif e.complete then tag = GREEN .. "+" .. fmtXP(e.xp) .. "|r"
    elseif e.worth then tag = GREEN .. L("worth it") .. "|r" end
    items[#items + 1] = { kind = "quest", e = e, cur = cur,
      text = ("%s(%d)|r %s%s|r%s"):format(levelColor(e.level), e.level, cur and "|cffffffff" or (e.complete and GREEN or WHITE), e.name, tag and ("  " .. tag) or ""),
      right = fmtDist(e.dist), pt = e.best and e.best.pt, item = questItem(e) }
    if not opened then return end
    if e.complete then
      local who = e.best and e.best.label
      items[#items + 1] = { kind = "turnin", e = e, cur = cur,
        text = ("   %s" .. L("Hand in to") .. "|r %s%s"):format(GREEN, who or "the quest giver", e.zone and (DIM .. ", " .. e.zone .. "|r") or "") }
    else
      for _, o in ipairs(e.objs) do
        local count
        if (o.need or 0) > 1 then
          local left = o.need - o.have
          count = (o.have > 0) and ("%s%d left|r"):format(GOLD, left) or ("%s%d/%d|r"):format(GOLD, o.have, o.need)
        end
        -- its own spot when the objective has one (a different mob, an object to use)
        local op, od = pointFor(e, o.name, pos)
        local own = op and op ~= e.best
        items[#items + 1] = { kind = "obj", e = e, o = o, cur = cur,
          text = ("    %s%s|r%s"):format(cur and "|cffffffff" or "|cffe8e8e8", o.name, count and ("  " .. count) or ""),
          right = own and (DIM .. fmtDist(od) .. "|r") or "", pt = own and op.pt or nil }
      end
    end
  end
  local function section(key, n, foldable, label)
    local isFolded = foldable and folded(key)
    items[#items + 1] = { kind = "section", key = key, foldable = foldable, folded = isFolded,
      text = (foldable and (isFolded and "|TInterface\\Buttons\\UI-PlusButton-Up:12:12:0:0|t " or "|TInterface\\Buttons\\UI-MinusButton-Up:12:12:0:0|t ") or "")
        .. (key == "current" and RED or GOLD) .. (label or L(SECTION_NAME[key])) .. "|r",
      right = n and (DIM .. n .. "|r") or "" }
    return not isFolded
  end
  -- The guide, exactly as the guide window has it: what you're doing now (red) and what's
  -- next, with each quest's objectives. Your other quests follow, out of the guide's way.
  local C = NS.Core
  local byId = {}
  for _, e in ipairs(list) do byId[e.id] = e end
  local shownIds = {}
  local guideSteps = {}
  if C.current then guideSteps[1] = C.current end
  local seen = {}
  for _, st in ipairs(C.steps or {}) do
    if #guideSteps >= (db().trackerFolded and 1 or 5) then break end
    local key = (st.kind or "") .. ":" .. tostring(st.id or st.name)
    local curKey = C.current and ((C.current.kind or "") .. ":" .. tostring(C.current.id or C.current.name))
    if not seen[key] and key ~= curKey and st ~= C.current then
      seen[key] = true
      guideSteps[#guideSteps + 1] = st
    end
  end
  if #guideSteps > 0 then
    items[#items + 1] = { kind = "section", key = "guide", text = RED .. ((C.guideName and ("Guide: " .. C.guideName)) or L("Your guide")) .. "|r", right = "" }
  end
  local UI = NS.UI
  for i, st in ipairs(guideSteps) do
    local isCur = i == 1
    local col = (UI.KINDCOL and UI.KINDCOL[st.kind]) or { 0.8, 0.8, 0.8 }
    local tag = (UI.KINDTXT and UI.KINDTXT[st.kind]) or (st.kind or ""):upper()
    local e = st.id and byId[st.id]
    local d = st.target and st.target.pt and pos and NS.Planner.dist(st.target.pt, pos)
    items[#items + 1] = { kind = "step", st = st, e = e, cur = isCur,
      text = ("|cff%02x%02x%02x%s|r  %s%s|r%s"):format(col[1] * 255, col[2] * 255, col[3] * 255, tag,
        isCur and "|cffffffff" or WHITE, st.name or "", (st.xp and st.xp > 0) and (DIM .. "  " .. fmtXP(st.xp) .. "|r") or ""),
      right = fmtDist(d or st.dist), pt = st.target and st.target.pt, item = e and questItem(e) }
    if e and not shownIds[e.id] and (isCur or not db().trackerFolded) then
      shownIds[e.id] = true
      if e.complete then
        local who = e.best and e.best.label
        items[#items + 1] = { kind = "turnin", e = e, cur = isCur,
          text = ("    %s" .. L("Hand in to") .. "|r %s%s"):format(GREEN, who or "the quest giver", e.zone and (DIM .. ", " .. e.zone .. "|r") or "") }
      elseif st.kind == "do" or st.kind == "turnin" then
        for _, o in ipairs(e.objs) do
          local count
          if (o.need or 0) > 1 then count = (o.have > 0) and ("%s%d left|r"):format(GOLD, o.need - o.have) or ("%s%d/%d|r"):format(GOLD, o.have, o.need) end
          items[#items + 1] = { kind = "obj", e = e, o = o, cur = isCur,
            text = ("    %s%s|r%s"):format(isCur and "|cffffffff" or "|cffe8e8e8", o.name, count and ("  " .. count) or "") }
        end
      end
    elseif st.kind == "pickup" and st.target and st.target.label and isCur then
      items[#items + 1] = { kind = "steptarget", st = st, cur = true,
        text = ("    %s" .. L("From") .. "|r %s"):format(DIM, st.target.label) }
    end
  end
  if db().trackerFolded then return end
  -- quests the guide plans get its order; the rest follow by distance
  local rank = {}
  for i, st in ipairs(C.steps or {}) do if st.id and not rank[st.id] then rank[st.id] = i end end
  local function byGuide(a, b)
    local ra, rb = rank[a.id], rank[b.id]
    if (ra ~= nil) ~= (rb ~= nil) then return ra ~= nil end
    if ra and rb and ra ~= rb then return ra < rb end
    if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
    if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
    return a.name < b.name
  end
  for k, qs in pairs(by) do
    local keep = {}
    for _, e in ipairs(qs) do if not shownIds[e.id] then keep[#keep + 1] = e end end
    table.sort(keep, byGuide)
    by[k] = keep
  end
  for z, qs in pairs(zones) do
    local keep = {}
    for _, e in ipairs(qs) do if not shownIds[e.id] then keep[#keep + 1] = e end end
    table.sort(keep, byGuide)
    zones[z] = keep
  end
  for _, key in ipairs(SECTION_ORDER) do
    local qs = by[key]
    if qs and #qs > 0 then
      if section(key, key ~= "current" and #qs or nil, key ~= "current") then
        for _, e in ipairs(qs) do addQuest(e, true) end
      end
    end
  end
  table.sort(zoneOrder, function(a, b) return ((zones[a][1] or {}).dist or 1e9) < ((zones[b][1] or {}).dist or 1e9) end)
  for _, z in ipairs(zoneOrder) do
    if #zones[z] > 0 and section(z, #zones[z], true, z:sub(3)) then
      for _, e in ipairs(zones[z]) do addQuest(e, true) end
    end
  end
  if by.gray and #by.gray > 0 then
    if section("gray", #by.gray, true) then
      for _, e in ipairs(by.gray) do addQuest(e, false) end
      items[#items + 1] = { kind = "drop", text = "   " .. ORANGE .. L("Drop gray quests...") .. "|r", right = "" }
    end
  end
end



function T.Refresh(force)
  if not enabled() then
    if frame then frame:Hide() end
    return
  end
  if not (NS.Core and NS.Core.state and NS.Core.state.log) then return end
  if cards() then
    -- the card window shows your quest log: this window stays away, Questie's too
    hideOther()
    if frame then frame:Hide() end
    for _, b in ipairs(itemBtns) do if not InCombatLockdown() then b:Hide() end end
    return
  end
  if not frame then create() end
  if db().trackerHideCombat and InCombatLockdown() then frame:Hide() return end
  hideOther()
  local now = GetTime()
  if not force and not dirty and now - lastBuild < 1 then return end
  dirty, lastBuild = false, now

  local list, pos = collect()
  if not InCombatLockdown() then frame:SetWidth(size().width) end
  header.title:SetFont(FONT, size().section + 1, "OUTLINE")
  header.count:SetFont(FONT, size().obj, "OUTLINE")
  local st = NS.Core.state
  header.title:SetText("|cff33ccffSwift|r Quests")
  header.count:SetText(("%d/%d"):format(st.logCount or #list, st.logMax or 20))
  header.fold:SetTexture(db().trackerFolded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
  buildItems(list, pos)

  -- In combat the rows keep their places (quest item buttons can't move then): only the words
  -- change, and the layout catches up when combat ends.
  local parts = {}
  for _, it in ipairs(items) do parts[#parts + 1] = it.kind .. (it.e and it.e.id or it.key or (it.st and (it.st.name or "")) or "") .. (it.item or "") end
  local sig = table.concat(parts, "|")
  local combat = InCombatLockdown()
  if combat and sig ~= layoutSig then pendingLayout = true end
  local relayout = not combat and (sig ~= layoutSig or force)

  local y = -24
  local nItem = 0
  for i, it in ipairs(items) do
    local r = rows[i] or newRow(i)
    if not combat or i <= #rows then
      r.item = it
      local sz = size()
      local h = sz.h[it.kind] or (it.kind == "step" and sz.h.quest) or sz.h.obj
      local fs = ((it.kind == "quest" or it.kind == "step") and sz.quest) or (it.kind == "section" and sz.section) or sz.obj
      -- bold and easy to read: a clear font with a thin outline over the dark window
      r.text:SetFont(FONT, fs, "OUTLINE")
      r.right:SetFont(FONT, math.max(10, sz.obj - 1), "OUTLINE")
      r:SetWidth(sz.width - 12)
      r.arrow:SetSize(fs, fs)
      r.text:SetText(it.text)
      r.right:SetText(it.right or "")
      r.pt = it.pt
      r.arrow:SetShown(it.pt ~= nil)
      -- the current quest: red band and bar
      if it.cur then
        r.bg:SetColorTexture(0.85, 0.1, 0.1, it.kind == "quest" and 0.28 or 0.16)
        r.bar:SetColorTexture(1, 0.2, 0.2, 1)
      elseif it.kind == "section" then
        r.bg:SetColorTexture(0.12, 0.15, 0.21, 0.6)
        r.bar:SetColorTexture(0, 0, 0, 0)
      elseif it.e and it.e.complete then
        r.bg:SetColorTexture(0, 0, 0, 0)
        r.bar:SetColorTexture(0.2, 1, 0.4, 0.8)
      else
        r.bg:SetColorTexture(0, 0, 0, 0)
        r.bar:SetColorTexture(0, 0, 0, 0)
      end
      if relayout then
        r:SetHeight(h)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, y)
        r:Show()
        if it.item then
          nItem = nItem + 1
          local b = itemButton(nItem)
          b.itemID = it.item
          b:SetAttribute("item", "item:" .. it.item)
          b.icon:SetTexture(GetItemIcon and GetItemIcon(it.item) or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(it.item)))
          b:ClearAllPoints()
          b:SetPoint("RIGHT", r, "LEFT", -3, 0)
          b:Show()
        end
      end
      y = y - h - 1
    end
  end
  if relayout then
    for i = #items + 1, #rows do rows[i]:Hide() rows[i].item = nil end
    for i = nItem + 1, #itemBtns do itemBtns[i]:Hide() end
    if #items == 0 then
      local r = rows[1] or newRow(1)
      r.item = nil
      r.text:SetText(DIM .. L("No quests in your log.") .. "|r")
      r.right:SetText("")
      r.arrow:Hide()
      r.bg:SetColorTexture(0, 0, 0, 0)
      r.bar:SetColorTexture(0, 0, 0, 0)
      r:SetHeight(16)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, y)
      r:Show()
      y = y - 18
    end
    frame:SetHeight(-y + 5)
    layoutSig, pendingLayout = sig, false
  end
  frame:Show()
end

-- The little arrows turn with you.
local function turnArrows()
  if not frame or not frame:IsShown() then return end
  local pos = (NS.Core.LivePos and NS.Core.LivePos()) or NS.Core.state.pos
  for _, r in ipairs(rows) do
    if r:IsShown() and r.pt then
      local a = turnTo(r.pt, pos)
      if a then r.arrow:SetRotation(a) r.arrow:SetAlpha(0.9) else r.arrow:SetAlpha(0) end
    end
  end
end

function T.MarkDirty() dirty = true end

-- Turning ours on or off from Settings.
function T.Apply()
  if enabled() then
    hideOther()
    T.Refresh(true)
  else
    if frame then frame:Hide() end
    for _, b in ipairs(itemBtns) do if not InCombatLockdown() then b:Hide() end end
    showOther()
  end
  T.SyncQuestie(true)
end

-- Keep it current: after every replan and quest log change, at most once a second, distances
-- every two seconds as you move, arrows ten times a second.
local lastCur
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function(_, event, name)
  if event == "PLAYER_LOGIN" then
    -- 2.7.5: ours replaces Questie's tracker (turn it off in Settings, Screen & maps)
    if not db().trackerV2 then db().trackerV2 = true db().tracker = true end
    if hooksecurefunc and NS.UI and NS.UI.Update then hooksecurefunc(NS.UI, "Update", function() dirty = true end) end
    C_Timer.After(2, function() T.Refresh(true) end)
    C_Timer.After(4, function() T.SyncQuestie(true) end)
  elseif event == "ADDON_LOADED" then
    if name == "Questie" and enabled() then C_Timer.After(1, hideOther) end
  elseif event == "PLAYER_REGEN_DISABLED" then
    if frame and db().trackerHideCombat then frame:Hide() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    hideOther()
    T.Refresh(true)
  else
    if event == "QUEST_LOG_UPDATE" then wipe(ptsCache) end
    dirty = true
  end
end)
local acc, accMove = 0, 0
ev:SetScript("OnUpdate", NS.Guard("tracker", function(_, el)
  acc, accMove = acc + el, accMove + el
  if acc < 0.1 then return end
  acc = 0
  if not enabled() then return end
  turnArrows()
  local cur = NS.Core and NS.Core.current and NS.Core.current.id
  if cur ~= lastCur then lastCur = cur dirty = true T.Refresh(true) return end
  if accMove >= 2 then accMove = 0 dirty = true end
  if dirty then T.Refresh() end
end, 1.5))

T._collect, T._items = collect, function() return items end
T._openMenu, T._linkQuest, T._goTo = openMenu, linkQuest, goTo
