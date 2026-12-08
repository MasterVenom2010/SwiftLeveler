-- Swift Leveler: the card look, shared by the card window, the Guides menu and Settings.
-- Rounded dark panels, gold accents, pill buttons, switches and segmented choices.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local S = {}
NS.Style = S

local MEDIA = "Interface\\AddOns\\SwiftLeveler\\media\\"
local ROUND = MEDIA .. "round"
local WHITE = "Interface\\Buttons\\WHITE8x8"

S.GOLD = { 1, 0.82, 0.3 }
S.GREEN = { 0.35, 0.95, 0.55 }
S.DIM = { 0.7, 0.74, 0.8 }
S.FAINT = { 0.5, 0.55, 0.62 }
S.WINDOW = { 0.05, 0.06, 0.09, 0.97 }
S.CARD = { 0.09, 0.105, 0.15, 1 }
S.CARD_HOVER = { 0.125, 0.145, 0.2, 1 }
S.TRACK = { 0.16, 0.18, 0.24, 1 }

function S.Hex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) end

-- A rounded panel on frame f, drawn on `layer`. Adds f:SetPanelColor(r, g, b, a).
-- inset moves it in from the frame's edges (for a second panel drawn as an outline).
function S.Rounded(f, r, col, layer, inset, sub)
  local parts = {}
  inset = inset or 0
  local function tex()
    local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    parts[#parts + 1] = t
    return t
  end
  local corners = { { "TOPLEFT", 0, 0.5, 0, 0.5, 1, -1 }, { "TOPRIGHT", 0.5, 1, 0, 0.5, -1, -1 },
    { "BOTTOMLEFT", 0, 0.5, 0.5, 1, 1, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1, -1, 1 } }
  for _, c in ipairs(corners) do
    local t = tex()
    t:SetTexture(ROUND)
    t:SetTexCoord(c[2], c[3], c[4], c[5])
    t:SetSize(r, r)
    t:SetPoint(c[1], c[6] * inset, c[7] * inset)
  end
  local mid = tex()
  mid:SetTexture(WHITE)
  mid:SetPoint("TOPLEFT", r + inset, -inset) mid:SetPoint("BOTTOMRIGHT", -(r + inset), inset)
  local left = tex()
  left:SetTexture(WHITE)
  left:SetPoint("TOPLEFT", inset, -(r + inset)) left:SetPoint("BOTTOMLEFT", inset, r + inset) left:SetWidth(r)
  local right = tex()
  right:SetTexture(WHITE)
  right:SetPoint("TOPRIGHT", -inset, -(r + inset)) right:SetPoint("BOTTOMRIGHT", -inset, r + inset) right:SetWidth(r)
  local api = {}
  function api.SetColor(_, r2, g, b, a) for _, t in ipairs(parts) do t:SetVertexColor(r2, g, b, a) end end
  function api.SetShown(_, on) for _, t in ipairs(parts) do t:SetShown(on) end end
  api:SetColor(col[1], col[2], col[3], col[4] or 1)
  if not f.SetPanelColor then
    f.SetPanelColor = function(_, r2, g, b, a) api:SetColor(r2, g, b, a) end
  end
  return api
end

function S.Font(parent, size, col, justify, template)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
  if size and fs.GetFont then
    local f, _, flags = fs:GetFont()
    if f then fs:SetFont(f, size, flags) end
  end
  if col then fs:SetTextColor(col[1], col[2], col[3], col[4] or 1) end
  fs:SetJustifyH(justify or "LEFT")
  if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) fs:SetShadowColor(0, 0, 0, 0.7) end
  return fs
end

