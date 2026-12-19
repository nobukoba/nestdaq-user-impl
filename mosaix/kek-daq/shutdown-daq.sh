#!/bin/bash
set -eu
if [[ -n "${APPTAINER_CONTAINER:-}${SINGULARITY_CONTAINER:-}" ]]; then echo "Exit Apptainer first. Run ./shutdown-daq.sh on the DAQ host." >&2; exit 2; fi
cd /home/spadi/kobayash
exec 9>run/shutdown.lock
flock 9
if [[ -n ${1:-} && "$1" != "$(cat run/current-daq)" ]];then exit 0;fi
python3 -B ./numbering.py --save || echo "WARNING: failed to save next Run number" >&2
exec python3 - <<"PY"
import os, signal, time, subprocess, sys
from pathlib import Path
marker=b"KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run"
def getpid(name):
    try: return int(Path('run/pids',name+'.pid').read_text())
    except (OSError,ValueError): return -1
stages={getpid('web-https'):1,getpid('daq-webctl'):2,getpid('valkey'):3}
# cleanenv can remove the marker. Confirm the executable, receiver options
# and the actual /data bind mount, never trusting a stored PID alone.
def receiver_dirs():
    dirs=set()
    for mode in ('live','replay'):
        for d in Path('run/monitor',mode,'eicrecon').glob('*'):
            try:
                if d.is_symlink() or not d.is_dir(): continue
                st=d.stat()
                dirs.add((st.st_dev,st.st_ino))
            except OSError: continue
    return dirs

def local_receiver(p,dirs):
    if Path(os.readlink(p/'exe')).name!='eicrecon':return False
    args=(p/'cmdline').read_bytes().split(b'\0')
    if b'-Ptelescope_zmq_source:ready_file=/data/receiver/ready.json' not in args:return False
    if b'mosaix-mxtf-ack:tcp://127.0.0.1:5570' not in args:return False
    st=(p/'root/data').stat()
    return (st.st_dev,st.st_ino) in dirs

def targets(sig=None,stage=None):
    dirs=receiver_dirs() if stage in (None,0) else set()
    result=[]
    for p in Path('/proc').glob('[0-9]*'):
        fd=None
        try:
            if p.stat().st_uid!=os.getuid(): continue
            pid=int(p.name)
            if pid==os.getpid(): continue
            fd=os.pidfd_open(pid)
            name=(p/'comm').read_text().strip()
            if stage is not None and stages.get(pid,0)!=stage:continue
            try: owned=marker in (p/'environ').read_bytes().split(b'\0')
            except OSError: owned=False
            if not owned and name=='eicrecon':
                owned=local_receiver(p,dirs)
            if not owned:
                if name!='valkey-server' or (Path('run/pids/valkey.pid').read_text().strip()!=p.name) or not (p/'cmdline').read_bytes().startswith(b'valkey-server 127.0.0.1:16381') or not (p/'cwd').samefile('run'): continue
            if sig:
                signal.pidfd_send_signal(fd,sig)
                if name=='eicrecon':print('EICrecon',pid,sig.name,flush=True)
            result.append((pid,name))
        except (OSError,ValueError): pass
        finally:
            if fd is not None: os.close(fd)
    return result
initial=targets()
print("Stopping kobayash DAQ processes:",len(initial),flush=True)
print("EICrecon PIDs:",[pid for pid,name in initial if name=="eicrecon"],flush=True)
# Leave the control plane available until the devices have finished.
for stage in range(4):
    if not targets(signal.SIGTERM,stage): continue
    for i in range(32):
        time.sleep(.2)
        if not targets(stage=stage):break
        if i==24:targets(signal.SIGKILL,stage)
left=targets()
if left:sys.exit("DAQ processes still present: "+repr(left))
for i in range(20):
    result=subprocess.run(['./check.sh'],stdout=subprocess.PIPE,text=True)
    if result.returncode==0 and 'PORTS OK' in result.stdout:break
    time.sleep(.25)
else:sys.exit(result.stdout+"Remaining ports were not forcibly closed.")
left=targets()
if left:sys.exit("DAQ processes restarted during shutdown: "+repr(left))
print("EICrecon stopped" if any(name=="eicrecon" for _,name in initial) else "EICrecon not running")
print("SHUTDOWN OK")
PY
