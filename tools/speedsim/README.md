# Speed-route simulator

Finds a fast whole leveling route offline and writes it as guide data for Swift Leveler
(`SwiftLeveler/SpeedRouteData.lua`). Our own code; the method (play many complete routes
through on a time model and keep the fastest) follows public descriptions of route simulation
and public speedrunning practice. No other addon's code or guides are used.

1. `maps.json`: every map's place in the world and the flight points, from the game itself
   (`/sl mapdump`, then `/reload`; read from `SavedVariables/SwiftLeveler.lua`).
2. `data.py`: the quests a race can do (QuestieDB extract), with givers, objectives, spawns
   and XP. WoW Forever quests the XP table lacks get the typical XP of their level (flagged).
3. `sim.py`: the time model (walking, fighting, drops, flights, zeppelins, Hearthstone, mount
   at 40, quest XP falloff, quest log limit) and the route builder.
4. `tune.py`: searches the route-building rules (many routes per round, keeps the fastest).
5. `export.py` + `make_data.py`: writes the best route as `SpeedRouteData.lua`.

The hours are the model's estimate. Checked against real play recorded by Swift Leveler
(Hillsbrad, level 20s: 8-13k XP/hour real, about 11k in the model).

Generated files (`quests*.json`, `*.pkl`, logs) are not kept in the repo.
