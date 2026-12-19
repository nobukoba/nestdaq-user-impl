#!/usr/bin/env bash
set -euo pipefail
src=$(cd "$(dirname "$0")/.." && pwd -P)
source "$src/tanaka/images.sh"
raw=$(cd "${1:?Supply the raw directory from run9500.py}" && pwd -P)
build=$(cat "$src/build/tanaka-current")
for i in {0..5}; do test -s "$raw/plane$i.mxcr"; done
out=$(mktemp -d "$src/build/test9500.XXXXXX")
echo "Results: $out"
cid=$(docker run -d --rm --platform linux/amd64 -v "$build/eic:/work:ro" -v "$out:/data" -w /data "$eic" bash -lc '
 export JANA_PLUGIN_PATH="/work/build/tf:${JANA_PLUGIN_PATH:-}"
 exec timeout 800 eicrecon -Pplugins_to_ignore=default -Pplugins=log,TelescopeStreaming,MosaixParentAudit -Pnthreads=1 -Pmosaix_audit:output=/data/received.jsonl -Ptelescope_zmq_source:run_id=test -Ptelescope_zmq_source:ready_file=/data/ready.json -Ptelescope_zmq_source:eos_file=/data/eos.json mosaix-tf-ack:tcp://127.0.0.1:5569 >/data/log 2>&1')
trap 'docker stop -t 1 "$cid" >/dev/null 2>&1 || true' EXIT
docker wait "$cid" > "$out/status" &
pid=$!
for i in {1..400}; do test -s "$out/ready.json" && break; test ! -s "$out/status" || break; sleep .1; done
test -s "$out/ready.json" || { tail -25 "$out/log"; exit 1; }
extra=()
if [[ -n ${MOSAIX_SPOOL:-} ]]; then
 extra=(-e MOSAIX_MONITOR=1 -v "$MOSAIX_SPOOL:/monitor-data")
fi
docker run --rm ${extra[@]+"${extra[@]}"} --platform linux/amd64 --network "container:$cid" --entrypoint bash \
 -v "$src/tanaka:/src/tanaka:ro" -v "$raw:/input:ro" -v "$out:/logs" \
 -v "$build/bin:/binapp:ro" "$spadi" -lc 'bash /src/tanaka/devices.sh'
wait "$pid"
test "$(cat "$out/status")" = 0
grep -F 'MXTFB EOS ACK TF=9500 hits=499817' "$out/MXTFB.log"
PYTHONPATH="$build/eic" python3 -B "$src/tanaka/verify.py" "$raw" "$out" | tee "$out/verification.txt"
