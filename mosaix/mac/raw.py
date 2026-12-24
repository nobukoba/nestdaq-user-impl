"""Prepare six read-only MXCR inputs for a Mac replay."""
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import zipfile
import argparse

URL = ('https://drive.usercontent.google.com/download?'
       'id=15JnWWmA3J06Y-7s6tap1elknSV0ZYf6B&export=download&confirm=t')
SHA = 'c06988c4acb57cf1e023bfc5457fa0751e391be11a1f44582a0972357ed0427d'


def prepare(dest, archive):
    if dest.exists():
        raise FileExistsError(dest)
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        if not archive:
            archive = Path(tmp)/'raw.zip'
            subprocess.run(['curl', '-fsSL', '--retry', '2', '--max-filesize', '40000000',
                            '-o', str(archive), URL], check=True)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != SHA:
            raise ValueError('unexpected archive SHA-256')
        root = Path(tmp)/'planes'
        root.mkdir()
        with zipfile.ZipFile(archive) as z:
            receipt = json.loads(z.read('extraction_receipt.json'))
            for p in range(6):
                name = f'plane{p}_20261217_193254.mxcr'
                raw = z.read(name)
                if hashlib.sha256(raw).hexdigest() != receipt['files'][p]['sha256']:
                    raise ValueError(name)
                path = root/f'plane{p}.mxcr'
                path.write_bytes(raw)
        root.rename(dest)


def records(f):
    header = f.read(48)
    if header[:10] != b'MXCRAW01\x02\x00':
        raise ValueError(f'{f.name}: expected MXCR v2')
    n = int.from_bytes(header[10:12], 'little')
    if n < 48 or n != 48 + int.from_bytes(header[16:20], 'little'):
        raise ValueError('invalid header size')
    meta = f.read(n-48)
    if json.loads(meta)['schema'] != 'mxcr-metadata-v1':
        raise ValueError('unknown schema')
    yield 0, header + meta
    while prefix := f.read(4):
        tag, count = struct.unpack('<HH', prefix)
        if tag not in (1, 2, 3, 4):
            raise ValueError(f'{f.name}: unknown record')
        size = {2:20, 3:16}.get(tag, 28+2*count)
        row = prefix + f.read(size-4)
        if len(row) != size:
            raise ValueError(f'{f.name}: truncated input')
        yield tag, row


def extract(src, dest, start, length, sort):
    # The recorded run may have DATA on either side of the associated trigger.
    # Include one guard interval at each edge as in prepare-run60.cpp.
    first = prev = origin = None
    buckets = {}
    # Dec 17 contains empty packets displaced by up to 22 TF.
    lookback = 32
    pending = start
    with src.open('rb') as f, dest.open('xb') as g:
        for tag, row in records(f):
            if tag == 0:
                g.write(row)
            elif tag == 2:
                w, idx = struct.unpack_from('<HI', row, 2)
                if prev is not None and (idx != prev+1 or
                        (idx > start and (w-origin)%65536 != 12)):
                    raise ValueError(f'{src}: bad trigger {idx}')
                if first is None:
                    first = idx
                    if start is None:
                        start = first
                    if first > start:
                        raise ValueError(f'{src}: missing start trigger {start}')
                final = idx == start+length+1
                while sort and pending < start+length and (final or idx > pending+lookback):
                    data, closing = buckets.pop(pending)
                    for record in data.values():
                        g.write(record)
                    g.write(closing)
                    pending += 1
                if sort and final:
                    return start
                if idx == start:
                    g.write(row)
                elif start < idx <= start+length:
                    if sort:
                        buckets.setdefault(idx-1, [{}, None])[1] = row
                    else:
                        g.write(row)
                        if idx == start+length:
                            return start
                prev, origin = idx, w
            elif prev is not None and prev >= start-1:
                if not sort:
                    if prev >= start:
                        g.write(row)
                elif tag == 1:
                    n, window = struct.unpack_from('<HH', row, 2)
                    tile = struct.unpack_from('<I', row, 12)[0]
                    delta = (window-origin+32768)%65536-32768
                    frame = prev + delta//12
                    if not start <= frame < start+length:
                        continue
                    if abs(frame-prev)>lookback or not n or tile>=12:
                        raise ValueError(f'{src}: invalid window or tile')
                    if n == 1:
                        marker = struct.unpack_from('<H', row, 28)[0]
                        if marker & 0xf000 != 0xe000 or marker & 255 != window & 255:
                            raise ValueError(f'{src}: bad empty DATA at {window}')
                    data = buckets.setdefault(frame, [{}, None])[0]
                    key = (tile, window)
                    if key in data and len(data[key])>30 and n>1:
                        raise ValueError(f'{src}: duplicate nonempty DATA {key}')
                    if key not in data or n>1:
                        data[key] = row
    raise ValueError(f'{src}: insufficient triggers for requested interval')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('root', type=Path)
    p.add_argument('output', type=Path)
    p.add_argument('--run', type=int)
    p.add_argument('--start', type=int)
    p.add_argument('--frames', type=int)
    p.add_argument('--sample', action='store_true')
    p.add_argument('--mxcr', nargs=6, help='one path per layer, empty for inactive')
    a = p.parse_args()
    if a.sample and not a.root.exists():
        a.root.parent.mkdir(parents=True, exist_ok=True)
        prepare(a.root, None)
    start = a.start
    count = a.frames
    if a.run == 60:
        start = 25000 if start is None else start
        count = 13000 if count is None else count
    elif a.run is None:
        count = 9500 if count is None else count
    if not count or count < 1 or (a.run is not None and
            (not 1 <= a.run <= 999999 or start is None)) or (start is not None and start < 0):
        p.error('use RUN=1..999999 START=<opening trigger> FRAMES=<positive count>')
    paths = [a.root/(f'{i:02}/run{a.run:06}.mxcr' if a.run is not None
                     else f'plane{i}.mxcr') for i in range(6)]
    if a.mxcr:
        paths = [Path(s) if s else None for s in a.mxcr]
        if sum(bool(path) for path in paths) < 5:
            p.error('need five or six files')
    for path in paths:
        if path is not None and not path.is_file():
            raise SystemExit(f'Missing {path} (unpack .zip and .zst first)')
    a.output.mkdir(exist_ok=True)
    initial = None
    for i, src in enumerate(paths):
        if src is None:
            continue
        print(src, flush=True)
        first = extract(src, a.output/f'plane{i}.mxcr',
                        start, count, a.run is not None)
        if a.run is None and initial is not None and first != initial:
            raise ValueError('inconsistent first trigger')
        initial = first
    print(f'Opening {initial}, target {count} TF')
    (a.output.parent/'target').write_text(str(count)+'\n')