-- A window: rounded, a faint outline, a header with a small gold kicker and a title, and x.
function S.Window(name, w, h, kicker, title)
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(w, h)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  S.Rounded(f, 12, { 1, 1, 1, 0.09 }, "BACKGROUND", 0, 0)
  f.inner = S.Rounded(f, 11, S.WINDOW, "BACKGROUND", 1, 1)
  if UISpecialFrames then tinsert(UISpecialFrames, name) end
  f.kicker = S.Font(f, 10, S.GOLD, "LEFT", "GameFontNormalSmall")
  f.kicker:SetPoint("TOPLEFT", 18, -14)
  f.kicker:SetText(kicker or "SWIFT LEVELER")
  f.title = S.Font(f, 17, { 1, 1, 1 }, "LEFT", "GameFontHighlightLarge")
  f.title:SetPoint("TOPLEFT", f.kicker, "BOTTOMLEFT", 0, -3)
  f.title:SetText(title or "")
  local close = CreateFrame("Button", nil, f)
  close:SetSize(26, 26)
  close:SetPoint("TOPRIGHT", -10, -10)
  local cbg = S.Rounded(close, 13, { 1, 1, 1, 0 })
  local cx = S.Font(close, 15, S.DIM, "CENTER")
  cx:SetPoint("CENTER", 0, 1)
  cx:SetText("x")
  close:SetScript("OnEnter", function() cbg:SetColor(1, 1, 1, 0.08) cx:SetTextColor(1, 1, 1) end)
  close:SetScript("OnLeave", function() cbg:SetColor(1, 1, 1, 0) cx:SetTextColor(S.DIM[1], S.DIM[2], S.DIM[3]) end)
  close:SetScript("OnClick", function() f:Hide() end)
  f.close = close
  f:Hide()
  return f
end

-- Pill button. style "primary" (gold), "ghost" (card) or "link" (text only).
function S.Button(parent, text, w, h, style)
  local b = CreateFrame("Button", nil, parent)
  h = h or 24
  b:SetSize(w or 80, h)
  style = style or "ghost"
  local base = style == "primary" and { S.GOLD[1], S.GOLD[2], S.GOLD[3], 1 } or (style == "link" and { 1, 1, 1, 0 } or S.CARD)
  local over = style == "primary" and { 1, 0.9, 0.5, 1 } or (style == "link" and { 1, 1, 1, 0.06 } or S.CARD_HOVER)
  local bg = S.Rounded(b, math.floor(h / 2), base)
  b.text = S.Font(b, 12, style == "primary" and { 0.08, 0.07, 0.04 } or { 1, 1, 1, 0.92 }, "CENTER")
  b.text:SetPoint("CENTER", 0, 0)
  b.text:SetText(text or "")
  b:SetScript("OnEnter", function(self)
    bg:SetColor(over[1], over[2], over[3], over[4])
    if self.tip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(self.tip[1], 1, 1, 1)
      if self.tip[2] then GameTooltip:AddLine(self.tip[2], nil, nil, nil, true) end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function() bg:SetColor(base[1], base[2], base[3], base[4]) GameTooltip_Hide() end)
  function b:SetLabel(t) self.text:SetText(t) end
  b.bg = bg
  return b
end

-- On/off switch. get() -> bool, set(bool). Call :Sync() when the value changes elsewhere.
function S.Switch(parent, get, set)
  local f = CreateFrame("Button", nil, parent)
  f:SetSize(36, 20)
  local track = S.Rounded(f, 10, S.TRACK, "ARTWORK")
  local knob = f:CreateTexture(nil, "OVERLAY")
  knob:SetTexture(ROUND)
  knob:SetSize(16, 16)
  f.pos = get() and 1 or 0
  local function draw()
    local p = f.pos
    knob:ClearAllPoints()
    knob:SetPoint("LEFT", 2 + p * 16, 0)
    local a, b = S.TRACK, S.GOLD
    track:SetColor(a[1] + (b[1] - a[1]) * p, a[2] + (b[2] - a[2]) * p, a[3] + (b[3] - a[3]) * p, 1)
    knob:SetVertexColor(1, 1, 1, 0.75 + 0.25 * p)
  end
  draw()
  f:SetScript("OnUpdate", function(self, dt)
    local want = self.on and 1 or 0
    if self.pos ~= want then
      local step = math.min(1, (dt or 0) * 10)
      self.pos = self.pos + (want - self.pos) * step
      if math.abs(want - self.pos) < 0.02 then self.pos = want end
      draw()
    end
  end)
  function f:Sync(instant)
    self.on = get() and true or false
    if instant then self.pos = self.on and 1 or 0 draw() end
  end
  function f:Toggle()
    set(not self.on)
    self.on = not self.on
  end
  f:SetScript("OnClick", function(self) self:Toggle() end)
  f:Sync(true)
  return f
end

