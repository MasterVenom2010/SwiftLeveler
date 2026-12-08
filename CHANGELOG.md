# Next version (not released yet)

## Ground line: static styles
- Settings → Route & line → **Line** now has four more looks that stay fixed on the ground from you to the stop, instead of arrows that move with you:
  **Breadcrumbs** (glowing dots every 3 yd), **Trail** (one solid painted line), **Light wave** (fixed arrows with a light running toward the stop) and **Beacons** (a thin dotted line with a beam of light at the next turn).
- They follow the walking route (floors and heights included), go out behind you as you pass them and fade at the far end. **Arrows** and **Dots** work as before.

## Ground line accuracy
- **Ground heights**: every arrow, dot and mark sits on the ground under it (read from the walking maps), so the line follows hills, stairs and ramps instead of floating or sinking between corners.
- **Exact ground line, two-point**: the hidden waypoint now alternates between a spot about 12 yd ahead and one 20+ yd ahead. The far one sets the camera's turn and tilt, the near one its real distance (walls and slopes pull the camera in closer than your zoom).
- **/sl calibrate** (Settings → Route & line → Line fit → Calibrate...): rings at your feet and 10 and 20 yd ahead; Lower/Higher and Closer/Farther until they sit on the ground. Used wherever the game's marker can't measure the camera.
- **/sl linecheck** (Line fit → Check accuracy): shows the game's own waypoint marker with a cyan ring where the line thinks it is, and the gap in pixels.
- The **!** report and /sl why say whether the exact line is reading the game's marker and how far off the line was.
- Ground heights are smoothed along the line (no more zigzag where the walking maps step up and down a little), and your own height is eased so the line doesn't hop.
- Static styles: when you're off to the side of the route, a short link runs from your feet to the line ahead instead of the line starting off to one side.
- Static styles: no more doubling back. They wait for the real walk (a straight line meanwhile, not the rough first guess), and out-and-back loops in the walk are cut where the walking maps say the straight way is walkable.
- The camera height follows your race (a Tauren's camera sits higher than a Gnome's) and goes up on a mount, so the line lines up with the ground for every character.
- The static styles reach 60 yd only while the game's marker shows the line is accurate; 45 yd once you've calibrated it; otherwise 30 yd, so the far end is never visibly off.

# Swift Leveler 2.7.5

**After updating, quit and restart the game once** (this version adds new files).

## Quest tracker (replaces Questie's)
- **Your guide** on top: the step you're on (in red) and the next steps, in the same order as the guide window.
- Below it: **Hand in now**, **Here**, **This zone**, other zones and gray quests (folded).
- Every quest shows only what's left, with its distance and a small arrow that turns as you do.
- Click a quest or an objective: the world map opens with a red **"Go here"** pin on the nearest spot and red dots on every other one, and the arrow points there.
- Shift-click links a quest; right-click to follow, skip, open in the quest log or abandon.
- Quest item buttons beside quests that need an item used.
- Bigger, bold text (Small / Normal / Large in Settings → Screen & maps).
- Questie's own tracker is switched off while this one is on (it asks to reload once) and comes back if you turn this one off.

## Guide window
- One plain, yellow sentence says what to do now: "Kill Bristleback Geomancers (8 more).", "Click the Locked ball and chain to rescue Drull.", "Talk to Krusk to hand it in."
- Then the checklist, the quest's own words and one small line: step, part of the chain, where to hand it in.
- A big red glowing **!** (or **?** to hand in) over the quest giver you're heading to.
- A quest you follow on another continent gets its spot and the boat, zeppelin or flight to get there.
- No more Hearthstone suggestion when you're already home.

## Ground arrow
- Knows which floor you're on in cities, caves and buildings: ramps and stairs over other floors, spiral stairs, lifts ("Take the lift up"), drops ("Jump down here"), "Go up in 20 yd" / "It's upstairs".
- A new walk is worked out when you end up on another floor (a roof, a ledge, a fall).
- The line starts at your feet and no longer hooks back to a corner beside or behind you.
- Getting out of Orgrimmar and Thunder Bluff is much smoother (in our route simulation: arrow swings down from 2,966 to 117).

## Leveling
- **Grind spots**: when quests run short, the guide suggests the best mobs nearby with XP per hour and time to your next level (`/sl grind`, or the Grind spots page).
- **XP per hour** by zone and by hub on the Stats page; the guide window says how this session compares with your usual pace.
- Quests with no known spot learn one from where you make progress.
- Class quests (pets, spells, class items) come up as soon as you can take them.

## Import a guide (a second option next to our own)
- Guides page → **Import a guide**: paste a guide from a website (Guidelime, RestedXP-style text or plain steps) and follow it step by step.
- Imported guides fold into one row, have a search box, a right-click menu (Follow / Rename / Delete) and "Delete all".
- Guide files: put them in a "Swift Leveler Guides" folder and run the "Add my guides" helper from the GitHub page (CurseForge doesn't allow helper programs in addon files).

## Also
- Quick setup for new players (3 questions and a short tour; `/sl quicksetup`).
- New key bindings: show the current step on the map, fold the tracker, go to the best grind spot.
- The **!** report includes what the guide and the arrow were doing; `/sl perf` shows what the addon costs.
- Lookup: results with no spot of their own lead to a related one (same name, vendor, reward quest).
- Tracker words in German, French, Spanish, Portuguese and Russian.
- Freedoom Arcade by petllama is no longer bundled; it's its own addon on CurseForge (`/sl freedoom` still opens it if installed).

## Install
Unzip into `World of Warcraft/_forever_/Interface/AddOns` (4 folders: SwiftLeveler and the three SwiftLeveler_Nav folders). Needs **QuestieDB**. Type `/sl` in game.
