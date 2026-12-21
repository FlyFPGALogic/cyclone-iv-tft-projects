"""Pack the original clock art into initial contents of the 22 video RAMs."""
from pathlib import Path
import re
import numpy as np
root=Path(__file__).resolve().parents[1]
src=next(root.parent.glob('34_tft_char_*'))
def bits(name):
    return np.array([int(v,2) for v in (src/'quartus_prj'/(name+'.mem')).read_text().split()])
pal=np.array([int(v,16) for v in re.findall(r"rgb=16'h([0-9a-f]+)",(src/'rtl/landscape.v').read_text())])
rgb=np.stack([pal>>11,(pal>>5 & 63)/2,pal&31],axis=1)
tiles=(bits('sky_hi')*16+bits('sky_lo')).reshape(75,2,136,2).transpose(0,2,1,3).reshape(-1,4)
unique,inv,count=np.unique(tiles,axis=0,return_inverse=True,return_counts=True)
# Weighted farthest-point clustering, reserving the last RAM for 256 four-pixel tiles.
err=np.full(len(unique),np.inf)
ids=np.zeros(len(unique),dtype=int)
centers=[]
for i in range(256):
    k=count.argmax() if i==0 else (err*np.sqrt(count)).argmax()
    centers.append(unique[k])
    d=((rgb[unique]-rgb[unique[k]])**2).sum(axis=(1,2))
    ids[d<err]=i
    err=np.minimum(err,d)
data=np.zeros((22,1024),dtype=int)
data.flat[:10200]=ids[inv]
data[21]=np.array(centers).ravel()
# Four original two-bit antialias samples per word. Unused menu glyphs are omitted.
font=bits('clock_type')[:42096].reshape(-1,4)
data.flat[10200:20724]=font @ [1,4,16,64]
for i,bank in enumerate(data):
    (root/'quartus_prj'/f'boot{i:02}.mem').write_text(''.join(f'{n:02x}\n' for n in bank))


    header='WIDTH=9;\nDEPTH=1024;\nADDRESS_RADIX=UNS;\nDATA_RADIX=HEX;\nCONTENT BEGIN\n'
    (root/'quartus_prj'/f'boot{i:02}.mif').write_text(header+''.join(f'{j}: {n:03x};\n' for j,n in enumerate(bank))+'END;\n')
