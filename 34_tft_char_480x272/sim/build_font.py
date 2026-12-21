"""Build the 2-bit coverage ROM for the 272 x 480 clock. Fonts from Windows."""
from pathlib import Path
from PIL import ImageFont
root=Path(__file__).resolve().parents[1]
data=[]
def glyphs(chars, name, size, w, h):
    font=ImageFont.truetype("C:/Windows/Fonts/"+name,size)
    for ch in chars:
        mask=font.getmask(ch,mode="L")
        l,t,r,b=mask.getbbox()
        assert r-l<=w and b-t<=h, (ch,r-l,b-t)
        x0=(w-r+l)//2-l
        y0=(h-b+t)//2-t
        start=len(data)
        data.extend([0]*(w*h))
        for y in range(t,b):
            for x in range(l,r):
                data[start+(y+y0)*w+x+x0]=(mask[y*mask.size[0]+x]*3+127)//255
glyphs("0123456789","seguisb.ttf",55,32,44)       #     0
glyphs("星期日一二三四五六","msyhbd.ttc",38,40,40)  # 14080
glyphs("月日","msyh.ttc",34,40,40)
glyphs("0123456789","seguisb.ttf",32,24,28)       # 31680
glyphs("年","msyh.ttc",24,24,28)
glyphs("RTCFPGASE24H","seguisb.ttf",16,14,18)    # 39072
assert len(data)==42096
glyphs("设置时间日期年月分秒取消保存主题背景亮度","msyhbd.ttc",22,24,24)  # 44..63
assert len(data)==53616
(root/"quartus_prj"/"clock_type.mem").write_text("".join(f"{v:02b}\n" for v in data),encoding="ascii")

