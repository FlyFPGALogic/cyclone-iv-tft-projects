from PIL import Image
from pathlib import Path
base=Path(__file__).resolve().parent
for name in ['title','easy','normal','hard','play']:
    values=[int(s,16) for s in (base/'results'/f'{name}.hex').read_text().split()]
    assert len(values)==480*272
    image=Image.new('RGB',(480,272))
    image.putdata([((n>>11)*255//31,((n>>5)&63)*255//63,(n&31)*255//31) for n in values])
    image=image.transpose(Image.Transpose.ROTATE_90)
    if name!='play':
        choice={'title':1,'normal':1,'easy':0,'hard':2}[name]
        for row in range(3):
            color=([0x57fb,0xfe2b,0xfa2d][row] if row==choice else 0x08a5)
            assert values[53*480+479-(208+32*row)]==color, (name,row)
    folder=base.parent if name in ('title','play') else base/'results'
    image.save(folder/f'{name}.png')
print('PASS portrait highlights and frame sizes')
