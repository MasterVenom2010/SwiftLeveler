-- Swift Leveler: quest tracker. Takes the place of Questie's tracker (Questie keeps its data and
-- map pins). Quests come in the order you'll do them: the one you're on first and open, with what
-- to do now and where to hand it in; then the rest of your route; quests off the route last.
-- Click a quest to follow it, Shift-click to link it, right-click for more.

local ADDON, NS = ...
local T = {}
NS.Tracker = T

local GOLD, DIM, GREEN, GRAY, WHITE, ORANGE = "|cffffd100", "|cff8899aa", "|cff33ff66", "|cff9d9d9d", "|cffffffff", "|cffff9933"
local WIDTH, MAX_SHOWN = 250, 12

local frame, header, rows = nil, nil, {}
local dirty, lastBuild = true, 0

local function db() return SwiftLevelerDB end
local function enabled()
  return db() and db().tracker == true and not (SwiftLevelerCharDB and SwiftLevelerCharDB.hidden)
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
    OnAccept = function() ReloadUI() end,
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
-- The list.
---------------------------------------------------------------------------------------------

-- Every quest in your log, in the order you'll do them.
local function collect()
  local C, Pl = NS.Core, NS.Planner
  local st = C.state
  local rank, xpOf = {}, {}
  local cur = C.current and C.current.id
  for i, s in ipairs(C.steps or {}) do
    if s.id and st.log[s.id] and not rank[s.id] then rank[s.id] = i end
    if s.id and s.xp and not xpOf[s.id] then xpOf[s.id] = s.xp end
  end
  local list = {}
  for id, q in pairs(st.log) do
    local name = (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)) or Pl.QuestName(id) or ("Quest " .. id)
    local lvl = q.level or Pl.QuestLevel(id) or UnitLevel("player")
    local gray = lvl < (UnitLevel("player") or 1) - ((st.trivialRange) or 5)
    list[#list + 1] = { id = id, name = name, level = lvl, complete = q.complete, failed = q.failed,
      rank = (id == cur) and 0 or rank[id], gray = gray, xp = xpOf[id] or (Pl.QuestXP and Pl.QuestXP(id, UnitLevel("player"))) }
  end
  table.sort(list, function(a, b)
    if (a.rank ~= nil) ~= (b.rank ~= nil) then return a.rank ~= nil end
    if a.rank and b.rank and a.rank ~= b.rank then return a.rank < b.rank end
    if a.complete ~= b.complete then return a.complete == true end
    if a.level ~= b.level then return a.level < b.level end
    return a.name < b.name
  end)
  return list
end

