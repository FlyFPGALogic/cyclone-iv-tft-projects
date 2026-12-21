"""Independently compute the standby scan CRC from the 34 clock glyphs and tile ROMs."""
import re,datetime,struct,zlib
from pathlib import Path
import numpy as np
root=Path(__file__).resolve().parents[1]
src=next(root.parent.glob('34_tft_char*'))
font=np.array([int(v,2) for v in (src/'quartus_prj/clock_type.mem').read_text().split()])
pal=np.array([int(v,16) for v in re.findall(r"rgb=16'h([0-9a-f]+)",(src/'rtl/landscape.v').read_text())])
banks=np.array([[int(v,16) for v in f.read_text().split()] for f in sorted((root/'quartus_prj').glob('boot??.mem'))])
tiles=banks[-1].reshape(256,2,2)[banks.flatten()[:10200]].reshape(75,136,2,2)
sky=pal[tiles.transpose(0,2,1,3).reshape(150,272)]
bg=0x08a4
white=[bg,0x5acb,0xad75,0xffbe]
mint=[bg,0x2a6b,0x4cb3,0x76fb]
muted=[bg,0x4209,0x73f3,0xa5fa]
gold=[bg,0x5a88,0xacca,0xfe90]
def scan(date,time):
    img=np.full((480,272),bg,dtype='>u2')
    img[:150]=sky
    dow=datetime.datetime.strptime('20'+date,'%Y%m%d').isoweekday()%7
    def put(n,x,y,colors):
        first,off,w,h=next(t for t in [(32,39072,14,18),(21,31680,24,28),(10,14080,40,40),(0,0,32,44)] if n>=t[0])
        off+=(n-first)*w*h
        img[y:y+h,x:x+w]=np.take(colors,font[off:off+w*h].reshape(h,w))
    for x,ch in zip([73,97,121,145],'20'+date[:2]):put(21+int(ch),x,166,muted)
    put(31,174,166,muted)
    for x,ch in zip([22,56,142,176],date[2:]):put(int(ch),x,210,white)
    put(19,90,214,white);put(20,210,214,white)
    for x,n in zip([66,116,166],[10,11,12+dow]):put(n,x,270,gold if dow in (0,6) else mint)
    for x,ch in zip([19,53,103,137,187,221],time):put(int(ch),x,355,white if x<187 else mint)
    for x in [91,175]:
        for y in [366,383]:
            img[y:y+6,x+1:x+5]=img[y+1:y+5,x:x+6]=muted[-1]
    for x,n in zip([34,47,60,214,227,240],[32,33,34,41,42,43]):put(n,x,445,mint if x<100 else muted)
    img[452:456,19:27]=img[450:458,21:25]=img[451:457,20:26]=mint[-1]
    img[180,23:61]=img[180,211:249]=img[332,20:252]=0x2249
    for i in range(60):
        x=17+4*i
        img[425 if i%5 else 419:431,x:x+2]=mint[-1] if i<int(time[-2:]) else 0x2249
    return img[::-1].T
if __name__=='__main__':
    expected=scan('261217','145017')
    actual=np.fromfile(root/'sim/run/standby.rgb565',dtype='>u2').reshape(272,480)
    assert np.array_equal(expected,actual),np.argwhere(expected!=actual)[:8]
    print('PASS 130560 standby pixels')
    for name in ('restored','reset'):
        f=root/f'sim/run/{name}.rgb565'
        if f.exists():
            assert f.read_bytes()==(root/'sim/run/standby.rgb565').read_bytes(),name
            print('PASS identical pixels after',name)
    log=root/'flash/startup.txt'
    if log.exists():
        count=0
        last=None
        for line in log.read_text().splitlines():
            r=dict(t.split('=') for t in line.split()[2:])
            if r['app']!='7': continue
            assert r['restored']==r['rtc']==r['date_ok']==r['full']==r['touch']=='1'
            if last==r['time']:
                crc=zlib.crc32(scan(r['date'],r['time']).astype('<u2').tobytes())
                assert f'{crc:08X}'==r['crc'],line
                count+=1
            last=r['time']
        assert count>0
        print('Matched standby CRCs:',count)
