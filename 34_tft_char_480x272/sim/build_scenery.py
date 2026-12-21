"""Generate a 272x150 indexed pixel-art banner and RGB565 lookup for Quartus."""
import math
import random
from pathlib import Path
from bisect import bisect_right

root = Path(__file__).resolve().parents[1]
rng = random.Random(1627)
width, height = 272, 150
pixels = [[0]*width for _ in range(height)]
def rgb(s):
    return tuple(bytes.fromhex(s))
def blend(a,b,f):
    return tuple(round(x+(y-x)*f) for x,y in zip(a,b))
def ramp(*keys):
    colors=[]
    for (i,a),(j,b) in zip(keys,keys[1:]):
        colors.extend(blend(rgb(a),rgb(b),k/(j-i)) for k in range(j-i))
    return colors+[rgb(keys[-1][1])]
colors = ramp((0,"112543"),(8,"265481"),(16,"6296ae"),(22,"f4b993"),(27,"ffdc9b"))
colors += list(map(rgb,[
    "fff6c7","ffe8aa","ffe1bb","b8d5db", # 28 - sun and stars
    "c68d88","aa8390","92809a","78779a", # 32 - distant peaks
    "536589","596e8e","6c8099","8596a6", # 36 - mountains
    "ffcfaa","e6a493","bd8d90","937f96", # 40 - sunset faces
    "29496b","325679","426586","527794", # 44 - foothills
    "0c1e32","102b45","163855","214969", # 48 - pines
    "486d88","577e94","7292a0","9ca9ac", # 52 - waves
    "cdac9c","edb89a","ffcd98","ffedb3", # 56 - wake
    "081625","0b2034","16334a","315371"  # 60 - foreground
]))
assert len(colors)==64
def dot(x,y,c):
    if 0<=x<width and 0<=y<height: pixels[y][x]=c
def span(x,y,n,c):
    for i in range(n): dot(x+i,y,c)
def ridge(knots,rough):
    values=[]
    for (a,u),(b,v) in zip(knots,knots[1:]):
        for x in range(a,b):
            values.append(round(u+(x-a)*(v-u)/(b-a)+rough*(.45*math.sin(x*.74)+.55*math.sin(x*.28)+rng.uniform(-.57,.57))))
    return values
# Twilight sky and the sun, slightly right of centre.
for y in range(height):
    for x in range(width):
        r=math.hypot(x-182,y-58)
        lum=y*.285 + 5.7*max(0,1-r/110) + 3*max(0,1-r/41)
        band=int(lum + .3*((x+y)%2))
        dot(x,y,28 if r<=20 else 29 if r<=20.5 else min(27,band))
for i in range(54):
    x,y=rng.randrange(width),rng.randrange(37)
    dot(x,y,rng.choice([12,14,16,31]))
for x,y in [(43,22),(232,16),(137,33)]:
    span(x-1,y,3,31)
    dot(x,y-1,31);dot(x,y+1,31);dot(x,y,28)
