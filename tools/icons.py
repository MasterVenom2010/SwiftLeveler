# Swift Leveler icon set: simple white glyphs drawn at 4x and scaled down, saved as 32x32 TGA.
from PIL import Image, ImageDraw
import math, struct, os
OUT='/home/claude/swiftleveler/SwiftLeveler/media/icons'
S=128; W=10  # canvas, stroke
def save(name, img):
    img=img.resize((32,32), Image.LANCZOS)
    hdr=struct.pack('<BBBHHBHHHHBB',0,0,2,0,0,0,0,0,32,32,32,8)
    px=bytearray()
    for y in range(31,-1,-1):
        for x in range(32):
            r,g,b,a=img.getpixel((x,y)); px+=bytes([255,255,255,a])
    open(os.path.join(OUT,name+'.tga'),'wb').write(hdr+px)
def new():
    im=Image.new('RGBA',(S,S),(0,0,0,0)); return im, ImageDraw.Draw(im)
F=(255,255,255,255)
def ring(d,cx,cy,r,w=W): d.ellipse([cx-r,cy-r,cx+r,cy+r],outline=F,width=w)
def disc(d,cx,cy,r): d.ellipse([cx-r,cy-r,cx+r,cy+r],fill=F)
def line(d,pts,w=W): d.line(pts,fill=F,width=w,joint='curve'); [disc(d,x,y,w/2-0.5) for x,y in (pts[0],pts[-1])]
def arc(d,cx,cy,r,a0,a1,w=W): d.arc([cx-r,cy-r,cx+r,cy+r],a0,a1,fill=F,width=w)
def poly(d,pts): d.polygon(pts,fill=F)
icons={}
def icon(f): icons[f.__name__.replace('_','-')]=f; return f
@icon
def gear(d):
    for i in range(8):
        a=i*math.pi/4; cx,cy=64+math.cos(a)*42,64+math.sin(a)*42
        poly(d,[(64+math.cos(a-0.22)*34,64+math.sin(a-0.22)*34),(cx+math.cos(a-1.4)*0,cy),(64+math.cos(a+0.22)*34,64+math.sin(a+0.22)*34)])
        d.rectangle([cx-9,cy-9,cx+9,cy+9],fill=F) if False else disc(d,cx,cy,10)
    disc(d,64,64,34); d.ellipse([50,50,78,78],fill=(0,0,0,0))
@icon
def search(d): ring(d,54,54,30,12); line(d,[(78,78),(108,108)],14)
@icon
def star(d):
    pts=[]
    for i in range(10):
        r=52 if i%2==0 else 22; a=-math.pi/2+i*math.pi/5; pts.append((64+math.cos(a)*r,66+math.sin(a)*r))
    poly(d,pts)
@icon
def star_line(d):
    pts=[]
    for i in range(11):
        r=50 if i%2==0 else 22; a=-math.pi/2+i*math.pi/5; pts.append((64+math.cos(a)*r,66+math.sin(a)*r))
    d.line(pts,fill=F,width=8,joint='curve')
@icon
def pin(d):
    disc(d,64,48,32); poly(d,[(36,62),(92,62),(64,114)]); d.ellipse([52,36,76,60],fill=(0,0,0,0))
@icon
def check(d): line(d,[(26,66),(52,92),(104,36)],14)
@icon
def cross(d): line(d,[(34,34),(94,94)],13); line(d,[(94,34),(34,94)],13)
@icon
def skip(d): poly(d,[(22,30),(62,64),(22,98)]); poly(d,[(62,30),(102,64),(62,98)]); d.rectangle([100,30,110,98],fill=F)
@icon
def pause(d): d.rounded_rectangle([34,28,56,100],5,fill=F); d.rounded_rectangle([72,28,94,100],5,fill=F)
@icon
def play(d): poly(d,[(38,26),(102,64),(38,102)])
@icon
def lock(d):
    d.line([(42,62),(42,40)],fill=F,width=11); d.line([(86,62),(86,40)],fill=F,width=11); d.arc([42-5,18-5+0,86+5,62+5-0],180,360,fill=F,width=11); d.rounded_rectangle([28,58,100,110],10,fill=F)
@icon
def unlock(d): d.rounded_rectangle([28,58,100,110],10,fill=F); arc(d,76,44,22,180,360,11); line(d,[(98,44),(98,58)],11)
@icon
def layers(d):
    for y in (40,64,88):
        d.polygon([(64,y-22),(108,y),(64,y+22),(20,y)],outline=F,width=8) if y!=40 else poly(d,[(64,y-22),(108,y),(64,y+22),(20,y)])
