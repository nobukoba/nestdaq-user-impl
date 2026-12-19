"""Offline Run 88 check. Only reads the supplied EICrecon and MXCR files."""
import argparse
import json
import mmap
import statistics
import struct
from bisect import bisect_left, bisect_right
from collections import defaultdict
from pathlib import Path

PEAKS = (41228, 42895, 44561, 46227)


def raw_counts(path):
    # In this run TF index j starts at trigger j+1 and ends at trigger j+2.
    counts = dict.fromkeys(PEAKS, 0)
    with path.open('rb') as src, mmap.mmap(src.fileno(), 0, access=mmap.ACCESS_READ) as buf:
        pos = struct.unpack_from('<H', buf, 10)[0]
        trigger = 0
        while trigger <= max(PEAKS) + 1:
            kind, size = struct.unpack_from('<HH', buf, pos)
            length = {2: 20, 3: 16}.get(kind, 28 + 2 * size)
            if kind not in (1, 2, 3, 4) or pos + length > len(buf):
                raise ValueError(f'Invalid record at {path} offset {pos}')
            if kind == 2:
                current = struct.unpack_from('<I', buf, pos + 4)[0]
                if current != trigger + 1:
                    raise ValueError(f'Nonconsecutive trigger {current} in {path}')
                trigger = current
            elif kind == 1 and trigger - 1 in counts and size > 2:
                # Skip first/last words and region headers.
                words = struct.unpack_from(f'<{size}H', buf, pos + 28)
                counts[trigger - 1] += sum((w & 0xfc00) != 0xac00 for w in words[1:-1])
            pos += length
    return counts


def pairs(left, right):
    total = band = 0
    for w, xs in left.items():
        for u in range(w - 2, w + 3):
            ys = right.get(u, ())
            total += len(xs) * len(ys)
            for x in xs:
                band += bisect_right(ys, x - 5) - bisect_left(ys, x - 9)
    return total, band


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('reco', type=Path)
    parser.add_argument('data', type=Path)
    args = parser.parse_args()
    groups = defaultdict(list)
    sizes = []
    peaks = {}
    with args.reco.open() as stream:
        for j, line in enumerate(stream):
            index, hits = json.loads(line)
            if index != j:
                raise ValueError(f'Unexpected frame {index} at {j}')
            sizes.append(len(hits))
            name = ('burst' if len(hits) > 500 else 'early' if j < PEAKS[0]
                    else 'late' if j >= 51663 else 'middle')
            views = [defaultdict(list), defaultdict(list)]
            layers = [0] * 6
            for cell, time, _, x, y in hits:
                layer = (cell >> 11) & 63
                layers[layer] += 1
                if layer in (0, 2):
                    views[layer // 2][int(time / 50000)].append(int((x + 12) * 4))
            for ys in views[1].values():
                ys.sort()
            groups[name].append(views)
            if j in PEAKS:
                peaks[j] = layers
                print(j, layers, 'hits', len(hits), 'unique cells', len({h[0] for h in hits}))
    if len(sizes) != 61663:
        raise ValueError('Expected the complete Run 88 reconstruction')
    print('median', statistics.median(sizes))
    for name, frames in groups.items():
        offsets = range(1, len(frames)) if name == 'burst' else (11, 37, 83)
        for shifts in [(0,), offsets]:
            total = band = 0
            for i, (left, _) in enumerate(frames):
                for shift in shifts:
                    n, k = pairs(left, frames[(i + shift) % len(frames)][1])
                    total += n
                    band += k
            print(name, len(frames), 'same' if shifts == (0,) else 'mixed',
                  total, band, f'{band / total:.4%}')
    for layer in range(6):
        raw = raw_counts(args.data / f'{layer:02}' / 'run000088.mxcr')
        if any(raw[j] != peaks[j][layer] for j in PEAKS):
            raise ValueError(f'Count mismatch on layer {layer}: {raw}')
        print('MXCR match', layer, raw)


if __name__ == '__main__':
    main()
