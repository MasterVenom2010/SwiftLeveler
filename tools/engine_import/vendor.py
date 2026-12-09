"""Build Swift Leveler's guide engine (SwiftLeveler/Engine/) from Polestar's own files.

Polestar (c) The Polestar authors, GPL-3.0-only, https://github.com/fitzforge/polestar.
Its engine files are copied as they are, with only these changes so the copy runs inside
Swift Leveler on its own, side by side with a Polestar install, never touching it:
  - every file's `local ADDON, ns = ...` takes Swift Leveler's own engine table instead
    (SwiftLevelerEngineNS), and the global `Polestar` becomes `SwiftLevelerEngine`;
  - the saved variables PolestarDB / PolestarCharDB / PolestarLanguage(Early) become
    SwiftLevelerEngineDB / SwiftLevelerEngineCharDB / SwiftLevelerEngineLanguage(Early);
  - the guide packs (Polestar_Guides, and its _Alliance / _Horde parts) are built in: their
    parts run from inside Swift Leveler when the engine asks for them (Data.Pack), and the
    engine loads no other addon.
Usage: vendor.py <Polestar dir> <Polestar_Guides dir> <Polestar_Guides_Horde dir> <Polestar_Guides_Alliance dir> <out dir>
"""
import sys, os, re, shutil

PS, PG, PGH, PGA, OUT = sys.argv[1:6]
CORE = ["Init", "Compat", "Data", "LuaChunks", "Names", "Hooks", "GuideTexts", "Locale",
        "Profiles", "Guides", "LegacySteps", "Levels", "Import", "Search", "FieldRoute", "Engine",
        "Materials", "KindCraft", "Gather", "GatherData", "NodeData", "RoutePlan", "ClassTrainers",
        "ClassQuestList", "RouteLevels", "ProfessionTrainers", "Closes", "Unlocks", "Pause", "KindDungeon"]

HEADER = ("-- Swift Leveler's guide engine: this file is Polestar's own (Core/%s.lua, Polestar %s),\n"
          "-- (c) The Polestar authors, GPL-3.0-only, https://github.com/fitzforge/polestar.\n"
          "-- Copied by tools/engine_import/vendor.py; changed only to run inside Swift Leveler on its own\n"
          "-- (its namespace, saved variables and global renamed). See LICENSE-POLESTAR and CREDITS.md.\n\n")

def version():
    m = re.search(r"## Version:\s*(\S+)", open(os.path.join(PS, "Polestar.toc"), encoding="utf-8").read())
    return m.group(1) if m else "?"
VER = version()

NS_LINE = re.compile(r"^local (ADDON|_), ns = \.\.\.\s*$", re.M)
def rename(src):
    src = NS_LINE.sub(lambda m: 'local %s, ns = "SwiftLeveler", SwiftLevelerEngineNS' % m.group(1), src, count=1)
    src = re.sub(r"^Polestar = ns\s*$", "SwiftLevelerEngine = ns", src, flags=re.M)
    src = re.sub(r"\bPolestarCharDB\b", "SwiftLevelerEngineCharDB", src)
    src = re.sub(r"\bPolestarDB\b", "SwiftLevelerEngineDB", src)
    src = re.sub(r"\bPolestarLanguageEarly\b", "SwiftLevelerEngineLanguageEarly", src)
    src = re.sub(r"\bPolestarLanguage\b", "SwiftLevelerEngineLanguage", src)
    src = re.sub(r"\bPolestarClientInfo\b", "SwiftLevelerEngineClientInfo", src)
    # named frames and API caller ids: never the same names as a Polestar install's
    src = src.replace('"PolestarUIParent"', '"SwiftLevelerEngineUIParent"').replace('"PolestarProfileKey"', '"SwiftLevelerEngineProfileKey"')
    src = src.replace('local CALLER = "Polestar"', 'local CALLER = "SwiftLeveler"')
    return src

PATCH_PACK = '''function Data.Pack(name)
	-- Swift Leveler: the guide packs are built in (Engine/Packs*.lua); no other addon loads.
	if type(name) == "string" and SwiftLevelerEngineParts then
		local part = SwiftLevelerEngineParts[name]
		if part then
			SwiftLevelerEngineParts[name] = nil
			state[name] = { loaded = true }
			part(name, {})
			return true
		elseif state[name] and state[name].loaded then
			return true
		end
		state[name] = { loaded = false, reason = "missing" }
		return false, "missing"
	end
'''

