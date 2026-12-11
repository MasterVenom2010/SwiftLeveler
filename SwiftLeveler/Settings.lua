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
  { key = "dungeonBrief", text = "Dungeon quest briefing", new = true,
    tip = "Inside a dungeon, a bright panel shows what your quests need there: monsters and bosses to kill, what to loot and who drops it, what to pick up. A banner flashes on the way in." },
  { key = "turnInAll", text = "Hand in every finished quest", new = true,
    tip = "Talking to someone you can hand finished quests to hands them all in, not just the guide's. Works with a RestedXP guide too. Hold Shift to stop it." },
  { key = "autoReward", text = "Auto pick the best reward", tip = "Takes an upgrade for your class, or the one that sells for the most." },
  { key = "worthyOnly", text = "Only worthy, high-XP quests", replan = true },
  { key = "skipElite", text = "Skip quests with elite enemies", replan = true },
  { key = "zoneFirst", text = "Finish the zone you're in first", replan = true, new = true,
    tip = "While the zone you're in still has quests to do or hand in, quests in other zones wait (no hopping between zones and levels). Class quests are always included." },
  { key = "mobHeat", text = "Show where the mobs are", tip = "On the world map, a glow on every spawn of the mobs and objects your quest needs: the brightest spots are the busiest." },
  { key = "partyFollow", text = "Follow the group leader", default = false, new = true,
    tip = "In a group, do the quest your group leader is on (when you have it too), so you stay on the same step." },
  { key = "dungeonGuide", text = "Guide me inside dungeons", replan = true, new = true,
    tip = "Inside a dungeon, the guide switches to what you can do in there: your quests' kills, loot and objects, hand-ins, and quests you can pick up inside (also from items that drop there)." },
  { key = "dungeonQuests", text = "Pick up dungeon quests", default = false, replan = true,
    tip = "Quests done inside a dungeon need a group. Off: the route leaves them out. The Dungeons page plans a run with them either way." },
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
  { key = "usePolestarNav", text = "Real walking routes", tip = "Finds routes over the real ground: town gates, caves, bridges and lifts. Built in; uses an installed copy of the same maps when there is one." },
  { key = "avoidEnemyTowns", text = "Walk around enemy towns", tip = "Walking routes go around the other faction's towns and camps, unless your stop is inside one." },
  { key = "getFlightPaths", text = "Pick up flight paths I don't have", tip = "When a flight master of your faction is close and you don't have its flight path yet, the guide sends you to it." },
  { key = "transitAlerts", text = "Warn before boats and zeppelins leave", tip = "Once their times are learned: a warning 30 seconds before it leaves while you wait at the dock." },
  { key = "followRXP", text = "Follow my RestedXP guide", new = true, replan = true,
    tip = "If you have RestedXP Guides with a guide loaded: Swift Leveler shows RestedXP's steps, with its own arrow, wisp and line. Off: the built-in guide." },
  { key = "objectiveBeacons", text = "Beacons over far-away objectives", default = false,
    tip = "Past name plate range (about 50 yd and more), a pillar of light with a kill or loot icon over the spots where your current objective's mobs or items are, up to 350 yd away." },
  { key = "lineEta", text = "Show walking time on the line", tip = "Yards along the real route and about how long it takes at your speed." },
  { key = "hubLoops", text = "Quest in hub loops", tip = "Take every good quest at a hub, do them in one planned loop, hand them in together, then go to the next hub. Off: always the single best next quest.", after = function() if NS.Core then NS.Core.Replan(true) end end },
  { key = "speedAuto", text = "Follow the leveling route", tip = "Follow the leveling guides for your race and class automatically, from the guide for your level." },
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
  exactLine = "route", edgePointer = "route", speedAuto = "route", hideLineInArea = "route", lineEta = "route", objectiveBeacons = "quests",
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
  { "route", "Wisp distance", "wispDistance", { { "close", "Close" }, { "normal", "Normal" }, { "far", "Far" } } },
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

---------------------------------------------------------------------------------------------
-- The settings window: groups of pages in the sidebar, sections of rows on each page, live
-- previews on the look pages, a search that jumps to the setting, a Changed view with resets
-- and Undo, Advanced rows folded away. Profiles and About are pages of their own.
---------------------------------------------------------------------------------------------
local St = NS.Style
local WIN_W, WIN_H, NAV_W, TOP = 820, 600, 186, 70
local MIN_W, MIN_H = 720, 440

-- Three pages: the few settings most players touch, the look, and everything else on one page.
local GROUPS = {
  { "Settings", { "basics", "cards", "more" } },
  { "Setup", { "profiles", "about" } },
}
local SIMPLE = {
  basics = { { "Guide", { "followRXP", "guide", "lineStyle", "wispDistance", "arrowScale" } },
    { "Quests", { "autoAccept", "autoTurnIn", "turnInAll", "autoReward", "skipGossip", "dungeonBrief" } },
    { "Travel and vendors", { "useFlights", "useHearth", "sellJunk", "autoRepair" } } },
  cards = { { "Window", { "scale", "cardOpacity", "accent", "locked", "minimapButton" } },
    { "On screen", { "markers", "mapPins", "objectiveBeacons" } } },
}
local PAGE_INFO = {
  basics = { "General", "The few things most players change.", "star" },
  more = { "More settings", "Everything else, for when you want it.", "sliders" },
  quests = { "Quests", "Accepting, handing in and choosing quests.", "exclaim" },
  route = { "Route", "How the guide gets you there.", "compass" },
  cards = { "Look", "The guide window and what shows on screen.", "window" },
  line = { "Line & arrow", "The line on the ground and how it fits your view.", "fly" },
  screen = { "Maps & markers", "Markers, map icons and alerts.", "map" },
  classic = { "Classic window", "The old window and quest tracker, for the Classic layout.", "layers" },
  items = { "Items & vendors", "Selling, repairing, bags and gear.", "bag" },
  group = { "Group & social", "Party, friends, strangers and recording.", "users" },
  profiles = { "Profiles", "Save your settings, switch between them and share them.", "share" },
  bindings = { "Key bindings", "Keys for the things you do most.", "keyboard" },
  integrations = { "Integrations", "Settings for other addons you have installed.", "sliders" },
  about = { "About", "Version, what's new and help.", "info" },
}

