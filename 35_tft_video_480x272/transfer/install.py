"""Install the supplied movie only into a verified free run on this FAT32 volume."""
from card import link, compress, require, u16, u32, BASE
import sys, hashlib, os, zlib, time, struct
MOVIE=BASE.parent/"board"/"VIDEO.BIN"
HASH="9a1e158509d814755808dd692de4c38f6a9267bd62a4633f50c18f53acf37508"
SIZE=21516800
N=SIZE//512
STEP=32
CLUSTERS=(N+STEP-1)//STEP
FIRST=3
LAST=FIRST+CLUSTERS-1
ROOT=32032
DATA=ROOT+STEP
FAT=32
FATSIZE=16000
FATLEN=LAST//128+1
SNAP=BASE/"original"
def readmany(card,start,n):
    return b''.join(card.read(start+i,min(8,n-i)) for i in range(0,n,8))
def backup(name, data):
    SNAP.mkdir(exist_ok=True)
    path=SNAP/name
    if path.exists(): require(path.read_bytes()==data,"Different original "+name)
    else:
        with path.open("xb") as f:
            f.write(data); f.flush(); os.fsync(f.fileno())
def inspect(card):
    boot=card.read(0)
    require((u16(boot,11),boot[13],u16(boot,14),boot[16],u32(boot,32),u32(boot,36),u32(boot,44),boot[510:])==
        (512,32,32,2,65536000,16000,2,b"\x55\xaa"),"Not the specified FAT32 layout")
    require(u16(boot,40)&128==0 and u16(boot,17)==0 and u16(boot,22)==0,"Need mirrored FAT32")
    root=readmany(card,ROOT,STEP)
    require(not any(root),"Root directory not empty; refusing overwrite")
    f=readmany(card,FAT,FATLEN)
    g=readmany(card,FAT+FATSIZE,FATLEN)
    require(f==g,"FAT copies disagree")
    require((u32(f,4)&0x0c000000)==0x0c000000 and u32(f,8)&0x0fffffff>=0xffffff8,"Dirty volume or nonstandard root")
    require(not any(f[FIRST*4:(LAST+1)*4]),"Target clusters not all free")
    require(DATA+CLUSTERS*STEP<=u32(boot,32),"Data bounds")
    print("FAT mirrors agree. Free clusters", FIRST, LAST,"free LBA",DATA,DATA+N-1,"FAT sectors",FATLEN)
    backup("boot.bin",boot)
    backup("fat_compact.bin",f)
    backup("root.bin",root)
    fsis=[]
    fsi=u16(boot,48)
    spare=u16(boot,50)
    print("FSInfo",fsi,"backup boot",spare)
    for sector in (fsi,spare+fsi):
        if 0<sector<FAT:
            info=card.read(sector)
            if info[:4]==b'RRaA' and info[484:488]==b'rrAa' and info[510:]==b'\x55\xaa':
                backup("fsi%d.bin"%sector,info)
                fsis.append((sector,info))
                print("FSInfo",sector,"free count",u32(info,488),"hint",u32(info,492))
    return root,f,fsis
def source():
    data=MOVIE.read_bytes()
    require(len(data)==SIZE and hashlib.sha256(data).hexdigest()==HASH,"Unexpected VIDEO.BIN")
    return data
def trial(card,data):
    block=data[:4096]
    packed=compress(block)
    print("Trial",len(block),"bytes packed to",len(packed))
    t=time.monotonic()
    card.put(DATA,block,packed)
    require(readmany(card,DATA,8)==block,"First data comparison failed")
    print("First 8 sectors match byte for byte. Seconds",round(time.monotonic()-t,3))
if __name__=="__main__":
    data=source()
    with link() as card:
        layout=inspect(card)
        if sys.argv[1:]==["--trial"]:
            trial(card,data)
