import sys, os
NAV = sys.argv[1]; MAIN = sys.argv[2]
lic = open(os.path.join(os.environ.get("POLESTAR_SRC", "/mnt/user-data/uploads/AddOns"), "Polestar_Nav", "LICENSE"), encoding="utf-8").read()
gpl = lic[lic.index("                    GNU GENERAL PUBLIC LICENSE"):]
mod = """Swift Leveler's copy (SwiftLeveler_Nav, SwiftLeveler_Nav_EK, SwiftLeveler_Nav_Kalimdor)

These three folders are a modified copy of Polestar_Nav, Polestar_Nav_EK and
Polestar_Nav_Kalimdor 0.4.4.2 (https://github.com/fitzforge/polestar),
GPL-3.0-or-later. Changes by soul3ater_ for Swift Leveler, 2026-12-06:
the addons and their TOC files were renamed, the globals PolestarPathData,
PolestarNavChokepoints, Polestar_NavEngine and Polestar_NavCosts were renamed
to SwiftLevelerPathData, SwiftLevelerNavChokepoints, SwiftLeveler_NavEngine and
SwiftLeveler_NavCosts, the map parts' addon names were changed to match, and Routing/Path.lua reads
its safety policy from SwiftLeveler_NavPolicy (Policy.lua, written for Swift
Leveler) instead of Polestar's addon. Nothing else was changed. The original notice follows.

----------------------------------------------------------------------------

"""
for d in ["SwiftLeveler_Nav","SwiftLeveler_Nav_EK","SwiftLeveler_Nav_Kalimdor"]:
    open(os.path.join(NAV,d,"LICENSE"),"w",encoding="utf-8").write(mod + lic)
main = """Swift Leveler
Copyright (C) 2026 soul3ater_

This program is free software: you can redistribute it and/or modify it under
the terms of the GNU General Public License as published by the Free Software
Foundation, either version 3 of the License, or (at your option) any later
version.

This program is distributed in the hope that it will be useful, but WITHOUT
ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
FOR A PARTICULAR PURPOSE. See the GNU General Public License below for more
details.

The walking router and maps in SwiftLeveler_Nav, SwiftLeveler_Nav_EK and
SwiftLeveler_Nav_Kalimdor come from Polestar (GPL-3.0-or-later), whose router
started from Shortest Path Forever by Cillian Berragan; see their own LICENSE
files and CREDITS.md.

The download also carries Freedoom Arcade by petllama (the folders
FreedoomArcade and FreedoomArcade_E1 to FreedoomArcade_E4), unchanged, as
separate addons. They are not part of Swift Leveler and are not covered by
this license: their code is under the GNU GPL version 2 (FreedoomArcade/
LICENSE.txt) and the Freedoom game data under Freedoom's BSD license
(FreedoomArcade/FREEDOOM-COPYING.txt). Source: github.com/petllama/FreedoomArcade

"""
open(os.path.join(MAIN,"LICENSE"),"w",encoding="utf-8").write(main + gpl)
open(os.path.join(MAIN,"CREDITS.md"),"w",encoding="utf-8").write("""# Swift Leveler: credits

- **Quest, NPC, object and item data**: QuestieDB (a separate addon, required).
- **Walking routes**: the router and walking maps in `SwiftLeveler_Nav`,
  `SwiftLeveler_Nav_EK` and `SwiftLeveler_Nav_Kalimdor` are a lightly renamed copy of
  Polestar's Polestar_Nav (https://github.com/fitzforge/polestar, GPL-3.0-or-later).
  Polestar's router started from **Shortest Path Forever** by **Cillian Berragan**
  (https://github.com/cjber/shortest-path-forever), and the maps are built from
  **Leffe's** navigation maps. Full credits: `SwiftLeveler_Nav/CREDITS.md`.
- **Freedoom Arcade** by **petllama** (https://github.com/petllama/FreedoomArcade),
  version 0.3.0, shipped unchanged as the separate addons `FreedoomArcade` and
  `FreedoomArcade_E1` to `FreedoomArcade_E4`. Code: GNU GPL v2 (`FreedoomArcade/LICENSE.txt`,
  full source in that repository). Game data: **Freedoom** (https://freedoom.github.io),
  Copyright © 2001-2024 Contributors to the Freedoom project, BSD license
  (`FreedoomArcade/FREEDOOM-COPYING.txt`). Swift Leveler only opens it with `/sl freedoom`.
  Freedoom is not Doom; DOOM is a trademark of id Software, which has nothing to do with
  Freedoom, Freedoom Arcade or Swift Leveler. Neither petllama nor the Freedoom project
  endorse Swift Leveler.
- **Optional skins**: EllesmereUI's public skin API (nothing of EllesmereUI is included).
- **Optional map reveal**: Leatrix Maps' own setting (nothing of Leatrix is included).

Swift Leveler is GPL-3.0-or-later. See LICENSE.
""")
print("ok")