-- Settings that are not plain switches or choices.
local function replan() if NS.Core then NS.Core.Replan(true) end end
local function cardsRefresh() if NS.Cards and NS.Cards.Restyle then NS.Cards.Restyle() end end
local EXTRA = {
  maxAbove = { kind = "slider", label = "Quests above your level", tip = "How many levels above you a quest can be and still be suggested. 2 keeps to yellow quests; 3 or 4 adds harder orange ones for more XP.", min = 0, max = 4, step = 1, fmt = function(v) return v == 0 and "Your level" or ("+%d"):format(v) end, after = replan },
  minXPPct = { kind = "slider", label = "Least XP for a worthy quest", tip = "A quest has to give at least this share of a level to be worth it.", min = 0, max = 20, step = 1, fmt = function(v) return ("%d%%"):format(v) end, after = replan },
  markerScale = { kind = "slider", label = "Marker size", min = 0.5, max = 2, step = 0.1, fmt = function(v) return ("%d%%"):format(v * 100 + 0.5) end, after = function() if NS.Markers then NS.Markers.RefreshAll() end end },
  scale = { kind = "slider", label = "Window size", tip = "The card window and the arrow. Settings has its own size in its ··· menu.", min = 0.6, max = 2, step = 0.05, default = 1.291,
    fmt = function(v) return ("%d%%"):format(v * 100 + 0.5) end,
    get = function() return NS.UI.WindowScale() end,
    after = function() SwiftLevelerDB.scaleSet = true NS.UI.ApplyScale() cardsRefresh() end },
  cardOpacity = { kind = "slider", label = "Card background", tip = "How solid the cards are.", min = 0.2, max = 1, step = 0.05, default = 0.45, fmt = function(v) return ("%d%%"):format(v * 100 + 0.5) end, after = cardsRefresh, new = true },
  cardNext = { kind = "slider", label = "Next steps shown", min = 0, max = 3, step = 1, default = 3, after = cardsRefresh, new = true },
  cardLogRows = { kind = "slider", label = "Quests from your log shown", min = 0, max = 12, step = 1, default = 6, after = cardsRefresh, new = true },
  accent = { kind = "color", label = "Accent colour", tip = "Headers, switches, the selected page and the progress ring's default. All of it changes after /reload.", default = { 1, 0.82, 0.3 }, after = function() St.ApplyAccent() cardsRefresh() end, new = true },
  arrowScale = { kind = "slider", label = "Arrow size", tip = "How big the arrow is, with its distance, time and what to do there.", min = 0.5, max = 2, step = 0.05, default = 1,
    fmt = function(v) return ("%d%%"):format(v * 100 + 0.5) end, after = function() if NS.UI and NS.UI.ApplyScale then NS.UI.ApplyScale() end end, new = true },
  lineTilt = { kind = "slider", label = "Line height", tip = "Raise or lower the line if it floats or sinks into the ground.", min = -16, max = 24, step = 2, default = 0 },
  lineDist = { kind = "slider", label = "Line distance", tip = "How far ahead the line's points sit. Lower if the line runs ahead of where you walk.", min = 0.3, max = 1.6, step = 0.05, default = 1, fmt = function(v) return ("%d%%"):format(v * 100 + 0.5) end },
  opacity = { kind = "slider", label = "Opacity", min = 0.3, max = 1, step = 0.05, default = 0.5, fmt = function(v) return ("%d%%"):format(v * 100 + 0.5) end, after = function() NS.UI.UserPickedLook() end },
  frameWidth = { kind = "slider", label = "Width", min = 280, max = 480, step = 20, default = 300, after = function() NS.UI.ApplyStyle() NS.UI.Update() end },
  textSize = { kind = "slider", label = "Text size", tip = "Every Swift Leveler window's text. Takes effect after /reload.", min = 0.85, max = 1.4, step = 0.05, default = 1,
    fmt = function(v) return ("%d%%"):format(v * 100 + 0.5) end, new = true },
  colors = { kind = "choice", label = "Colours", tip = "Colour-blind safe: step colours that stay apart with red-green colour blindness.",
    choices = { { "standard", "Standard" }, { "safe", "Colour-blind safe" } }, default = "standard",
    after = function() NS.UI.ApplyColors() NS.UI.Update() if NS.Cards then NS.Cards.Refresh() end end, new = true },
  launcher = { kind = "toggle", label = "Floating button", tip = "A small Swift Leveler button you can put anywhere on the screen. Click: show or hide. Right-click: the menu.", default = false, after = function() if NS.Launcher then NS.Launcher.Apply() end end, new = true },
  gameMenuButton = { kind = "toggle", label = "Button in the game menu (Esc)", tip = "A Swift Leveler button in the menu Escape opens: it opens the Guides menu.", default = true, new = true },
  moveFrames = { kind = "action", label = "Move frames", tip = "Shows a box over every Swift Leveler window: drag them where you want, with a grid and snapping.", buttons = { { "Move frames", function() if NS.Movers then NS.Movers.Start() end end } } },
  resetPositions = { kind = "action", label = "Window positions", buttons = { { "Reset all", function() NS.UI.ResetPositions() end, "Put every window back where it started?" } } },
  lineFit = { kind = "action", label = "Line fit", tip = "Calibrate the line to your camera, or show where the line thinks the game's marker is.", buttons = {
    { "Calibrate...", function() if NS.GroundLine then NS.GroundLine.OpenCalibrate() end end },
    { "Check", function() if NS.GroundLine then NS.GroundLine.ToggleCheck() end end } } },
}
-- Choices with more than four values show as a dropdown.
local CHOICE_DEFAULT = { guide = "line", skin = "blizzard", scheme = "graphite", lineStyle = "wisp", wispDistance = "normal", layout = "cards",
  windowStyle = "transparent", font = "game", routeStyle = "fastest", trackerSize = "normal" }

-- Where everything sits: page -> sections -> settings, in the order a player meets them.
local LAYOUT = {
  basics = { { "Guide", { "guide", "layout", "lineStyle", "speedAuto", "hubLoops" } },
    { "Automation", { "autoAccept", "autoTurnIn", "autoReward", "skipGossip", "instantText" } },
    { "Every day", { "useFlights", "useHearth", "sellJunk", "autoRepair", "mapPins", "minimapButton", "locked" } } },
  quests = { { "Accepting and handing in", { "autoAccept", "acceptOnGuide", "autoTurnIn", "autoReward", "skipGossip", "instantText", "fastLoot" } },
    { "Which quests", { "worthyOnly", "minXPPct", "maxAbove", "zoneFirst", "skipElite", "dungeonQuests", "dungeonGuide", "avoidDanger", "hubLoops", "talentAdvice", "craftHelper" } },
    { "Your quest log", { "suggestDrop", "autoDrop" } },
    { "On screen", { "objectiveFlash", "objectiveBeacons", "questStage", "giverMarker" } } },
  route = { { "Following", { "speedAuto", "guide", "suggestZones", "getFlightPaths", "trainReminder", "repairReminder", "deathHelper" } },
    { "Travel", { "useFlights", "useBoats", "useHearth", "useTeleports", "transitAlerts" } },
    { "Walking", { "usePolestarNav", "avoidEnemyTowns", "routeStyle", "learnPaths", "usePaths" } } },
  cards = { { "Presets", { "cardPresets" } },
    { "Window", { "layout", "scale", "textSize", "cardOpacity", "accent", "colors", "compact", "locked", "moveFrames", "resetPositions" } },
    { "What it shows", { "cardNext", "cardLogRows", "itemButton", "extraButtons", "guideTabs" } },
    { "Ways to open it", { "minimapButton", "launcher", "gameMenuButton" } } },
  line = { { "Arrow", { "guide", "arrowScale" } },
    { "Line", { "lineStyle", "wispDistance", "edgePointer", "hideLineInArea", "lineEta", "reduceMotion" } },
    { "Fit", { "lineTilt", "lineDist", "lineFit", "exactLine" } },
    { "Map and minimap", { "mapPins", "miniTrail" } } },
  screen = { { "Markers", { "markers", "markerScale", "far", "markQuestMobs", "bagGlow", "mobHeat" } },
    { "Maps", { "questMarkers", "miniMarkers", "mapServices", "mapRares", "mapTreasure", "mapCoords", "revealMap" } },
    { "Alerts", { "rareAlerts", "zoneBanner", "zoneArt", "flightTimer", "hideErrors", "gameOnFlights" } } },
  classic = { { "Classic window", { "skin", "scheme", "opacity", "windowStyle", "frameWidth", "font", "showBorder", "showHeader" } },
    { "Quest tracker", { "tracker", "trackerHideCombat", "trackerSize" } } },
  items = { { "Vendors", { "sellJunk", "autoRepair", "guildRepair", "restock" } },
    { "Gear and bags", { "equipOffer", "gearAdvice", "tooltips", "xpBarMark", "disenchantButton", "bagWarning" } } },
  group = { { "Party", { "partySync", "partyFollow", "partyPanel" } },
    { "Friends and strangers", { "acceptSummons", "acceptRes", "acceptInvites", "declineInvites", "declineDuels", "declineGuild", "bgRelease" } },
    { "Recording", { "recorder", "recordJourney", "autoRoute", "localNames" } } },
  bindings = { { "Keys", { "bind:SWIFTLEVELER_TOGGLE", "bind:SWIFTLEVELER_HUB", "bind:SWIFTLEVELER_SKIP", "bind:SWIFTLEVELER_BEST", "bind:SWIFTLEVELER_SETTINGS", "bind:SWIFTLEVELER_PAD" } } },
  integrations = {},
}
local INTEGRATIONS = {
  { "Questie", { "markTracker" } }, { "TomTom", { "tomtom" } }, { "EllesmereUI", { "followEUI" } },
  { "ShortestPathForever", { "useSPF" }, "Shortest Path Forever" }, { "Leatrix_Maps", { "revealMap" }, "Leatrix Maps" },
}
local BIND_LABEL = { SWIFTLEVELER_TOGGLE = "Show or hide the guide", SWIFTLEVELER_HUB = "Open the Guides menu", SWIFTLEVELER_SKIP = "Skip the current step",
  SWIFTLEVELER_BEST = "Back to the best route", SWIFTLEVELER_SETTINGS = "Open Settings", SWIFTLEVELER_PAD = "Gamepad: focus the guide" }
-- A switch's options show under it, only while it is on.
local CHILDREN = { autoAccept = { "acceptOnGuide" }, worthyOnly = { "minXPPct" }, suggestDrop = { "autoDrop" },
  usePolestarNav = { "avoidEnemyTowns" }, learnPaths = { "usePaths" }, markers = { "markerScale", "far" }, questMarkers = { "miniMarkers" },
  autoRepair = { "guildRepair" }, tracker = { "trackerHideCombat", "trackerSize" }, zoneBanner = { "zoneArt" } }
local PARENT = {}
for p, kids in pairs(CHILDREN) do for _, k in ipairs(kids) do PARENT[k] = p end end
-- Folded under Advanced at the bottom of their page; search still finds them.
local ADV = {}
for _, k in ipairs({ "learnPaths", "usePaths", "avoidEnemyTowns", "transitAlerts", "exactLine", "hideLineInArea", "questStage",
  "localNames", "autoRoute", "recordJourney", "guildRepair", "disenchantButton", "markQuestMobs", "mapRares", "mapTreasure",
  "mapServices", "miniMarkers", "mapCoords", "far", "hideErrors", "recorder", "bgRelease", "declineGuild", "declineDuels",
  "declineInvites", "guideTabs", "gameOnFlights", "zoneArt", "craftHelper", "fastLoot", "lineEta", "acceptOnGuide", "autoDrop",
  "xpBarMark", "miniTrail", "extraButtons", "lineTilt", "lineDist", "lineFit", "resetPositions", "revealMap" }) do ADV[k] = true end
