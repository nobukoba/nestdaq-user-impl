from pathlib import Path
import struct
import sys
p=Path(sys.argv[1])
kind=int(sys.argv[2])
if (p/'storage-dir').exists():
 state=p/'replay-state'
 if state.exists():
  number,phase=state.read_text().split()
  if phase!='completed':sys.exit(f'Run {number}: nc {phase}')
  run_id=int(number)
 elif (p/'repeat-enabled').exists():
  sys.exit('Waiting for replay')
 else:
  run_id=int((p/'initial-run-number').read_text())
 print('Checking Run',run_id)
def output(i=None):
 if not (p/'storage-dir').exists():
  return p/('data.dat' if i is None else f'plane{i}.'+('mxcr' if kind==1 else 'dat'))
 root=Path((p/'storage-dir').read_text().strip())
 n=run_id
 if i is not None: root=root/f'{i:02d}'
 return root/(f'run{n:06d}.'+('mxcr' if kind==1 else 'dat'))
def payload(path):
 b=path.read_bytes()
 assert b[:8]==b"FILESNK\0" and b[-304:-296]==b"FILETRL\0"
 return b[304:-304]
if kind==3:
 b=payload(output())
 k=0
 f=[bytearray() for _ in range(6)]
 for i in range(42335,51837):
  m,n,h,t,c=struct.unpack_from('<8s4I',b,k)
  assert (m,h,t,c)==(b'TIMEFRM\0',24,i,6)
  j=k+h
  seen=set()
  for _ in range(6):
   m,s,l,t,_,a=struct.unpack_from('<8s5I',b,j)
   assert (m,l,t)==(b'SUBTIME\0',48,i) and b[j+48:j+56]==b'HRTBEAT\0' and a not in seen
   seen.add(a)
   f[a].extend(b[j+64:j+s]); j+=s
  k+=n
  assert k==j
 assert k==len(b)
for i in range(6):
 r=Path(f'run/raw9500/plane{i}.mxcr').read_bytes()
 actual=output(i).read_bytes() if kind==1 else payload(output(i)) if kind==2 else f[i]
 assert r==actual
 print(i,len(r),'MATCH')
