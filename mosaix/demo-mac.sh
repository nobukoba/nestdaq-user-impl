#!/usr/bin/env bash
# Dedicated names and port avoid the regular DAQ session.
set -euo pipefail
cd "$(dirname "$0")/.."
export DAQ_NAME=mosaix-demo-daq EIC_NAME=mosaix-demo-eic DAQ_PORT=18080
export EIC_WORK="$PWD/../mosaix-eic-docker"
export WINDOWS=10 ORIGINS=0,0,0,0,0,0
export PATH="/opt/X11/bin:$PATH"
export SPADI_IMAGE=ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c
export EIC_IMAGE=eicweb/eic_xl@sha256:adfad8d3ad800b2ee3f14a6f62f3294d136ef110e04ab5644cc70ec301386527
if [[ ${1:-} == --down ]]; then
  exec bash mosaix/start-web.sh --down
fi
for cmd in docker python3 git curl xterm xdpyinfo; do command -v "$cmd" >/dev/null || { echo "Missing $cmd"; exit 1; }; done
if ! docker info >/dev/null 2>&1; then open -a Docker; fi
if ! xdpyinfo >/dev/null 2>&1; then open -a XQuartz; fi
for i in {1..90}; do
  if docker info >/dev/null 2>&1 && xdpyinfo >/dev/null 2>&1; then break; fi
  sleep 1
done
docker info >/dev/null
xdpyinfo >/dev/null
for name in "$DAQ_NAME" "$EIC_NAME"; do
  if docker inspect "$name" >/dev/null 2>&1; then echo "$name already exists. Finish the previous demo first."; exit 1; fi
done
python3 mosaix/prepare_raw.py ../mosaix-raw-20261216
bash mosaix/pull-images.sh "$SPADI_IMAGE" "$EIC_IMAGE"
if [[ ! -x mosaix/build/MXTFB || ! -x mosaix/build/MosaixSTFB || ${1:-} == --rebuild ]]; then
  bash mosaix/build-spadi.sh
fi
if [[ ! -s "$EIC_WORK/current" || ! -s "$(cat "$EIC_WORK/current")/build/tf/MosaixParentAudit.so" || ${1:-} == --rebuild ]]; then
  bash mosaix/eicrecon.sh build docker
fi
bash mosaix/start-web.sh "$PWD/../mosaix-raw-20261216/synthetic-trigger"
log=$(mktemp "$EIC_WORK/demo.XXXXXX")
bash mosaix/eicrecon.sh receive docker >"$log" 2>&1 &
pid=$!
echo "Receiver log: $log"
for i in {1..120}; do
  out=$(sed -n 's/^Output: //p' "$log")
  if [[ -n "$out" && -s "$out/ready.json" ]]; then break; fi
  kill -0 "$pid" 2>/dev/null || break
  sleep .5
done
if [[ -z "$out" || ! -s "$out/ready.json" ]]; then tail -30 "$log"; exit 1; fi
echo "READY: http://127.0.0.1:18080/  INIT DEVICE -> D-R (8) -> INIT TASK -> Rdy (8) -> RUN"
echo "Output: $out"
while kill -0 "$pid" 2>/dev/null; do
  if [[ -f "$out/received.jsonl" && $(wc -l < "$out/received.jsonl") -ge 100 ]]; then
    echo '100 TF received. Click STOP now.'
    break
  fi
  sleep .5
done
wait "$pid" || { tail -30 "$log"; exit 1; }
python3 -B mosaix/check_replay.py "$out"
