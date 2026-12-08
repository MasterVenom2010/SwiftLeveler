import pickle, sys, sim, report
qfile, start, pkl = sys.argv[1], tuple(float(x) for x in sys.argv[2].split(",")), sys.argv[3]
W = sim.World(quests=qfile); W.start = W.mpt(int(start[0]), start[1], start[2])
best = pickle.load(open(pkl, "rb"))
print("rules:", {k: (round(v, 2) if isinstance(v, float) else v) for k, v in best[1].items()})
S = sim.Sim(W, 60, record=True)
s, st = S.score(best[2])
print("model: %.1f h total, %.1f h grinding, %d quests, %d kills" % (st.t / 3600, st.grind / 3600, len(st.done), st.kills))
# hours per 10 levels
lv_t = {}
for k, q, pos, t, L, how in st.steps:
    lv_t.setdefault(L, t)
prev = 0
for b in range(10, 61, 10):
    t = lv_t.get(b, st.t)
    print(f"  to level {b}: {t/3600:6.1f} h  (+{(t-prev)/3600:.1f})")
    prev = t
seq = report.zones(W, st)
print(" -> ".join(f"{z}({a}-{b})" for z, a, b, n, t in seq if n >= 4))
