"""Compare FileSink's closed file with the captured DQM stream."""
import hashlib
from pathlib import Path

import sys
base = Path(sys.argv[1]) if len(sys.argv)>1 else Path('/monitor-data')
sink=Path((base/'sink-path').read_text().strip()) if len(sys.argv)>1 and (base/'sink-path').exists() else base/'mosaix.dat'
sha = hashlib.sha256()
with sink.open('rb') as saved, (base/'stream.tf').open('rb') as dqm:
    header=saved.read(304)
    if (base/'run-number').exists() and int.from_bytes(header[24:32],'little')!=int((base/'run-number').read_text()):
        raise ValueError('FileSink Run number mismatch')
    if header[:8] != b'FILESNK\0':
        raise ValueError('FileSink header')
    while block := dqm.read(1024*1024):
        if saved.read(len(block)) != block:
            raise ValueError(f'DQM mismatch at block ending at {dqm.tell()}')
        sha.update(block)
    trailer = saved.read(305)
    if len(trailer) != 304 or header[24:32]!=trailer[24:32] or trailer[:8] != b'FILETRL\0':
        raise ValueError('FileSink trailer or payload length')
    print('FileSink / DQM MATCH', dqm.tell(), 'bytes SHA256', sha.hexdigest())
