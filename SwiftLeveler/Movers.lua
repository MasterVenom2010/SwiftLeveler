-- Swift Leveler: Move frames. A box over every Swift Leveler window at once: drag them, snap
-- them to the screen's middle, to each other and to a grid, nudge with the arrow keys.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local MV = {}
NS.Movers = MV

local SNAP = 8
-- name, label, saved key, how it's saved ("point": { p, rp, x, y }; "lefttop": { l, t })
local FRAMES = {
  { "SwiftLevelerCards", "Card window", "cardsPos" },
  { "SwiftLevelerFrame", "Classic window", "framePos" },
  { "SwiftLevelerArrow", "Arrow", "arrowPos" },
  { "SwiftLevelerItemButton", "Quest item button", "itemPos" },
  { "SwiftLevelerTracker", "Quest tracker", "trackerPos2", "lefttop" },
  { "SwiftLevelerDungeons", "Dungeon window", "dungeonPos" },
  { "SwiftLevelerPartyPanel", "Party panel", "partyPos" },
  { "SwiftLevelerLauncher", "Floating button", "launcherPos" },
}

local bar, grid, boxes, start = nil, nil, {}, nil
local gridOn, gridSize, snapOn = true, 16, true
local selected

local function St() return NS.Style end
local function us() return UIParent:GetEffectiveScale() end

-- Put frame f so its top-left is at (l, t) in UIParent's units, and save it.
local function placeFrame(e, f, l, t)
  local k = (f:GetEffectiveScale() or 1) / us()
  local x, y = l / k, t / k
  if not InCombatLockdown() or not f:IsProtected() then
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
  end
  if e[4] == "lefttop" then SwiftLevelerDB[e[3]] = { x, y }
  else SwiftLevelerDB[e[3]] = { "TOPLEFT", "BOTTOMLEFT", x, y } end
end

local function rectOf(f)
  local l, t, w, h = f:GetLeft(), f:GetTop(), f:GetWidth(), f:GetHeight()
  if not l or not t then return end
  local k = (f:GetEffectiveScale() or 1) / us()
  return l * k, t * k, w * k, h * k
end

local function drawGrid()
  local S = St()
  if not grid then
    grid = CreateFrame("Frame", nil, UIParent)
    grid:SetAllPoints()
    grid:SetFrameStrata("BACKGROUND")
    grid.lines = {}
  end
  for _, l in ipairs(grid.lines) do l:Hide() end
  if not gridOn then grid:Hide() return end
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local i = 0
  local function line(x1, y1, x2, y2, a, gold)
    i = i + 1
    local t = grid.lines[i] or grid:CreateTexture(nil, "BACKGROUND")
    grid.lines[i] = t
    local c = gold and S.GOLD or { 1, 1, 1 }
    t:SetColorTexture(c[1], c[2], c[3], a)
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x1, y1)
    t:SetSize(math.max(1, x2 - x1), math.max(1, y2 - y1))
    t:Show()
  end
  local cx, cy = W / 2, H / 2
  for x = cx % gridSize, W, gridSize do line(x, 0, x + 1, H, 0.06) end
  for y = cy % gridSize, H, gridSize do line(0, y, W, y + 1, 0.06) end
  line(cx, 0, cx + 1, H, 0.35, true)
  line(0, cy, W, cy + 1, 0.35, true)
  grid:Show()
end

