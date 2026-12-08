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
  { key = "hubLoops", text = "Quest in hub loops", tip = "Take every good quest at a hub, do them in one planned loop, hand them in together, then go to the next hub. Off: always the single best next quest.", after = function() if NS.Core then NS.Core.Replan(true) end end },
  { key = "speedAuto", text = "Follow the speed route", tip = "Follow your race's speed route automatically, from the part for your level, and keep up as you level. Picking another guide or Best route turns it off until you pick Speed route again on the Guides page." },
  { key = "edgePointer", text = "Edge pointer", tip = "When the way on is behind you or off screen (you faced away, say in a fight), an arrow at the edge of the view points to it. Works with every line style." },
  { key = "exactLine", text = "Exact ground line", tip = "Places a hidden waypoint on the route ahead and reads where the game draws it, so the line follows the camera even when you swing it around. Uses the map waypoint slot while on.", after = function() if NS.GroundLine and NS.GroundLine.StopExact and SwiftLevelerDB.exactLine == false then NS.GroundLine.StopExact() end end },
  { key = "markTracker", text = "Mark my quest in Questie's tracker", tip = "A gold band and bar behind the current quest in Questie's quest tracker." },
  { key = "giverMarker", text = "Red marker over the quest giver", tip = "A big red glowing ! (or ? to hand in) over the quest giver you're heading to. Shows friendly NPC name plates while you're near them, then puts them back as you had them.", after = function() if NS.Markers then NS.Markers.RefreshAll() end end },
  { key = "questStage", text = "Show quest steps and what's next", tip = "On the quest card: which step you're on (pick up, do it, hand in), the part of the chain, the objective you're heading for, and where to hand it in." },
  { key = "objectiveFlash", text = "Say what to do at a quest area", tip = "A big line in the middle of the screen: what to kill, loot or use there and how many are left." },
  { key = "acceptOnGuide", text = "Auto accept only guide quests", tip = "Auto accept takes only the quests the guide picked for the fastest leveling. Others you can still accept yourself. Off: every quest that isn't gray." },
  { key = "suggestDrop", text = "Suggest dropping low-value quests", tip = "At login and when you level up, lists quests in your log that are gray or worth little XP now and lead nowhere, so you can drop them in one click." },
  { key = "autoDrop", text = "Drop low-value quests by myself", tip = "Drops those quests without asking (never finished quests, class quests, or quests you chose to keep)." },
  { key = "hideLineInArea", text = "Hide the line at quest objectives", tip = "Once you reach the area where a quest's mobs or items are, the ground line goes away and the marked targets show what to do. It comes back when you leave the area." },
  { key = "useSPF", text = "Use Shortest Path Forever's route", tip = "Only if you have Shortest Path Forever. Swift Leveler picks where to go; Shortest Path Forever shows the way, and Swift Leveler's ground line and arrow step aside." },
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
  { key = "tracker", text = "Swift quest tracker (instead of Questie's)", tip = "Your quests in the order you'll do them: the current one open with what to do now and where to hand it in, finished ones in green, gray ones marked. Click to follow, Shift-click to link, right-click for more. Hides Questie's tracker while on. /sl tracker", after = function() if NS.Tracker then NS.Tracker.Apply() end end },
  { key = "trackerHideCombat", text = "Hide the quest tracker in combat", after = function() if NS.Tracker then NS.Tracker.Refresh(true) end end },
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
  { key = "mapPins", text = "Next stop on the maps", after = function()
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

-- Pages. Every option sits on the page of its heading above; a few move to the page where
-- players look for them, and the most used also show on Basics.
local PAGES = {
  { "basics", "Essentials", "The few things most players change." },
  { "quests", "Quests", "Accepting, handing in and choosing quests." },
  { "route", "Route & line", "How the guide gets you there, and the line on the ground." },
  { "look", "Look", "Layout, motion and the window." },
  { "items", "Items & vendors", "Selling, repairing, bags and gear." },
  { "screen", "Screen & maps", "Markers, buttons, alerts and map icons." },
  { "group", "Group & more", "Party, friends and recording." },
}
local HEAD_PAGE = { Quests = "quests", Route = "route", ["Vendors and items"] = "items", Screen = "screen", Maps = "screen", ["Group and friends"] = "group", Recorder = "group" }
local MOVE = {
  hubLoops = "quests", acceptOnGuide = "quests", suggestDrop = "quests", autoDrop = "quests", objectiveFlash = "quests", markTracker = "quests", questStage = "quests", giverMarker = "quests",
  exactLine = "route", edgePointer = "route", speedAuto = "route", hideLineInArea = "route", lineEta = "route",
  showBorder = "look", showHeader = "look", followEUI = "look", reduceMotion = "look", compact = "look", guideTabs = "look", locked = "look",
  recordJourney = "group", zoneArt = "screen", zoneBanner = "screen", gameOnFlights = "screen", localNames = "group", autoRoute = "group",
  tracker = "screen", trackerHideCombat = "screen", partyPanel = "group",
}
local BASICS = { "hubLoops", "autoAccept", "autoTurnIn", "autoReward", "skipGossip", "instantText", "useFlights", "useHearth",
  "sellJunk", "autoRepair", "mapPins", "markTracker", "minimapButton", "locked" }

-- Choice rows: { page, label, key, choices, after }
local CHOICES = {
  { "basics", "Guide", "guide", { { "line", "Ground line" }, { "arrow", "Arrow" }, { "both", "Both" } }, function(v)
    SwiftLevelerDB.showArrow = v ~= "line"
    NS.UI.ApplyVisibility()
  end },
  { "basics", "Skin", "skin", { { "swift", "Swift" }, { "blizzard", "Blizzard" }, { "classic", "Classic" }, { "glass", "Glass" } }, function() NS.UI.UserPickedLook() end },
  { "look", "Skin", "skin", { { "swift", "Swift" }, { "blizzard", "Blizzard" }, { "classic", "Classic" }, { "glass", "Glass" } }, function() NS.UI.UserPickedLook() end },
  { "look", "Colours", "scheme", { { "dusk", "Dusk" }, { "night", "Night" }, { "graphite", "Graphite" }, { "ember", "Ember" } }, function() NS.UI.UserPickedLook() end },
  { "look", "Opacity", "opacity", { { 1, "100%" }, { 0.85, "85%" }, { 0.7, "70%" }, { 0.5, "50%" } }, function() NS.UI.UserPickedLook() end },
  { "look", "Layout", "layout", { { "cards", "Cards" }, { "classic", "Classic" } }, function()
    if NS.Cards then NS.Cards.Apply() end
  end },
  { "look", "Window", "windowStyle", { { "standard", "Standard" }, { "transparent", "Transparent" } }, function() NS.UI.UserPickedLook() end },
  { "screen", "Quest tracker text", "trackerSize", { { "small", "Small" }, { "normal", "Normal" }, { "large", "Large" } }, function() if NS.Tracker then NS.Tracker.Refresh(true) end end },
  { "look", "Width", "frameWidth", { { 300, "Narrow" }, { 340, "Normal" }, { 400, "Wide" }, { 460, "Widest" } }, function() NS.UI.ApplyStyle() NS.UI.Update() end },
  { "look", "Font", "font", { { "game", "Game" }, { "clean", "Clean" }, { "classic", "Classic" }, { "fancy", "Fancy" } }, function() NS.UI.ApplyStyle() NS.UI.Update() end },
  { "route", "Guide", "guide", { { "line", "Ground line" }, { "arrow", "Arrow" }, { "both", "Both" } }, function(v)
    SwiftLevelerDB.showArrow = v ~= "line"
    NS.UI.ApplyVisibility()
  end },
  { "route", "Line", "lineStyle", { { "arrows", "Arrows" }, { "wisp", "Wisp" }, { "compass", "Compass" },
    { "nextturn", "Next turn" }, { "footprints", "Footprints" }, { "comet", "Comet" } } },
  { "route", "Line height", "lineTilt", { { -8, "Lower" }, { 0, "Normal" }, { 8, "Higher" }, { 16, "Highest" } } },
  { "route", "Line fit", "lineFit", { { "calibrate", "Calibrate..." }, { "check", "Check accuracy" } }, function(v)
    if not NS.GroundLine then return end
    if v == "calibrate" then NS.GroundLine.OpenCalibrate()
    else
      local on = NS.GroundLine.ToggleCheck()
      print("|cff33ccffSwift Leveler|r: accuracy check " .. (on and "on: the cyan ring shows where the line thinks the game's marker is. /sl linecheck to stop." or "off."))
    end
  end, true },
  { "route", "Walk", "routeStyle", { { "fastest", "Fastest" }, { "balanced", "Balanced" }, { "roads", "Roads" } }, function()
    if NS.Paths and NS.Paths.ResetRoute then NS.Paths.ResetRoute() end
  end },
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

-- Rarely changed settings: kept under "Advanced" on their page (search still finds them).
local ADV = {}
for _, k in ipairs({ "tomtom", "learnPaths", "usePaths", "usePolestarNav", "avoidEnemyTowns", "transitAlerts", "exactLine",
  "markTracker", "useSPF", "hideLineInArea", "questStage", "localNames", "autoRoute", "recordJourney", "guildRepair",
  "disenchantButton", "markQuestMobs", "followEUI", "revealMap", "showBorder", "showHeader", "mapRares", "mapTreasure",
  "mapServices", "miniMarkers", "mapCoords", "far", "hideErrors", "recorder", "bgRelease", "declineGuild", "declineDuels",
  "declineInvites", "trackerHideCombat", "tracker", "guideTabs", "gameOnFlights", "zoneArt", "partyPanel", "craftHelper",
  "fastLoot", "lineEta", "acceptOnGuide", "autoDrop", "xpBarMark", "miniTrail", "flightTimer", "extraButtons",
  "skin", "scheme", "opacity", "windowStyle", "frameWidth", "font", "trackerSize", "lineTilt", "lineFit" }) do ADV[k] = true end
-- Choices on Essentials, taken from their own pages.
local ESSENTIAL_CHOICES = { "guide", "layout", "lineStyle" }
local CHOICE_DEFAULT = { guide = "line", skin = "swift", scheme = "dusk", opacity = 1, lineStyle = "arrows", layout = "cards",
  windowStyle = "standard", frameWidth = 340, font = "game", lineTilt = 0, routeStyle = "fastest", trackerSize = "normal" }

local St = NS.Style
local WIN_W, WIN_H, NAV_W, TOP = 740, 540, 160, 66
local CW = WIN_W - NAV_W - 30 - 24
local page = "basics"
local openAdv = {}

local function pageOf(o, head)
  return MOVE[o.key] or HEAD_PAGE[head] or "basics"
end

local function cardRow(h)
  local r = CreateFrame("Button", nil, panel.body)
  r:SetSize(CW, h)
  r.bg = St.Rounded(r, 9, St.CARD)
  r:SetScript("OnLeave", function(self) self.bg:SetColor(unpack(St.CARD)) GameTooltip_Hide() end)
  return r
end

-- A setting with a switch: the whole row toggles it.
local function toggleRow(o)
  local r = cardRow(o.tip and 48 or 38)
  r.title = St.Font(r, 13, { 1, 1, 1, 0.95 })
  r.title:SetPoint(o.tip and "TOPLEFT" or "LEFT", 14, o.tip and -9 or 0)
  r.title:SetPoint("RIGHT", -64, 0)
  r.title:SetWordWrap(false)
  r.title:SetText(o.text)
  if o.tip then
    r.tip = St.Font(r, 11, St.FAINT)
    r.tip:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4)
    r.tip:SetPoint("RIGHT", -64, 0)
    r.tip:SetWordWrap(false)
    r.tip:SetText(o.tip)
  end
  r.switch = St.Switch(r, function() return isOn(o) end, function(v)
    SwiftLevelerDB[o.key] = v and true or false
    onChange(o)
    S.Refresh()
  end)
  r.switch:SetPoint("RIGHT", -14, 0)
  r.Activate = function() r.switch:Toggle() end
  r:SetScript("OnClick", r.Activate)
  r:SetScript("OnEnter", function(self)
    self.bg:SetColor(unpack(St.CARD_HOVER))
    if o.tip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(o.text, 1, 1, 1)
      GameTooltip:AddLine(o.tip, nil, nil, nil, true)
      GameTooltip:Show()
    end
  end)
  r.opt, r.key, r.search = o, o.key, (o.text .. " " .. (o.tip or "")):lower()
  return r
end

-- A setting with a few choices, side by side.
local function choiceRow(c)
  local label, key, choices, after, action = c[2], c[3], c[4], c[5], c[6]
  local r = cardRow(46)
  r.title = St.Font(r, 13, { 1, 1, 1, 0.95 })
  r.title:SetPoint("LEFT", 14, 0)
  r.title:SetText(label)
  local w = math.min(#choices * 86, CW - 150)
  r.seg = St.Segmented(r, choices, function()
    local v = SwiftLevelerDB[key]
    if v == nil then v = CHOICE_DEFAULT[key] end
    return v
  end, function(v)
    if not action then SwiftLevelerDB[key] = v end
    if after then after(v) end
    S.Refresh()
  end, w, action)
  r.seg:SetPoint("RIGHT", -10, 0)
  r.Activate = function() if not action then r.seg:Next() end end
  r:SetScript("OnEnter", function(self) self.bg:SetColor(unpack(St.CARD_HOVER)) end)
  r.key, r.search = key, label:lower()
  return r
end

local function advRow(pg)
  local r = CreateFrame("Button", nil, panel.body)
  r:SetSize(CW, 30)
  r.text = St.Font(r, 12, St.GOLD)
  r.text:SetPoint("LEFT", 4, 0)
  r.line = r:CreateTexture(nil, "ARTWORK")
  r.line:SetHeight(1)
  r.line:SetPoint("LEFT", r.text, "RIGHT", 10, 0)
  r.line:SetPoint("RIGHT")
  r.line:SetColorTexture(1, 1, 1, 0.08)
  r.Activate = function() openAdv[pg] = not openAdv[pg] S.Relayout() end
  r:SetScript("OnClick", r.Activate)
  r:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 0.92, 0.6) end)
  r:SetScript("OnLeave", function(self) self.text:SetTextColor(St.GOLD[1], St.GOLD[2], St.GOLD[3]) end)
  return r
