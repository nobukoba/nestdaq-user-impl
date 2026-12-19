import sys,socket,time,concurrent.futures,pathlib
base=pathlib.Path('/home/spadi/kobayash/run')
n=int(sys.argv[1])
assert n in (1,6)
def send(i):
 path=base/('raw9500' if n==6 else 'input')/f'plane{i}.mxcr'
 with socket.create_connection(('127.0.0.1',18881+i),timeout=25) as s,path.open('rb') as f:
  while b:=f.read(65536):
   s.sendall(b)
   if n==6: time.sleep(.02)
  print('sent',i,f.tell(),flush=True)
  time.sleep(1)
with concurrent.futures.ThreadPoolExecutor(n) as pool:list(pool.map(send,range(n)))
