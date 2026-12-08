-- Swift Leveler: the card layout.
-- One window: the section you're in, a big card for what to do now (with a progress ring),
-- the next few steps as small cards, and the rest of your quest log below.
-- It replaces the main window and the quest tracker when Settings > Look > Layout is "Cards".
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local C = {}
NS.Cards = C

local W = 320
local PAD = 10
local WHITE = "Interface\\Buttons\\WHITE8x8"
local DIM = { 0.55, 0.6, 0.68 }
local LOG_ROWS = 10
local RING_DOTS = 24

local frame

function C.On()
  return SwiftLevelerDB ~= nil and (SwiftLevelerDB.layout or "cards") == "cards"
end

local function fill(f, r, g, b, a)
  local t = f:CreateTexture(nil, "BACKGROUND")
  t:SetAllPoints()
  t:SetColorTexture(r, g, b, a)
  return t
end

local function text(parent, template, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  fs:SetJustifyH(justify or "LEFT")
  return fs
end

-- A card: dark panel with a coloured edge on the left.
local function card(parent)
  local f = CreateFrame("Frame", nil, parent)
  f.bg = fill(f, 0.09, 0.11, 0.15, 0.92)
  f.edge = f:CreateTexture(nil, "ARTWORK")
  f.edge:SetPoint("TOPLEFT") f.edge:SetPoint("BOTTOMLEFT")
  f.edge:SetWidth(3)
  f.edge:SetColorTexture(1, 1, 1, 1)
  return f
end

-- Progress ring: dots around a circle, lit up to the share done.
local function ring(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  f.dots = {}
  local r = size / 2 - 3
  for i = 1, RING_DOTS do
    local a = math.pi / 2 - (i - 1) / RING_DOTS * 2 * math.pi
    local d = f:CreateTexture(nil, "ARTWORK")
    d:SetTexture(WHITE)
    d:SetSize(4, 4)
    d:SetPoint("CENTER", f, "CENTER", math.cos(a) * r, math.sin(a) * r)
    f.dots[i] = d
  end
  f.pct = text(f, "GameFontNormalSmall", "CENTER")
  f.pct:SetPoint("CENTER")
  function f:Set(share, col)
    local lit = math.floor(share * RING_DOTS + 0.5)
    for i, d in ipairs(self.dots) do
      if i <= lit then d:SetVertexColor(col[1], col[2], col[3], 1) else d:SetVertexColor(0.25, 0.28, 0.34, 0.8) end
    end
    self.pct:SetText(("%d%%"):format(math.floor(share * 100 + 0.5)))
  end
  return f
end

local function savePos()
  local p, _, rp, x, y = frame:GetPoint()
  SwiftLevelerDB.cardsPos = { p, rp, x, y }
end

local function placeDefault()
  frame:ClearAllPoints()
  frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -190)
end

local function create()
  local UI = NS.UI
  frame = CreateFrame("Frame", "SwiftLevelerCards", UIParent)
  frame:SetSize(W, 200)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if not SwiftLevelerDB.locked then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePos() end)
  local pos = SwiftLevelerDB.cardsPos
  if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else placeDefault() end
  if NS.KeepOnScreen then NS.KeepOnScreen(frame, function() SwiftLevelerDB.cardsPos = nil placeDefault() end) end

  -- header: where you are in the route, and the buttons
  local head = CreateFrame("Frame", nil, frame)
  head:SetPoint("TOPLEFT") head:SetPoint("TOPRIGHT")
  head:SetHeight(26)
  fill(head, 0.06, 0.07, 0.1, 0.92)
  frame.head = head
  local close = CreateFrame("Button", nil, head)
  close:SetSize(18, 18)
  close:SetPoint("RIGHT", -4, 0)
  local cx = text(close, "GameFontNormal", "CENTER")
  cx:SetPoint("CENTER")
  cx:SetText("|cff8899aax|r")
  close:SetScript("OnClick", function()
    SwiftLevelerCharDB.hidden = true
    UI.ApplyVisibility()
    NS.Core.msg("Hidden. Type |cffffd100/sl|r to show it again.")
  end)
  local guides = UI.FlatButton(head, UI.L("Guides"), 58, { 0.8, 0.55, 1 })
  guides:SetPoint("RIGHT", close, "LEFT", -4, 0)
  guides:SetScript("OnClick", function() if NS.Hub then NS.Hub.Toggle() elseif NS.Dungeons then NS.Dungeons.Toggle() end end)
  local bug = UI.FlatButton(head, "!", 18, { 1, 0.5, 0.4 })
  bug:SetPoint("RIGHT", guides, "LEFT", -4, 0)
  bug:SetScript("OnClick", function() if NS.Tools then NS.Tools.ShowReport() end end)
  bug.tip = { "Report a problem", "Copy what Swift Leveler sees, to send with a bug report." }
  frame.section = text(head, "GameFontNormalSmall")
  frame.section:SetPoint("LEFT", PAD, 0)
  frame.section:SetPoint("RIGHT", bug, "LEFT", -6, 0)
  frame.section:SetWordWrap(false)

  -- the card for now
  local now = card(frame)
  now:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6)
  now:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -6)
  frame.now = now
  now.ring = ring(now, 46)
  now.ring:SetPoint("TOPLEFT", 10, -10)
  now.kind = text(now, "GameFontNormalSmall")
  now.kind:SetPoint("TOPLEFT", now.ring, "TOPRIGHT", 10, 0)
  now.xp = text(now, "GameFontNormalSmall", "RIGHT")
  now.xp:SetPoint("TOPRIGHT", -PAD, -10)
  now.name = text(now, "GameFontNormalLarge")
  now.name:SetPoint("TOPLEFT", now.kind, "BOTTOMLEFT", 0, -3)
  now.name:SetPoint("RIGHT", -PAD, 0)
  now.name:SetWordWrap(true)
  now.where = text(now, "GameFontDisableSmall")
  now.where:SetPoint("TOPLEFT", now.name, "BOTTOMLEFT", 0, -3)
  now.where:SetPoint("RIGHT", -PAD, 0)
  now.body = text(now, "GameFontHighlightSmall")
  now.body:SetPoint("LEFT", PAD + 4, 0)
  now.body:SetPoint("RIGHT", -PAD, 0)
  now.body:SetSpacing(2)
  now.skip = UI.FlatButton(now, UI.L("Skip"), 56, { 0.6, 0.65, 0.72 })
  now.skip:SetPoint("BOTTOMRIGHT", -PAD, 8)
  now.skip:SetScript("OnClick", function() NS.Core.SkipCurrent() end)
  now.best = UI.FlatButton(now, UI.L("Best route"), 80, { 0.3, 1, 0.45 })
  now.best:SetPoint("RIGHT", now.skip, "LEFT", -6, 0)
  now.best:SetScript("OnClick", function() NS.Core.ClearFocus() end)

  -- the next steps, small
  frame.next = {}
  for i = 1, 3 do
    local n = card(frame)
    n:SetHeight(24)
    n.bg:SetColorTexture(0.08, 0.1, 0.13, 0.85)
    n.kind = text(n, "GameFontNormalSmall")
    n.kind:SetPoint("LEFT", 10, 0)
    n.kind:SetWidth(58)
    n.right = text(n, "GameFontDisableSmall", "RIGHT")
    n.right:SetPoint("RIGHT", -PAD, 0)
    n.name = text(n, "GameFontHighlightSmall")
    n.name:SetPoint("LEFT", n.kind, "RIGHT", 4, 0)
    n.name:SetPoint("RIGHT", n.right, "LEFT", -4, 0)
    n.name:SetWordWrap(false)
    frame.next[i] = n
  end

  -- your quest log
  local logHead = CreateFrame("Frame", nil, frame)
  logHead:SetHeight(20)
  frame.logHead = logHead
  frame.logTitle = text(logHead, "GameFontNormalSmall")
  frame.logTitle:SetPoint("LEFT", 2, 0)
  local line = logHead:CreateTexture(nil, "ARTWORK")
  line:SetHeight(1)
  line:SetPoint("LEFT", frame.logTitle, "RIGHT", 6, 0)
  line:SetPoint("RIGHT")
  line:SetColorTexture(0.3, 0.34, 0.42, 0.7)
  frame.log = {}
  for i = 1, LOG_ROWS do
    local b = CreateFrame("Button", nil, frame)
    b:SetHeight(18)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    b.right = text(b, "GameFontNormalSmall", "RIGHT")
    b.right:SetPoint("RIGHT", -4, 0)
    b.left = text(b, "GameFontHighlightSmall")
    b.left:SetPoint("LEFT", 4, 0)
    b.left:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
    b.left:SetWordWrap(false)
    b:SetScript("OnClick", function(self, button)
      local e, T = self.e, NS.Tracker
      if not e then return end
      if button == "RightButton" then if T._openMenu then T._openMenu(e) end return end
      if IsShiftKeyDown() then if T._linkQuest then T._linkQuest(e) end return end
      NS.Core.Focus(e.id)
      if e.best and T.ShowOnMap then T.ShowOnMap(e.best, e.pts, e.complete and ("Hand in: " .. e.name) or e.name) end
    end)
    b:SetScript("OnEnter", function(self)
      local e = self.e
      if not e then return end
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText(e.name)
      if e.complete then GameTooltip:AddLine("Ready to hand in" .. (e.best and e.best.label and (" to " .. e.best.label) or ""), 0.4, 1, 0.4)
      else for _, o in ipairs(e.objs or {}) do
        GameTooltip:AddDoubleLine(o.name, (o.need or 0) > 1 and ("%d/%d"):format(o.have or 0, o.need) or "", 1, 1, 1, 1, 0.82, 0)
      end end
      if e.zone then GameTooltip:AddLine(e.zone, 0.55, 0.6, 0.68) end
      GameTooltip:AddLine("Click: go there  ·  Shift-click: link  ·  Right-click: more", 0.55, 0.6, 0.68)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip_Hide() end)
    frame.log[i] = b
  end
  frame.more = text(frame, "GameFontDisableSmall")

  -- level and pace
  frame.foot = text(frame, "GameFontDisableSmall")
  frame.foot:SetPoint("LEFT", PAD, 0)
  frame.foot:SetPoint("RIGHT", -PAD, 0)
  frame.foot:SetWordWrap(true)

  -- a status line for when there is nothing to show
  frame.status = text(frame, "GameFontHighlightSmall")
  frame.status:SetPoint("TOPLEFT", head, "BOTTOMLEFT", PAD, -10)
  frame.status:SetPoint("RIGHT", -PAD, 0)
  frame.status:SetWordWrap(true)

  if UI.WindowScale then pcall(function() frame:SetScale(UI.WindowScale()) end) end
