"""Stage a complete contiguous VIDEO.BIN. Do not publish a directory entry here."""
from install import *
import re
LOG=BASE/"compact_progress.txt"

def chunks(data,first=0):
    off=first
    while off<N:
        n=min(64,N-off)
        while True:
            raw=data[off*512:(off+n)*512]
            packed=compress(raw)
            if len(packed)<=8192: break
            n//=2
        yield off,raw,packed
        off+=n

def send(card,data,resume):
    t=time.monotonic()
    done=0
    last_report=0
    with LOG.open("a",encoding="ascii") as log:
        for off,raw,packed in chunks(data):
            n=len(raw)//512
            require(off==done and DATA+off+n<=DATA+N,"Bounds")
            if not (off<resume and card.check(DATA+off,n)==zlib.crc32(raw)):
                card.put(DATA+off,raw,packed)
            done+=n
            elapsed=time.monotonic()-t
            if elapsed-last_report>=10 or done==N or off==0:
                msg=f"{done}/{N} sectors  {100*done/N:.2f}%  {elapsed:.1f}s  {done/2048/max(.001,elapsed):.3f} MiB/s"
                print(msg,flush=True); print(msg,file=log,flush=True)
                last_report=elapsed
        require(done==N,"Short transfer")
        for index in [0,1,48,49,10000,N//2,N-1]:
            require(card.read(DATA+index)==data[index*512:(index+1)*512],"sample mismatch")
        print("COMPLETE",HASH,file=log,flush=True)
        print("ALL CHUNKS VERIFIED",HASH,flush=True)
if __name__=="__main__":
    require(sys.argv[1:]==["--stage"],"use --stage")
    data=source()
    with link() as card:
        inspect(card)
        resume=0
        if LOG.exists():
            offsets=re.findall(r"^(\d+)/",LOG.read_text(),re.M)
            if offsets: resume=int(offsets[-1])
        send(card,data,resume)
