"""Guard only RCNP 06 runs; never expose the Valkey interface to RCNP."""
import asyncio
import json
from live_cycle import configured, read, run

def ready(d,mode,n):
    try:
        m,num,endpoint=read(d/'rcnp-ready').split()
        return (m,num)==(mode,str(n)) and endpoint==read(d/'rcnp-endpoint')
    except (ValueError,OSError):
        return False

async def block(down,msg):
    if 'redis-publish' not in msg: return False
    try:
        cmd=json.loads(msg)
        if not isinstance(cmd,dict) or cmd.get('command')!='redis-publish' or cmd.get('value')!='RUN':return False
        d=run.parent/read(run/'current-daq')
        if not (d/'config').is_file():return False
        mode={'live_stfb_tfb_rcnp':'live','mosaix_stfb_tfb_rcnp':'replay'}.get(read(d/'config'))
        if not mode:return False
    except (OSError,ValueError):
        return False
    n=await asyncio.to_thread(configured)
    if any(cmd.get(k) not in (['all'],['All'],['ALL']) for k in ('services','instances')):
        reason='Service と Instance は all を選択してください。'
    elif n<1 or not ready(d,mode,n):
        reason=f'RCNP READY Run {n} を確認し、端末 A で rcnp-ready.sh を実行してください。'
    else:
        try:
            (d/f'rcnp-issued-{n}').touch(exist_ok=False)
            return False
        except OSError:
            reason=f'Run {n} は開始済み、または記録できません。'
    await down.send_str('error: '+reason)
    return True
