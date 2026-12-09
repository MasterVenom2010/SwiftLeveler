-- Swift Leveler: ways in. The setup (first time on a character), What's new (after an update),
-- the About page, a floating button, a button in the game menu (Esc), and a command box for
-- the gamepad.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local function St() return NS.Style end

---------------------------------------------------------------------------------------------
-- What's new
---------------------------------------------------------------------------------------------
local WN = {}
NS.WhatsNew = WN
WN.NOTES = {
  ["2.9.0"] = {
    { "logo", "Same steps as the best guide", "The leveling guide now picks your guide and step with a full guide engine: when a step is done, what comes next, skips and where the arrow points." },
    { "book", "Guide menu", "Click the guide name: previous or next step, skip a step, the guide for your level, or any guide by level band." },
    { "sliders", "Wisp distance", "Settings > Line: Close, Normal or Far." },
  },
  ["2.8.0"] = {
    { "window", "Card window", "One window: the step you're on with a progress ring, the next steps, and your quest log under them. When a step is done its card slides away." },
    { "sliders", "New Settings", "Pages in groups, a short line on every setting, sliders and colours, live previews, and a search that takes you to the setting." },
    { "reset", "Changed, Reset and Undo", "See only what you changed, put a page back, or undo your last change." },
    { "share", "Profiles you can share", "Use a profile for one character or a whole class, and share one as a line of text." },
    { "move", "Move frames", "Drag every Swift Leveler window at once, with a grid and snapping." },
    { "book", "Guides menu Home", "Continue where you were, guides suggested for your level, favourites and recent guides." },
    { "dots", "The ··· menu", "Pause, all steps, hand in finished quests, clean up your log, nearby services and Quick settings." },
    { "logo", "Leveling route", "Step-by-step guides for your race and class, 1-60, following your level by itself." },
    { "clock", "Time and pace", "Time to your next level and to 60, how you're doing against the plan, and a session timer that sends you to an inn." },
    { "check", "Never in the way", "No more error floods; /sl check looks over everything." },
    { "map", "Where the mobs are", "A glow on the world map on every spawn your quest needs, and warnings for elites." },
    { "users", "Groups and dungeons", "Your group on the card, follow your leader, boss order and when to leave a dungeon." },
  },
}

local win
function WN.Show(version, force)
  local S = St()
  version = version or (NS.Assist and NS.Assist.VERSION)
  local notes = WN.NOTES[version]
  if not notes then return false end
  if not force and SwiftLevelerDB.whatsNewSeen == version then return true end
  SwiftLevelerDB.whatsNewSeen = version
  if not win then
    win = S.Window("SwiftLevelerWhatsNew", 560, 480, "WHAT'S NEW", "")
    win.rows = {}
    win.got = S.Button(win, "Got it", 100, 28, "primary")
    win.got:SetPoint("BOTTOMRIGHT", -18, 16)
    win.got:SetScript("OnClick", function() win:Hide() end)
    win.guides = S.Button(win, "Open Guides", 120, 28, "ghost")
    win.guides:SetPoint("RIGHT", win.got, "LEFT", -8, 0)
    win.guides:SetScript("OnClick", function() win:Hide() NS.Hub.Toggle("home") end)
    win.foot = S.Font(win, 11, S.FAINT)
    win.foot:SetPoint("BOTTOMLEFT", 18, 24)
    win.foot:SetText("Full notes: CHANGELOG.md, or the CurseForge page.")
  end
  win.title:SetText("Swift Leveler " .. version)
  local y = -66
  for i, n in ipairs(notes) do
    local r = win.rows[i]
    if not r then
      r = CreateFrame("Frame", nil, win)
      r.icon = S.Icon(r, n[1], 16, S.GOLD)
      r.icon:SetPoint("TOPLEFT", 0, -2)
      r.head = S.Font(r, 13, { 1, 1, 1 })
      r.head:SetPoint("TOPLEFT", 28, 0)
      r.line = S.Font(r, 11, S.DIM)
      r.line:SetPoint("TOPLEFT", r.head, "BOTTOMLEFT", 0, -3)
      r.line:SetPoint("RIGHT", 0, 0)
      r.line:SetWordWrap(true)
      win.rows[i] = r
    end
    r:SetPoint("TOPLEFT", 18, y)
    r:SetPoint("RIGHT", win, "RIGHT", -18, 0)
    r.icon:SetTexture(S.IconPath(n[1]))
    r.head:SetText(n[2])
    r.line:SetText(n[3])
    local h = 18 + (r.line:GetStringHeight() or 14) + 10
    r:SetHeight(h)
    r:Show()
    y = y - h
  end
  win:SetHeight(-y + 60)
  win:Show()
  return true
