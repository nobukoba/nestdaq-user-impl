"""Check tracking snapshot and, for replay, the current TFB counters."""
import json, re, sys, time
from pathlib import Path
r=Path(sys.argv[1])
d=Path((r/'daq-dir').read_text().strip())
n=(r/'run-number').read_text().strip()
meta=json.loads((r/'snapshots/latest.json').read_text())
count=json.loads((r/'receiver/eos.json').read_text())['data_messages_emitted']
if ('track_summary' not in meta or meta['run_numbers']!={n:count} or meta['timeframes']!=count
    or meta['run_id']!='mosaix-run-'+n or not (r/'snapshots'/meta['file']).is_file()):
    raise SystemExit('Check Tracking snapshot, Run and EOS')
entries=meta['entries']
print('Tracking: PhysicsEvents',int(entries['tracks_per_event']),'Resolved tracks',int(entries['track_chi2']))
if (r/'mode').read_text().strip()=='live':
    if (d/'six-planes').exists() and meta.get('active_layer_mask')!=63:
        raise SystemExit('Expected L0-L5 in EICrecon')
    if (d/'five-planes').exists() and meta.get('active_layer_mask')!=31:
        raise SystemExit('Expected P0-P4 in EICrecon')
    sys.exit(0)
expected=count+(2 if (r/'art-dir').exists() else 1)
for _ in range(120):
    with (d/'TimeFrameBuilder.log').open('rb') as f:
        f.seek(max(int((r/'tfb-offset').read_text()),f.seek(0,2)-131072))
        sent=re.findall(rb'TFB END sent=(\d+) failed=(\d+) pending=(\d+)',f.read())
    if sent: break
    time.sleep(.25)
if not sent or tuple(map(int,sent[-1]))!=(expected,0,0):
    raise SystemExit('TFB replay count mismatch')
if (d/'replay-state').read_text().strip()!=n+' completed':
    raise SystemExit('nc completion mismatch')
