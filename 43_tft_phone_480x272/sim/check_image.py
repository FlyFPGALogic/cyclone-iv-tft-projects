"""Check JIC memory layout and the exact contents of the clock region."""
from pathlib import Path
import re
root=Path(__file__).resolve().parents[1]
m=(root/'flash/phone_epcs16.map').read_text()
assert re.search(r'Page_0\s+0x00000000\s+0x000[0-9A-Fa-f]{5}',m)
assert re.search(r'clock.hex\s+0x00100000\s+0x001057FF',m,re.I)
blob=(root/'flash/phone_epcs16.jic').read_bytes()
assert blob[:4]==b'JIC\0' and b'EPCS16\0' in blob[:160] and b'EP4CE10\0' in blob[:160]
pos=12
while pos<len(blob):
    typ=int.from_bytes(blob[pos:pos+2],'little')
    size=int.from_bytes(blob[pos+2:pos+6],'little')
    pos+=6
    if typ==28:
        assert size==2097152+12
        image=blob[pos+12:pos+size]
        break
    pos+=size
else: raise AssertionError('Missing EPCS16 data')
expected=bytes(int(v,16) for i in range(22) for v in
               (root/'quartus_prj'/f'boot{i:02}.mem').read_text().split())
rev=bytes(int(f'{v:08b}'[::-1],2) for v in range(256))
assert expected[0]==0xf9 and len(expected)==22528
assert image[0x100000:0x105800].translate(rev)==expected
print('PASS EPCS16 config at 0, all 22528 clock bytes at 0x100000')

for slot,addr in [(1,0x80000),(2,0x180000)]:
    assert re.search(f'Page_{slot}\\s+0x{addr:08X}',m)
    assert image[addr:addr+32]==image[:32]
    assert len(set(image[addr:addr+360000]))>100
print('PASS two application slots')