end

---------------------------------------------------------------------------------------------
-- Setup: a few pages the first time Swift Leveler meets a character. Every choice is saved
-- the moment it's made; Skip keeps everything as it is.
---------------------------------------------------------------------------------------------
local SU = {}
NS.Setup = SU
local setup
local PAGES = 6

local function switchRow(parent, y, label, tip, key)
  local S = St()
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(44)
  r:SetPoint("TOPLEFT", 24, y) r:SetPoint("RIGHT", parent, "RIGHT", -24, 0)
  r.bg = S.Rounded(r, 9, S.CARD)
  local t = S.Font(r, 13, { 1, 1, 1 }) t:SetPoint("TOPLEFT", 14, -8) t:SetText(label)
  local d = S.Font(r, 11, S.FAINT) d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3) d:SetText(tip or "")
  r.sw = S.Switch(r, function() return SwiftLevelerDB[key] ~= false and SwiftLevelerDB[key] ~= nil end, function(v) SwiftLevelerDB[key] = v and true or false end)
  r.sw:SetPoint("RIGHT", -14, 0)
  r:SetScript("OnClick", function() r.sw:Toggle() end)
  return r
end

local function buildSetup()
  local S = St()
  setup = S.Window("SwiftLevelerSetupWizard", 620, 520, "SETUP", "")
  setup:SetFrameStrata("DIALOG")
  setup.pages = {}
  local function page(i, title, text)
    local p = CreateFrame("Frame", nil, setup)
    p:SetPoint("TOPLEFT", 0, -60) p:SetPoint("BOTTOMRIGHT", 0, 60)
    p.title, p.text = title, text
    local note = S.Font(p, 12, S.DIM)
    note:SetPoint("TOPLEFT", 24, -4) note:SetPoint("RIGHT", -24, 0)
    note:SetWordWrap(true)
    note:SetText(text or "")
    setup.pages[i] = p
    return p
  end
  -- 1. hello
  local p1 = page(1, "Welcome", "")
  local logo = S.Icon(p1, "logo", 56, S.GOLD)
  logo:SetPoint("TOP", 0, -10)
  local hello = S.Font(p1, 20, { 1, 1, 1 }, "CENTER")
  hello:SetPoint("TOP", logo, "BOTTOM", 0, -12)
  p1.hello = hello
  local line = S.Font(p1, 12, S.DIM, "CENTER")
  line:SetPoint("TOP", hello, "BOTTOM", 0, -8)
  line:SetWidth(520)
  line:SetText("Swift Leveler shows you the fastest way to level: which quest next, where to go, and a line on the ground to get there. A few choices, then you're off.")
  for i, c in ipairs({ { "window", "The card window", "What to do now, what's next, and your quest log." },
    { "fly", "The line", "A line on the ground to where you're going." },
    { "book", "Guides", "Leveling guides for your race, class quests, dungeons and more." } }) do
    local card = CreateFrame("Frame", nil, p1)
    card:SetSize(176, 120)
    card:SetPoint("TOPLEFT", 24 + (i - 1) * 190, -170)
    S.Rounded(card, 10, S.CARD)
    local ic = S.Icon(card, c[1], 22, S.GOLD) ic:SetPoint("TOPLEFT", 14, -14)
    local h = S.Font(card, 13, { 1, 1, 1 }) h:SetPoint("TOPLEFT", ic, "BOTTOMLEFT", 0, -10) h:SetText(c[2])
    local d = S.Font(card, 11, S.FAINT) d:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4) d:SetPoint("RIGHT", -12, 0) d:SetWordWrap(true) d:SetText(c[3])
  end
  -- 2. layout
  local p2 = page(2, "Your window", "Pick how the guide looks. You can change it any time in Settings > Card window.")
  p2.cards = S.Cards(p2, {
    { value = "cards", label = "Cards", note = "The step you're on as a big card, the next ones under it, and your quest log in the same window.", draw = function(art)
      for i = 0, 3 do local t = art:CreateTexture(nil, "ARTWORK") t:SetColorTexture(0.16, 0.18, 0.24, 1 - i * 0.2) t:SetPoint("TOPLEFT", 0, -(i == 0 and 0 or 34 + (i - 1) * 16)) t:SetPoint("TOPRIGHT", 0, -(i == 0 and 0 or 34 + (i - 1) * 16)) t:SetHeight(i == 0 and 30 or 12)
        local e = art:CreateTexture(nil, "OVERLAY") e:SetColorTexture(S.GOLD[1], S.GOLD[2], S.GOLD[3], 1) e:SetPoint("TOPLEFT", t, "TOPLEFT") e:SetSize(3, i == 0 and 30 or 12) end
    end },
    { value = "classic", label = "Classic", note = "The older window, with the quest tracker on the side.", draw = function(art)
      local t = art:CreateTexture(nil, "ARTWORK") t:SetColorTexture(0.1, 0.13, 0.18, 1) t:SetPoint("TOPLEFT") t:SetSize(110, 80)
      local b = art:CreateTexture(nil, "OVERLAY") b:SetColorTexture(0.2, 0.6, 0.9, 1) b:SetPoint("TOPLEFT") b:SetSize(110, 6)
      local r = art:CreateTexture(nil, "ARTWORK") r:SetColorTexture(1, 1, 1, 0.15) r:SetPoint("TOPRIGHT") r:SetSize(40, 80)
    end },
  }, function() return SwiftLevelerDB.layout or "cards" end,
  function(v) SwiftLevelerDB.layout = v if NS.Cards then NS.Cards.Apply() end end, 250, 150)
  p2.cards:SetPoint("TOP", 0, -50)
  -- 3. the way
  local p3 = page(3, "Showing the way", "A line on the ground, an arrow on screen, or both. Then the line's style.")
  p3.guide = S.Segmented(p3, { { "line", "Ground line" }, { "arrow", "Arrow" }, { "both", "Both" } },
    function() return SwiftLevelerDB.guide or "line" end,
    function(v) SwiftLevelerDB.guide = v SwiftLevelerDB.showArrow = v ~= "line" NS.UI.ApplyVisibility() end, 360)
  p3.guide:SetPoint("TOP", 0, -46)
  local styles = { { "arrows", "Arrows", "chevron-right" }, { "wisp", "Wisp", "sparkle" }, { "compass", "Compass", "compass" },
    { "nextturn", "Next turn", "fly" }, { "footprints", "Footprints", "paw" }, { "comet", "Comet", "star" } }
  local cards = {}
  for _, s in ipairs(styles) do
    cards[#cards + 1] = { value = s[1], label = s[2], draw = function(art)
      local ic = S.Icon(art, s[3], 28, S.GOLD) ic:SetPoint("CENTER", 0, 0)
    end }
  end
  p3.styles = S.Cards(p3, cards, function() return SwiftLevelerDB.lineStyle or "arrows" end, function(v) SwiftLevelerDB.lineStyle = v end, 88, 80)
  p3.styles:SetPoint("TOP", 0, -100)
  -- 4. questing
  local p4 = page(4, "Quests", "What Swift Leveler does for you when you talk to quest givers. Hold Shift while talking to stop it for that NPC.")
  p4.rows = {
    switchRow(p4, -40, "Accept quests", "Only the ones the guide picked for fast leveling.", "autoAccept"),
    switchRow(p4, -90, "Hand quests in", "As soon as you talk to the quest giver.", "autoTurnIn"),
    switchRow(p4, -140, "Pick the best reward", "An upgrade for your class, or the one that sells for most.", "autoReward"),
    switchRow(p4, -190, "Skip talk with one choice", "Picks the only option when an NPC has just one.", "skipGossip"),
    switchRow(p4, -240, "Instant quest text", "Quest text shows all at once.", "instantText"),
  }
  -- 5. route
  local p5 = page(5, "Your route", "How the guide plans your leveling.")
  p5.rows = {
    switchRow(p5, -40, "Follow the leveling route", "1-60 guides for your race and class, from the guide for your level.", "speedAuto"),
    switchRow(p5, -90, "Quest in hub loops", "Take every good quest at a hub, do them together, hand them in together.", "hubLoops"),
    switchRow(p5, -140, "Use flight paths", "When flying is faster than walking.", "useFlights"),
    switchRow(p5, -190, "Use your Hearthstone", "When it saves time.", "useHearth"),
  }
  -- 6. done
  local p6 = page(6, "You're set", "")
  local done = S.Icon(p6, "check", 48, S.GREEN)
  done:SetPoint("TOP", 0, -20)
  local dt = S.Font(p6, 13, S.DIM, "CENTER")
  dt:SetPoint("TOP", done, "BOTTOM", 0, -14)
  dt:SetWidth(500)
  dt:SetText("The guide is on. Follow the card and the line.\n\nThe ··· on the card window has Pause, All steps and Quick settings. Type /sl for commands, or right-click the minimap button for the menu.")

  -- footer
  setup.skip = S.Button(setup, "Skip setup", 110, 28, "link")
  setup.skip:SetPoint("BOTTOMLEFT", 14, 16)
  setup.skip:SetScript("OnClick", function() SwiftLevelerDB.setupDone = true setup:Hide() end)
  setup.next = S.Button(setup, "Next", 100, 28, "primary")
  setup.next:SetPoint("BOTTOMRIGHT", -18, 16)
  setup.back = S.Button(setup, "Back", 90, 28, "ghost")
  setup.back:SetPoint("RIGHT", setup.next, "LEFT", -8, 0)
  setup.step = S.Font(setup, 11, S.FAINT, "CENTER")
  setup.step:SetPoint("BOTTOM", 0, 34)
  setup.dots = {}
  for i = 1, PAGES do
    local d = setup:CreateTexture(nil, "OVERLAY")
    d:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\round")
    d:SetSize(7, 7)
    d:SetPoint("BOTTOM", (i - (PAGES + 1) / 2) * 14, 20)
    setup.dots[i] = d
  end
  setup.next:SetScript("OnClick", function()
    if setup.i >= PAGES then
      SwiftLevelerDB.setupDone = true setup:Hide()
      if NS.Core then NS.Core.Replan(true) end
      if NS.Tour and not SwiftLevelerDB.tourDone then C_Timer.After(0.5, NS.Tour.Start) end
      return
    end
    SU.Go(setup.i + 1)
  end)
  setup.back:SetScript("OnClick", function() SU.Go(math.max(1, setup.i - 1)) end)
