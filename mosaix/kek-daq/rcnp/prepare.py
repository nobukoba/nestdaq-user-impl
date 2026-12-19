from pathlib import Path
import shutil
b=Path('/home/spadi/kobayash')
e=Path('/home/spadi/eic/EICTelescopeOnlineAlignment')
import sys
r=Path(sys.argv[1])

def cp(src,dst):
 dst.parent.mkdir(parents=True,exist_ok=True)
 shutil.copy2(src,dst)
for sub in ['geometry','visualization/mosaix','mosaixReplayer']:
 for src in (e/sub).rglob('*'):
  if src.suffix in ['.py','.js','.html','.css','.xml','.json'] and '__pycache__' not in src.parts and (sub!='mosaixReplayer' or src.suffix=='.py'):
   cp(src,r/'src/eic'/src.relative_to(e))
for name in ['TelescopeStreaming.so','MosaixTracking.so','MosaixMonitoring.so','MosaixParentAudit.so','libTestbenchBarrelMetadata.so','libTestbenchBarrelMetadata.components']:
 cp(e/'build/step1'/name,r/'src/eic/build/daq-monitor'/name)
for name in ['opt/seed04/MosaixMille.so','opt/seed04/MosaixSplitting.so','src/live04-reco/Live04Reco.so']:
 cp(b/name,r/'src/eic/build/daq-monitor'/Path(name).name)
for name in ['external/install/lib/libMille2.so','result/libalgorithms_tracking.so']:
 cp(e/name,r/'src/eic/build/daq-monitor'/Path(name).name)
for name in ['kek_geometry.py','src/eic/external/jsroot-7.10.1/jsroot.js','alignment/run60_mm.txt','src/artemis/offsets_mm.txt']:
 cp(b/name,r/name)
cp(b/'rcnp/eicrecon-rcnp.sh',r/'eicrecon-rcnp.sh')
cp(b/'rcnp/endpoint.py',r/'endpoint.py')
web=r/'src/eic/visualization/mosaix/server.py'
s=web.read_text().replace('("localhost" + suffix, "127.0.0.1" + suffix)','tuple(h + suffix for h in ("localhost","127.0.0.1","receiver-host","198.51.100.21","198.51.100.22"))')
s=s.replace('ThreadingHTTPServer(("127.0.0.1", args.port)', 'ThreadingHTTPServer(("0.0.0.0", args.port)')
web.write_text(s)
