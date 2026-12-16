import sys
SMOKE=sys.argv[1]
import pickle,re,sys
from lupa.lua51 import LuaRuntime
D=pickle.load(open("db.pkl","rb")); K=pickle.load(open("keys.pkl","rb"))
L=LuaRuntime(unpack_returned_tuples=True)
def tolua(x):
    if isinstance(x,dict): return L.table_from({k:tolua(v) for k,v in x.items()})
    if isinstance(x,list): return L.table_from({i+1:tolua(v) for i,v in enumerate(x) if v is not None})
    return x
cache={}
import re as _re
def _types(f):
    t=open("/mnt/user-data/uploads/AddOns/QuestieDB/src/meta/"+f).read(); b=t[t.index("types = {"):]; b=b[:b.index("}")]
    return {int(a):c for a,c in _re.findall(r"\[(\d+)\]='(\w+)'",b)}
TY={"Quest":_types("questMeta.lua"),"Npc":_types("npcMeta.lua"),"Object":_types("objectMeta.lua"),"Item":_types("itemMeta.lua")}
def mkget(ent):
    d=D[ent]; ks=K[ent]
    def g(id,key):
        r=d.get(id)
        if r is None: return None
        idx=ks[key] if isinstance(key,str) else key
        v=r.get(idx)
        if v is None:
            t=TY[ent].get(idx)
            if t=="table": return L.table_from({})
            if t=="number": return 0
        if isinstance(v,(dict,list)):
            ck=(ent,id,idx)
            if ck not in cache: cache[ck]=tolua(v)
            return cache[ck]
        return v
    return g
zsrc=open("/mnt/user-data/uploads/AddOns/QuestieDB/support/Forever/Zones/areaIdToUiMapId.lua").read()
base=zsrc[zsrc.index("ZoneDB.private.areaIdToUiMapId = [[")+len("ZoneDB.private.areaIdToUiMapId = [["):]
base=base[:base.index("]]")]
xp={}
for f in ("xpDB-classic.lua",):
    for a,b,c in re.findall(r"\[(\d+)\] = \{(\d+), (\d+)\}",open("/mnt/user-data/uploads/AddOns/QuestieDB/support/Forever/QuestXP/"+f).read()):
        xp[int(a)]=[int(b),int(c)]
for a,b,c in re.findall(r"QuestXP.db\[(\d+)\] = \{(\d+), (\d+)\}",open("/mnt/user-data/uploads/AddOns/QuestieDB/support/Forever/QuestXP/xpDB-traces.lua").read()):
    xp[int(a)]=[int(b),int(c)]
G=L.globals()
G.py_qget=mkget("Quest"); G.py_nget=mkget("Npc"); G.py_oget=mkget("Object"); G.py_iget=mkget("Item")
G.py_qids=L.table_from(sorted(D["Quest"]))
G.zsrc=base; G.xpdb=tolua(xp)
G.py_nids=L.table_from(sorted(D["Npc"]))
G.py_iids=L.table_from(sorted(D["Item"]))
G.py_oids=L.table_from(sorted(D["Object"]))
L.execute(open("dbmock5.lua").read()+"\n"+open(SMOKE).read())
