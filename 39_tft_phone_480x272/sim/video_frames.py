"""Decode the two player scan traces, before the common launcher home overlay."""
from pathlib import Path
from PIL import Image
import struct
root=Path(__file__).resolve().parents[1]
for name in ('wide','tall'):
    data=(root/'sim'/'run'/(name+'.raw')).read_bytes()
    assert len(data)==272*480*2
    screen=Image.new('RGB',(480,272) if name=='wide' else (272,480))
    for n,(v,) in enumerate(struct.iter_unpack('>H',data)):
        y,x=divmod(n,480)
        screen.putpixel((x,y) if name=='wide' else (y,479-x),
            ((v>>11)*255//31,((v>>5)&63)*255//63,(v&31)*255//31))
    screen.save(root/'doc'/(name+'.png'))