-- Snap a box's top-left (l, t) of size (w, h): screen middle, other boxes, the grid.
local function snap(box, l, t, w, h)
  if not snapOn then
    if gridOn then l, t = math.floor(l / gridSize + 0.5) * gridSize, math.floor(t / gridSize + 0.5) * gridSize end
    return l, t
  end
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local xs, ys = { W / 2 }, { H / 2 }
  for _, b in ipairs(boxes) do
    if b ~= box and b:IsShown() then
      local bl, bt, bw, bh = b:GetLeft(), b:GetTop(), b:GetWidth(), b:GetHeight()
      if bl then
        xs[#xs + 1] = bl xs[#xs + 1] = bl + bw xs[#xs + 1] = bl + bw / 2
        ys[#ys + 1] = bt ys[#ys + 1] = bt - bh ys[#ys + 1] = bt - bh / 2
      end
    end
  end
  local function best(vals, a, size)
    local bestV, bestD
    for _, edge in ipairs({ 0, size, size / 2 }) do
      for _, v in ipairs(vals) do
        local d = math.abs((a + edge) - v)
        if d <= SNAP and (not bestD or d < bestD) then bestV, bestD = v - edge, d end
      end
    end
    return bestV
  end
  local sl = best(xs, l, w)
  local stv = best(ys, t, -h)
  if not sl and gridOn then sl = math.floor(l / gridSize + 0.5) * gridSize end
  if not stv and gridOn then stv = math.floor(t / gridSize + 0.5) * gridSize end
  return sl or l, stv or t
end

local function makeBox(e, f)
  local S = St()
  local b = CreateFrame("Button", nil, UIParent)
  b:SetFrameStrata("FULLSCREEN")
  b:SetMovable(true)
  b:RegisterForDrag("LeftButton")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.fill = b:CreateTexture(nil, "BACKGROUND")
  b.fill:SetAllPoints()
  b.edges = {}
  for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = b:CreateTexture(nil, "BORDER")
    t:SetPoint(pts[1]) t:SetPoint(pts[2])
    if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
    b.edges[i] = t
  end
  b.name = S.Font(b, 12, { 1, 1, 1 }, "CENTER")
  b.name:SetPoint("CENTER", 0, 6)
  b.name:SetText(e[2])
  b.size = S.Font(b, 10, S.DIM, "CENTER")
  b.size:SetPoint("TOP", b.name, "BOTTOM", 0, -2)
  b.e, b.f = e, f
  function b:Paint()
    local on = selected == self
    local c = on and S.GOLD or { 0.5, 0.8, 1 }
    self.fill:SetColorTexture(0, 0, 0, on and 0.55 or 0.45)
    for _, t in ipairs(self.edges) do t:SetColorTexture(c[1], c[2], c[3], 1) end
  end
  function b:Sync()
    local l, t, w, h = rectOf(self.f)
    if not l then self:Hide() return end
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
    self:SetSize(math.max(24, w), math.max(18, h))
    self.size:SetText(("%d x %d"):format(w, h))
    self:Paint()
    self:Show()
  end
  b:SetScript("OnDragStart", function(self) selected = self MV.PaintAll() self:StartMoving() end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local l, t = self:GetLeft(), self:GetTop()
    if IsShiftKeyDown() and self.startL then
      if math.abs(l - self.startL) > math.abs(t - self.startT) then t = self.startT else l = self.startL end
    end
    l, t = snap(self, l, t, self:GetWidth(), self:GetHeight())
    placeFrame(self.e, self.f, l, t)
    self:Sync()
  end)
  b:SetScript("OnMouseDown", function(self) self.startL, self.startT = self:GetLeft(), self:GetTop() end)
  b:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      St().Menu(self, {
        { header = true, text = self.e[2] },
        { text = "Back to its default place", icon = "reset", onClick = function() MV.ResetOne(self.e) self:Sync() end },
        { text = "Hide this box", icon = "eye", onClick = function() self:Hide() end },
      })
      return
    end
    selected = self
    MV.PaintAll()
  end)
  return b
end

function MV.PaintAll() for _, b in ipairs(boxes) do if b:IsShown() then b:Paint() end end end

local function frameFor(e) return _G[e[1]] end

function MV.ResetOne(e)
  SwiftLevelerDB[e[3]] = nil
  local n = e[1]
  if n == "SwiftLevelerCards" and NS.Cards then NS.Cards.ResetPosition()
  elseif (n == "SwiftLevelerFrame" or n == "SwiftLevelerArrow") and NS.UI.ResetPositions then NS.UI.ResetPositions()
  elseif n == "SwiftLevelerItemButton" and NS.Extras and NS.Extras.AnchorItemButton then NS.Extras.AnchorItemButton()
  elseif n == "SwiftLevelerLauncher" then local f = frameFor(e) if f then f:ClearAllPoints() f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 120) end
  else local f = frameFor(e) if f then f:ClearAllPoints() f:SetPoint("CENTER") end end
end

