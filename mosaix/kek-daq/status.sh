#!/bin/bash
set -eu
cd /home/spadi/kobayash
if [[ $# == 0 ]]; then python3 -B ./run_number.py; fi
exec python3 - "${1:-$(cat run/current-daq)}" <<'PY'
from pathlib import Path
import re,sys
d=Path(sys.argv[1])
def last(p,rx):
 if not p.is_file():return '-'
 with p.open('rb') as f:
  f.seek(max(0,p.stat().st_size-65536))
  text=f.read().decode('utf8','replace')
  if 'state :' not in rx:text=text.rsplit('READY ---> RUNNING',1)[-1]
  hits=re.findall(rx,text)
 return hits[-1] if hits else '-'
print('DAQ',d)
if (d/'cycle-state').exists():print((d/'cycle-state').read_text().strip())
if (d/'live-cycle').exists() and (d/'eic-dir').exists():
 r=Path((d/'eic-dir').read_text().strip())
 if (r/'verified').exists():print('VERIFIED Run', (r/'run-number').read_text().strip())
 if (r/'gap-warning').exists():print('WITH DATA LOSS', (r/'gap-warning').read_text().strip())
 if (r/'failed').exists():print('CHECK FAILED - inspect terminal B')
replay=d/'replay-state'
if replay.exists():
 number,phase=replay.read_text().split()
 print('nc',phase,'Run',number)
elif (d/'repeat-enabled').exists(): print('Waiting for Web Run')
if (d/'storage-dir').exists():
 store=Path((d/'storage-dir').read_text().strip())
 print('DATA',store)
 cfg=(d/'config').read_text().strip()
 pattern='0[0-5]/run*.mxcr' if cfg.endswith('_mxcr') or cfg in ('live_stfb_tfb_mxtfb_eicrecon','live_stfb_tfb_rcnp') else 'run*.dat' if 'stfb' in cfg else '0[0-5]/run*.dat'
 if (d/'five-planes').exists():pattern=pattern.replace('[0-5]','[0-4]')
 files=[p for p in store.glob(pattern) if p.stem[3:].isdigit() and int(p.stem[3:])>=int((d/'initial-run-number').read_text())]
 if files:
  n=max(int(p.stem[3:]) for p in files)
  for p in sorted(files):
   if int(p.stem[3:])==n:print(p.relative_to(store),p.stat().st_size,'bytes')
 if cfg=='live_stfb_tfb_tlu':
  tlu=store.parent/'01'
  print('TLU DATA',tlu)
  sampler=d/'MosaixBridgeSampler_TLU.log'
  sink=d/'MxcrSink_TLU.log'
  print('TLUSampler',last(sampler,r'state : ([A-Z ]+)'),last(sampler,r'TCP (Server listening on \S+|Client connected to \S+|connection accepted|peer disconnected)'), 'forwarded',last(sampler,r'bytes forwarded: (\d+)'))
  print('TLUFileSink',last(sink,r'state : ([A-Z ]+)'),'saved',last(sink,r'bytes saved: (\d+)'))
  path=Path(last(sink,r'Saving MXCR data to (\S+)'))
  if path.parent==tlu and path.is_file():print(path.name,path.stat().st_size,'bytes')
for k in ['eic','art']:
 if (d/(k+'-dir')).exists():print(k.upper(),(d/(k+'-dir')).read_text().strip())
live=(d/'config').exists() and (d/'config').read_text().startswith('live_')
for i in range(5 if (d/'five-planes').exists() else 6):
 p=d/f'MosaixBridgeSampler_{i}.log'
 b=last(p,r'bytes forwarded: (\d+)')
 state=last(p,r'state : ([A-Z ]+)')
 if b=='-' and last(p,r'TCP Server listening on (\S+)')!='-': b='listening'
 if (d/'parallel-mxcr').exists():
  sink=d/f'MxcrSink_{i}.log'
  print('plane',i,state,b,'MxcrSink',last(sink,r'state : ([A-Z ]+)'),'saved',last(sink,r'MXCR bytes saved: (\d+)'))
 else:
  print('plane',i,state,b)
for f,rx in [('nc',r'nc completed'),('TimeFrameBuilder',r'TFB (?:TX|END) [^\n]+'),('MXTFB',r'(?:guard TF|Live accepted=|MXTFB EOS ACK)[^\n]+')]:
 if f=='nc' and replay.exists():continue
 x=last(d/(f+'.log'),rx)
 if x!='-': print(x)
for folder in [d]+([Path((d/'art-dir').read_text().strip())] if (d/'art-dir').exists() else []):
 for p in sorted(folder.iterdir()):
  if p.suffix in ['.mxcr','.dat','.tf']:print(p.name,p.stat().st_size,'bytes')
PY
