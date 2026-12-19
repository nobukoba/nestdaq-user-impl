"""HTTPS frontend for the local-only daq-webctl. Never forward credentials."""
import asyncio, os, ssl, sys
from pathlib import Path
import live_cycle
import rcnp_gate
from aiohttp import web, ClientSession, WSMsgType

base = Path(__file__).resolve().parent
private = base / "run/web-private"
bind = "0.0.0.0"
port = int(sys.argv[1])
backend = f'http://127.0.0.1:{int(sys.argv[2])}'
names = {f'{host}:{port}' for host in ('daq-host','daq-host.example.org','192.0.2.10')}
tls=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
tls.minimum_version=ssl.TLSVersion.TLSv1_2
tls.load_cert_chain(private/'server.crt',private/'server.key')
def check_origin(req):
    if req.host.lower() not in names: raise web.HTTPForbidden()
    if req.headers.get('Sec-Fetch-Site')=='cross-site' and req.path!='/daq-webctl.html':
        raise web.HTTPForbidden()
    if req.path=='/daq-webctl' and req.headers.get('Origin')!='https://'+req.host:
        raise web.HTTPForbidden()
async def page(req):
    check_origin(req)
    async with ClientSession() as client:
        async with client.get(backend+'/daq-webctl.html',allow_redirects=False) as r:
            if r.status!=200: raise web.HTTPBadGateway()
            html=await r.text()
    html=html.replace('path.replace("http://", "ws://")','path.replace("https://", "wss://")')
    html=html.replace('const msg = e.data;', '''const msg = e.data;
       if (typeof msg === "string" && (msg.startsWith("monitor:") || msg.startsWith("error:"))) {
         let notice = document.getElementById("monitor-notice");
         if (!notice) {
           notice = document.createElement("p");
           notice.id = "monitor-notice";
           notice.setAttribute("role","status");
           document.body.prepend(notice);
         }
         notice.textContent = msg;
         if (msg.startsWith("monitor:")) return;
       }''')
    res=web.Response(text=html,content_type='text/html',headers={'Cache-Control':'no-store','X-Frame-Options':'DENY','Referrer-Policy':'no-referrer'})
    return res

async def pipe(src,dst,control=False):
    async for msg in src:
        if msg.type==WSMsgType.TEXT:
            if control and await rcnp_gate.block(src,msg.data):
                continue
            if control and await live_cycle.intercept(src,dst,msg.data):
                continue
            await dst.send_str(msg.data)
        elif msg.type==WSMsgType.BINARY: await dst.send_bytes(msg.data)
        else: break

async def ws(req):
    check_origin(req)
    down=web.WebSocketResponse(heartbeat=30)
    if not down.can_prepare(req).ok: raise web.HTTPBadRequest()
    async with ClientSession() as client:
        async with client.ws_connect(backend+'/daq-webctl') as up:
            await down.prepare(req)
            tasks=[asyncio.create_task(pipe(a,b,a is down)) for a,b in [(up,down),(down,up)]]
            try: await asyncio.wait(tasks,return_when=asyncio.FIRST_COMPLETED)
            finally:
                waiting=live_cycle.pending
                if waiting and getattr(waiting,'owner_ws',None) is down:
                    waiting.cancel()
                for task in tasks: task.cancel()
                await asyncio.gather(*tasks,return_exceptions=True)
    return down

async def main():
    app=web.Application()
    app.router.add_get('/daq-webctl.html',page)
    app.router.add_get('/daq-webctl',ws)
    runner=web.AppRunner(app,access_log=None)
    await runner.setup()
    try:
        await web.TCPSite(runner,bind,port,ssl_context=tls).start()
        live_cycle.folder(base/'run/current-daq').joinpath('cycle-web').touch()
        live_cycle.folder(base/'run/current-daq').joinpath('rcnp-web').touch()
        print(f'https://daq-host:{port}/daq-webctl.html',flush=True)
        pid=int((base/'run/pids/daq-webctl.pid').read_text())
        fd=os.pidfd_open(pid)
        done=asyncio.Event()
        asyncio.get_running_loop().add_reader(fd,done.set)
        await done.wait()
    finally: await runner.cleanup()
asyncio.run(main())
