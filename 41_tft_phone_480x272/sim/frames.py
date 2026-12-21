"""Decode the RGB565 pin traces in portrait order."""
from pathlib import Path
from PIL import Image
import struct
root=Path(__file__).resolve().parents[1]
for name in ('standby','home','bird','flight','tools','settings','watch'):
    data=(root/'sim'/'run'/(name+'.rgb565')).read_bytes()
    assert len(data)==272*480*2
    screen=Image.new('RGB',(272,480))
    for n,(v,) in enumerate(struct.iter_unpack('>H',data)):
        screen.putpixel((n//480,479-n%480),((v>>11)*255//31,((v>>5)&63)*255//63,(v&31)*255//31))
    screen.save(root/'doc'/(name+'.png'))