end

function SU.Go(i)
  local S = St()
  setup.i = i
  for k, p in ipairs(setup.pages) do p:SetShown(k == i) end
  local p = setup.pages[i]
  setup.title:SetText(p.title)
  if i == 1 and rawget(p, "hello") then p.hello:SetText(("Hello, %s"):format(UnitName("player") or "")) end
  local cards, guide, rows = rawget(p, "cards"), rawget(p, "guide"), rawget(p, "rows")
  if cards then cards:Sync() end
  if guide then guide:Sync() p.styles:Sync() end
  for _, r in ipairs(rows or {}) do r.sw:Sync(true) end
  setup.step:SetText(("Step %d of %d"):format(i, PAGES))
  for k, d in ipairs(setup.dots) do
    local c = k == i and S.GOLD or { 1, 1, 1 }
    d:SetVertexColor(c[1], c[2], c[3], k == i and 1 or 0.25)
  end
  setup.back:SetShown(i > 1)
  setup.next:SetLabel(i == PAGES and "Start" or "Next")
end

function SU.Show()
  if not setup then buildSetup() end
  SU.Go(1)
  setup:Show()
end

---------------------------------------------------------------------------------------------
-- About (a page in Settings)
---------------------------------------------------------------------------------------------
local function aboutPage(parent)
  local S = St()
  local f = CreateFrame("Frame", nil, parent)
  local logo = S.Icon(f, "logo", 40, S.GOLD)
  logo:SetPoint("TOPLEFT", 4, -4)
  local name = S.Font(f, 18, { 1, 1, 1 })
  name:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -2)
  name:SetText("Swift Leveler")
  local ver = S.Font(f, 11, S.DIM)
  ver:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
  ver:SetText(("Version %s  ·  free and open source (GPL-3.0-only)  ·  by MasterVenom2010"):format(NS.Assist and NS.Assist.VERSION or "?"))
  local credits = S.Font(f, 11, S.FAINT)
  credits:SetPoint("TOPLEFT", 4, -64)
  credits:SetWordWrap(true)
  credits:SetText("Quest data from Questie (GPL-3.0). Leveling route and walking maps: see CREDITS.md. Thanks to everyone who sends a report with the ! button.")
  local buttons = {
    { "What's new", "sparkle", function() WN.Show(nil, true) end },
    { "Run setup again", "play", function() if NS.Settings then NS.Settings.Toggle() end SU.Show() end },
    { "Report a problem", "bug", function() if NS.Tools then NS.Tools.ShowReport() end end },
    { "Commands", "terminal", function() NS.CommandBox.Show() end },
    { "Take the tour", "compass", function() if NS.Settings then NS.Settings.Toggle() end NS.Tour.Start() end },
    { "Check my setup", "check", function() if NS.Health then NS.Health.Check(true) end end },
  }
  f.btns = {}
  for i, b in ipairs(buttons) do
    local x = S.Button(f, b[1], 150, 30, "ghost")
    local ic = S.Icon(x, b[2], 13, S.GOLD) ic:SetPoint("LEFT", 12, 0)
    x.text:ClearAllPoints() x.text:SetPoint("LEFT", 32, 0)
    x:SetScript("OnClick", b[3])
    f.btns[i] = x
  end
  function f:Layout(width)
    credits:SetWidth(width - 8)
    local y = 64 + (credits:GetStringHeight() or 14) + 16
    local per = math.max(1, math.floor((width + 8) / 158))
    for i, x in ipairs(self.btns) do
      x:ClearAllPoints()
      x:SetPoint("TOPLEFT", ((i - 1) % per) * 158, -(y + math.floor((i - 1) / per) * 38))
    end
    y = y + math.ceil(#self.btns / per) * 38
    self:SetHeight(y)
    return y
  end
  return f
end

---------------------------------------------------------------------------------------------
-- Floating button (off by default): click shows or hides the guide, right-click the menu.
---------------------------------------------------------------------------------------------
local LA = {}
NS.Launcher = LA
local launcher
function LA.Apply()
  if SwiftLevelerDB.launcher ~= true then if launcher then launcher:Hide() end return end
  if not launcher then
    local S = St()
    launcher = CreateFrame("Button", "SwiftLevelerLauncher", UIParent)
    launcher:SetSize(36, 36)
    launcher:SetFrameStrata("MEDIUM")
    launcher:SetMovable(true)
    launcher:SetClampedToScreen(true)
    launcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    launcher:RegisterForDrag("LeftButton")
    S.Rounded(launcher, 18, { 0.05, 0.06, 0.09, 0.9 })
    launcher.icon = S.Icon(launcher, "logo", 20, S.GOLD)
    launcher.icon:SetPoint("CENTER")
    launcher:SetScript("OnDragStart", function(self) if not SwiftLevelerDB.locked or IsShiftKeyDown() then self:StartMoving() end end)
    launcher:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
      local p, _, rp, x, y = self:GetPoint()
      SwiftLevelerDB.launcherPos = { p, rp, x, y }
    end)
    launcher:SetScript("OnClick", function(self, button)
      if button == "RightButton" then NS.Menus.Main(self) return end
      SwiftLevelerCharDB.hidden = not SwiftLevelerCharDB.hidden
      NS.UI.ApplyVisibility()
      LA.Paint()
    end)
    launcher:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText("Swift Leveler", 1, 1, 1)
      GameTooltip:AddLine("Click: show or hide the guide", 0.8, 0.8, 0.8)
      GameTooltip:AddLine("Right-click: menu  ·  Drag: move", 0.8, 0.8, 0.8)
      GameTooltip:Show()
    end)
    launcher:SetScript("OnLeave", function() GameTooltip_Hide() end)
    local pos = SwiftLevelerDB.launcherPos
    if pos then launcher:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else launcher:SetPoint("RIGHT", UIParent, "RIGHT", -40, 120) end
  end
  LA.Paint()
  launcher:Show()
