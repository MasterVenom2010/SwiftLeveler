import random, math
RUN=7.0
def gen(seed):
    r=random.Random(seed)
    qs=[]
    # a few clusters of overlapping quest areas, plus lone quests, on a 2500 yd map
    for c in range(r.randint(3,5)):
        cx,cy=r.uniform(0,2500),r.uniform(0,2500)
        for k in range(r.randint(1,4)):
            qs.append(dict(x=cx+r.uniform(-60,60),y=cy+r.uniform(-60,60),xp=r.choice([400,550,700,900,1100]),
                           kills=r.choice([0,0,6,8,10]),work=r.uniform(90,240)))
    for k in range(r.randint(3,6)):
        qs.append(dict(x=r.uniform(0,2500),y=r.uniform(0,2500),xp=r.choice([700,900,1200,1500]),kills=r.choice([0,0,8]),work=r.uniform(90,240)))
    return qs
MOB=16*5+45
def real_xp(q,rest):  # what you actually get: quest XP + kill XP (+ rested bonus on kills)
    k=q['kills']*MOB; b=min(k,rest); return q['xp']+k+b, b
def d(a,b): return math.hypot(a['x']-b['x'],a['y']-b['y'])
def plan_old(pos,qs,rest):
    return max(qs,key=lambda q:q['xp']/max(5,d(pos,q)/RUN+q['work']))
def plan_new(pos,qs,rest):
    sc={}
    for q in qs:
        k=q['kills']*MOB; kx=k+min(k,rest)
        xp=q['xp']+kx; work=q['work']
        for o in qs:
            if o is not q and d(o,q)<=130:
                ko=o['kills']*MOB; xp+=o['xp']+ko+min(ko,rest); work+=o['work']
        sc[id(q)]=max(q['xp']/max(5,d(pos,q)/RUN+q['work']), xp/max(5,d(pos,q)/RUN+work))
    top=sorted(qs,key=lambda q:-sc[id(q)])[:6]
    def val(q): k=q['kills']*MOB; return q['xp']+k+min(k,rest)
    best=None;bv=None
    for a in top:
        nv=0
        for b in top:
            if b is a: continue
            v=val(b)/max(5,d(a,b)/RUN+b['work']); nv=max(nv,v)
        v=sc[id(a)]+nv*0.5
        if bv is None or v>bv: best,bv=a,v
    return best
def run(plan,qs,rest0,target):
    qs=[dict(q) for q in qs]; pos=dict(x=1250,y=1250); t=0; xp=0; rest=rest0
    while qs and xp<target:
        q=plan(pos,qs,rest)
        t+=d(pos,q)/RUN+q['work']; g,b=real_xp(q,rest); xp+=g; rest-=b
        pos=q; qs.remove(q)
    return t if xp>=target else None
res=[]
for seed in range(400):
    qs=gen(seed); rest=random.Random(seed+7).choice([0,0,3000,6000])
    total=sum(real_xp(q,0)[0] for q in qs)
    tgt=total*0.6
    a=run(plan_old,qs,rest,tgt); b=run(plan_new,qs,rest,tgt)
    if a and b: res.append((a,b))
old=sum(a for a,b in res); new=sum(b for a,b in res)
better=sum(1 for a,b in res if b<a-1); worse=sum(1 for a,b in res if b>a+1)
print(f"maps: {len(res)}  time to the same XP: old {old/len(res)/60:.1f} min, new {new/len(res)/60:.1f} min  ({(1-new/old)*100:.1f}% faster)")
print(f"new faster on {better} maps, slower on {worse}, same on {len(res)-better-worse}")
