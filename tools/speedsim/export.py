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


def export(race, tuned_pkl, target=60, out="SpeedRoutes_part.lua"):
    raceID, faction, start, qfile = RACES[race]
    W = sim.World(quests=qfile)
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
    est = sum(1 for k, q, L in steps if k == "turnin" and W.Q[q].get("xpEstimated"))
    lines = []
    lines.append("  [%d] = {" % raceID)
    lines.append("    name = %s," % lua_str("%s speed route 1-%d" % (race, target)))
    lines.append("    from = 1, to = %d, hours = %s, grind = %s, quests = %d, estimatedXP = %d," % (
        target, hours, round(st.grind / 3600, 1), len(st.done), est))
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
