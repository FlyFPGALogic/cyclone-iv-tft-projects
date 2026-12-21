"""Generate the ROMs for the board. Run with Python 3, Pillow and Windows fonts."""
from pathlib import Path
from math import hypot
import random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parents[1] / 'quartus_prj'
rng = random.Random(713)
rand = rng.randint

def save(name, words, digits=1):
    (ROOT / (name+'.mem')).write_text(''.join(f'{n:0{digits}x}\n' for n in words), encoding='ascii')

def mix(a,b,t):
    return tuple(round(x*(1-t)+y*t) for x,y in zip(a,b))

def sky():
    im = Image.new('RGB',(136,240))
    d = ImageDraw.Draw(im)
    keys=[(0,(5,8,34)), (50,(24,23,82)),(96,(65,39,133)),(132,(191,64,149)),
          (160,(252,122,113)),(195,(53,21,108)),(239,(10,7,43))]
    for (y1,c1),(y2,c2) in zip(keys,keys[1:]):
        for y in range(y1,y2+1):
            c=mix(c1,c2,(y-y1)/(y2-y1))
            for x in range(136):
                r=hypot(x-68,y-134)
                glow=max(0,1-r/78)**1.35
                v=mix(c,(255,94,158),glow)
                if r<39 and y not in (132,137,143,144,150,151,152,158,159,160,161,167,168,169,170,171):
                    v=mix((255,244,160),(255,57,119),min(1,(y-95)/66))
                im.putpixel((x,y),v)
    for _ in range(175):
        x,y=rand(0,135),rand(0,130)
        if hypot(x-68,y-134)<41: continue
        d.point((x,y),rng.choice(['#6a54a9','#504999','#ae93e2','#f9dfff','#61b3d1']))
    for x,y in [(8,36),(118,13),(127,80),(15,103),(97,90),(40,10),(28,78)]:
        d.line((x-1,y,x+1,y),'#86bde6')
        d.line((x,y-2,x,y+2),'#86bde6')
        d.point((x,y),'white')
    for x,y,n in [(9,73,20),(104,26,13),(87,98,9),(19,17,8)]:
        for i in range(n):
            d.point((x+i,y-i//2),mix((204,235,255),(56,41,118),i/n))
    for x,y,w in [(0,94,20),(114,108,31),(0,120,40),(90,129,23),(6,136,32),(108,87,16)]:
        for i in range(9):
            xx=x+rand(0,w)
            yy=y+rand(-3,3)
            d.line((xx-8,yy,xx+rand(2,15),yy),rng.choice(['#d666bc','#974aac','#673c9c']))
    # Small distant towers, then two progressively darker city blocks.
    for z,(base,col,side,light) in enumerate([(167,'#a14190','#803784','#fa7ab0'),
               (180,'#492675','#352568','#ba55b6'),(193,'#15164b','#241354','#6062c9')]):
        x=-3
        while x<136:
            w=rand(3+2*z,6+3*z)
            y=base-rand(2,17)-int(abs(x-68)*(0.17+z*.07))
            d.rectangle((x,y,x+w,211),col)
            d.rectangle((x,y,x+w//3,211),side)
            d.line((x,y,x+w,y),light)
            if rand(0,2):
                d.rectangle((x+1,y-3,x+w-2,y-1),side)
                d.line((x+2,y-7,x+2,y-1),side)
                d.point((x+2,y-7),'#ff95b8')
            for j in range(y+2,199,3):
                for i in range(x+1,x+w,2):
                    if not rand(0,3): d.point((i,j),light)
            x+=w+rand(0,2)
    # Neon masts with maintenance decks and brightly lit edges.
    for x,y,w,col in [(18,140,10,'#ff48b9'),(105,149,10,'#4db6fb'),
                       (117,126,13,'#fe4dad'),(3,117,12,'#23cced'),
                       (-5,153,14,'#fb47ad'),(127,158,15,'#33eafd')]:
        d.line((x+w//2,y-12,x+w//2,y),'#191243',2)
        d.point((x+w//2,y-12),'#ffdfb9')
        d.rectangle((x+3,y-5,x+w-3,y),'#130e33')
        d.rectangle((x,y,x+w,210),'#0b0d31')
        d.rectangle((x+2,y+2,x+w-2,210),'#1c1a56')
        d.line((x+2,y+1,x+w-1,y+1),col)
        for j in range(y+4,205,4):
            d.line((x+3,j,x+w-3,j),'#493284')
            if not rand(0,3): d.line((x+3,j,x+5,j),col)
        d.line((x+w-1,y+1,x+w-1,y+rand(9,29)),col)
        d.rectangle((x-1,y+11,x+2,y+26),'#090f30')
        d.line((x,y+13,x,y+22),col)
    # The grid converges at the vanishing point behind the skyline.
    for y in range(200,240):
        d.line((0,y,135,y),mix((60,19,97),(7,8,36),min(1,(y-200)/34)))
    for i in range(-14,15):
        d.line((68+i*5,200,68+i*26,240),'#602797')
    for y in (200,202,205,210,217,227,239):
        d.line((0,y,135,y),'#7132ac')
    d.line((0,199,135,199),'#ef52bc')
    p=im.quantize(256,method=Image.Quantize.MEDIANCUT)
    rgb=p.getpalette()
    save('city',list(p.get_flattened_data()),2)
    save('palette',[(r>>3)<<11 | (g>>2)<<5 | b>>3 for r,g,b in zip(rgb[0::3],rgb[1::3],rgb[2::3])],4)

def bird():
    # Four hand-drawn wing positions, identical collision centre in each.
    data=[]
    for phase in range(4):
        im=Image.new('L',(32,32))
        d=ImageDraw.Draw(im)
        def poly(points,c): d.polygon(points,c)
        def rect(x,y,w,h,c): d.rectangle((x,y,x+w-1,y+h-1),c)
        poly([(2,10),(14,14),(17,21),(1,23),(6,17)],1)
        poly([(3,12),(12,15),(11,19),(3,21),(8,17)],6)
        rect(5,16,6,2,9)
        poly([(6,16),(12,10),(11,5),(18,7),(23,7),(28,12),(28,18),(23,24),(12,24),(6,20)],1)
        poly([(8,16),(14,10),(13,7),(19,9),(23,9),(26,12),(26,18),(22,22),(12,22),(8,19)],4)
        poly([(13,16),(25,15),(24,20),(21,22),(14,22)],5)
        poly([(13,19),(23,18),(23,20),(20,22),(16,22)],2)
        poly([(13,12),(18,9),(22,9),(25,11),(17,11)],3)
        poly([(24,16),(28,15),(31,18),(26,20),(23,19)],1)
        poly([(26,16),(27,16),(29,18),(25,18)],6)
        rect(26,16,2,1,3)
        poly([(16,12),(26,11),(27,13),(26,16),(23,18),(18,18),(16,16)],1)
        rect(18,13,8,3,7)
        rect(19,13,6,2,8)
        rect(22,12,3,4,9)
        rect(23,13,2,3,2)
        rect(15,13,2,4,5)
        rect(14,14,2,2,2)
        wings=[[(3,3),(11,5),(16,10),(16,17),(11,19),(6,15)],
               [(1,9),(11,10),(16,13),(16,18),(10,20),(5,17)],
               [(1,21),(8,15),(15,14),(16,19),(11,24),(5,24)],
               [(5,28),(7,19),(11,15),(16,15),(16,21),(12,26)]]
        poly(wings[phase],1)
        poly([[(5,5),(11,7),(14,11),(14,16),(11,17),(8,14)],
              [(3,11),(10,12),(14,14),(14,17),(10,18),(6,16)],
              [(4,21),(9,17),(14,16),(14,19),(10,22),(6,22)],
              [(7,26),(9,20),(12,17),(14,17),(14,21),(11,24)]][phase],2)
        d.line([(5,6,12,10),(4,12,12,14),(5,21,12,17),(8,25,12,18)][phase],8,2)
        rect(11,15,4,4,1)
        rect(12,16,2,2,8)
        data+=list(im.get_flattened_data())
    save('sprite',data)

def typeface():
    atlas=Image.new('L',(256,128))
    logo=Image.new('L',(112,54))
    d=ImageDraw.Draw(logo)
    glyphs={
        'F':[31,31,24,30,30,24,24], 'L':[24,24,24,24,24,31,31],
        'Y':[27,27,27,14,14,4,4], 'I':[31,4,4,4,4,4,31],
        'N':[17,25,29,31,23,19,17], 'G':[31,31,24,27,27,27,31],
        'B':[30,27,27,30,27,27,30], 'R':[30,27,27,30,28,30,27],
        'D':[30,31,27,27,27,31,30]}
    for word,scale,top,left in [('FLYING',3,1,3),('BIRD',4,24,8)]:
        for i,ch in enumerate(word):
            for j,bits in enumerate(glyphs[ch]):
                for dy in range(scale):
                    yy=top+j*scale+dy
                    for k in range(5):
                        if bits & (16>>k):
                            xx=left+(6*i+k)*scale+(7*scale-j*scale-dy)//5
                            d.line((xx,yy,xx+scale-1,yy),3)
                            if ch=='I' and k==2:
                                d.line((xx-2,yy,xx+scale+1,yy),3)
    for y in (30,36,42):
        shift=(42-y)//5
        d.line((1+shift,y,6+shift,y),3,3)
        d.line((103+shift,y,109+shift,y),3,3)
    outline=logo.filter(ImageFilter.MaxFilter(3))
    atlas.paste(1,(0,2,112,56),outline.point(lambda v:255 if v else 0))
    atlas.paste(2,(0,1,112,55),outline.point(lambda v:255 if v else 0))
    atlas.paste(1,(0,0,112,54),outline.point(lambda v:255 if v else 0))
    atlas.paste(3,(0,0,112,54),logo.point(lambda v:255 if v else 0))
    def label(box,text,size,font='msyhbd.ttc',spacing=0):
        f=ImageFont.truetype('C:/Windows/Fonts/'+font,size)
        w,h=box[2:]
        mask=Image.new('L',(w,h))
        m=ImageDraw.Draw(mask)
        advance=[round(m.textlength(c,font=f))+spacing for c in text]
        x=(w-sum(advance)+spacing)//2
        y0,y1=f.getbbox(text)[1::2]
        for ch,step in zip(text,advance):
            m.text((x,(h-y1-y0)//2),ch,font=f,fill=255)
            x+=step
        atlas.paste(mask.point(lambda p:round(3*p/255)),box[:2])
    for i,text in enumerate(['点击起飞','再次起飞','点击继续']):
        if i==1:
            label((112,22,72,22),'返回标题',16,spacing=2)
            label((184,22,72,22),text,16,spacing=2)
            # At 16 px the hinted 欠 fuses with its crossbar. Keep a clear
            # row above 人 and separate the two left strokes on this grid.
            ci = [
                '.......+#.......',
                '.+.....##.......',
                '.##...+##.......',
                '..##..#########+',
                '...+.+#########+',
                '.....##......+#.',
                '....+#...##..#+.',
                '...+.....##.....',
                '..+#.....##.....',
                '..##....+##+....',
                '.+#+....####....',
                '.##....+#+.#+...',
                '+#+...+##..##+..',
                '.+...+##....##+.',
                '....+##......##+',
                '.....+........+.',
            ]
            for row, pixels in enumerate(ci):
                assert len(pixels)==16
                for col, level in enumerate(pixels):
                    atlas.putpixel((203+col,25+row), {'.':0,'+':2,'#':3}[level])
        else:
            label((112,i*22,144,22),text,18,spacing=4)
    label((0,56,112,18),'霓虹飞行',14,spacing=6)
    for i,text in enumerate(['飞行结束','已暂停']):
        label((112*i,74,112,28),text,22,spacing=3)
    for i in range(10):
        label((i*16,104,16,24),str(i),25,'arialbd.ttf')
    for i,text in enumerate(['SCORE','BEST']):
        label((160+i*48,104,48,24),text,11,'arialbd.ttf',1)
    (ROOT / 'type.mem').write_text(''.join(f'{v:02b}\n' for v in atlas.get_flattened_data()), encoding='ascii')

if __name__=='__main__':
    sky()
    bird()
    typeface()

