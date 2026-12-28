"""Build the two optional portrait ROMs and softmax regression vectors."""
import math
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path

def hexfile(name, values, digits):
    Path(name).write_text(''.join(f'{v:0{digits}x}\n' for v in values), encoding='ascii')

terms=[round(32768*math.exp(-16*i/1530)) for i in range(1024)]
hexfile('quartus_prj/exp.hex',terms,4)
# One 18-bit word per row. Labels are addressed by start character.
labels=['手写数字识别','模型输入','识别结果','置信度','等待中','识别中','已识别']
rows=[]
for index,label in enumerate(labels):
    font=ImageFont.truetype('C:/Windows/Fonts/msyhbd.ttc' if index==0 else 'C:/Windows/Fonts/msyh.ttc',17 if index==0 else 16)
    for char in label:
        im=Image.new('L',(18,18))
        draw=ImageDraw.Draw(im)
        x0,y0,x1,y1=draw.textbbox((0,0),char,font=font)
        draw.text(((18-x1-x0)//2,(18-y1-y0)//2),char,fill=255,font=font)
        for y in range(18):
            rows.append(sum((im.getpixel((x,y))>=92)<<(17-x) for x in range(18)))
Path('quartus_prj/labels.mem').write_text(''.join(f'{row:018b}\n' for row in rows+[0]*(512-len(rows))), encoding='ascii')

scores=[int(x,16) for x in Path('sim/scores.hex').read_text().split()]
scores=[v-2**24 if v>=2**23 else v for v in scores]
def softmax(z):
    gaps=[max(z)-s for s in z]
    exact=1000/sum(math.exp(-d/1530) for d in gaps)
    den=sum(terms[(d+8)//16] for d in gaps if d+8<16384)
    hw=(32768000+den//2)//den
    assert abs(hw-exact)<2
    return hw
hexfile('sim/percent.hex',[softmax(scores[i:i+10]) for i in range(0,100,10)],3)