local NEW_KEYS = { maxAbove = true, layout = true, speedAuto = true, edgePointer = true, cardPresets = true }

-- Presets for the card window: picture cards that set a few settings at once.
local PRESETS = {
  { "swift", "Swift", {}, "The defaults." },
  { "minimal", "Minimal", { cardNext = 1, cardLogRows = 0, cardOpacity = 0.6 }, "Just the step you're on and the next one." },
  { "full", "Everything", { cardNext = 3, cardLogRows = 12, cardOpacity = 0.95 }, "Every next step and your whole quest log." },
  { "big", "Big and clear", { scale = 1.3, cardOpacity = 0.95 }, "Larger cards, solid backgrounds." },
}
local PRESET_KEYS = { cardNext = true, cardLogRows = true, cardOpacity = true, scale = true }

-------------------------------------------------------------------------------------------
-- Values, defaults, changes and Undo
-------------------------------------------------------------------------------------------
local specs, homeRow = {}, {}   -- key -> spec; key -> the row on its own page (for search and jumps)
local undo = {}
local panel

local function copyv(v) if type(v) == "table" then local t = {} for k, x in pairs(v) do t[k] = x end return t end return v end
local function defaultOf(key)
  local sp = specs[key]
  local D = NS.Core.DEFAULTS or {}
  if sp and sp.default ~= nil then return sp.default end
  if D[key] ~= nil then return D[key] end
  if CHOICE_DEFAULT[key] ~= nil then return CHOICE_DEFAULT[key] end
  if sp and sp.kind == "toggle" then return not (sp.o and sp.o.default == false) end
  return nil
end
local function valueOf(key)
  local sp = specs[key]
  if sp and sp.get then return sp.get() end
  local v = SwiftLevelerDB[key]
  if v == nil then v = defaultOf(key) end
  if sp and sp.kind == "toggle" then return v ~= false and v ~= nil end
  return v
end
local function same(a, b)
  if type(a) == "table" and type(b) == "table" then
    for i = 1, 3 do if math.abs((a[i] or 0) - (b[i] or 0)) > 0.002 then return false end end
    return true
  end
  if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-6 end
  return a == b
end
local function isChanged(key)
  local sp = specs[key]
  if not sp or sp.kind == "action" or sp.kind == "binding" or sp.kind == "cards" then return false end
  local v = SwiftLevelerDB[key]
  if v == nil then return false end
  return not same(v, defaultOf(key))
end

local function runAfter(key, v)
  local sp = specs[key]
  if not sp then return end
  if sp.o then onChange(sp.o) end
  if sp.choiceAfter then pcall(sp.choiceAfter, v) end
  if sp.after then pcall(sp.after, v) end
end

-- Every change goes through here, so Undo can take it back.
local function setValue(key, v, noUndo)
  if not noUndo then
    undo[#undo + 1] = { key = key, old = copyv(SwiftLevelerDB[key]) }
    if #undo > 30 then table.remove(undo, 1) end
  end
  SwiftLevelerDB[key] = copyv(v)
  runAfter(key, v)
  S.Refresh()
end

local function resetKeys(keys)
  local batch = {}
  for _, k in ipairs(keys) do
    if isChanged(k) then
      batch[#batch + 1] = { key = k, old = copyv(SwiftLevelerDB[k]) }
      SwiftLevelerDB[k] = copyv(defaultOf(k))
      runAfter(k, SwiftLevelerDB[k])
    end
  end
  if #batch > 0 then undo[#undo + 1] = { batch = batch } end
  S.Refresh()
end

function S.Undo()
  local u = table.remove(undo)
  if not u then return end
  for _, c in ipairs(u.batch or { u }) do
    SwiftLevelerDB[c.key] = copyv(c.old)
    runAfter(c.key, valueOf(c.key))
  end
  S.Refresh()
end

-------------------------------------------------------------------------------------------
-- Rows
-------------------------------------------------------------------------------------------
local function cardRow(parent, h)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(h)
  r.bg = St.Rounded(r, 9, St.CARD)
  r.flash = r:CreateTexture(nil, "BORDER")
  r.flash:SetAllPoints()
  r.flash:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0)
  r:SetScript("OnLeave", function(self) self.bg:SetColor(unpack(St.CARD)) GameTooltip_Hide() end)
  return r
end

local function titleTip(r, sp, rightPad)
  local indent = sp.child and 22 or 14
  r.title = St.Font(r, 13, { 1, 1, 1, 0.95 })
  r.title:SetPoint(sp.tip and "TOPLEFT" or "LEFT", indent, sp.tip and -9 or 0)
  r.title:SetWordWrap(false)
  r.title:SetText(St.T(sp.label))
  if sp.child then
    local bar = r:CreateTexture(nil, "ARTWORK")
    bar:SetColorTexture(1, 1, 1, 0.12)
    bar:SetWidth(2)
    bar:SetPoint("TOPLEFT", 10, -8) bar:SetPoint("BOTTOMLEFT", 10, 8)
  end
  if sp.new then
    r.badge = St.Badge(r, "NEW")
    r.badge:SetPoint("LEFT", r.title, "RIGHT", 6, 0)
  end
  if sp.tip then
    r.tip = St.Font(r, 11, St.FAINT)
    r.tip:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4)
    r.tip:SetPoint("RIGHT", -rightPad, 0)
    r.tip:SetWordWrap(false)
    r.tip:SetText(St.T(sp.tip))
  end
  r.title:SetPoint("RIGHT", -rightPad - (sp.new and 40 or 0), 0)
  r:SetScript("OnEnter", function(self)
    self.bg:SetColor(unpack(St.CARD_HOVER))
    if sp.tip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(sp.label, 1, 1, 1)
      GameTooltip:AddLine(sp.tip, nil, nil, nil, true)
      if isChanged(sp.key) then GameTooltip:AddLine("Changed from the default.", St.GOLD[1], St.GOLD[2], St.GOLD[3]) end
      GameTooltip:Show()
    end
  end)
end

