# Quest hubs: every quest is picked up at a hub, done at an area, handed in at a hub.
import random, math
RUN = 7.0
HUB = 600
def d(a, b): return math.hypot(a[0]-b[0], a[1]-b[1])
def gen(seed):
    r = random.Random(seed)
    hubs = [(r.uniform(300, 2700), r.uniform(300, 2700)) for _ in range(r.randint(2, 4))]
    qs = []
    for hi, h in enumerate(hubs):
        for k in range(r.randint(3, 7)):
            a = r.uniform(0, 2 * math.pi); rr = r.uniform(150, 900)
            area = (h[0] + rr * math.cos(a), h[1] + rr * math.sin(a))
            fin = h if r.random() < 0.8 else hubs[r.randrange(len(hubs))]
            qs.append(dict(giver=h, area=area, fin=fin, xp=r.choice([500, 700, 900, 1200, 1500]),
                           work=r.uniform(90, 260)))
    return qs
def candidates(st):
    out = []
    for q in st['avail']:
        out.append(('pickup', q, q['giver']))
    for q in st['log']:
        out.append(('do', q, q['area']) if not q.get('done') else ('turnin', q, q['fin']))
    return out
def cost(st, c):
    kind, q, p = c
    t = d(st['pos'], p) / RUN
    return t + (q['work'] if kind == 'do' else 8)
def greedy(st):
    # current Swift Leveler: nearby pickups/turnins first (nearest), then best XP per second
    cs = candidates(st)
    near = [c for c in cs if c[0] in ('pickup', 'turnin') and d(st['pos'], c[2]) <= HUB]
    if near: return min(near, key=lambda c: d(st['pos'], c[2]))
    def score(c):
        kind, q, p = c
        xp = q['xp'] * (1.3 if kind == 'turnin' else 1)
        c0 = cost(st, c) + (q['work'] * 0.5 if kind == 'pickup' else 0)
        return xp / max(5, c0)
    return max(cs, key=score)
def tour(st):
    cs = candidates(st)
    near = [c for c in cs if c[0] in ('pickup', 'turnin') and d(st['pos'], c[2]) <= HUB]
    if near: return min(near, key=lambda c: d(st['pos'], c[2]))
    key = lambda c: (c[0], id(c[1]))
    byk = {key(c): c for c in cs}
    order = [byk[k] for k in st.get('tour', []) if k in byk]
    fresh = not order
    have = set(key(c) for c in order)
    new = [c for c in cs if key(c) not in have]
    def ic(i, c):
        a = st['pos'] if i == 0 else order[i-1][2]
        if i == len(order): return d(a, c[2])
        b = order[i][2]
        return d(a, c[2]) + d(c[2], order[i][2]) - d(a, b)
    for c in new:
        bi = min(range(len(order) + 1), key=lambda i: ic(i, c))
        order.insert(bi, c)
    if fresh and len(order) > 3:
        improved = True; n = 0
        while improved and n < 50:
            improved = False; n += 1
            for i in range(len(order) - 1):
                for j in range(i + 1, len(order)):
                    a = st['pos'] if i == 0 else order[i-1][2]
                    b = order[i][2]; c_ = order[j][2]; e = order[j+1][2] if j + 1 < len(order) else None
                    old = d(a, b) + (d(c_, e) if e else 0)
                    nw = d(a, c_) + (d(b, e) if e else 0)
                    if nw < old - 1:
                        order[i:j+1] = order[i:j+1][::-1]; improved = True
    # opportunistic: something on the list right where you are goes first
    for i, c in enumerate(order):
        if d(st['pos'], c[2]) < 60 and i > 0:
            order.insert(0, order.pop(i)); break
    st['tour'] = [key(c) for c in order]
    return order[0]
def run(plan, qs, target):
    st = dict(pos=(1500, 1500), avail=list(qs), log=[], tour=[])
    t = 0; xp = 0; n = 0
    while xp < target and n < 500:
        n += 1
        c = plan(st)
        if not c: break
        kind, q, p = c
        t += cost(st, c); st['pos'] = p
        if kind == 'pickup': st['avail'].remove(q); st['log'].append(q)
        elif kind == 'do': q['done'] = True
        else: st['log'].remove(q); xp += q['xp']
    return t if xp >= target else None
