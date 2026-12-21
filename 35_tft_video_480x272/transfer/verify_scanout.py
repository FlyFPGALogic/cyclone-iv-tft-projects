"""Match physical scanout CRCs against the host movie in the default palette."""
from pathlib import Path
from functools import lru_cache
import struct,zlib,sys
import numpy as np
from install import BASE,source,require
movie=(BASE.parent/"sdcard/VIDEO.BIN").read_bytes()
colors=np.array([0x0022,0x228d,0x75d9,0xefff],dtype="<u2")
lookup=colors[(np.arange(256)[:,None] >> np.arange(0,8,2))&3]
@lru_cache(None)
def expected(frame):
    index=512+24576*((frame-1)%6573)
    pixels=np.frombuffer(movie,dtype="u1",offset=index,count=24300)
    screen=np.zeros((272,480),dtype="<u2")
    screen[1:271,60:420]=lookup[pixels].reshape(270,360)
    return zlib.crc32(screen)

def verify(name="scanout.txt"):
    samples=[]
    for line in (BASE/name).read_text().splitlines():
        stamp,text=line.split()
        tag,scans,frame,sig,crc=struct.unpack(">IIHHI",bytes.fromhex(text))
        require(tag>>8==0x544654 and sig==0x5aa5,"Incorrect monitor ID")
        require(tag&0x7f==1,f"Fault {(tag>>4)&7}, complete scan = {tag&1}")
        require(frame>0,"No displayed frame")
        require(crc==expected(frame),f"Scan {scans}, frame {frame}, output {crc:08x}, expected {expected(frame):08x}")
        samples.append((int(stamp),scans,frame,crc))
    a,b=samples[0],samples[-1]
    elapsed=(b[0]-a[0])/1000
    require(len(samples)>=100 and b[2]-a[2]>=100,"Too few frame changes")
    print("PASS: hardware TFT output",len(samples),"scans sampled, all 130560 pixels/scan, CRC32 matched")
    print("Byte addressing:",bool(tag&128),"frame range",a[2],b[2],"distinct CRCs",len({r[3] for r in samples}))
    print("Elapsed %.3f s, scan rate %.3f Hz, frame rate %.3f fps"%(elapsed,(b[1]-a[1])/elapsed,(b[2]-a[2])/elapsed))
if __name__=="__main__": verify("loop_samples.txt" if "--loop" in sys.argv else "scanout.txt")
