-- Swift Leveler: settings window and minimap button.

local ADDON, NS = ...
local GetItemCount, GetItemInfo, GetItemIcon, GetItemSpell = NS.API.GetItemCount, NS.API.GetItemInfo, NS.API.GetItemIcon, NS.API.GetItemSpell
local S = {}
NS.Settings = S

local panel

local function replanUI() NS.Core.Replan(true) NS.UI.Update() end

local OPTIONS = {
  { head = "Quests" },
  { key = "autoAccept", text = "Auto accept worthy quests", tip = "Hold Shift when talking to stop it." },
  { key = "autoTurnIn", text = "Auto turn in quests" },
  { key = "autoReward", text = "Auto pick the best reward", tip = "Takes an upgrade for your class, or the one that sells for the most." },
  { key = "worthyOnly", text = "Only worthy, high-XP quests", replan = true },
  { key = "skipElite", text = "Skip quests with elite enemies", replan = true },
  { key = "avoidDanger", text = "Avoid much higher-level areas", replan = true },
  { key = "instantText", text = "Instant quest text", after = function() end },
  { key = "fastLoot", text = "Faster auto loot", tip = "Takes everything at once when auto loot is on." },
  { key = "talentAdvice", text = "Talent advice", tip = "Suggests a leveling talent for each point and makes it glow in the talent window.", replan = true },
  { key = "skipGossip", text = "Skip talk with only one choice", tip = "Picks the only option when an NPC has just one. Hold Shift to stop it." },
  { key = "craftHelper", text = "Crafting helper", tip = "Picks the recipe most likely to raise your skill when you open a profession." },
  { head = "Route" },
  { key = "useFlights", text = "Use flight paths", tip = "Flight paths you've opened at a flight master.", replan = true },
  { key = "useBoats", text = "Use boats, zeppelins and the tram", replan = true },
  { key = "useHearth", text = "Use your Hearthstone", replan = true },
  { key = "useTeleports", text = "Use class teleports", tip = "Mage and druid teleports, when ready.", replan = true },
  { key = "suggestZones", text = "Suggest the next zone", replan = true },
  { key = "trainReminder", text = "Remind me to train new spells", replan = true },
  { key = "repairReminder", text = "Remind me to repair", replan = true },
  { key = "deathHelper", text = "Guide me back to my body" },
  { key = "tomtom", text = "Also place a TomTom waypoint", tip = "Only if you have TomTom." },
  { key = "learnPaths", text = "Learn the paths I walk", tip = "Remembers where you walk and where you cross into other zones." },
  { key = "usePaths", text = "Follow learned paths", tip = "The line bends along paths you've walked instead of going straight over mountains." },
  { key = "usePolestarNav", text = "Real walking routes", tip = "Finds routes over the real ground: town gates, caves, bridges and lifts. Built in (walking maps from Polestar and Leffe, GPL-3.0); uses Polestar's copy instead when Polestar is installed." },
  { key = "avoidEnemyTowns", text = "Walk around enemy towns", tip = "Walking routes go around the other faction's towns and camps, unless your stop is inside one." },
  { key = "getFlightPaths", text = "Pick up flight paths I don't have", tip = "When a flight master of your faction is close and you don't have its flight path yet, the guide sends you to it." },
  { key = "transitAlerts", text = "Warn before boats and zeppelins leave", tip = "Once their times are learned: a warning 30 seconds before it leaves while you wait at the dock." },
  { key = "lineEta", text = "Show walking time on the line", tip = "Yards along the real route and about how long it takes at your speed." },
  { key = "hubLoops", text = "Quest in hub loops (like speed-levelling guides)", tip = "Take every good quest at a hub, do them in one planned loop, hand them in together, then go to the next hub. Off: always the single best next quest.", after = function() if NS.Core then NS.Core.Replan(true) end end },
  { key = "exactLine", text = "Exact ground line (reads the camera from the game's waypoint marker)", tip = "Places a hidden waypoint on the route ahead and reads where the game draws it, so the line follows the camera even when you swing it around. Uses the map waypoint slot while on.", after = function() if NS.GroundLine and NS.GroundLine.StopExact and SwiftLevelerDB.exactLine == false then NS.GroundLine.StopExact() end end },
  { key = "markTracker", text = "Mark the quest I'm on in the Questie Tracker", tip = "A gold band and bar behind the current quest in Questie's quest tracker." },
  { key = "objectiveFlash", text = "Say what to do when I reach a quest area", tip = "A big line in the middle of the screen: what to kill, loot or use there and how many are left." },
  { key = "acceptOnGuide", text = "Auto accept only quests on the guide", tip = "Auto accept takes only the quests the guide picked for the fastest leveling. Others you can still accept yourself. Off: every quest that isn't gray." },
  { key = "suggestDrop", text = "Suggest dropping low-value quests", tip = "At login and when you level up, lists quests in your log that are gray or worth little XP now and lead nowhere, so you can drop them in one click." },
  { key = "autoDrop", text = "Drop low-value quests by myself", tip = "Drops those quests without asking (never finished quests, class quests, or quests you chose to keep)." },
  { key = "hideLineInArea", text = "Hide the line at quest objectives", tip = "Once you reach the area where a quest's mobs or items are, the ground line goes away and the marked targets show what to do. It comes back when you leave the area." },
  { key = "useSPF", text = "Walking route by Shortest Path Forever", tip = "Only if you have Shortest Path Forever. Swift Leveler picks where to go; Shortest Path Forever shows the way, and Swift Leveler's ground line and arrow step aside." },
  { head = "Vendors and items" },
  { key = "sellJunk", text = "Sell gray items at vendors", tip = "Hold Shift when opening a vendor to skip it." },
  { key = "autoRepair", text = "Repair at vendors automatically" },
  { key = "guildRepair", text = "Repair from the guild bank first", default = false },
  { key = "tooltips", text = "Quest lines on tooltips" },
  { key = "restock", text = "Restock food, drink and ammo", tip = "At a vendor, a button to buy the best food and drink for your level (and ammo for hunters). Out in the world, a note when you're low near an inn." },
  { key = "xpBarMark", text = "Show finished quests' XP on the XP bar", tip = "A green band on the XP bar for the XP waiting in your finished quests." },
  { key = "disenchantButton", text = "Disenchant button (Enchanting)", tip = "With your bags open, a button that disenchants the next green or blue that isn't an upgrade." },
  { key = "partyPanel", text = "Party panel", tip = "Party members using Swift Leveler: level, what they're doing and quests you share." },
  { key = "markQuestMobs", text = "Skull on quest mobs I target", tip = "Puts a skull on your target or mouseover when a quest in your log needs it. Only when you lead the group or play solo.", default = false },
  { key = "bagGlow", text = "Glow quest items in my bags", tip = "Items a quest needs, items that start a quest, and the item the current step uses. Works in the game's bags, Baganator and its look-alikes." },
  { key = "tracker", text = "Swift quest tracker", tip = "Your quests in the order the guide will do them, with what's left and how far. Click one to be guided to it. /sl tracker", after = function() if NS.Plus then NS.Plus.UpdateTracker() end end },
  { key = "recordJourney", text = "Record my leveling for guides", tip = "Keeps the order you pick up, finish and hand in quests, so you can save it as a guide and share it. Stays on your computer until you share it." },
  { key = "zoneArt", text = "Zone art on the zone banner", tip = "The zone's own map painting behind its name." },
  { key = "zoneBanner", text = "Zone banner when entering a zone", tip = "The zone's name, level range, quests for you there and what the zone route says." },
  { key = "autoRoute", text = "Work out my race's written route", tip = "Once, in the background, when you have none: a fixed 1-60 route for your race and class, ready in Guides." },
  { key = "equipOffer", text = "Offer to wear upgrades you get", tip = "When a quest reward or loot is an upgrade for your spec, a button to put it on." },
  { key = "localNames", text = "Names in my language", tip = "Uses quest and NPC names the game has shown you in your language instead of English." },
  { key = "gameOnFlights", text = "Offer Wyvern Run on long flights", tip = "A small game for flights. /sl play" },
  { key = "gearAdvice", text = "Upgrade advice on item tooltips" },
  { key = "bagWarning", text = "Warn when bags are almost full", after = replanUI },
  { head = "Screen" },
  { key = "markers", text = "Glowing markers over quest enemies", after = function() NS.Markers.RefreshAll() end },
  { key = "far", text = "Name plates from farther away", after = function() NS.Markers.ApplyFar() end },
  { key = "mapPins", text = "Next stop on the world map and minimap", after = function()
    SwiftLevelerDB.mapDots = SwiftLevelerDB.mapPins
    NS.Markers.RefreshMap()
  end },
  { key = "miniTrail", text = "Arrow trail on the minimap" },
  { key = "itemButton", text = "Quest item button", after = function() NS.Extras.UpdateItemButton(NS.Core.current) end },
  { key = "extraButtons", text = "Hearthstone and target buttons", after = function() NS.Assist.UpdateButtons() end },
  { key = "guideTabs", text = "Guide tabs above the window", after = function() NS.Tabs.Refresh() end },
  { key = "compact", text = "Compact guide (hide Up next)", after = replanUI, default = false },
  { key = "flightTimer", text = "Flight timer" },
  { key = "rareAlerts", text = "Alert me when a rare enemy is nearby" },
  { key = "minimapButton", text = "Minimap button", after = function() S.UpdateMinimapButton() end },
  { key = "hideErrors", text = "Hide combat error spam", tip = "Not enough mana, out of range, not ready yet..." },
  { key = "reduceMotion", text = "Reduce motion", default = false, tip = "The line and trail stop moving and pulsing." },
  { key = "followEUI", text = "Match EllesmereUI's look", tip = "When EllesmereUI is installed, Swift Leveler's windows use its theme, accent colour and font. Takes effect after /reload." },
  { key = "revealMap", text = "Show unexplored map areas", default = false, tip = "Uses Leatrix Maps when it's installed, otherwise areas you've explored on any of your characters. Takes effect after /reload.", after = function() if NS.MapExtras then NS.MapExtras.ApplyReveal(true) end end },
  { key = "showBorder", text = "Window border", after = function() NS.UI.ApplyStyle() end },
  { key = "showHeader", text = "Window header colour band", after = function() NS.UI.ApplyStyle() end },
  { head = "Maps" },
  { key = "questMarkers", text = "Quest givers on the world map", after = function() NS.MapExtras.Invalidate() end },
  { key = "miniMarkers", text = "...and on the minimap", default = false },
  { key = "mapServices", text = "Flight masters, inns, dungeons", default = false, after = function() NS.MapExtras.Invalidate() end },
  { key = "mapRares", text = "Rare enemies on the maps", default = false, after = function() NS.MapExtras.Invalidate() end },
  { key = "mapTreasure", text = "Treasure chests on the maps", default = false, after = function() NS.MapExtras.Invalidate() end },
  { key = "mapCoords", text = "Coordinates and zone levels" },
  { key = "locked", text = "Lock windows", default = false },
  { head = "Group and friends" },
  { key = "partySync", text = "Share my quest with my party" },
  { key = "acceptSummons", text = "Accept summons" },
  { key = "acceptRes", text = "Accept resurrections from friends" },
  { key = "acceptInvites", text = "Accept invites from friends and guild" },
  { key = "declineInvites", text = "Decline group invites from strangers", default = false },
  { key = "declineDuels", text = "Decline duels", default = false },
  { key = "declineGuild", text = "Decline guild invites", default = false },
  { key = "bgRelease", text = "Release right away in battlegrounds" },
  { head = "Recorder" },
  { key = "recorder", text = "Record my step times", tip = "Saved only on your computer. Makes the route better for your characters and shows on the Stats page." },
}