end
function LA.Paint()
  if not launcher then return end
  local hidden = SwiftLevelerCharDB.hidden
  local c = hidden and { 0.5, 0.5, 0.5 } or St().GOLD
  launcher.icon:SetVertexColor(c[1], c[2], c[3], hidden and 0.6 or 1)
end
function LA.Frame() return launcher end

---------------------------------------------------------------------------------------------
-- A button in the game menu (Esc), under the menu.
---------------------------------------------------------------------------------------------
local menuBtn
local function gameMenuButton()
  if not GameMenuFrame or menuBtn then return end
  local S = St()
  menuBtn = S.Button(GameMenuFrame, "Swift Leveler", 160, 28, "ghost")
  local ic = S.Icon(menuBtn, "logo", 14, S.GOLD)
  ic:SetPoint("LEFT", 12, 0)
  menuBtn.text:ClearAllPoints()
  menuBtn.text:SetPoint("LEFT", 32, 0)
  menuBtn:SetPoint("TOP", GameMenuFrame, "BOTTOM", 0, -8)
  menuBtn:SetScript("OnClick", function()
    if HideUIPanel then HideUIPanel(GameMenuFrame) else GameMenuFrame:Hide() end
    NS.Hub.Toggle("home")
  end)
  GameMenuFrame:HookScript("OnShow", function() menuBtn:SetShown(SwiftLevelerDB.gameMenuButton ~= false) end)
