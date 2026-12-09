"""Speed-route simulator, step 2: time model + search for the fastest route to a target level.

A route is a list of tokens: ("A", q) accept, ("D", q) do the objectives, ("T", q) turn in.
evaluate() plays a route through on the real map and returns the time it takes; search() builds
routes greedily (with randomness) and improves them by local moves with simulated annealing.

Our own code. Time model built from public speedrunning practice; every number below is a prior
to be checked against real play (Swift Leveler records your XP per hour).
"""
import json, math, random, sys, time

# ---------------------------------------------------------------- the model's numbers (priors)
RUN = 7.0                 # yd/s running
DETOUR = 1.30             # walking paths are this much longer than a straight line
FLY = 30.0                # yd/s on a flight
FLY_OVERHEAD = 25.0       # s: talking to the flight master, take-off and landing
FLY_DETOUR = 1.15
LEARN_FP = 10.0           # s to learn a flight point on the way
TALK = 6.0                # s to accept or hand in a quest
INTERACT = 5.0            # s to use a quest object
HEARTH_CAST = 10.0
HEARTH_CD = 3600.0
BIND = 10.0               # s to set your Hearthstone at an inn
ZEP_WAIT, ZEP_RIDE = 60.0, 170.0
DROP_CHANCE = 0.55        # quest drop chance when the data has none
LOG_MAX = 20
GRIND_PENALTY = 1.5       # route policy: grinding counts this much extra (it's dull and risky)

XP_TO_LEVEL = [400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000,
               17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400,
               50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300,
               111800, 117500, 123200, 129100, 135100, 141200, 147500, 153900, 160400, 167100, 173900, 180800,
               187900, 195000, 202300, 209800]


def kill_time(L, mob):
    """Seconds per kill, fight and recovery: longer at higher levels, much longer against higher mobs."""
    base = (12 + 0.55 * L) * 1.35
    d = mob - L
    if d > 0:
        base *= 1 + 0.14 * d + 0.04 * d * d
    elif d < 0:
        base *= max(0.6, 1 + 0.06 * d)
    return base


def zero_diff(L):
    for lim, z in ((7, 5), (9, 6), (11, 7), (15, 8), (19, 9), (29, 11), (39, 12), (44, 13), (49, 14), (54, 15), (59, 16)):
        if L <= lim:
            return z
    return 17


def mob_xp(L, mob):
    """Classic kill XP."""
    base = L * 5 + 45
    if mob >= L:
        return base * (1 + 0.05 * min(mob - L, 4))
    gray = L - zero_diff(L)
    if mob <= gray:
        return 0
    return base * (1 - (L - mob) / zero_diff(L))


def quest_xp(base, qlevel, L):
    d = L - qlevel
    if d <= 5:
        return base
    return base * {6: 0.8, 7: 0.6, 8: 0.4, 9: 0.2}.get(d, 0.1)


def dist(a, b):
    return math.hypot(a[1] - b[1], a[2] - b[2])


