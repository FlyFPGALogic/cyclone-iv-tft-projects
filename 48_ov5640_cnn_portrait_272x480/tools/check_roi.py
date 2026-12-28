"""Idealized test only. Each MNIST pixel covers an aligned 4x4 TFT block.
No blur, lens distortion, exposure changes, paper texture or sensor noise.
"""
from export import read_rom, load, infer, np

def normalize(a):
    # Levels on synthetic white paper. RGB565 -> gray, then the
    # equivalent 2x2 block averages for a 4x nearest-neighbor zoom.
    shade = 242 - a.astype('i')*3//4
    gray = ((shade>>3)+(shade>>2)) * 2 + (shade>>3)*2
    gray = gray.repeat(2,axis=0).repeat(2,axis=1)
    return normalize_gray(gray)

def normalize_gray(gray):
    a=np.pad(gray.astype('i'),6,mode='edge')
    h=(a[6:-6,:-12]+a[6:-6,12:])//2
    v=(a[:-12,6:-6]+a[12:,6:-6])//2
    mask=np.maximum(h,v)-gray>=20
    y,x=np.where(mask)
    if len(x)<16 or len(x)>1400 or np.ptp(y)<9:
        return None
    if ((x==0)|(x==55)|(y==0)|(y==55)).sum()>28:
        return None
    side = max(np.ptp(x),np.ptp(y))+1
    if len(x)*6 < side*side:
        mask=np.lib.stride_tricks.sliding_window_view(np.pad(mask,1),(3,3)).any(axis=(2,3))
    def grid(v):
        return ((v.min()+v.max()+1)*40-55*side+np.arange(56)*2*side)//80
    i,j=grid(y),grid(x)
    patch = mask[np.ix_(i.clip(0,55),j.clip(0,55))]
    patch[(i<0)|(i>55),:]=False
    patch[:,(j<0)|(j>55)]=False
    count = patch.reshape(28,2,28,2).sum((1,3))
    return np.minimum(255,count*64).astype('uint8')

if __name__ == '__main__':
    ds = load()
    p = read_rom()
    usable,correct,accepted,shown = 0,0,0,0
    for group in np.array_split(np.arange(len(ds['x_test'])),100):
        frames = [normalize(a) for a in ds['x_test'][group]]
        ids = [i for i,v in enumerate(frames) if v is not None]
        usable+=len(ids)
        z = infer(np.array([frames[i] for i in ids]),p)
        right = z.argmax(1)==ds['y_test'][group[ids]]
        confident = np.diff(np.sort(z)[:,-2:],axis=1).ravel()>=1800
        correct+=right.sum()
        accepted+=confident.sum()
        shown+=(right & confident).sum()
    print('Idealized samples:',len(ds['x_test']),'usable:',usable,'top-1 correct:',correct)
    print('Stable repeated image with margin gate: displayed',accepted,'correct',shown)