-- Segmented choice: { {value, label}, ... }. get() -> value, set(value). action: buttons that do a thing.
function S.Segmented(parent, choices, get, set, width, action)
  local f = CreateFrame("Frame", nil, parent)
  local n = #choices
  local segW = math.floor((width - 4) / n)
  f:SetSize(segW * n + 4, 26)
  S.Rounded(f, 13, S.TRACK, "ARTWORK")
  f.segs = {}
  for i, ch in ipairs(choices) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(segW, 22)
    b:SetPoint("LEFT", 2 + (i - 1) * segW, 0)
    b.bg = S.Rounded(b, 11, { 1, 1, 1, 0 }, "OVERLAY", 0, -1)
    b.text = S.Font(b, 11, S.DIM, "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(ch[2])
    b.value = ch[1]
    b:SetScript("OnClick", function() set(ch[1]) f:Sync() end)
    b:SetScript("OnEnter", function(self) if not self.on then self.text:SetTextColor(1, 1, 1) end end)
    b:SetScript("OnLeave", function(self) if not self.on then self.text:SetTextColor(S.DIM[1], S.DIM[2], S.DIM[3]) end end)
    f.segs[i] = b
  end
  function f:Sync()
    local cur = (not action) and get() or nil
    for _, b in ipairs(self.segs) do
      b.on = cur ~= nil and cur == b.value
      if b.on then
        b.bg:SetColor(S.GOLD[1], S.GOLD[2], S.GOLD[3], 1)
        b.text:SetTextColor(0.08, 0.07, 0.04)
      else
        b.bg:SetColor(1, 1, 1, 0)
        b.text:SetTextColor(S.DIM[1], S.DIM[2], S.DIM[3])
      end
    end
  end
  function f:Next()
    local cur, idx = get(), 0
    for i, b in ipairs(self.segs) do if b.value == cur then idx = i end end
    local nb = self.segs[idx % #self.segs + 1]
    set(nb.value) self:Sync()
  end
  f:Sync()
  return f
end

-- Sidebar item: text with a gold bar when selected.
function S.Nav(parent, text, w)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 28)
  b.bg = S.Rounded(b, 7, { 1, 1, 1, 0 })
  b.bar = b:CreateTexture(nil, "ARTWORK")
  b.bar:SetTexture(ROUND)
  b.bar:SetPoint("TOPLEFT", 0, -6) b.bar:SetPoint("BOTTOMLEFT", 0, 6)
  b.bar:SetWidth(3)
  b.bar:SetVertexColor(S.GOLD[1], S.GOLD[2], S.GOLD[3], 1)
  b.text = S.Font(b, 12, S.DIM)
  b.text:SetPoint("LEFT", 12, 0)
  b.text:SetPoint("RIGHT", -6, 0)
  b.text:SetWordWrap(false)
  b.text:SetText(text)
  function b:SetSelected(on)
    self.on = on
    self.bar:SetShown(on)
    self.bg:SetColor(1, 1, 1, on and 0.06 or 0)
    if on then self.text:SetTextColor(1, 1, 1) else self.text:SetTextColor(S.DIM[1], S.DIM[2], S.DIM[3]) end
  end
  b:SetScript("OnEnter", function(self) if not self.on then self.bg:SetColor(1, 1, 1, 0.035) self.text:SetTextColor(1, 1, 1) end end)
  b:SetScript("OnLeave", function(self) self:SetSelected(self.on) end)
  b:SetSelected(false)
  return b
end

-- Search field in a rounded box, with a hint while empty.
function S.Search(parent, name, w, hint)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(w, 26)
  S.Rounded(holder, 13, S.TRACK, "BACKGROUND")
  local e = CreateFrame("EditBox", name, holder)
  e:SetPoint("TOPLEFT", 12, 0) e:SetPoint("BOTTOMRIGHT", -10, 0)
  e:SetAutoFocus(false)
  e:SetFontObject("GameFontHighlightSmall")
  e:SetTextInsets(0, 0, 0, 0)
  e.hint = S.Font(holder, 11, S.FAINT)
  e.hint:SetPoint("LEFT", 12, 0)
  e.hint:SetText(hint or "Search")
  local function sync() e.hint:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end
  e:HookScript("OnEditFocusGained", sync)
  e:HookScript("OnEditFocusLost", sync)
  e:HookScript("OnTextChanged", sync)
  e:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  e.holder = holder
  e.SyncHint = sync
  return e
end