# ---------------------------------------------------------------- the world
class World:
    def __init__(self, quests="quests.json", maps="maps.json", inns="inns.json", faction="H", start=None):
        Q = json.load(open(quests))["quests"]
        self.Q = {int(k): v for k, v in Q.items()}
        for q in self.Q.values():
            q["start"] = [tuple(p[2]) for p in q["start"]]
            q["finish"] = [tuple(p[2]) for p in q["finish"]]
            for w in q["work"]:
                w["pts"] = [tuple(p) for p in w["pts"]]
            # the strongest mob its objectives need you to fight (you can do it from 3 below)
            q["hard"] = max([w.get("level") or 0 for w in q["work"] if w["kind"] in ("kill", "drop")] or [0])
        self.byLevel = {}
        for qid, q in self.Q.items():
            self.byLevel.setdefault(max(1, q["level"]), []).append(qid)
        m = json.load(open(maps))
        self.maps = {int(k): v for k, v in m["maps"].items()}
        fac_ok = {0, 1} if faction == "H" else {0, 2}
        self.fps = []
        for nid, t in m["taxi"].items():
            if t.get("faction") in fac_ok and int(t["map"]) in self.maps:
                mp = self.maps[int(t["map"])]
                pt = (mp["c"], mp["x0"] + (mp["x1"] - mp["x0"]) * t["y"], mp["y0"] + (mp["y1"] - mp["y0"]) * t["x"])
                self.fps.append((int(nid), t["name"], pt))
        want = "H" if faction == "H" else "A"
        self.inns = [tuple(i["pt"]) for i in json.load(open(inns)) if want in (i.get("faction") or "AH")]
        # zeppelins (Horde): Orgrimmar - Undercity, Orgrimmar - Grom'gol, Undercity - Grom'gol
        if faction == "H":
            zep = [((1411, 0.508, 0.136), (1420, 0.607, 0.588)), ((1411, 0.505, 0.124), (1434, 0.314, 0.296)),
                   ((1420, 0.617, 0.591), (1434, 0.316, 0.291))]
        else:
            # boats: Menethil - Auberdine, Menethil - Theramore, Rut'theran - Auberdine; the Deeprun Tram
            zep = [((1437, 0.046, 0.571), (1439, 0.323, 0.437)), ((1437, 0.051, 0.633), (1445, 0.718, 0.565)),
                   ((1438, 0.548, 0.968), (1439, 0.330, 0.400)), ((1453, 0.690, 0.320), (1455, 0.765, 0.510))]
        # both factions: Booty Bay - Ratchet
        zep = zep + [((1434, 0.257, 0.730), (1413, 0.636, 0.389))]
        self.zeps = []
        for a, b in zep:
            pa, pb = self.mpt(*a), self.mpt(*b)
            if pa and pb:
                self.zeps.append((pa, pb))
        self.start = start

    def mpt(self, m, fx, fy):
        mp = self.maps.get(m)
        if not mp:
            return None
        return (mp["c"], mp["x0"] + (mp["x1"] - mp["x0"]) * fy, mp["y0"] + (mp["y1"] - mp["y0"]) * fx)


# ---------------------------------------------------------------- playing a route
class State:
    __slots__ = ("pos", "t", "L", "xp", "log", "done", "known", "bind", "hearthAt", "grind", "steps", "kills")

    def __init__(self, pos):
        self.pos, self.t, self.L, self.xp = pos, 0.0, 1, 0.0
        self.log, self.done, self.known = set(), set(), set()
        self.bind, self.hearthAt, self.grind = None, -1e9, 0.0
        self.steps, self.kills = [], 0


def nearest(pts, at):
    best, bd = None, 1e18
    for p in pts:
        if p[0] != at[0]:
            continue
        d = (p[1] - at[1]) ** 2 + (p[2] - at[2]) ** 2
        if d < bd:
            best, bd = p, d
    if best is None and pts:
        best = pts[0]
    return best


MOUNT_LEVEL, MOUNT_SPEED = 40, 1.6


