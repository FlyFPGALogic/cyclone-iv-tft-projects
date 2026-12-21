"""Read the temporary SOF test trace. No connection to the device required."""
from check_standby import root,scan,zlib
rows=[]
for line in (root/'board_test/trace.txt').read_text().splitlines():
    cols=line.split()
    rows.append(dict(ms=int(cols[1]),**dict(t.split('=') for t in cols[2:])))
groups=[]
for row in rows:
    if not groups or groups[-1][-1]['app']!=row['app']:
        groups.append([])
    groups[-1].append(row)
def dt(r):
    return (r['ms']-rows[0]['ms'])/1000
for g in groups:
    print(g[0]['app'],dt(g[0]),dt(g[-1]),len(set(r['crc'] for r in g)),g[-1]['restored'])
assert [g[0]['app'] for g in groups][-6:]==['0','3','7','0','3','7']
home,video,clock,home2,video2,reset=groups[-6:]
assert int(reset[-1]['scan'])<int(video2[-1]['scan'])
assert len(set(r['crc'] for r in video))>30
last=next(r for r in reversed(video) if r['crc']!=video[-1]['crc'])
pause=dt(clock[0])-dt(last)
play=dt(last)-dt(video[0])
assert play>30 and 29.5<pause<31.0
print(f'PASS video active for {play:.2f}s, paused to standby within {pause:.2f}s of last changing frame')
for label,g in [('timeout',clock),('reset',reset)]:
    n=0
    for a,b in zip(g,g[1:]):
        if a['time']!=b['time'] or b['rtc']!='1': continue
        assert b['full']==b['restored']=='1'
        crc=zlib.crc32(scan(b['date'],b['time']).astype('<u2').tobytes())
        assert f'{crc:08X}'==b['crc'],b
        n+=1
    assert n>0
    print('PASS',label,n,'matching stable frames')
