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

-- The window text in the game's language when we have it (LocaleUI.lua), else English.
function S.T(text)
  if type(text) ~= "string" then return text end
  return (NS.L and NS.L[text]) or text
end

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

-- Text size (Settings > Card window): every Swift Leveler font is scaled by it.
function S.TextScale() return (SwiftLevelerDB and tonumber(SwiftLevelerDB.textSize)) or 1 end

function S.Font(parent, size, col, justify, template)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
  if size then size = math.floor(size * S.TextScale() + 0.5) end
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
  f.kicker:SetText(S.T(kicker or "SWIFT LEVELER"))
  f.title = S.Font(f, 17, { 1, 1, 1 }, "LEFT", "GameFontHighlightLarge")
  f.title:SetPoint("TOPLEFT", f.kicker, "BOTTOMLEFT", 0, -3)
  f.title:SetText(S.T(title or ""))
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
  b.text:SetText(S.T(text or ""))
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
  function b:SetLabel(t) self.text:SetText(S.T(t)) end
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
    b.text:SetText(S.T(ch[2]))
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
  b.text:SetText(S.T(text))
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
  e.hint:SetText(S.T(hint or "Search"))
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

---------------------------------------------------------------------------------------------
-- Icons (media/icons/*.tga, white, tinted with SetVertexColor)
---------------------------------------------------------------------------------------------
local ICONS = MEDIA .. "icons\\"
function S.IconPath(name) return ICONS .. name end
function S.Icon(parent, name, size, col, layer)
  local t = parent:CreateTexture(nil, layer or "OVERLAY")
  t:SetTexture(ICONS .. name)
  t:SetSize(size or 14, size or 14)
  col = col or S.DIM
  t:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
  return t
end
-- "|T...|t" for an icon inside text
function S.InlineIcon(name, size) return ("|T%s:%d:%d:0:0:32:32:0:32:0:32:255:210:77|t"):format(ICONS .. name, size or 12, size or 12) end

-- A small pill: NEW, In use, Changed...
function S.Badge(parent, text, col)
  local f = CreateFrame("Frame", nil, parent)
  col = col or S.GOLD
  local fs = S.Font(f, 9, { 0.08, 0.07, 0.04 }, "CENTER", "GameFontNormalSmall")
  fs:SetText(S.T(text))
  fs:SetPoint("CENTER", 0, 0)
  local w = math.max(28, (fs:GetStringWidth() or 20) + 12)
  f:SetSize(w, 14)
  S.Rounded(f, 7, { col[1], col[2], col[3], 1 }, "ARTWORK")
  f.text = fs
  return f
end

---------------------------------------------------------------------------------------------
-- Popup menu: S.Menu(anchor, items). An item: { text, icon, checked, disabled, danger,
-- confirm = "question", tip, onClick, submenu = function() return items end, header = true,
-- right = "text" }. One menu at a time; a click outside or Escape closes it.
---------------------------------------------------------------------------------------------
local menu, catcher
local MENU_W, ITEM_H = 240, 26

local function closeMenu() if menu then menu:Hide() end if catcher then catcher:Hide() end end
S.CloseMenu = closeMenu

local function buildMenu()
  catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN_DIALOG")
  catcher:RegisterForClicks("AnyUp")
  catcher:SetScript("OnClick", closeMenu)
  catcher:Hide()
  menu = CreateFrame("Frame", "SwiftLevelerMenu", UIParent)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:SetFrameLevel(catcher:GetFrameLevel() + 5)
  menu:SetClampedToScreen(true)
  menu:EnableMouse(true)
  S.Rounded(menu, 10, { 1, 1, 1, 0.1 })
  S.Rounded(menu, 9, { 0.07, 0.08, 0.11, 0.99 }, "BACKGROUND", 1, 1)
  menu.rows = {}
  if UISpecialFrames then tinsert(UISpecialFrames, "SwiftLevelerMenu") end
  menu:SetScript("OnHide", function() if catcher then catcher:Hide() end end)
end

local function menuRow(i)
  local r = menu.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, menu)
  r:SetHeight(ITEM_H)
  r.bg = S.Rounded(r, 6, { 1, 1, 1, 0 })
  r.icon = S.Icon(r, "dots", 14)
  r.icon:SetPoint("LEFT", 10, 0)
  r.text = S.Font(r, 12, { 1, 1, 1, 0.95 })
  r.text:SetPoint("LEFT", 32, 0)
  r.text:SetWordWrap(false)
  r.right = S.Font(r, 11, S.FAINT, "RIGHT")
  r.right:SetPoint("RIGHT", -10, 0)
  r.text:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
  r.check = S.Icon(r, "check", 12, S.GOLD)
  r.check:SetPoint("RIGHT", -10, 0)
  r:SetScript("OnEnter", function(self)
    if self.it and not self.it.disabled and not self.it.header then self.bg:SetColor(1, 1, 1, 0.07) end
    if self.it and self.it.tip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.it.text, 1, 1, 1)
      GameTooltip:AddLine(self.it.tip, nil, nil, nil, true)
      GameTooltip:Show()
    end
  end)
  r:SetScript("OnLeave", function(self) self.bg:SetColor(1, 1, 1, 0) GameTooltip_Hide() end)
  r:SetScript("OnClick", function(self)
    local it = self.it
    if not it or it.disabled or it.header then return end
    if it.submenu then
      local sub = it.submenu()
      local parentItems, anchor = menu.items, menu.anchor
      table.insert(sub, 1, { text = "Back", icon = "chevron-left", onClick = function() S.Menu(anchor, parentItems) end, keepOpen = true })
      S.Menu(menu.anchor, sub)
      return
    end
    local function run() if it.onClick then local ok, err = pcall(it.onClick) if not ok and NS.Core then NS.Core.msg("That didn't work: " .. tostring(err)) end end end
    if not it.keepOpen then closeMenu() end
    if it.confirm then S.Confirm(it.text, it.confirm, it.confirmButton or it.text, run, it.danger) else run() end
  end)
  menu.rows[i] = r
  return r
end

function S.Menu(anchor, items, where)
  if not menu then buildMenu() end
  menu.anchor, menu.items = anchor, items
  local y = 6
  for i, it in ipairs(items) do
    local r = menuRow(i)
    r.it = it
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 6, -y)
    r:SetPoint("RIGHT", menu, "RIGHT", -6, 0)
    local h = it.header and 22 or (it.divider and 9 or ITEM_H)
    r:SetHeight(h)
    r.bg:SetColor(1, 1, 1, 0)
    if it.divider then
      r.text:SetText("") r.icon:Hide() r.check:Hide() r.right:SetText("")
      if not r.line then r.line = r:CreateTexture(nil, "ARTWORK") r.line:SetHeight(1) r.line:SetPoint("LEFT", 8, 0) r.line:SetPoint("RIGHT", -8, 0) r.line:SetColorTexture(1, 1, 1, 0.08) end
      r.line:Show()
    else
      if r.line then r.line:Hide() end
      local col = it.header and S.FAINT or (it.danger and { 1, 0.45, 0.4 } or { 1, 1, 1, it.disabled and 0.4 or 0.95 })
      local txt = S.T(it.text or "")
      r.text:SetText(it.header and tostring(txt):upper() or txt)
      r.text:SetTextColor(col[1], col[2], col[3], col[4] or 1)
      r.text:ClearAllPoints()
      r.text:SetPoint("LEFT", (it.icon and not it.header) and 32 or 10, 0)
      r.text:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
      if it.icon and not it.header then
        r.icon:SetTexture(ICONS .. it.icon) r.icon:Show()
        local ic = it.danger and { 1, 0.45, 0.4 } or (it.disabled and { 0.5, 0.5, 0.5 } or S.DIM)
        r.icon:SetVertexColor(ic[1], ic[2], ic[3], 1)
      else r.icon:Hide() end
      r.check:SetShown(it.checked == true)
      r.right:SetText(it.submenu and "›" or (it.right or ""))
      if it.checked ~= nil then r.right:SetText("") end
    end
    r:Show()
    y = y + h
  end
  for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
  -- Wide enough that every label shows in full (no "..." cut-off).
  local w = MENU_W
  for i, it in ipairs(items) do
    local r = menu.rows[i]
    if not it.divider and r.text.GetUnboundedStringWidth then
      local tw = (r.text:GetUnboundedStringWidth() or 0) + ((it.icon and not it.header) and 32 or 10)
        + ((it.submenu or it.checked ~= nil or it.right) and 28 or 12) + 12
      if tw > w then w = tw end
    elseif not it.divider and r.text.GetStringWidth then
      local tw = (r.text:GetStringWidth() or 0) + 70
      if tw > w then w = tw end
    end
  end
  w = math.min(math.ceil(w), 560)
  menu:SetSize(w, y + 6)
  menu:ClearAllPoints()
  if where == "right" then menu:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
  else menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4) end
  catcher:Show()
  menu:Show()
  return menu
end

---------------------------------------------------------------------------------------------
-- Confirm dialog
---------------------------------------------------------------------------------------------
local dialog
function S.Confirm(title, text, yesText, onYes, danger)
  if not dialog then
    dialog = S.Window("SwiftLevelerConfirm", 380, 170, "SWIFT LEVELER", "")
    dialog:SetFrameStrata("FULLSCREEN_DIALOG")
    dialog:SetFrameLevel(200)
    dialog.body = S.Font(dialog, 12, S.DIM)
    dialog.body:SetPoint("TOPLEFT", 18, -62)
    dialog.body:SetPoint("RIGHT", -18, 0)
    dialog.body:SetWordWrap(true)
    dialog.no = S.Button(dialog, "Cancel", 96, 28, "ghost")
    dialog.no:SetPoint("BOTTOMRIGHT", -18, 16)
    dialog.no:SetScript("OnClick", function() dialog:Hide() end)
    dialog.yes = S.Button(dialog, "OK", 120, 28, "primary")
    dialog.yes:SetPoint("RIGHT", dialog.no, "LEFT", -8, 0)
  end
  dialog.title:SetText(S.T(title or ""))
  dialog.body:SetText(S.T(text or ""))
  dialog.yes:SetLabel(yesText or "OK")
  dialog.yes:SetScript("OnClick", function() dialog:Hide() if onYes then onYes() end end)
  local h = 62 + math.max(20, dialog.body:GetStringHeight() or 20) + 64
  dialog:SetHeight(h)
  dialog:ClearAllPoints()
  dialog:SetPoint("CENTER", 0, 80)
  dialog:Show()
end

---------------------------------------------------------------------------------------------
-- Slider: opts = { min, max, step, get, set, fmt = function(v) return text end }
---------------------------------------------------------------------------------------------
function S.Slider(parent, opts, width)
  local f = CreateFrame("Frame", nil, parent)
  width = width or 200
  f:SetSize(width, 22)
  local trackW = width - 52
  local track = CreateFrame("Button", nil, f)
  track:SetSize(trackW, 16)
  track:SetPoint("LEFT")
  S.Rounded(track, 3, S.TRACK, "ARTWORK", 5)
  local fill = track:CreateTexture(nil, "ARTWORK", nil, 2)
  fill:SetTexture(WHITE)
  fill:SetVertexColor(S.GOLD[1], S.GOLD[2], S.GOLD[3], 1)
  fill:SetHeight(6)
  fill:SetPoint("LEFT", 0, 0)
  local knob = track:CreateTexture(nil, "OVERLAY")
  knob:SetTexture(ROUND)
  knob:SetSize(14, 14)
  f.value = S.Font(f, 11, { 1, 1, 1, 0.9 }, "RIGHT")
  f.value:SetPoint("RIGHT", 0, 0)
  f.value:SetWidth(46)
  local function clampStep(v)
    v = math.max(opts.min, math.min(opts.max, v))
    local s = opts.step or 1
    v = opts.min + math.floor((v - opts.min) / s + 0.5) * s
    return tonumber(("%.4f"):format(v))
  end
  function f:Sync()
    local v = opts.get() or opts.min
    local p = (v - opts.min) / math.max(1e-9, opts.max - opts.min)
    p = math.max(0, math.min(1, p))
    fill:SetWidth(math.max(1, p * trackW))
    knob:ClearAllPoints()
    knob:SetPoint("CENTER", track, "LEFT", p * trackW, 0)
    self.value:SetText(opts.fmt and opts.fmt(v) or tostring(v))
  end
  local function fromCursor()
    local x = GetCursorPosition() / (track:GetEffectiveScale() or 1)
    local left = track:GetLeft() or 0
    return clampStep(opts.min + (x - left) / trackW * (opts.max - opts.min))
  end
  track:SetScript("OnMouseDown", function(self)
    self.dragging = true
    local v = fromCursor() if v ~= opts.get() then opts.set(v) end f:Sync()
  end)
  track:SetScript("OnMouseUp", function(self) self.dragging = false if opts.done then opts.done(opts.get()) end end)
  track:SetScript("OnUpdate", function(self)
    if self.dragging then local v = fromCursor() if v ~= opts.get() then opts.set(v) f:Sync() end end
  end)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, d)
    opts.set(clampStep((opts.get() or opts.min) + d * (opts.step or 1))) f:Sync()
    if opts.done then opts.done(opts.get()) end
  end)
  f:Sync()
  return f
end

---------------------------------------------------------------------------------------------
-- Dropdown: a pill with the current choice; opens a menu of the choices.
---------------------------------------------------------------------------------------------
function S.Dropdown(parent, choices, get, set, width)
  local b = S.Button(parent, "", width or 180, 26, "ghost")
  b.text:ClearAllPoints()
  b.text:SetPoint("LEFT", 12, 0)
  b.text:SetPoint("RIGHT", -26, 0)
  b.text:SetJustifyH("LEFT")
  local chev = S.Icon(b, "chevron-down", 10, S.DIM)
  chev:SetPoint("RIGHT", -10, 0)
  function b:Sync()
    local cur = get()
    for _, ch in ipairs(choices) do if ch[1] == cur then self.text:SetText(ch[2]) return end end
    self.text:SetText(tostring(cur or ""))
  end
  b:SetScript("OnClick", function(self)
    local items, cur = {}, get()
    for _, ch in ipairs(choices) do
      items[#items + 1] = { text = ch[2], checked = ch[1] == cur, onClick = function() set(ch[1]) self:Sync() end }
    end
    local m = S.Menu(self, items)
    m:SetWidth(math.max(self:GetWidth(), 160))
  end)
  b:Sync()
  return b
end

---------------------------------------------------------------------------------------------
-- Colour swatch: click picks a colour, right-click puts the default back.
---------------------------------------------------------------------------------------------
function S.Swatch(parent, get, set, default)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(64, 24)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  S.Rounded(b, 12, S.TRACK, "ARTWORK")
  local chip = b:CreateTexture(nil, "OVERLAY")
  chip:SetTexture(ROUND)
  chip:SetSize(16, 16)
  chip:SetPoint("LEFT", 5, 0)
  b.hex = S.Font(b, 10, S.DIM)
  b.hex:SetPoint("LEFT", chip, "RIGHT", 5, 0)
  function b:Sync()
    local c = get() or default
    chip:SetVertexColor(c[1], c[2], c[3], 1)
    self.hex:SetText(("%02X%02X%02X"):format(c[1] * 255, c[2] * 255, c[3] * 255))
  end
  b:SetScript("OnClick", function(self, button)
    if button == "RightButton" then set(nil) self:Sync() return end
    local c = get() or default
    local old = { c[1], c[2], c[3] }
    local function apply()
      local r, g, bl = ColorPickerFrame:GetColorRGB()
      set({ r, g, bl }) self:Sync()
    end
    local function cancel() set(old) self:Sync() end
    if ColorPickerFrame.SetupColorPickerAndShow then
      ColorPickerFrame:SetupColorPickerAndShow({ r = c[1], g = c[2], b = c[3], hasOpacity = false,
        swatchFunc = apply, cancelFunc = cancel })
    else
      ColorPickerFrame.func, ColorPickerFrame.cancelFunc, ColorPickerFrame.hasOpacity = apply, cancel, false
      ColorPickerFrame:SetColorRGB(c[1], c[2], c[3])
      ColorPickerFrame:Show()
    end
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Click: pick a colour", 1, 1, 1)
    GameTooltip:AddLine("Right-click: back to the default", 0.7, 0.74, 0.8)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip_Hide() end)
  b:Sync()
  return b
end

---------------------------------------------------------------------------------------------
-- Key binding: shows the key; click, then press a key (Escape cancels); right-click clears.
---------------------------------------------------------------------------------------------
function S.Binding(parent, action, width)
  local b = S.Button(parent, "", width or 130, 26, "ghost")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  function b:Sync()
    local k = GetBindingKey and GetBindingKey(action)
    self.text:SetText(self.waiting and "Press a key..." or (k and GetBindingText and GetBindingText(k) or k or "Not bound"))
    if k or self.waiting then self.text:SetTextColor(1, 1, 1) else self.text:SetTextColor(S.FAINT[1], S.FAINT[2], S.FAINT[3]) end
  end
  local function save()
    if SaveBindings and GetCurrentBindingSet then pcall(SaveBindings, GetCurrentBindingSet()) end
  end
  b:SetScript("OnKeyDown", function(self, key)
    if not self.waiting then return end
    if key == "ESCAPE" then self.waiting = false self:EnableKeyboard(false) self:Sync() return end
    if key:find("SHIFT") or key:find("CTRL") or key:find("ALT") then return end
    local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
    if InCombatLockdown() then return end
    local old = GetBindingKey(action)
    while old do SetBinding(old) old = GetBindingKey(action) end
    SetBinding(combo, action)
    save()
    self.waiting = false
    self:EnableKeyboard(false)
    self:Sync()
  end)
  b:SetScript("OnClick", function(self, button)
    if InCombatLockdown() then return end
    if button == "RightButton" then
      local old = GetBindingKey(action)
      while old do SetBinding(old) old = GetBindingKey(action) end
      save() self:Sync() return
    end
    self.waiting = true
    self:EnableKeyboard(true)
    self:Sync()
  end)
  b:Sync()
  return b
end

---------------------------------------------------------------------------------------------
-- Picture cards: cards = { { value, label, draw = function(art) end, note }, ... }
---------------------------------------------------------------------------------------------
function S.Cards(parent, cards, get, set, cw, ch)
  local f = CreateFrame("Frame", nil, parent)
  cw, ch = cw or 120, ch or 96
  f:SetSize(#cards * (cw + 8) - 8, ch)
  f.cards = {}
  for i, c in ipairs(cards) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(cw, ch)
    b:SetPoint("LEFT", (i - 1) * (cw + 8), 0)
    b.edge = S.Rounded(b, 10, { 1, 1, 1, 0.08 })
    b.inner = S.Rounded(b, 9, S.CARD, "BACKGROUND", 2, 1)
    b.art = CreateFrame("Frame", nil, b)
    b.art:SetPoint("TOPLEFT", 8, -8)
    b.art:SetPoint("BOTTOMRIGHT", -8, 24)
    if c.draw then pcall(c.draw, b.art) end
    b.label = S.Font(b, 11, { 1, 1, 1, 0.92 }, "CENTER")
    b.label:SetPoint("BOTTOM", 0, 8)
    b.label:SetText(S.T(c.label))
    b.value = c.value
    b:SetScript("OnClick", function() set(c.value) f:Sync() end)
    b:SetScript("OnEnter", function(self)
      if not self.on then self.edge:SetColor(1, 1, 1, 0.2) end
      if c.note then GameTooltip:SetOwner(self, "ANCHOR_TOP") GameTooltip:SetText(c.label, 1, 1, 1) GameTooltip:AddLine(c.note, nil, nil, nil, true) GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(self) f:Sync() GameTooltip_Hide() end)
    f.cards[i] = b
  end
  function f:Sync()
    local cur = get()
    for _, b in ipairs(self.cards) do
      b.on = cur == b.value
      if b.on then b.edge:SetColor(S.GOLD[1], S.GOLD[2], S.GOLD[3], 1) else b.edge:SetColor(1, 1, 1, 0.08) end
    end
  end
  f:Sync()
  return f
end

---------------------------------------------------------------------------------------------
-- A text box that scrolls (for sharing profiles and the like)
---------------------------------------------------------------------------------------------
function S.TextBox(parent, w, h)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(w, h)
  S.Rounded(holder, 8, S.TRACK, "BACKGROUND")
  local sf = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 8, -8)
  sf:SetPoint("BOTTOMRIGHT", -28, 8)
  local e = CreateFrame("EditBox", nil, sf)
  e:SetMultiLine(true)
  e:SetAutoFocus(false)
  e:SetFontObject("GameFontHighlightSmall")
  e:SetWidth(w - 40)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  sf:SetScrollChild(e)
  holder:EnableMouse(true)
  holder:SetScript("OnMouseDown", function() e:SetFocus() end)
  holder.edit = e
  return holder
end

-- The accent colour (Settings > Card window): gold unless the player picked another.
S.DEFAULT_GOLD = { S.GOLD[1], S.GOLD[2], S.GOLD[3] }
function S.ApplyAccent()
  local c = SwiftLevelerDB and SwiftLevelerDB.accent or S.DEFAULT_GOLD
  S.GOLD[1], S.GOLD[2], S.GOLD[3] = c[1], c[2], c[3]
  if NS.UI and NS.UI.ApplyColors then NS.UI.ApplyColors() end
end
local accentEv = CreateFrame("Frame")
accentEv:RegisterEvent("ADDON_LOADED")
accentEv:SetScript("OnEvent", function(self, _, name)
  if name == "SwiftLeveler" then S.ApplyAccent() self:UnregisterAllEvents() end
end)

-- Ask for a short text (a name): S.Prompt(title, text, default, onOK(text))
local prompt
function S.Prompt(title, text, default, onOK)
  if not prompt then
    prompt = S.Window("SwiftLevelerPrompt", 380, 190, "SWIFT LEVELER", "")
    prompt:SetFrameStrata("FULLSCREEN_DIALOG")
    prompt:SetFrameLevel(210)
    prompt.body = S.Font(prompt, 12, S.DIM)
    prompt.body:SetPoint("TOPLEFT", 18, -62)
    prompt.body:SetPoint("RIGHT", -18, 0)
    prompt.body:SetWordWrap(true)
    prompt.edit = S.Search(prompt, "SwiftLevelerPromptEdit", 344, "")
    prompt.edit.holder:SetPoint("TOPLEFT", 18, -96)
    prompt.no = S.Button(prompt, "Cancel", 96, 28, "ghost")
    prompt.no:SetPoint("BOTTOMRIGHT", -18, 16)
    prompt.no:SetScript("OnClick", function() prompt:Hide() end)
    prompt.yes = S.Button(prompt, "OK", 110, 28, "primary")
    prompt.yes:SetPoint("RIGHT", prompt.no, "LEFT", -8, 0)
  end
  prompt.title:SetText(S.T(title or ""))
  prompt.body:SetText(S.T(text or ""))
  prompt.edit:SetText(default or "")
  local function ok()
    local t = (prompt.edit:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if t == "" then return end
    prompt:Hide()
    onOK(t)
  end
  prompt.yes:SetScript("OnClick", ok)
  prompt.edit:SetScript("OnEnterPressed", ok)
  prompt:ClearAllPoints()
  prompt:SetPoint("CENTER", 0, 80)
  prompt:Show()
  prompt.edit:SetFocus()
  prompt.edit:HighlightText()
end

-- Move from one window to another in the same place: the first fades out and slides away,
-- the second fades in sliding from the other side. dir 1: forward, -1: back.
local driver
function S.Transition(from, to, dir)
  dir = dir or 1
  local cx, cy = from:GetCenter()
  if not cx then to:Show() from:Hide() return end
  local k = (from:GetEffectiveScale() or 1) / (to:GetEffectiveScale() or 1)
  local tx, ty = cx * k, cy * k
  local function placeTo(off)
    to:ClearAllPoints()
    to:SetPoint("CENTER", UIParent, "BOTTOMLEFT", tx + off, ty)
  end
  to:SetAlpha(0)
  placeTo(28 * dir)
  to:Show()
  if not driver then driver = CreateFrame("Frame") end
  local t = 0
  driver:SetScript("OnUpdate", function(self, dt)
    t = t + math.min(dt or 0, 0.05)
    local p = math.min(1, t / 0.22)
    local e = p * p * (3 - 2 * p)
    from:SetAlpha(1 - e)
    to:SetAlpha(e)
    placeTo((1 - e) * 28 * dir)
    if p >= 1 then
      self:SetScript("OnUpdate", nil)
      from:Hide()
      from:SetAlpha(1)
      to:SetAlpha(1)
      placeTo(0)
    end
  end)
end