end

-- Lay out the current page (or, while searching, every match).
local function relayout()
  local filter = (panel.search:GetText() or ""):lower()
  local searching = filter ~= ""
  for _, w in ipairs(panel.all) do w:Hide() end
  for _, n in ipairs(panel.navs) do n:SetSelected(not searching and n.key == page) end
  local list, seen = {}, {}
  if searching then
    for _, pg in ipairs(PAGES) do
      for _, r in ipairs(panel.pageRows[pg[1]] or {}) do
        if r.search and not seen[r.key] and r.search:find(filter, 1, true) then seen[r.key] = true list[#list + 1] = r end
      end
    end
    panel.pageTitle:SetText(("Results for \"%s\""):format(filter))
    panel.pageNote:SetText(#list == 0 and "No setting matches." or ("%d setting%s"):format(#list, #list == 1 and "" or "s"))
  else
    panel.pageTitle:SetText(panel.pageName[page])
    panel.pageNote:SetText(panel.pageDesc[page])
    local rows, adv = panel.pageRows[page] or {}, {}
    for _, r in ipairs(rows) do
      if r.adv then adv[#adv + 1] = r else list[#list + 1] = r end
    end
    if #adv > 0 then
      local a = panel.advRows[page]
      a.text:SetText(("Advanced  (%d)  %s"):format(#adv, openAdv[page] and "-" or "+"))
      list[#list + 1] = a
      if openAdv[page] then for _, r in ipairs(adv) do list[#list + 1] = r end end
    end
  end
  local y = 0
  for _, r in ipairs(list) do
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, -y)
    r:Show()
    y = y + r:GetHeight() + 6
  end
  panel.visible = list
  panel.body:SetHeight(math.max(1, y))
  panel.maxScroll = math.max(0, y - panel.scroll:GetHeight())
  if not panel.keepScroll then panel.scroll:SetVerticalScroll(0) end
  panel.keepScroll = nil
  S.UpdateScrollBar()
end
S.Relayout = function() panel.keepScroll = true relayout() end

function S.UpdateScrollBar()
  local sb = panel.scrollBar
  local viewH = panel.scroll:GetHeight() or 1
  local total = viewH + (panel.maxScroll or 0)
  if (panel.maxScroll or 0) <= 0 then sb:Hide() return end
  sb:Show()
  local h = math.max(24, viewH * viewH / total)
  local off = (panel.scroll:GetVerticalScroll() or 0) / panel.maxScroll * (viewH - h)
  sb:SetHeight(h)
  sb:ClearAllPoints()
  sb:SetPoint("TOPRIGHT", panel.scroll, "TOPRIGHT", 12, -off)
end

local function create()
  panel = St.Window("SwiftLevelerSettings", WIN_W, WIN_H, "SWIFT LEVELER", "Settings")
  panel:SetFrameStrata("FULLSCREEN_DIALOG")
  panel:HookScript("OnShow", function() C_Timer.After(0, function() if panel:IsShown() then S.Relayout() end end) end)

  local search = St.Search(panel, "SwiftLevelerSettingsSearch", 220, "Search settings")
  search.holder:SetPoint("TOPRIGHT", -46, -20)
  search:SetScript("OnTextChanged", function(self) self.SyncHint() relayout() end)
  panel.search = search

  -- sidebar
  panel.navs, panel.pageName, panel.pageDesc = {}, {}, {}
  for i, pg in ipairs(PAGES) do
    local b = St.Nav(panel, pg[2], NAV_W - 8)
    b:SetPoint("TOPLEFT", 14, -TOP - (i - 1) * 32)
    b.key = pg[1]
    b:SetScript("OnClick", function()
      page = pg[1]
      panel.search:SetText("")
      panel.search:ClearFocus()
      relayout()
    end)
    panel.navs[i] = b
    panel.pageName[pg[1]], panel.pageDesc[pg[1]] = pg[2], pg[3]
  end
  local div = panel:CreateTexture(nil, "ARTWORK")
  div:SetWidth(1)
  div:SetPoint("TOPLEFT", NAV_W + 14, -TOP + 4)
  div:SetPoint("BOTTOMLEFT", NAV_W + 14, 18)
  div:SetColorTexture(1, 1, 1, 0.06)

  -- page heading, then the rows in a scrolling area
  local x = NAV_W + 30
  panel.pageTitle = St.Font(panel, 15, { 1, 1, 1 })
  panel.pageTitle:SetPoint("TOPLEFT", x, -TOP)
  panel.pageNote = St.Font(panel, 11, St.FAINT)
  panel.pageNote:SetPoint("TOPLEFT", panel.pageTitle, "BOTTOMLEFT", 0, -4)
  local scroll = CreateFrame("ScrollFrame", nil, panel)
  scroll:SetPoint("TOPLEFT", x, -TOP - 44)
  scroll:SetPoint("BOTTOMRIGHT", -24, 18)
  panel.body = CreateFrame("Frame", nil, scroll)
  panel.body:SetSize(CW, 1)
  scroll:SetScrollChild(panel.body)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local v = math.max(0, math.min(panel.maxScroll or 0, (self:GetVerticalScroll() or 0) - delta * 48))
    self:SetVerticalScroll(v)
    S.UpdateScrollBar()
  end)
  panel.scroll = scroll
  local sb = panel:CreateTexture(nil, "OVERLAY")
  sb:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\round")
  sb:SetWidth(4)
  sb:SetVertexColor(1, 1, 1, 0.18)
  panel.scrollBar = sb

  -- every row, on its page (Essentials gets its own copies)
  panel.all, panel.pageRows, panel.advRows, panel.switches, panel.segs = {}, {}, {}, {}, {}
  local function add(pg, r, adv)
    r.adv = adv and true or false
    panel.pageRows[pg] = panel.pageRows[pg] or {}
    table.insert(panel.pageRows[pg], r)
    panel.all[#panel.all + 1] = r
    if type(r.switch) == "table" then panel.switches[#panel.switches + 1] = r.switch end
    if type(r.seg) == "table" then panel.segs[#panel.segs + 1] = r.seg end
  end
  local byKey, choiceByKey = {}, {}
  for _, c in ipairs(CHOICES) do
    if c[1] ~= "basics" then
      add(c[1], choiceRow(c), ADV[c[3]])
      choiceByKey[c[3]] = choiceByKey[c[3]] or c
    end
  end
  for _, k in ipairs(ESSENTIAL_CHOICES) do
    if choiceByKey[k] then add("basics", choiceRow(choiceByKey[k]), false) end
  end
  local head
  for _, o in ipairs(OPTIONS) do
    if o.head then head = o.head
    else
      byKey[o.key] = o
      add(pageOf(o, head), toggleRow(o), ADV[o.key])
    end
  end
  for _, k in ipairs(BASICS) do
    if byKey[k] then add("basics", toggleRow(byKey[k]), false) end
  end
  for _, pg in ipairs(PAGES) do
    local a = advRow(pg[1])
    panel.advRows[pg[1]] = a
    panel.all[#panel.all + 1] = a
  end
  relayout()

  -- Gamepad: D-pad moves, A changes the setting, LB/RB switch pages, B closes.
  if panel.EnableGamePadButton then
    local idx = 0
    panel:EnableGamePadButton(true)
    panel:SetScript("OnGamePadButtonDown", function(self, button)
      local vis = panel.visible or {}
      local old = vis[idx]
      if button == "PADDDOWN" then idx = math.min(#vis, idx + 1)
      elseif button == "PADDUP" then idx = math.max(1, idx - 1)
      elseif button == "PAD1" then local r = vis[idx] if r and r.Activate then r.Activate() end return
      elseif button == "PADRSHOULDER" or button == "PADLSHOULDER" then
        local i = 1
        for k, pg in ipairs(PAGES) do if pg[1] == page then i = k end end
        i = i + (button == "PADRSHOULDER" and 1 or -1)
        if i < 1 then i = #PAGES elseif i > #PAGES then i = 1 end
        page, idx = PAGES[i][1], 0
        relayout()
        return
      elseif button == "PAD2" then panel:Hide() return
      else return end
      if old and old.bg then old.bg:SetColor(unpack(St.CARD)) end
      local r = vis[idx]
      if r and r.bg then r.bg:SetColor(unpack(St.CARD_HOVER)) end
    end)
  end
end

function S.Refresh()
  if not panel then return end
  for _, sw in ipairs(panel.switches) do sw:Sync() end
  for _, sg in ipairs(panel.segs) do sg:Sync() end
end

-- Open on a page ("basics", "quests", "route", "look", "items", "screen", "group").
function S.Toggle(which)
  if not panel then create() end
  if which then page = which end
  if panel:IsShown() and not which then panel:Hide() else
    if panel.search then panel.search:SetText("") end
    relayout()
    S.Refresh() NS.FitToScreen(panel) panel:Show()
  end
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
