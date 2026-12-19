"""Compare FileSink's closed file with the captured DQM stream."""
import hashlib
from pathlib import Path

base = Path('/monitor-data')
sha = hashlib.sha256()
with (base/'mosaix.dat').open('rb') as saved, (base/'stream.tf').open('rb') as dqm:
    if saved.read(304)[:8] != b'FILESNK\0':
        raise ValueError('FileSink header')
    while block := dqm.read(1024*1024):
        if saved.read(len(block)) != block:
            raise ValueError(f'DQM mismatch at block ending at {dqm.tell()}')
        sha.update(block)
    trailer = saved.read(305)
    if len(trailer) != 304 or trailer[:8] != b'FILETRL\0':
        raise ValueError('FileSink trailer or payload length')
    print('FileSink / DQM MATCH', dqm.tell(), 'bytes SHA256', sha.hexdigest())
