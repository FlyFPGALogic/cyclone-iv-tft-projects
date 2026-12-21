"""Generate Quartus ROM initializers from the original designs and Windows fonts."""
from pathlib import Path
import re
from PIL import Image, ImageDraw, ImageFont

root=Path(__file__).resolve().parents[1]
out=root/'quartus_prj'
clock=next(root.parent.glob('34_tft_*'))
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
    if name=='alps':
        # Preserve the sun, snow peaks, lake reflections and dark tree line.
        ramp=[0x08a4,0x0906,0x1128,0x118a,0x19ec,0x224e,0x2aaf,0x3b72,
              0x5434,0x5331,0x6b92,0x94b4,0xc575,0xfe95,0xff34,0xffdc]
        colors=[rgb(n) for n in ramp]
        def nearest(pt):
            return min(range(16),key=lambda j:sum((a-b)**2 for a,b in zip(colors[j],pt)))
        write(name,map(nearest,img.get_flattened_data()))
        write('alps_pal',ramp,'04x')
        return
    img=img.quantize(colors=16)
    write(name,img.get_flattened_data())
    t=img.getpalette()
    write('palette' if name=='city' else 'alps_pal',[pack(*t[i:i+3]) for i in range(0,48,3)],'04x')
texture('city',read(bird/'palette.mem'),read(bird/'city.mem'),136,240)
write('type',[int(v>=2) for v in read(bird/'type.mem',2)])
pal=[int(v,16) for v in re.findall(r"rgb=16'h([0-9a-f]+)",(clock/'rtl/landscape.v').read_text())]
texture('alps',pal,[h*16+l for h,l in zip(read(clock/'quartus_prj/sky_hi.mem',2),read(clock/'quartus_prj/sky_lo.mem',2))],272,150)

# Six 32x32 indexed icons. Transparent pixel = 0.
icons=[]
for k in range(6):
    im=Image.new('P',(32,32))
    d=ImageDraw.Draw(im)
    def box(x,y,r,b,c): d.rectangle((x,y,r,b),c)
    def oval(x,y,r,b,c): d.ellipse((x,y,r,b),c)
    def line(a,b,c,f,w=2): d.line([a,b,c,f],w,2)
    color=[3,6,9,1,12,14][k]
    d.rounded_rectangle((0,0,31,31),8,color+1)
    d.rounded_rectangle((0,0,31,29),8,color)
    if k==0:
        oval(4,3,27,26,1)
        oval(6,5,25,24,2)
        line(15,7,15,15,1); line(15,14,21,17,1); oval(14,13,17,16,8)
    if k==1:
        sprite=read(bird/'sprite.mem')[:1024]
        for i,v in enumerate(sprite):
            if v: im.putpixel((i%32,i//32),[0,2,1,13,8,12,9,4,3,1][v])
    if k==2:
        d.polygon([(11,6),(11,24),(25,15)],1)
    if k==3:
        d.rounded_rectangle((0,0,31,12),8,9); box(0,7,31,10,9)
        for x in (8,21): d.rounded_rectangle((x,3,x+2,7),1,1)
        for x in (6,14,22):
            for y in (14,21): box(x,y,x+3,y+3,9 if x==14 and y==21 else 2)
    if k==4:
        box(13,3,18,5,2); box(15,5,16,8,2);line(22,11,25,8,2)
        oval(6,7,25,26,2);oval(8,9,23,24,1)
        d.pieslice((10,11,21,22),270,355,12);line(15,16,15,10,2)
    if k==5:
        for x,y in ((8,19),(15,10),(22,16)):
            box(x,6,x+1,24,2); oval(x-2,y-3,x+3,y+2,1)
    icons+=list(im.get_flattened_data())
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
    glyph(16+i*2,ch,'segoeui.ttf',29,True)
for j,word in enumerate(['时钟','飞鸟','视频','日期','秒表','显示','调整时间','调整日期','复位','开始','暂停','继续','取消','保存','主题','壁纸','亮度','年','月','日','时','分','秒','星期','日一二三四五六','RTC','本地']):
    slot=[38,40,42,44,46,48,50,54,58,60,62,64,66,68,70,72,74,76,77,78,79,80,81,82,84,91,94][j]
    for i,ch in enumerate(word): glyph(slot+i,ch,'msyh.ttc',15)
write('glyphs',glyphs,'04x')

