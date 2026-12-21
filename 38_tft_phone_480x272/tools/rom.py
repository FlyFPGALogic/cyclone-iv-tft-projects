"""Generate Quartus ROM initializers from the original designs and Windows fonts."""
from pathlib import Path
import random, math
from PIL import Image, ImageDraw, ImageFont

root=Path(__file__).resolve().parents[1]
out=root/'quartus_prj'

bird=next(root.parent.glob('36_tft_*'))/'quartus_prj'
def write(name,seq,fmt='x'):
    (out/(name+'.mem')).write_text(''.join(format(n,fmt)+'\n' for n in seq))
def read(p,base=16):
    return [int(c,base) for c in p.read_text().split()]
def rgb(n):
    return ((n>>11)*255//31,(n>>5&63)*255//63,(n&31)*255//31)
def pack(r,g,b):
    return ((r>>3)<<11)|((g>>2)<<5)|(b>>3)
def texture(name,pal,indices,w,h):
    img=Image.new('RGB',(w,h))
    img.putdata([rgb(pal[n]) for n in indices])
    img=img.resize((w//2,h//2),Image.Resampling.BOX)
    img=img.quantize(colors=16)
    write(name,img.get_flattened_data())
    t=img.getpalette()
    write('palette' if name=='city' else 'alps_pal',[pack(*t[i:i+3]) for i in range(0,48,3)],'04x')
texture('city',read(bird/'palette.mem'),read(bird/'city.mem'),136,240)
write('type',[int(v>=2) for v in read(bird/'type.mem',2)])
# Skyline, 136 x 75 pixels with a banded solar disc and a perspective grid.
rng=random.Random(38)
sky=Image.new('P',(136,75))
d=ImageDraw.Draw(sky)
for y in range(53):
    for x in range(136):
        a=math.hypot((x-68)*.58,(y-43)*1.21)
        v=max(0,min(7,int(8-a/6.1+rng.random()*.6)))
        if (x-68)**2+(y-32)**2<19**2 and (y<30 or y%4!=2):
            v=15 if y<22 else 14 if y<28 else 13 if y<36 else 12
        sky.putpixel((x,y),v)
for i in range(56):
    x,y=rng.randrange(136),rng.randrange(3,28)
    if sky.getpixel((x,y))<6: sky.putpixel((x,y),rng.choice([5,8,9,11]))
for x,y in [(39,12),(93,8),(111,18)]:
    d.line((x-8,y+3,x,y),5);d.point((x,y),10)
for layer in range(3):
    x=-3
    while x<136:
        w=rng.randint(3+layer,6+layer*2)
        h=int(abs(x+w/2-68)*.34)+rng.randrange(2,17)-layer*5
        if h>0 and abs(x+w/2-68)>layer*6+3:
            top=52-h
            c=[4,2,0][layer]
            d.rectangle((x,top,x+w-1,52),c)
            d.line((x,top,x+w-2,top),c+2)
            if h>10 and rng.random()<.5:
                d.line((x+2,top,x+2,top-5),c);d.point((x+2,top-5),12)
            edge=x+w-1 if x<68 else x
            d.line((edge,top,edge,top+int(h*.55)),rng.choice([5,6,8,12]))
            for yy in range(top+2,52,3):
                for xx in range(x+1,x+w-1,2):
                    if rng.random()<.4:d.point((xx,yy),rng.choice([5,5,8,9,12]))
        x+=w
for x,h in [(9,39),(29,26),(99,29),(119,36)]:
    d.rectangle((x,53-h,x+6,52),1)
    d.rectangle((x+1,50-h,x+4,53-h),2)
    d.line((x+2,49-h,x+2,45-h),8);d.point((x+2,44-h),13)
    d.line((x+6,53-h,x+6,52),8)
    for y in range(55-h,52,3): d.line((x+1,y,x+4,y),rng.choice([4,5,6,9]))
d.line((0,52,135,52),8)
for xx in range(-120,260,19):
    d.line((68+(xx-68)//12,53,xx,74),4)
for y in [54,56,60,67]:d.line((0,y,135,y),4)
for y in range(53,75):
    for x in range(136):
        v=sky.getpixel((x,y))
        if abs(x-68)<rng.randrange(4,22) and rng.random()<.45:
            v=rng.choice([5,6,12,13] if y<62 else [3,4,5])
        sky.putpixel((x,y),max(0,v-max(0,y-65)//2))
write('alps',sky.get_flattened_data())
write('alps_pal',[0x0023,0x0846,0x106a,0x18ae,0x2153,0x321a,0x631f,0xa37f,
                  0x0477,0x065d,0x37ff,0xdfff,0xb29f,0xfc1b,0xfdf1,0xffb8],'04x')

# Each app uses four shades of its neon accent. The launcher supplies the hue.
icons=[]
for k in range(6):
    im=Image.new('P',(32,32))
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,31,31),8,2,outline=4)
    d.rounded_rectangle((1,1,30,30),7,1,outline=3)
    d.rounded_rectangle((2,2,29,18),6,2)
    d.rectangle((2,13,29,18),2)
    d.line((7,0,24,0),5);d.line((11,31,20,31),5)
    if k==0:
        d.ellipse((6,6,25,25),outline=5,width=2)
        d.line([(15,10),(15,16),(20,19)],6,2)
    if k==1:
        d.polygon([(5,11),(16,15),(24,8),(28,12),(24,12),(19,21),(10,24),(13,20)],5)
        d.polygon([(5,7),(17,13),(19,17),(12,16)],6)
        d.line((5,19,10,19),4)
    if k==2:
        d.polygon([(11,6),(26,15),(11,25)],5)
        d.polygon([(11,6),(26,15),(11,13)],6)
        d.line((7,10,7,21),4)
    if k==3:
        d.rounded_rectangle((6,8,25,24),3,outline=5,width=2)
        for x in (11,19): d.line((x,6,x,10),6,2)
        for x in (10,15,20):
            for y in (13,18):d.rectangle((x,y,x+1,y+1),6)
    if k==4:
        d.line((13,5,18,5),6,2);d.line((22,10,24,8),5,2)
        d.ellipse((7,8,24,25),outline=5,width=2)
        d.pieslice((11,12,20,21),270,355,6)
    if k==5:
        for x,y in ((9,18),(15,11),(21,16)):
            d.line((x,7,x,24),5,2);d.ellipse((x-2,y-2,x+3,y+3),6)
    icons.extend(im.get_flattened_data())
write('icons',icons)

# 96 slots. Double height numerals occupy two consecutive slots each.
glyphs=[0]*1536
def glyph(slot,ch,font,size,big=False):
    h=32 if big else 16
    mask=Image.new('L',(16,h))
    f=ImageFont.truetype('C:/Windows/Fonts/'+font,size)
    a,b,c,d=f.getbbox(ch)
    ImageDraw.Draw(mask).text(((16-c-a)//2,(h-d-b)//2),ch,font=f,fill=255)
    for y in range(h):
        glyphs[16*slot+y]=sum(1<<(15-x) for x in range(16) if mask.getpixel((x,y))>95)
for i,ch in enumerate('0123456789:.-+'):
    glyph(i,ch,'segoeuib.ttf',16)
for i,ch in enumerate('0123456789:'):
    # Chamfered seven-segment numerals.
    im=Image.new('1',(16,32))
    d=ImageDraw.Draw(im)
    if i==10:
        for y in (9,20):d.rectangle((6,y,8,y+2),1)
    else:
        bits=[0x3f,6,0x5b,0x4f,0x66,0x6d,0x7d,7,0x7f,0x6f][i]
        for bit,y in [(1,4),(64,15),(8,26)]:
            if bits&bit:d.polygon([(2,y+1),(4,y),(11,y),(13,y+1),(11,y+2),(4,y+2)],1)
        for bit,x,y in [(2,12,6),(4,12,17),(16,1,17),(32,1,6)]:
            if bits&bit:d.polygon([(x+1,y),(x+2,y+1),(x+2,y+7),(x+1,y+8),(x,y+7),(x,y+1)],1)
    for y in range(32):
        glyphs[(16+i*2)*16+y]=sum(1<<(15-x) for x in range(16) if im.getpixel((x,y)))
for j,word in enumerate(['时钟','飞鸟','视频','日期','秒表','显示','调整时间','调整日期','复位','开始','暂停','继续','取消','保存','主题','壁纸','亮度','年','月','日','时','分','秒','星期','日一二三四五六','RTC','本地']):
    slot=[38,40,42,44,46,48,50,54,58,60,62,64,66,68,70,72,74,76,77,78,79,80,81,82,84,91,94][j]
    for i,ch in enumerate(word): glyph(slot+i,ch,'msyh.ttc',15)
write('glyphs',glyphs,'04x')


