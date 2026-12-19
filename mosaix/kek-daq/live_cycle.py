"""Gate Web RUN for live and replay 04/05. No DAQ command is issued by a worker."""
import asyncio
import json
import os
from pathlib import Path
from numbering import configured

base = Path(__file__).resolve().parent
run = base/'run'
pending = None

def read(p):
    return p.read_text().strip()

def put(p, value):
    temp = p.with_name(p.name + '.new')
    temp.write_text(str(value)+'\n')
    temp.replace(p)

def folder(p):
    return Path(read(p))

def listening(port, address="0100007F"):
    # Inspect local kernel state without connecting to an input socket.
    return any(row.split()[3]=='0A' and row.split()[1].split(':')[0]==address and int(row.split()[1].split(':')[1],16)==port
               for name in ('/proc/net/tcp','/proc/net/tcp6')
               for row in Path(name).read_text().splitlines()[1:])

def ready(r, a, n):
    if not (r/'supervised').exists() or not (r/'receiver/ready.json').is_file():
        return False
    if int(read(r/'run-number')) != n or (r/'receiver/eos.json').exists():
        return False
    try:
        meta=json.loads(read(r/'receiver/ready.json'))
    except (OSError,ValueError):
        return False
    if meta.get('run_number')!=n or meta.get('run_id')!=f'mosaix-run-{n}':
        return False
    if not listening(5570) or not listening(18084):
        return False
    if a:
        if not (a/'supervised').exists() or not (a/'tmp/monitor-ready').exists():
            return False
        if not listening(19120) or not listening(5957):
            return False
        if not (a/'run-number').exists() or int(read(a/'run-number'))!=n:
            return False
    return True

def all_ready(d, art):
    planes=5 if (d/'five-planes').exists() else 6
    keys=['MosaixBridgeSampler_'+str(i) for i in range(planes)]
    keys+=['MosaixSTFB_'+str(i) for i in range(planes)]
    keys+=['TimeFrameBuilder','MXTFB']+(['FileSink'] if art else [])
    if (d/'parallel-mxcr').exists():
        keys += [f'MxcrSink_{i}' for i in range(6)]
    for k in keys:
        with (d/(k+'.log')).open('rb') as f:
            f.seek(max(0,os.fstat(f.fileno()).st_size-65536))
            states=[l.split(b'state : ')[-1].strip() for l in f if b'Plugin state : ' in l]
            if not states or states[-1]!=b'READY':
                return False
    return True

def check_raw(d,n):
    if read(d/'config')!='live_stfb_tfb_mxtfb_eicrecon':
        return
    root=folder(d/'storage-dir')
    for i in range(6 if (d/'six-planes').exists() else 5):
        dest=root/f'{i:02d}'
        path=dest/f'run{n:06d}.mxcr'
        if not dest.is_dir() or not os.access(dest,os.W_OK|os.X_OK):
            raise ValueError(f'MXCR 保存先に書き込めません {dest}')
        if os.path.lexists(path):
            raise ValueError(f'MXCR が既にあります {path}。Run 番号を確認してください。')

