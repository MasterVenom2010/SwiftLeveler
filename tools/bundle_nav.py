import os, re, shutil, sys
SRC = os.environ.get("POLESTAR_SRC", "/mnt/user-data/uploads/AddOns")
DST = sys.argv[1]
REPL = [
    (b"PolestarPathData", b"SwiftLevelerPathData"),
    (b"PolestarNavChokepoints", b"SwiftLevelerNavChokepoints"),
    (b"Polestar_NavEngine", b"SwiftLeveler_NavEngine"),
    (b"Polestar_NavCosts", b"SwiftLeveler_NavCosts"),
    (b'"Polestar_Nav_EK"', b'"SwiftLeveler_Nav_EK"'),
    (b'"Polestar_Nav_Kalimdor"', b'"SwiftLeveler_Nav_Kalimdor"'),
    (b"Polestar and Polestar.Nav and Polestar.Nav.danger", b"SwiftLeveler_NavPolicy and SwiftLeveler_NavPolicy.danger"),
    (b"Polestar and Polestar.Nav and Polestar.Nav.travel", b"SwiftLeveler_NavPolicy and SwiftLeveler_NavPolicy.travel"),
]
HDR = {
 "SwiftLeveler_Nav": ("Swift Leveler Nav", "Walking router for Swift Leveler's line, from Polestar's router (GPL-3.0) which started from Shortest Path Forever by Cillian Berragan. Loaded on demand.", "SwiftLeveler"),
 "SwiftLeveler_Nav_EK": ("Swift Leveler Nav (Eastern Kingdoms)", "Walking maps of the Eastern Kingdoms from Polestar (GPL-3.0), built from Leffe's navigation maps. Loaded on demand.", "SwiftLeveler_Nav"),
 "SwiftLeveler_Nav_Kalimdor": ("Swift Leveler Nav (Kalimdor)", "Walking maps of Kalimdor from Polestar (GPL-3.0), built from Leffe's navigation maps. Loaded on demand.", "SwiftLeveler_Nav"),
}
def toc_files(path):
    out=[]
    for line in open(path, encoding="utf-8"):
        s=line.strip()
        if s and not s.startswith("#"): out.append(s)
    return out
for src, dst in [("Polestar_Nav","SwiftLeveler_Nav"),("Polestar_Nav_EK","SwiftLeveler_Nav_EK"),("Polestar_Nav_Kalimdor","SwiftLeveler_Nav_Kalimdor")]:
    s = os.path.join(SRC, src); d = os.path.join(DST, dst)
    shutil.rmtree(d, ignore_errors=True)
    files = toc_files(os.path.join(s, src + ".toc"))
    need = set(f.replace("\\","/") for f in files)
    if src == "Polestar_Nav":
        for line in open(os.path.join(s,"Nav","Nav.xml")):
            m = re.search(r'file="([^"]+)"', line)
            if m: need.add("Nav/"+m.group(1))
        need |= {"LICENSE","CREDITS.md"}
    for rel in sorted(need):
        a = os.path.join(s, rel)
        if not os.path.exists(a): print("MISSING", src, rel); continue
        b = os.path.join(d, rel); os.makedirs(os.path.dirname(b), exist_ok=True)
        data = open(a,"rb").read()
        if rel.endswith((".lua",".xml")):
            for x,y in REPL: data = data.replace(x,y)
        open(b,"wb").write(data)
    if dst == "SwiftLeveler_Nav":
        shutil.copy(os.path.join(os.path.dirname(__file__), "nav_extra", "Policy.lua"), os.path.join(d, "Policy.lua"))
        files = files + ["Policy.lua"]
    t, n, dep = HDR[dst]
    toc = ["## Interface: 16001", f"## Title: {t}", f"## Notes: {n}",
           "## Author: soul3ater_ (Swift Leveler); router and maps from Polestar by Fitz (github.com/fitzforge/polestar), router started from Shortest Path Forever by Cillian Berragan; maps from Leffe's navigation maps",
           "## Version: 2.2.0", "## Category: Swift Leveler", "## Group: SwiftLeveler", "## LoadOnDemand: 1",
           f"## Dependencies: {dep}", "## X-License: GPL-3.0-or-later", ""]
    open(os.path.join(d, dst + ".toc"), "w", newline="\r\n").write("\n".join(toc + files) + "\n")
    print(dst, len(files), "files")
