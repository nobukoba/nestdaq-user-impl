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
if not sent or n<1:raise SystemExit('Check TFB and EOS counts')
complete,failed,pending=map(int,sent[-1])
if complete!=n+1:raise SystemExit('TFB and EOS counts differ')
if (d/'six-planes').exists():
 def counters(name):
  offset=int((r/(name+'-offset')).read_text())
  missing=0
  count=None
  with (d/(name+'.log')).open('rb') as log:
   log.seek(offset)
   for line in log:
    m=re.search(rb'(?:TRIGGER|TF) gap .*missing=(\d+)',line)
    if m:missing+=int(m[1])
    m=re.search(rb'MosaixSTFB fem=\d+ STF=(\d+)',line)
    if m:count=int(m[1])
  return missing,count
 lost,_=counters('MXTFB')
 if lost:
  for i in range(6):
   missing,count=counters(f'MosaixSTFB_{i}')
   if count is None or count+missing!=complete+lost:
    raise SystemExit(f'Unexplained STF count on input {i}')
  note=f'TRIGGER GAPS: omitted={lost} complete={complete} failed={failed} pending={pending}'
  print(note,flush=True)
  (r/'gap-warning').write_text(note+'\n')
 if failed+pending>lost:raise SystemExit('Unexplained incomplete TFs')
elif failed or pending:raise SystemExit('Check TFB and EOS counts')
if sum(1 for _ in (r/'receiver/reco.jsonl').open())!=n:raise SystemExit('Reconstruction count mismatch')
if (d/'config').read_text().strip()=='live_stfb_tfb_mxtfb_eicrecon' and (d/'storage-dir').exists():
 root=Path((d/'storage-dir').read_text().strip())
 for i in range(6 if (d/'six-planes').exists() else 5):
  path=root/f'{i:02d}'/f"run{eos['stream_id']:06d}.mxcr"
  log=d/f'MosaixBridgeSampler_{i}.log'
  parallel=(d/'parallel-mxcr').exists()
  def tail(name,pattern):
   with name.open('rb') as f:
    f.seek(max(0,f.seek(0,2)-131072))
    return re.search(pattern,f.read())
  for _ in range(120):
   if parallel:
    m=tail(d/f'MxcrSink_{i}.log',rb'MXCR closed '+re.escape(bytes(path))+rb' saved=(\d+)')
    tx=tail(log,rb'Fanout Run=0*'+str(eos['stream_id']).encode()+rb' received=(\d+) raw=(\d+) forwarded=(\d+)')
    if m and tx:break
   else:
    m=tail(log,rb'MXCR closed '+re.escape(bytes(path))+rb' saved=(\d+) forwarded=(\d+)')
    if m:break
   time.sleep(.25)
  if not m or (parallel and not tx):raise SystemExit(f'Missing MXCR close or transfer counts {path}')
  counts=m.groups()+(tx.groups() if parallel else ())
  size=path.stat().st_size
  if size<=48 or any(int(value)!=size for value in counts):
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
