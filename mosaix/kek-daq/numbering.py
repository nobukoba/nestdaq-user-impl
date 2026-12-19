"""Next run number for kobayash DAQ. Read-only unless --save is given."""
import fcntl, os, re, socket, struct, sys, tempfile
from pathlib import Path

run=Path(os.environ.get('KOBAYASH_RUN_DIR', Path(__file__).resolve().parent/'run'))
data=run/'data'
counter=run/'next-run-number'

def configured():
    try:
        with socket.create_connection(('127.0.0.1',16381),timeout=1) as s:
            s.sendall(b'GET run_info:run_number\r\n')
            f=s.makefile('rb')
            if re.fullmatch(rb'\$\d+\r\n', f.readline(64)):
                return int(f.readline(64))
    except (OSError,ValueError):
        pass
    return 0

def started(log):
    number=None
    with log.open(errors='replace') as f:
        for line in f:
            if 'update run number ' in line:
                m=re.search(r'update run number (\d+)',line)
                if m:number=int(m[1])
            if 'READY ---> RUNNING' in line and number is not None:
                yield number

def highest():
    high=0
    for p in [*data.glob('live_*/**/run*.*'), *(run.parent/'data').glob('**/run*.*'), *(run.parent/'replay/data').glob('**/run*.*')]:
        if p.stem[3:].isdigit() and p.suffix in ('.dat','.mxcr'):
            high=max(high,int(p.stem[3:]))
    for d in [*data.glob('daq.*'), *(run/'logs').glob('daq-*')]:
        # A RUN consumes its number even if no packets arrived.
        for name in ('MosaixBridgeSampler_0.log','MosaixBridgeSampler.log','MxcrSink_0.log','MxcrSink.log'):
            log=d/name
            if log.exists():
                vals=list(started(log))
                if vals:
                    high=max(high,max(vals))
                    break
    for p in data.glob('*/*.dat'):
        with p.open('rb') as f:
            h=f.read(304)
        if len(h)==304 and h[:8]==b'FILESNK\0':
            high=max(high,struct.unpack_from('<Q',h,24)[0])
    return high

def next_run(save=False):
    with ((run/'.number.lock').open('a') if save else Path(__file__).open('r')) as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        floor=int(counter.read_text()) if counter.exists() else 1
        value=max(floor,configured(),highest()+1)
        if not 1<=value<=2147483647:raise ValueError('Invalid next run number')
        if save:
            with tempfile.NamedTemporaryFile('w',dir=run,delete=False) as f:
                print(value,file=f)
                f.flush()
                os.fsync(f.fileno())
            os.replace(f.name,counter)
        return value

if __name__=='__main__':
    print(next_run('--save' in sys.argv))
