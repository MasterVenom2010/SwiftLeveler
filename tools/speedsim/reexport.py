"""Re-export every built route (route_<Race>.pkl) with level times, then write SpeedRouteData.lua
and routes.json for the web page."""
import json, pickle, os, sys
import build_all, export, data
races = [r for r in build_all.RACES if os.path.exists("route_%s.pkl" % r)]
D, K = data.load()
qk = K["Quest"]
def qname(q):
    r = D["Quest"].get(q)
    return r.get(qk["name"]) if r else None
web = {}
parts = []
for race in races:
    rid, fac, start = build_all.RACES[race]
    export.RACES[race] = (rid, "Horde" if fac == "H" else "Alliance", start, "q60_%s.json" % race)
    st, steps = export.export(race, "route_%s.pkl" % race, 60, out="part_%s.lua" % race)
    parts.append("part_%s.lua" % race)
    W = build_all.world(race)
    secs = export.make_sections(W, steps)
    smap = json.load(open("maps.json"))["maps"].get(str(start[0]))
    if secs and smap and secs[0]["from"] <= 3: secs[0]["zone"] = smap["name"]
    lvh = {}
    for kind, qid, pos, t, L, how in st.steps:
        lvh.setdefault(L, round(t / 3600, 2))
    web[race] = {"faction": "Horde" if fac == "H" else "Alliance", "hours": round(st.t / 3600, 1),
                 "grind": round(st.grind / 3600, 1), "quests": len(st.done), "levelHours": lvh,
                 "sections": secs, "steps": [[k, q, L, qname(q)] for k, q, L in steps]}
    print(race, len(steps), "steps", round(st.t / 3600, 1), "h")
os.system("python3 make_data.py " + " ".join(parts))
json.dump(web, open("routes.json", "w"))
print("wrote SpeedRouteData.lua and routes.json for", races)