# Long, broken, warm cloud highlights.
for x,y,n in [(10,48,68),(81,42,35),(148,64,49),(180,70,76),(220,44,69),(-14,39,39),(117,55,28)]:
    for j in range(11):
        k=rng.randrange(n)
        span(x+k,y+rng.randrange(-2,3),rng.randrange(3,5+n//3),min(26,int(y*.28)+rng.randrange(3,7)))
# Three small gulls.
for x,y,s in [(112,24,4),(125,17,3),(96,29,2)]:
    for i in range(-s,s+1):
        dot(x+i,y-round(min(2,abs(i)*.65)),48)
# A sequence of ridgelines, with sharply lit faces on the sunward side.
layers=[
([(0,72),(21,70),(53,79),(92,65),(109,73),(132,60),(156,79),(173,73),(188,78),(213,66),(230,76),(255,61),(272,62)],1.3,35),
([(0,66),(16,60),(27,57),(37,61),(55,42),(62,48),(68,46),(94,68),(110,71),(138,88),(159,86),(173,90),(204,78),(214,79),(235,58),(242,61),(259,50),(272,59)],1.5,36),
([(0,75),(15,78),(27,74),(43,80),(57,77),(82,89),(96,85),(121,94),(143,97),(160,93),(175,98),(205,89),(214,91),(235,81),(252,77),(272,72)],1.2,44)]
for layer,(knots,noise,base) in enumerate(layers):
    edge=ridge(knots,noise)
    for x,top in enumerate(edge):
        for y in range(top,107):
            h=y-top
            if layer==0:
                c=32+min(3,abs(x-182)//21)
            elif layer==1:
                side=1 if x<182 else -1
                p=max(0,min(271,x-side*round(h*.60)))
                gradient= edge[min(271,p+3)]-edge[max(0,p-3)]
                c=36+min(3,h//16)
                if gradient*side>1 and h<max(0,(86-top)*.55+math.sin(x*.32)*3):
                    c=40+min(3,h//4+int(gradient*side<5))
                if top<61 and h<2 and gradient*side>=-1: c=40
            else:
                c=44+min(3,h//8)
            dot(x,y,c)
def pine(x,y,h,c):
    for k in range(h):
        half=int(k*(.105+.065*math.sin(k*1.87)))
        for z in range(-half,half+1):
            dot(x+z,y-h+k+int(abs(z)*.65)+rng.randrange(2),c)
        dot(x,y-h+k,c)
for knots,c in [
    ([(0,82),(38,88),(64,95),(93,99),(107,102),(144,105),(165,105),(198,103),(224,100),(272,83)],51),
    ([(0,90),(39,95),(61,100),(93,104),(136,107),(192,107),(235,102),(272,94)],50)]:
    for x,top in enumerate(ridge(knots,.7)):
        for y in range(top,107): dot(x,y,c)
        if rng.random()<.6: pine(x,top+1,rng.randint(2,4+(107-top)//3),c)
# Layered ripples and narrow path of sunlight on the water.
for y in range(107,150):
    depth=y-107
    for x in range(width):
        v=int(6-depth*.22-abs(x-182)*.041)
        dot(x,y,52+min(5,v) if v>=0 else 51 if v>=-2 else 63 if v>=-4 else 49)
    for k in range(16):
        x=rng.randrange(width)
        span(x,y,rng.randint(2,19),rng.choice([51,52,53] if depth<16 else [50,51,63]))
    for k in range(6):
        x=int(rng.gauss(181,8+depth*.48))
        span(x,y,rng.randint(2,14),rng.choice([56,57,58,59] if depth<15 else [54,55,56]))
# Forest promontories with near-black silhouettes framing the lake.
for knots,c,tall in [
    ([(0,93),(30,99),(59,106),(76,109),(101,112),(112,114),(113,152),(272,152)],49,18),
    ([(0,152),(217,152),(218,113),(243,109),(272,102)],48,14),
    ([(0,104),(20,112),(37,117),(60,126),(82,129),(114,138),(164,149),(188,149),(228,138),(249,125),(272,113)],61,33),
    ([(0,111),(24,119),(44,129),(67,134),(88,142),(127,145),(153,147),(192,146),(217,144),(235,139),(250,132),(272,124)],60,44)]:
    for x,top in enumerate(ridge(knots,.8)):
        if top>=150: continue
        # Leave room below the peninsulas for the reflected ridgelines.
        end = 150
        if c==49: end=round(126-x*.105)
        if c==48: end=round(114+(x-218)*.22)
        for y in range(top,end): dot(x,y,c)
        h=int(tall*(1-min(x,271-x)/78))
        if h>3 and rng.random()<.41: pine(x,top+1,rng.randint(h//3,h),c)
for x,y,h in [(11,120,65),(29,133,47),(47,135,36),(260,136,60),(244,140,44),(226,145,26)]:
    pine(x,y,h,60)
for y in range(147,150): span(0,y,width,60)
def rom(name,bits,data):
    (root/"quartus_prj"/name).write_text("".join(f"{v:0{bits}b}\n" for v in data),encoding="ascii")
rom("sky_lo.mem",4,(v&15 for row in pixels for v in row))
rom("sky_hi.mem",2,(v>>4 for row in pixels for v in row))
with (root/"rtl"/"landscape.v").open("w",encoding="ascii") as f:
    print("""// Indexed landscape. Two ROMs share an address and use 30 M9K blocks.
module landscape(input wire clk, input wire [15:0] addr, output reg [15:0] rgb);
reg [3:0] lo [0:40799];
reg [1:0] hi [0:40799];
initial begin
    $readmemb("sky_lo.mem",lo);
    $readmemb("sky_hi.mem",hi);
end
reg [5:0] index;
always @(posedge clk) index <= {hi[addr],lo[addr]};
always @* begin
    case (index)""",file=f)
    for i,(r,g,b) in enumerate(colors):
        c=(r>>3)<<11 | (g>>2)<<5 | b>>3
        print(f"        6'd{i}: rgb=16'h{c:04x};",file=f)
    print("    endcase\nend\nendmodule",file=f)
