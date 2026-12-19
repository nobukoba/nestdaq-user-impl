"""Compare KEK local Y and the candidate row mapping on fixed tile pairs."""
import sys
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean
from render import stream


def r(pairs):
    if len(pairs) < 2:
        return float('nan')
    a,b = zip(*pairs)
    x,y = mean(a),mean(b)
    scale = (sum((v-x)**2 for v in a)*sum((v-y)**2 for v in b))**.5
    return sum((u-x)*(v-y) for u,v in pairs)/scale if scale else float('nan')


def compare(path):
    half=sum(1 for _ in stream(path))//2
    freq = Counter(h[0] for hits in stream(path) for h in hits)
    out = defaultdict(list)
    for k,hits in enumerate(stream(path)):
        windows = defaultdict(list)
        for c,t,x,y,z in hits:
            layer = (c>>11)&63
            if layer not in (0,2) or freq[c]>=100:
                continue
            tile = ((c>>23)&15)-1
            row = c>>40
            mapped = (4+row)*.0208*(1 if tile<6 else -1)
            windows[t,layer].append((tile,z,mapped))
        for t in range(0,600000,50000):
            a,b = windows[t,0],windows[t,2]
            for i,u,x in a:
                for j,v,y in b:
                    for period in ('all','first' if k<half else 'second'):
                        out[period,i,j].append((u,v,x,y))
    print('period,tile0,tile2,pairs,r_kek,r_row')
    for (period,i,j),hits in sorted(out.items()):
        if len(hits)>=20:
            print(f'{period},{i},{j},{len(hits)},{r([(u,v) for u,v,x,y in hits]):.4f},{r([(x,y) for u,v,x,y in hits]):.4f}')


if __name__=='__main__':
    compare(Path(sys.argv[1]))
