"""Download and audit the Dec 17 six-plane slice or replay its v1 FileSink output."""
import argparse
from collections import Counter
import hashlib
import io
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import zipfile

from read_run import inspect_plane

URL = ('https://drive.usercontent.google.com/download?'
       'id=15JnWWmA3J06Y-7s6tap1elknSV0ZYf6B&export=download&confirm=t')
SHA = 'c06988c4acb57cf1e023bfc5457fa0751e391be11a1f44582a0972357ed0427d'
EXPECTED = [60467, 7865, 70750, 13417, 21584, 325734]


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
                if inspect_plane(path) != list(range(42335, 51837)):
                    raise ValueError(name)
        root.rename(dest)
    print('9502 common TRIGGER IDs, 9500 target intervals, no synthetic markers')


def decode(path, raw):
    from mxtf import read_tf, records, decode_payload
    digests = [hashlib.sha256() for _ in range(6)]
    prev = {}
    data = []
    outside = Counter()
    with path.open('rb') as f:
        if f.read(304)[:8] != b'FILESNK\0':
            raise ValueError('expected uncompressed FileSink v1')
        for expected in range(42335, 51837):
            ident, planes = read_tf(f)
            if ident != expected:
                raise ValueError(f'expected closing ID {expected}')
            hits = []
            for p, body in sorted(planes.items()):
                digests[p].update(body)
                end = struct.unpack_from('<H', body, len(body)-18)[0]
                if ident == 42335:
                    prev[p] = end
                    continue
                if ident == 51836:
                    continue
                if (end-prev[p]) % 65536 != 12:
                    raise ValueError('unexpected trigger width')
                for _, tag, r in records(io.BytesIO(body)):
                    if tag != 1:
                        continue
                    _, n, w, flags, loc, tile = struct.unpack_from('<4H2I', r)
                    local = (w-prev[p]) % 65536
                    packet = decode_payload(struct.unpack_from(f'<{n}H', r, 28))
                    if (not flags & 1 or loc != 16*tile or packet['window8'] != w % 256
                            or packet.get('gta', tile) != tile):
                        raise ValueError('invalid lane or window')
                    if local >= 12:
                        if packet['pixels']:
                            raise ValueError('hit outside interval')
                        outside[p, ident] += 1
                    hits.extend((p, tile, x, y, local) for _, x, y in packet['pixels'])
                prev[p] = end
            if 42335 < ident < 51836:
                data.append(hits)
        if f.read(304)[:8] != b'FILETRL\0' or f.read(1):
            raise ValueError('invalid trailer')
    for p, digest in enumerate(digests):
        if digest.digest() != hashlib.sha256((raw/f'plane{p}.mxcr').read_bytes()).digest():
            raise ValueError(f'FileSink round trip failed for plane{p}')
    counts = Counter(r[0] for frame in data for r in frame)
    if [counts[p] for p in range(6)] != EXPECTED:
        raise ValueError(counts)
    print('Out-of-range empty DATA by plane and closing ID', outside)
    print('TF', len(data), 'hits', sum(counts.values()), counts)
    return data


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('directory', type=Path)
    ap.add_argument('--archive', type=Path)
    ap.add_argument('--sink', type=Path)
    ap.add_argument('--endpoint', help='send only to a 12-window MXTF receiver')
    args = ap.parse_args()
    if args.endpoint and not args.sink:
        ap.error('--endpoint requires --sink')
    if not args.sink:
        prepare(args.directory, args.archive)
    else:
        frames = decode(args.sink, args.directory)
        if args.endpoint:
            from mxtf import replay
            replay(frames, args.endpoint, 17193254)