class Sim:
    def __init__(self, world, target=30, record=False):
        self.W, self.target, self.record = world, target, record
        self.need = sum(XP_TO_LEVEL[:target - 1])
        self.speed = RUN

    # -- travel
    def walk(self, a, b):
        return dist(a, b) * DETOUR / self.speed

    def same_continent(self, st, a, b):
        best = self.walk(a, b)
        how = "walk"
        if st.known:
            fa = min((f for f in self.W.fps if f[0] in st.known and f[2][0] == a[0]), key=lambda f: dist(f[2], a), default=None)
            fb = min((f for f in self.W.fps if f[0] in st.known and f[2][0] == b[0]), key=lambda f: dist(f[2], b), default=None)
            if fa and fb and fa[0] != fb[0]:
                t = self.walk(a, fa[2]) + FLY_OVERHEAD + dist(fa[2], fb[2]) * FLY_DETOUR / FLY + self.walk(fb[2], b)
                if t < best:
                    best, how = t, "fly %s > %s" % (fa[1], fb[1])
        return best, how

    def travel(self, st, b):
        a = st.pos
        if a[0] == b[0]:
            best, how = self.same_continent(st, a, b)
        else:
            best, how = 1e9, "none"
            for za, zb in self.W.zeps:
                for x, y in ((za, zb), (zb, za)):
                    if x[0] == a[0] and y[0] == b[0]:
                        t1, _ = self.same_continent(st, a, x)
                        t2, _ = self.same_continent(st, y, b)
                        t = t1 + ZEP_WAIT + ZEP_RIDE + t2
                        if t < best:
                            best, how = t, "zeppelin"
        # Hearthstone, when it's ready and home is closer to where you're going
        if st.bind and st.t - st.hearthAt >= HEARTH_CD:
            h = st.bind
            if h[0] == b[0]:
                th, _ = self.same_continent(st, h, b)
                th += HEARTH_CAST
                if th < best * 0.85:
                    best, how = th, "hearth"
                    st.hearthAt = st.t
        # flight points and inns you pass are picked up on the way (end of the trip)
        st.t += best
        st.pos = b
        self.learn(st, b)
        return how

    def learn(self, st, p):
        for f in self.W.fps:
            if f[0] not in st.known and f[2][0] == p[0] and dist(f[2], p) < 80:
                st.known.add(f[0])
                st.t += LEARN_FP
        if st.bind is None or dist(st.bind, p) > 300 or st.bind[0] != p[0]:
            for inn in self.W.inns:
                if inn[0] == p[0] and dist(inn, p) < 60:
                    # set home here when it's a different town than your current home
                    if st.bind is None or dist(st.bind, inn) > 400:
                        st.bind = inn
                        st.t += BIND
                    break

    # -- XP
    def gain(self, st, amount):
        st.xp += amount
        while st.L < 60 and st.xp >= sum(XP_TO_LEVEL[:st.L]):
            st.L += 1
        self.speed = RUN * (MOUNT_SPEED if st.L >= MOUNT_LEVEL else 1.0)

    def grind_to(self, st, level):
        """Kill mobs about a level below you, where you are, until `level`."""
        while st.L < level:
            need = sum(XP_TO_LEVEL[:st.L]) - st.xp
            per = mob_xp(st.L, st.L - 1)
            secs = kill_time(st.L, st.L - 1) + 12          # + finding the next mob
            n = math.ceil(need / per)
            st.t += n * secs
            st.grind += n * secs
            st.kills += n
            self.gain(st, n * per)

    # -- quest work
    def do_work(self, st, q):
        for w in q["work"]:
            pts = [p for p in w["pts"] if p[0] == st.pos[0]] or w["pts"]
            first = nearest(pts, st.pos)
            self.travel(st, first)
            cnt = w["count"]
            if w["kind"] in ("kill", "drop"):
                kills = cnt if w["kind"] == "kill" else math.ceil(cnt / DROP_CHANCE)
                # walking between the mobs: the spacing of the nearest spawns
                near = sorted(pts, key=lambda p: (p[1] - first[1]) ** 2 + (p[2] - first[2]) ** 2)[:max(2, kills)]
                spread = sum(dist(near[i], near[i + 1]) for i in range(len(near) - 1)) / max(1, len(near) - 1)
                spacing = min(60.0, max(12.0, spread * 0.8))
                mob = w.get("level") or q["level"]
                if mob > st.L + 3:
                    return False                            # too dangerous yet
                per = kill_time(st.L, mob) + spacing * DETOUR / self.speed
                st.t += kills * per
                st.kills += kills
                self.gain(st, kills * mob_xp(st.L, mob))
                st.pos = near[-1] if near else first
            else:
                near = sorted(pts, key=lambda p: (p[1] - first[1]) ** 2 + (p[2] - first[2]) ** 2)[:max(1, cnt)]
                for i in range(1, len(near)):
                    st.t += self.walk(near[i - 1], near[i])
                st.t += cnt * INTERACT
                st.pos = near[-1]
        return True

    # -- a whole route
    def run(self, route):
        st = State(self.W.start)
        self.speed = RUN
        Q = self.W.Q
        accepted_at = {}
        for kind, qid in route:
            if st.xp >= self.need:
                break
            q = Q[qid]
            if kind == "A":
                if qid in st.log or ("done", qid) in st.log or qid in st.done or len(st.log) >= LOG_MAX:
                    continue
                if any(p not in st.done for p in q["pre"]):
                    continue
                if q["preGroup"] and not all(p in st.done for p in q["preGroup"]):
                    continue
                if any(e in st.done or e in st.log for e in q["excl"]):
                    continue
                if st.L < q["req"]:
                    self.grind_to(st, q["req"])
                how = self.travel(st, nearest(q["start"], st.pos))
                st.t += TALK
                st.log.add(qid)
                accepted_at[qid] = st.t
                if self.record:
                    st.steps.append(("A", qid, st.pos, st.t, st.L, how))
            elif kind == "D":
                if qid not in st.log or not q["work"]:
                    continue
                t0 = st.t
                ok = self.do_work(st, q)
                if not ok:
                    continue
                q_done = ("done", qid)
                st.log.discard(qid)
                st.log.add(q_done)
                if self.record:
                    st.steps.append(("D", qid, st.pos, st.t, st.L, ""))
            elif kind == "T":
                ready = (("done", qid) in st.log) or (qid in st.log and not q["work"])
                if not ready:
                    continue
                how = self.travel(st, nearest(q["finish"], st.pos))
                st.t += TALK
                st.log.discard(qid)
                st.log.discard(("done", qid))
                st.done.add(qid)
                self.gain(st, quest_xp(q["xp"], q["level"], st.L))
                if self.record:
                    st.steps.append(("T", qid, st.pos, st.t, st.L, how))
        if st.xp < self.need:
            # not enough quests in the route: grind the rest
            self.grind_to(st, self.target)
        return st

    def score(self, route):
        st = self.run(route)
        return st.t + GRIND_PENALTY * st.grind, st


