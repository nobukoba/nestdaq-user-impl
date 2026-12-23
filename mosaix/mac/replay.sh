#!/bin/bash
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd -P)
root=${WORK_DIR:-$here/work}
full=0
if [[ -n ${RUN:-} && -z ${START:-} && ${FRAMES:-all} == all ]]; then
  full=1
fi
export full
profile=${EIC:-kumaoka}
case $profile in
  kumaoka) rev=50313e60db12b69a7237258100491d8538f5ab1c ;;
  kek) rev=06963e0a4e5912f8c3ab14cdb1978749b07e8874 ;;
  *) echo 'EIC=kumaoka or EIC=kek' >&2; exit 2 ;;
esac
for tool in docker python3 git curl; do command -v "$tool" >/dev/null || exit 1; done
python3 -c 'import sys; sys.exit("Python 3.9+ required") if sys.version_info < (3,9) else None'
docker info >/dev/null
python3 - <<'CHECK'
import socket
for port in (18083, 8081):
    with socket.socket() as sock:
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            sock.bind(('127.0.0.1', port))
        except OSError:
            raise SystemExit(f'Port {port} is busy. Check existing sessions.')
CHECK
mkdir -p "$root"
root=$(cd "$root" && pwd -P)
src="$root/$profile-$rev"
args=()
if [[ -n ${RUN:-} ]]; then
  raw=${RAW_DIR:-$HOME/mosaix/data}
  [[ "$RUN" =~ ^[1-9][0-9]{0,5}$ ]] || { echo "Use RUN=60 without leading zeros"; exit 2; }
  args+=(--run "$RUN")
else
  raw=${RAW_DIR:-$HOME/mosaix/raw9500}
  if [[ -z ${RAW_DIR:-} ]]; then args+=(--sample); fi
  RUN=1
fi
if [[ -n ${START:-} ]]; then args+=(--start "$START"); fi
if [[ -n ${FRAMES:-} ]]; then args+=(--frames "$FRAMES"); fi
out=$(mktemp -d "$root/run.XXXXXXXX")
echo "Output: $out"
if [[ $full == 1 ]]; then
  files=()
  mkdir "$out/input"
  for i in {0..5}; do
    file=$(printf '%s/0%d/run%06d.mxcr' "$raw" "$i" "$RUN")
    [[ -s "$file" ]] || { echo "Missing or empty: $file"; exit 1; }
    files+=("$(cd "$(dirname "$file")" && pwd -P)/$(basename "$file")")
    touch "$out/input/plane$i.mxcr"
  done
  mkdir -p "$here/build"
  clang++ -std=c++17 -O2 "$here/full.cpp" -o "$here/build/full"
  target=0
else
  python3 -B "$here/raw.py" "$raw" "$out/input" "${args[@]+"${args[@]}"}"
  if [[ -z ${RAW_DIR:-} && $raw == "$HOME/mosaix/raw9500" ]]; then touch "$out/sample"; fi
  target=$(cat "$out/target")
fi
export target
echo "$RUN" > "$out/run-number"
cd "$here"
if [[ ! -e "$src" ]]; then
  tmp=$(mktemp -d "$root/source.XXXXXXXX")
  git init -q "$tmp"
  git -C "$tmp" fetch --depth=1 https://github.com/11kumaoka/EICTelescopeOnlineAlignment.git "$rev"
  git -C "$tmp" checkout -q --detach FETCH_HEAD
  if [[ $profile == kek ]]; then git -C "$tmp" apply "$here/../kek-daq/patches/eic.patch"; fi
  mv "$tmp" "$src"
fi
[[ $(git -C "$src" rev-parse HEAD) == "$rev" ]]
if [[ ! -f "$src/.built" ]]; then
  echo "Building EICrecon ($profile, $rev)"
  bash compile.sh "$src"
  touch "$src/.built"
