"""Capture the actual read-only THttpServer displays for repeatable playback."""
import json,sys,time,urllib.request
from pathlib import Path
base=sys.argv[1]
out=Path(sys.argv[2])/'replay'
out.mkdir()
last=None
start=time.monotonic()
frames=[]
while time.monotonic()-start<160:
    pair=[]
    for name in ('Overview','Tracks'):
        with urllib.request.urlopen(base+'/Objects/MOSAIX/'+name+'/root.json',timeout=10) as r:
            pair.append(r.read())
    title=json.loads(pair[1])['fTitle']
    done=b'Complete' in pair[0] and title=='TF 9500'
    key=(title,b'Complete' in pair[0])
    if key!=last:
        (out/f'{len(frames)}.json').write_bytes(b'['+pair[0]+b','+pair[1]+b']')
        frames.append(title)
        last=key
    if done:
        (out/'index.json').write_text(json.dumps(frames))
        print('Recorded',len(frames),'snapshots')
        break
    time.sleep(.27)
else:
    raise TimeoutError('missing final frame')
