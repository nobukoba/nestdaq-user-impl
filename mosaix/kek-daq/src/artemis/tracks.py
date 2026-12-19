"""Straight six-plane candidates from live EventStore hits, KEK 9500 only."""
import itertools, os
live=bool(os.getenv("MOSAIX_ART_LIVE"))
first=42336
import json
import struct
import time
from pathlib import Path

import numpy as np

base = Path(__file__).resolve().parent
hot = set(map(tuple, json.loads((base/'hot9500.json').read_text())))
off = np.loadtxt(base/'offsets_mm.txt')
order = [1, 0, 2, 3, 4, 5]
z = [0, 49, 106, 260, 318, 374]
a = np.column_stack([z, np.ones(6)])
five = a @ np.linalg.pinv(a[:5])
six = a @ np.linalg.pinv(a)


def clusters(pts, plane):
    while pts:
        if plane == 5:
            group = [min(pts)]
            pts.remove(group[0])
            for t, x, y in group:
                for dx, dy in itertools.product(range(-1, 2), repeat=2):
                    nb = t, x+dx, y+dy
                    if nb in pts:
                        pts.remove(nb)
                        group.append(nb)
        else:
            group = list(pts)
            pts.clear()
        ts, xs, ys = zip(*group)
        if min(ts) == max(ts) and max(xs)-min(xs) <= 2 and max(ys)-min(ys) <= 2:
            yield ts[0], sum(xs)/len(xs), sum(ys)/len(ys)


def xy(c):
    _, t, x, y = c
    return ((157*(t % 6)+x-470)*.0228, (y+4)*(.0208 if t < 6 else -.0208))


def candidates(buf, k):
    groups = [[c for j in ([k] if p == 0 else range(k-1, k+2))
               for c in buf.get((j, p), ())] for p in order]
    if not all(groups):
        return
    for seed in itertools.product(*groups[:5]):
        q = np.array(list(map(xy, seed))) - off[:5]
        pred = five @ q
        if max(np.linalg.norm(q-pred[:5], axis=1)) > .2:
            continue
        for last in groups[5]:
            pt = xy(last)-off[5]
            dr = np.linalg.norm(pt-pred[5])
            if dr > .3:
                continue
            obs = np.vstack([q, pt])
            fit = six @ obs
            err = max(np.linalg.norm(obs-fit, axis=1))
            if err <= .2:
                cc = seed+(last,)
                times = [c[0] for c in cc]
                yield max(times)-min(times), err, dr, cc, obs, fit


def publish(rows, n):
    used, tracks = set(), []
    for _, err, dr, cc, obs, fit in sorted(rows, key=lambda r: r[:4]):
        ids = set(enumerate(cc))
        if used & ids:
            continue
        used.update(ids)
        k = cc[1][0]
        tracks.append([(first+k//12) % (1<<32), k%12, round(float(err)*1000, 2),
                       obs.round(6).tolist(), fit[[0, 5]].round(6).tolist()])
    tracks.sort(key=lambda t: t[:2])
    snapshot = Path('/tmp/tracks.tmp')
    with snapshot.open('w') as stream:
        print(n, len(tracks), file=stream)
        for tid, w, err, points, ends in tracks:
            print(tid, w, err, *itertools.chain.from_iterable(points+ends), file=stream)
    snapshot.replace('/tmp/tracks.txt')
    tmp = Path('/tmp/web/data.tmp')
    tmp.write_text(json.dumps(dict(tf=n, z=z, order=order, tracks=tracks)))
    tmp.replace('/tmp/web/data.json')


def read(f, n):
    b = bytearray()
    while len(b) < n:
        chunk = f.read(n-len(b))
        if not chunk:
            time.sleep(.025)
        b.extend(chunk)
    return b


def run(f):
    buf, rows = {}, []
    publish(rows, 0)
    global first
    for i in (itertools.count() if live else range(9500)):
        if live:
            while not (Path("/tmp/hits.bin").stat().st_size-f.tell()>=8):
                stop=Path("/stream/expected")
                if stop.exists() and int(stop.read_text())==i:
                    if i: rows.extend(candidates(buf,12*i-1))
                    publish(rows,i)
                    return
                time.sleep(.04)
            if not i: first=int(Path("/tmp/first-trigger").read_text())+1
        index, size = struct.unpack('<II', read(f, 8))
        if index != i or size > 1000000:
            raise ValueError('bad hit stream')
        windows = {}
        for p, u, v, w in struct.iter_unpack('<4I', read(f, size*16)):
            t = u//157 + (6 if v < 444 else 0)
            x, y = u%157, 443-v if t >= 6 else v-451
            if (p, t, x, y) not in hot and not (p == 5 and t in (2, 11)):
                windows.setdefault((12*i+w, p), set()).add((t, x, y))
        for key, pts in windows.items():
            buf[key] = [(key[0], *c) for c in clusters(pts, key[1])]
        for k in range(12*i-1, 12*i+11):
            if k >= 0 and (k, 0) in buf:
                rows.extend(candidates(buf, k))
            for p in order:
                buf.pop((k-1, p), None)
        if not live and i in (4749, 9499):
            rows.extend(candidates(buf, 12*i+11))
            buf.clear()  # separate alignment and validation intervals
        if i % 128 == 0 or (not live and i == 9499):
            if live and len(rows)>4000: rows=rows[-4000:]
            publish(rows, i+1)


if __name__ == '__main__':
    with open('/tmp/hits.bin', 'rb') as stream:
        run(stream)
