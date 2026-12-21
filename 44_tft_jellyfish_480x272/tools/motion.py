"""Floating point motion preview, sampled every third LCD refresh."""
from pathlib import Path
import numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[1]
i=np.arange(1,20001)
k=8*np.cos(np.where(i<5841,i%9,i*4))
e=i/693-16
d=(k*k+e*e)/89+1.1
lut=np.array([int(h,16) for h in (root/'quartus_prj/color.hexdata').read_text().split()])
ink=(lut[i*419>>15,None]>>np.array([12,6,0]))&63
frames=[]
for frame in range(1,1081,3):
    t=frame*np.pi/45
    q=70+6*k/d-e*np.sin(k)-4*k/3*np.sin(d*d-t+np.sin(e)/2)
    c=d/1.5-t/12+i%2*3
    x=np.rint(136+q*np.sin(c)*1184/1024).astype(int)
    y=np.rint(240+(q*np.cos(c)+e)*1184/1024).astype(int)
    assert x.min()>=0 and x.max()<272 and y.min()>=64 and y.max()<416
    addr=y*272+x
    order=np.argsort(addr,kind='stable')
    a=addr[order]
    starts=np.flatnonzero(np.r_[True,a[1:]!=a[:-1]])
    sizes=np.diff(np.r_[starts,len(a)])
    rgb=np.zeros((480*272,3),int)
    for j in range(min(10,sizes.max())-1,-1,-1):
        sel=sizes>j
        idx=starts[sel]+sizes[sel]-1-j
        rgb[a[idx]]=(13*ink[order[idx]]+19*rgb[a[idx]]+16)>>5
    pic=Image.fromarray((rgb.reshape(480,272,3)*255//63).astype('uint8'))
    frames.append(pic.quantize(128,method=2))
frames[0].save(root/'motion.gif',save_all=True,append_images=frames[1:],duration=50,loop=0)
