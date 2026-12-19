"""Validate source layout without opening any DAQ connection."""
import ast, json, re, subprocess
from pathlib import Path
root=Path(__file__).resolve().parents[1]
for file in root.rglob('*'):
    if not file.is_file() or set(file.relative_to(root).parts)&{'opt','build','run','eic','flatbuffers','nestdaq-user-impl'}:continue
    if file.suffix=='.sh':
        subprocess.run(['bash','-n',str(file)],check=True)
    elif file.suffix=='.py':
        ast.parse(file.read_text(),filename=str(file))
    elif file.suffix=='.json':
        json.loads(file.read_text())
for prefix,count in [('live_',7),('mosaix_',6),('replayer_',3)]:
    dirs=list((root/'configs').glob(prefix+'*'))
    assert len(dirs)==count
    for config in dirs:
        assert (root/'manuals'/(config.name+'.md')).is_file()
        for script in ('start.sh','params.sh','topology.sh'):
            assert (config/script).is_file(),config
        if prefix=='replayer_':continue
        params=(config/'params.sh').read_text()
        for ref in re.findall(r"source .\$KOBAYASH_DIR/(configs/\w+/params.sh)",params):params+=(root/ref).read_text()
        planes=set(map(int,re.findall(r'param MosaixBridgeSampler_(\d+)-0',params)))
        assert planes==set(range(5 if prefix=='live_' and config.name!='live_stfb_tfb_mxtfb_eicrecon' else 6)),(config,planes)
for file in [root/'README.md',root/'docs/README.md']:
    for ref in re.findall(r'\]\(([^)]+\.md)\)',file.read_text()):
        assert (file.parent/ref).is_file(),ref
print('OK: 7 live, 6 replay, 3 legacy configurations and manual links')
