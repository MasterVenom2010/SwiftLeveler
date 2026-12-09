# Swift Leveler: credits

- **Guide engine and leveling guides**: `Engine/` is Polestar's own guide engine and guide
  packs (Polestar 0.4.5, (c) The Polestar authors, https://github.com/fitzforge/polestar,
  GPL-3.0-only), copied by `tools/engine_import/vendor.py` with only its namespace, saved
  variables and global names changed so it runs inside Swift Leveler next to a Polestar
  install. The guides' data notices are in `LICENSE-POLESTAR-DATA`. Polestar's walking legs
  (made on Leffe's navigation maps under a permission given to Polestar's author) are left out.
- **The 3D arrow**: `media/arrow3d.tga` and `media/arrow3d-spec.tga` are Polestar's arrow sprite
  sheets (Polestar 0.4.5, GPL-3.0-only).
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