res = []
for seed in range(400):
    qs = gen(seed); tgt = sum(q['xp'] for q in qs) * 0.6
    a = run(greedy, [dict(q) for q in qs], tgt); b = run(tour, [dict(q) for q in qs], tgt)
    if a and b: res.append((a, b))
A = sum(a for a, b in res); B = sum(b for a, b in res)
print("maps", len(res), "greedy %.1f min, tour %.1f min (%.1f%% faster)" % (A/len(res)/60, B/len(res)/60, (1-B/A)*100))
print("tour faster on", sum(1 for a, b in res if b < a - 1), "slower on", sum(1 for a, b in res if b > a + 1))

def hubloop(st):
    cs = candidates(st)
    near = [c for c in cs if c[0] in ('pickup', 'turnin') and d(st['pos'], c[2]) <= HUB]
    # worth taking: XP per second of its trip from the hub and its work
    if near:
        good = [c for c in near if c[0] == 'turnin' or c[1]['xp'] / (d(c[1]['giver'], c[1]['area']) * 2 / RUN + c[1]['work']) > st.get('bar', 0)]
        if good: return min(good, key=lambda c: d(st['pos'], c[2]))
    dos = [c for c in cs if c[0] == 'do']
    if dos:
        key = lambda c: id(c[1])
        byk = {key(c): c for c in dos}
        order = [byk[k] for k in st.get('tour', []) if k in byk]
        have = set(key(c) for c in order)
        new = [c for c in dos if key(c) not in have]
        if new:
            order = order + new
            # nearest neighbour then 2-opt, ending near the hand-in
            rest = list(order); order = []; p = st['pos']
            while rest:
                c = min(rest, key=lambda c: d(p, c[2])); rest.remove(c); order.append(c); p = c[2]
            improved = True; n = 0
            while improved and n < 50:
                improved = False; n += 1
                for i in range(len(order) - 1):
                    for j in range(i + 1, len(order)):
                        a = st['pos'] if i == 0 else order[i-1][2]
                        b = order[i][2]; c_ = order[j][2]; e = order[j+1][2] if j + 1 < len(order) else None
                        old = d(a, b) + (d(c_, e) if e else 0)
                        nw = d(a, c_) + (d(b, e) if e else 0)
                        if nw < old - 1: order[i:j+1] = order[i:j+1][::-1]; improved = True
        st['tour'] = [key(c) for c in order]
        return order[0]
    tis = [c for c in cs if c[0] == 'turnin']
    if tis: return min(tis, key=lambda c: d(st['pos'], c[2]))
    # next hub: most XP per travel
    best = None; bv = 0
    hubs = {}
    for c in cs:
        if c[0] == 'pickup': hubs.setdefault(c[2], []).append(c[1])
    for h, ql in hubs.items():
        v = sum(q['xp'] for q in ql) / (d(st['pos'], h) / RUN + sum(q['work'] + d(h, q['area']) / RUN for q in ql) + 1)
        if v > bv: best, bv = h, v
    if best is None: return None
    return [c for c in cs if c[0] == 'pickup' and c[2] == best][0]

for bar in (0, 1.0, 1.5, 2.0, 2.5):
    res = []
    for seed in range(400):
        qs = gen(seed); tgt = sum(q['xp'] for q in qs) * 0.6
        a = run(greedy, [dict(q) for q in qs], tgt)
        def hb(st, bar=bar):
            st['bar'] = bar; return hubloop(st)
        b = run(hb, [dict(q) for q in qs], tgt)
        if a and b: res.append((a, b))
    A = sum(a for a, b in res); B = sum(b for a, b in res)
    print("bar", bar, "maps", len(res), "greedy %.1f min, hub loops %.1f min (%.1f%% faster), faster on %d slower on %d" % (A/len(res)/60, B/len(res)/60, (1-B/A)*100, sum(1 for a, b in res if b < a - 1), sum(1 for a, b in res if b > a + 1)))
