"""Compare stable RTC home screen scans against RTL with the observed clock digits."""
from pathlib import Path
from array import array
from zlib import crc32
import sys

root=Path(__file__).resolve().parents[1]
glyph=[int(v,16) for v in (root/'quartus_prj/glyphs.mem').read_text().split()]
def scan(page,hms):
    name='home' if page=='1' else 'tools'
    data=array('H',(root/'sim/run'/(name+'.rgb565')).read_bytes())
    if sys.byteorder=='little':
        data.byteswap()
    for i,ch in enumerate(hms[:2]+':'+hms[2:4]+':'+hms[4:]):
        slot=16+2*(10 if ch==':' else int(ch))
        for row in range(64):
            bits=glyph[slot*16+row//2]
            for col in range(32):
                n=(8+32*i+col)*480+479-36-row
                bg=0x0066 if 12<=row<=53 else 0x0045 if 8<=row<=57 else 0x0023
                fg=0x27ff if i>=5 else 0xdfff
                if ch==':': fg=0x3439 if int(hms[-1])%2 else 0x27ff
                data[n]=fg if bits & (0x8000>>(col//2)) else bg
    if sys.byteorder=='big':
        data.byteswap()
    return f'{crc32(data):08X}'

# The probe samples current RTC and the preceding complete panel scan at VSYNC.
# Skip the first 14 scans after page changes and samples at a seconds transition.
prev=None
checked=0
pages=set()
for line in (root/'flash/startup.txt').read_text().splitlines():
    r=dict(t.split('=') for t in line.split()[2:])
    if r['app']!='0' or r['date']!='261217': continue
    assert r['rtc']==r['date_ok']==r['full']==r['touch']=='1'
    if prev is None or prev['page']!=r['page']:
        start=int(r['scan'])
    elif int(r['scan'])-start>=14 and prev['time']==r['time'] and prev['taps_hex']==r['taps_hex']:
        expected=scan(r['page'],r['time'])
        assert expected==r['crc'], (line,expected)
        checked+=1
        pages.add(r['page'])
    prev=r
assert checked>0
print(f'PASS {checked} stable home scans on page(s) {sorted(pages)}, 130560 RGB565 pixels each')

