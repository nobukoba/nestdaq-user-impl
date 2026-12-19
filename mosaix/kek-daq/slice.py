import struct,pathlib,mmap
root=pathlib.Path('/home/spadi/kek-2026ARTBL11/user/tkoki/cnsbridge_import/received_6planes')
out=pathlib.Path('run/raw9500');out.mkdir(parents=True,exist_ok=True)
for i in range(6):
 with (root/f'plane{i}_20261217_193254.mxcr').open('rb') as f:
  b=mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ)
  h=p=struct.unpack_from('<H',b,10)[0]; start=None; last=None
  while p<len(b):
   t,n=struct.unpack_from('<HH',b,p)
   assert 1<=t<=4
   if t==2:
    tid=struct.unpack_from('<I',b,p+4)[0]
    if tid==42335:start=p
    if tid==51836:break
   p+={2:20,3:16}.get(t,28+2*n)
  assert start and tid==51836,(i,start,tid)
  (out/f'plane{i}.mxcr').write_bytes(b[:h]+b[start:p+20])
  print(i,start,p,p-start,flush=True)
