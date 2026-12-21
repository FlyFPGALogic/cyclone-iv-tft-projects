"""Generate a standalone Intel HEX section for the standby clock in EPCS16."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
payload=bytes(int(v,16) for i in range(22) for v in
              (root/'quartus_prj'/f'boot{i:02}.mem').read_text().split())
assert len(payload)==22528
def record(offset,kind,data):
    b=bytes([len(data),offset>>8,offset&255,kind])+data
    return ':'+b.hex().upper()+f'{-sum(b)&255:02X}\n'
with (root/'flash/clock.hex').open('w') as out:
    out.write(record(0,4,b'\x00\x10'))
    for i in range(0,len(payload),32):
        out.write(record(i,0,payload[i:i+32]))
    out.write(record(0,1,b''))
