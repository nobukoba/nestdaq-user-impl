#!/bin/bash
set -euo pipefail
cd /home/spadi/kobayash
r=$1
checks=(--check-9500)
if [[ -f "$r/replay-input" ]];then
  [[ $(cat "$r/replay-input") == "$PWD/run/replay04-run000060" || $(cat "$r/replay-input") == "$PWD/run/replay04-run000060-13000" ]] || exit 2
  checks=()
fi
if [[ $(cat "$r/mode") == live ]];then
  checks=()
  python3 - "$r" <<'EOS'
import json,sys
from pathlib import Path
p=Path(sys.argv[1])
e=json.loads((p/'receiver/eos.json').read_text())
n=e['data_messages_emitted']
if n!=e['eos_sequence'] or n!=sum(1 for _ in (p/'receiver/events.jsonl').open()): raise ValueError('EOS mismatch')
if (p/'art-dir').exists():
 d=Path((p/'art-dir').read_text().strip())
 with (d/'expected.tmp').open('x') as f:f.write(str(n))
 (d/'expected.tmp').rename(d/'expected')
print('LIVE EOS',n)
EOS
fi
tools=src/correlation/mosaix/correlation
if [[ -f "$r/kek-geometry" ]]; then tools=src/kek-correlation; fi
if [[ -f "$r/snapshots/latest.json" ]] && python3 -c 'import sys,json;sys.exit(json.load(open(sys.argv[1])).get("active_layer_mask")!=31)' "$r/snapshots/latest.json"; then
  tools=src/kek-correlation5
fi
if [[ ! -s "$r/beam.html" ]]; then
  python3 "$tools/render.py" --input "$r/receiver/reco.jsonl" "${checks[@]}" --out "$r/beam.html"
fi
python3 -B "$tools/check_tiles.py" "$r/receiver/reco.jsonl" >"$r/snapshots/tiles.csv"
python3 - "$r" <<'PY'
from pathlib import Path
import sys
d=Path(sys.argv[1])
head,rest=(d/'beam.html').read_text().split('<script>',1)
js,end=rest.split('</script>',1)
(d/'snapshots/beam.js').write_text(js)
(d/'snapshots/beam.html').write_text(head+'<script src="/beam.js"></script>'+end)
PY
if [[ $(cat "$r/mode") == live ]];then echo "LIVE RESULTS READY"; exit 0;fi
if [[ -f "$r/replay-input" ]];then
  verifier=verify-replay04.py
  if [[ $(cat "$r/replay-input") == "$PWD/run/replay04-run000060-13000" ]]; then verifier=verify_long.py; fi
  PYTHONPATH=src/eic python3 -B "$verifier" "$(cat "$r/replay-input")" "$r/receiver" | tee "$r/verification.txt"
  exit 0
fi
PYTHONPATH=src/eic python3 -B src/artemis/verify.py run/raw9500 "$r/receiver" | tee "$r/verification.txt"
