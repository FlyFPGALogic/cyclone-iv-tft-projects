from pathlib import Path
import numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[1]
p=root/'quartus_prj'
raw=np.array([int(v,16) for v in (p/'screen.txt').read_text().split()]).reshape(272,480)
rgb=np.stack([raw>>11,(raw>>5)&63,raw&31],axis=2)*255//[31,63,31]
Image.fromarray(np.rot90(rgb).astype('uint8')).save(root/'preview.png')
pts=np.loadtxt(p/'points.txt',dtype=int,converters={2:lambda s:int(s,16)})
assert len(pts)==20000
i=np.arange(1,20001)
t=np.pi/45
k=8*np.cos(np.where(i<5841,i%9,i*4))
e=i/693-16
d=(k*k+e*e)/89+1.1
q=70+6*k/d-e*np.sin(k)-4*k/3*np.sin(d*d-t+np.sin(e)/2)
c=d/1.5-t/12+i%2*3
err=np.hypot(pts[:,0]-136-q*np.sin(c)*1184/1024,pts[:,1]-239+(q*np.cos(c)+e)*1184/1024)
print('error mean/p99/max',err.mean(),np.percentile(err,99),err.max())
buf=np.zeros((272,480,3),int)
for x,y,h in pts:
    if 0<=x<272 and 64<=y<416:
        buf[x,y]=(13*((h>>np.array([12,6,0]))&63)+19*buf[x,y]+16)>>5
ref=(buf[:,:,0]>>1)*2048+buf[:,:,1]*32+(buf[:,:,2]>>1)
print('different pixels',np.count_nonzero(ref!=raw))
assert np.array_equal(ref,raw) and np.percentile(err,99)<2

