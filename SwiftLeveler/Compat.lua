-- Swift Leveler: setup check.
-- At login it switches on what Swift Leveler needs to work fully (QuestieDB, the walking-route
-- folders, enemy name plates for the quest-mob markers) and warns about other addons that get
-- in the way (another leveling guide, a second quest auto-accepter, the old Wayfinder copy),
-- each with a one-click fix. /sl check shows it again.

local ADDON, NS = ...

-- Reload the interface: C_UI.Reload where the client has it, else the old ReloadUI.
function NS.Reload()
  -- the game won't reload from an addon during combat
  if InCombatLockdown and InCombatLockdown() then
    print("|cff33ccffSwift Leveler:|r Can't reload during combat. Try again once the fight is over.")
    return
  end
  if C_UI and C_UI.Reload then return C_UI.Reload() end
  if ReloadUI then return ReloadUI() end
end
-- Our windows have secure buttons (quest item, hearthstone) anchored to them, which makes
-- the game lock their size during combat. Resize safely: during combat, keep the newest size
-- and apply it when the fight ends. Showing or hiding them is locked the same way.
local pendingSize, pendingShown = {}, {}
local sizeFrame = CreateFrame("Frame")
sizeFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
sizeFrame:SetScript("OnEvent", function()
  for f, h in pairs(pendingSize) do pcall(f.SetHeight, f, h) end
  wipe(pendingSize)
  for f, show in pairs(pendingShown) do pcall(f.SetShown, f, show) end
  wipe(pendingShown)
end)
function NS.SetShownSafe(f, show)
  show = show and true or false
  if InCombatLockdown and InCombatLockdown() and f.IsProtected and f:IsProtected() then
    if f:IsShown() == show then pendingShown[f] = nil else pendingShown[f] = show end
    return
  end
  pendingShown[f] = nil
  f:SetShown(show)
end
function NS.SetHeightSafe(f, h)
  if InCombatLockdown and InCombatLockdown() and f.IsProtected and f:IsProtected() then
    pendingSize[f] = h
    return
  end
  pendingSize[f] = nil
  f:SetHeight(h)
end

local C = {}
NS.Compat = C

local function msg(text) print("|cff33ccffSwift Leveler:|r " .. text) end
local me = UnitName and UnitName("player")

-- AddOn API (C_AddOns on new clients, the old globals elsewhere).
local A = C_AddOns or {}
local function loaded(name)
  local f = A.IsAddOnLoaded or IsAddOnLoaded
  return f and f(name) and true or false
end
local function info(name)
  local f = A.GetAddOnInfo or GetAddOnInfo
  if not f then return nil end
  local ok, n, title, notes, loadable, reason = pcall(f, name)
  if not ok or not n then return nil end
  return { title = title, loadable = loadable, reason = reason }
end
local function exists(name)
  if A.DoesAddOnExist then
    local ok, e = pcall(A.DoesAddOnExist, name)
    if ok then return e end
  end
  local i = info(name)
  return i ~= nil and i.reason ~= "MISSING"
end
local function enabled(name)
  local f = A.GetAddOnEnableState or GetAddOnEnableState
  if not f then local i = info(name) return i and i.reason ~= "DISABLED" end
  -- the argument order differs between clients; try both
  local ok, v = pcall(f, name, me)
  if not ok or type(v) ~= "number" then ok, v = pcall(f, me, name) end
  if ok and type(v) == "number" then return v > 0 end
  local i = info(name)
  return i and i.reason ~= "DISABLED"
end
local function setEnabled(name, on)
  local f = on and (A.EnableAddOn or EnableAddOn) or (A.DisableAddOn or DisableAddOn)
  if f then pcall(f, name, me) end
end
local function loadNow(name)
  local f = A.LoadAddOn or LoadAddOn
  if f then return pcall(f, name) end
end

local function cvar(name)
  local ok, v = pcall(function() return (C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(name)) or (GetCVar and GetCVar(name)) end)
  return ok and v or nil
end
local function setCVar(name, value)
  if InCombatLockdown and InCombatLockdown() then return false end
  return pcall(function()
    if C_CVar and C_CVar.SetCVar then C_CVar.SetCVar(name, value) else SetCVar(name, value) end
  end)
end

local needReload = false