local function isOn(o)
  local v = SwiftLevelerDB[o.key]
  if v == nil then return o.default ~= false end
  return v ~= false
end

local function onChange(o)
  if o.replan then NS.Core.Replan(true) end
  if o.after then o.after() end
end

local COLW, ROWH = 270, 20
local colH = 0

local function relayout()
  local filter = (panel.search:GetText() or ""):lower()
  local visible = {}
  local lastHead
  for _, o in ipairs(OPTIONS) do
    if o.head then
      lastHead = o
    elseif filter == "" or o.text:lower():find(filter, 1, true) or (lastHead and lastHead.head:lower():find(filter, 1, true)) then
      if lastHead and not lastHead.shown then lastHead.shown = true visible[#visible + 1] = lastHead end
      visible[#visible + 1] = o
    end
  end
  for _, o in ipairs(OPTIONS) do o.widget:Hide() end
  -- Split into three columns at section breaks.
  local third = math.ceil(#visible / 3)
  local col, y = 0, 0
  colH = 0
  for i, o in ipairs(visible) do
    if col < 2 and i > third * (col + 1) - 2 and o.head and y > 0 then col, y = col + 1, 0 end
    o.widget:ClearAllPoints()
    o.widget:SetPoint("TOPLEFT", panel.body, "TOPLEFT", col * COLW + (o.head and 4 or 0), -y)
    o.widget:Show()
    y = y + (o.head and 20 or ROWH)
    colH = math.max(colH, y)
  end
  for _, o in ipairs(OPTIONS) do o.shown = nil end
end

local function create()
  panel = CreateFrame("Frame", "SwiftLevelerSettings", UIParent, "BackdropTemplate")
  panel:SetSize(830, 600)
  panel:SetPoint("CENTER")
  panel:SetFrameStrata("FULLSCREEN_DIALOG")
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  panel:SetClampedToScreen(true)
  NS.UI.setBackdrop(panel, { 0.05, 0.06, 0.09, 0.96 }, { 0.2, 0.6, 0.9, 0.8 })
  tinsert(UISpecialFrames, "SwiftLevelerSettings")

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -12)
  title:SetText("|cff33ccffSwift Leveler|r settings")
  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 0, 0)

  local search = CreateFrame("EditBox", "SwiftLevelerSettingsSearch", panel, "InputBoxTemplate")
  search:SetSize(180, 20)
  search:SetPoint("TOPRIGHT", -40, -12)
  search:SetAutoFocus(false)
  search:SetScript("OnTextChanged", function() relayout() end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  local sl = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sl:SetPoint("RIGHT", search, "LEFT", -8, 0)
  sl:SetText("Search")
  panel.search = search
  if NS.EUIS and SwiftLevelerDB.followEUI ~= false then pcall(NS.EUIS.EditBox, search) end

  panel.body = CreateFrame("Frame", nil, panel)
  panel.body:SetPoint("TOPLEFT", 10, -40)
  panel.body:SetSize(810, 1)

  panel.checks = {}
  for _, o in ipairs(OPTIONS) do
    if o.head then
      local h = panel.body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      h:SetText("|cff8899aa" .. o.head:upper() .. "|r")
      o.widget = h
    else
      local cb = CreateFrame("CheckButton", nil, panel.body, "UICheckButtonTemplate")
      cb:SetSize(22, 22)
      local label = type(cb.Text) == "table" and cb.Text or type(cb.text) == "table" and cb.text
      if not label then
        label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
      end
      label:SetFontObject("GameFontHighlightSmall")
      label:SetText(o.text)
      cb:SetScript("OnClick", function(self)
        SwiftLevelerDB[o.key] = self:GetChecked() and true or false
        onChange(o)
      end)
      if o.tip then
        cb:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:SetText(o.text, 1, 1, 1)
          GameTooltip:AddLine(o.tip, nil, nil, nil, true)
          GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", GameTooltip_Hide)
      end
      cb.opt = o
      o.widget = cb
      if NS.EUIS and SwiftLevelerDB.followEUI ~= false then pcall(NS.EUIS.Checkbox, cb) end
      panel.checks[#panel.checks + 1] = cb
    end
  end

  -- Looks and guide style along the bottom.
  local bottom = CreateFrame("Frame", nil, panel)
  bottom:SetPoint("BOTTOMLEFT", 10, 10)
  bottom:SetSize(620, 236)
  panel.choiceRows = {}
  local function choiceRow(y, label, key, choices, after)
    local l = bottom:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l:SetPoint("TOPLEFT", 4, y - 4)
    l:SetText("|cff8899aa" .. label:upper() .. "|r")
    local x = 90
    local row = { key = key, buttons = {} }
    for _, c in ipairs(choices) do
      local b = NS.UI.FlatButton(bottom, c[2], 86)
      b:SetPoint("TOPLEFT", x, y)
      b.value = c[1]
      b:SetScript("OnClick", function()
        SwiftLevelerDB[key] = c[1]
        if after then after(c[1]) end
        S.Refresh()
      end)
      row.buttons[#row.buttons + 1] = b
      x = x + 92
    end
    panel.choiceRows[#panel.choiceRows + 1] = row
  end
  choiceRow(0, "Guide", "guide", { { "line", "Ground line" }, { "arrow", "Arrow" }, { "both", "Both" } }, function(v)
    SwiftLevelerDB.showArrow = v ~= "line"
    NS.UI.ApplyVisibility()
  end)
  choiceRow(-96, "Line", "lineStyle", { { "arrows", "Arrows" }, { "dots", "Dots" } })
  choiceRow(-120, "Window", "windowStyle", { { "standard", "Standard" }, { "transparent", "Transparent" } }, function() NS.UI.UserPickedLook() end)
  choiceRow(-144, "Width", "frameWidth", { { 300, "Narrow" }, { 340, "Normal" }, { 400, "Wide" }, { 460, "Widest" } }, function() NS.UI.ApplyStyle() NS.UI.Update() end)
  choiceRow(-168, "Font", "font", { { "game", "Game" }, { "clean", "Clean" }, { "classic", "Classic" }, { "fancy", "Fancy" } }, function() NS.UI.ApplyStyle() NS.UI.Update() end)
  choiceRow(-24, "Skin", "skin", { { "swift", "Swift" }, { "blizzard", "Blizzard" }, { "classic", "Classic" }, { "glass", "Glass" } }, function() NS.UI.UserPickedLook() end)
  choiceRow(-48, "Colours", "scheme", { { "dusk", "Dusk" }, { "night", "Night" }, { "graphite", "Graphite" }, { "ember", "Ember" } }, function() NS.UI.UserPickedLook() end)
  choiceRow(-72, "Opacity", "opacity", { { 1, "100%" }, { 0.85, "85%" }, { 0.7, "70%" }, { 0.5, "50%" } }, function() NS.UI.UserPickedLook() end)
  choiceRow(-192, "Walk", "routeStyle", { { "fastest", "Fastest" }, { "balanced", "Balanced" }, { "roads", "Roads" } }, function()
    if NS.Paths and NS.Paths.ResetRoute then NS.Paths.ResetRoute() end
  end)
  choiceRow(-216, "Line height", "lineTilt", { { -8, "Lower" }, { 0, "Normal" }, { 8, "Higher" }, { 16, "Highest" } })
  relayout()
  panel:SetHeight(40 + colH + 254)

  -- Gamepad: D-pad moves between options, A toggles, B closes.
  if panel.EnableGamePadButton then
    local selBox = panel:CreateTexture(nil, "BACKGROUND")
    selBox:SetColorTexture(0.3, 0.7, 1, 0.25)
    selBox:Hide()
    local idx = 0
    panel:EnableGamePadButton(true)
    panel:SetScript("OnGamePadButtonDown", function(self, button)
      local vis = {}
      for _, cb in ipairs(panel.checks) do if cb:IsShown() then vis[#vis + 1] = cb end end
      if button == "PADDDOWN" or button == "PADDUP" or button == "PADDLEFT" or button == "PADDRIGHT" then
        local step = (button == "PADDDOWN" and 1) or (button == "PADDUP" and -1) or (button == "PADDRIGHT" and 20) or -20
        idx = math.max(1, math.min(#vis, idx + step))
      elseif button == "PAD1" then
        local cb = vis[idx]
        if cb then cb:Click() end
      elseif button == "PAD2" then
        panel:Hide() return
      else
        return
      end
      local cb = vis[idx]
      if cb then
        selBox:ClearAllPoints()
        selBox:SetPoint("TOPLEFT", cb, "TOPLEFT", -2, 1)
        selBox:SetSize(COLW - 6, ROWH)
        selBox:Show()
      end
    end)
  end
end

function S.Refresh()
  if not panel then return end
  for _, cb in ipairs(panel.checks) do cb:SetChecked(isOn(cb.opt)) end
  for _, row in ipairs(panel.choiceRows) do
    local cur = SwiftLevelerDB[row.key]
    if cur == nil then cur = ({ guide = "line", skin = "swift", scheme = "dusk", opacity = 1, lineStyle = "arrows", windowStyle = "standard", frameWidth = 340, font = "game", lineTilt = 0 })[row.key] end
    for _, b in ipairs(row.buttons) do
      local on = cur == b.value
      if b.text then b.text:SetTextColor(on and 0.3 or 0.8, on and 0.85 or 0.8, on and 1 or 0.8) end
      b:SetAlpha(on and 1 or 0.65)
    end
  end
end

function S.Toggle()
  if not panel then create() end
  if panel:IsShown() then panel:Hide() else S.Refresh() NS.FitToScreen(panel) panel:Show() end
end

---------------------------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------------------------

local mmb

local function isSquare()
  if GetMinimapShape then
    local ok, shape = pcall(GetMinimapShape)
    if ok and shape then return shape == "SQUARE" end
  end
  -- Most custom UIs that make the minimap square swap its mask texture.
  local mask = Minimap.GetMaskTexture and Minimap:GetMaskTexture()
  if type(mask) == "string" and not mask:lower():find("round") and not mask:lower():find("circle") then
    return mask:lower():find("white") ~= nil or mask:lower():find("square") ~= nil
  end
  return false
end

local function placeButton()
  local angle = math.rad(SwiftLevelerDB.minimapAngle or 200)
  local half = (Minimap:GetWidth() or 140) / 2
  local x, y = math.cos(angle), math.sin(angle)
  if isSquare() then
    -- Walk out along the angle until we hit the square's edge.
    local m = math.max(math.abs(x), math.abs(y))
    x, y = x / m * (half - 2), y / m * (half - 2)
  else
    x, y = x * (half + 10), y * (half + 10)
  end
  -- The button lives on UIParent (map addons hide buttons parented to the minimap), so
  -- convert the minimap's units into the button's.
  local ratio = (Minimap:GetEffectiveScale() or 1) / (mmb:GetEffectiveScale() or 1)
  mmb:ClearAllPoints()
  mmb:SetPoint("CENTER", Minimap, "CENTER", x * ratio, y * ratio)
end

local function createButton()
  mmb = CreateFrame("Button", "SwiftLevelerMinimapButton", UIParent)
  mmb:SetSize(32, 32)
  mmb:SetFrameStrata("HIGH")
  mmb:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 10)
  mmb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mmb:RegisterForDrag("LeftButton")
  mmb:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bg = mmb:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetPoint("CENTER")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  local icon = mmb:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetPoint("CENTER")
  icon:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\logo")
  local border = mmb:CreateTexture(nil, "OVERLAY")
  border:SetSize(54, 54)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  mmb:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      S.Toggle()
    elseif IsShiftKeyDown() then
      NS.Hub.Toggle()
    else
      SwiftLevelerCharDB.hidden = not SwiftLevelerCharDB.hidden
      NS.UI.ApplyVisibility()
    end
  end)
  mmb:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      SwiftLevelerDB.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
      placeButton()
    end)
  end)
  mmb:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  mmb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Swift Leveler", 0.2, 0.8, 1)
    GameTooltip:AddLine("Left-click: show or hide the guide", 1, 1, 1)
    GameTooltip:AddLine("Right-click: settings", 1, 1, 1)
    GameTooltip:AddLine("Shift-click: guides, lookup, dungeons, rares", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  mmb:SetScript("OnLeave", GameTooltip_Hide)
  placeButton()
end

function S.UpdateMinimapButton()
  if SwiftLevelerDB.minimapButton == false then
    if mmb then mmb:Hide() end
    return
  end
  if not mmb then createButton() end
  mmb:Show()
  placeButton()
end

function S.Init()
  S.UpdateMinimapButton()
end
