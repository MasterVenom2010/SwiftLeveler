import base64, cbor2, re, pickle, sys
src="/mnt/user-data/uploads/AddOns/QuestieDB/QuestieDB_Forever.toc"
kv={}
for line in open(src,encoding="utf-8"):
    if line.startswith("## X-"):
        k,_,v=line[3:].rstrip("\n").partition(": ")
        kv[k]=v
def get(k):
    v=kv.get(k)
    if v is None: return None
    m=re.match(r"^~(\d+)~$",v)
    if m: v="".join(kv[f"{k}-{i}"] for i in range(1,int(m.group(1))+1))
    return v
def dec(k):
    v=get(k)
    return None if v is None else cbor2.loads(base64.b64decode(v))
def row(ent,i,types):
    s=dec(f"X-{ent}-{i}-S")
    if s is None: return None
    out={}
    for f,t in types.items():
        if t=="table":
            p=s.get("p",0)
            if (p>>(f-1))&1: out[f]=dec(f"X-{ent}-{i}-{f}")
        elif f in s: out[f]=s[f]
    return out