---------------------------------------------------------------------------------------------
-- 1. Switch on what Swift Leveler needs. Returns lines saying what was done.
---------------------------------------------------------------------------------------------
function C.AutoEnable()
  local db, done = SwiftLevelerDB, {}
  -- Quest data.
  if not loaded("QuestieDB") and exists("QuestieDB") and not enabled("QuestieDB") then
    setEnabled("QuestieDB", true)
    needReload = true
    done[#done + 1] = "QuestieDB was turned off in your AddOns list; turned it on (needs a reload)."
  end
  -- Walking routes: load-on-demand, so they can be switched on and loaded right away.
  for _, name in ipairs({ "SwiftLeveler_Nav", "SwiftLeveler_Nav_EK", "SwiftLeveler_Nav_Kalimdor" }) do
    if exists(name) and not enabled(name) then
      setEnabled(name, true)
      if name == "SwiftLeveler_Nav" and not loaded(name) then
        local ok = loadNow(name)
        if not ok then needReload = true end
      end
      done[#done + 1] = name .. " (walking routes) was turned off; turned it on."
    end
  end
  -- Quest-mob markers sit on enemy name plates.
  if db.markers and cvar("nameplateShowEnemies") == "0" then
    if setCVar("nameplateShowEnemies", "1") then
      done[#done + 1] = "Enemy name plates were hidden; showing them so quest mobs get their markers (V key toggles them)."
    end
  end
  -- Settings that make the guide invisible by accident.
  if db.guide ~= "line" and db.guide ~= "arrow" and db.guide ~= "both" then
    db.guide = "line"
    done[#done + 1] = "Guide style was unset; using the ground line."
  end
  if db.guide == "arrow" and db.showArrow == false then
    db.showArrow = true
    done[#done + 1] = "The guide was set to the arrow with the arrow hidden; showing the arrow."
  end
  if db.scale and (db.scale < 0.5 or db.scale > 2) then
    db.scale = 1
    done[#done + 1] = "Window size was out of range; set back to normal."
  end
  return done
end

---------------------------------------------------------------------------------------------
-- 2. Other addons that get in the way.
-- Each check returns nil, or { id, text, fixes = { { label, fn, reload } } }.
---------------------------------------------------------------------------------------------
local CHECKS = {}

-- Another leveling guide: both accept and turn in quests and both draw a way to go.
CHECKS[#CHECKS + 1] = function()
  if not loaded("Polestar") then return nil end
  return { id = "polestar",
    text = "|cffffd100Polestar|r is also running. Two leveling guides both accept and hand in quests, pick rewards and draw a way to go, so they fight over every quest giver and you see two lines.",
    fixes = {
      { "Turn off Polestar", function() setEnabled("Polestar", false) end, true },
      { "Keep both", nil },
    } }
end

-- The old copy of Swift Leveler.
CHECKS[#CHECKS + 1] = function()
  if not exists("WayfinderForever") or not enabled("WayfinderForever") then return nil end
  return { id = "wayfinder",
    text = "|cffffd100Wayfinder Forever|r is the old name of Swift Leveler and is still turned on. It does nothing now; you can delete its folder.",
    fixes = { { "Turn it off", function() setEnabled("WayfinderForever", false) end, true } } }
end

-- Questie says itself it doesn't support this game client.
CHECKS[#CHECKS + 1] = function()
  if not loaded("Questie") then return nil end
  return { id = "questie",
    text = "|cffffd100Questie|r is turned on, but it doesn't support this game client and can throw errors. Swift Leveler only needs |cffffd100QuestieDB|r, not Questie.",
    fixes = {
      { "Turn off Questie", function() setEnabled("Questie", false) end, true },
      { "Keep it", nil },
    } }
end

-- A second quest auto-accepter: both answer the same quest window, which skips quests or
-- picks rewards twice.
CHECKS[#CHECKS + 1] = function()
  local db = SwiftLevelerDB
  if not (db.autoAccept or db.autoTurnIn) then return nil end
  if not loaded("Leatrix_Plus") or type(LeaPlusDB) ~= "table" or LeaPlusDB.AutomateQuests ~= "On" then return nil end
  return { id = "leatrixquests",
    text = "|cffffd100Leatrix Plus|r also accepts and hands in quests by itself (Automation > Automate quests). With both on, they answer the same quest window.",
    fixes = {
      { "Use Leatrix's", function()
          db.autoAccept, db.autoTurnIn = false, false
          msg("Swift Leveler's auto accept and turn-in are off; Leatrix Plus does it.")
        end },
      { "Use Swift Leveler's", function()
          msg("Open Leatrix Plus (/ltp), Automation, and untick \"Automate quests\". Swift Leveler keeps doing it.")
        end },
    } }
end

-- Shortest Path Forever: fine, but say who draws the way.
CHECKS[#CHECKS + 1] = function()
  if not (NS.Paths and NS.Paths.SPFInstalled and NS.Paths.SPFInstalled()) then return nil end
  if SwiftLevelerDB.useSPF then return nil end
  return { id = "spf",
    text = "|cffffd100Shortest Path Forever|r is installed. Swift Leveler draws its own ground line; turn on \"Walking route by Shortest Path Forever\" in settings if you'd rather it draw the way.",
    fixes = { { "OK", nil } } }
end

function C.Problems(includeIgnored)
  local out, ign = {}, SwiftLevelerDB.compatIgnored or {}
  for _, check in ipairs(CHECKS) do
    local ok, p = pcall(check)
    if ok and p and (includeIgnored or not ign[p.id]) then out[#out + 1] = p end
  end
  return out
end

---------------------------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------------------------
local win
local function close() if win then win:Hide() end end

local function show(done, problems)
  if not win then
    win = CreateFrame("Frame", "SwiftLevelerCheck", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetPoint("CENTER", 0, 80)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    NS.UI.setBackdrop(win, { 0.035, 0.045, 0.065, 0.97 }, { 0.2, 0.6, 0.9, 1 })
    win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    win.title:SetPoint("TOPLEFT", 14, -12)
    win.title:SetText("|cffffffffSwift|r |cff33ccffLeveler|r  setup check")
    local x = CreateFrame("Button", nil, win)
    x:SetSize(18, 18)
    x:SetPoint("TOPRIGHT", -8, -10)
    local xt = x:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    xt:SetPoint("CENTER")
    xt:SetText("|cff8899aax|r")
    x:SetScript("OnClick", close)
    win.rows = {}
    win.reload = NS.UI.FlatButton(win, "Reload now", 110, { 0.4, 1, 0.5 })
    win.reload:SetScript("OnClick", function() NS.Reload() end)
    win.done = NS.UI.FlatButton(win, "Done", 80)
    win.done:SetScript("OnClick", close)
  end
  for _, r in ipairs(win.rows) do r:Hide() end
  local W = 460
  win:SetWidth(W)
  local y = -40
  local i = 0
  local function row()
    i = i + 1
    local r = win.rows[i]
    if not r then
      r = CreateFrame("Frame", nil, win)
      r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      r.text:SetPoint("TOPLEFT")
      r.text:SetWidth(W - 28)
      r.text:SetJustifyH("LEFT")
      r.buttons = {}
      win.rows[i] = r
    end
    for _, b in ipairs(r.buttons) do b:Hide() end
    r:Show()
    return r
  end
  if #done > 0 then
    local r = row()
    r.text:SetText("|cff66ff88Switched on for you:|r\n- " .. table.concat(done, "\n- "))
    r:SetPoint("TOPLEFT", 14, y)
    r:SetSize(W - 28, r.text:GetStringHeight() + 4)
    y = y - r.text:GetStringHeight() - 12
  end
  for _, p in ipairs(problems) do
    local r = row()
    r.text:SetText(p.text)
    r:SetPoint("TOPLEFT", 14, y)
    local th = r.text:GetStringHeight() or 12
    local bx = 0
    for k, fx in ipairs(p.fixes) do
      local b = r.buttons[k]
      if not b then b = NS.UI.FlatButton(r, "", 140) r.buttons[k] = b end
      b.text:SetText(fx[1])
      b:SetWidth(math.max(80, (b.text:GetStringWidth() or 60) + 20))
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", r, "TOPLEFT", bx, -th - 6)
      bx = bx + b:GetWidth() + 6
      b:SetScript("OnClick", function()
        if fx[2] then pcall(fx[2]) end
        if fx[3] then needReload = true end
        SwiftLevelerDB.compatIgnored = SwiftLevelerDB.compatIgnored or {}
        SwiftLevelerDB.compatIgnored[p.id] = true
        for _, other in ipairs(r.buttons) do other:SetAlpha(other == b and 1 or 0.35) end
        win.reload:SetShown(needReload)
      end)
      b:SetAlpha(1)
      b:Show()
    end
    r:SetSize(W - 28, th + 32)
    y = y - th - 40
  end
  win.reload:ClearAllPoints()
  win.reload:SetPoint("BOTTOMLEFT", 14, 12)
  win.reload:SetShown(needReload)
  win.done:ClearAllPoints()
  win.done:SetPoint("BOTTOMRIGHT", -14, 12)
  win:SetHeight(-y + 44)
  if NS.FitToScreen then win.swiftCentered = false NS.FitToScreen(win) end
  win:Show()
end

-- At login (quietly when everything is fine) and from /sl check (always shows).
function C.Run(fromCommand)
  local done = C.AutoEnable()
  local problems = C.Problems(fromCommand)
  if #done == 0 and #problems == 0 then
    if fromCommand then msg("Setup check: everything Swift Leveler needs is on, and no other addon is in the way.") end
    return
  end
  show(done, problems)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  me = UnitName and UnitName("player") or me
  if C_Timer and C_Timer.After then C_Timer.After(6, function() pcall(C.Run, false) end) end
end)
