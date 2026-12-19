"""Read-only check of completed local DAQ outputs. Does not allocate a run."""
import re, struct, socket
from datetime import datetime
from pathlib import Path
from numbering import next_run
ROOT=Path(__file__).resolve().parent/'run/data'

def saved(p):
    size=p.stat().st_size
    if p.suffix=='.dat' and size>608:
        with p.open('rb') as f:
            h=f.read(304)
            f.seek(-304,2)
            t=f.read()
        if h[:8]==b'FILESNK\x00' and t[:8]==b'FILETRL\x00' and h[24:32]==t[24:32]:
            return struct.unpack_from('<Q',h,24)[0]
    if p.suffix=='.mxcr' and size>48:
        with p.open('rb') as f:
            if f.read(8)!=b'MXCRAW01':return
        if p.stem.startswith('run') and p.stem[3:].isdigit():
            return int(p.stem[3:])
        log=p.with_name('MxcrSink_'+p.stem[5:]+'.log') if p.stem.startswith('plane') else p.with_name('MxcrSink.log')
        if not log.exists():return
        num=started=None
        with log.open(errors='replace') as lines:
            for line in lines:
                if 'update run number ' in line:
                    m=re.search(r'update run number (\d+)',line)
                    if m:num=int(m[1])
                if 'READY ---> RUNNING' in line:started=num
                if 'Total MXCR bytes saved:' in line and line.strip().endswith(': '+str(size)):
                    return started

def check():
    done=[]; unknown=[]
    for log in sorted([*ROOT.glob('daq.*/MxcrSink_0.log'), *ROOT.parent.glob('logs/daq-*/MxcrSink_0.log')],key=lambda f:f.stat().st_mtime_ns,reverse=True):
        attempted=num=None
        with log.open(errors='replace') as lines:
            for line in lines:
                if 'update run number ' in line:
                    m=re.search(r'update run number (\d+)',line)
                    if m:num=int(m[1])
                if 'READY ---> RUNNING' in line: attempted=num
        if attempted is None:continue
        store=log.parent/'storage-dir'
        files=list(Path(store.read_text().strip()).glob(f'0[0-5]/run{attempted:06d}.mxcr')) if store.exists() else list(log.parent.glob('plane[0-5].mxcr'))
        total=sum(f.stat().st_size for f in files)
        print('Latest 01 attempt: Run',attempted,log.parent,len(files),'files,',total,'bytes')
        if not total:print('WARNING: no MXCR data recorded')
        break
    for p in [*ROOT.glob('*/*'),*ROOT.glob('live_*/*/run*.*'),*ROOT.parent.parent.glob('data/**/run*.*'),*ROOT.parent.parent.glob('replay/data/**/run*.*')]:
        if p.suffix not in ('.mxcr','.dat') or not p.is_file(): continue
        n=saved(p)
        if n is not None: done.append((p.stat().st_mtime_ns,n,p))
        elif p.stat().st_size>48:unknown.append(p)
    used={n for _,n,_ in done}
    if done:
        stamp,n,p=max(done)
        print('Last saved Run:',n,'at',datetime.fromtimestamp(stamp/1e9).strftime('%F %T'),p.parent)
        print('Highest saved Run:',max(used))
    else: print('No confirmed MXCR/FileSink Run')
    print('Next Run on restart:',next_run())
    if unknown:print('Unconfirmed/incomplete outputs:',len(unknown))
    try:
        with socket.create_connection(('127.0.0.1',16381),timeout=1) as s:
            s.sendall(b'GET run_info:run_number\r\n')
            f=s.makefile('rb')
            if not re.fullmatch(rb'\$\d+\r\n',f.readline(64)):raise ValueError
            cur=int(f.readline(64))
        print('Configured Run:',cur, 'WARNING: already used' if cur in used else '')
    except (OSError,ValueError): print('Configured Run: unavailable')
if __name__=='__main__':check()