-- Objective progress in one short bit: "3/9" or "2 of 3 done".
local function shortProgress(id)
  local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
  if not objs or #objs == 0 then return nil end
  if #objs == 1 then
    local o = objs[1]
    if (o.numRequired or 0) > 1 then return ("%d/%d"):format(o.numFulfilled or 0, o.numRequired) end
    return nil
  end
  local n = 0
  for _, o in ipairs(objs) do if o.finished then n = n + 1 end end
  return ("%d of %d done"):format(n, #objs)
end

local function entryText(e, open)
  local UI = NS.UI
  local lines = {}
  local title = ("%s(%d)|r %s%s|r"):format(levelColor(e.level), e.level, open and GOLD or WHITE, e.name)
  local tag
  if e.failed then tag = "|cffff4444failed|r"
  elseif e.complete then tag = GREEN .. "hand in" .. ((e.xp and e.xp > 0) and ("  +" .. (e.xp >= 1000 and ("%.1fk"):format(e.xp / 1000) or e.xp)) or "") .. "|r"
  elseif e.gray then tag = GRAY .. "low XP · drop?|r"
  elseif not e.rank then tag = DIM .. "off route|r"
  elseif not open then tag = shortProgress(e.id) and (DIM .. shortProgress(e.id) .. "|r") end
  lines[1] = title .. (tag and ("  " .. tag) or "")
  if open then
    if e.complete then
      local where = UI.FinisherWhere and UI.FinisherWhere(e.id)
      if where then lines[#lines + 1] = ("   %sHand in to|r %s"):format(GREEN, where) end
    else
      local objLines = UI.ObjectiveLines(e.id)
      for _, l in ipairs(objLines) do lines[#lines + 1] = "   " .. l end
      local cur = NS.Core.current
      if cur and cur.id == e.id and UI.QuestStage then
        local ok, stage = pcall(UI.QuestStage, cur, NS.Core.state)
        if ok and stage then
          for _, l in ipairs(stage) do
            local plain = strip(l)
            if plain:find("^Now:") or plain:find("^Then:") or plain:find("^All done") then lines[#lines + 1] = "   " .. l end
          end
        end
      else
        local where = UI.FinisherWhere and UI.FinisherWhere(e.id)
        if where then lines[#lines + 1] = ("   %sThen:|r hand in to %s"):format(DIM, where) end
      end
    end
  end
  return table.concat(lines, "\n")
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
  SelectQuestLogEntry(idx)
  SetAbandonQuest()
  -- the game's own "Abandon quest?" asks before anything happens
  StaticPopup_Show("ABANDON_QUEST", GetAbandonQuestName and GetAbandonQuestName() or e.name)
end

local menu
local function openMenu(e)
  local C = NS.Core
  local entries = {
    { "Follow this quest", function() C.Focus(e.id) end },
    { "Skip it for now", function() SwiftLevelerCharDB.ignored[e.id] = true C.lastSkipped = e.id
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

local function savePos()
  local l, t = frame:GetLeft(), frame:GetTop()
  if l and t then db().trackerPos2 = { l, t } end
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
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("TOPLEFT", 7, -2)
  b.text:SetWidth(WIDTH - 22)
  b.text:SetJustifyH("LEFT")
  b.text:SetWordWrap(true)
  b.text:SetSpacing(2)
  b:SetScript("OnClick", function(self, button)
    local e = self.entry
    if not e then return end
    if e.more then
      db().trackerShowAll = not db().trackerShowAll
      T.Refresh(true)
      return
    end
    if button == "RightButton" then openMenu(e)
    elseif IsShiftKeyDown() then linkQuest(e)
    else NS.Core.Focus(e.id) end
  end)
  b:SetScript("OnEnter", function(self)
    local e = self.entry
    if not e or e.more then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(e.name, 1, 0.82, 0)
    for _, l in ipairs((NS.UI.ObjectiveLines(e.id))) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    local where = NS.UI.FinisherWhere and NS.UI.FinisherWhere(e.id)
    if where then GameTooltip:AddLine("Hand in: " .. where, 0.6, 0.7, 0.8, true) end
    GameTooltip:AddLine("Click: follow it.  Shift-click: link it.  Right-click: more.", 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = b
  return b
end

local function create()
  frame = CreateFrame("Frame", "SwiftLevelerTracker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetWidth(WIDTH)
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
      if NS.Settings and NS.Settings.Toggle then NS.Settings.Toggle("quests") end
      return
    end
    db().trackerFolded = not db().trackerFolded
    T.Refresh(true)
  end)
  header:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Swift Leveler quests", 1, 0.82, 0)
    GameTooltip:AddLine("Click: fold or open.  Drag: move.  Right-click: settings.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  header:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function applyFont(fs, size)
  local path = fs:GetFont()
  if path then fs:SetFont(path, size, "") end
end

function T.Refresh(force)
  if not enabled() then
    if frame then frame:Hide() end
    return
  end
  if not (NS.Core and NS.Core.state and NS.Core.state.log) then return end
  if not frame then create() end
  if db().trackerHideCombat and InCombatLockdown() then frame:Hide() return end
  hideOther()
  local now = GetTime()
  if not force and not dirty and now - lastBuild < 1 then return end
  dirty, lastBuild = false, now

  local list = collect()
  local st = NS.Core.state
  header.title:SetText("|cff33ccffSwift|r Quests")
  header.count:SetText(("%d/%d"):format(st.logCount or #list, st.logMax or 20))
  local folded = db().trackerFolded
  header.fold:SetTexture(folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")

  local shown = {}
  if folded then
    if list[1] then shown[1] = list[1] end
  else
    local limit = db().trackerShowAll and #list or math.min(#list, db().trackerMax or MAX_SHOWN)
    for i = 1, limit do shown[i] = list[i] end
    if #list > (db().trackerMax or MAX_SHOWN) then
      shown[#shown + 1] = { more = true, n = #list - limit }
    end
  end

  local size = db().trackerFont or 11
  local y = -24
  for i, e in ipairs(shown) do
    local r = rows[i] or newRow(i)
    r.entry = e
    applyFont(r.text, size)
    if e.more then
      r.text:SetText(DIM .. (db().trackerShowAll and "Show fewer" or ("+ %d more quests"):format(e.n)) .. "|r")
      r.bar:SetColorTexture(0, 0, 0, 0)
      r.bg:SetColorTexture(0, 0, 0, 0)
    else
      local open = (i == 1) and not e.gray
      r.text:SetText(entryText(e, open))
      if open then
        r.bar:SetColorTexture(1, 0.82, 0, 0.9)
        r.bg:SetColorTexture(1, 0.82, 0, 0.07)
      elseif e.complete then
        r.bar:SetColorTexture(0.2, 1, 0.4, 0.8)
        r.bg:SetColorTexture(0, 0, 0, 0)
      else
        r.bar:SetColorTexture(0, 0, 0, 0)
        r.bg:SetColorTexture(0, 0, 0, 0)
      end
    end
    local h = math.max(14, (r.text:GetStringHeight() or 12) + 5)
    r:SetHeight(h)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, y)
    r:Show()
    y = y - h - 2
  end
  for i = #shown + 1, #rows do rows[i]:Hide() rows[i].entry = nil end
  if #list == 0 then
    local r = rows[1] or newRow(1)
    r.entry = nil
    r.text:SetText(DIM .. "No quests in your log.|r")
    r:SetHeight(16)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, y)
    r:Show()
    y = y - 18
  end
  frame:SetHeight(-y + 4)
  frame:Show()
end

function T.MarkDirty() dirty = true end

-- Turning ours on or off from Settings.
function T.Apply()
  if enabled() then
    hideOther()
    T.Refresh(true)
  else
    if frame then frame:Hide() end
    showOther()
  end
  T.SyncQuestie(true)
end

-- Keep it current: after every replan and quest log change, at most once a second (and right
-- away when the current quest changes).
local lastCur
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("ADDON_LOADED")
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
    dirty = true
  end
end)
local acc = 0
ev:SetScript("OnUpdate", function(_, el)
  acc = acc + el
  if acc < 0.25 then return end
  acc = 0
  if not enabled() then return end
  local cur = NS.Core and NS.Core.current and NS.Core.current.id
  if cur ~= lastCur then lastCur = cur dirty = true T.Refresh(true) return end
  if dirty then T.Refresh() end
end)

T._collect, T._entryText = collect, entryText