end

local function h(fs) local v = fs:GetStringHeight() or 0 if v < 1 then v = 12 end return v end

local function questLines(info)
  local out = {}
  if info.instr then out[#out + 1] = "|cffffd100»|r " .. info.instr end
  for _, l in ipairs(info.objectives or {}) do out[#out + 1] = l end
  for i, n in ipairs(info.notes or {}) do
    if i > 3 then break end
    out[#out + 1] = "|cffaab4c0" .. n .. "|r"
  end
  return table.concat(out, "\n")
end

local function logEntries()
  local T = NS.Tracker
  if not (T and T._collect) then return {} end
  local ok, list = pcall(T._collect)
  if not ok or type(list) ~= "table" then return {} end
  local out = {}
  for _, e in ipairs(list) do if not e.current then out[#out + 1] = e end end
  -- ready to hand in first, then nearest
  table.sort(out, function(a, b)
    if (a.complete and true or false) ~= (b.complete and true or false) then return a.complete and true or false end
    return (a.dist or 1e9) < (b.dist or 1e9)
  end)
  return out
end

local function progressText(e)
  if e.complete then return "|cff33ff66Done|r" end
  local have, need = 0, 0
  for _, o in ipairs(e.objs or {}) do have, need = have + math.min(o.have or 0, o.need or 1), need + math.max(1, o.need or 1) end
  if need > 0 then return ("|cffffd100%d/%d|r"):format(have, need) end
  return ""
end

local function levelHex(lvl)
  if lvl and GetQuestDifficultyColor then
    local ok, c = pcall(GetQuestDifficultyColor, lvl)
    if ok and c then return ("|cff%02x%02x%02x"):format(math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255)) end
  end
  return "|cffffffff"
end

-- Lay it all out from what the main window worked out this update.
function C.Refresh()
  if not C.On() then if frame then frame:Hide() end return end
  if not frame then create() end
  if SwiftLevelerCharDB and SwiftLevelerCharDB.hidden then frame:Hide() return end
  frame:Show()
  local UI = NS.UI
  local info = UI.cardInfo
  local y = 26
  local status = UI.statusText

  if status or not info then
    frame.section:SetText("|cffffd100SWIFT LEVELER|r")
    frame.status:SetText(status or "Looking for your next quest...")
    frame.status:Show()
    frame.now:Hide()
    for _, n in ipairs(frame.next) do n:Hide() end
    y = y + 10 + h(frame.status) + 6
  else
    frame.status:Hide()
    local section = info.mode ~= "" and info.mode or ("LEVEL " .. (UnitLevel("player") or 1))
    frame.section:SetText("|cffffd100" .. section .. "|r")

    local now = frame.now
    local col = info.col or DIM
    now:Show()
    now.edge:SetColorTexture(col[1], col[2], col[3], 1)
    now.kind:SetText(("|cff%02x%02x%02x%s|r"):format(math.floor(col[1] * 255), math.floor(col[2] * 255), math.floor(col[3] * 255), info.kind or ""))
    now.xp:SetText(info.xp ~= "" and ("|cff8899aa" .. info.xp .. "|r") or "")
    now.name:SetText(info.name or "")
    now.where:SetText(info.where or "")
    local share = (info.need or 0) > 0 and math.min(1, (info.have or 0) / info.need) or 0
    now.ring:Set(share, col)
    now.ring:SetShown((info.need or 0) > 0)
    if not now.ring:IsShown() then
      now.kind:ClearAllPoints() now.kind:SetPoint("TOPLEFT", 12, -10)
    else
      now.kind:ClearAllPoints() now.kind:SetPoint("TOPLEFT", now.ring, "TOPRIGHT", 10, 0)
    end
    now.body:SetText(questLines(info))
    local top = 10 + h(now.kind) + 3 + h(now.name) + 3 + h(now.where)
    if now.ring:IsShown() then top = math.max(top, 10 + 46) end
    now.body:ClearAllPoints()
    now.body:SetPoint("TOPLEFT", now, "TOPLEFT", PAD + 4, -(top + 8))
    now.body:SetPoint("RIGHT", -PAD, 0)
    local bodyH = (now.body:GetText() or "") ~= "" and h(now.body) or 0
    now.best:SetShown(info.showBest == true)
    local cardH = top + 8 + bodyH + 8 + 20 + 8
    now:SetHeight(cardH)
    y = y + 6 + cardH

    for i, n in ipairs(frame.next) do
      local u = info.upcoming and info.upcoming[i]
      if u and not SwiftLevelerDB.compact then
        n:Show()
        n:ClearAllPoints()
        n:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(y + 4))
        n:SetPoint("RIGHT", frame, "RIGHT")
        n.edge:SetColorTexture(u.col[1], u.col[2], u.col[3], 0.9)
        n.kind:SetText(("|cff%02x%02x%02x%s|r"):format(math.floor(u.col[1] * 255), math.floor(u.col[2] * 255), math.floor(u.col[3] * 255), u.kind))
        n.name:SetText(u.name)
        n.right:SetText(u.right or "")
        n:SetAlpha(1 - (i - 1) * 0.18)
        y = y + 4 + 24
      else
        n:Hide()
      end
    end
  end

  -- your quest log, under the route
  local entries = logEntries()
  local st = NS.Core.state or {}
  if #entries > 0 then
    frame.logHead:Show()
    frame.logHead:ClearAllPoints()
    frame.logHead:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD - 2, -(y + 8))
    frame.logHead:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
    frame.logTitle:SetText(("|cff8899aaIN YOUR LOG  ·  %d/%d|r"):format(st.logCount or (#entries + 1), st.logMax or 20))
    y = y + 8 + 20
  else
    frame.logHead:Hide()
  end
  local shown = 0
  for i, b in ipairs(frame.log) do
    local e = entries[i]
    if e then
      shown = shown + 1
      b.e = e
      b:Show()
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD - 4, -y)
      b:SetPoint("RIGHT", frame, "RIGHT", -PAD + 4, 0)
      b.left:SetText(("%s[%d]|r %s%s|r"):format(levelHex(e.level), e.level or 0, e.complete and "|cff66dd66" or "|cffe8e8e8", e.name or ""))
      b.right:SetText(progressText(e))
      y = y + 18
    else
      b.e = nil
      b:Hide()
    end
  end
  if #entries > shown then
    frame.more:Show()
    frame.more:ClearAllPoints()
    frame.more:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -(y + 2))
    frame.more:SetText(("+%d more  ·  /sl tracker for all"):format(#entries - shown))
    y = y + 2 + h(frame.more)
  else
    frame.more:Hide()
  end

  local rate = info and info.rate
  if rate and rate ~= "" then
    frame.foot:Show()
    frame.foot:SetText(rate)
    frame.foot:ClearAllPoints()
    frame.foot:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -(y + 10))
    frame.foot:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
    y = y + 10 + h(frame.foot)
  else
    frame.foot:Hide()
  end
  frame:SetHeight(y + 8)
end

function C.Visibility(hidden)
  if not C.On() or hidden then if frame then frame:Hide() end return end
  C.Refresh()
end

-- Settings > Layout changed: swap windows, tracker and item button over.
function C.Apply()
  local UI = NS.UI
  if UI and UI.ApplyVisibility then UI.ApplyVisibility() end
  if NS.Tracker and NS.Tracker.Refresh then pcall(NS.Tracker.Refresh, true) end
  if NS.Extras and NS.Extras.AnchorItemButton then NS.Extras.AnchorItemButton() end
  if C.On() then C.Refresh() elseif frame then frame:Hide() end
end

function C.Frame() return frame end

-- Follow the main window's updates and the quest log's.
local hooked = false
function C.Hook()
  if hooked then return end
  hooked = true
  local UI = NS.UI
  if UI then
    hooksecurefunc(UI, "Update", function() if C.On() then C.Refresh() end end)
    hooksecurefunc(UI, "SetStatus", function() if C.On() then C.Refresh() end end)
  end
  if NS.Tracker and NS.Tracker.Refresh then
    hooksecurefunc(NS.Tracker, "Refresh", function() if C.On() and frame and frame:IsShown() then C.Refresh() end end)
  end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  C.Hook()
  if NS.Extras and NS.Extras.AnchorItemButton then NS.Extras.AnchorItemButton() end
end)