fi
bash build.sh
mkdir "$out/receiver" "$out/snapshots"
export RUN DAQ_NAME=mosaix-mac-daq DAQ_PORT=18083
export EIC_ENDPOINT=tcp://127.0.0.1:5569
bash start-web.sh "$out/input"
cleanup() {
  if [[ -n ${producer:-} ]]; then kill "$producer" 2>/dev/null || true; fi
  if [[ -n ${web:-} ]]; then kill "$web" 2>/dev/null || true; fi
  [[ -z "$cid" ]] || docker stop "$cid" >/dev/null 2>&1 || true
  docker exec "$DAQ_NAME" bash -c 'tail -n 40 /tmp/{TFB-0,MXTFB-0,MosaixReplayer-*}.log' > "$out/daq.log" 2>/dev/null || true
  bash start-web.sh --down >/dev/null 2>&1 || true
}
cid=''
trap cleanup EXIT
trap 'exit 130' INT TERM
python3 -Bu "$src/visualization/mosaix/server.py" --snapshots "$out/snapshots" --port 8081 >"$out/web.log" 2>&1 &
web=$!
source ./images.sh
cid=$(docker run -d --rm --init --platform linux/amd64 --network "container:$DAQ_NAME" \
  -v "$src:/work:ro" -v "$out:/data" -v "$here/receiver.sh:/receiver.sh:ro" -w /work \
  "$eic" bash -lc 'bash /receiver.sh "$1" > /data/eic.log 2>&1' replay "$RUN")
for i in {1..180}; do
  [[ ! -s "$out/receiver/ready.json" ]] || break
  docker inspect "$cid" >/dev/null 2>&1 || break
  sleep 1
done
if [[ ! -s "$out/receiver/ready.json" ]] || ! kill -0 "$web"; then
  tail -n 30 "$out/eic.log" "$out/web.log"; exit 1
fi
curl -fsS http://127.0.0.1:8081/ >/dev/null
source ./control.sh
echo "DAQ Controller  http://127.0.0.1:18083/"
echo "Web Monitor     http://127.0.0.1:8081/"
if [[ $full == 1 ]]; then
  echo "Run $RUN: streaming all common TF"
  build/full "$out" "${files[@]}" &
  producer=$!
fi
if [[ ${AUTO:-0} == 1 ]]; then
  transition CONNECT "DEVICE READY"
  transition "INIT TASK" READY
  transition RUN RUNNING
else
  echo "READY  http://127.0.0.1:18083/  INIT DEVICE → INIT TASK → RUN"
fi
while true; do
  if [[ -n ${producer:-} ]] && ! kill -0 "$producer" 2>/dev/null; then
    wait "$producer"
    producer=''
    target=$(cat "$out/target")
  fi
  if [[ $target != 0 && -s "$out/receiver/events.jsonl" ]] &&
      tail -1 "$out/receiver/events.jsonl" | grep "^\[$((target-1))," >/dev/null; then
    break
  fi
  if ! docker inspect "$cid" >/dev/null 2>&1; then
    tail -20 "$out/eic.log"; exit 1
  fi
  docker exec "$DAQ_NAME" bash -c 'if grep -iE "state : ERROR|fatal" /tmp/{MXTFB-0,TFB-0,MosaixReplayer-*}.log; then exit 1; fi'
  sleep 2
done
if [[ ${AUTO:-0} == 1 ]]; then
  transition STOP READY
else
  echo "$target TF received → STOP"
fi
while docker inspect "$cid" >/dev/null 2>&1; do sleep 1; done
docker exec "$DAQ_NAME" cat /tmp/MXTFB-0.log > "$out/mxtfb.log"
grep "EOS ACK TF=$target " "$out/mxtfb.log"
python3 -B verify.py "$out"
if [[ ${AUTO:-0} == 1 ]]; then
  transition "RESET TASK" "DEVICE READY"
  transition "RESET DEVICE" IDLE
  transition END EXITING
else
  echo "RESET TASK → RESET DEVICE → END PROCESS. Press Enter to close."
  read -r
fi
