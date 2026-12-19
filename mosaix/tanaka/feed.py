"""Replay six unchanged MXCR streams in short, roughly synchronous batches."""
from pathlib import Path
import json,struct,time,subprocess,zmq
ctx=zmq.Context()
senders=[]
for i in range(6):
    s=ctx.socket(zmq.PUSH)
    s.immediate=1
    s.sndtimeo=15000
    s.linger=5000
    s.connect(f'tcp://127.0.0.1:{6100+i}')
    senders.append(s)
def wait(name,pattern,timeout=40):
    path=Path('/logs/'+name+'.log')
    start=time.monotonic()
    with path.open() as file:
        while time.monotonic()-start<timeout:
            text=file.read()
            if pattern in text:return
            if '[ERROR]' in text:raise RuntimeError(text[-1200:])
            time.sleep(.05)
    raise TimeoutError((name,pattern))
names=['TFB','MXTFB']+[f'STF{i}' for i in range(6)]
services=['TFB','MXTFB','STFB']
if Path('/tmp/monitor-ready').exists():
    names.append('FileSink')
    services.append('FileSink')
for n in names:wait(n,'CONNECTING ---> DEVICE READY')
if not all(s.poll(5000,zmq.POLLOUT) for s in senders):raise RuntimeError('STFB not connected')
time.sleep(.5)
subprocess.run(['valkey-cli','publish','daqctl',json.dumps(dict(command='change_state',value='RUN',services=services,instances=['all']))],check=True)
for n in names:wait(n,'READY ---> RUNNING')
wait('TFB','number of source = 6')
def batches(path):
    b=path.read_bytes()
    start=0
    pos=struct.unpack_from('<H',b,10)[0]
    expected=42335
    while pos<len(b):
        tag,n=struct.unpack_from('<HH',b,pos)
        if tag==2:
            if struct.unpack_from('<I',b,pos+4)[0]!=expected:raise ValueError((path,expected))
            pos+=20
            expected+=1
            if (expected-42335)%32==0 or pos==len(b):
                yield b[start:pos]
                start=pos
        elif tag in (1,4):pos+=28+2*n
        elif tag==3:pos+=16
        else:raise ValueError((path,pos,tag))
    if expected!=51837 or start!=len(b):raise ValueError('missing guard or trailing data')
inputs=[batches(Path(f'/input/plane{i}.mxcr')) for i in range(6)]
for j,batch in enumerate(zip(*inputs)):
    for s,b in zip(senders,batch):
        for k in range(0,len(b),8191):s.send(b[k:k+8191])
    if j%10==0:print('sent batches',j+1,flush=True)
    if j%4==3:wait('MXTFB',f'"timeframe_id":{(j+1)*32-2}'+'}',90)
for it in inputs:
    if next(it,None) is not None:raise ValueError('unequal stream lengths')
wait('MXTFB','MXTFB EOS ACK TF=9500 hits=499817',120)
for s in senders:s.close()
ctx.term()
