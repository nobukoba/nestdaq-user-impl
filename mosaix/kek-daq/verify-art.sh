#!/bin/bash
set -euo pipefail
cd /home/spadi/kobayash
a=$(cat run/current-art)
base=http://127.0.0.1:5957
curl -fsS "$base/Objects/MOSAIX/Overview/root.json" -o "$a/final.json"
grep -q Complete "$a/final.json"
curl -fsS "$base/Objects/MOSAIX/Tracks/root.json" -o "$a/Tracks.root.json"
curl -fsS "$base/tracks/data.json" -o "$a/tracks.json"
curl -fsS "$base/jsrootsys/modules/main.mjs" -o /dev/null
python3 - "$a" <<'PY'
import json,sys,pathlib
a=pathlib.Path(sys.argv[1])
d=json.loads((a/'tracks.json').read_text())
c=json.loads((a/'Tracks.root.json').read_text())
assert d['tf']==9500 and len(d['tracks'])==410 and sum(t[0]>=47086 for t in d['tracks'])==200
assert c['fTitle']=='TF 9500'
o=c['fPrimitives']['arr']
assert sum(p['_typename']=='TPolyMarker3D' and p['fN']==6 for p in o)==410
assert sum(p['_typename']=='TPolyLine3D' and p['fN']==2 for p in o)==410
assert (a/'stream.tf').stat().st_size==241098340
print('ARTEMIS complete: 9500 TF, 410 candidates, 200 validation')
PY
python3 -B src/artemis/check_sink.py "$a" | tee "$a/filesink-verification.txt"
