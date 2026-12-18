"""Inspect one six-plane MXCR run. Only create transport markers on request."""
import argparse
import json
from pathlib import Path
import struct
import tempfile
from collections import Counter


def exact(f, size):
    data = f.read(size)
    if len(data) != size:
        raise ValueError(f'{f.name}: truncated at {f.tell()}')
    return data


def inspect_plane(path, output=None):
    counts = Counter()
    ids = []
    coverage = Counter()
    previous = -1
    boundary = 10
    with path.open('rb') as f:
        header = exact(f, 48)
        length = struct.unpack_from('<H', header, 10)[0]
        if header[:8] != b'MXCRAW01' or length < 48:
            raise ValueError(f'{path}: invalid header')
        meta = exact(f, length - 48)
        info = json.loads(meta)
        if output:
            acq = info['acquisition']
            if acq['clock_hz'] != 20000 * acq['sync_interval_cycles']:
                raise ValueError('Transport test requires 50 us windows')
            lanes = {6*s + 3*u + t for u, t, s in
                     (json.loads(v[3:]) for v in info['tiles'])}
            output.write(header + meta)
        while prefix := f.read(4):
            if len(prefix) != 4:
                raise ValueError(f'{path}: truncated prefix')
            tag, n = struct.unpack('<HH', prefix)
            if tag not in (1, 2, 3, 4):
                raise ValueError(f'{path}: unknown record at {f.tell()-4}')
            size = {2: 20, 3: 16}.get(tag, 28 + 2*n)
            record = prefix + exact(f, size - 4)
            counts[tag] += 1
            if tag == 2:
                ids.append(struct.unpack_from('<I', record, 4)[0])
            if output and tag == 1 and previous < 1000:
                w, flags, loc, lane = struct.unpack_from('<HHII', record, 4)
                if w < previous:
                    raise ValueError(f'{path}: window order changed')
                previous = w
                while boundary <= min(w, 1000):
                    output.write(struct.pack('<HHIQI', 2, boundary-1, 119+boundary//10,
                                             boundary, 0))
                    boundary += 10
                if w >= 1000:
                    continue
                if not flags & 1 or loc != 16*lane or lane not in lanes:
                    raise ValueError(f'{path}: invalid DATA in window {w}')
                coverage[w, lane] += 1
                output.write(record)
        if output:
            if not coverage or max(coverage.values()) > 1:
                raise ValueError(f'{path}: missing or duplicate DATA')
            if previous == 999 and len(coverage) == 1000*len(lanes):
                output.write(struct.pack('<HHIQI', 2, 999, 219, 1000, 0))
            elif previous < 1000:
                raise ValueError(f'{path}: no evidence for end of interval')
    if output:
        return ids
    print(json.dumps(dict(file=path.name, DATA=counts[1], TRIGGER=counts[2],
                          HEARTBEAT=counts[3], STATUS=counts[4],
                          first=ids[:1], last=ids[-1:],
                          discontinuities=sum(b != a+1 for a, b in zip(ids, ids[1:])))))
    return ids


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--transport', type=Path, help='new directory for 100 synthetic TFs')
    args = parser.parse_args()
    paths = []
    for i in range(6):
        choices = [p for p in args.directory.glob('*.mxcr')
                   if p.stem.split('_')[0] == f'plane{i}']
        if len(choices) != 1:
            parser.error(f'expected one file for plane{i}')
        paths.append(choices[0])
    if len({p.stem[6:] for p in paths}) != 1:
        parser.error('mixed run suffixes')
    sequences = [inspect_plane(p) for p in paths]
    print(json.dumps(dict(common_ids=len(set.intersection(*map(set, sequences))),
                          identical_nonempty_ids=bool(sequences[0]) and
                          all(ids == sequences[0] for ids in sequences))))
    if args.transport:
        if args.transport.exists():
            parser.error('choose a new output directory')
        with tempfile.TemporaryDirectory(dir=args.transport.parent) as tmp:
            dest = Path(tmp)/'replay'
            dest.mkdir()
            for i, path in enumerate(paths):
                with (dest/f'plane{i}.mxcr').open('xb') as out:
                    inspect_plane(path, out)
            dest.rename(args.transport)
        print('Synthetic boundaries only. No physical synchronization established.')


if __name__ == '__main__':
    main()
