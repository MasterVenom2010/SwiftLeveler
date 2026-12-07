-- Swift Leveler: Dungeons panel. Click a dungeon and the guide takes you to every quest giver
-- for it (nearest first), then to the entrance.

local ADDON, NS = ...
local D = {}
NS.Dungeons = D

local MEDIA = "Interface\\AddOns\\SwiftLeveler\\media\\"
local ROWS = 9
local ROW_H = 38
local panel, rows, scrollOffset, items = nil, {}, 0, {}

local function hex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) end

local function levelColor(lvl)
  if lvl and GetQuestDifficultyColor then
    local ok, c = pcall(GetQuestDifficultyColor, lvl)
    if ok and c then return { c.r, c.g, c.b } end
  end
  return { 1, 1, 1 }
end

local function refreshItems()
  wipe(items)
  local list = NS.Planner.BuildDungeons() or {}
  local st = NS.Core.state
  local level = UnitLevel("player")
  for _, d in ipairs(list) do
    local near = level >= d.minLvl - 6 and level <= d.maxLvl + 4
    if SwiftLevelerDB.allDungeons or near then
      items[#items + 1] = d
    end
  end
end

local function updateRows()
  if not panel then return end
  local st = NS.Core.state
  local current = SwiftLevelerCharDB.dungeon
  local maxOffset = math.max(0, #items - ROWS)
  if scrollOffset > maxOffset then scrollOffset = maxOffset end
  for i = 1, ROWS do
    local row = rows[i]
    local d = items[i + scrollOffset]
    if d then
      row.dungeon = d
      local lc = levelColor(math.floor((d.minLvl + d.maxLvl) / 2))
      row.name:SetText(d.name)
      row.level:SetText(hex(lc) .. (d.minLvl == d.maxLvl and ("Lvl %d"):format(d.minLvl) or ("Lvl %d-%d"):format(d.minLvl, d.maxLvl)) .. "|r")
      local ready, have, later, done = 0, 0, 0, 0
      if st and st.done then ready, have, later, done = NS.Planner.DungeonStatus(d, st) end
      local parts = {}
      if ready > 0 then parts[#parts + 1] = ("|cffffd100%d to pick up|r"):format(ready) end
      if have > 0 then parts[#parts + 1] = ("|cff66ccff%d in your log|r"):format(have) end
      if later > 0 then parts[#parts + 1] = ("|cff888888%d need a higher level|r"):format(later) end
      if #parts == 0 then parts[1] = done > 0 and "|cff33ff66All done|r" or "|cff888888No quests for you here|r" end
      row.status:SetText(table.concat(parts, "  ·  "))
      row.sel:SetShown(current == d.id)
      row:Show()
    else
      row.dungeon = nil
      row:Hide()
    end
  end
  panel.count:SetText(("%d dungeon%s"):format(#items, #items == 1 and "" or "s"))
  panel.empty:SetShown(#items == 0)
  panel.toggle.text:SetText(SwiftLevelerDB.allDungeons and "Show my level" or "Show all")
end

local function create()
  local UI = NS.UI
  panel = CreateFrame("Frame", "SwiftLevelerDungeons", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  panel:SetSize(320, 64 + ROWS * ROW_H + 10)
  panel:SetFrameStrata("MEDIUM")
  UI.setBackdrop(panel, { 0.035, 0.045, 0.065, 0.95 }, { 0.16, 0.2, 0.28, 1 })
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", function(self) if not SwiftLevelerDB.locked then self:StartMoving() end end)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    SwiftLevelerDB.dungeonPos = { p, rp, x, y }
  end)
  panel:SetClampedToScreen(true)
  local pos = SwiftLevelerDB.dungeonPos
  if pos then
    panel:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else
    panel:SetPoint("TOPRIGHT", SwiftLevelerFrame, "TOPLEFT", -8, 0)
  end
  NS.KeepOnScreen(panel, function()
    SwiftLevelerDB.dungeonPos = nil
    panel:ClearAllPoints()
    panel:SetPoint("TOPRIGHT", SwiftLevelerFrame, "TOPLEFT", -8, 0)
  end)
  panel:SetScale(NS.UI.WindowScale and NS.UI.WindowScale() or SwiftLevelerDB.scale or 1)

  local accent = panel:CreateTexture(nil, "ARTWORK")
  accent:SetPoint("TOPLEFT", 1, -1)
  accent:SetPoint("TOPRIGHT", -1, -1)
  accent:SetHeight(2)
  accent:SetColorTexture(0.8, 0.55, 1, 1)

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 10, -9)
  title:SetText("|cffcc8cffDungeons|r")

  local close = CreateFrame("Button", nil, panel)
  close:SetSize(18, 18)
  close:SetPoint("TOPRIGHT", -6, -7)
  local cx = close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  cx:SetPoint("CENTER")
  cx:SetText("|cff8899aax|r")
  close:SetScript("OnClick", function() panel:Hide() end)

  local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", 10, -28)
  sub:SetPoint("RIGHT", -10, 0)
  sub:SetJustifyH("LEFT")
  sub:SetTextColor(0.55, 0.6, 0.68)
  sub:SetText("Click a dungeon: you'll be guided to its quest givers, then the entrance.")
  sub:SetWordWrap(true)

  local count = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  count:SetPoint("TOPLEFT", 10, -48)
  count:SetTextColor(0.55, 0.6, 0.68)
  panel.count = count

  local empty = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  empty:SetPoint("TOP", 0, -110)
  empty:SetWidth(280)
  empty:SetTextColor(0.55, 0.6, 0.68)
  empty:SetText("No dungeons near your level.\nClick Show all to see every dungeon.")
  empty:Hide()
  panel.empty = empty

  local toggle = UI.FlatButton(panel, "Show all", 96, { 0.8, 0.55, 1 })
  toggle:SetPoint("TOPRIGHT", -8, -44)
  toggle:SetScript("OnClick", function()
    SwiftLevelerDB.allDungeons = not SwiftLevelerDB.allDungeons
    scrollOffset = 0
    refreshItems()
    updateRows()
  end)
  panel.toggle = toggle

  for i = 1, ROWS do
    local row = CreateFrame("Button", nil, panel, BackdropTemplateMixin and "BackdropTemplate" or nil)
    row:SetSize(304, ROW_H - 4)
    row:SetPoint("TOPLEFT", 8, -66 - (i - 1) * ROW_H)
    UI.setBackdrop(row, { 0.07, 0.09, 0.13, 1 }, { 0.13, 0.17, 0.24, 1 })

    local sel = row:CreateTexture(nil, "ARTWORK")
    sel:SetPoint("TOPLEFT", 1, -1)
    sel:SetPoint("BOTTOMLEFT", 1, 1)
    sel:SetWidth(3)
    sel:SetColorTexture(0.8, 0.55, 1, 1)
    sel:Hide()
    row.sel = sel

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(MEDIA .. "target")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", 8, 0)
    icon:SetVertexColor(0.8, 0.55, 1)

    local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 30, -4)
    name:SetJustifyH("LEFT")
    row.name = name

    local level = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    level:SetPoint("TOPRIGHT", -8, -5)
    row.level = level

    local status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 30, 5)
    status:SetPoint("RIGHT", -8, 0)
    status:SetJustifyH("LEFT")
    status:SetWordWrap(false)
    row.status = status

    row:SetScript("OnEnter", function(self) if self.SetBackdropColor then self:SetBackdropColor(0.12, 0.15, 0.21, 1) end end)
    row:SetScript("OnLeave", function(self) if self.SetBackdropColor then self:SetBackdropColor(0.07, 0.09, 0.13, 1) end end)
    row:SetScript("OnClick", function(self)
      if self.dungeon then
        NS.Core.SetDungeon(self.dungeon.id)
        updateRows()
      end
    end)
    rows[i] = row
  end

  panel:EnableMouseWheel(true)
  panel:SetScript("OnMouseWheel", function(_, delta)
    scrollOffset = math.max(0, math.min(math.max(0, #items - ROWS), scrollOffset - delta))
    updateRows()
  end)
end

function D.Toggle()
  if not NS.Planner.BuildDungeons() then
    NS.Core.msg("Still reading quest data. Try again in a few seconds.")
    return
  end
  if not panel then create() end
  if panel:IsShown() then panel:Hide() return end
  refreshItems()
  updateRows()
  panel:Show()
end

function D.Refresh()
  if panel and panel:IsShown() then
    refreshItems()
    updateRows()
  end
end

function D.ApplyScale(s)
  if panel then panel:SetScale(s) end
end