local function buildBar()
  local S = St()
  bar = CreateFrame("Frame", "SwiftLevelerMoveBar", UIParent)
  bar:SetFrameStrata("FULLSCREEN_DIALOG")
  bar:SetSize(640, 44)
  bar:SetPoint("TOP", 0, -20)
  S.Rounded(bar, 12, { 1, 1, 1, 0.1 })
  S.Rounded(bar, 11, S.WINDOW, "BACKGROUND", 1, 1)
  local t = S.Font(bar, 13, { 1, 1, 1 })
  t:SetPoint("LEFT", 16, 0)
  t:SetText("Move frames")
  local x = 120
  local function btn(label, w, style, fn)
    local b = S.Button(bar, label, w, 26, style)
    b:SetPoint("LEFT", x, 0)
    x = x + w + 6
    b:SetScript("OnClick", fn)
    return b
  end
  bar.grid = btn("Grid", 60, "ghost", function() gridOn = not gridOn drawGrid() MV.SyncBar() end)
  bar.size = btn("16 px", 60, "ghost", function() gridSize = gridSize == 8 and 16 or (gridSize == 16 and 32 or 8) drawGrid() MV.SyncBar() end)
  bar.snap = btn("Snap", 60, "ghost", function() snapOn = not snapOn MV.SyncBar() end)
  bar.revert = btn("Revert", 70, "ghost", function() MV.Revert() end)
  bar.reset = btn("Reset all", 84, "ghost", function()
    S.Confirm("Reset all positions", "Put every Swift Leveler window back where it started?", "Reset all", function()
      for _, e in ipairs(FRAMES) do MV.ResetOne(e) end
      for _, b in ipairs(boxes) do b:Sync() end
    end, true)
  end)
  bar.done = btn("Done", 76, "primary", function() MV.Stop() end)
  bar.hint = S.Font(bar, 10, S.FAINT, "CENTER")
  bar.hint:SetPoint("TOP", bar, "BOTTOM", 0, -6)
  bar.hint:SetText("Drag a box  ·  Shift-drag keeps to one line  ·  Click, then arrow keys nudge (Shift: 10)  ·  Right-click: more  ·  Esc: done")
  bar:EnableKeyboard(true)
  bar:SetScript("OnKeyDown", function(self, key)
    local step = IsShiftKeyDown() and 10 or 1
    local dx, dy = 0, 0
    if key == "LEFT" then dx = -step elseif key == "RIGHT" then dx = step
    elseif key == "UP" then dy = step elseif key == "DOWN" then dy = -step
    elseif key == "ESCAPE" then self:SetPropagateKeyboardInput(false) MV.Stop() return end
    if (dx ~= 0 or dy ~= 0) and selected then
      self:SetPropagateKeyboardInput(false)
      local l, t = selected:GetLeft() + dx, selected:GetTop() + dy
      placeFrame(selected.e, selected.f, l, t)
      selected:Sync()
    else
      self:SetPropagateKeyboardInput(true)
    end
  end)
end

function MV.SyncBar()
  bar.grid.text:SetTextColor(gridOn and 1 or 0.5, gridOn and 0.82 or 0.5, gridOn and 0.3 or 0.5)
  bar.snap.text:SetTextColor(snapOn and 1 or 0.5, snapOn and 0.82 or 0.5, snapOn and 0.3 or 0.5)
  bar.size:SetLabel(gridSize .. " px")
end

function MV.Revert()
  if not start then return end
  for _, e in ipairs(FRAMES) do
    local f = frameFor(e)
    local s = start[e[3]]
    SwiftLevelerDB[e[3]] = s
    if f and s then
      f:ClearAllPoints()
      if e[4] == "lefttop" then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", s[1], s[2])
      else f:SetPoint(s[1], UIParent, s[2], s[3], s[4]) end
    elseif f and not s then MV.ResetOne(e) end
  end
  for _, b in ipairs(boxes) do b:Sync() end
end

function MV.Start()
  if InCombatLockdown() then if NS.Core then NS.Core.msg("Move frames waits until the fight is over.") end return end
  if not bar then buildBar() end
  start = {}
  for _, e in ipairs(FRAMES) do
    local v = SwiftLevelerDB[e[3]]
    start[e[3]] = type(v) == "table" and { unpack(v) } or nil
  end
  local i = 0
  for _, e in ipairs(FRAMES) do
    local f = frameFor(e)
    if f then
      i = i + 1
      boxes[i] = boxes[i] or makeBox(e, f)
      boxes[i].e, boxes[i].f = e, f
      boxes[i].name:SetText(e[2])
      boxes[i]:Sync()
    end
  end
  for k = i + 1, #boxes do boxes[k]:Hide() end
  selected = nil
  drawGrid()
  MV.SyncBar()
  bar:Show()
  MV.active = true
end

function MV.Stop()
  MV.active = false
  if bar then bar:Hide() end
  if grid then grid:Hide() end
  for _, b in ipairs(boxes) do b:Hide() end
  St().CloseMenu()
end
