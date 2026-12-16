# Test harness (Lua 5.1 via lupa, with the real QuestieDB data)

Needs: `pip install lupa cbor2`, and a copy of the QuestieDB addon folder at
`/mnt/user-data/uploads/AddOns/QuestieDB/` (stage it from the game's AddOns folder).

1. Build the data once: `python3 db.py` (writes db.pkl and keys.pkl here).
2. Copy the addon to where the smoke tests load it: `rm -rf /home/claude/build/SwiftLeveler && cp -r ../../SwiftLeveler /home/claude/build/`
3. Run from this folder: `python3 run5.py smoke56.lua` (each prints `... OK` at the end, or an error).

Main tests: smoke41 (cards), smoke54, smoke55, smoke56 (whole addon with engine, map Alt-click,
arrow, settings, RestedXP with a mock RXP), smoke57 (flights with RestedXP), smoke58 (dungeon briefing).
