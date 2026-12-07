# Swift Leveler

A smart leveling guide for WoW Forever. Instead of following a fixed, hand-written route, Swift Leveler works out your next step on the spot: which quest gives you the most XP for the time it takes, based on your level, where you're standing and what's in your quest log.

## Install

Copy these nine folders into `World of Warcraft/_forever_/Interface/AddOns`:

- `SwiftLeveler` (the addon)
- `SwiftLeveler_Nav`, `SwiftLeveler_Nav_EK`, `SwiftLeveler_Nav_Kalimdor` (walking routes; they load only when needed)
- `FreedoomArcade`, `FreedoomArcade_E1` to `FreedoomArcade_E4` (Freedoom Arcade by petllama, included unchanged under its own licenses; optional)

You also need **QuestieDB**. Restart the game after adding new folders.

## Staying up to date

Put **Update Swift Leveler.bat** (from this repository) in the same `AddOns` folder and double-click it whenever you want the newest version. It downloads Swift Leveler from GitHub and replaces its folders (and Freedoom Arcade's, if you have it). Then type `/reload` in game, or restart the game if new files were added. Swift Leveler also tells you in chat when a friend in your party or guild has a newer version.

## For developers

- `tests/check_syntax.py`: compiles every Lua file as Lua 5.1 and checks every TOC entry.
- `tests/nav_sim.py`: loads the real walking engine and maps outside the game and walks between places on both continents (`WALKS`, `FACTION`, `STYLE`, `SEED`).
- GitHub Actions run both on every push (**Checks**) and a large run for both factions and all route styles from the Actions tab (**Route simulation**).
- `tools/bundle_nav.py` rebuilds the Nav folders from a Polestar_Nav release (`POLESTAR_SRC=path/to/AddOns`).

## What it does

- **Picks up quests before going out.** It sends you to every worthwhile quest giver nearby (and hands in finished quests) before it sends you to the quest sites.
- **Only worthy quests.** Quests worth less than 5% of a level in XP, or slow for the XP they give, are left out. `/sl worthy 8` raises the bar to 8%. `/sl all` shows everything.
- **Line on the ground.** A glowing line runs along the ground in front of your character and curves toward your next stop, with the distance at the end. Prefer an arrow? `/sl guide arrow` (or `both`).
- **Glowing enemy markers.** Every enemy you still need is marked above its name plate: red crossed swords to kill, a gold bag to loot, with spinning light rays and your progress (like 2/12). Enemy name plates are set to show from farther away (`/sl far off` puts them back).
- **World map and minimap.** Your next stop glows on the world map with a moving dotted path from you to it, and your quest areas glow too. On the minimap, a pin marks the stop and sticks to the edge, pointing the way, when it's far off.
- **Auto accept and turn in.** It accepts the quests it would send you to and turns in finished ones. Hold **Shift** at an NPC to do it yourself.
- **Best reward.** When a quest offers a choice, it takes the upgrade for your class (stat weights per class, armor you can wear, compared with what you have on). If none is an upgrade, it takes the one that sells for the most.
- **Flight paths and Hearthstone.** When a flight or your Hearthstone gets you there faster than walking, the guide tells you to take it. It learns your flight paths each time you open a flight master's map.
- **Next zone.** When nothing worth doing is left near you, it names the zone with the most XP for your level and takes you there.
- **Danger check.** Quests in areas with enemies 3 or more levels above you are ranked lower and marked in red; 5 or more levels above, they're left out.
- **Train and repair.** At each new spell level it sends you to your class trainer, and when your gear is nearly broken it sends you to the nearest repair vendor.
- **Quest item button.** When the current quest needs an item used, a button shows it. Bind a key in Key Bindings, Swift Leveler. Shift-drag to move it.
- **Rare alerts.** A warning and sound when a rare enemy shows up nearby.
- **Settings window and minimap button.** Left-click the minimap button to show or hide the guide, right-click for settings, or type `/sl settings`.
- **Talent advice.** Each new talent point gets a suggestion from a leveling build for your class (Shadow for priests), and that talent glows green in your talent window.
- **Vendors.** Gray items are sold and your gear is repaired when you open a vendor. Hold Shift to skip it.
- **Flight timer.** A bar shows how long your flight has left (it learns each route the first time you fly it).
- **Bags and party.** A warning when your bags are almost full, and party members who also use Swift Leveler see when you're on the same quest.
- **Quest chains.** A quick quest that opens a chain of good quests counts the whole chain, so good chains aren't skipped.
- **Travel planner.** Flight paths, boats, zeppelins, the tram, your Hearthstone and mage or druid teleports, whichever mix is fastest.
- **Guides hub** (Guides button, Shift-click the minimap button, or `/sl guides`): class quests, reputation quests by faction, attunements and keys, Lookup (find any quest, NPC, item or object and go there), Dungeons with bosses, quests and rewards, Rares near your level, Professions (nearest trainers and what to craft next) and your talent plan.
- **Tooltips.** Enemies and items show which quest needs them, and gear shows whether it's an upgrade for you.
- **Helpers.** Instant quest text, faster auto loot, accepts summons and resurrections and invites from friends and guild (declining strangers, duels and guild invites is optional), a line back to your body when you die, the flight you need glows on the flight map, Hearthstone and target buttons, TomTom waypoints, and a notice when a newer version is out.
- **Looks.** Swift, Blizzard, Classic and Glass skins, Dusk, Night and Graphite colours, opacity and a compact guide. Settings has a search box.
- **Keys and gamepad.** Every action can be bound in Key Bindings, Swift Leveler, including from a gamepad.
- **Languages.** Window labels in English, German, French, Spanish, Portuguese, Russian, Korean and Chinese.
- **Walking paths.** It learns the paths you walk and where you cross from zone to zone, and bends the line along them instead of straight over mountains. It gets better the more you play. With Shortest Path Forever installed, it can hand that addon the walking route instead.
- **Profession guides.** Step-by-step recipe routes 1-300 for Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Cooking and First Aid, and where to gather for Herbalism, Mining, Skinning and Fishing. The right recipe is picked when you open the profession window.
- **Mounts and pets.** Where to buy or earn each one for your faction.
- **Explore.** Areas of your zone you haven't uncovered, as a tour.
- **Rare drops.** What you've seen each rare drop, on the Rares page and its tooltip.
- **Community guides.** Other addons can add guides with `SwiftLevelerAPI.RegisterGuide{ name = ..., quests = {...} }` or `points = {{ map = 1413, x = 52, y = 30, text = "..." }}`.
- **Maps.** Quest givers and turn-ins on the world map (and optionally the minimap); optional flight masters, inns, dungeon entrances, rares and treasure; coordinates and the zone's level range on the world map. Click a map icon to be guided there.
- **Rares and treasure.** When you last saw each rare, and treasure chests in your zone.
- **Lookup** also finds zones, dungeons, guides, mounts and rares.
- **Gear by spec.** Upgrade advice and reward picks use stat weights for your spec, worked out from your talents. Turn-in steps say which reward to take.
- **More helpers.** Skips talk with only one choice, hides combat error spam, releases right away in battlegrounds, and can repair from the guild bank.
- **Window.** Standard or transparent style, width, font, border and header toggles, reduced motion.
- **Guide tabs.** Up to six guides stay open as tabs above the guide window. Right-click a tab to close it.
- **Bug reports and recorder.** The ! button (or `/sl report`) makes a report to copy. The recorder times your steps on your computer; the planner uses those times, and `/sl stats` shows them.
- **Gamepad.** The hub and settings work with the D-pad, A, B, LB/RB and Y.
- **Real walking routes.** With Polestar installed, Swift Leveler asks Polestar's walking router (Polestar_Nav, GPL-3.0) for routes over the real ground: town gates, caves, bridges and lifts. The ground line and minimap trail follow them. Nothing of Polestar's is copied; it has to be installed.
- **Swift routes.** The planner plays through leveling on the real map in the background and saves every step as a fixed route you follow in order: 1-60 for your race, or the next 10 levels from where you are (`/sl route`, `/sl route here`).
- **EllesmereUI.** With EllesmereUI installed, Swift Leveler's windows use its theme, accent colour and font (through EllesmereUI's skinning API).
- **Unexplored map areas.** Switches on Leatrix Maps' reveal when you have it; otherwise shows areas your other characters have explored.
- **Goals that tick off by themselves** in guides made of places: kill so many, loot so many, visit the trainer, reach a skill, a reputation, an amount of gold or a level. Community guides can use them too.
- **Quest hubs, one giver at a time.** The guide shows what to pick up and turn in at this giver, which giver of the hub you're at, and a progress bar for the step.
- **Mount and pet guides, step by step:** reach the level, learn riding, then buy it (or farm it).
- **Gamepad in the guide window:** bind "Control the guide window with the gamepad" in Key Bindings.
- **Better Swift routes:** each route is played through several ways and the fastest is kept.
- **XP rate.** After a couple of minutes it shows your XP per hour and how long until you level.
- **Dungeons tab.** Click **Dungeons** in the guide window (or type `/sl dungeons`), pick a dungeon, and Swift Leveler takes you to every quest giver for it, nearest first, then to the entrance. Covers WoW Forever's new dungeons too.
- **Your pick comes first.** Click a quest in your quest log (or in the quest tracker) and Swift Leveler guides you to that quest until you turn it in, then goes back to the best route. Click **Best route** (or type `/sl best`) to go back sooner.
- **Re-plans by itself.** Wander off, die, or grind a bit, and the next step updates.
- **New WoW Forever quests.** It reads the quest data from QuestieDB, so it covers WoW Forever's new quests as QuestieDB adds them.
- Skips holiday quests, profession quests, repeatable quests, and quests with elite enemies (`/sl elite off` to include elite quests).

