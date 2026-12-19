"""Host-side owner of one live monitor. The Web bridge requests a fresh
receiver on the next Web Run. Handles live and replay 04/05."""
import os
import signal
import subprocess
import sys
import time
from pathlib import Path

role = sys.argv[1]
script = {'eic': './eic.sh', 'art': './art-online.sh'}[role]
current = Path('run/current-' + role)

def stop_child(proc):
    # Only this worker's private process group. Never signal the device group.
    try:
        os.killpg(proc.pid, signal.SIGTERM)
        proc.wait(timeout=8)
    except ProcessLookupError:
        proc.wait()
    except subprocess.TimeoutExpired:
        os.killpg(proc.pid, signal.SIGKILL)
        proc.wait()

def quit_monitor(*_):
    raise SystemExit(0)

def main():
    number = ''
    signal.signal(signal.SIGTERM, quit_monitor)
    while True:
        old = current.read_text() if current.exists() else ''
        env = dict(os.environ, MOSAIX_CYCLE_CHILD='1', MOSAIX_CYCLE_NUMBER=number)
        args = [script] if os.getenv('MOSAIX_MONITOR_MODE') == 'replay' else [script, '--live']
        if role == 'eic' and os.getenv('MOSAIX_MONITOR_MODE') == 'live':
            args = [script, os.environ['MOSAIX_EIC_LIVE_ARG']]
        child = subprocess.Popen(args, env=env, start_new_session=True,
                                 stdin=subprocess.DEVNULL)
        folder = None
        try:
            while True:
                time.sleep(.25)
                status = child.poll()
                if status is not None and (status or folder is None or not (folder/'advance').is_file()):
                    raise SystemExit(f'{role} monitor exited. Stop and inspect the logs.')
                if folder is None:
                    if not current.exists() or current.read_text() == old:
                        continue
                    folder = Path(current.read_text().strip())
                    (folder/'supervised').touch(exist_ok=False)
                if (folder/'advance').is_file():
                    number = (folder/'advance').read_text().strip()
                    if not number.isdecimal() or int(number) < 1:
                        raise ValueError('invalid requested Run')
                    if role == 'eic' and (folder/'daq-dir').is_file() and not (folder/'tfb-offset').exists():
                        daq = Path((folder/'daq-dir').read_text().strip())
                        if (daq/'config').read_text().strip() in (
                                'live_stfb_tfb_mxtfb_eicrecon', 'mosaix_stfb_tfb_mxtfb_eicrecon'):
                            # Let EICrecon finish flushing before closing the old dashboard.
                            if child.wait() != 0:
                                raise SystemExit('EICrecon failed during Run transition')
                    break
        finally:
            if child.poll() is None:
                stop_child(child)
        # Allow HTTP proxy and container sockets to close before relaunch.
        for _ in range(80):
            ports = (18084,5570) if role == 'eic' else (5957,19120)
            listeners = {int(line.split()[1].split(':')[1],16)
                         for fn in ('/proc/net/tcp','/proc/net/tcp6')
                         for line in Path(fn).read_text().splitlines()[1:]
                         if line.split()[3] == '0A'}
            if not listeners.intersection(ports):
                break
            time.sleep(.2)
        else:
            raise SystemExit('Previous monitor ports still busy')
        print(f'Preparing {role} Run {number}', flush=True)

if __name__ == '__main__':
    main()
