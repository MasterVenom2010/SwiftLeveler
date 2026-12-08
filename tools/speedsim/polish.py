import pickle, random, sys, time, sim
W = sim.World(quests="quests60_ud.json"); W.start = W.mpt(1420, 0.302, 0.716)
S = sim.Sim(W, 60)
best = pickle.load(open("tuned_ud60.pkl", "rb"))
t0 = time.time()
r, s = sim.improve(S, best[2], random.Random(5), iters=int(sys.argv[1]), temp0=900,
                   report=lambda it, bs: print("  step %d: %.1f h (%.0fs)" % (it, bs / 3600, time.time() - t0), flush=True))
print("before %.1f h -> after %.1f h" % (best[0] / 3600, s / 3600))
pickle.dump((s, best[1], r), open("final_ud60.pkl", "wb"))
