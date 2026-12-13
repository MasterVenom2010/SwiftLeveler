# Next version (not released yet)

### Speed routes for every race
- Inside a dungeon the guide switches to what you can do in there, by itself: your quests' kills, loot and objects inside, hand-ins inside, and quests you can pick up inside (also from items that drop there). It says what it found when you enter, and goes back to your guide when you leave. Setting: Quests > "Guide me inside dungeons".
- A quest giver's quests are handled together: talking to a giver checks everything they really offer you, and standing at one without getting a quest leaves all of their quests for now (it used to send you back to the same giver for the next one). A quest missed at two different levels is left out for good.
- Skipping a quest that's in your log now lasts until your next level (it used to be for good, so quests in your log quietly stopped being guided). Old skips of quests in your log are lifted once, with a note in chat.
- No more errors from values the game hides in combat (AFK, dead, taxi, attackable checks and quest tooltips).
- A quest you already have is never offered again, also when the server has it under its own quest ID: it's matched by name, and the guide takes you straight to doing it.
- Wisp: stays close in front of you when no walking route is known (no more flying through walls); walks indoors are no longer shortened through walls.
- Quests are now suggested up to 2 levels above you (was 3), so no more red quests. Change it under Settings > Quests > "Quests above your level".
- A planned 1-60 route for every race on both factions: Human, Dwarf, Gnome, Night Elf, Orc, Troll, Tauren and Undead. Quest givers are now checked against your faction.
- Each route knows when it expects you to reach each level, so the card window can say how you're doing against the plan.

### Time and pace
- The card window's last line: time to the next level, time to 60, and how far ahead of or behind the plan you are.
- Plan a session (··· menu, or /sl session 60): say how long you can play, and the guide sends you to the nearest inn in time to log out rested.
- Your last session's summary at login and on the Home page: time, XP, XP an hour, quests, levels and your best zone.

### Never in the way
- No more "blocked action" error when the guide window shows or hides during a fight: it now waits until combat ends.
- Every per-frame job runs safely: an error is noted once (and kept for /sl report) instead of flooding the screen, and a job that takes too long each frame backs off on its own.
- Values the game hides in combat no longer cause errors anywhere.
- /sl check (or About > Check my setup) checks quest data, maps, walking maps, your race's route, errors, frame times and clashes with other addons. It also runs quietly at login and only speaks up about a problem.

### Help on each quest
- On the world map, a glow on every spawn of your quest's mobs and objects: the brightest spots are the busiest (Settings > Maps & markers).
- On the card: which item to use, when your quest is in a cave, and warnings for elite enemies or enemies well above your level.

### Groups and dungeons
- Your group on the card window: each member's level and the quest they're on, marked when it's the same as yours.
- Follow the group leader (Settings > Group & social): you do the quest your leader is on when you have it too.
- Dungeon pages list bosses in the order you usually meet them, with the quests that need each, and what to loot inside for your quests.
- Inside a dungeon, a card shows your quests there, the next boss they need, and when they're all done so you can leave.

### Looks and languages
- Colour-blind safe colours for the step kinds (Settings > Card window > Colours) and a text size setting.
- A short tour of the card window after the setup, from About or the ··· menu, or /sl tour.
- The card window, menus and Settings' pages and main options in German, French, Spanish, Portuguese, Russian, Korean, Chinese (simplified and traditional) and Italian.

### New look: cards
- One window instead of two: the step you're on as a big card with a progress ring, the next three steps as small cards under it, and the rest of your quest log below that.
- Your log is sorted with finished quests first, then nearest. Click one to go to it, shift-click to link it, right-click for more.
- The separate quest tracker on the right is folded into the cards. Questie's tracker stays hidden.
- The quest item button sits beside the card window.
- Settings > Look > Layout switches back to the classic window and tracker.

