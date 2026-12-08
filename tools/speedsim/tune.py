import sys, time, random, pickle, multiprocessing as mp
import sim

RANGES = {"wA": (0.05, 1.0), "wD": (0.05, 1.2), "wT": (0.5, 2.5), "below": (3, 9), "above": (1, 5), "hardA": (2, 6),
          "base": (2.0, 60.0), "pow": (0.6, 1.4), "zoneHop": (0.3, 3.0), "early": (6, 16)}

def sample(rng, around=None, scale=1.0):
    P = {}
    for k, (lo, hi) in RANGES.items():
        if around is None:
            v = rng.uniform(lo, hi)
        else:
            v = around[k] + rng.gauss(0, (hi - lo) * 0.15 * scale)
            v = max(lo, min(hi, v))
        if k in ("below", "above", "hardA", "early"):
            v = int(round(v))
        P[k] = v
    return P

CONF = {"quests": "quests60_ud.json", "start": (1420, 0.302, 0.716), "target": 60}
_W = {}

def world():
    if "w" not in _W:
        W = sim.World(quests=CONF["quests"]); W.start = W.mpt(*CONF["start"])
        _W["w"] = W
    return _W["w"]

def evalP(args):
    P, seeds = args
    W = world()
    S = sim.Sim(W, CONF["target"])
    best = None
    for sd in seeds:
        r = sim.greedy(S, random.Random(sd), noise=0.0 if sd == 0 else 0.15, P=P)
        s, _ = S.score(r)
        if best is None or s < best[0]:
            best = (s, r)
    return best[0], P, best[1]

if __name__ == "__main__":
    rng = random.Random(7)
    rounds, per = int(sys.argv[1]), int(sys.argv[2])
    t0 = time.time()
    pool = mp.Pool(mp.cpu_count())
    pop = [sample(rng) for _ in range(per)] + [dict(sim.DEFAULT_P)]
    best = None
    for rd in range(rounds):
        res = pool.map(evalP, [(P, [0, 1]) for P in pop])
        res.sort(key=lambda x: x[0])
        if best is None or res[0][0] < best[0]:
            best = res[0]
        print("round %d: best %.1f h  (%.0fs)" % (rd, best[0] / 3600, time.time() - t0), flush=True)
        elite = [r[1] for r in res[:max(2, per // 5)]]
        scale = max(0.25, 1 - rd / rounds)
        pop = [sample(rng, rng.choice(elite), scale) for _ in range(per)] + [best[1]]
        pickle.dump(best, open("tuned_ud60.pkl", "wb"))
    pickle.dump(best, open("tuned_ud60.pkl", "wb"))
    print("best rules:", {k: (round(v, 2) if isinstance(v, float) else v) for k, v in best[1].items()})