- **Alts.** Every character you log in: level, rested XP worked out to now, gold, where it is, professions and its next step (`/sl alts`).
- **Boat and zeppelin times.** Learned from your trips and shared with guild and party members using Swift Leveler; the guide says when the next one leaves, and warns you 30 seconds before (`/sl travel`).
- **Gear near you.** Quest rewards around your level that are upgrades for your spec, best first; click one to go get it. When a reward or loot is an upgrade, a button offers to put it on. Auctionator prices are used when you have it (`/sl gear`).
- **Zone route.** Follow the usual zone order for your faction while the guide still picks the best quests in those zones (`/sl zones`).
- **Names in your language.** Quest and NPC names the game shows you are kept and used by the guide.
- **Share and import.** `/sl share` gives your quest times to paste on GitHub or send a friend; `/sl import` takes shared times or a community guide.
- **Warnings.** Before selling or deleting an item a quest still needs, the time left on timed quests, and the 5 instances an hour limit. The guide shows the XP waiting in finished quests.
- **Wyvern Run.** A small game for long flights (`/sl play`).
- **Gear scores your way.** From ForeverLevelingBiS when it's installed (its own weights and spec), or from a Pawn scale you import (`/sl pawn`), or Swift Leveler's weights for your spec. Pick in the Gear page.
- **Quest items glow in your bags.** Items a quest needs, items that start a quest, and the item the current step uses, in the game's bags and in Baganator. Swift Leveler also gives Baganator upgrade arrows when ForeverLevelingBiS isn't there.
- **Quest tracker.** Your quests in the order the guide will do them, with what's left and how far (`/sl tracker`, off by default).
- **Zone banner.** Entering a zone shows its levels, your quests there and what the zone route says.
- **Your race's written route.** Worked out once on its own in the background, ready in Guides.
- **Flight paths you still need.** Every flight master is known, so when one of your faction is close and you don't have its flight path, the guide sends you to it.
- **Shopping** (`/sl shopping`). Items your quests need that you could buy at the auction house (with Auctionator prices), and the materials for your next profession steps, made into an Auctionator shopping list with one click.
- **Restocking.** At a vendor, a button to buy the best food and drink for your level (and arrows or bullets for hunters). Out in the world, a note when you're low near an inn.
- **Party panel.** Party members using Swift Leveler: level, what they're doing and how many quests you share.
- **Dungeon runs.** Time and XP of every run, on the Stats page.
- **Settings profiles.** Save and load sets of settings on the Alts page, or `/sl profile save NAME` and `/sl profile load NAME`.
- **More.** Finished quests' XP shown on the XP bar, a disenchant button for enchanters, the names of new spells at your trainer when you level, banks, auction houses and mailboxes on the map, a skull on quest mobs you target (off by default), and `/sl keys` for quick key binding.
- **Guides from real play.** Your leveling is recorded as you go (quests taken, turned in, zones walked into; abandoned quests left out). Save it as a guide for your race in the Guides page, share it with `/sl share guide`, and friends paste it in `/sl import`. Guides that ship with Swift Leveler show there too.
- **Freedoom Arcade included.** [Freedoom Arcade](https://github.com/petllama/FreedoomArcade) by petllama comes in the download as its own five addon folders, unchanged, under its own licenses (GPL v2 for the code, BSD for the Freedoom data). `/sl freedoom` opens it on long flights. Freedoom is a free game; it is not Doom and is not made or endorsed by id Software, and neither petllama nor the Freedoom project made or endorse Swift Leveler.
- **Zone pictures.** The zone banner shows a strip of the game's own map picture for the zone.
- **Works on any screen and UI.** The ground line is drawn on the game's 3D view, so it fits any resolution, ultrawide and 4K screens, any UI scale, and UI addons (ElvUI, EllesmereUI and others). It follows your field of view and over-the-shoulder camera. If it sits too high or low for your camera, use Settings > Line height or `/sl tilt`. Windows that end up off screen come back on their own.
- **Only the quests worth taking.** Auto accept takes only quests on the guide, the fastest ones for your level. Anything else you can still accept yourself.
- **Drop what isn't worth it.** Quests that went gray or give little XP and lead nowhere are listed at login and on level up to drop in one click (`/sl cleanup`), or dropped by themselves if you turn that on. Finished quests, class quests and quests you choose to keep are never dropped.
- **Plain objectives.** The guide window says Kill, Loot or Use, how many are left, and ticks off what's done. Reaching the quest area shows what to do there in the middle of the screen.
- **Caves.** A quest spot inside a cave is reached through the cave's entrance, not over the hill on top of it.
- **Rewards.** Hover a quest in Lookup to see its reward items, XP and level; the guide window shows the current quest's rewards, upgrades marked.
- **Quiet at the objectives.** Once you reach the area of a quest's mobs or items, the ground line goes away and only the marked targets show. It comes back when you leave the area.
- **Setup check.** At login Swift Leveler switches on what it needs (QuestieDB, the walking-route folders, enemy name plates for the quest-mob markers) and warns about addons that get in the way: another leveling guide such as Polestar, a second quest auto-accepter such as Leatrix Plus, Questie on this client, or the old Wayfinder Forever. Each comes with a one-click fix. `/sl check` shows it again.
- **Addon drawer.** Swift Leveler is in the game's addon menu by the minimap.

## Requires

**QuestieDB** (the quest database that Questie uses). Questie itself is not needed.

## Commands

| Command | What it does |
|---|---|
| `/sl` | Show or hide the guide |
| `/sl settings` | Open the settings window |
| `/sl guides` | Open the hub: guides, Lookup, dungeons, rares, professions, talents |
| `/sl lookup name` | Find a quest, NPC, item or object and go there |
| `/sl undo` | Take back the last skip |
| `/sl report` | A bug report to copy |
| `/sl route` | Work out a fixed 1-60 route for your race (`/sl route here`: the next 10 levels) |
| `/sl stats` | Your recorded step times and XP per hour |
| `/sl paths` | How much walking the addon has learned |
| `/sl skip` | Skip the current quest (the Skip button does the same) |
| `/sl dungeons` | Open the Dungeons list |
| `/sl best` | Stop following the quest you picked and go back to the best route |
| `/sl unskip` | Bring back every skipped quest |
| `/sl worthy 5` | Only quests worth at least 5% of a level |
| `/sl all` | Show every quest |
| `/sl auto on` or `off` | Auto accept and turn in |
| `/sl elite on` or `off` | Skip quests with elite enemies |
| `/sl markers on` or `off` | Glowing markers over enemies to kill or loot |
| `/sl markersize 1.5` | Make the enemy markers bigger or smaller |
| `/sl far on` or `off` | Show enemy name plates from farther away |
| `/sl map on` or `off` | Markers on the world map and minimap |
| `/sl guide line`, `arrow` or `both` | Line on the ground, the arrow, or both |
| `/sl pin on` or `off` | Also set the game's map pin |
| `/sl lock` or `unlock` | Lock the windows or let them be dragged |
| `/sl scale 0.8` | Resize |
| `/sl record` | What has been recorded of your leveling so far |
| `/sl share guide` | Share your recorded guide as text |
| `/sl import` | Paste a shared guide or times |
| `/sl freedoom` | Play Freedoom Arcade |
| `/sl cleanup` | Quests not worth it any more, to drop in one click |
| `/sl check` | Switch on what Swift Leveler needs and list addons that get in the way |
| `/sl why` | Why the ground line isn't showing |
| `/sl tilt 8` | Move the ground line up (or down with a minus number) to fit your camera |
| `/sl scale auto` | Window size follows your screen again |
| `/sl reset` | Move the windows back to the default spot |

## Limits

- Walking is measured in straight lines, so it doesn't know about mountains, walls or rivers. Flight paths count once you've opened each flight master's map.
- Quest data comes from QuestieDB. If QuestieDB is missing a new quest or has a wrong spot, Swift Leveler will too.
- Your position is hidden in dungeons, so the guide pauses there.
- Addons can't draw inside the 3D world, so the ground line is drawn on the screen as if your camera is behind your character. It lines up best with the camera behind you; if you swing the camera around with the left mouse button, the line points the way your character faces, not the camera.

Swift Leveler is a free, unofficial fan addon. It is not made or endorsed by Blizzard.
