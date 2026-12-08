-- Swift Leveler: the card layout.
-- The section you're in, a big card for what to do now (with a progress ring), the next steps
-- as small cards, and the rest of your quest log, quiet, underneath. When a step is done its
-- card slides away and the next one rises into its place. Buttons show when the mouse is over it.
-- Settings > Look > Layout switches back to the classic window and tracker.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local C = {}
NS.Cards = C

local W = 300
local GAP = 6
local BIG_H = 84
local SMALL_H = 40
local HEAD_H = 36
local RING = 44
local DOTS = 72
local LOG_ROWS = 6
local MEDIA = "Interface\\AddOns\\SwiftLeveler\\media\\"
local ROUND = MEDIA .. "round"
local RINGTEX = MEDIA .. "ring"
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"

local GOLD = { 1, 0.82, 0.3 }
local GREEN = { 0.35, 0.95, 0.55 }
local DIM = { 0.7, 0.74, 0.8 }
local CARD_BG = { 0.07, 0.08, 0.12, 0.88 }

local frame

function C.On()
  return SwiftLevelerDB ~= nil and (SwiftLevelerDB.layout or "cards") == "cards"
end

local function ease(t) t = math.max(0, math.min(1, t)) return t * t * (3 - 2 * t) end
local function hexOf(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) end
local function plain(t) return ((t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function font(parent, template, size, col, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  if size and fs.GetFont then
    local f, _, flags = fs:GetFont()
    if f then fs:SetFont(f, size, flags) end
  end
  if col then fs:SetTextColor(col[1], col[2], col[3], col[4] or 1) end
  fs:SetJustifyH(justify or "LEFT")
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.8)
  return fs
end

-- A rounded panel: four quarter circles for the corners, plain fills between them.
local function rounded(f, r, col)
  local parts = {}
  local function tex()
    local t = f:CreateTexture(nil, "BACKGROUND")
    parts[#parts + 1] = t
    return t
  end
  local corners = { { "TOPLEFT", 0, 0.5, 0, 0.5 }, { "TOPRIGHT", 0.5, 1, 0, 0.5 }, { "BOTTOMLEFT", 0, 0.5, 0.5, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 } }
  for _, c in ipairs(corners) do
    local t = tex()
    t:SetTexture(ROUND)
    t:SetTexCoord(c[2], c[3], c[4], c[5])
    t:SetSize(r, r)
    t:SetPoint(c[1])
  end
  local mid = tex()
  mid:SetPoint("TOPLEFT", r, 0) mid:SetPoint("BOTTOMRIGHT", -r, 0)
  mid:SetTexture("Interface\\Buttons\\WHITE8x8")
  local left = tex()
  left:SetPoint("TOPLEFT", 0, -r) left:SetPoint("BOTTOMLEFT", 0, r) left:SetWidth(r)
  left:SetTexture("Interface\\Buttons\\WHITE8x8")
  local right = tex()
  right:SetPoint("TOPRIGHT", 0, -r) right:SetPoint("BOTTOMRIGHT", 0, r) right:SetWidth(r)
  right:SetTexture("Interface\\Buttons\\WHITE8x8")
  function f:SetPanelColor(r2, g, b, a) for _, t in ipairs(parts) do t:SetVertexColor(r2, g, b, a) end end
  f:SetPanelColor(col[1], col[2], col[3], col[4])
end

-- Progress ring: a faint full ring, and the done part drawn over it in the step's colour.
local function ring(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(RING, RING)
  local bg = f:CreateTexture(nil, "ARTWORK")
  bg:SetTexture(RINGTEX)
  bg:SetAllPoints()
  bg:SetVertexColor(1, 1, 1, 0.15)
  local thick = RING * 0.12 * 2
  local rad = RING / 2 - 0.5 - RING * 0.12
  f.dots = {}
  for i = 1, DOTS do
    local a = math.pi / 2 - (i - 0.5) / DOTS * 2 * math.pi
    local d = f:CreateTexture(nil, "OVERLAY")
    d:SetTexture(ROUND)
    d:SetSize(thick, thick)
    d:SetPoint("CENTER", f, "CENTER", math.cos(a) * rad, math.sin(a) * rad)
    d:Hide()
    f.dots[i] = d
  end
  f.label = font(f, "GameFontHighlight", 12, nil, "CENTER")
  f.label:SetPoint("CENTER", 0, 0)
  f.check = f:CreateTexture(nil, "OVERLAY")
  f.check:SetTexture(CHECK)
  f.check:SetSize(22, 22)
  f.check:SetPoint("CENTER")
  f.check:Hide()
  f.shown = 0
  function f:Draw(share, col)
    local lit = math.floor(share * DOTS + 0.5)
    for i, d in ipairs(self.dots) do
      if i <= lit then d:SetVertexColor(col[1], col[2], col[3], 1) d:Show() else d:Hide() end
    end
  end
  return f
end

-- The big card: ring on the left; kind, quest, what to do, where.
local function bigCard(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetSize(W, BIG_H)
  f:RegisterForClicks("LeftButtonUp")
  rounded(f, 8, CARD_BG)
  f.edge = f:CreateTexture(nil, "BORDER")
  f.edge:SetTexture(ROUND)
  f.edge:SetPoint("TOPLEFT", 0, -3) f.edge:SetPoint("BOTTOMLEFT", 0, 3)
  f.edge:SetWidth(4)
  f.ring = ring(f)
  f.ring:SetPoint("LEFT", 12, 0)
  f.kind = font(f, "GameFontNormalSmall", 10)
  f.kind:SetPoint("TOPLEFT", 66, -12)
  f.title = font(f, "GameFontHighlightLarge", 15, { 1, 1, 1 })
  f.title:SetPoint("TOPLEFT", f.kind, "BOTTOMLEFT", 0, -3)
  f.title:SetPoint("RIGHT", -10, 0)
  f.title:SetWordWrap(false)
  f.line = font(f, "GameFontNormal", 12, { 1, 0.88, 0.4 })
  f.line:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
  f.line:SetPoint("RIGHT", -10, 0)
  f.line:SetWordWrap(true)
  f.detail = font(f, "GameFontHighlightSmall", 10, DIM)
  f.detail:SetPoint("TOPLEFT", f.line, "BOTTOMLEFT", 0, -3)
  f.detail:SetPoint("RIGHT", -10, 0)
  f.detail:SetWordWrap(false)
  return f
end

local function smallCard(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetSize(W, SMALL_H)
  f:RegisterForClicks("LeftButtonUp")
  rounded(f, 7, CARD_BG)
  f.edge = f:CreateTexture(nil, "BORDER")
  f.edge:SetTexture(ROUND)
  f.edge:SetPoint("TOPLEFT", 0, -3) f.edge:SetPoint("BOTTOMLEFT", 0, 3)
  f.edge:SetWidth(4)
  f.kind = font(f, "GameFontNormalSmall", 9)
  f.kind:SetPoint("TOPLEFT", 14, -7)
  f.dist = font(f, "GameFontHighlightSmall", 10, DIM, "RIGHT")
  f.dist:SetPoint("BOTTOMRIGHT", -12, 8)
  f.title = font(f, "GameFontHighlight", 12, { 1, 1, 1, 0.9 })
  f.title:SetPoint("BOTTOMLEFT", 14, 7)
  f.title:SetPoint("RIGHT", f.dist, "LEFT", -6, 0)
  f.title:SetWordWrap(false)
  return f
end

local function hoverButton(parent, label, width, col)
  local b = NS.UI.FlatButton(parent, label, width, col)
  b:SetHeight(18)
  b:SetAlpha(0)
  return b
end

local function savePos()
  local p, _, rp, x, y = frame:GetPoint()
  SwiftLevelerDB.cardsPos = { p, rp, x, y }
end

local function placeDefault()
  frame:ClearAllPoints()
  frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -190)
end

local update -- below

local function create()
  local UI = NS.UI
  frame = CreateFrame("Frame", "SwiftLevelerCards", UIParent)
  frame:SetSize(W, 200)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  local pos = SwiftLevelerDB.cardsPos
  if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else placeDefault() end
  if NS.KeepOnScreen then NS.KeepOnScreen(frame, function() SwiftLevelerDB.cardsPos = nil placeDefault() end) end

  -- header: route name over the section; drag it to move the window
  local head = CreateFrame("Frame", nil, frame)
  head:SetPoint("TOPLEFT") head:SetPoint("TOPRIGHT")
  head:SetHeight(HEAD_H)
  head:EnableMouse(true)
  head:RegisterForDrag("LeftButton")
  head:SetScript("OnDragStart", function() if not SwiftLevelerDB.locked then frame:StartMoving() end end)
  head:SetScript("OnDragStop", function() frame:StopMovingOrSizing() savePos() end)
  frame.head = head
  frame.route = font(head, "GameFontNormalSmall", 10, GOLD)
  frame.route:SetPoint("TOPLEFT", 4, -4)
  frame.section = font(head, "GameFontHighlight", 14, { 1, 1, 1, 0.92 })
  frame.section:SetPoint("TOPLEFT", frame.route, "BOTTOMLEFT", 0, -2)
  frame.section:SetPoint("RIGHT", -4, 0)
  frame.section:SetWordWrap(false)

  -- buttons, shown while the mouse is over the window
  local close = hoverButton(head, "x", 18, { 0.7, 0.74, 0.8 })
  close:SetPoint("TOPRIGHT", 0, -2)
  close:SetScript("OnClick", function()
    SwiftLevelerCharDB.hidden = true
    UI.ApplyVisibility()
    NS.Core.msg("Hidden. Type |cffffd100/sl|r to show it again.")
  end)
  local guides = hoverButton(head, UI.L("Guides"), 54, { 0.8, 0.55, 1 })
  guides:SetPoint("RIGHT", close, "LEFT", -4, 0)
  guides:SetScript("OnClick", function() if NS.Hub then NS.Hub.Toggle() elseif NS.Dungeons then NS.Dungeons.Toggle() end end)
  local bug = hoverButton(head, "!", 18, { 1, 0.5, 0.4 })
  bug:SetPoint("RIGHT", guides, "LEFT", -4, 0)
  bug:SetScript("OnClick", function() if NS.Tools then NS.Tools.ShowReport() end end)
  bug.tip = { "Report a problem", "Copy what Swift Leveler sees, to send with a bug report." }
  frame.buttons = { close, guides, bug }

  -- cards: the one leaving, the one now, and the ones after
  frame.ghost = bigCard(frame)
  frame.ghost:EnableMouse(false)
  frame.ghost:Hide()
  frame.now = bigCard(frame)
  frame.now.skip = hoverButton(frame.now, UI.L("Skip"), 44, { 0.7, 0.74, 0.8 })
  frame.now.skip:SetPoint("TOPRIGHT", -8, -8)
  frame.now.skip:SetScript("OnClick", function() NS.Core.SkipCurrent() end)
  frame.now.best = hoverButton(frame.now, UI.L("Best route"), 70, GREEN)
  frame.now.best:SetPoint("RIGHT", frame.now.skip, "LEFT", -4, 0)
  frame.now.best:SetScript("OnClick", function() NS.Core.ClearFocus() end)
  frame.buttons[#frame.buttons + 1] = frame.now.skip
  frame.buttons[#frame.buttons + 1] = frame.now.best
  frame.now:SetScript("OnClick", function()
    local info = UI.cardInfo
    local cur = NS.Core.current
    if cur and cur.target and cur.target.pt and NS.Tracker and NS.Tracker.ShowOnMap then
      local p = { pt = cur.target.pt, label = cur.target.label }
      NS.Tracker.ShowOnMap(p, { p }, (info and info.title) or cur.name or "There")
    end
  end)
  frame.now:SetScript("OnEnter", function(self)
    self:SetPanelColor(0.1, 0.12, 0.17, 0.92)
    local info = UI.cardInfo
    if not info then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(plain(info.name))
    if info.instr then GameTooltip:AddLine(plain(info.instr), 1, 0.88, 0.4, true) end
    for _, l in ipairs(info.objectives or {}) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    for _, n in ipairs(info.notes or {}) do GameTooltip:AddLine(n, 0.7, 0.74, 0.8, true) end
    GameTooltip:AddLine("Click: show it on the map", 0.55, 0.6, 0.68)
    GameTooltip:Show()
  end)
  frame.now:SetScript("OnLeave", function(self) self:SetPanelColor(unpack(CARD_BG)) GameTooltip_Hide() end)

  frame.next = {}
  for i = 1, 3 do
    local n = smallCard(frame)
    n:SetScript("OnClick", function(self)
      if self.u and self.u.id then NS.Core.Focus(self.u.id) end
    end)
    n:SetScript("OnEnter", function(self)
      self:SetPanelColor(0.1, 0.12, 0.17, 0.92)
      if not self.u then return end
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText(plain(self.u.name))
      if self.u.id then GameTooltip:AddLine("Click: do this one now", 0.55, 0.6, 0.68) end
      GameTooltip:Show()
    end)
    n:SetScript("OnLeave", function(self) self:SetPanelColor(unpack(CARD_BG)) GameTooltip_Hide() end)
    frame.next[i] = n
  end

  -- your quest log, quiet, under the route
  frame.logTitle = font(frame, "GameFontNormalSmall", 10, DIM)
  frame.log = {}
  for i = 1, LOG_ROWS do
    local b = CreateFrame("Button", nil, frame)
    b:SetHeight(17)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    b.right = font(b, "GameFontHighlightSmall", 11, DIM, "RIGHT")
    b.right:SetPoint("RIGHT", -4, 0)
    b.left = font(b, "GameFontHighlightSmall", 11, DIM)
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
      self.left:SetTextColor(1, 1, 1) self.right:SetTextColor(1, 1, 1)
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
    b:SetScript("OnLeave", function(self)
      self.left:SetTextColor(DIM[1], DIM[2], DIM[3]) self.right:SetTextColor(DIM[1], DIM[2], DIM[3])
      GameTooltip_Hide()
    end)
    frame.log[i] = b
  end
  frame.more = font(frame, "GameFontHighlightSmall", 10, { 0.55, 0.6, 0.68 })

  -- level line and a thin XP bar
  frame.foot = font(frame, "GameFontHighlightSmall", 10, DIM)
  frame.foot:SetWordWrap(true)
  frame.xpBg = frame:CreateTexture(nil, "BACKGROUND")
  frame.xpBg:SetHeight(3)
  frame.xpBg:SetColorTexture(1, 1, 1, 0.12)
  frame.xp = frame:CreateTexture(nil, "ARTWORK")
  frame.xp:SetHeight(3)
  frame.xp:SetColorTexture(0.6, 0.4, 1, 0.95)

  frame.anim = 1
  frame.hover = 0
  frame.upcoming = {}
  frame:SetScript("OnUpdate", function(self, dt) update(self, math.min(dt or 0, 0.1)) end)
  if UI.WindowScale then pcall(function() frame:SetScale(UI.WindowScale()) end) end
end

-- What goes on the big card for a step.
local function fillBig(card, info)
  local col = info.col or DIM
  card.edge:SetVertexColor(col[1], col[2], col[3], 1)
  card.kind:SetText(hexOf(col) .. (info.kind or "") .. "|r")
  local title = info.title or plain(info.name)
  if info.level then title = title .. ("  |cff8899aa%d|r"):format(info.level) end
  card.title:SetText(title)
  local line = info.instr and plain(info.instr):gsub("%.$", "") or ""
  card.line:SetText(line)
  local where = {}
  if info.label and info.label ~= "" and not line:find(info.label, 1, true) then where[#where + 1] = info.label end
  if info.zone then where[#where + 1] = info.zone end
  if info.dist then where[#where + 1] = info.dist end
  card.detail:SetText(table.concat(where, "  ·  "))
  local r = card.ring
  r.check:Hide()
  r.label:SetText("")
  local done = info.kindKey == "do" and (info.need or 0) > 0 and (info.have or 0) >= info.need
  if done then
    r.check:Show()
    r.col = GREEN
  elseif info.kindKey == "turnin" then
    r.label:SetText(hexOf(GREEN) .. "?|r")
    r.col = GREEN
  elseif info.kindKey == "pickup" then
    r.label:SetText(hexOf(GOLD) .. "!|r")
    r.col = GOLD
  elseif (info.need or 0) > 0 then
    r.label:SetText(("%d/%d"):format(info.have or 0, info.need))
    r.col = col
  else
    r.col = col
  end
  local target = 0
  if done or info.kindKey == "turnin" then target = 1
  elseif (info.need or 0) > 0 then target = math.min(1, (info.have or 0) / info.need) end
  r.target = target
  -- one or two lines of instruction
  local lineH = line ~= "" and (card.line:GetStringHeight() or 0) or 0
  if lineH < 1 and line ~= "" then lineH = 14 end
  card.h = math.max(BIG_H, 12 + 12 + 3 + 17 + 4 + lineH + 3 + 12 + 12)
  card:SetHeight(card.h)
end

-- copy the big card's look onto the ghost that slides away
local function copyBig(from, to)
  to.edge:SetVertexColor(from.edge:GetVertexColor())
  to.kind:SetText(from.kind:GetText() or "")
  to.title:SetText(from.title:GetText() or "")
  to.line:SetText(from.line:GetText() or "")
  to.detail:SetText(from.detail:GetText() or "")
  to.ring.label:SetText(from.ring.label:GetText() or "")
  to.ring.check:SetShown(from.ring.check:IsShown())
  to.ring.col = from.ring.col
  to.ring.shown = from.ring.shown
  to.ring:Draw(to.ring.shown or 0, to.ring.col or DIM)
  to.h = from.h or BIG_H
  to:SetHeight(to.h)
end

local function logEntries()
  local T = NS.Tracker
  if not (T and T._collect) then return {} end
  local ok, list = pcall(T._collect)
  if not ok or type(list) ~= "table" then return {} end
  local out = {}
  for _, e in ipairs(list) do if not e.current then out[#out + 1] = e end end
  table.sort(out, function(a, b)
    if (a.complete and true or false) ~= (b.complete and true or false) then return a.complete and true or false end
    return (a.dist or 1e9) < (b.dist or 1e9)
  end)
  return out
end

local function progressText(e)
  if e.complete then return hexOf(GREEN) .. "Done|r" end
  local have, need = 0, 0
  for _, o in ipairs(e.objs or {}) do have, need = have + math.min(o.have or 0, o.need or 1), need + math.max(1, o.need or 1) end
  if need > 0 then return ("%d/%d"):format(have, need) end
  return ""
end

-- Route name over the section: "Speed route · Hillsbrad (24-26)" -> SPEED ROUTE / Hillsbrad (24-26)
local function headerText()
  local name = NS.Core.guideName
  local cdb = SwiftLevelerCharDB or {}
  local zone = GetZoneText and GetZoneText() or ""
  if NS.Core.dungeon then return "DUNGEON", NS.Core.dungeon.name end
  if cdb.point then return "GOING TO", cdb.point.label or "" end
  if name then
    local a, b = name:match("^(.-)%s*·%s*(.+)$")
    if a then return a:upper(), b end
    return "GUIDE", name
  end
  if NS.Core.current and NS.Core.current.focused then return "YOUR PICK", zone end
  return "LEVEL " .. (UnitLevel("player") or 1), zone
end

-- Fill everything in from the main window's latest update.
function C.Refresh()
  if not C.On() then if frame then frame:Hide() end return end
  if not frame then create() end
  if SwiftLevelerCharDB and SwiftLevelerCharDB.hidden then frame:Hide() return end
  frame:Show()
  local UI = NS.UI
  local info = UI.cardInfo
  local status = UI.statusText
  local top, sec = headerText()
  frame.route:SetText(top)
  frame.section:SetText(sec or "")

  local now = frame.now
  if status or not info then
    fillBig(now, { kind = "WAITING", col = DIM, title = "Nothing to do here", instr = status or "Looking for your next quest..." })
    frame.key = nil
    frame.upcoming = {}
    now.best.wanted = false
  else
    -- a new step: the old card slides away and the next one rises into its place
    if frame.key and info.key ~= frame.key and frame.anim >= 1 then
      copyBig(now, frame.ghost)
      frame.anim = 0
      now.ring.shown = 0
    end
    frame.key = info.key
    fillBig(now, info)
    now.best.wanted = info.showBest == true
    frame.upcoming = (not SwiftLevelerDB.compact) and info.upcoming or {}
  end
  for _, n in ipairs(frame.next) do n.u = nil end
  for i, n in ipairs(frame.next) do
    local u = frame.upcoming[i]
    n.u = u
    if u then
      n.edge:SetVertexColor(u.col[1], u.col[2], u.col[3], 1)
      n.kind:SetText(hexOf(u.col) .. u.kind .. "|r")
      n.title:SetText(u.title or plain(u.name))
      n.dist:SetText(u.dist or "")
    end
  end

  -- quest log
  local entries = logEntries()
  local st = NS.Core.state or {}
  frame.nLog = math.min(#entries, LOG_ROWS)
  frame.logTitle:SetText(("IN YOUR LOG  ·  %d/%d"):format(st.logCount or #entries, st.logMax or 20))
  for i, b in ipairs(frame.log) do
    local e = entries[i]
    b.e = e
    if e then
      b.left:SetText(("%d  %s"):format(e.level or 0, e.name or ""))
      b.right:SetText(progressText(e))
    end
  end
  frame.extra = #entries - frame.nLog
  frame.more:SetText(frame.extra > 0 and ("+%d more"):format(frame.extra) or "")
  frame.foot:SetText(info and info.rate or ("Level %d"):format(UnitLevel("player") or 1))
  frame.dirty = true
end

-- Positions every frame, so the cards can move.
function update(self, dt)
  -- hover: buttons fade in
  local over = self:IsMouseOver(4, -4, -4, 4)
  self.hover = self.hover + ((over and 1 or 0) - self.hover) * math.min(1, dt * 10)
  for _, b in ipairs(self.buttons) do
    local a = self.hover
    if b == self.now.best and not b.wanted then a = 0 end
    b:SetAlpha(a)
    b:SetShown(a > 0.05)
  end
  -- the ring fills smoothly
  local r = self.now.ring
  local tgt = r.target or 0
  if math.abs(tgt - r.shown) > 0.002 or self.dirty then
    r.shown = r.shown + (tgt - r.shown) * math.min(1, dt * 8)
    if math.abs(tgt - r.shown) < 0.002 then r.shown = tgt end
    r:Draw(r.shown, r.col or DIM)
  end
  if self.anim < 1 then self.anim = math.min(1, self.anim + dt / 0.45) self.dirty = true end
  if not self.dirty then return end
  self.dirty = self.anim < 1

  local sw = ease(self.anim)
  local y = HEAD_H + 4
  local now = self.now
  local nowH = now.h or BIG_H
  -- the card leaving slides off to the left
  if self.anim < 1 then
    local g = self.ghost
    g:Show()
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", self, "TOPLEFT", -sw * (W + 40), -y)
    g:SetAlpha(1 - sw)
  else
    self.ghost:Hide()
  end
  -- the card now rises from where the first small card was
  local rise = (1 - sw) * (nowH + GAP)
  now:ClearAllPoints()
  now:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + rise))
  now:SetAlpha(0.5 + 0.5 * sw)
  y = y + nowH + GAP
  local nUp = #self.upcoming
  for i, n in ipairs(self.next) do
    if n.u then
      n:Show()
      n:ClearAllPoints()
      n:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + (1 - sw) * (SMALL_H + GAP)))
      n:SetAlpha((0.95 - (i - 1) * 0.2) * ((i == nUp) and sw or 1))
      y = y + SMALL_H + GAP
    else
      n:Hide()
    end
  end
  -- quest log
  if (self.nLog or 0) > 0 then
    y = y + 6
    self.logTitle:Show()
    self.logTitle:ClearAllPoints()
    self.logTitle:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -y)
    y = y + 16
  else
    self.logTitle:Hide()
  end
  for i, b in ipairs(self.log) do
    if i <= (self.nLog or 0) then
      b:Show()
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
      b:SetPoint("RIGHT", self, "RIGHT")
      y = y + 17
    else
      b:Hide()
    end
  end
  if (self.extra or 0) > 0 then
    self.more:Show()
    self.more:ClearAllPoints()
    self.more:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -(y + 1))
    y = y + 15
  else
    self.more:Hide()
  end
  -- level and XP
  y = y + 8
  self.foot:ClearAllPoints()
  self.foot:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -y)
  self.foot:SetPoint("RIGHT", self, "RIGHT", -4, 0)
  local fh = self.foot:GetStringHeight() or 0
  if fh < 1 then fh = 12 end
  y = y + fh + 4
  self.xpBg:ClearAllPoints()
  self.xpBg:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -y)
  self.xpBg:SetPoint("RIGHT", self, "RIGHT", -4, 0)
  local mx = UnitXPMax and UnitXPMax("player") or 0
  local share = mx > 0 and math.min(1, (UnitXP("player") or 0) / mx) or 0
  self.xp:ClearAllPoints()
  self.xp:SetPoint("TOPLEFT", self.xpBg, "TOPLEFT")
  self.xp:SetWidth(math.max(1, (W - 8) * share))
  y = y + 3
  self:SetHeight(y + 4)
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