### Menus and settings, all new
- Settings: pages in four groups that fold (Guiding, Look, Quality of life, Setup), each page with a count of what you changed. Sections on every page, with a Reset when something in it is changed.
- Sliders, colours, dropdowns and key bindings in Settings, not just switches. A switch's own options show under it only while it's on.
- Live previews on the Card window and Line & arrow pages. Presets for the card window as picture cards.
- Search that drops a list as you type: go straight to a page or a setting (it lights up), "See all results", or "Did you mean" when nothing matches.
- Changed: every setting you changed, page by page, each with its Reset. Undo takes back the last change. Reset this page, Reset all.
- The window can be resized from its corner, has its own size, a Reload UI button, and Peek to fold it out of the way. NEW marks on new settings.
- Profiles page: profiles as cards, Use / Copy / Rename / Delete, use one for this character or for every character of your class. Share a profile as a line of text with the parts you tick; paste someone's to see what it changes, then use it or save it as a new profile, with Undo.
- Move frames: a box over every Swift Leveler window, with a grid, snapping to the screen's middle and to each other, Shift-drag on one line, arrow keys to nudge, Revert and Reset all.
- Integrations page with only the addons you have. Key bindings page. About page with What's new, setup, report and commands.
- Guides menu: a Home page with a Continue card (your guide, the step you're on, progress), guides suggested for you with why, favourites (right-click a guide) and recent guides. Icons and counts beside the pages.
- The ··· menu (card window, minimap right-click, floating button): Compact, Transparent, Lock, Pause the guide, All steps, Hand in finished quests (n), Clean up quest log (n), Nearby services, Reopen closed tab, Quick settings, Move frames, Report, Reset guide progress.
- Quick settings: lock, card background, the way, auto accept and turn in, map pins, in a small window.
- Guide tabs as pills on the card window, and a card when another open tab's place is close by.
- Pause: no line, arrow or quest automation until you go on (/sl pause).
- Setup in six steps for a new character, a What's new window after updates, a floating button (off by default), a Swift Leveler button in the game menu (Esc), and a command box for the gamepad.
- Our own icon set throughout.
### New Guides menu and Settings
- Both windows use the card look: rounded dark panels, gold accents, a sidebar with the selected page marked.
- Settings: every option is a row with a short explanation and a switch; choices are side-by-side buttons. Essentials has the few things most players change.
- Rarely changed options sit under "Advanced" at the bottom of each page. Search still finds every setting.
- Guides menu: each entry is its own card that lights up under the mouse; the page you're on is the window title.

## Speed route (Undead, levels 1-60)
- Guides page → **Speed route**: a whole route from 1 to 60 for Undead, found by Swift Leveler's own route simulator. It plays many complete routes through on the real map (walking, fights, drops, flights, zeppelins, Hearthstone, mount at 40) and keeps the fastest: 839 quests, including WoW Forever's Riverglades and Mount Hyjal.
- About 178 hours to 60 in the model (an estimate, not a measured time; close to the real pace Swift Leveler recorded in Hillsbrad).
- Followed automatically from the part for your level (on login and at every level-up it keeps up with you); the guide window and tracker name the part you're in, e.g. **Speed route · Hillsbrad Foothills (26-28)**.
- Best route (or another guide) turns it off until you pick Speed route again on the Guides page; Settings → Route & line → **Follow the speed route** turns it off for good. Steps you can't do are passed over, and the live planner takes over when the route ends.
- New: `/sl mapdump` saves every map's place in the world and the flight points from the game, for building routes.

## Guide styles
- Settings → Route & line → **Line** now offers, next to the original **Arrows**:
  **Wisp** (a glowing orb floats ahead of you along the way and waits when you stop), **Compass** (a ring at your feet with an arrowhead pointing the way), **Next turn** (a short stub ahead and a big arrow painted at the next turn, with "Turn left · 24 yd"), **Footprints** (glowing footprints along the next 14 yd, a light stepping along them) and **Comet** (every few seconds a streak runs along the way to the stop).
- The Wisp glides through the world on its own (eased, never faster than a run) instead of hopping from mark to mark, bobs gently, and stays with you when you're far off to the side of the route.
- Steadier for every style: your place along the route moves smoothly instead of a mark at a time, and the exact camera eases its readings in and out instead of snapping (no jolt when the game's marker comes into or goes out of view).
- **Edge pointer** (on by default): when the way on is behind you or off screen, an arrow at the edge of the view points to it. Works with every style.
- They follow the walking route, with the ground's height under every mark; when you're off to the side of the route, they join it from your feet.

## Ground line accuracy
- **Ground heights**: every arrow, dot and mark sits on the ground under it (read from the walking maps), so the line follows hills, stairs and ramps instead of floating or sinking between corners.
- **Exact ground line, two-point**: the hidden waypoint now alternates between a spot about 12 yd ahead and one 20+ yd ahead. The far one sets the camera's turn and tilt, the near one its real distance (walls and slopes pull the camera in closer than your zoom).
- **/sl calibrate** (Settings → Route & line → Line fit → Calibrate...): rings at your feet and 10 and 20 yd ahead; Lower/Higher and Closer/Farther until they sit on the ground. Used wherever the game's marker can't measure the camera.
- **/sl linecheck** (Line fit → Check accuracy): shows the game's own waypoint marker with a cyan ring where the line thinks it is, and the gap in pixels.
- The **!** report and /sl why say whether the exact line is reading the game's marker and how far off the line was.
- Ground heights are smoothed along the line (no more zigzag where the walking maps step up and down a little), and your own height is eased so the line doesn't hop.
- The camera height follows your race (a Tauren's camera sits higher than a Gnome's) and goes up on a mount, so the line lines up with the ground for every character.
- The Comet reaches 60 yd only while the game's marker shows the line is accurate; 45 yd once you've calibrated it; otherwise 30 yd, so the far end is never visibly off. Route styles wait for the real walk (not the rough first guess) and skip out-and-back loops where the straight way is walkable.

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