@icon
def list(d):
    for y in (34,64,94): disc(d,26,y,8); line(d,[(46,y),(106,y)],11)
@icon
def sliders(d):
    for y,x in ((34,80),(64,44),(94,72)): line(d,[(20,y),(108,y)],8); disc(d,x,y,13)
@icon
def reset(d): arc(d,64,64,38,40,330,12); poly(d,[(96,26),(106,62),(72,54)])
@icon
def bug(d):
    d.ellipse([40,40,88,108],fill=F); disc(d,64,34,15)
    for y in (58,76,94): line(d,[(22,y-6),(44,y)],7); line(d,[(106,y-6),(84,y)],7)
@icon
def exclaim(d): d.rounded_rectangle([54,16,74,82],8,fill=F); disc(d,64,104,11)
@icon
def question(d): arc(d,64,44,26,200,420,13); line(d,[(64,70),(64,80)],13); disc(d,64,106,10)
@icon
def sword(d): line(d,[(30,98),(96,32)],12); poly(d,[(96,32),(110,18),(104,40)]); line(d,[(30,74),(54,98)],11); line(d,[(22,106),(34,94)],12)
@icon
def bag(d): d.rounded_rectangle([24,46,104,112],16,fill=F); arc(d,64,46,20,180,360,10)
@icon
def trash(d): d.rounded_rectangle([34,40,94,112],8,fill=F); line(d,[(22,32),(106,32)],10); d.rectangle([52,18,76,30],fill=F)
@icon
def compass(d): ring(d,64,64,46,9); poly(d,[(64,26),(76,64),(64,102),(52,64)]); disc(d,64,64,6)
@icon
def book(d): d.polygon([(16,30),(60,38),(60,106),(16,98)],fill=F); d.polygon([(112,30),(68,38),(68,106),(112,98)],fill=F)
@icon
def map(d): poly(d,[(14,30),(46,20),(46,104),(14,114)]); poly(d,[(50,20),(78,30),(78,114),(50,104)]); poly(d,[(82,30),(114,20),(114,104),(82,114)])
@icon
def home(d): poly(d,[(64,16),(116,62),(12,62)]); d.rectangle([28,60,100,112],fill=F); d.rectangle([54,80,74,112],fill=(0,0,0,0))
@icon
def clock(d): ring(d,64,64,46,10); line(d,[(64,64),(64,34)],10); line(d,[(64,64),(86,76)],10)
@icon
def plus(d): line(d,[(64,22),(64,106)],14); line(d,[(22,64),(106,64)],14)
@icon
def chevron_down(d): line(d,[(26,46),(64,84),(102,46)],14)
@icon
def chevron_right(d): line(d,[(46,26),(84,64),(46,102)],14)
@icon
def chevron_left(d): line(d,[(82,26),(44,64),(82,102)],14)
@icon
def eye(d): d.ellipse([10,34,118,94],outline=F,width=10); disc(d,64,64,18)
@icon
def move(d):
    line(d,[(64,18),(64,110)],9); line(d,[(18,64),(110,64)],9)
    for p in ([(64,10),(50,30),(78,30)],[(64,118),(50,98),(78,98)],[(10,64),(30,50),(30,78)],[(118,64),(98,50),(98,78)]): poly(d,p)
@icon
def palette(d):
    d.ellipse([12,16,116,112],fill=F)
    for x,y in ((40,46),(64,34),(88,46),(92,72)): d.ellipse([x-9,y-9,x+9,y+9],fill=(0,0,0,0))
    d.ellipse([34,70,60,96],fill=(0,0,0,0))
@icon
def share(d): line(d,[(64,86),(64,20)],11); poly(d,[(64,10),(90,40),(38,40)]); line(d,[(30,64),(22,64),(22,110),(106,110),(106,64),(98,64)],10)
@icon
def key(d): ring(d,40,64,22,11); line(d,[(62,64),(112,64)],11); line(d,[(96,64),(96,84)],11); line(d,[(110,64),(110,80)],11)
@icon
def dots(d):
    for x in (28,64,100): disc(d,x,64,11)
