import sys,struct,pathlib
p=pathlib.Path(sys.argv[1])
kind=int(sys.argv[2])
raw=pathlib.Path("run/input/plane0.mxcr").read_bytes()
if kind==1:
 assert (p/'mosaix.mxcr').read_bytes()==raw
else:
 b=(p/'data.dat').read_bytes()
 assert b[:8]==b'FILESNK\0' and b[-304:-296]==b'FILETRL\0'
 b=b[304:-304]
 if kind==2: assert b==raw
 else:
  pos=0;data=bytearray()
  for i in range(1,33):
   magic,n,h,id,count=struct.unpack_from('<8s4I',b,pos)
   assert magic==b'TIMEFRM\0' and h==24 and i==id and count==1
   assert b[pos+24:pos+32]==b'SUBTIME\0' and b[pos+72:pos+80]==b'HRTBEAT\0'
   data.extend(b[pos+88:pos+n]);pos+=n
  assert pos==len(b) and data==raw
  print('TF=32')
print('MATCH',len(raw),'bytes')
