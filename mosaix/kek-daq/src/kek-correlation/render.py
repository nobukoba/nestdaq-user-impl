"""Build a portable, offline correlation viewer from Timeslice TrackerHits."""
import argparse
import base64
import collections
import json
import math
from pathlib import Path
import struct


def stream(path):
    with path.open() as source:
        for k, line in enumerate(source):
            i, hits = json.loads(line)
            if i != k:
                raise ValueError(f'expected Timeslice {k}, got {i}')
            yield hits


def demo():
    # Deterministic synthetic hits, deliberately unrelated to beam data.
    for i in range(200):
        hits = []
        for w in range(12):
            for plane in range(6):
                col = (i * 3 + w + plane) % 156
                row = (i * 7 + w + plane) % 444
                cell = 201 | plane << 11 | 1 << 17 | 7 << 23 | col << 32 | row << 40
                hits.append([cell, w * 50000, 250 + 50 * plane, (col-77.5)*.0228, (row-221.5)*.0208])
        yield hits


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    mode = ap.add_mutually_exclusive_group(required=True)
    mode.add_argument('--demo', action='store_true')
    mode.add_argument('--input', type=Path)
    ap.add_argument('--out', type=Path, required=True)
    ap.add_argument('--check-9500', action='store_true')
    args = ap.parse_args()
    source = demo if args.demo else lambda: stream(args.input)
    freq = collections.Counter(h[0] for hits in source() for h in hits)
    hot = {c for c, n in freq.items() if n >= 100}
    counts = [0]*6
    data = bytearray()
    frames = 0
    for hits in source():
        record = [len(hits)]
        for c, t, x, y, z in hits:
            plane = (c >> 11) & 63
            if not (0 <= plane < 6 and abs(x - [199,150,256,410,468,524][plane]) < .0001
                    and 0 <= t < 600000 and t % 50000 == 0
                    and -14 < y < 14 and -11 < z < 11):
                raise ValueError(f'incompatible geometry or time in Timeslice {frames}')
            counts[plane] += 1
            u, v = math.floor((y+14)*4), math.floor((z+11)*4)
            record.extend((plane*9856 + v*112 + u, int(t//50000) + 16*(c in hot)))
        data.extend(struct.pack(f'<{len(record)}H', *record))
        frames += 1
    if not frames or sum(counts) != sum(freq.values()):
        raise ValueError('empty input or incomplete read')
    if args.check_9500 and (frames != 9500 or counts != [60467,7865,70750,13417,21584,325734]):
        raise ValueError(f'counts differ: {frames} {counts}')
    page = Path(__file__).with_name('index.html').read_text()
    page = page.replace('FRAME_COUNT', f'{frames:,}').replace('HOT_COUNT', str(len(hot)))
    page = page.replace('RUN_LABEL', '合成デモ' if args.demo else 'KEK · ARTEMIS 相対補正')
    page = page.replace('const embedded=""', 'const embedded="'+base64.b64encode(data).decode()+'"')
    with args.out.open('x', encoding='utf-8') as out:
        out.write(page)
    print('Timeslices', frames, 'TrackerHits', sum(counts), 'planes', counts, 'masked pixels', len(hot))


if __name__ == '__main__':
    main()
