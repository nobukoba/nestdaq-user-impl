#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
source "$here/images.sh"
raw=$(cd "${1:?Supply the directory with plane0.mxcr through plane5.mxcr}" && pwd -P)
for i in {0..5}; do test -s "$raw/plane$i.mxcr"; done
test -s "$here/../build/tanaka-current" || { echo 'Run bash mosaix/tanaka/build.sh first'; exit 1; }
docker info >/dev/null
export MOSAIX_SPOOL=$(mktemp -d "$here/../build/monitor.XXXXXX")
touch "$MOSAIX_SPOOL/stream.tf"
echo "FileSink DQM copy: $MOSAIX_SPOOL/stream.tf"
name=mosaix-jsroot-dqm
port=5957
if [[ ${MOSAIX_RECORD:-0} == 1 ]]; then
    name=mosaix-jsroot-replay
    port=5958
fi
base=http://127.0.0.1:$port
url="$base/tracks/monitor.html?view=tracks"
cid=$(docker run -di --platform linux/amd64 --name "$name" --entrypoint bash \
    -p 127.0.0.1:$port:5955 -v "$MOSAIX_SPOOL:/stream:ro" \
    -v "$here:/src:ro" -w /tmp "$spadi" \
    -lc 'exec bash /src/artemis.sh ArtemisOnline.C')
echo "Stop and remove monitor: docker rm -f $name"
endpoint="$base/Objects/MOSAIX/Overview/root.json"
for i in {1..120}; do
 if curl -fs --max-time 2 "$endpoint" -o "$MOSAIX_SPOOL/start.json" && grep -q 'Plane5' "$MOSAIX_SPOOL/start.json"; then
    echo "$url"
    echo "$base/tracks/planes.html"
    if [[ ${MOSAIX_RECORD:-0} == 1 ]]; then
        python3 -B "$here/record.py" "$base" "$MOSAIX_SPOOL" &
        recorder=$!
    fi
    if [[ $(uname) == Darwin ]]; then open "$url" 2>/dev/null || echo "Open manually: $url"; fi
    bash "$here/run.sh" "$raw"
    for j in {1..120}; do
      if docker logs "$cid" 2>&1 | grep -F 'TF=9500 outsideEmpty=12 hits 60467 7865 70750 13417 21584 325734'; then
        curl -fsS --max-time 5 "$endpoint" -o "$MOSAIX_SPOOL/final.json"
        grep -q 'Complete' "$MOSAIX_SPOOL/final.json"
        for k in {1..60}; do
          curl -fsS --max-time 3 "$base/tracks/data.json?t=$k" -o "$MOSAIX_SPOOL/tracks.json" &&
            python3 -c 'import json,sys;sys.exit(json.load(open(sys.argv[1]))["tf"]!=9500)' "$MOSAIX_SPOOL/tracks.json" && break
          sleep .25
        done
        python3 - "$MOSAIX_SPOOL/tracks.json" <<'PYTRACK'
import json,sys
d=json.load(open(sys.argv[1]))
n=sum(t[0]>=47086 for t in d['tracks'])
print('3D candidates:',len(d['tracks']),'validation:',n)
if (d['tf'],len(d['tracks']),n)!=(9500,410,200): raise SystemExit("track mismatch")
PYTRACK
        for k in {1..40}; do
          curl -fsS --max-time 5 "$base/Objects/MOSAIX/Tracks/root.json" -o "$MOSAIX_SPOOL/Tracks.root.json"
          if grep -q 'TF 9500' "$MOSAIX_SPOOL/Tracks.root.json"; then break; fi
          sleep .25
        done
        python3 - "$MOSAIX_SPOOL/Tracks.root.json" "$here/offsets_mm.txt" <<'PYROOT'
import json,sys
canvas=json.load(open(sys.argv[1]))
objects=canvas['fPrimitives']['arr']
assert canvas['fTitle']=='TF 9500'
assert sum(p['_typename']=='TPolyMarker3D' and p['fN']==6 for p in objects)==410
assert sum(p['_typename']=='TPolyLine3D' and p['fN']==2 for p in objects)==410
boxes={p['fUniqueID']:p for p in objects if p['_typename']=='TPolyLine3D' and p['fN']==5}
assert set(boxes)==set(range(100,106))|set(range(1000,1072))
assert {divmod(i-1000,12) for i,b in boxes.items() if b['fLineColor']==800}=={(1,4),(4,5),(5,5),(5,8)}
offsets=[list(map(float,line.split())) for line in open(sys.argv[2])]
planes=[1,0,2,3,4,5]
for j,p in enumerate(planes):
    dx,dy=offsets[j]
    for t in range(12):
        v=boxes[1000+p*12+t]['fP']
        x=(157*(t%6)-470.5)*.0228-dx
        y=(3.5 if t<6 else -447.5)*.0208-dy
        assert abs(v[1]-x)<1e-5 and abs(v[2]-y)<1e-5
        assert abs(v[7]-x-156*.0228)<1e-5 and abs(v[8]-y-444*.0208)<1e-5
for obj in objects:
    if obj['_typename']!='TPolyMarker3D': continue
    for j,p in enumerate(planes):
        z,x,y=obj['fP'][3*j:3*j+3]
        matches=[]
        for t in range(12):
            tile=boxes[1000+p*12+t]
            v=tile['fP']
            if v[0]==z and v[1]<=x<=v[7] and v[2]<=y<=v[8]: matches.append(tile)
        assert len(matches)==1 and matches[0]['fLineColor']!=800
print('JSROOT: 6 planes, 72 tiles, 410 lines, 2460 centroids')
PYROOT
        if [[ -n ${recorder:-} ]]; then
            wait "$recorder"
            docker cp "$MOSAIX_SPOOL/replay" "$cid:/tmp/web/"
            replay="$base/tracks/monitor.html?replay=1"
            echo "$replay"
            if [[ $(uname) == Darwin ]]; then open "$replay" 2>/dev/null || echo "Open manually: $replay"; fi
        fi
        echo "ARTEMIS complete: $url"
        exit 0
      fi
      sleep .25
    done
    break
 fi
 [[ $(docker inspect -f '{{.State.Running}}' "$cid") == true ]] || break
 sleep .5
done
docker logs --tail 25 "$cid"
echo 'ARTEMIS monitor did not reach the expected state.' >&2
exit 1