local function makeRow(parent, sp)
  local h = sp.tip and 50 or 40
  local r
  if sp.kind == "toggle" then
    r = cardRow(parent, h)
    titleTip(r, sp, 66)
    r.control = St.Switch(r, function() return valueOf(sp.key) end, function(v) setValue(sp.key, v and true or false) end)
    r.control:SetPoint("RIGHT", -14, 0)
    r.Activate = function() r.control:Toggle() end
    r:SetScript("OnClick", r.Activate)
  elseif sp.kind == "choice" then
    r = cardRow(parent, h)
    local n = #sp.choices
    local w = n > 4 and 180 or math.min(n * 84, 340)
    titleTip(r, sp, w + 24)
    local get = function() return valueOf(sp.key) end
    local set = function(v) if sp.action then if sp.choiceAfter then sp.choiceAfter(v) end else setValue(sp.key, v) end end
    if n > 4 then r.control = St.Dropdown(r, sp.choices, get, set, w)
    else r.control = St.Segmented(r, sp.choices, get, set, w, sp.action) end
    r.control:SetPoint("RIGHT", -12, 0)
    r.Activate = function() if r.control.Next then r.control:Next() elseif r.control.Click then r.control:Click() end end
  elseif sp.kind == "slider" then
    r = cardRow(parent, h)
    titleTip(r, sp, 250)
    r.control = St.Slider(r, { min = sp.min, max = sp.max, step = sp.step, fmt = sp.fmt,
      get = function() return valueOf(sp.key) end,
      set = function(v) SwiftLevelerDB[sp.key] = v if sp.live ~= false then runAfter(sp.key, v) end end,
      done = function(v) undo[#undo + 1] = { key = sp.key, old = r.before } r.before = v S.Refresh() end }, 226)
    r.before = SwiftLevelerDB[sp.key]
    r.control:SetPoint("RIGHT", -14, 0)
  elseif sp.kind == "color" then
    r = cardRow(parent, h)
    titleTip(r, sp, 90)
    r.control = St.Swatch(r, function() return SwiftLevelerDB[sp.key] end, function(v) setValue(sp.key, v) end, sp.default)
    r.control:SetPoint("RIGHT", -14, 0)
  elseif sp.kind == "binding" then
    r = cardRow(parent, 40)
    titleTip(r, sp, 160)
    r.control = St.Binding(r, sp.action, 140)
    r.control:SetPoint("RIGHT", -12, 0)
  elseif sp.kind == "action" then
    r = cardRow(parent, h)
    local x, bw = -12, 0
    r.buttons = {}
    for i = #sp.buttons, 1, -1 do
      local def = sp.buttons[i]
      local b = St.Button(r, def[1], 104, 26, i == 1 and "primary" or "ghost")
      b:SetPoint("RIGHT", x, 0)
      b:SetScript("OnClick", function()
        if def[3] then St.Confirm(def[1], def[3], def[1], def[2]) else def[2]() end
      end)
      x = x - 112
      bw = bw + 112
      r.buttons[#r.buttons + 1] = b
    end
    titleTip(r, sp, bw + 16)
    r.Activate = function() if sp.buttons[1] then sp.buttons[1][2]() end end
  elseif sp.kind == "cards" then
    r = CreateFrame("Frame", nil, parent)
    r:SetHeight(110)
    r.control = sp.build(r)
    r.control:SetPoint("TOPLEFT", 0, 0)
  end
  r.spec, r.key = sp, sp.key
  return r
end

-------------------------------------------------------------------------------------------
-- The specs: every setting once, from the old lists and the extras.
-------------------------------------------------------------------------------------------
local function buildSpecs()
  for _, o in ipairs(OPTIONS) do
    if o.key then specs[o.key] = { kind = "toggle", key = o.key, label = o.text, tip = o.tip, o = o } end
  end
  for _, c in ipairs(CHOICES) do
    if c[1] ~= "basics" and not specs[c[3]] then
      specs[c[3]] = { kind = "choice", key = c[3], label = c[2], choices = c[4], choiceAfter = c[5], action = c[6] }
    end
  end
  for k, e in pairs(EXTRA) do
    local sp = specs[k] or {}
    for f, v in pairs(e) do sp[f] = v end
    sp.key = k
    specs[k] = sp
  end
  specs.guide.label, specs.guide.tip = "How to show the way", "The line on the ground, an arrow on screen, or both."
  specs.layout.label, specs.layout.tip = "Layout", "Cards: the card window with your quest log in it. Classic: the old window and the quest tracker."
  specs.lineStyle.label = "Line style"
  specs.wispDistance.tip = "How far ahead of you the wisp floats. Close: about 6 yards on foot. Normal: about 10. Far: about 15. Indoors it never goes further than Normal, so it doesn't lead you through walls."
  for action, label in pairs(BIND_LABEL) do
    specs["bind:" .. action] = { kind = "binding", key = "bind:" .. action, action = action, label = label }
  end
  specs.cardPresets = { kind = "cards", key = "cardPresets", label = "Presets", build = function(host)
    local cards = {}
    for _, p in ipairs(PRESETS) do
      cards[#cards + 1] = { value = p[1], label = p[2], note = p[4], draw = function(art)
        -- a tiny card window in the preset's look
        local n = p[3].cardNext or 3
        local alpha = p[3].cardOpacity or 0.88
        local function bar(y, hgt, a)
          local t = art:CreateTexture(nil, "ARTWORK")
          t:SetColorTexture(0.13, 0.15, 0.21, a)
          t:SetPoint("TOPLEFT", 0, y) t:SetPoint("TOPRIGHT", 0, y)
          t:SetHeight(hgt)
          local e = art:CreateTexture(nil, "OVERLAY")
          e:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.9)
          e:SetPoint("TOPLEFT", 0, y) e:SetSize(2, hgt)
        end
        bar(0, 26, alpha)
        for i = 1, math.min(n, 3) do bar(-26 - i * 11, 8, alpha * (1 - i * 0.2)) end
        if (p[3].cardLogRows or 6) > 0 then
          for i = 1, 2 do
            local t = art:CreateTexture(nil, "ARTWORK")
            t:SetColorTexture(1, 1, 1, 0.18)
            t:SetPoint("TOPLEFT", 2, -66 - i * 6) t:SetSize(60, 2)
          end
        end
      end }
    end
    local function current()
      for _, p in ipairs(PRESETS) do
        local ok = true
        for k in pairs(PRESET_KEYS) do
          local want = p[3][k]
          if want == nil then want = defaultOf(k) end
          local have = SwiftLevelerDB[k]
          if have == nil then have = defaultOf(k) end
          if not same(have, want) then ok = false break end
        end
        if ok then return p[1] end
      end
    end
    return St.Cards(host, cards, current, function(v)
      for _, p in ipairs(PRESETS) do
        if p[1] == v then
          local batch = {}
          for k in pairs(PRESET_KEYS) do
            batch[#batch + 1] = { key = k, old = copyv(SwiftLevelerDB[k]) }
            local want = p[3][k]
            if want == nil then want = defaultOf(k) end
            SwiftLevelerDB[k] = want
            if k == "scale" then SwiftLevelerDB.scaleSet = true NS.UI.ApplyScale() end
          end
          undo[#undo + 1] = { batch = batch }
          cardsRefresh()
          S.Refresh()
        end
      end
    end, 132, 104)
  end }
  -- integrations: a section per installed addon
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  for _, it in ipairs(INTEGRATIONS) do
    local present = loaded and loaded(it[1])
    if present then LAYOUT.integrations[#LAYOUT.integrations + 1] = { it[3] or it[1], it[2] } end
  end
  -- The simple layout: General and Look hold the few settings most players touch; every other
  -- setting is on More settings, in its old sections (search finds them all).
  do
    local used = {}
    local function pick(list)
      local out = {}
      for _, sec in ipairs(list) do
        local keys = {}
        for _, k in ipairs(sec[2]) do if specs[k] and not used[k] then keys[#keys + 1] = k used[k] = true end end
        if #keys > 0 then out[#out + 1] = { sec[1], keys } end
      end
      return out
    end
    local basics, cards = pick(SIMPLE.basics), pick(SIMPLE.cards)
    local rest = {}
    for _, pg in ipairs({ "basics", "quests", "route", "cards", "line", "screen", "classic", "items", "group", "integrations", "bindings" }) do
      for _, sec in ipairs(LAYOUT[pg] or {}) do rest[#rest + 1] = sec end
    end
    LAYOUT.basics, LAYOUT.cards, LAYOUT.more = basics, cards, pick(rest)
  end
  for _, sp in pairs(specs) do
    if PARENT[sp.key] then sp.child = true end
    if NEW_KEYS[sp.key] then sp.new = true end
  end
  -- anything not placed goes to an "Other" section on its old page
  local placed = {}
  for _, secs in pairs(LAYOUT) do for _, sec in ipairs(secs) do for _, k in ipairs(sec[2]) do placed[k] = true end end end
  local MAPPAGE = { basics = "basics", quests = "quests", route = "route", look = "cards", items = "items", screen = "screen", group = "group" }
  local head
  local other = {}
  for _, o in ipairs(OPTIONS) do
    if o.head then head = o.head
    elseif not placed[o.key] then
      local pg = MAPPAGE[MOVE[o.key] or HEAD_PAGE[head] or "basics"] or "basics"
      other[pg] = other[pg] or {}
      table.insert(other[pg], o.key)
    end
  end
  for pg, keys in pairs(other) do LAYOUT[pg] = LAYOUT[pg] or {} table.insert(LAYOUT[pg], { "Other", keys }) end
end

-------------------------------------------------------------------------------------------
-- Live previews for the look pages
-------------------------------------------------------------------------------------------
local PREVIEW = {}
PREVIEW.cards = function(host)
  local f = CreateFrame("Frame", nil, host)
  f:SetHeight(150)
  St.Rounded(f, 10, { 0, 0, 0, 0.35 })
  local label = St.Font(f, 10, St.FAINT, "LEFT", "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", 12, -10)
  label:SetText("PREVIEW")
  local win = CreateFrame("Frame", nil, f)
  win:SetSize(260, 120)
  win:SetPoint("CENTER", 0, -6)
  local big = CreateFrame("Frame", nil, win)
  big:SetSize(260, 60)
  big:SetPoint("TOP")
  local bigBg = St.Rounded(big, 8, St.CARD)
  local edge = big:CreateTexture(nil, "BORDER")
  edge:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\round")
  edge:SetPoint("TOPLEFT", 0, -3) edge:SetPoint("BOTTOMLEFT", 0, 3) edge:SetWidth(3)
  edge:SetVertexColor(0.95, 0.3, 0.25)
  local ring = big:CreateTexture(nil, "ARTWORK")
  ring:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\ring")
  ring:SetSize(34, 34) ring:SetPoint("LEFT", 10, 0)
  local kind = St.Font(big, 9, { 0.95, 0.3, 0.25 }) kind:SetPoint("TOPLEFT", 54, -10) kind:SetText("DO")
  local title = St.Font(big, 12, { 1, 1, 1 }) title:SetPoint("TOPLEFT", kind, "BOTTOMLEFT", 0, -2) title:SetText("Battle of Hillsbrad")
  local line = St.Font(big, 10, { 1, 0.88, 0.4 }) line:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2) line:SetText("Kill Hillsbrad Farmhands (4 more)")
  local smalls = {}
  for i = 1, 3 do
    local s = CreateFrame("Frame", nil, win)
    s:SetSize(260, 20)
    s:SetPoint("TOP", 0, -60 - 4 - (i - 1) * 24)
    s.bg = St.Rounded(s, 6, St.CARD)
    local t = St.Font(s, 10, { 1, 1, 1, 0.85 }) t:SetPoint("LEFT", 10, 0)
    t:SetText(({ "PICK UP  Dangerous!", "DO  Elixir of Agony", "TURN IN  Down the Coast" })[i])
    smalls[i] = s
  end
  function f:Sync()
    local a = valueOf("cardOpacity") or 0.88
    bigBg:SetColor(St.CARD[1], St.CARD[2], St.CARD[3], a)
    ring:SetVertexColor(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.9)
    local n = valueOf("cardNext") or 3
    for i, s in ipairs(smalls) do
      s:SetShown(i <= n)
      s.bg:SetColor(St.CARD[1], St.CARD[2], St.CARD[3], a * (1 - (i - 1) * 0.2))
    end
    win:SetScale(math.max(0.6, math.min(1.3, valueOf("scale") or 1)) * 0.9)
  end
  return f
end
PREVIEW.line = function(host)
  local f = CreateFrame("Frame", nil, host)
  f:SetHeight(110)
  St.Rounded(f, 10, { 0, 0, 0, 0.35 })
  local label = St.Font(f, 10, St.FAINT, "LEFT", "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", 12, -10)
  label:SetText("PREVIEW")
  local ground = f:CreateTexture(nil, "BACKGROUND", nil, 2)
  ground:SetColorTexture(0.16, 0.2, 0.14, 0.6)
  ground:SetPoint("BOTTOMLEFT", 10, 10) ground:SetPoint("BOTTOMRIGHT", -10, 10) ground:SetHeight(50)
  f.parts = {}
  local function clear() for _, t in ipairs(f.parts) do t:Hide() end end
  local function tex(path, w, h, x, y, col, a)
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetTexture(path)
    t:SetSize(w, h)
    t:SetPoint("BOTTOMLEFT", x, y)
    t:SetVertexColor(col[1], col[2], col[3], a or 1)
    f.parts[#f.parts + 1] = t
    return t
  end
  local I = St.IconPath
  function f:Sync()
    clear()
    local style = valueOf("lineStyle")
    local G = St.GOLD
    if style == "arrows" then
      for i = 0, 9 do tex(I("chevron-right"), 16, 16, 30 + i * 36, 26 + i * 1.5, G, 1 - i * 0.07) end
    elseif style == "wisp" then
      for i = 0, 6 do tex("Interface\\AddOns\\SwiftLeveler\\media\\round", 10 - i, 10 - i, 60 + i * 22, 34, { 0.6, 0.9, 1 }, 0.9 - i * 0.12) end
      tex(I("sparkle"), 28, 28, 30, 25, { 0.7, 0.95, 1 })
    elseif style == "compass" then
      tex(I("compass"), 40, 40, 30, 18, G)
      for i = 0, 6 do tex(I("chevron-right"), 12, 12, 90 + i * 30, 32, G, 0.8 - i * 0.1) end
    elseif style == "nextturn" then
      for i = 0, 7 do tex("Interface\\AddOns\\SwiftLeveler\\media\\round", 6, 6, 30 + i * 26, 36, G, 0.8) end
      local pill = f.pill or CreateFrame("Frame", nil, f)
      f.pill = pill
      pill:SetSize(140, 22) pill:SetPoint("BOTTOMLEFT", 250, 30)
      if not pill.bg then pill.bg = St.Rounded(pill, 11, { 0, 0, 0, 0.75 }) pill.t = St.Font(pill, 11, G, "CENTER") pill.t:SetPoint("CENTER") pill.t:SetText("Turn left · 40 yd") end
      pill:Show()
    elseif style == "footprints" then
      for i = 0, 8 do
        local t = tex("Interface\\AddOns\\SwiftLeveler\\media\\footprint", 14, 14, 30 + i * 36, (i % 2 == 0) and 28 or 40, { 1, 1, 1 }, 0.85 - i * 0.06)
        t:SetRotation(-math.pi / 2)
      end
    elseif style == "comet" then
      for i = 0, 10 do tex("Interface\\AddOns\\SwiftLeveler\\media\\round", 12 - i, 12 - i, 300 - i * 22, 34, G, 1 - i * 0.09) end
    end
    if f.pill and style ~= "nextturn" then f.pill:Hide() end
  end
  return f
end

-------------------------------------------------------------------------------------------
-- Building and laying out a page
-------------------------------------------------------------------------------------------
local page = "basics"
local openAdv, folded = {}, {}
local view = "page"   -- "page", "search", "changed"
local pageBuilt = {}

local function sectionHead(parent, name)
  local h = CreateFrame("Frame", nil, parent)
  h:SetHeight(28)
  h.text = St.Font(h, 11, St.GOLD, "LEFT", "GameFontNormalSmall")
  h.text:SetPoint("BOTTOMLEFT", 4, 6)
  h.text:SetText(St.T(name):upper())
  h.reset = St.Button(h, "Reset", 60, 20, "link")
  h.reset.text:SetTextColor(St.FAINT[1], St.FAINT[2], St.FAINT[3])
  h.reset:SetPoint("BOTTOMRIGHT", 0, 3)
  return h
end

local function buildPage(pg)
  if pageBuilt[pg] then return pageBuilt[pg] end
  local built = { sections = {} }
  if S.CustomPages and S.CustomPages[pg] then
    built.custom = S.CustomPages[pg](panel.body)
  end
  if PREVIEW[pg] then built.preview = PREVIEW[pg](panel.body) end
  for _, sec in ipairs(LAYOUT[pg] or {}) do
    local s = { name = sec[1], head = sectionHead(panel.body, sec[1]), rows = {}, keys = {} }
    for _, k in ipairs(sec[2]) do
      local sp = specs[k]
      if sp then
        local r = makeRow(panel.body, sp)
        r.page, r.section = pg, sec[1]
        s.rows[#s.rows + 1] = r
        s.keys[#s.keys + 1] = k
        if pg ~= "basics" and not homeRow[k] then homeRow[k] = r end
        panel.rows[#panel.rows + 1] = r
      end
    end
    s.head.reset:SetScript("OnClick", function() resetKeys(s.keys) end)
    built.sections[#built.sections + 1] = s
  end
  pageBuilt[pg] = built
  return built
end

local function hideAll()
  for _, b in pairs(pageBuilt) do
    if b.custom then b.custom:Hide() end
    if b.preview then b.preview:Hide() end
    for _, s in ipairs(b.sections) do
      s.head:Hide()
      for _, r in ipairs(s.rows) do r:Hide() end
    end
  end
  if panel.advRow then panel.advRow:Hide() end
  for _, h in ipairs(panel.extraHeads) do h:Hide() end
end

local function place(f, y, h)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, -y)
  f:SetPoint("RIGHT", panel.body, "RIGHT", 0, 0)
  f:Show()
  return y + (h or f:GetHeight()) + 6
end

local function extraHead(i, text, resetKeysList, linkPage)
  local h = panel.extraHeads[i]
  if not h then h = sectionHead(panel.body, "") panel.extraHeads[i] = h end
  h.text:SetText(St.T(text):upper())
  h.reset:SetShown(resetKeysList ~= nil)
  if resetKeysList then h.reset:SetScript("OnClick", function() resetKeys(resetKeysList) end) end
  return h
end

local function visibleRow(r)
  local sp = r.spec
  if PARENT[sp.key] and not valueOf(PARENT[sp.key]) then return false end
  -- RestedXP's switch only when RestedXP is installed
  if sp.key == "followRXP" then
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return loaded and loaded("RXPGuides") and true or false
  end
  return true
end

local function relayout()
  if not panel then return end
  hideAll()
  local y, list = 0, {}
  local filter = (panel.search:GetText() or ""):lower()
  if filter ~= "" then view = "search" elseif view == "search" then view = "page" end
  local function addRow(r) y = place(r, y) list[#list + 1] = r end
  for _, n in ipairs(panel.navs) do n:SetSelected(view == "page" and n.key == page) end
  if view == "search" then
    panel.kicker2:SetText("SEARCH")
    panel.pageTitle:SetText((St.T("Results for \"%s\"")):format(filter))
    local hits, seen, ehi = {}, {}, 0
    for _, g in ipairs(GROUPS) do for _, pg in ipairs(g[2]) do
      local b = buildPage(pg)
      for _, s in ipairs(b.sections) do for _, r in ipairs(s.rows) do
        local sp = r.spec
        local text = ((sp.label or "") .. " " .. (sp.tip or "") .. " " .. s.name):lower()
        if not seen[sp.key] and text:find(filter, 1, true) then seen[sp.key] = true hits[#hits + 1] = { r = r, pg = pg, sec = s.name } end
      end end
    end end
    panel.pageNote:SetText(#hits == 0 and "No setting matches." or ("%d setting%s"):format(#hits, #hits == 1 and "" or "s"))
    local lastPg
    for _, h in ipairs(hits) do
      if h.pg ~= lastPg then
        ehi = ehi + 1
        y = place(extraHead(ehi, PAGE_INFO[h.pg][1]), y)
        lastPg = h.pg
      end
      addRow(h.r)
    end
  elseif view == "changed" then
    panel.kicker2:SetText("SETTINGS")
    panel.pageTitle:SetText(St.T("Changed settings"))
    local n, ehi = 0, 0
    for _, g in ipairs(GROUPS) do for _, pg in ipairs(g[2]) do
      if pg ~= "basics" then
        local b = buildPage(pg)
        local rows, keys = {}, {}
        for _, s in ipairs(b.sections) do for _, r in ipairs(s.rows) do
          if isChanged(r.key) then rows[#rows + 1] = r keys[#keys + 1] = r.key end
        end end
        if #rows > 0 then
          ehi = ehi + 1
          y = place(extraHead(ehi, PAGE_INFO[pg][1] .. "  ·  " .. #rows, keys), y)
          for _, r in ipairs(rows) do addRow(r) end
          n = n + #rows
        end
      end
    end end
    panel.pageNote:SetText(n == 0 and "Everything is as it came: nothing changed." or ("%d setting%s changed from the default. Reset puts a page back."):format(n, n == 1 and "" or "s"))
  else
    local info = PAGE_INFO[page]
    local groupName = ""
    for _, g in ipairs(GROUPS) do for _, k in ipairs(g[2]) do if k == page then groupName = g[1] end end end
    panel.kicker2:SetText(St.T(groupName):upper())
    panel.pageTitle:SetText(St.T(info[1]))
    panel.pageNote:SetText(St.T(info[2]))
    local b = buildPage(page)
    if b.preview then b.preview:Sync() y = place(b.preview, y) + 4 end
    if b.custom then
      local h = b.custom.Layout and b.custom:Layout(panel.body:GetWidth()) or b.custom:GetHeight()
      y = place(b.custom, y, h)
    end
    local adv = {}
    for _, s in ipairs(b.sections) do
      local any, changed = false, false
      for _, r in ipairs(s.rows) do
        if not ADV[r.key] and visibleRow(r) then any = true end
        if isChanged(r.key) then changed = true end
      end
      if any then
        s.head.reset:SetShown(changed)
        y = place(s.head, y)
        for _, r in ipairs(s.rows) do
          if ADV[r.key] then adv[#adv + 1] = r elseif visibleRow(r) then addRow(r) end
        end
      else
        for _, r in ipairs(s.rows) do if ADV[r.key] then adv[#adv + 1] = r end end
      end
    end
    if #adv > 0 then
      local a = panel.advRow
      a.text:SetText(("%s  ·  %d"):format(St.T("ADVANCED"), #adv))
      a.chev:SetTexture(St.IconPath(openAdv[page] and "chevron-down" or "chevron-right"))
      y = place(a, y + 6) list[#list + 1] = a
      if openAdv[page] then for _, r in ipairs(adv) do if visibleRow(r) then addRow(r) end end end
    end
  end
  panel.visible = list
  panel.body:SetHeight(math.max(1, y))
  panel.maxScroll = math.max(0, y - (panel.scroll:GetHeight() or 0))
  if not panel.keepScroll then panel.scroll:SetVerticalScroll(0) end
  panel.keepScroll = nil
  S.UpdateScrollBar()
  S.UpdateNav()
end
S.Relayout = function() if panel then panel.keepScroll = true relayout() end end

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

-- Sidebar counts and the header's Changed / Undo.
function S.UpdateNav()
  if not panel then return end
  local total = 0
  for _, n in ipairs(panel.navs) do
    local c = 0
    if n.key ~= "basics" then
      for _, sec in ipairs(LAYOUT[n.key] or {}) do for _, k in ipairs(sec[2]) do if isChanged(k) then c = c + 1 end end end
    end
    total = total + c
    n.count:SetText(c > 0 and tostring(c) or "")
  end
  panel.changedBtn:SetLabel(total > 0 and (St.T("Changed") .. "  " .. total) or "Changed")
  panel.changedBtn.bg:SetColor(unpack(view == "changed" and { St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.25 } or St.CARD))
  panel.undoBtn:SetShown(#undo > 0)
end

-- Open a setting's page and light its row.
function S.JumpTo(key)
  if not panel then S.Toggle() end
  local r = homeRow[key]
  if not r then
    for _, g in ipairs(GROUPS) do for _, pg in ipairs(g[2]) do buildPage(pg) end end
    r = homeRow[key]
  end
  if not r then return end
  page, view = r.page, "page"
  if ADV[key] then openAdv[page] = true end
  panel.search:SetText("")
  panel.search:ClearFocus()
  relayout()
  local top = (panel.body:GetTop() or 0) - (r:GetTop() or 0)
  panel.scroll:SetVerticalScroll(math.max(0, math.min(panel.maxScroll or 0, top - 40)))
  S.UpdateScrollBar()
  r.flashT = 1.6
  r:SetScript("OnUpdate", function(self, dt)
    self.flashT = self.flashT - dt
    self.flash:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], math.max(0, math.min(0.3, self.flashT * 0.25)))
    if self.flashT <= 0 then self:SetScript("OnUpdate", nil) end
  end)
end

-------------------------------------------------------------------------------------------
-- Search dropdown: places and settings as you type; "Did you mean" when nothing matches.
-------------------------------------------------------------------------------------------
local function distance(a, b)
  if math.abs(#a - #b) > 3 then return 99 end
  local prev = {}
  for j = 0, #b do prev[j] = j end
  for i = 1, #a do
    local cur = { [0] = i }
    for j = 1, #b do
      cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + ((a:sub(i, i) == b:sub(j, j)) and 0 or 1))
    end
    prev = cur
  end
  return prev[#b]
end

local function searchHits(filter)
  local places, hits = {}, {}
  for _, g in ipairs(GROUPS) do for _, pg in ipairs(g[2]) do
    if PAGE_INFO[pg][1]:lower():find(filter, 1, true) then places[#places + 1] = pg end
  end end
  local seen = {}
  for k, sp in pairs(specs) do
    if not seen[k] and sp.label and sp.kind ~= "cards" then
      local l = sp.label:lower()
      local score = l:find(filter, 1, true) and (l:find("^" .. filter:gsub("%p", "%%%0")) and 3 or 2) or ((sp.tip or ""):lower():find(filter, 1, true) and 1 or 0)
      if score > 0 then seen[k] = true hits[#hits + 1] = { key = k, sp = sp, score = score } end
    end
  end
  table.sort(hits, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.sp.label < b.sp.label end)
  return places, hits
end

local function whereOf(key)
  for _, g in ipairs(GROUPS) do for _, pg in ipairs(g[2]) do
    if pg ~= "basics" then
      for _, sec in ipairs(LAYOUT[pg] or {}) do for _, k in ipairs(sec[2]) do
        if k == key then return PAGE_INFO[pg][1] .. "  ·  " .. sec[1] end
      end end
    end
  end end
  return ""
end

local function showDrop()
  local filter = (panel.search:GetText() or ""):lower()
  if filter == "" or not panel.search:HasFocus() then St.CloseMenu() return end
  local places, hits = searchHits(filter)
  local items = {}
  for i = 1, math.min(2, #places) do
    local pg = places[i]
    items[#items + 1] = { text = St.T("Go to page:") .. " " .. St.T(PAGE_INFO[pg][1]), icon = PAGE_INFO[pg][3], onClick = function()
      page, view = pg, "page" panel.search:SetText("") relayout() end }
  end
  for i = 1, math.min(8 - #items, #hits) do
    local h = hits[i]
    items[#items + 1] = { text = h.sp.label, right = whereOf(h.key):match("^[^·]+") or "", icon = "chevron-right",
      onClick = function() S.JumpTo(h.key) end }
  end
  if #hits + #places > #items then
    items[#items + 1] = { divider = true }
    items[#items + 1] = { text = ("See all %d results"):format(#hits), icon = "search", onClick = function() panel.search:ClearFocus() relayout() end }
  end
  if #items == 0 then
    items[#items + 1] = { header = true, text = "Nothing found. Did you mean:" }
    local best = {}
    for _, sp in pairs(specs) do
      for word in (sp.label or ""):lower():gmatch("%a+") do
        if #word > 3 then
          local d = distance(filter, word)
          if d <= 2 then best[#best + 1] = { word = word, d = d } end
        end
      end
    end
    table.sort(best, function(a, b) return a.d < b.d end)
    local shown = {}
    for _, b in ipairs(best) do
      if not shown[b.word] and #items < 5 then
        shown[b.word] = true
        items[#items + 1] = { text = b.word, icon = "search", keepOpen = true, onClick = function() panel.search:SetText(b.word) panel.search:SetFocus() end }
      end
    end
    if #items == 1 then items[#items + 1] = { text = "No close words either.", disabled = true } end
  end
  local m = St.Menu(panel.search.holder, items)
  m:SetWidth(panel.search.holder:GetWidth() + 60)
  m:ClearAllPoints()
  m:SetPoint("TOPLEFT", panel.search.holder, "BOTTOMLEFT", 0, -4)
end

-------------------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------------------
local function iconButton(parent, icon, tip)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(28, 28)
  b.bg = St.Rounded(b, 14, { 1, 1, 1, 0 })
  b.icon = St.Icon(b, icon, 14, St.DIM)
  b.icon:SetPoint("CENTER")
  b:SetScript("OnEnter", function(self)
    self.bg:SetColor(1, 1, 1, 0.08) self.icon:SetVertexColor(1, 1, 1, 1)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM") GameTooltip:SetText(tip[1], 1, 1, 1)
    if tip[2] then GameTooltip:AddLine(tip[2], nil, nil, nil, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.bg:SetColor(1, 1, 1, 0) self.icon:SetVertexColor(St.DIM[1], St.DIM[2], St.DIM[3], 1) GameTooltip_Hide() end)
  return b
end

local function setFolded(on)
  panel.peek = on
  for _, f in ipairs(panel.foldable) do f:SetShown(not on) end
  if on then panel.fullH = panel:GetHeight() panel:SetHeight(TOP + 4) panel:SetAlpha(0.85)
  else panel:SetHeight(panel.fullH or WIN_H) panel:SetAlpha(1) relayout() end
end

local function create()
  buildSpecs()
  local size = SwiftLevelerDB.settingsSize
  panel = St.Window("SwiftLevelerSettings", size and size[1] or WIN_W, size and size[2] or WIN_H, "SWIFT LEVELER", "Settings")
  panel:SetFrameStrata("DIALOG")
  panel:SetScale(SwiftLevelerDB.settingsScale or 1)
  panel.rows, panel.extraHeads, panel.foldable = {}, {}, {}
  panel.title:SetText("")
  panel.kicker:Hide()
  local logo = St.Icon(panel, "logo", 22, St.GOLD)
  logo:SetPoint("TOPLEFT", 18, -18)
  local word = St.Font(panel, 15, { 1, 1, 1 })
  word:SetPoint("LEFT", logo, "RIGHT", 8, 0)
  word:SetText("Swift Leveler")
  local wordSub = St.Font(panel, 10, St.FAINT)
  wordSub:SetPoint("TOPLEFT", word, "BOTTOMLEFT", 0, -2)
  wordSub:SetText(St.T("Settings"))
  -- opened from the Guides menu: a way back, in the same place
  local back = St.Button(panel, "Guides", 104, 28, "ghost")
  back:SetPoint("TOPLEFT", 14, -18)
  local bi = St.Icon(back, "chevron-left", 11, St.DIM)
  bi:SetPoint("LEFT", 12, 0)
  back.text:ClearAllPoints()
  back.text:SetPoint("LEFT", 30, 0)
  back:SetScript("OnClick", function() S.BackToGuides() end)
  back:Hide()
  panel.back, panel.logo, panel.word, panel.wordSub = back, logo, word, wordSub

  -- header: search, Changed, Undo, Reload, Peek, ···
  local search = St.Search(panel, "SwiftLevelerSettingsSearch", 240, "Search settings")
  search.holder:SetPoint("TOPLEFT", NAV_W + 22, -20)
  search:SetScript("OnTextChanged", function(self)
    self.SyncHint()
    if (self:GetText() or "") == "" and view == "search" then view = "page" end
    relayout()
    showDrop()
  end)
  search:HookScript("OnEditFocusGained", function() showDrop() end)
  search:SetScript("OnEnterPressed", function(self) self:ClearFocus() St.CloseMenu() end)
  panel.search = search
  local more = iconButton(panel, "dots", { "More", "Settings size, Move frames and resets." })
  more:SetPoint("RIGHT", panel.close, "LEFT", -4, 0)
  more:SetScript("OnClick", function(self)
    local sc = SwiftLevelerDB.settingsScale or 1
    local function scaleTo(v) SwiftLevelerDB.settingsScale = v panel:SetScale(v) end
    St.Menu(self, {
      { header = true, text = "Settings size" },
      { text = "Smaller", icon = "window", checked = sc < 0.95, onClick = function() scaleTo(0.85) end },
      { text = "Normal", icon = "window", checked = sc >= 0.95 and sc <= 1.05, onClick = function() scaleTo(1) end },
      { text = "Larger", icon = "window", checked = sc > 1.05, onClick = function() scaleTo(1.15) end },
      { divider = true },
      { text = "Move frames", icon = "move", onClick = function() panel:Hide() if NS.Movers then NS.Movers.Start() end end },
      { text = "Run setup again", icon = "play", onClick = function() panel:Hide() if NS.Setup then NS.Setup.Show(true) end end },
      { divider = true },
      { text = "Reset this page", icon = "reset", danger = true, confirm = "Put every setting on this page back to its default? Undo can take it back.",
        onClick = function() local keys = {} for _, sec in ipairs(LAYOUT[page] or {}) do for _, k in ipairs(sec[2]) do keys[#keys + 1] = k end end resetKeys(keys) end },
      { text = "Reset all settings", icon = "reset", danger = true, confirm = "Put every setting back to its default? Your guides, profiles and progress stay. Undo can take it back.",
        onClick = function() local keys = {} for k in pairs(specs) do keys[#keys + 1] = k end resetKeys(keys) end },
    })
  end)
  local peek = iconButton(panel, "eye", { "Peek", "Fold the window to its header to see the game. Click again to open it." })
  peek:SetPoint("RIGHT", more, "LEFT", -2, 0)
  peek:SetScript("OnClick", function() setFolded(not panel.peek) end)
  local reload = iconButton(panel, "reload", { "Reload UI", "Some settings take effect after a reload." })
  reload:SetPoint("RIGHT", peek, "LEFT", -2, 0)
  reload:SetScript("OnClick", function() NS.Reload() end)
  local undoBtn = iconButton(panel, "reset", { "Undo", "Take back the last change." })
  undoBtn:SetPoint("RIGHT", reload, "LEFT", -2, 0)
  undoBtn:SetScript("OnClick", function() S.Undo() end)
  panel.undoBtn = undoBtn
  local changedBtn = St.Button(panel, "Changed", 96, 26, "ghost")
  changedBtn:SetPoint("LEFT", search.holder, "RIGHT", 8, 0)
  changedBtn:SetScript("OnClick", function()
    view = (view == "changed") and "page" or "changed"
    panel.search:SetText("")
    relayout()
  end)
  changedBtn.tip = { "Changed", "Only the settings you changed, page by page, each page with its Reset." }
  panel.changedBtn = changedBtn

  -- sidebar: groups that fold, pages with their changed count
  panel.navs = {}
  local nav = CreateFrame("Frame", nil, panel)
  nav:SetPoint("TOPLEFT", 12, -TOP)
  nav:SetSize(NAV_W - 12, 10)
  panel.foldable[#panel.foldable + 1] = nav
  local function layoutNav()
    local y = 0
    for _, g in ipairs(GROUPS) do
      g.head:ClearAllPoints()
      g.head:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, -y)
      g.head.chev:SetTexture(St.IconPath(folded[g[1]] and "chevron-right" or "chevron-down"))
      y = y + 24
      for _, b in ipairs(g.navs) do
        b:SetShown(not folded[g[1]])
        if not folded[g[1]] then
          b:ClearAllPoints()
          b:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, -y)
          y = y + 30
        end
      end
      y = y + 6
    end
  end
  for _, g in ipairs(GROUPS) do
    local head = CreateFrame("Button", nil, nav)
    head:SetSize(NAV_W - 20, 22)
    head.text = St.Font(head, 10, St.FAINT, "LEFT", "GameFontNormalSmall")
    head.text:SetPoint("LEFT", 6, 0)
    head.text:SetText(St.T(g[1]):upper())
    head.chev = St.Icon(head, "chevron-down", 9, St.FAINT)
    head.chev:SetPoint("RIGHT", -6, 0)
    head:SetScript("OnClick", function() folded[g[1]] = not folded[g[1]] layoutNav() end)
    g.head, g.navs = head, {}
    for _, key in ipairs(g[2]) do
      local info = PAGE_INFO[key]
      local b = St.Nav(nav, info[1], NAV_W - 20)
      b.icon = St.Icon(b, info[3], 13, St.DIM)
      b.icon:SetPoint("LEFT", 12, 0)
      b.text:ClearAllPoints()
      b.text:SetPoint("LEFT", 32, 0)
      b.text:SetPoint("RIGHT", -26, 0)
      b.count = St.Font(b, 10, St.GOLD, "RIGHT")
      b.count:SetPoint("RIGHT", -8, 0)
      b.key = key
      b:SetScript("OnClick", function()
        page, view = key, "page"
        panel.search:SetText("")
        panel.search:ClearFocus()
        relayout()
      end)
      g.navs[#g.navs + 1] = b
      panel.navs[#panel.navs + 1] = b
    end
  end
  layoutNav()
  local div = panel:CreateTexture(nil, "ARTWORK")
  div:SetWidth(1)
  div:SetPoint("TOPLEFT", NAV_W + 4, -TOP + 4)
  div:SetPoint("BOTTOMLEFT", NAV_W + 4, 18)
  div:SetColorTexture(1, 1, 1, 0.06)
  panel.foldable[#panel.foldable + 1] = div

  -- page heading, then the rows in a scrolling area
  local x = NAV_W + 22
  panel.kicker2 = St.Font(panel, 10, St.GOLD, "LEFT", "GameFontNormalSmall")
  panel.kicker2:SetPoint("TOPLEFT", x, -TOP)
  panel.pageTitle = St.Font(panel, 17, { 1, 1, 1 })
  panel.pageTitle:SetPoint("TOPLEFT", panel.kicker2, "BOTTOMLEFT", 0, -3)
  panel.pageNote = St.Font(panel, 11, St.FAINT)
  panel.pageNote:SetPoint("TOPLEFT", panel.pageTitle, "BOTTOMLEFT", 0, -4)
  local holder = CreateFrame("Frame", nil, panel)
  holder:SetAllPoints()
  panel.foldable[#panel.foldable + 1] = holder
  for _, f in ipairs({ panel.kicker2, panel.pageTitle, panel.pageNote }) do f:SetParent(holder) end
  local scroll = CreateFrame("ScrollFrame", nil, holder)
  scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -TOP - 62)
  scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -26, 22)
  panel.body = CreateFrame("Frame", nil, scroll)
  panel.body:SetSize(400, 1)
  scroll:SetScrollChild(panel.body)
  scroll:SetScript("OnSizeChanged", function(self, w) panel.body:SetWidth(w or self:GetWidth()) end)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local v = math.max(0, math.min(panel.maxScroll or 0, (self:GetVerticalScroll() or 0) - delta * 52))
    self:SetVerticalScroll(v)
    S.UpdateScrollBar()
  end)
  panel.scroll = scroll
  local sb = holder:CreateTexture(nil, "OVERLAY")
  sb:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\round")
  sb:SetWidth(4)
  sb:SetVertexColor(1, 1, 1, 0.18)
  panel.scrollBar = sb

  -- Advanced, folded at the bottom of a page
  local a = CreateFrame("Button", nil, panel.body)
  a:SetHeight(30)
  a.chev = St.Icon(a, "chevron-right", 10, St.GOLD)
  a.chev:SetPoint("LEFT", 4, 0)
  a.text = St.Font(a, 11, St.GOLD, "LEFT", "GameFontNormalSmall")
  a.text:SetPoint("LEFT", 20, 0)
  a.line = a:CreateTexture(nil, "ARTWORK")
  a.line:SetHeight(1)
  a.line:SetPoint("LEFT", a.text, "RIGHT", 10, 0)
  a.line:SetPoint("RIGHT")
  a.line:SetColorTexture(1, 1, 1, 0.08)
  a.Activate = function() openAdv[page] = not openAdv[page] S.Relayout() end
  a:SetScript("OnClick", a.Activate)
  a:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 0.92, 0.6) end)
  a:SetScript("OnLeave", function(self) self.text:SetTextColor(St.GOLD[1], St.GOLD[2], St.GOLD[3]) end)
  a.spec = { key = "_adv" }
  panel.advRow = a

  -- resize grip
  panel:SetResizable(true)
  if panel.SetResizeBounds then panel:SetResizeBounds(MIN_W, MIN_H, 1600, 1100) elseif panel.SetMinResize then panel:SetMinResize(MIN_W, MIN_H) end
  local grip = CreateFrame("Button", nil, panel)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -6, 6)
  for i = 0, 2 do
    local d = grip:CreateTexture(nil, "OVERLAY")
    d:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\round")
    d:SetSize(3, 3)
    d:SetPoint("BOTTOMRIGHT", -i * 5, 0)
    d:SetVertexColor(1, 1, 1, 0.3)
    local e = grip:CreateTexture(nil, "OVERLAY")
    e:SetTexture("Interface\\AddOns\\SwiftLeveler\\media\\round")
    e:SetSize(3, 3)
    e:SetPoint("BOTTOMRIGHT", 0, i * 5)
    e:SetVertexColor(1, 1, 1, 0.3)
  end
  grip:SetScript("OnMouseDown", function() panel:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function()
    panel:StopMovingOrSizing()
    SwiftLevelerDB.settingsSize = { math.floor(panel:GetWidth()), math.floor(panel:GetHeight()) }
    S.Relayout()
  end)
  panel.foldable[#panel.foldable + 1] = grip
  panel:HookScript("OnShow", function() C_Timer.After(0, function() if panel:IsShown() then S.Relayout() end end) end)
  panel:HookScript("OnHide", function() St.CloseMenu() end)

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
        local all = {}
        for _, g in ipairs(GROUPS) do for _, k in ipairs(g[2]) do all[#all + 1] = k end end
        local i = 1
        for k, pg in ipairs(all) do if pg == page then i = k end end
        i = i + (button == "PADRSHOULDER" and 1 or -1)
        if i < 1 then i = #all elseif i > #all then i = 1 end
        page, view, idx = all[i], "page", 0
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
  for _, r in ipairs(panel.rows) do
    local c = r.control
    if type(c) == "table" and c.Sync then c:Sync() end
  end
  for _, b in pairs(pageBuilt) do if b.preview and b.preview:IsShown() then b.preview:Sync() end end
  S.Relayout()
end

local function showBack(on)
  panel.back:SetShown(on)
  panel.logo:SetShown(not on) panel.word:SetShown(not on) panel.wordSub:SetShown(not on)
end

-- Open on a page ("basics", "quests", "route", "cards", "line", "screen", "classic", "items",
-- "group", "profiles", "bindings", "integrations", "about"). Old names still work.
local OLD = { look = "cards", quests = "more", route = "more", line = "more", screen = "more", classic = "more", items = "more", group = "more", bindings = "more", integrations = "more" }
function S.Toggle(which)
  if not panel then create() end
  which = which and (OLD[which] or which)
  if which and PAGE_INFO[which] then page, view = which, "page" end
  if panel:IsShown() and not which then panel:Hide() else
    if not panel:IsShown() and NS.Hub and NS.Hub.IsShown() then return S.OpenFrom(NS.Hub.Frame(), which) end
    if panel.search then panel.search:SetText("") end
    if panel.peek then setFolded(false) end
    if not (NS.Hub and NS.Hub.IsShown()) then panel.cameFrom = nil showBack(false) end
    relayout()
    S.Refresh() NS.FitToScreen(panel) panel:Show()
  end
end
-- From the Guides menu: Settings takes its place instead of opening beside it.
function S.OpenFrom(from, which)
  if not panel then create() end
  which = which and (OLD[which] or which)
  if which and PAGE_INFO[which] then page, view = which, "page" end
  if panel.search then panel.search:SetText("") end
  if panel.peek then setFolded(false) end
  panel.cameFrom = from
  showBack(true)
  relayout()
  S.Refresh()
  if from and from:IsShown() then St.Transition(from, panel, 1) else NS.FitToScreen(panel) panel:Show() end
end

function S.IsShown() return panel and panel:IsShown() end
function S.Frame() return panel end

function S.BackToGuides()
  local H = NS.Hub
  local hf = H.Ensure()
  panel.cameFrom = nil
  showBack(false)
  H.Refresh()
  St.Transition(panel, hf, -1)
end

S.Specs = function() if not next(specs) then buildSpecs() end return specs end
S.Layout = LAYOUT
S.PageInfo = PAGE_INFO
S.DefaultOf = defaultOf
S.CustomPages = S.CustomPages or {}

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
      if NS.Menus then NS.Menus.Main(mmb) else S.Toggle() end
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
    GameTooltip:AddLine("Right-click: menu (Settings, Quick settings, Pause...)", 1, 1, 1)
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
