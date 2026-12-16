-- Swift Leveler: guide window and arrow.

local ADDON, NS = ...
local GetItemCount, GetItemInfo, GetItemIcon, GetItemSpell = NS.API.GetItemCount, NS.API.GetItemInfo, NS.API.GetItemIcon, NS.API.GetItemSpell
local UI = {}
NS.UI = UI

local frame, arrow
local lines = {}
local ARROW_TEX = "Interface\\AddOns\\SwiftLeveler\\arrow"


local function fmtDist(d)
  if not d then return "" end
  if d < 1000 then return ("%d yd"):format(d) end
  return ("%.1fk yd"):format(d / 1000)
end

local function fmtXP(xp)
  if not xp then return "" end
  if xp >= 1000 then return ("%.1fk XP"):format(xp / 1000) end
  return ("%d XP"):format(xp)
end

local function savePos(f, key)
  local point, _, rel, x, y = f:GetPoint()
  SwiftLevelerDB[key] = { point, rel, x, y }
end

local function makeMovable(f, key)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    if not SwiftLevelerDB.locked then self:StartMoving() end
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    savePos(self, key)
  end)
  f:SetClampedToScreen(true)
end

local function placeFrames()
  local db = SwiftLevelerDB
  frame:ClearAllPoints()
  if db.framePos then
    frame:SetPoint(db.framePos[1], UIParent, db.framePos[2], db.framePos[3], db.framePos[4])
  else
    frame:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120)
  end
  arrow:ClearAllPoints()
  if db.arrowPos then
    arrow:SetPoint(db.arrowPos[1], UIParent, db.arrowPos[2], db.arrowPos[3], db.arrowPos[4])
  else
    arrow:SetPoint("TOP", UIParent, "TOP", 0, -140)
  end
end

-- Translated labels (Locale.lua fills NS.L).
function UI.L(text) return (NS.L and NS.L[text]) or text end

local DIM = { 0.55, 0.6, 0.68 }
local KINDCOL = {
  pickup = { 1, 0.82, 0.2 }, ["do"] = { 0.35, 0.78, 1 }, turnin = { 0.3, 1, 0.45 }, ["goto"] = { 0.8, 0.55, 1 },
  zone = { 0.95, 0.6, 0.25 }, fly = { 0.4, 0.9, 0.9 }, hearth = { 0.4, 0.9, 0.9 }, train = { 1, 0.5, 0.8 },
  repair = { 0.85, 0.85, 0.85 }, talent = { 0.3, 1, 0.4 }, boat = { 0.4, 0.9, 0.9 },
}
local KINDTXT = {
  pickup = "PICK UP", ["do"] = "DO", turnin = "TURN IN", ["goto"] = "GO TO", zone = "NEXT ZONE", fly = "FLY",
  hearth = "HEARTH", train = "TRAIN", repair = "REPAIR", talent = "TALENT", boat = "TRAVEL",
}
local QUESTKIND = { pickup = true, ["do"] = true, turnin = true }
UI.KINDTXT, UI.KINDCOL = KINDTXT, KINDCOL

-- Colours that also work for red-green colour blindness (the Okabe-Ito set), or the usual ones.
local STANDARD = {}
for k, c in pairs(KINDCOL) do STANDARD[k] = { c[1], c[2], c[3] } end
local SAFE = {
  pickup = { 0.94, 0.89, 0.26 }, ["do"] = { 0.34, 0.71, 0.91 }, turnin = { 0.9, 0.62, 0 }, ["goto"] = { 0.8, 0.47, 0.65 },
  zone = { 0.84, 0.37, 0 }, talent = { 0, 0.62, 0.45 },
}
function UI.ApplyColors()
  local safe = SwiftLevelerDB and SwiftLevelerDB.colors == "safe"
  for k, c in pairs(STANDARD) do
    local src = safe and SAFE[k] or c
    KINDCOL[k][1], KINDCOL[k][2], KINDCOL[k][3] = src[1], src[2], src[3]
  end
  if NS.Style then
    local g = safe and { 0.34, 0.71, 0.91 } or { 0.35, 0.95, 0.55 }
    NS.Style.GREEN[1], NS.Style.GREEN[2], NS.Style.GREEN[3] = g[1], g[2], g[3]
  end
end

-- Capital cities (Undercity is underground by nature; a "cave under the hill" note is wrong there).
local CITY_MAPS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
function UI.InCity(pt)
  if not pt then return false end
  if pt.m and CITY_MAPS[pt.m] then return true end
  local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  return m and CITY_MAPS[m] and pt.m == m or false
end

-- The headline for a step.
local function stepTitle(s, questTitle)
  if s.keepColors then return s.name or "" end
  if s.kind == "goto" then return s.name .. " entrance" end
  if s.kind == "zone" then return ("%s  (%d quests)"):format(s.name, s.count or 0) end
  if QUESTKIND[s.kind] then return questTitle(s) end
  return s.name or ""
end
local MEDIA = "Interface\\AddOns\\SwiftLeveler\\media\\"

local function hex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) end

local function levelColor(lvl)
  if lvl and GetQuestDifficultyColor then
    local ok, c = pcall(GetQuestDifficultyColor, lvl)
    if ok and c then return { c.r, c.g, c.b } end
  end
  return { 1, 1, 1 }
end

local function questTitle(s)
  local lvl = s.id and NS.Planner.QuestLevel(s.id)
  if lvl then return ("%s[%d]|r %s"):format(hex(levelColor(lvl)), lvl, s.name) end
  return s.name or ""
end