end

---------------------------------------------------------------------------------------------
-- Command box: type a /sl command without chat (for the gamepad).
---------------------------------------------------------------------------------------------
local CB = {}
NS.CommandBox = CB
local box
local COMMANDS = { "check", "tour", "session", "skip", "best", "guides", "settings", "pause", "lookup", "dungeons", "rares", "talents", "professions",
  "stats", "tracker", "cleanup", "unskip", "report", "why", "calibrate", "linecheck", "lock", "unlock", "scale", "welcome",
  "route", "zones", "gear", "travel", "alts", "shopping", "import", "play" }
function CB.Show(text)
  local S = St()
  if not box then
    box = S.Window("SwiftLevelerCommand", 420, 220, "SWIFT LEVELER", "Command")
    box.edit = S.Search(box, "SwiftLevelerCommandEdit", 300, "skip, guides, settings, pause...")
    box.edit.holder:SetPoint("TOPLEFT", 18, -66)
    box.run = S.Button(box, "Run", 74, 26, "primary")
    box.run:SetPoint("LEFT", box.edit.holder, "RIGHT", 8, 0)
    box.hint = S.Font(box, 11, S.FAINT)
    box.hint:SetPoint("TOPLEFT", 18, -102)
    box.hint:SetPoint("RIGHT", -18, 0)
    box.hint:SetWordWrap(true)
    local function run()
      local t = (box.edit:GetText() or ""):gsub("^%s*/?sl%s*", ""):gsub("^%s*/?swiftleveler%s*", ""):gsub("^%s+", "")
      local word = t:match("^(%S+)") or ""
      if word ~= "" then
        local known = false
        for _, c in ipairs(COMMANDS) do if c == word:lower() then known = true end end
        if not known then
          local near = {}
          for _, c in ipairs(COMMANDS) do if c:find("^" .. word:lower()) then near[#near + 1] = c end end
          box.hint:SetText(#near > 0 and ("Did you mean: " .. table.concat(near, ", ")) or "No command starts like that. Try: " .. table.concat(COMMANDS, ", ", 1, 10))
          return
        end
      end
      box:Hide()
      SlashCmdList.SWIFTLEVELER(t)
    end
    box.edit:SetScript("OnEnterPressed", run)
    box.edit:SetScript("OnTextChanged", function(self)
      self.SyncHint()
      local w = (self:GetText() or ""):lower():match("^%s*/?s?l?%s*(%S*)") or ""
      local near = {}
      for _, c in ipairs(COMMANDS) do if w == "" or c:find("^" .. w) then near[#near + 1] = c end end
      box.hint:SetText("Commands: " .. table.concat(near, ", ", 1, math.min(#near, 16)))
    end)
    box.run:SetScript("OnClick", run)
  end
  box.edit:SetText(text or "")
  box:Show()
  box.edit:SetFocus()
end

---------------------------------------------------------------------------------------------
-- The first time on a character (or /sl welcome): the setup instead of the old welcome.
if NS.Assist then NS.Assist.ShowWelcome = function() SU.Show() end end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if NS.Settings then
    NS.Settings.CustomPages = NS.Settings.CustomPages or {}
    NS.Settings.CustomPages.about = aboutPage
  end
  LA.Apply()
  pcall(gameMenuButton)
end)
