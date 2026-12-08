import collections
ZN = {14:'Durotar',363:'Valley of Trials',17:'Barrens',1637:'Orgrimmar',215:'Mulgore',406:'Stonetalon',331:'Ashenvale',400:'Thousand Needles',130:'Silverpine',85:'Tirisfal',267:'Hillsbrad',1638:'Thunder Bluff',15:'Dustwallow',405:'Desolace',33:'Stranglethorn',220:'Red Cloud Mesa',154:'Deathknell',40:'Westfall',45:'Arathi',1497:'Undercity',36:'Alterac',8:'Swamp of Sorrows',44:'Redridge'}
def zones(W, st):
    seq=[]
    for k,qid,pos,t,L,how in st.steps:
        if k=='T':
            z=str(ZN.get(W.Q[qid]['zone'],W.Q[qid]['zone']))
            if not seq or seq[-1][0]!=z: seq.append([z,L,L,1,t])
            else: seq[-1][2]=L; seq[-1][3]+=1
    return seq
def show(W, st):
    for z,a,b,n,t in zones(W, st): print(f"{z:18s} lvl {a:2d}-{b:2d}  {n:3d} turn-ins  at {t/3600:5.1f} h")
    hows=collections.Counter((h.split()[0] if h else '-') for k,qid,pos,t,L,h in st.steps if k in 'AT'); print(dict(hows))
    print("flight points learned", len(st.known), "| time %.1f h, grinding %.1f h, quests %d, kills %d" % (st.t/3600, st.grind/3600, len(st.done), st.kills))
