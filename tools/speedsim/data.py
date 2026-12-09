"""Speed-route simulator, step 1: the quests a character can do, with where and how much work.

Reads the QuestieDB extract (db.pkl/keys.pkl, the same data Swift Leveler plays from) and the
map table (maps.json, from /sl mapdump in the game). Writes quests.json for the simulator.

Our own code. Method inspired by public descriptions of route simulation (no other addon's code).
"""
import json, math, pickle, re, sys

DB = "/home/claude/work/db.pkl"
KEYS = "/home/claude/work/keys.pkl"
ZONES = "/mnt/user-data/uploads/AddOns/QuestieDB/support/Forever/Zones/areaIdToUiMapId.lua"
XPDB = "/mnt/user-data/uploads/AddOns/QuestieDB/support/Forever/QuestXP/xpDB-classic.lua"

RACE_BIT = {"Human": 1, "Orc": 2, "Dwarf": 4, "NightElf": 8, "Undead": 16, "Tauren": 32, "Gnome": 64, "Troll": 128}
HORDE_MASK = 2 | 16 | 32 | 128 | 512
ALLIANCE_MASK = 1 | 4 | 8 | 64 | 1024


def load():
    D = pickle.load(open(DB, "rb"))
    K = pickle.load(open(KEYS, "rb"))
    return D, K


def area_to_uimap():
    src = open(ZONES).read()
    out = {}
    for a, m in re.findall(r"\[(\d+)\]\s*=\s*(\d+)", src):
        out[int(a)] = int(m)
    return out


def quest_xp():
    xp = {}
    for a, lvl, v in re.findall(r"\[(\d+)\] = \{(\d+), (\d+)\}", open(XPDB).read()):
        xp[int(a)] = (int(lvl), int(v))
    return xp


def aslist(x, n=3):
    """QuestieDB lists come as Python lists or as {1: .., 2: ..} tables."""
    if isinstance(x, dict):
        return [x.get(i) for i in range(1, n + 1)]
    return list(x) + [None] * max(0, n - len(x))


class World:
    """uiMap percentages -> world yards (continent, x north, y west), from the game's own table."""

    def __init__(self, path="maps.json"):
        self.maps = {int(k): v for k, v in json.load(open(path))["maps"].items()}

    def to_world(self, uimap, px, py):
        m = self.maps.get(uimap)
        if not m:
            return None
        fx, fy = px / 100.0, py / 100.0
        # map across (fx) runs west->east = world y; map down (fy) runs north->south = world x
        return (m["c"], m["x0"] + (m["x1"] - m["x0"]) * fy, m["y0"] + (m["y1"] - m["y0"]) * fx)


COUNT_RE = re.compile(r"\b(?:kill|slay|get|bring|collect|gather|obtain|find|recover|retrieve|destroy|burn|use|place|plant|acquire|fetch)\s+(\d+)", re.I)


def counts_from_text(texts):
    if not texts:
        return []
    t = " ".join(x for x in texts if x)
    return [int(n) for n in COUNT_RE.findall(t)]


