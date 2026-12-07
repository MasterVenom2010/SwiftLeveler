import sys, re, json
SQL = sys.argv[1]
want = {"creature","gameobject","creature_questrelation","creature_involvedrelation","gameobject_questrelation","gameobject_involvedrelation","quest_template","gameobject_template","gameobject_loot_template"}
cols = {}
rows = {t: [] for t in want}
cur = None
def tuples(s):
    i, n = 0, len(s)
    while i < n:
        if s[i] != '(':
            i += 1; continue
        i += 1; vals = []; tok = []; inq = False
        while i < n:
            ch = s[i]
            if inq:
                if ch == '\\': tok.append(s[i+1]); i += 2; continue
                if ch == "'": inq = False; i += 1; continue
                tok.append(ch); i += 1; continue
            if ch == "'": inq = True; i += 1; continue
            if ch == ',': vals.append(''.join(tok)); tok = []; i += 1; continue
            if ch == ')': vals.append(''.join(tok)); i += 1; break
            tok.append(ch); i += 1
        yield vals
with open(SQL, encoding="utf-8", errors="replace") as f:
    table = None
    for line in f:
        m = re.match(r"CREATE TABLE `(\w+)`", line)
        if m:
            table = m.group(1); 
            if table in want: cols[table] = []
            continue
        if table in want and line.startswith("  `") and table in cols and not line.startswith("INSERT"):
            cols[table].append(re.match(r"  `(\w+)`", line).group(1))
            continue
        m = re.match(r"INSERT INTO `(\w+)` VALUES ", line)
        if m and m.group(1) in want:
            t = m.group(1)
            for v in tuples(line[m.end():]):
                rows[t].append(v)
json.dump({"cols": cols, "rows": {t: rows[t] for t in rows}}, open(sys.argv[2], "w"))
for t in rows: print(t, len(cols.get(t, [])), len(rows[t]))
