from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
root=Path(__file__).resolve().parents[1]/'quartus_prj'
colors='050a19 0b152b 102541 1a4360 337696 86b5ce ecffff 53ffdf 06bcb7 12637c ff466c ffa894 922451 ffc45b e46b32 67344c'.split()
def save(img,name):
    (root/(name+'.mem')).write_text(''.join('%x\n'%n for n in img.tobytes()))
def label(x,y,s,size,c,font='consolab',anchor='mm'):
    f=ImageFont.truetype('C:/Windows/Fonts/'+font+'.ttf',size)
    d.fontmode='1'
    d.text((x,y),s,c,font=f,anchor=anchor)
panels=Image.new('L',(256,256))
d=ImageDraw.Draw(panels)
for k,(title,sub,c) in enumerate([('NEON  TANK','W / S   SELECT LEVEL',7),('PAUSED','P   /   RESUME',7),('OFFLINE','ENTER   /   RETRY',10),('AREA  CLEAR','ENTER   /   REPLAY',13)]):
    y=k*64
    d.polygon([(0,y+9),(9,y),(255,y),(255,y+54),(246,y+63),(0,y+63)],1,c)
    for n in range(5):
        for u in (12+n*6,214+n*6):
            d.line((u,y+34,u+5,y+19),3 if n%2 else c,2)
    label(129,y+25,title,31,3,'impact')
    label(127,y+23,title,31,6,'impact')
    d.rectangle((49,y+42,206,y+57),c)
    label(128,y+50,sub,13,0)
save(panels,'panel')
img=Image.new('L',(256,32),1)
d=ImageDraw.Draw(img)
label(4,8,'ARMOR',14,5,anchor='lm')
label(107,8,'WAVE',14,5,anchor='lm')
label(183,8,'KILLS',14,5,anchor='lm')
label(160,24,'SPACE FIRE   P PAUSE   ESC HOME',11,5)
rom=list(img.tobytes())
levels=Image.new('L',(128,64),1)
d=ImageDraw.Draw(levels)
for i,(name,c) in enumerate([('EASY',7),('NORMAL',13),('HARD',10)]):
    y=16*i
    label(3,y+8,name,14,c,anchor='lm')
    for j in range(3):
        d.polygon([(87+j*12,y+12),(91+j*12,y+3),(99+j*12,y+3),(95+j*12,y+12)],c if j<=i else 3)
label(64,56,'ENTER  /  DEPLOY',13,7)
rom.extend(levels.tobytes())
for i in range(32):
    im=Image.new('L',(16,16),1)
    d=ImageDraw.Draw(im)
    if i<8:
        a,b,c=(7,8,9) if i<4 else (11,10,12)
        d.rectangle((1,3,14,14),0)
        for u in (1,12):
            d.rectangle((u,3,u+2,14),c)
            for t in range(4,15,3): d.line((u,t,u+2,t),b)
        d.polygon([(4,5),(6,3),(9,3),(11,5),(11,13),(4,13)],b,a)
        d.rectangle((6,0,9,6),c)
        d.rectangle((7,0,8,6),6)
        d.rectangle((5,6,10,11),0,c)
        d.rectangle((6,7,9,9),a)
        d.point((7,7),6)
        d.line((6,13,9,13),13)
        im=im.rotate(-90*(i%4))
    elif i==8:
        d.rectangle((0,0,15,15),2,0)
        d.polygon([(1,1),(14,1),(14,11),(11,14),(1,14)],3,4)
        d.line((1,8,1,1,9,1),5)
        d.rectangle((4,4,11,11),2)
        d.line((6,7,9,7),4,2)
        d.point((13,12),7)
    elif i==9:
        d.rectangle((1,1,14,14),15,14)
        d.line((2,1,12,1),13)
        for n in range(4,12,4):
            d.line((n,11,n+3,5),14,2)
        d.rectangle((12,12,13,13),13)
    elif 10<=i<20: label(8,8,str(i-10),16,6)
    elif i in (20,21):
        d.polygon([(1,8),(6,6),(8,0),(10,6),(15,8),(10,10),(8,15),(6,10)],14)
        d.ellipse((3,3,13,13),13 if i==20 else 1,11)
        d.ellipse((6,6,10,10),6)
    rom.extend(im.tobytes())
(root/'atlas.mem').write_text(''.join('%x\n'%n for n in rom))
(root/'palette.mem').write_text(''.join('%04x\n'%(((int(h[:2],16)>>3)<<11)|((int(h[2:4],16)>>2)<<5)|(int(h[4:],16)>>3)) for h in colors))
