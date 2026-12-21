"""Publish the verified recording last, after checking this exact volume again."""
from install import *
from datetime import datetime
from send_movie import LOG

def make_entry(size):
    now=datetime.now()
    fat_date=((now.year-1980)<<9)|(now.month<<5)|now.day
    fat_time=(now.hour<<11)|(now.minute<<5)|(now.second//2)
    item=bytearray(32)
    item[:11]=b"VIDEO   BIN"
    item[11]=0x20
    struct.pack_into("<7HI",item,14,fat_time,fat_date,fat_date,FIRST>>16,
                     fat_time,fat_date,FIRST&0xffff,size)
    return item

def images(layout,now_data):
    root,oldfat,infos=layout
    fat=bytearray(oldfat)
    for c in range(FIRST,LAST+1):
        struct.pack_into("<I",fat,4*c,c+1 if c<LAST else 0x0fffffff)
    result=[]
    for lba in (FAT+FATSIZE,FAT):
        for offset in range(0,len(fat),4096):
            result.append((lba+offset//512,oldfat[offset:offset+4096],bytes(fat[offset:offset+4096])))
    for sector,info in infos:
        free=u32(info,488)
        require(free==(65536000-ROOT)//STEP-1,"Free count changed")
        fsi=bytearray(info)
        struct.pack_into("<II",fsi,488,free-CLUSTERS,LAST+1)
        result.append((sector,info,bytes(fsi)))
    entry=make_entry(len(now_data))
    result.append((ROOT,root[:512],bytes(entry)+root[32:512]))
    return result

def validate(card,source_data):
    root=card.read(ROOT)
    require(root[:11]==b"VIDEO   BIN" and root[11]==32 and
            u16(root,26)==FIRST and u16(root,20)==0 and u32(root,28)==SIZE,"Bad root entry")
    require(root[32:]==bytes(480),"Unexpected root contents")
    f=readmany(card,FAT,FATLEN)
    require(f==readmany(card,FAT+FATSIZE,FATLEN),"Final FAT mismatch")
    for c in range(FIRST,LAST+1):
        require(u32(f,4*c)==(c+1 if c<LAST else 0xfffffff),"Broken video chain")
    for i in (0,1,N//2,N-1):
        require(card.read(DATA+i)==source_data[i*512:(i+1)*512],"Final data check")
    print("PASS VIDEO.BIN",u32(root,28),"bytes",CLUSTERS,"clusters. Both FAT copies and first/middle/last sectors verified.")

def publish(card,data):
    require(LOG.read_text().splitlines()[-1]=="COMPLETE "+HASH,"Full verified upload required")
    layout=inspect(card)
    plan=images(layout,data)
    # Check the entire staged file a second time, using independent chunk
    # boundaries. Only then make the file visible on the filesystem.
    for i in range(0,N,64):
        n=min(64,N-i)
        require(card.check(DATA+i,n)==zlib.crc32(data[i*512:(i+n)*512]),"Second pass failed at sector "+str(i))
    print("Second full readback passed",N,"sectors",flush=True)
    for i in list(range(0,N,4096))+[N-1]:
        require(card.read(DATA+i)==data[i*512:(i+1)*512],"Transferred data changed")
    print("Checked video throughout its extent. Updating FAT mirrors, FSInfo, then root.")
    for lba,original,replacement in plan:
        n=len(original)//512
        require(len(replacement)==len(original) and 1<=n<=8,"Invalid plan")
        require(readmany(card,lba,n)==original,"Metadata changed")
        card.put(lba,replacement)
        require(readmany(card,lba,n)==replacement,"Metadata verification failed")
        print("Verified metadata LBA",lba,n,"sectors",flush=True)
    validate(card,data)
if __name__=="__main__":
    data=source()
    with link() as c:
        if sys.argv[1:]==["--publish"]: publish(c,data)
        elif sys.argv[1:]==["--verify"]: validate(c,data)
        else: raise SystemExit("Select --verify or --publish")
