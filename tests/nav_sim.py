import sys, os, re, base64, zlib, time
import lupa.lua51 as L
ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
lua = L.LuaRuntime(encoding=None, unpack_returned_tuples=True)
G = lua.globals()
timers = []
def after(sec, fn): timers.append(fn)
def b64(s):
    try: return base64.b64decode(bytes(s))
    except Exception: return None
def dec(s, m=None):
    try: return zlib.decompress(bytes(s))
    except Exception:
        try: return zlib.decompress(bytes(s), -15)
        except Exception: return None
t0=time.time()
lua.execute(b"""
C_Timer = {}
C_EncodingUtil = {}
Enum = {CompressionMethod={Zlib=0}}
InCombatLockdown = function() return false end
geterrorhandler = function() return function(e) print("ERR", e) end end
""")
G.py_after = after
lua.execute(b"C_Timer.After=function(s,f) py_after(s,f) end")
G.py_b64 = b64; G.py_dec = dec
lua.execute(b"C_EncodingUtil.DecodeBase64=function(s) return py_b64(s) end C_EncodingUtil.DecompressString=function(s,m) return py_dec(s) end")
G.py_t = lambda: time.time()-t0
lua.execute(b"GetTime=function() return py_t() end debugprofilestop=function() return py_t()*1000 end")
def files_of(addon):
    d = os.path.join(ROOT, addon); out=[]
    for line in open(os.path.join(d, addon+".toc"), encoding="utf-8"):
        s=line.strip()
        if not s or s.startswith("#"): continue
        s=s.replace("\\","/")
        if s.endswith(".xml"):
            base=os.path.dirname(s)
            for l in open(os.path.join(d,s)):
                m=re.search(r'file="([^"]+)"', l)
                if m: out.append(os.path.join(base, m.group(1)))
        else: out.append(s)
    return d, out
loaded=set()
def load(addon):
    if addon in loaded: return True
    d, fs = files_of(addon)
    ns = lua.table()
    for f in fs:
        code = open(os.path.join(d,f),"rb").read()
        fn = lua.eval(b"function(c, n) local f, e = loadstring(c, n) if not f then error(e) end return f end")(code, f.encode())
        fn(addon.encode(), ns)
    loaded.add(addon); return True
G.py_load = lambda name: load(name.decode() if isinstance(name, bytes) else name)
lua.execute(b"C_AddOns={LoadAddOn=function(n) return py_load(n) end}")
load("SwiftLeveler_Nav")
# Load the map parts up front: loading from inside a search coroutine would re-enter the runtime.
load("SwiftLeveler_Nav_EK"); load("SwiftLeveler_Nav_Kalimdor")

import json, random, math
E = G.SwiftLeveler_NavEngine
assert E is not None, "engine did not load"
LEN = lua.eval(b"function(t) return #t end")
MK = lua.eval(b"function(x,y,z) return {x=x,y=y,z=z} end")
FACTION = os.environ.get("FACTION", "Horde")
STYLE = os.environ.get("STYLE", "fastest")
OPTS = lua.eval(b"function(f, s) return {profile=f, style=s, walkLevel=30} end")(FACTION.encode(), STYLE.encode())
CH = G.SwiftLevelerNavChokepoints
LIMIT = int(os.environ.get("WALKS", "40"))
random.seed(int(os.environ.get("SEED", "7")))
report = {"faction": FACTION, "style": STYLE, "maps": {}, "walks": []}
for m in (0, 1):
    ok_av = bool(E.Available(m))
    report["maps"][m] = ok_av
    if not ok_av:
        print("map", m, "not available")
        continue
    lst = CH[m]
    pts = []
    for i in range(1, LEN(lst) + 1):
        c = lst[i]
        if c[b"kind"] in (b"building", b"pass", b"gate", b"tunnel", b"bridge"):
            pts.append((c[b"name"].decode("utf-8", "replace"), c[b"wx"], c[b"wy"], c[b"z"] or 0))
    pairs = []
    for a in pts:
        for b in pts:
            d = math.hypot(a[1] - b[1], a[2] - b[2])
            if 150 < d < 900:
                pairs.append((a, b, d))
    random.shuffle(pairs)
    for a, b, d in pairs[:LIMIT]:
        res = {}
        def cb(points, cost, job=None):
            res["p"], res["c"] = points, cost
        t = time.time()
        A, B = MK(a[1], a[2], a[3]), MK(b[1], b[2], b[3])
        if G.SwiftLeveler_NavPolicy is not None:
            G.SwiftLeveler_NavPolicy.SetEnds(m, A, B)
        E.Find(m, A, B, cb, OPTS)
        n = 0
        while "c" not in res and timers and n < 100000:
            fs = timers[:]
            timers.clear()
            for f in fs:
                f()
            n += 1
        p = res.get("p")
        cnt = LEN(p) if p is not None else 0
        walk = None
        if cnt > 1:
            walk = 0.0
            for i in range(1, cnt):
                u, v = p[i], p[i + 1]
                walk += math.hypot(u[b"x"] - v[b"x"], u[b"y"] - v[b"y"])
        ok = cnt > 1
        c = res.get("c")
        row = {"map": m, "from": a[0], "to": b[0], "straight": round(d), "walk": walk and round(walk), "points": cnt,
               "result": "ok" if ok else (c.decode() if isinstance(c, bytes) else str(c)), "seconds": round(time.time() - t, 2)}
        report["walks"].append(row)
        print("%s map %d  %-26s -> %-26s straight %4d  walk %5s  %ss" % ("OK  " if ok else "FAIL", m, a[0][:26], b[0][:26], d, row["walk"], row["seconds"]))
total = len(report["walks"])
good = sum(1 for w in report["walks"] if w["result"] == "ok")
report["summary"] = {"walks": total, "found": good}
json.dump(report, open(os.environ.get("REPORT", "nav-report.json"), "w"), indent=1)
summary = os.environ.get("GITHUB_STEP_SUMMARY")
if summary:
    with open(summary, "a") as out:
        out.write("### Walking routes: %s, %s\n\n%d of %d walks found\n\n" % (FACTION, STYLE, sum(1 for w in report["walks"] if w["result"] == "ok"), len(report["walks"])))
        fails = [w for w in report["walks"] if w["result"] != "ok"]
        if fails:
            out.write("| Map | From | To | Straight yd | Result |\n|---|---|---|---|---|\n")
            for w in fails:
                out.write("| %d | %s | %s | %d | %s |\n" % (w["map"], w["from"], w["to"], w["straight"], w["result"]))
        slow = sorted((w for w in report["walks"] if w["walk"]), key=lambda w: -w["walk"] / max(1, w["straight"]))[:10]
        if slow:
            out.write("\nLongest detours (walk / straight):\n\n| From | To | Straight | Walk |\n|---|---|---|---|\n")
            for w in slow:
                out.write("| %s | %s | %d | %d |\n" % (w["from"], w["to"], w["straight"], w["walk"]))
        out.write("\n")
print("\nFound %d of %d walks" % (good, total))
# Some pairs really can't be walked (islands, cliffs); fail only on a broad break.
sys.exit(0 if total and good >= 0.7 * total and all(report["maps"].values()) else 1)