async def start(d, down, up, msg):
    global pending
    try:
        n=await asyncio.to_thread(configured)
        if n<1:
            raise ValueError('Run 番号を取得できません。')
        check_raw(d,n)
        art=(d/'art-dir').exists()
        r=folder(d/'eic-dir')
        a=folder(d/'art-dir') if art else None
        if not all_ready(d,art):
            raise ValueError('全台が Ready になってから操作してください。')
        config=read(d/'config')
        replay=config.startswith('mosaix_')
        is04=config in ('live_stfb_tfb_mxtfb_eicrecon','mosaix_stfb_tfb_mxtfb_eicrecon')
        store=base/'replay' if replay else base
        sink=store/'data'/'00'/f'run{n:06d}.dat'
        if art and sink.exists():
            raise ValueError('同名の保存ファイルがあります。Run 番号を確認してください。')
        if (r/'issued').exists():
            if not is04 and not (r/'verified').exists():
                raise ValueError('前回の照合が完了していません。端末 B を確認してください。')
            if is04 and n<=int(read(r/'run-number')):
                raise ValueError('Next を前回より大きい Run 番号にしてください。')
            if not is04 and n!=int(read(r/'run-number'))+1:
                raise ValueError('Next が前回の Run 番号 + 1 と一致しません。')
            # A closed browser cancels this coroutine, not the monitor handoff.
            resuming=(r/'advance').exists()
            if resuming and (not is04 or read(r/'advance')!=str(n)):
                raise ValueError('監視切替中の Run 番号と Next を確認してください。')
            await down.send_str(f'monitor: Run {n} の監視を準備中です。Run を押し直さずにお待ちください。')
            put(d/'cycle-state',f'Preparing Run {n}')
            if a: put(a/'advance',n)
            if not resuming: put(r/'advance',n)
            for _ in range(360):
                await asyncio.sleep(.25)
                nr=folder(run/'current-eic')
                na=folder(run/'current-art') if art else None
                if nr==r or (art and na==a): continue
                if is04 and ((nr/'issued').exists() or read(nr/'mode')!=('replay' if replay else 'live')):
                    raise ValueError('別の監視が起動しています。端末 B の Run 番号を確認してください。')
                if not ready(nr,na,n): continue
                if art:
                    if int(read(na/'run-number'))!=n: raise ValueError('ARTEMIS Run mismatch')
                    put(na/'sink-path',sink)
                    (na/'started').mkdir()
                    put(nr/'art-dir',na)
                    put(d/'art-dir',na)
                r,a=nr,na
                put(d/'eic-dir',r)
                break
            else:
                raise ValueError('監視起動がタイムアウトしました。')
        if (folder(run/'current-daq')!=d or not ready(r,a,n)
                or not all_ready(d,art) or await asyncio.to_thread(configured)!=n):
            raise ValueError('監視の準備または Run 番号を確認してください。')
        if down.closed or up.closed: return
        check_raw(d,n)
        if art and (folder(a/'sink-path')!=sink or sink.exists()):
            raise ValueError('FileSink 保存先を確認してください。')
        if not (r/'tracking').exists() or read(r/'mode')!=('replay' if replay else 'live'):
            raise ValueError('監視の起動モードを確認してください。')
        if (d/'replay-input').exists(): put(r/'replay-input',read(d/'replay-input'))
        if not is04:
            if (d/'six-planes').exists():
                for name in ['MXTFB']+[f'MosaixSTFB_{i}' for i in range(6)]:
                    put(r/(name+'-offset'), (d/(name+'.log')).stat().st_size)
            put(r/'tfb-offset',(d/'TimeFrameBuilder.log').stat().st_size)
        put(r/'daq-dir',d)
        put(d/f'monitor-{n:06d}.txt',str(r)+('\n'+str(a) if a else ''))
        (r/'issued').touch(exist_ok=False)
        put(d/'cycle-state',f'Monitors ready for Run {n}')
        await up.send_str(msg)
        await down.send_str(f'monitor: Run {n} の開始を要求しました。Running と{6 if replay or not art else 5}面の listening を確認してください。')
    except Exception as e:
        if not down.closed: await down.send_str('error: Run を開始できません。'+str(e))
    finally:
        pending=None

async def intercept(down,up,msg):
    global pending
    if 'redis-publish' not in msg or not (run/'current-daq').is_file(): return False
    d=folder(run/'current-daq')
    if not (d/'live-cycle').exists(): return False
    try: cmd=json.loads(msg)
    except ValueError: return False
    if not isinstance(cmd,dict): return False
    if cmd.get('command')!='redis-publish': return False
    if cmd.get('value')!='RUN':
        if pending and not pending.done():
            pending.cancel()
        return False
    if pending and not pending.done():
        await down.send_str('error: 監視の切替中です。Run を再度押さずにお待ちください。')
        return True
    if any([str(x).lower() for x in cmd.get(key,[])]!=['all'] for key in ('services','instances')):
        await down.send_str('error: Service と Instance は all を選択してください。')
        return True
    pending=asyncio.create_task(start(d,down,up,msg))
    pending.owner_ws=down
    return True