os.makedirs(OUT, exist_ok=True)
files = []
with open(os.path.join(OUT, "Boot.lua"), "w", encoding="utf-8") as f:
    f.write("-- Swift Leveler's guide engine: its own namespace, kept apart from Swift Leveler's and from Polestar's.\n"
            "SwiftLevelerEngineNS = SwiftLevelerEngineNS or {}\nSwiftLevelerEngineParts = SwiftLevelerEngineParts or {}\n")
files.append("Boot.lua")
for name in CORE:
    src = open(os.path.join(PS, "Core", name + ".lua"), encoding="utf-8").read()
    src = rename(src)
    if name == "Init":
        old = "function ns.Print(...)\n"
        assert src.count(old) == 1
        src = src.replace(old, old + "\t-- Swift Leveler: the engine runs quietly (its own lines in chat only with /sl enginedebug)\n\tif not ns.verbose then return end\n", 1)
    if name == "Guides":
        old = 'ns.RegisterEvent("ADDON_LOADED", function(_, name)\n\tloadingRefused = nil\n\tif type(name) ~= "string" then return end\n'
        assert src.count(old) == 1
        src = src.replace(old, old + '\t-- Swift Leveler: its built-in guide pack (Polestar_Guides) loads with Swift Leveler\n\tif name == "SwiftLeveler" then name = "Polestar_Guides" end\n', 1)
    if name == "Data":
        assert src.count("function Data.Pack(name)\n") == 1
        src = src.replace("function Data.Pack(name)\n", PATCH_PACK, 1)
    out = "Engine_%s.lua" % name
    open(os.path.join(OUT, out), "w", encoding="utf-8").write(HEADER % (name, VER) + src)
    files.append(out)

# guide packs: the shared pack loads with the files; each faction part is a function the
# engine calls (Data.Pack) for the player's faction only.
def guide_file(path, addon, wrap):
    src = open(path, encoding="utf-8").read()
    src = re.sub(r"^local ADDON = \.\.\.\s*$", 'local ADDON = "%s"' % addon, src, flags=re.M)
    src = re.sub(r"\bPolestar\.(\w+)\b", r"SwiftLevelerEngine.\1", src)
    head = ("-- Polestar's guides (%s, Polestar Guides %s), (c) The Polestar authors, GPL-3.0-only, with the\n"
            "-- data notices in LICENSE-POLESTAR-DATA. Built into Swift Leveler by tools/engine_import/vendor.py.\n\n") % (addon, VER)
    if wrap:
        src = 'SwiftLevelerEngineParts["%s"] = function(...)\n%s\nend\n' % (addon, src)
    return head + src

for fname in ["Pack.lua", "MapFrames.lua", "Guides.lua"]:
    p = os.path.join(PG, fname)
    if os.path.exists(p):
        out = "Guides_%s" % fname
        open(os.path.join(OUT, out), "w", encoding="utf-8").write(guide_file(p, "Polestar_Guides", False))
        files.append(out)
for addon, d in [("Polestar_Guides_Horde", PGH), ("Polestar_Guides_Alliance", PGA)]:
    toc = [l.strip() for l in open(os.path.join(d, addon + ".toc"), encoding="utf-8") if l.strip() and not l.startswith("#")]
    parts = []
    for fname in toc:
        if os.path.basename(fname).startswith("Legs"):
            print("leaving out (walking legs, Leffe's maps):", addon, fname); continue
        src = open(os.path.join(d, fname.replace("\\", "/")), encoding="utf-8").read()
        src = re.sub(r"\bPolestar\.(\w+)\b", r"SwiftLevelerEngine.\1", src)
        if re.search(r"Register(Legs)\b", src):
            print("leaving out (walking legs):", addon, fname); continue
        parts.append((fname, src))
    out = "Guides_%s.lua" % addon.split("_")[-1]
    body = "\n".join("do -- %s\n%s\nend" % (n, s) for n, s in parts)
    head = ("-- Polestar's guides (%s, Polestar Guides %s), (c) The Polestar authors, GPL-3.0-only, with the\n"
            "-- data notices in LICENSE-POLESTAR-DATA. Built into Swift Leveler by tools/engine_import/vendor.py.\n\n") % (addon, VER)
    open(os.path.join(OUT, out), "w", encoding="utf-8").write(head + 'SwiftLevelerEngineParts["%s"] = function(...)\n%s\nend\n' % (addon, body))
    files.append(out)
shutil.copy(os.path.join(PG, "LICENSE-DATA.txt"), os.path.join(os.path.dirname(OUT.rstrip("/")), "LICENSE-POLESTAR-DATA"))
open(os.path.join(OUT, "files.txt"), "w").write("\n".join("Engine\\" + f for f in files) + "\n")
print(len(files), "files ->", OUT, "Polestar", VER)
