import json
import sys
from pathlib import Path

out = Path(sys.argv[1])
target = int((out/'target').read_text())
run = int((out/'run-number').read_text())
rx = out/'receiver'
eos = json.loads((rx/'eos.json').read_text())
if (eos['data_messages_emitted'], eos['eos_sequence'], eos['stream_id']) != (target, target, run):
    raise SystemExit('EOS count or stream mismatch')
frames = hits = 0
with (rx/'events.jsonl').open() as audit:
    for line in audit:
        row = json.loads(line)
        if row[:2] != [frames, run]:
            raise SystemExit(f'Wrong sequence or run at {frames}')
        if 'clusters' not in row[-1] and row[-1].get('rec_hits') != len(row[4]):
            raise SystemExit(f'RecHit count mismatch at {frames}')
        hits += len(row[4])
        frames += 1
if frames != target or not (rx/'monitoring.root').stat().st_size:
    raise SystemExit('Incomplete audit or ROOT file')
if (out/'sample').exists() and target == 9500 and hits != 499817:
    raise SystemExit(f'Unexpected sample hit count {hits}')
snapshot = json.loads((out/'snapshots/latest.json').read_text())
if snapshot['timeframes'] != target or not (out/'snapshots'/snapshot['file']).stat().st_size:
    raise SystemExit('Final monitoring snapshot incomplete')
print(f'PASS: {frames} TF, {hits} hits, EOS {target}')
