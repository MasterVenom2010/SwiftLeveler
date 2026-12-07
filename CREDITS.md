
## Spawn heights (SwiftLeveler/Heights.lua)

The heights of quest givers, quest enders, quest creatures and quest objects come from the
CMaNGOS classic database (https://github.com/cmangos/classic-db, GPL-3.0). Only the spawn
positions and heights are used, as facts, so the arrow knows which floor a target stands on.
Rebuild with `tools/heights/parse.py` and `tools/heights/build.py` (see their headers).
