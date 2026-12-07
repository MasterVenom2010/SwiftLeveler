"""Compile every Lua file of the addon with Lua 5.1 (as the game does) and fail on any error."""
import glob, os, sys
from lupa.lua51 import LuaRuntime
root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
L = LuaRuntime(encoding=None)
check = L.eval(b"function(c, n) local f, e = loadstring(c, n) return e end")
bad = 0
files = sorted(glob.glob(os.path.join(root, "SwiftLeveler*", "**", "*.lua"), recursive=True))
for f in files:
    err = check(open(f, "rb").read(), os.path.relpath(f, root).encode())
    if err:
        bad += 1
        print("ERROR", err.decode("utf-8", "replace"))
# Every file a TOC lists must exist.
for toc in glob.glob(os.path.join(root, "SwiftLeveler*", "*.toc")):
    d = os.path.dirname(toc)
    for line in open(toc, encoding="utf-8"):
        s = line.strip()
        if s and not s.startswith("#"):
            if not os.path.exists(os.path.join(d, s.replace("\\", "/"))):
                bad += 1
                print("MISSING", os.path.relpath(toc, root), s)
print("%d Lua files checked, %d problems" % (len(files), bad))
sys.exit(1 if bad else 0)
