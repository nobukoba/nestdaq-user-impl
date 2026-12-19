#!/bin/bash
set -euo pipefail
cd /home/spadi/kobayash
out=$(cat run/current-daq)
r=$(cat "$out/eic-dir")
[[ $(cat "$r/mode") == live ]]
python3 - "$out" "$r" <<'PY'
from pathlib import Path
import sys,json,re
d,r=map(Path,sys.argv[1:])
import time
eos=json.loads((r/'receiver/eos.json').read_text())
n=eos['data_messages_emitted']
if int((r/'run-number').read_text())!=eos['stream_id'] or eos['eos_sequence']!=n:
 raise SystemExit('Run number or EOS mismatch')
for _ in range(120):
 with (d/'TimeFrameBuilder.log').open('rb') as f:
  offset=int((r/'tfb-offset').read_text()) if (r/'tfb-offset').is_file() else 0
  f.seek(max(offset,f.seek(0,2)-131072))
  text=f.read().decode(errors='replace').rsplit('READY ---> RUNNING',1)[-1]
 sent=re.findall(r'TFB END sent=(\d+) failed=(\d+) pending=(\d+)',text)
 if sent:break
 time.sleep(.25)
if not sent or tuple(map(int,sent[-1]))!=(n+1,0,0) or n<1:raise SystemExit('Check TFB and EOS counts')
if sum(1 for _ in (r/'receiver/reco.jsonl').open())!=n:raise SystemExit('Reconstruction count mismatch')
if (d/'config').read_text().strip()=='live_stfb_tfb_mxtfb_eicrecon' and (d/'storage-dir').exists():
 root=Path((d/'storage-dir').read_text().strip())
 for i in range(5):
  path=root/f'{i:02d}'/f"run{eos['stream_id']:06d}.mxcr"
  log=d/f'MosaixBridgeSampler_{i}.log'
  for _ in range(120):
   with log.open('rb') as f:
    f.seek(max(0,f.seek(0,2)-65536))
    m=re.search(rb'MXCR closed '+re.escape(bytes(path))+rb' saved=(\d+) forwarded=(\d+)',f.read())
   if m:break
   time.sleep(.25)
  if not m or not (int(m[1])==int(m[2])==path.stat().st_size>48):
   raise SystemExit(f'MXCR size or close mismatch {path}')
  with path.open('rb') as f:
   if f.read(8)!=b'MXCRAW01':raise SystemExit(f'MXCR header mismatch {path}')
  print('MXCR MATCH',path,int(m[1]),'bytes')
print('LIVE MATCH' ,n,'frames',r)
PY
if [[ -e "$out/art-dir" ]]; then
 a=$(cat "$out/art-dir")
 [[ "$(cat "$r/art-dir")" == "$a" ]] || exit 1
 echo "$a"
 matched=0
 for j in {1..30};do
  curl --noproxy "*" --max-time 3 -fsS 'http://127.0.0.1:5957/Objects/MOSAIX/Overview/root.json' -o "$a/live-final.json" || { sleep 1; continue; }
  curl --noproxy "*" --max-time 3 -fsS 'http://127.0.0.1:5957/tracks/data.json' -o "$a/live-tracks.json" || { sleep 1; continue; }
  if grep -q Complete "$a/live-final.json" && python3 -c 'import json,sys;sys.exit(json.load(open(sys.argv[1]))["tf"]!=int(sys.argv[2]))' "$a/live-tracks.json" "$(cat "$a/expected")";then matched=1; break;fi
  sleep 1
 done
 [[ $matched == 1 ]] || { echo "ARTEMIS not complete";exit 1; }
 python3 -B src/artemis/check_sink.py "$a"
fi
