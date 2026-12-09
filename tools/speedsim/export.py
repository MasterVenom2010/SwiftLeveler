"""Speed-route simulator, step 3: write the best route as Swift Leveler guide data (SpeedRoutes.lua).

Steps use Swift Leveler's guide format: { "pickup"|"do"|"turnin", questID, level }.
Travel (flights, zeppelins, Hearthstone) is left to Swift Leveler's own travel planner.
"""
import json, pickle, sys
import sim

RACES = {"Undead": (5, "Horde", (1420, 0.302, 0.716), "quests60_ud.json"),
         "Troll": (8, "Horde", (1411, 0.433, 0.685), "quests60.json"),
         "Orc": (2, "Horde", (1411, 0.433, 0.685), "quests60.json")}
KIND = {"A": "pickup", "D": "do", "T": "turnin"}


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def zone_namer():
    """Quest zone (AreaTable id) -> the zone's name on the map (subzones -> their zone)."""
    import data
    a2m = data.area_to_uimap()
    maps = json.load(open("maps.json"))["maps"]
    def name(area):
        m = a2m.get(int(area)) if area and area > 0 else None
        mp = maps.get(str(m)) if m else None
        if mp and mp.get("type") == 3:
            return mp["name"]
        return None
    return name


def make_sections(W, steps, min_len=8):
    """Split the route into zone sections: each step gets its quest's zone, short runs (detours)
    join their neighbour, and each section knows its first step and level range."""
    name = zone_namer()
    zs = []
    last = None
    for k, q, L in steps:
        z = name(W.Q[q]["zone"]) or last
        zs.append(z)
        last = z or last
    # fill the start
    first = next((z for z in zs if z), "Leveling")
    zs = [z or first for z in zs]
    # runs
    runs = []
    for i, z in enumerate(zs):
        if runs and runs[-1][0] == z:
            runs[-1][2] = i
        else:
            runs.append([z, i, i])
    # short runs join the previous run (or the next one at the start)
    changed = True
    while changed and len(runs) > 1:
        changed = False
        for j, r in enumerate(runs):
            if r[2] - r[1] + 1 < min_len:
                if j > 0:
                    runs[j - 1][2] = r[2]
                else:
                    runs[j + 1][1] = r[1]
                del runs[j]
                changed = True
                break
        # merge neighbours that ended up in the same zone
        k = 1
        while k < len(runs):
            if runs[k][0] == runs[k - 1][0]:
                runs[k - 1][2] = runs[k][2]
                del runs[k]
            else:
                k += 1
    out = []
    for z, a, b in runs:
        out.append({"i": a + 1, "zone": z, "from": steps[a][2], "to": steps[b][2]})
    return out


def export(race, tuned_pkl, target=60, out="SpeedRoutes_part.lua"):
    raceID, faction, start, qfile = RACES[race]
    W = sim.World(quests=qfile, faction="A" if faction == "Alliance" else "H")
    W.start = W.mpt(*start)
    best = pickle.load(open(tuned_pkl, "rb"))
    route = best[2]
    S = sim.Sim(W, target, record=True)
    score, st = S.score(route)
    steps = []
    levels = []
    for kind, qid, pos, t, L, how in st.steps:
        steps.append((KIND[kind], qid, L))
    # hours to reach each level (for "on pace" later)
    hours = round(st.t / 3600, 1)
    # hours into the route when each level is reached (for "ahead of / behind the plan")
    lvh = {}
    for kind, qid, pos, t, L, how in st.steps:
        lvh.setdefault(L, round(t / 3600, 2))
    sections = make_sections(W, steps)
    # the first part is named after the zone you start in (starting valleys can map to a city)
    smap = json.load(open("maps.json"))["maps"].get(str(start[0]))
    if sections and smap and sections[0]["from"] <= 3:
        sections[0]["zone"] = smap["name"]
    est = sum(1 for k, q, L in steps if k == "turnin" and W.Q[q].get("xpEstimated"))
    lines = []
    lines.append("  [%d] = {" % raceID)
    lines.append("    name = %s," % lua_str("%s speed route 1-%d" % (race, target)))
    lines.append("    from = 1, to = %d, hours = %s, grind = %s, quests = %d, estimatedXP = %d," % (
        target, hours, round(st.grind / 3600, 1), len(st.done), est))
    lines.append("    levelHours = { %s }," % ", ".join("[%d] = %s" % (L, lvh[L]) for L in sorted(lvh)))
    lines.append("    sections = {")
    for sec in sections:
        lines.append('      { i = %d, zone = %s, from = %d, to = %d },' % (sec["i"], lua_str(sec["zone"]), sec["from"], sec["to"]))
    lines.append("    },")
    lines.append("    steps = {")
    row = []
    for k, q, L in steps:
        row.append('{"%s",%d,%d}' % (k, q, L))
        if len(row) == 8:
            lines.append("      " + ", ".join(row) + ",")
            row = []
    if row:
        lines.append("      " + ", ".join(row) + ",")
    lines.append("    },")
    lines.append("  },")
    open(out, "w").write("\n".join(lines) + "\n")
    return st, steps


if __name__ == "__main__":
    st, steps = export(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 60)
    print(len(steps), "steps; %.1f h, grinding %.1f h, %d quests" % (st.t / 3600, st.grind / 3600, len(st.done)))
