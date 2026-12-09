"""Convert Polestar's leveling guides (GPL-3.0-only, (c) The Polestar authors) into Swift
Leveler routes. Kept: the order of steps, quest ids and actions, Polestar's own "go to" points
and its own step notes. Left out: the guides' names tables, NPC/quest positions and other
facts filled in from reference data (QuestieDB and others), and the walking legs (Legs_*.lua,
made with Leffe's navigation maps under a permission given to Polestar's author only)."""
import sys, json
from lupa.lua51 import LuaRuntime
L = LuaRuntime(unpack_returned_tuples=True)
L.execute('''
GUIDES = {}
Polestar = { RegisterGuide = function(t) GUIDES[#GUIDES+1] = t end, RegisterPack = function() end }
setmetatable(Polestar, { __index = function() return function() end end })
''')
FILES = sys.argv[1:4]
run = L.eval('function(src, name) local f, e = loadstring(src, name) if not f then error(e) end f("Polestar_Guides") end')
for f in FILES:
    run(open(f, encoding='utf-8').read(), f)
G = {g.id: g for g in L.globals().GUIDES.values()}

def lst(t):
    return [t[i] for i in range(1, len(t) + 1)] if t is not None else []
def only_of(o):
    if o is None: return None
    r = {}
    if o.races is not None: r['races'] = lst(o.races)
    if o.classes is not None: r['classes'] = lst(o.classes)
    return r or None

DO = {'kill', 'collect', 'complete', 'use', 'talk', 'interact'}
guides = {}
for gid, g in G.items():
    if g.category != 'Leveling': continue
    steps = []
    pending_note = None
    for st in lst(g.steps):
        sonly = only_of(st.only)
        first = True
        for go in lst(st.goals):
            t = go.t
            if go.optional: continue
            note = go.note or (st.note if first else None)
            if t == 'note':
                pending_note = go.text
                continue
            gonly = only_of(go.only) or sonly
            fac = go.faction
            out = None
            if t == 'accept' and go.quest:
                out = {'k': 'pickup', 'q': go.quest}
            elif t == 'turnin' and go.quest:
                out = {'k': 'turnin', 'q': go.quest}
            elif t in DO and go.quest:
                if steps and steps[-1]['k'] == 'do' and steps[-1]['q'] == go.quest:
                    if note and not steps[-1].get('n'): steps[-1]['n'] = note
                    first = False
                    continue
                out = {'k': 'do', 'q': go.quest}
            elif t in ('goto', 'enter') and go.map and go.x is not None:
                # Polestar's own way points (not a spawn from the reference data)
                out = {'k': 'go', 'm': go.map, 'x': round(go.x * 10), 'y': round(go.y * 10), 'txt': go.text or go.location}
            if not out: continue
            if pending_note and not note: note = pending_note
            pending_note = None
            if note: out['n'] = note
            if gonly: out['only'] = gonly
            if fac in ('A', 'H', 'Alliance', 'Horde'): out['f'] = fac[0]
            steps.append(out)
            first = False
    # level for each step: spread over the guide's range
    mn, mx = g.minLevel or 1, g.maxLevel or g.minLevel or 1
    n = max(1, len(steps) - 1)
    for i, s in enumerate(steps): s['lv'] = int(mn + (mx - mn) * i / n)
    guides[gid] = {'title': g.title, 'zone': g.zone, 'min': mn, 'max': mx, 'faction': g.faction,
                   'races': lst(g.races) if g.races is not None else None, 'next': g.next,
                   'nextChoices': lst(g.nextChoices) if g.nextChoices is not None else None, 'steps': steps}
json.dump(guides, open('guides.json', 'w'))
print(len(guides), 'guides,', sum(len(g['steps']) for g in guides.values()), 'steps')