@icon
def heart(d): disc(d,44,50,26); disc(d,84,50,26); poly(d,[(20,62),(108,62),(64,110)])
@icon
def reload(d): arc(d,64,64,40,200,350,11); arc(d,64,64,40,20,170,11); poly(d,[(104,46),(108,72),(84,62)]); poly(d,[(24,82),(20,56),(44,66)])
@icon
def flag(d): line(d,[(30,18),(30,112)],10); poly(d,[(34,20),(104,34),(34,70)])
@icon
def dungeon(d): d.pieslice([24,18,104,98],180,360,fill=F); d.rectangle([24,56,104,112],fill=F); d.pieslice([44,44,84,84],180,360,fill=(0,0,0,0)); d.rectangle([44,64,84,112],fill=(0,0,0,0))
@icon
def hammer(d): line(d,[(40,108),(76,60)],12); d.polygon([(54,40),(88,14),(114,44),(80,70)],fill=F)
@icon
def users(d): disc(d,46,40,18); d.pieslice([14,62,78,130],180,360,fill=F); disc(d,88,44,15); d.pieslice([64,68,116,124],180,360,fill=F)
@icon
def compact(d):
    for y in (40,64,88): line(d,[(24,y),(104,y)],9)
@icon
def transparent(d): ring(d,64,64,44,9); d.pieslice([20,20,108,108],90,270,fill=F)
@icon
def sparkle(d): poly(d,[(64,10),(76,52),(118,64),(76,76),(64,118),(52,76),(10,64),(52,52)])
@icon
def keyboard(d):
    d.rounded_rectangle([10,34,118,96],10,outline=F,width=8)
    for x in range(28,108,18):
        for y in (52,68): d.rectangle([x-4,y-4,x+4,y+4],fill=F)
    d.rectangle([40,80,88,86],fill=F)
@icon
def info(d): ring(d,64,64,48,9); d.rounded_rectangle([57,54,71,94],5,fill=F); disc(d,64,38,8)
@icon
def warning(d): d.polygon([(64,14),(118,108),(10,108)],outline=F,width=10); d.rounded_rectangle([58,44,70,80],5,fill=F); disc(d,64,92,7)
@icon
def fly(d): poly(d,[(14,70),(114,20),(70,112),(60,78)])
@icon
def hearth(d): d.rounded_rectangle([30,18,98,110],30,fill=F); disc(d,64,58,16)
@icon
def train(d): ring(d,64,50,24,11); d.rounded_rectangle([30,80,98,110],12,fill=F); line(d,[(64,70),(64,84)],10)
@icon
def talent(d): line(d,[(64,110),(64,30)],10); line(d,[(64,70),(30,40)],9); line(d,[(64,60),(98,32)],9); disc(d,64,24,12); disc(d,26,36,11); disc(d,102,28,11)
@icon
def gamepad(d):
    d.rounded_rectangle([10,36,118,96],28,fill=F)
    line(d,[(38,58),(38,76)],7); line(d,[(29,67),(47,67)],7)
    for x,y in ((88,58),(100,70)): d.ellipse([x-6,y-6,x+6,y+6],fill=(0,0,0,0))
@icon
def terminal(d): d.rounded_rectangle([10,22,118,106],12,outline=F,width=9); line(d,[(32,50),(50,64),(32,78)],9); line(d,[(60,82),(90,82)],9)
@icon
def window(d): d.rounded_rectangle([12,20,116,108],12,outline=F,width=9); line(d,[(14,44),(114,44)],9)
@icon
def coin(d): ring(d,64,64,44,10); d.rectangle([58,40,70,88],fill=F)
@icon
def explore(d): ring(d,40,74,24,10); ring(d,88,74,24,10); line(d,[(58,58),(70,58)],10); line(d,[(22,60),(34,30)],10); line(d,[(106,60),(94,30)],10)
@icon
def paw(d):
    d.ellipse([38,62,90,108],fill=F)
    for x,y in ((28,50),(50,30),(78,30),(100,50)): disc(d,x,y,12)
@icon
def scroll(d): d.rounded_rectangle([28,20,100,108],10,fill=F); [d.line([(40,y),(88,y)],fill=(0,0,0,0),width=7) for y in (44,64,84)]
@icon
def trophy(d): d.pieslice([26,10,102,86],0,180,fill=F); d.rectangle([26,10,102,48],fill=F); d.rectangle([56,80,72,100],fill=F); d.rounded_rectangle([36,98,92,114],5,fill=F)
@icon
def skull(d): disc(d,64,54,40); d.rounded_rectangle([42,72,86,110],8,fill=F); d.ellipse([40,42,58,62],fill=(0,0,0,0)); d.ellipse([70,42,88,62],fill=(0,0,0,0))
@icon
def logo(d): poly(d,[(64,6),(78,50),(122,64),(78,78),(64,122),(50,78),(6,64),(50,50)]); d.ellipse([54,54,74,74],fill=(0,0,0,0))
for name,f in icons.items():
    im,d=new(); f(d); save(name,im)
print(len(icons),'icons')