# ---------------------------------------------------------------- building and improving routes
def available(W, st_done, st_log, L, qid):
    q = W.Q[qid]
    if qid in st_done or qid in st_log or ("done", qid) in st_log:
        return False
    if any(p not in st_done for p in q["pre"]):
        return False
    if q["preGroup"] and not all(p in st_done for p in q["preGroup"]):
        return False
    if any(e in st_done for e in q["excl"]):
        return False
    return q["req"] <= L + 1


DEFAULT_P = {"wA": 0.3, "wD": 0.35, "wT": 1.0, "below": 7, "above": 4, "hardA": 5, "base": 8.0, "pow": 1.0,
             "zoneHop": 1.0, "early": 12}


def greedy(sim, rng, noise=0.25, horizon=None, P=None):
    """Build a route step by step: the next token is the one with the best XP per second from where
    you are (travel included), with some randomness so many different routes come out."""
    P = dict(DEFAULT_P, **(P or {}))
    W = sim.W
    st = State(W.start)
    route = []
    pending = set()
    steps = 0
    while st.xp < sim.need and steps < 3000:
        steps += 1
        cands = []
        here = st.pos
        # turn-ins
        for qid in list(st.log):
            if isinstance(qid, tuple):
                q = W.Q[qid[1]]
                p = nearest(q["finish"], here)
                cands.append((("T", qid[1]), p, P["wT"] * quest_xp(q["xp"], q["level"], st.L) + 1))
            else:
                q = W.Q[qid]
                if not q["work"]:
                    p = nearest(q["finish"], here)
                    cands.append((("T", qid), p, P["wT"] * quest_xp(q["xp"], q["level"], st.L) + 1))
                elif st.L >= q["hard"] - 3:
                    p = nearest(q["work"][0]["pts"], here)
                    cands.append((("D", qid), p, P["wD"] * quest_xp(q["xp"], q["level"], st.L)))
        if len(st.log) < LOG_MAX:
            lvls = range(max(1, st.L - int(P["below"])), st.L + int(P["above"]) + 1)
            for qid in (x for lv in lvls for x in W.byLevel.get(lv, ())):
                q = W.Q[qid]
                if (available(W, st.done, st.log, st.L, qid) and q["level"] <= st.L + P["above"]
                        and st.L - q["level"] <= P["below"] and st.L >= q["hard"] - P["hardA"]):
                    p = nearest(q["start"], here)
                    if p[0] != here[0] and st.L < P["early"]:
                        continue
                    cands.append((("A", qid), p, P["wA"] * quest_xp(q["xp"], q["level"], st.L)))
        if not cands:
            sim.grind_to(st, st.L + 1)
            continue
        best, bv = None, -1
        for tok, p, val in cands:
            d = dist(here, p) if p[0] == here[0] else 20000 * P["zoneHop"]
            secs = d * DETOUR / RUN + P["base"]
            v = val / secs ** P["pow"] * (1 + noise * (rng.random() * 2 - 1))
            if v > bv:
                best, bv = tok, v
        route.append(best)
        # play the token to move the state on
        play(sim, st, best)
    return route