def build(race="Troll", faction_mask=HORDE_MASK, maxlevel=32, out="quests.json", maps="maps.json"):
    D, K = load()
    Q, N, O, I = D["Quest"], D["Npc"], D["Object"], D["Item"]
    qk, nk, okk, ik = K["Quest"], K["Npc"], K["Object"], K["Item"]
    a2m = area_to_uimap()
    xp = quest_xp()
    world = World(maps)
    rbit = RACE_BIT[race]
    fac = "H" if faction_mask == HORDE_MASK else "A"

    def q(id, key):
        r = Q.get(id)
        return None if r is None else r.get(qk[key])

    def n(id, key):
        r = N.get(id)
        return None if r is None else r.get(nk[key])

    def o(id, key):
        r = O.get(id)
        return None if r is None else r.get(okk[key])

    def it(id, key):
        r = I.get(id)
        return None if r is None else r.get(ik[key])

    def spawns_world(sp):
        pts = []
        if isinstance(sp, list):
            sp = dict(enumerate(sp))
        for area, lst in (sp or {}).items():
            m = a2m.get(int(area))
            if not m:
                continue
            for xy in lst:
                if not xy or xy[0] is None or xy[0] < 0:
                    continue
                w = world.to_world(m, xy[0], xy[1])
                if w:
                    pts.append(w)
        return pts

    def giver_points(refs):
        """startedBy / finishedBy: [[npcs], [objects], [items]] -> world points."""
        pts = []
        if not refs:
            return pts
        refs = aslist(refs)
        npcs = refs[0] if len(refs) > 0 and refs[0] else []
        objs = refs[1] if len(refs) > 1 and refs[1] else []
        for nid in npcs:
            # only givers friendly to your faction ("A", "H", "AH"; none listed: anyone)
            f = n(nid, "friendlyToFaction")
            if f and fac not in f:
                continue
            pts += [("n", nid, p) for p in spawns_world(n(nid, "spawns"))]
        for oid in objs:
            pts += [("o", oid, p) for p in spawns_world(o(oid, "spawns"))]
        return pts

    # dungeon areas (their quests need a group): the dungeon list's area ids and alternatives
    dsrc = open("/mnt/user-data/uploads/AddOns/QuestieDB/support/Forever/Zones/dungeons.lua").read()
    dungeon_areas = set()
    for main, alts in re.findall(r"\[(\d+)\]\s*=\s*\{\"[^\"]*\",\s*(\{[^}]*\}|nil)", dsrc):
        dungeon_areas.add(int(main))
        if alts != "nil":
            dungeon_areas.update(int(a) for a in re.findall(r"\d+", alts))
    # typical quest XP per quest level (median of the Classic table), for Forever's new quests
    by = {}
    for qq, (lv0, v) in xp.items():
        by.setdefault(lv0, []).append(v)
    xp_by_level = {lv0: sorted(vs)[len(vs) // 2] for lv0, vs in by.items()}
    quests = {}
    skipped = {"race": 0, "class": 0, "level": 0, "skill": 0, "rep": 0, "nogiver": 0, "elite": 0, "dungeon": 0, "escort": 0, "noxp": 0}
    dungeon_zones = set()
    for qid, r in Q.items():
        races = q(qid, "requiredRaces") or 0
        if races and not (races & rbit):
            skipped["race"] += 1
            continue
        if q(qid, "requiredClasses"):
            skipped["class"] += 1          # class quests: added per class later
            continue
        lvl = q(qid, "questLevel") or 0
        req = q(qid, "requiredLevel") or 1
        if lvl < 0:
            lvl = req
        if req > maxlevel or lvl > maxlevel + 3:
            skipped["level"] += 1
            continue
        if q(qid, "requiredSkill"):
            skipped["skill"] += 1
            continue
        if q(qid, "requiredMinRep"):
            skipped["rep"] += 1
            continue
        if (q(qid, "zoneOrSort") or 0) in dungeon_areas:
            skipped["dungeon"] += 1
            continue
        flags = q(qid, "questFlags") or 0
        sflags = q(qid, "specialFlags") or 0
        if sflags & 1:                     # repeatable
            continue
        x = xp.get(qid)
        est = False
        zone = q(qid, "zoneOrSort") or 0
        if (not x or x[1] <= 0) and qid >= 90000 and zone > 0 and zone not in (16593,) and lvl > 0:
            # a WoW Forever quest the XP table doesn't have yet: the typical XP of a Classic quest
            # of its level (flagged, so the guide can say it's an estimate)
            x = (lvl, xp_by_level.get(lvl, 0))
            est = True
        if not x or x[1] <= 0:
            skipped["noxp"] += 1
            continue
        start = giver_points(q(qid, "startedBy"))
        finish = giver_points(q(qid, "finishedBy"))
        if not start or not finish:
            skipped["nogiver"] += 1
            continue
        texts = q(qid, "objectivesText") or []
        txt = " ".join(t for t in texts if t).lower()
        if "escort" in txt or "protect" in txt or "accompany" in txt:
            skipped["escort"] += 1
            continue
        objs = aslist(q(qid, "objectives") or [], 6)
        counts = counts_from_text(texts)
        ci = 0
        work = []          # each: {kind, pts, count, level, drop}
        elite = False
        def take_count(default):
            nonlocal ci
            if ci < len(counts):
                c = counts[ci]
                ci += 1
                return max(1, min(40, c))
            return default
        # creatures to kill
        for e in (objs[0] if len(objs) > 0 and objs[0] else []):
            nid = e[0]
            rank = n(nid, "rank") or 0
            if rank and rank in (1, 2, 3):
                elite = True
            pts = spawns_world(n(nid, "spawns"))
            if pts:
                work.append({"kind": "kill", "npc": nid, "pts": pts, "count": take_count(8),
                             "level": n(nid, "maxLevel") or lvl, "rank": rank})
        # objects to use
        for e in (objs[1] if len(objs) > 1 and objs[1] else []):
            oid = e[0]
            pts = spawns_world(o(oid, "spawns"))
            if pts:
                work.append({"kind": "object", "obj": oid, "pts": pts, "count": take_count(1)})
        # items to collect: from mobs (drops) or objects
        for e in (objs[2] if len(objs) > 2 and objs[2] else []):
            iid = e[0]
            cnt = take_count(1)
            drops = it(iid, "npcDrops") or []
            odrops = it(iid, "objectDrops") or []
            pts, lv, rk = [], lvl, 0
            for nid in drops:
                rk = max(rk, n(nid, "rank") or 0)
                pts += spawns_world(n(nid, "spawns"))
                lv = n(nid, "maxLevel") or lv
            src = "drop"
            if not pts:
                for oid in odrops:
                    pts += spawns_world(o(oid, "spawns"))
                src = "object"
            if rk in (1, 2, 3):
                elite = True
            if pts:
                work.append({"kind": src, "item": iid, "pts": pts, "count": cnt, "level": lv,
                             "sources": len(drops) or len(odrops)})
        if elite:
            skipped["elite"] += 1
            continue
        quests[qid] = {
            "id": qid, "name": q(qid, "name"), "level": lvl, "req": req, "xp": x[1], "xplevel": x[0], "xpEstimated": est,
            "start": start, "finish": finish, "work": work,
            "pre": q(qid, "preQuestSingle") or [], "preGroup": q(qid, "preQuestGroup") or [],
            "excl": q(qid, "exclusiveTo") or [], "next": q(qid, "nextQuestInChain") or 0,
            "zone": q(qid, "zoneOrSort") or 0, "breadcrumbFor": q(qid, "breadcrumbForQuestId") or 0,
        }
    json.dump({"race": race, "quests": quests}, open(out, "w"))
    return quests, skipped


if __name__ == "__main__":
    qs, sk = build(*(sys.argv[1:2] or ["Troll"]))
    print(len(qs), "quests;", "skipped:", sk)