local function whereText(s)
  if not s.target then return "" end
  local t = s.target.label
  local map = s.target.pt and C_Map.GetMapInfo(s.target.pt.m)
  local parts = {}
  if t and t ~= "" then parts[#parts + 1] = t end
  if map and map.name and s.target.pt.mx and s.target.pt.my then
    parts[#parts + 1] = ("%s %.0f, %.0f"):format(map.name, s.target.pt.mx * 100, s.target.pt.my * 100)
  end
  return table.concat(parts, "  ·  ")
end

-- What to do for a quest, one line per objective: an action, what, and how many are left.
-- Finished objectives get a tick. Returns lines and a short summary for the screen banner.
local VERB = { monster = "Kill", item = "Collect", object = "", event = "", reputation = "", log = "", spell = "" }
local TICK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"
function UI.ObjectiveLines(id)
  local objs = id and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
  local lines, todo = {}, {}
  for _, o in ipairs(objs or {}) do
    local text = o.text or ""
    local have, need = o.numFulfilled or 0, o.numRequired or 0
    local name = text:gsub("%s*:%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%d+%s*/%s*%d+%s*", ""):gsub("%s+slain$", ""):gsub("%s+[Kk]illed$", "")
    if name == "" then name = text end
    local verb = VERB[o.type or ""] or ""
    if o.type == "monster" and text:lower():find("slain") == nil and text:lower():find("kill") == nil then verb = "Kill" end
    local what = (verb ~= "" and not name:find("^" .. verb)) and (verb .. " " .. name) or name
    if o.finished then
      lines[#lines + 1] = ("%s |cff66dd66%s|r"):format(TICK, name)
    elseif need > 1 then
      local left = need - have
      lines[#lines + 1] = ("|cffffd100•|r |cffffffff%s|r  |cffffd100%d/%d|r  |cff8899aa(%d more)|r"):format(what, have, need, left)
      todo[#todo + 1] = ("%s: %d more"):format(what, left)
    else
      lines[#lines + 1] = ("|cffffd100•|r |cffffffff%s|r"):format(what)
      todo[#todo + 1] = what
    end
  end
  return lines, table.concat(todo, "  ·  ")
end

-- A big line in the middle of the screen for a few seconds.
local flash
function UI.Flash(text)
  if not text or text == "" or SwiftLevelerDB.objectiveFlash == false then return end
  if not flash then
    flash = CreateFrame("Frame", nil, UIParent)
    flash:SetSize(900, 60)
    flash:SetPoint("TOP", UIParent, "TOP", 0, -170)
    flash:SetFrameStrata("HIGH")
    flash.text = flash:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    flash.text:SetPoint("CENTER")
    flash.text:SetShadowOffset(2, -2)
    flash.text:SetTextColor(1, 0.85, 0.3)
    flash.sub = flash:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    flash.sub:SetPoint("TOP", flash.text, "BOTTOM", 0, -4)
    flash.sub:SetShadowOffset(1, -1)
    flash:SetScript("OnUpdate", function(self, e)
      self.t = (self.t or 0) + e
      local a = self.t < 4 and 1 or math.max(0, 1 - (self.t - 4) / 1.5)
      self:SetAlpha(a)
      if a <= 0 then self:Hide() end
    end)
  end
  local head, sub = text:match("^(.-)\n(.*)$")
  flash.text:SetText(head or text)
  flash.sub:SetText(sub or "")
  flash.t = 0
  flash:SetAlpha(1)
  flash:Show()
end

-- Skins. Every window drawn with setBackdrop is remembered so a new skin applies everywhere.
local skinned = setmetatable({}, { __mode = "k" })
local SKINS = {
  swift = { name = "Swift", edge = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 },
  blizzard = { name = "Blizzard", bg = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edge = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 16, inset = 4, keepColor = true },
  classic = { name = "Classic", bg = "Interface\\Tooltips\\UI-Tooltip-Background", edge = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, inset = 3 },
  glass = { name = "Glass", edge = "Interface\\Buttons\\WHITE8x8", edgeSize = 1, alpha = 0.45 },
}
local SCHEMES = {
  dusk = { name = "Dusk", tint = { 1, 1, 1 } },
  night = { name = "Night", tint = { 0.6, 0.6, 0.7 } },
  graphite = { name = "Graphite", tint = { 1.6, 1.55, 1.45 } },
  ember = { name = "Ember", tint = { 1.7, 1.05, 0.7 } },
}
UI.SKINS, UI.SCHEMES = SKINS, SCHEMES

-- Opacity and the Glass skin are for the guide window; menus stay solid so they're readable.
local SOLID = { SwiftLevelerSettings = true, SwiftLevelerHub = true, SwiftLevelerReport = true,
  SwiftLevelerTextDialog = true, SwiftLevelerWelcome = true, SwiftLevelerCheck = true, SwiftLevelerDrop = true }
local function inSolid(f)
  local p, n = f, 0
  while p and n < 12 do
    local name = p.GetName and p:GetName()
    if name and SOLID[name] then return true end
    p = p.GetParent and p:GetParent()
    n = n + 1
  end
  return false
end

local function paint(f, bg, border)
  local db = SwiftLevelerDB or {}
  local skin = SKINS[db.skin or "swift"] or SKINS.swift
  local scheme = SCHEMES[db.scheme or "dusk"] or SCHEMES.dusk
  local isButton = f:GetObjectType() == "Button"
  if isButton or skin == SKINS.swift or skin == SKINS.glass then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  else
    local i = skin.inset or 0
    f:SetBackdrop({ bgFile = skin.bg or "Interface\\Buttons\\WHITE8x8", edgeFile = skin.edge, edgeSize = skin.edgeSize, tile = true, tileSize = 16,
      insets = { left = i, right = i, top = i, bottom = i } })
  end
  local t = scheme.tint
  local solid = isButton or inSolid(f)
  local alpha = (bg[4] or 1) * (solid and 1 or (db.opacity or 1)) * ((not solid and skin.alpha) or 1)
  if skin.keepColor and not isButton then
    f:SetBackdropColor(1, 1, 1, alpha)
    f:SetBackdropBorderColor(1, 1, 1, 1)
  else
    f:SetBackdropColor(math.min(1, bg[1] * t[1]), math.min(1, bg[2] * t[2]), math.min(1, bg[3] * t[3]), alpha)
    f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
  end
end

-- EllesmereUI: when it's installed (and its skinning is on for us), it paints our windows in
-- the user's theme through its public skinning API.
local SHELLS = { SwiftLevelerFrame = true, SwiftLevelerHub = true, SwiftLevelerSettings = true, SwiftLevelerReport = true,
  SwiftLevelerWelcome = true, SwiftLevelerDungeons = true }
local euiDone = setmetatable({}, { __mode = "k" })
local function euiSkin(f)
  local S = NS.EUIS
  if not S or euiDone[f] or (SwiftLevelerDB and SwiftLevelerDB.followEUI == false) then return end
  euiDone[f] = true
  local name = f.GetName and f:GetName()
  local ok = pcall(function()
    if f:GetObjectType() == "Button" then S.Button(f)
    elseif name and SHELLS[name] then S.Shell(f)
    else S.Panel(f, { inset = true }) end
  end)
  if not ok then euiDone[f] = nil end
end
UI.EUISkin = euiSkin

function UI.EUIAll()
  for f in pairs(skinned) do euiSkin(f) end
  if frame and frame.accent and NS.EUIS and NS.EUIS.GetAccentColor then
    local r, g, b = NS.EUIS.GetAccentColor()
    if r then frame.accent:SetColorTexture(r, g, b, 1) end
  end
end

local function setBackdrop(f, bg, border)
  if not f.SetBackdrop then return end
  skinned[f] = { bg, border }
  if NS.EUIS and SwiftLevelerDB and SwiftLevelerDB.followEUI ~= false then
    euiSkin(f)
    return
  end
  paint(f, bg, border)
end
UI.setBackdrop = setBackdrop

-- Window style, border, width and font for the guide window.
local origFonts = setmetatable({}, { __mode = "k" })
local FONTS = { game = nil, clean = "Fonts\\ARIALN.TTF", classic = "Fonts\\FRIZQT__.TTF", fancy = "Fonts\\MORPHEUS.TTF" }
function UI.ApplyStyle()
  if not frame then return end
  local db = SwiftLevelerDB
  frame:SetWidth(db.frameWidth or 340)
  local transparent = db.windowStyle == "transparent"
  local eui = NS.EUIS and db.followEUI ~= false
  for _, f in ipairs(eui and {} or { frame, frame.card }) do
    if f.SetBackdropColor then
      local c = skinned[f]
      if c then paint(f, c[1], c[2]) end
      if transparent then
        f:SetBackdropColor(0, 0, 0, f == frame and 0 or 0.25)
      end
      if transparent or db.showBorder == false then f:SetBackdropBorderColor(0, 0, 0, 0) end
    end
  end
  if frame.accent then frame.accent:SetShown(db.showHeader ~= false and not transparent) end
  local font = FONTS[db.font or "game"]
  if (db.font or "game") == "game" and NS.EUIS and db.followEUI ~= false and NS.EUIS.GetFont then
    local ok, path = pcall(NS.EUIS.GetFont)
    if ok and path then font = path end
  end
  local strings = { frame.title, frame.mode, frame.card.kind, frame.card.xp, frame.card.name, frame.card.where, frame.card.objectives, frame.nextLabel, frame.rate }
  for _, row in ipairs(lines) do strings[#strings + 1] = row.left strings[#strings + 1] = row.right end
  for _, fs in ipairs(strings) do
    if fs then
      if not origFonts[fs] then origFonts[fs] = { fs:GetFont() } end
      local o = origFonts[fs]
      if font then fs:SetFont(font, o[2] or 12, transparent and "OUTLINE" or "")
      else fs:SetFont(o[1], o[2] or 12, transparent and "OUTLINE" or (o[3] or "")) end
    end
  end
end

-- Picking a skin, colours, opacity or window style is a choice of your own look, so stop
-- following EllesmereUI's theme. Windows it already painted need a reload to let go.
function UI.UserPickedLook()
  local db = SwiftLevelerDB
  if NS.EUIS and (db.followEUI ~= false or next(euiDone)) then
    db.followEUI = false
    -- EllesmereUI's paint stays on the windows until a reload, hiding these choices.
    if next(euiDone) then
      if StaticPopupDialogs and StaticPopup_Show then
        StaticPopupDialogs.SWIFTLEVELER_RELOAD_LOOK = StaticPopupDialogs.SWIFTLEVELER_RELOAD_LOOK or {
          text = "Swift Leveler will use your own skin, colours and opacity instead of EllesmereUI's look.\n\nReload the interface now to switch?",
          button1 = RELOADUI or "Reload", button2 = LATER or "Later",
          OnAccept = function() NS.Reload() end,
          timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
        StaticPopup_Show("SWIFTLEVELER_RELOAD_LOOK")
      else
        print("|cff33ccffSwift Leveler:|r type /reload to switch to your own skin.")
      end
      if NS.Settings and NS.Settings.Refresh then NS.Settings.Refresh() end
      return
    end
  end
  UI.ApplySkin()
end

function UI.ApplySkin()
  if NS.EUIS and SwiftLevelerDB.followEUI ~= false then UI.EUIAll() return end
  for f, c in pairs(skinned) do pcall(paint, f, c[1], c[2]) end
  pcall(UI.ApplyStyle)
end

-- Flat, modern button.
function UI.FlatButton(parent, text, width, color)
  local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetSize(width, 20)
  color = color or { 0.35, 0.78, 1 }
  setBackdrop(b, { 0.1, 0.13, 0.18, 1 }, { color[1] * 0.6, color[2] * 0.6, color[3] * 0.6, 1 })
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  fs:SetPoint("CENTER")
  fs:SetText(text)
  fs:SetTextColor(color[1], color[2], color[3])
  b.text = fs
  b:SetScript("OnEnter", function(self)
    if self.SetBackdropColor and not NS.EUIS then self:SetBackdropColor(0.16, 0.2, 0.27, 1) end
    if self.tip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(self.tip[1])
      GameTooltip:AddLine(self.tip[2], 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    if self.SetBackdropColor and not NS.EUIS then self:SetBackdropColor(0.1, 0.13, 0.18, 1) end
    GameTooltip_Hide()
  end)
  return b
end

function UI.Create()
  frame = CreateFrame("Frame", "SwiftLevelerFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetSize(340, 200)
  frame:SetFrameStrata("MEDIUM")
  setBackdrop(frame, { 0.035, 0.045, 0.065, 0.93 }, { 0.16, 0.2, 0.28, 1 })
  makeMovable(frame, "framePos")

  -- Accent line along the top
  local accent = frame:CreateTexture(nil, "ARTWORK")
  accent:SetPoint("TOPLEFT", 1, -1)
  accent:SetPoint("TOPRIGHT", -1, -1)
  accent:SetHeight(2)
  accent:SetColorTexture(1, 1, 1, 1)
  frame.accent = accent
  if accent.SetGradient and CreateColor then
    pcall(accent.SetGradient, accent, "HORIZONTAL", CreateColor(0.2, 0.75, 1, 1), CreateColor(1, 0.78, 0.25, 1))
  else
    accent:SetColorTexture(0.2, 0.75, 1, 1)
  end

  local logo = frame:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(MEDIA .. "logo")
  logo:SetSize(20, 20)
  logo:SetPoint("TOPLEFT", 8, -7)

  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
  title:SetText("|cffffffffSwift|r |cff33ccffLeveler|r")
  frame.title = title

  local close = CreateFrame("Button", nil, frame)
  close:SetSize(18, 18)
  close:SetPoint("TOPRIGHT", -6, -8)
  local cx = close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  cx:SetPoint("CENTER")
  cx:SetText("|cff8899aax|r")
  close:SetScript("OnClick", function()
    SwiftLevelerCharDB.hidden = true
    UI.ApplyVisibility()
    NS.Core.msg("Hidden. Type |cffffd100/sl|r to show it again.")
  end)

  local dungeonsBtn = UI.FlatButton(frame, UI.L("Guides"), 70, { 0.8, 0.55, 1 })
  dungeonsBtn:SetPoint("RIGHT", close, "LEFT", -6, 0)
  local bug = UI.FlatButton(frame, "!", 18, { 1, 0.5, 0.4 })
  bug:SetPoint("RIGHT", dungeonsBtn, "LEFT", -4, 0)
  bug:SetScript("OnClick", function() if NS.Tools then NS.Tools.ShowReport() end end)
  bug.tip = { "Something wrong? Report it", "Wrong way, wrong quest, no location? Opens a report with where you are, what the guide and the arrow were doing and the last errors, ready to copy and send." }
  local reload = UI.FlatButton(frame, "Reload", 50, { 0.45, 0.9, 0.55 })
  reload:SetPoint("RIGHT", bug, "LEFT", -4, 0)
  reload:SetScript("OnClick", function()
    if InCombatLockdown and InCombatLockdown() then
      print("|cff33ccffSwift Leveler:|r Can't reload in combat. Try again once the fight is over.")
      return
    end
    NS.Reload()
  end)
  reload.tip = { "Reload the UI", "Same as typing /reload." }
  dungeonsBtn:SetScript("OnClick", function() if NS.Hub then NS.Hub.Toggle() else NS.Dungeons.Toggle() end end)
  dungeonsBtn.tip = { UI.L("Guides"), "Guides, Lookup, Dungeons, Rares, Professions and Talents." }

  local mode = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  mode:SetPoint("TOPLEFT", 10, -32)
  mode:SetTextColor(1, 0.6, 0.2)
  frame.mode = mode

  -- Current step card
  local card = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
  card:SetPoint("TOPLEFT", 8, -34)
  card:SetPoint("TOPRIGHT", -8, -34)
  card:SetHeight(80)
  setBackdrop(card, { 0.07, 0.09, 0.13, 1 }, { 0.13, 0.17, 0.24, 1 })
  frame.card = card

  local bar = card:CreateTexture(nil, "ARTWORK")
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("BOTTOMLEFT", 1, 1)
  bar:SetWidth(3)
  bar:SetColorTexture(1, 0.82, 0.2, 1)
  card.bar = bar

  local kind = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  kind:SetPoint("TOPLEFT", 12, -7)
  card.kind = kind

  local xp = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  xp:SetPoint("TOPRIGHT", -8, -7)
  xp:SetTextColor(1, 0.82, 0.2)
  card.xp = xp

  local name = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  name:SetPoint("TOPLEFT", kind, "BOTTOMLEFT", 0, -3)
  name:SetPoint("RIGHT", -8, 0)
  name:SetJustifyH("LEFT")
  name:SetWordWrap(true)
  card.name = name

  local where = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  where:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
  where:SetPoint("RIGHT", -8, 0)
  where:SetJustifyH("LEFT")
  where:SetTextColor(DIM[1], DIM[2], DIM[3])
  card.where = where

  local objectives = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  objectives:SetPoint("TOPLEFT", where, "BOTTOMLEFT", 0, -5)
  objectives:SetSpacing(2)
  objectives:SetPoint("RIGHT", -8, 0)
  objectives:SetJustifyH("LEFT")
  objectives:SetTextColor(1, 0.85, 0.5)
  card.objectives = objectives

  -- Progress bar for the step (objectives done, or steps of a guide).
  local progBg = card:CreateTexture(nil, "ARTWORK")
  progBg:SetPoint("BOTTOMLEFT", 12, 5)
  progBg:SetPoint("BOTTOMRIGHT", -8, 5)
  progBg:SetHeight(3)
  progBg:SetColorTexture(1, 1, 1, 0.08)
  local prog = card:CreateTexture(nil, "OVERLAY")
  prog:SetPoint("TOPLEFT", progBg, "TOPLEFT")
  prog:SetHeight(3)
  card.progBg, card.prog = progBg, prog

  local skip = UI.FlatButton(frame, UI.L("Skip"), 54, { 0.95, 0.45, 0.4 })
  skip:SetScript("OnClick", function() NS.Core.SkipCurrent() end)
  skip.tip = { "Skip this quest", "Swift Leveler will stop suggesting it. /sl unskip brings it back." }
  frame.skip = skip

  local best = UI.FlatButton(frame, UI.L("Guide"), 64, { 0.3, 1, 0.45 })
  best:SetPoint("RIGHT", skip, "LEFT", -6, 0)
  best:SetScript("OnClick", function() NS.Core.ClearFocus() end)
  best.tip = { "Back to your guide", "Stop following your pick or dungeon and go back to your leveling route, where you were on it." }
  best:Hide()
  frame.best = best

  local nextLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  nextLabel:SetText(UI.L("UP NEXT"))
  nextLabel:SetTextColor(DIM[1], DIM[2], DIM[3])
  frame.nextLabel = nextLabel

  for i = 1, 4 do
    local row = {}
    row.dot = frame:CreateTexture(nil, "ARTWORK")
    row.dot:SetTexture(MEDIA .. "dot")
    row.dot:SetSize(8, 8)
    row.left = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.left:SetJustifyH("LEFT")
    row.left:SetWordWrap(false)
    row.right = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetJustifyH("RIGHT")
    row.right:SetTextColor(DIM[1], DIM[2], DIM[3])
    lines[i] = row
  end

  -- XP bar footer
  local xpbg = frame:CreateTexture(nil, "ARTWORK")
  xpbg:SetHeight(5)
  xpbg:SetColorTexture(0.12, 0.1, 0.18, 1)
  frame.xpbg = xpbg
  local xpfill = frame:CreateTexture(nil, "OVERLAY")
  xpfill:SetHeight(5)
  xpfill:SetColorTexture(0.62, 0.38, 0.95, 1)
  frame.xpfill = xpfill
  local rate = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  rate:SetTextColor(DIM[1], DIM[2], DIM[3])
  frame.rate = rate

  -- Arrow
  -- The arrow: a 3D arrow lying on the ground in front of you (Polestar's sprite sheet of 100
  -- headings, Polestar's art, GPL-3.0-only: the two frames either side of the heading are
  -- cross-faded so it turns smoothly), with the distance, the time to get there and what
  -- to do there under it.
  arrow = CreateFrame("Frame", "SwiftLevelerArrow", UIParent)
  arrow:SetSize(220, 130)
  makeMovable(arrow, "arrowPos")
  local dial = CreateFrame("Frame", nil, arrow)
  dial:SetSize(64, 64)
  dial:SetPoint("TOP")
  local function sheet(file, sub, add)
    local t = dial:CreateTexture(nil, "ARTWORK", nil, sub)
    t:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\" .. file)
    t:SetSize(96, 96)
    t:SetPoint("CENTER")
    if add then t:SetBlendMode("ADD") end
    return t
  end
  arrow.sheet, arrow.sheet2 = sheet("arrow3d", 0), sheet("arrow3d", 1)
  arrow.spec, arrow.spec2 = sheet("arrow3d-spec", 2, true), sheet("arrow3d-spec", 3, true)
  arrow.sheet2:SetVertexColor(1, 1, 1, 0) arrow.spec2:SetVertexColor(1, 1, 1, 0)
  -- the old flat arrow, kept for the other uses of arrow.tex (alpha and colour)
  local tex = dial:CreateTexture(nil, "BACKGROUND")
  tex:SetSize(1, 1) tex:SetPoint("CENTER") tex:SetAlpha(0)
  arrow.tex = tex
  local dtext = arrow:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  dtext:SetPoint("TOP", dial, "BOTTOM", 0, 2)
  dtext:SetShadowOffset(1, -1)
  arrow.dist = dtext
  local eta = arrow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  eta:SetPoint("TOP", dtext, "BOTTOM", 0, -1)
  eta:SetTextColor(0.85, 0.85, 0.85)
  arrow.eta = eta
  local what = arrow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  what:SetPoint("TOP", eta, "BOTTOM", 0, -2)
  what:SetWidth(240)
  what:SetJustifyH("CENTER")
  what:SetWordWrap(true)
  if what.SetMaxLines then what:SetMaxLines(3) end
  what:SetShadowOffset(1, -1)
  arrow.what = what
  local elapsed = 0
  arrow:SetScript("OnUpdate", NS.Guard("arrow", function(self, e)
    elapsed = elapsed + e
    if elapsed >= 0.04 then
      elapsed = 0
      UI.UpdateArrow()
    end
    UI.ArrowAnimate(e)
  end, 1.5))

  placeFrames()
  UI.ApplyScale()
  if UI.AddResizeGrip then pcall(UI.AddResizeGrip) end
  pcall(UI.ApplyStyle)
  NS.KeepOnScreen(frame, function() SwiftLevelerDB.framePos = nil placeFrames() end)
  NS.KeepOnScreen(arrow, function() SwiftLevelerDB.arrowPos = nil placeFrames() end)
  UI.ApplyVisibility()
  UI.SetStatus("Loading...")
end

-- Gamepad: a key binding (Key Bindings > Swift Leveler) gives the guide window the gamepad.
-- D-pad picks a step in Up next, A follows it, Y skips the current step, X opens the hub,
-- B gives the gamepad back (or goes back to the best route).
local padSel = 0
local padHint
function UI.TogglePadFocus()
  if not frame or not frame.EnableGamePadButton then return end
  local on = not frame.padOn
  frame.padOn = on
  frame:EnableGamePadButton(on)
  padSel = 0
  if not padHint then
    padHint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    padHint:SetPoint("TOP", frame, "BOTTOM", 0, -4)
    padHint:SetText("|cff66ccffD-pad|r Pick  |cff66ccffA|r Follow  |cff66ccffY|r Skip  |cff66ccffX|r Guides  |cff66ccffB|r Done")
  end
  padHint:SetShown(on)
  for _, row in ipairs(lines) do if row.sel then row.sel:Hide() end end
  if not on then return end
  frame:SetScript("OnGamePadButtonDown", function(_, button)
    local steps = NS.Core.steps or {}
    local shown = 0
    for _, row in ipairs(lines) do if row.left:IsShown() then shown = shown + 1 end end
    if button == "PADDDOWN" then padSel = math.min(shown, padSel + 1)
    elseif button == "PADDUP" then padSel = math.max(0, padSel - 1)
    elseif button == "PAD1" then
      local s = steps[padSel + 1]
      if padSel > 0 and s and s.id and NS.Core.state.log[s.id] then NS.Core.Focus(s.id)
      elseif padSel > 0 and s and s.target then NS.Core.GoToPoint(s.target.pt, s.name) end
      padSel = 0
    elseif button == "PAD4" then NS.Core.SkipCurrent()
    elseif button == "PAD3" then if NS.Hub then NS.Hub.Toggle() end
    elseif button == "PAD2" then
      local c = SwiftLevelerCharDB
      if c.focus or c.dungeon or c.guideList or c.point or c.route then NS.Core.ClearFocus() else UI.TogglePadFocus() end
      return
    end
    for i, row in ipairs(lines) do
      if not row.sel then
        row.sel = frame:CreateTexture(nil, "BACKGROUND")
        row.sel:SetColorTexture(0.3, 0.7, 1, 0.25)
      end
      row.sel:ClearAllPoints()
      row.sel:SetPoint("TOPLEFT", row.dot, "TOPLEFT", -3, 3)
      row.sel:SetPoint("BOTTOMRIGHT", row.right, "BOTTOMRIGHT", 3, -2)
      row.sel:SetShown(i == padSel and row.left:IsShown())
    end
  end)
end

-- Pixel-perfect UIs (ElvUI style) make one UI unit one screen pixel, so on 1440p and 4K
-- screens everything gets tiny. Until you pick a size with /sl scale, Swift Leveler grows
-- its windows to match the usual size.
function UI.WindowScale()
  local db = SwiftLevelerDB
  local s = db.scale or 1
  if not db.scaleSet then
    local h = UIParent:GetHeight() or 768
    if h > 1000 then s = s * math.min(1.8, h / 850) end
  end
  return s
end

function UI.ApplyScale()
  local s = UI.WindowScale()
  frame:SetScale(s)
  arrow:SetScale(s * ((SwiftLevelerDB and tonumber(SwiftLevelerDB.arrowScale)) or 1))
  if NS.Dungeons and NS.Dungeons.ApplyScale then NS.Dungeons.ApplyScale(s) end
end

-- Resizing the window: drag the grip at its bottom-right corner. The whole window grows or shrinks together, its top-left corner staying put, and the
-- size is kept (/sl scale auto goes back to following the screen).
local function setWindowScale(newScale)
  newScale = math.max(0.5, math.min(2, newScale))
  local old = frame:GetScale()
  local L, T = frame:GetLeft(), frame:GetTop()
  if not L or not T then return end
  L, T = L * old, T * old                     -- in UIParent's units
  frame:SetScale(newScale)
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", L / newScale, T / newScale)
  local db = SwiftLevelerDB
  db.scale, db.scaleSet = newScale, true
  db.framePos = { "TOPLEFT", "BOTTOMLEFT", L / newScale, T / newScale }
end
UI.SetWindowScale = setWindowScale

local function addResizeGrip()
  if frame.grip then return end
  local g = CreateFrame("Button", nil, frame)
  g:SetSize(16, 16)
  g:SetPoint("BOTTOMRIGHT", -2, 2)
  g:SetFrameLevel(frame:GetFrameLevel() + 10)
  g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  g:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Resize")
    GameTooltip:AddLine("Drag to make the window bigger or smaller.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  g:SetScript("OnLeave", function() GameTooltip:Hide() end)
  g:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" or SwiftLevelerDB.locked or (InCombatLockdown and InCombatLockdown()) then return end
    self.sizing = true
    self:SetScript("OnUpdate", function()
      local sc = frame:GetScale()
      local L, T = frame:GetLeft(), frame:GetTop()
      if not L then return end
      L, T = L * sc, T * sc
      local cx, cy = GetCursorPosition()
      local ui = UIParent:GetEffectiveScale()
      cx, cy = cx / ui, cy / ui
      local w, h = frame:GetWidth(), frame:GetHeight()
      local want = math.max((cx - L) / w, (T - cy) / h)
      if want and want > 0 and math.abs(want - sc) > 0.005 then setWindowScale(want) end
    end)
  end)
  g:SetScript("OnMouseUp", function(self)
    self.sizing = false
    self:SetScript("OnUpdate", nil)
  end)
  frame.grip = g
end
UI.AddResizeGrip = addResizeGrip

function UI.ResetPositions()
  placeFrames()
end

-- Windows saved on one screen can end up outside a smaller one (new resolution, window
-- mode, a UI addon changing the scale). Anything mostly off screen goes back home.
function NS.OnScreen(f)
  if not f or not f.GetCenter then return true end
  local x, y = f:GetCenter()
  if not x then return true end
  local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  x, y = x * s, y * s
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  return x > 0 and x < w and y > 0 and y < h
end

-- Big windows shrink to fit small or short screens (1280x720, windowed mode, big UI scale).
-- Leaves room at the bottom for action bars and the XP bar, which many UIs draw on top.
function NS.FitToScreen(f)
  if not f or not f.GetHeight then return end
  local h, w = f:GetHeight() or 0, f:GetWidth() or 0
  if h <= 0 or w <= 0 then return end
  local s = math.min(1, (UIParent:GetHeight() - 170) / h, (UIParent:GetWidth() - 40) / w)
  s = math.max(0.5, s)
  f:SetScale(s)
  -- sit between the top of the screen and the action bars
  if f.swiftCentered ~= false then
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "TOP", 0, -30 / s)
  end
end

local watched = {}
-- f: the frame; reset: puts it in its default spot (and clears the saved spot).
function NS.KeepOnScreen(f, reset)
  if not f then return end
  if f.SetClampedToScreen then f:SetClampedToScreen(true) end
  watched[f] = reset
  if not ((InCombatLockdown and InCombatLockdown()) and f.IsProtected and f:IsProtected()) and not NS.OnScreen(f) then reset() end
end

function UI.CheckScreens()
  local fight = InCombatLockdown and InCombatLockdown()
  for f, reset in pairs(watched) do
    -- secure buttons can't be moved in combat; they get checked again on the next event
    if not (fight and f.IsProtected and f:IsProtected()) and not NS.OnScreen(f) then reset() end
  end
end

do
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_ENTERING_WORLD" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e)
    if e ~= "PLAYER_ENTERING_WORLD" and frame then pcall(UI.ApplyScale) end
    if C_Timer and C_Timer.After then C_Timer.After(0.5, UI.CheckScreens) else UI.CheckScreens() end
  end)
end

function UI.ApplyVisibility()
  local hidden = SwiftLevelerCharDB.hidden
  local cards = NS.Cards and NS.Cards.On()
  NS.SetShownSafe(frame, not hidden and not cards)
  if NS.Cards and NS.Cards.Visibility then NS.Cards.Visibility(hidden) end
  local cur = NS.Core.current
  local fp = NS.GroundLine and NS.GroundLine.firstPerson and SwiftLevelerDB.guide ~= "arrow"
  local flying = NS.GroundLine and NS.GroundLine.onTaxi
  -- hiding the window keeps the arrow (and the wisp and line): only the window goes
  arrow:SetShown(not flying and not SwiftLevelerCharDB.paused and ((SwiftLevelerDB.showArrow and SwiftLevelerDB.guide ~= "line") or fp)
    and cur ~= nil and cur.target ~= nil and not (NS.Paths and NS.Paths.SPFActive()))
end

-- Lays out everything under the card and sets the window height.
local function layout(nRows)
  local card = frame.card
  local cardH = 12 + card.kind:GetStringHeight() + 3 + card.name:GetStringHeight() + 3
    + card.where:GetStringHeight() + (card.objectives:GetText() ~= "" and (4 + card.objectives:GetStringHeight()) or 0) + 10
    + (card.progBg:IsShown() and 6 or 0)
  card:SetHeight(math.max(56, cardH))
  local modeOn = frame.mode:GetText() ~= ""
  card:ClearAllPoints()
  card:SetPoint("TOPLEFT", 8, modeOn and -48 or -34)
  card:SetPoint("TOPRIGHT", -8, modeOn and -48 or -34)

  frame.skip:ClearAllPoints()
  frame.skip:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -6)

  local y = -6 - 20 - 8
  frame.nextLabel:ClearAllPoints()
  frame.nextLabel:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 2, y)
  frame.nextLabel:SetShown(nRows > 0)
  for i, row in ipairs(lines) do
    local show = i <= nRows
    row.dot:SetShown(show) row.left:SetShown(show) row.right:SetShown(show)
    if show then
      local ry = y - 14 - (i - 1) * 16
      row.dot:ClearAllPoints()
      row.dot:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 2, ry - 3)
      row.right:ClearAllPoints()
      row.right:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", -2, ry)
      row.left:ClearAllPoints()
      row.left:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 14, ry)
      row.left:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    end
  end
  local listH = nRows > 0 and (14 + nRows * 16 + 4) or 0
  local footY = y - listH - 6
  frame.xpbg:ClearAllPoints()
  frame.xpbg:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, footY)
  frame.xpbg:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, footY)
  local frac = 0
  local maxXP = UnitXPMax("player")
  if maxXP and maxXP > 0 then frac = UnitXP("player") / maxXP end
  frame.xpfill:ClearAllPoints()
  frame.xpfill:SetPoint("TOPLEFT", frame.xpbg, "TOPLEFT")
  frame.xpfill:SetWidth(math.max(1, (frame:GetWidth() - 16) * frac))
  frame.rate:ClearAllPoints()
  frame.rate:SetPoint("TOPLEFT", frame.xpbg, "BOTTOMLEFT", 0, -4)
  frame.rate:SetPoint("TOPRIGHT", frame.xpbg, "BOTTOMRIGHT", 0, -4)
  frame.rate:SetJustifyH("CENTER")

  local top = modeOn and 48 or 34
  NS.SetHeightSafe(frame, top + card:GetHeight() - footY + 5 + 18)
end

function UI.SetStatus(text)
  if not frame then return end
  UI.statusText = text
  local c = frame.card
  local cdb = SwiftLevelerCharDB
  frame.best:SetShown(cdb.focus ~= nil or cdb.dungeon ~= nil or cdb.guideList ~= nil or cdb.point ~= nil or cdb.route ~= nil)
  frame.mode:SetText("")
  c.bar:SetColorTexture(DIM[1], DIM[2], DIM[3], 1)
  c.kind:SetText("|cff8899aaSWIFT LEVELER|r")
  c.xp:SetText("")
  c.name:SetText(text)
  c.where:SetText("")
  c.objectives:SetText("")
  frame.rate:SetText("")
  layout(0)
end

function UI.Update()
  if not frame then return end
  local steps = NS.Core.steps
  local cur = NS.Core.current
  local st = NS.Core.state
  UI.statusText = nil

  if not cur then
    if not st.pos then
      UI.SetStatus("Can't see your position here. Dungeons and some areas hide it.")
    elseif st.logFull then
      UI.SetStatus("Your quest log is full and nothing in it can be worked on nearby. Abandon a quest or travel.")
    else
      UI.SetStatus("No quests found nearby for your level. Try another zone, the Dungeons list, or /sl unskip.")
    end
    UI.ApplyVisibility()
    return
  end

  local dungeon = NS.Core.dungeon
  local cdb = SwiftLevelerCharDB
  if dungeon then
    frame.mode:SetText(UI.L("DUNGEON") .. ": " .. dungeon.name:upper())
  elseif cdb.point then
    frame.mode:SetText(UI.L("GOING TO") .. ": " .. (cdb.point.label or ""):upper())
  elseif NS.Core.guideName then
    frame.mode:SetText(UI.L("GUIDE") .. ": " .. NS.Core.guideName:upper())
  elseif cur.focused then
    frame.mode:SetText(UI.L("YOUR PICK"))
  else
    frame.mode:SetText("")
  end
  frame.best:SetShown(dungeon ~= nil or cur.focused == true or cdb.point ~= nil or NS.Core.guideName ~= nil)

  local c = frame.card
  local col = KINDCOL[cur.kind] or DIM
  c.bar:SetColorTexture(col[1], col[2], col[3], 1)
  c.kind:SetText(hex(col) .. UI.L(KINDTXT[cur.kind] or cur.kind) .. "|r")
  c.xp:SetText(cur.xp and fmtXP(cur.xp) or "")
  c.name:SetText(stepTitle(cur, questTitle))
  local whereStr
  if cur.noTarget then
    whereStr = "|cffff9933No location known for this quest. Check the quest text.|r"
  else
    whereStr = whereText(cur) .. (cur.dist and ("  ·  " .. fmtDist(cur.dist)) or "")
  end
  c.where:SetText(whereStr)
  local notes = {}
  if cur.note then notes[#notes + 1] = cur.note end
  if cur.danger then notes[#notes + 1] = ("|cffff5544Careful: level %d enemies there.|r"):format(cur.danger) end
  local cave = NS.Paths and NS.Paths.CaveEntrance and cur.target and cur.target.pt and NS.Paths.CaveEntrance(cur.target.pt)
  if cave and not NS.Paths.InsideCave(cave) then
    notes[#notes + 1] = ("|cff66ccffIt's inside a cave (%s): the arrow takes you to the entrance first.|r"):format(cave.caveName or cave.name or "cave")
  elseif not cave and QUESTKIND[cur.kind] and not UI.InCity(cur.target and cur.target.pt)
    and NS.Paths and NS.Paths.Underground and cur.target and cur.target.pt then
    local under = NS.Paths.Underground(cur.target.pt)
    local uz = NS.Paths and NS.Paths.PlayerZ and NS.Paths.PlayerZ()
    if under and not (uz and uz < under + 15) then
      notes[#notes + 1] = "|cff66ccffIt's down in the cave under the hill: the line takes you in through the cave's mouth.|r"
    end
  end
  do
    local okh, hint = false, nil
    if NS.Paths and NS.Paths.FloorHint and cur.target and cur.target.pt then okh, hint = pcall(NS.Paths.FloorHint, cur.target.pt) end
    if okh and hint then notes[#notes + 1] = "|cff66ccff" .. hint .. ".|r" end
  end
  if cur.together and #cur.together > 0 then
    notes[#notes + 1] = ("|cff66ccffAlso here, do them together:|r %s"):format(table.concat(cur.together, ", "))
  end
  -- Turn-in with a choice of rewards: name the one to take.
  if cur.kind == "turnin" and cur.id and NS.Planner.rewards and NS.Planner.rewards[cur.id] and NS.Extras.UpgradeGain then
    local bestName, bestGain
    for _, item in ipairs(NS.Planner.rewards[cur.id]) do
      local name = GetItemInfo(item)
      local gain = NS.Extras.UpgradeGain("item:" .. item)
      if name and gain and gain > 0.5 and (not bestGain or gain > bestGain) then bestName, bestGain = name, gain end
    end
    if bestName then notes[#notes + 1] = ("|cff33ff66Take %s as your reward (an upgrade).|r"):format(bestName) end
  end
  local More = NS.More
  if More then
    local mates = More.PartyOn(cur.id)
    if mates then notes[#notes + 1] = "|cff66ccffParty on this too: " .. table.concat(mates, ", ") .. "|r" end
    if SwiftLevelerDB.bagWarning ~= false then
      local free = More.FreeBagSlots()
      if free <= 2 then notes[#notes + 1] = ("|cffff9933Bags almost full: %d free. Sell junk or drop something.|r"):format(free) end
    end
  end
  if cur.kind == "zone" then
    notes[#notes + 1] = "Nothing worth it is left near you. This zone has the most XP for your level."
    local okg, grind = pcall(function() return NS.Growth and NS.Growth.GrindNote() end)
    if okg and grind then notes[#notes + 1] = grind end
  end
  -- Quest hubs: one quest giver at a time, with what to do at this one and how many are left.
  if (cur.kind == "pickup" or cur.kind == "turnin") and cur.target and cur.target.label then
    local here, givers, seen, order = { pickup = {}, turnin = {} }, 0, {}, 0
    for _, s in ipairs(steps) do
      if s.tier == 1 and s.target and s.target.label and (s.kind == "pickup" or s.kind == "turnin") then
        if not seen[s.target.label] then givers = givers + 1 seen[s.target.label] = givers end
        if s.target.label == cur.target.label then table.insert(here[s.kind], s.name) end
      end
    end
    order = seen[cur.target.label] or 1
    local parts = {}
    if #here.turnin > 0 then parts[#parts + 1] = "turn in " .. table.concat(here.turnin, ", ") end
    if #here.pickup > 0 then parts[#parts + 1] = "pick up " .. table.concat(here.pickup, ", ") end
    if #here.pickup + #here.turnin > 1 then
      table.insert(notes, 1, ("|cffffd100%s:|r %s"):format(cur.target.label, table.concat(parts, "; ")))
    end
    if givers > 1 then table.insert(notes, ("|cff8899aaQuest giver %d of %d here|r"):format(order, givers)) end
  end
  -- What to do, first and plain; notes after it.
  -- What to do, plainest first: one sentence, the checklist, the quest's own words, then a
  -- small line with the step, the chain and where it's handed in.
  local todo = {}
  local questStep = cur.id and (cur.kind == "pickup" or cur.kind == "do" or cur.kind == "turnin")
  local okI, instr = pcall(UI.Instruction, cur, st)
  if okI and instr then
    -- the whole sentence in yellow (names too), so it's the first thing you read
    local yellow = instr:gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "")
    if instr:find("^|cff33ff66") then yellow = "|cff33ff66" .. yellow .. "|r" else yellow = "|cffffd100" .. yellow .. "|r" end
    todo[#todo + 1] = "|cffffd100»|r " .. yellow
  end
  if cur.kind == "do" and cur.id and st.log[cur.id] and not st.log[cur.id].complete then
    local lines = UI.ObjectiveLines(cur.id)
    if #lines > 1 or (#lines == 1 and not (okI and instr)) then
      for _, l in ipairs(lines) do todo[#todo + 1] = "   " .. l end
    end
    if #lines == 0 and cur.open then for _, t in ipairs(cur.open) do todo[#todo + 1] = "   |cffffd100•|r " .. t end end
  end
  if questStep and SwiftLevelerDB.questStage ~= false then
    if cur.kind ~= "turnin" then
      local text = NS.Planner.ObjectivesText and NS.Planner.ObjectivesText(cur.id)
      if text then
        if #text > 150 then text = text:sub(1, 147) .. "..." end
        todo[#todo + 1] = "|cffaab4c0" .. text .. "|r"
      end
    end
    local okF, foot = pcall(UI.QuestFooter, cur, st)
    if okF and foot then todo[#todo + 1] = foot end
  end
  if st.logFull and cur.kind == "pickup" then notes[#notes + 1] = "Quest log full: no new quests until you turn some in (/sl cleanup)." end
  -- the card window (CardUI.lua) shows the same things, laid out its own way
  for _, n in ipairs(notes) do todo[#todo + 1] = n end
  c.objectives:SetText(table.concat(todo, "\n"))

  -- progress bar
  local have, need = 0, 0
  if cur.kind == "do" and cur.id and st.log[cur.id] then
    local objectives = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(cur.id)
    for _, o in ipairs(objectives or {}) do
      local req = o.numRequired or 0
      if req > 0 then have, need = have + math.min(req, o.numFulfilled or 0), need + req
      else have, need = have + (o.finished and 1 or 0), need + 1 end
    end
  elseif SwiftLevelerCharDB.point and SwiftLevelerCharDB.point.total and SwiftLevelerCharDB.point.total > 1 then
    local total = SwiftLevelerCharDB.point.total
    have, need = total - 1 - #(SwiftLevelerCharDB.point.queue or {}), total
  end
  if need > 0 then
    local w = math.max(1, (c.progBg:GetWidth() or 200) * have / need)
    c.prog:SetWidth(w)
    c.prog:SetColorTexture(col[1], col[2], col[3], 0.9)
    c.progBg:Show() c.prog:Show()
  else
    c.progBg:Hide() c.prog:Hide()
  end

  local n, shown = 0, {}
  for i = 2, #steps do
    local s = steps[i]
    if n >= #lines then break end
    local key = s.kind .. (s.id or s.name)
    if not shown[key] then
      shown[key] = true
      n = n + 1
      local row = lines[n]
      local kc = KINDCOL[s.kind] or DIM
      row.dot:SetVertexColor(kc[1], kc[2], kc[3])
      row.left:SetText(stepTitle(s, questTitle) .. (s.danger and " |cffff5544!|r" or ""))
      row.right:SetText((s.xp and (fmtXP(s.xp) .. "  ") or "") .. (s.dist and fmtDist(s.dist) or ""))
    end
  end

  local perHour, minutes = NS.Core.XPRate()
  local rateText
  if perHour then
    rateText = ("Level %d in ~%d min  ·  %.1fk XP/hr"):format(UnitLevel("player") + 1, math.ceil(minutes), perHour / 1000)
    local pace = NS.Session and NS.Session.PaceText()
    if pace then rateText = rateText .. "  ·  " .. pace
    else
      local cmp = NS.Growth and NS.Growth.CompareText and NS.Growth.CompareText(perHour)
      if cmp then rateText = rateText .. "  ·  " .. cmp end
    end
  else
    rateText = ("Level %d  ·  Quests %d/%d"):format(UnitLevel("player"), st.logCount or 0, st.logMax or 20)
  end
  -- XP waiting in finished quests, and the clock on a timed quest.
  if NS.Plus then
    local ready, nReady = NS.Plus.ReadyXP()
    if nReady > 0 and ready > 0 then rateText = rateText .. ("  ·  |cff33ff66+%s ready|r"):format(fmtXP(ready)) end
    local timed = NS.Plus.TimedNote()
    if timed then rateText = "|cffff6655" .. timed .. "|r  ·  " .. rateText end
  end
  frame.rate:SetText(rateText)
  -- the card window (CardUI.lua) shows the same things, laid out its own way
  do
    local up, seen = {}, {}
    for i = 2, #steps do
      local s = steps[i]
      local key = s.rxpStep and ("rxp" .. s.rxpStep) or (s.kind .. (s.id or s.name or ""))
      if not seen[key] then
        seen[key] = true
        local kc = KINDCOL[s.kind] or DIM
        up[#up + 1] = { kind = UI.L(KINDTXT[s.kind] or s.kind) .. (s.rxpStep and ("  ·  Step " .. s.rxpStep) or ""), col = kc,
          lines = s.keepColors and s.lines or nil, later = s.later,
          pt = s.target and s.target.pt or nil, spot = s.target and s.target.label or nil, name = stepTitle(s, questTitle) .. (s.danger and " |cffff5544!|r" or ""),
          title = stepTitle(s, function(x) return x.name or "" end), id = s.id, key = key, dist = s.dist and fmtDist(s.dist) or "",
          right = (s.xp and (fmtXP(s.xp) .. "  ") or "") .. (s.dist and fmtDist(s.dist) or "") }
        if #up >= (cur.keepColors and 5 or 3) then break end
      end
    end
    local objLines = (cur.kind == "do" and cur.id and st.log[cur.id] and not st.log[cur.id].complete) and UI.ObjectiveLines(cur.id) or {}
    -- help for the card: the item to use, a cave's mouth, mobs to watch out for
    local help = {}
    if cur.kind == "do" and NS.Extras and NS.Extras.FindQuestItem then
      local item = NS.Extras.FindQuestItem(cur)
      if type(item) == "number" then
        local name = NS.API.GetItemInfo(item)
        help[#help + 1] = { "bag", (NS.Style.T("Use %s (the button beside this window)")):format(name or "the quest item"), { 0.6, 0.85, 1 } }
      end
    end
    if cur.target and cur.target.pt and NS.Paths and NS.Paths.CaveEntrance then
      local okC, cave = pcall(NS.Paths.CaveEntrance, cur.target.pt)
      if okC and cave and not (NS.Paths.InsideCave and NS.Paths.InsideCave(cave)) then
        help[#help + 1] = { "dungeon", (NS.Style.T("In a cave%s: the line goes in through its mouth")):format(cave.caveName and (" (" .. cave.caveName .. ")") or ""), { 0.6, 0.85, 1 } }
      end
    end
    if cur.kind == "do" and cur.id and NS.Planner.ObjectiveDanger then
      local lv, elite = NS.Planner.ObjectiveDanger(cur.id)
      local me = UnitLevel("player") or 1
      if elite then help[#help + 1] = { "skull", NS.Style.T("Elite enemies here: bring a friend, or pull one at a time"), { 1, 0.45, 0.4 } }
      elseif lv >= me + 3 then help[#help + 1] = { "warning", (NS.Style.T("Enemies here are up to level %d")):format(lv), { 1, 0.65, 0.3 } } end
    end
    UI.cardInfo = {
      help = help,
      mode = frame.mode:GetText() or "", kind = UI.L(KINDTXT[cur.kind] or cur.kind) .. (cur.rxpStep and ("  ·  Step " .. cur.rxpStep) or ""), col = col, kindKey = cur.kind,
      key = cur.kind .. (cur.id or cur.name or ""), id = cur.id, level = cur.id and NS.Planner.QuestLevel(cur.id),
      title = stepTitle(cur, function(x) return x.name or "" end), label = cur.target and cur.target.label,
      dist = cur.dist and fmtDist(cur.dist) or nil, zone = cur.target and cur.target.pt and C_Map.GetMapInfo(cur.target.pt.m) and C_Map.GetMapInfo(cur.target.pt.m).name,
      xp = cur.xp and fmtXP(cur.xp) or "", name = stepTitle(cur, questTitle), where = whereStr,
      instr = okI and instr or nil, objectives = objLines, notes = notes, have = have, need = need,
      upcoming = up, rate = rateText, showBest = frame.best:IsShown(), keepColors = cur.keepColors,
    }
  end
  layout(SwiftLevelerDB.compact and 0 or n)
  UI.ApplyVisibility()
end

-- The stage lines on the quest card:
--   Step 2 of 3:  Pick up  ›  Kill and collect  ›  Hand in      (current stage in gold)
--   Part 2 of 5 of the chain
--   Now: Raptor Head 4 more            (doing it: the objective the arrow is taking you to)
--   Next: Bring 12 Raptor Heads...     (picking it up: what the quest will ask)
--   Then: hand in to Gazrog, The Barrens 51, 30   (once everything's done)
local GOLDC, DIMC, GREENC = "|cffffd100", "|cff8899aa", "|cff66dd66"
local function clip(t, n) if #t > n then return t:sub(1, n - 3) .. "..." end return t end

local function finisherWhere(id)
  local Pl = NS.Planner
  local pts = Pl.finisherPoints and Pl.finisherPoints(id) or {}
  local st = NS.Core.state
  local best = st.pos and Pl.nearest and Pl.nearest(pts, st.pos) or pts[1]
  if not best then return nil end
  local label = best.label or (best.pt and best.pt.label)
  local map = best.pt and best.pt.m and C_Map.GetMapInfo(best.pt.m)
  local where = map and map.name and ("%s %.0f, %.0f"):format(map.name, best.pt.mx * 100, best.pt.my * 100)
  if label and where then return label .. ", " .. where end
  return label or where
end

UI.FinisherWhere = finisherWhere

-- One plain sentence: exactly what to do right now.
--   Click the Locked ball and chain to rescue Drull.   Kill Bristleback Geomancers (8 more).
--   Collect Raptor Heads from Sunscale Raptors (8 more).   Talk to Krusk to hand it in.
local function lowerFirst(t) return (t:gsub("^%u", string.lower)) end
local function plural(name, n)
  if n == 1 or name:find("s$") then return name end
  return name .. "s"
end

function UI.Instruction(cur, st)
  if cur.action then return cur.action end
  local label = cur.target and cur.target.label
  local pt = cur.target and cur.target.pt
  local kind = pt and pt.hk
  local W = "|cffffffff"
  if cur.kind == "pickup" then
    return label and ("Talk to %s%s|r to take the quest."):format(W, label) or "Pick up the quest."
  elseif cur.kind == "turnin" then
    return label and ("Talk to %s%s|r to hand it in."):format(W, label) or "Hand the quest in."
  elseif cur.kind ~= "do" or not cur.id then
    return nil
  end
  local entry = st.log[cur.id]
  if entry and entry.complete then
    local where = UI.FinisherWhere and UI.FinisherWhere(cur.id)
    return ("%sAll done!|r Hand it in%s."):format("|cff33ff66", where and (" to " .. W .. where .. "|r") or "")
  end
  local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(cur.id) or {}
  local pick
  local l = label and label:lower()
  for _, o in ipairs(objs) do
    if not o.finished then
      if l and (o.text or ""):lower():find(l, 1, true) then pick = o break end
      pick = pick or o
    end
  end
  if not pick then
    if label then return ("Go to %s%s|r."):format(W, label) end
    return nil
  end
  local have, need = pick.numFulfilled or 0, pick.numRequired or 0
  local name = (pick.text or ""):gsub("%s*:%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%d+%s*/%s*%d+%s*", ""):gsub("%s+slain$", "")
  local left = need - have
  local count = left > 1 and (" |cffffd100(%d more)|r"):format(left) or ""
  if pick.type == "monster" then
    return ("Kill %s%s|r%s."):format(W, plural(name, left), count)
  elseif pick.type == "item" then
    if label and label:lower() ~= name:lower() and kind == "n" then
      return ("Collect %s%s|r from %s%s|r%s."):format(W, plural(name, left), W, plural(label, 2), count)
    elseif label and kind == "o" and label:lower() ~= name:lower() then
      return ("Loot %s%s|r from the %s%s|r%s."):format(W, name, W, label, count)
    end
    return ("Collect %s%s|r%s."):format(W, plural(name, left), count)
  end
  -- something to do there (rescue, free, burn, use, explore): say where and what
  if label and kind == "o" then
    return ("Click the %s%s|r to %s%s|r%s."):format(W, label, W, lowerFirst(name), count)
  elseif label and kind == "n" and label:lower() ~= name:lower() then
    return ("Go to %s%s|r: %s%s|r%s."):format(W, label, W, lowerFirst(name), count)
  end
  return ("%s%s|r%s."):format(W, name, count)
end

-- One small line: where you are in the quest and what comes after.
--   Step 2/3 · part 1 of 6 · then hand in to Krusk, Hillsbrad Foothills 63, 21
function UI.QuestFooter(cur, st)
  local Pl = NS.Planner
  local id = cur.id
  local parts = {}
  local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
  local hasObj = (objs and #objs > 0) or Pl.HasObjectives(id)
  local done = st.log[id] and st.log[id].complete
  local total = hasObj and 3 or 2
  local at = cur.kind == "pickup" and 1 or (cur.kind == "do" and not done) and 2 or total
  parts[#parts + 1] = ("Step %d/%d"):format(at, total)
  local part, n, nextQ = Pl.ChainPos(id)
  if part then parts[#parts + 1] = ("part %d of %d"):format(part, n) end
  if cur.kind == "do" and not done then
    local where = finisherWhere(id)
    if where then parts[#parts + 1] = "then hand in to " .. where end
  elseif nextQ and (cur.kind == "turnin" or done) then
    local name = Pl.QuestName(nextQ)
    if name then parts[#parts + 1] = "next: " .. name end
  end
  return DIMC .. table.concat(parts, "  ·  ") .. "|r"
end

function UI.QuestStage(cur, st)
  local Pl = NS.Planner
  local id = cur.id
  local out = {}
  local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
  local hasObj = (objs and #objs > 0) or Pl.HasObjectives(id)
  local done = st.log[id] and st.log[id].complete
  local stages = hasObj and { "Pick up", "Do it", "Hand in" } or { "Pick up", "Hand in" }
  local at = cur.kind == "pickup" and 1 or (cur.kind == "do" and not done) and 2 or #stages
  for i, name in ipairs(stages) do
    stages[i] = (i == at and GOLDC .. name .. "|r") or (i < at and (GREENC .. name .. "|r")) or (DIMC .. name .. "|r")
  end
  out[#out + 1] = ("%sStep %d of %d:|r  %s"):format(DIMC, at, #stages, table.concat(stages, DIMC .. "  ›  |r"))
  local part, total, nextQ = Pl.ChainPos(id)
  if part then out[#out + 1] = ("%sPart %d of %d of the chain|r"):format(DIMC, part, total) end

  if cur.kind == "pickup" then
    local text = Pl.ObjectivesText(id)
    if text then out[#out + 1] = ("%sNext:|r %s"):format(GOLDC, clip(text, 140)) end
  elseif cur.kind == "do" and not done then
    -- the objective the arrow is heading for, else the first one not finished
    local pick
    local label = cur.target and cur.target.label and cur.target.label:lower()
    for _, o in ipairs(objs or {}) do
      if not o.finished then
        local text = o.text or ""
        if label and text:lower():find(label, 1, true) then pick = o break end
        pick = pick or o
      end
    end
    if pick then
      local have, need = pick.numFulfilled or 0, pick.numRequired or 0
      local name = (pick.text or ""):gsub("%s*:%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%d+%s*/%s*%d+%s*", "")
      local more = need > 1 and ("  %s%d more|r"):format(GOLDC, need - have) or ""
      local left = 0
      for _, o in ipairs(objs) do if not o.finished then left = left + 1 end end
      out[#out + 1] = ("%sNow:|r |cffffffff%s|r%s%s"):format(GOLDC, name, more,
        left > 1 and ("  %s(then %d more objective%s)|r"):format(DIMC, left - 1, left > 2 and "s" or "") or "")
    end
    local where = finisherWhere(id)
    if where then out[#out + 1] = ("%sThen:|r hand in to %s"):format(DIMC, where) end
  else
    if cur.kind == "do" and done then
      local where = finisherWhere(id)
      if where then out[#out + 1] = ("%sAll done: hand in to|r %s"):format(GREENC, where) end
    end
    if nextQ then
      local name = Pl.QuestName(nextQ)
      if name then out[#out + 1] = ("%sThen:|r the next part, %s%s|r"):format(DIMC, GOLDC, name) end
    end
  end
  return out
end

-- Yards east and yards south from the player to a target point, measured on the player's map.
function UI.Offset(target)
  local mapID = C_Map.GetBestMapForUnit("player")
  if not mapID or not target then return nil end
  local ppos = C_Map.GetPlayerMapPosition(mapID, "player")
  if not ppos then return nil end
  local px, py = ppos:GetXY()
  local _, tpos = C_Map.GetMapPosFromWorldPos(target.c, CreateVector2D(target.x, target.y), mapID)
  if not tpos then return nil end
  local tx, ty = tpos:GetXY()
  local w, h = C_Map.GetMapWorldSize(mapID)
  if not w or w == 0 or not h or h == 0 then return nil end
  return (tx - px) * w, (ty - py) * h
end

-- Direction from the player to the target, counter-clockwise from north, and distance.
local function bearing(target)
  local dx, dy = UI.Offset(target)
  if not dx then return nil end
  return math.atan2(-dx, -dy), math.sqrt(dx * dx + dy * dy)
end

function UI.UpdateArrow()
  local cur = NS.Core.current
  if not cur or not cur.target then return end
  local here = NS.Core.PlayerPoint()
  local d = here and NS.Planner.dist(here, cur.target.pt)
  local aim = NS.Paths and NS.Paths.Steer(cur.target.pt) or cur.target.pt
  local ok, angle, mapDist = pcall(bearing, aim)
  if aim ~= cur.target.pt then mapDist = nil end
  if not ok then angle = nil end
  d = d or mapDist
  local facing = GetPlayerFacing and GetPlayerFacing()
  if facing and NS.Open then facing = NS.Open(facing) end
  -- following RestedXP: aim and measure exactly as RestedXP's own arrow does (same spot,
  -- same map data), so the two arrows always agree
  if cur.rxpStep and NS.RXP and NS.RXP.ArrowVector then
    local okR, a2, d2 = pcall(NS.RXP.ArrowVector)
    if okR and a2 and d2 then angle, d = a2, d2 end
  end
  local okh, hint = false, nil
  if NS.Paths and NS.Paths.FloorHint then okh, hint = pcall(NS.Paths.FloorHint, cur.target.pt) end
  if not okh then hint = nil end
  local here2 = d and d < 15 and not hint
  -- colour: gold far away, green as you close in (the last 250 yd) and on arrival
  local near = d and math.max(0, math.min(1, 1 - (d - 15) / 235)) or 0
  local r, g, b = 1 - 0.7 * near, 0.82 + 0.18 * near, 0.2 + 0.2 * near
  UI.ArrowTurn(angle and facing and (angle - facing) or nil, r, g, b)
  if d then
    if here2 then
      arrow.dist:SetText("|cff4dff66Here|r")
      arrow.eta:SetText("")
    else
      arrow.dist:SetText(("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, fmtDist(d)) .. (hint and ("\n|cff66ccff" .. hint .. "|r") or ""))
      -- time to get there at the speed you're going (walking pace when standing still)
      local okS, spd = pcall(GetUnitSpeed or function() return 0 end, "player")
      spd = okS and NS.Open and NS.Open(spd) or (okS and spd) or 0
      if type(spd) ~= "number" or spd < 7 then spd = (IsMounted and NS.Open and NS.Open(IsMounted())) and 10.5 or 7 end
      local secs = d / spd
      arrow.eta:SetText(secs < 60 and ("about %d sec"):format(math.max(1, secs)) or ("about %d min %02d sec"):format(secs / 60, secs % 60))
    end
  else
    arrow.dist:SetText("Other continent")
    arrow.eta:SetText("")
  end
  arrow.what:SetText(UI.ArrowWhat(cur) or "")
end

-- What to do at the arrow's target: the step and its objective now ("Kill Thistlefur Avenger 3/12").
function UI.ArrowWhat(cur)
  if not cur then return nil end
  local kind = cur.kind
  local name = cur.name or (cur.target and cur.target.label) or ""
  local line
  if kind == "pickup" then line = "Accept |cffffd100" .. name .. "|r"
  elseif kind == "turnin" then line = "Hand in |cff66ff88" .. name .. "|r"
  elseif kind == "do" then
    line = "|cff66ccff" .. name .. "|r"
    local open = cur.open
    if not open and cur.id and NS.Core.state and NS.Core.state.log then
      local e = NS.Core.state.log[cur.id]
      open = e and e.open
    end
    if open and open[1] then line = line .. "\n" .. open[1] end
  else
    line = cur.action or cur.instruction or name
  end
  local who = cur.target and cur.target.label
  if who and who ~= name and (kind == "pickup" or kind == "turnin") then line = line .. "\n|cffbbbbbb" .. who .. "|r" end
  return line
end

-- Turn the 3D arrow to `a` (radians, counter-clockwise, 0 = straight ahead), tinted r, g, b.
local FRAMES, COLS, CELL, SHEET = 100, 10, 102, 1024
local STEP = 2 * math.pi / FRAMES
local function coords(i)
  local col = i % COLS
  local row = (i - col) / COLS
  return col * CELL / SHEET, (col + 1) * CELL / SHEET, row * CELL / SHEET, (row + 1) * CELL / SHEET
end
local shownA
function UI.ArrowTurn(a, r, g, b)
  if not arrow or not arrow.sheet then return end
  if not a then
    arrow.sheet:SetAlpha(0.35) arrow.sheet2:SetAlpha(0) arrow.spec:SetAlpha(0.2) arrow.spec2:SetAlpha(0)
    arrow.wantA = nil
    return
  end
  arrow.sheet:SetAlpha(1) arrow.spec:SetAlpha(1) arrow.sheet2:SetAlpha(1) arrow.spec2:SetAlpha(1)
  -- the heading to turn to; UI.ArrowAnimate turns the arrow there a little every frame
  arrow.wantA, arrow.r, arrow.g, arrow.b = a, r, g, b
  if not shownA then shownA = a end
  UI.ArrowDraw()
end

-- Every frame: ease the shown heading toward the wanted one (by time, so the turn is just as
-- smooth at 30 or 240 frames a second), then draw it.
function UI.ArrowAnimate(dt)
  if not arrow or not arrow.wantA or not shownA then return end
  local diff = (arrow.wantA - shownA + math.pi) % (2 * math.pi) - math.pi
  if math.abs(diff) < 0.001 then return end
  local k = 1 - math.exp(-(dt or 0.016) * 12)
  shownA = shownA + diff * k
  UI.ArrowDraw()
end

function UI.ArrowDraw()
  if not arrow or not shownA then return end
  local r, g, b = arrow.r or 1, arrow.g or 0.82, arrow.b or 0.2
  local u = (shownA % (2 * math.pi)) / STEP
  local f = math.floor(u + 0.5)
  local s = u - f
  local other = (s < 0 and f - 1 or f + 1) % FRAMES
  f = f % FRAMES
  local w = math.abs(s)
  local l, rr, t, bb = coords(f)
  arrow.sheet:SetTexCoord(l, rr, t, bb) arrow.spec:SetTexCoord(l, rr, t, bb)
  l, rr, t, bb = coords(other)
  arrow.sheet2:SetTexCoord(l, rr, t, bb) arrow.spec2:SetTexCoord(l, rr, t, bb)
  arrow.sheet:SetVertexColor(r, g, b, 1)
  arrow.sheet2:SetVertexColor(r, g, b, w)
  arrow.spec:SetVertexColor(1, 1, 1, 1 - w)
  arrow.spec2:SetVertexColor(1, 1, 1, w)
end

function UI.SetWaypoint(step)
  if not C_Map.SetUserWaypoint or not UiMapPoint then return end
  NS.Core.MarkOwnPin()
  if not SwiftLevelerDB.blizzardPin or not step or not step.target then
    -- Only remove a pin this addon placed, so pins you set yourself stay.
    if UI.ourPin then
      if C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false) end
      UI.ourPin = false
    end
    return
  end
  UI.ourPin = true
  local pt = step.target.pt
  if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(pt.m) then return end
  pcall(function()
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(pt.m, pt.mx, pt.my))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
      C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    end
  end)
end

if EllesmereUI and EllesmereUI.RegisterSkin then
  EllesmereUI.RegisterSkin("SwiftLeveler", function(S)
    NS.EUIS = S
    pcall(UI.EUIAll)
    pcall(UI.ApplyStyle)
    if S.OnLooksChanged then S.OnLooksChanged(function() pcall(UI.EUIAll) pcall(UI.ApplyStyle) end) end
  end)
end