def play(sim, st, tok):
    kind, qid = tok
    q = sim.W.Q[qid]
    if kind == "A":
        if st.L < q["req"]:
            sim.grind_to(st, q["req"])
        sim.travel(st, nearest(q["start"], st.pos))
        st.t += TALK
        st.log.add(qid)
    elif kind == "D":
        if sim.do_work(st, q):
            st.log.discard(qid)
            st.log.add(("done", qid))
        # (too hard yet: it stays in the log for later)
    elif kind == "T":
        sim.travel(st, nearest(q["finish"], st.pos))
        st.t += TALK
        st.log.discard(qid)
        st.log.discard(("done", qid))
        st.done.add(qid)
        sim.gain(st, quest_xp(q["xp"], q["level"], st.L))


def improve(sim, route, rng, iters=2000, temp0=600.0, report=None):
    """Local search with simulated annealing: move a token, swap two, or drop a whole quest."""
    cur = list(route)
    cs, _ = sim.score(cur)
    best, bs = list(cur), cs
    for it in range(iters):
        cand = list(cur)
        r = rng.random()
        n = len(cand)
        if n < 4:
            break
        if r < 0.45:                         # move one token somewhere near
            i = rng.randrange(n)
            tok = cand.pop(i)
            j = max(0, min(len(cand), i + rng.randint(-25, 25)))
            cand.insert(j, tok)
        elif r < 0.75:                       # swap two nearby tokens
            i = rng.randrange(n)
            j = max(0, min(n - 1, i + rng.randint(-15, 15)))
            cand[i], cand[j] = cand[j], cand[i]
        elif r < 0.9:                        # drop a quest entirely
            qid = cand[rng.randrange(n)][1]
            cand = [t for t in cand if t[1] != qid]
        else:                                # move a block of tokens
            i = rng.randrange(n)
            k = rng.randint(2, 8)
            blk = cand[i:i + k]
            del cand[i:i + k]
            j = max(0, min(len(cand), i + rng.randint(-40, 40)))
            cand[j:j] = blk
        s, _ = sim.score(cand)
        T = temp0 * (1 - it / iters) + 1
        if s < cs or rng.random() < math.exp((cs - s) / T):
            cur, cs = cand, s
            if s < bs:
                best, bs = list(cand), s
        if report and it % 500 == 0:
            report(it, bs)
    return best, bs


def search(W, target=30, starts=40, iters=1500, seed=1, log=print):
    rng = random.Random(seed)
    sim = Sim(W, target)
    results = []
    t0 = time.time()
    for k in range(starts):
        r = greedy(sim, rng, noise=0.35 if k else 0.0)
        s, st = sim.score(r)
        results.append((s, r))
    results.sort(key=lambda x: x[0])
    log("greedy: best %.1f h, median %.1f h (%d routes, %.0fs)" % (results[0][0] / 3600, results[len(results) // 2][0] / 3600, len(results), time.time() - t0))
    finals = []
    for s, r in results[:4]:
        b, bs = improve(sim, r, rng, iters=iters)
        finals.append((bs, b))
        log("improved: %.1f h -> %.1f h" % (s / 3600, bs / 3600))
    finals.sort(key=lambda x: x[0])
    return finals[0][1], finals[0][0]
