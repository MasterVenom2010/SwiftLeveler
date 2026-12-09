"""Speed routes for every race: build the race's quest list, tune the greedy rules, improve
the best route, and export it. Usage: python3 build_all.py Human Dwarf ...  (default: all)."""
import sys, time, random, pickle, json, os, multiprocessing as mp
import data, sim, export

RACES = {  # raceID, faction, start (map, x, y)
    "Human": (1, "A", (1429, 0.483, 0.420)), "Dwarf": (3, "A", (1426, 0.297, 0.717)),
    "NightElf": (4, "A", (1438, 0.586, 0.432)), "Gnome": (7, "A", (1426, 0.297, 0.717)),
    "Orc": (2, "H", (1411, 0.433, 0.685)), "Troll": (8, "H", (1411, 0.433, 0.685)),
    "Tauren": (6, "H", (1412, 0.448, 0.776)), "Undead": (5, "H", (1420, 0.302, 0.716)),
}
_W = {}
def world(race):
    if race not in _W:
        rid, fac, start = RACES[race]
        W = sim.World(quests="q60_%s.json" % race, faction=fac)
        W.start = W.mpt(*start)
        _W[race] = W
    return _W[race]

def evalP(args):
    race, P, seeds = args
    S = sim.Sim(world(race), 60)
    best = None
    for sd in seeds:
        r = sim.greedy(S, random.Random(sd), noise=0.0 if sd == 0 else 0.15, P=P)
        s, _ = S.score(r)
        if best is None or s < best[0]:
            best = (s, r)
    return best[0], P, best[1]

def run(race, rounds=10, per=12, iters=2000):
    t0 = time.time()
    rid, fac, start = RACES[race]
    qf = "q60_%s.json" % race
    if not os.path.exists(qf):
        data.build(race, data.HORDE_MASK if fac == "H" else data.ALLIANCE_MASK, 60, qf)
    import tune
    rng = random.Random(rid)
    seedP = pickle.load(open("final_ud60.pkl", "rb"))[1]
    pop = [tune.sample(rng, seedP, 1.0) for _ in range(per)] + [dict(seedP), dict(sim.DEFAULT_P)]
    best = None
    with mp.Pool(mp.cpu_count()) as pool:
        for rd in range(rounds):
            res = pool.map(evalP, [(race, P, [0, 1]) for P in pop])
            res.sort(key=lambda x: x[0])
            if best is None or res[0][0] < best[0]:
                best = res[0]
            elite = [r[1] for r in res[:max(2, per // 4)]]
            pop = [tune.sample(rng, rng.choice(elite), max(0.25, 1 - rd / rounds)) for _ in range(per)] + [best[1]]
            print("%s round %d: %.1f h (%.0fs)" % (race, rd, best[0] / 3600, time.time() - t0), flush=True)
    S = sim.Sim(world(race), 60)
    r, s = sim.improve(S, best[2], random.Random(rid), iters=iters, temp0=900)
    print("%s improved: %.1f h -> %.1f h (%.0fs)" % (race, best[0] / 3600, s / 3600, time.time() - t0), flush=True)
    pickle.dump((s, best[1], r), open("route_%s.pkl" % race, "wb"))
    export.RACES[race] = (rid, "Horde" if fac == "H" else "Alliance", start, qf)
    export.FACTION = fac
    st, steps = export.export(race, "route_%s.pkl" % race, 60, out="part_%s.lua" % race)
    print("%s exported: %d steps, %.1f h, %d quests" % (race, len(steps), st.t / 3600, len(st.done)), flush=True)

if __name__ == "__main__":
    for race in (sys.argv[1:] or list(RACES)):
        run(race)
