"""Compare the pinned December 16 replay with the receiver's audit output."""
from collections import Counter
import json
from pathlib import Path
import sys
from prepare_raw import EXPECTED

out = Path(sys.argv[1])
eos = json.loads((out/'eos.json').read_text())
events = [json.loads(line) for line in (out/'received.jsonl').read_text().splitlines()]
if len(events) != 100 or eos['eos_sequence'] != 100 or eos['data_messages_emitted'] != 100:
    raise SystemExit('FAIL: expected 100 TFs including empty frames')
counts = Counter()
for i, event in enumerate(events):
    if event[0] != i or event[2] != i*500000:
        raise SystemExit(f'FAIL: TF index or timestamp at {i}')
    for cell, charge, timestamp in event[4]:
        layer = (cell >> 11) & 63
        if layer >= 6 or charge != 1 or timestamp not in range(0, 500000000, 50000000):
            raise SystemExit(f'FAIL: invalid hit in TF {i}')
        counts[layer] += 1
actual = [counts[i] for i in range(6)]
if actual != EXPECTED:
    raise SystemExit(f'FAIL: {actual} != {EXPECTED}')
print('PASS: 100 TF, 4616 hits, EOS 100, FemID 0..5:', actual)
