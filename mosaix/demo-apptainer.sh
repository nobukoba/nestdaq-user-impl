#!/usr/bin/env bash
# Dedicated Linux demo. The SIFs share the host network.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -sm) == 'Linux x86_64' ]] || { echo 'Requires Linux x86_64 with Apptainer' >&2; exit 2; }
for cmd in git python3 curl apptainer ss setsid; do command -v "$cmd" >/dev/null || { echo "Missing $cmd"; exit 1; }; done
for port in 6379 5901 5902 5569 18080; do
  listeners=$(ss -H -ltn "sport = :$port")
  [[ -z "$listeners" ]] || { echo "TCP port $port in use"; exit 1; }
done
python3 mosaix/prepare_raw.py ../mosaix-raw-20261216
export INPUT="$PWD/../mosaix-raw-20261216/synthetic-trigger"
export APPTAINERENV_DAQ_PORT=18080
export APPTAINERENV_EIC_ENDPOINT=tcp://127.0.0.1:5569
export SPADI_IMAGE=ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c
export EIC_IMAGE=eicweb/eic_xl@sha256:adfad8d3ad800b2ee3f14a6f62f3294d136ef110e04ab5644cc70ec301386527
apptainer version
export SIF="$PWD/../kek-pf-ar-202612-sif"
mkdir -p "$SIF" mosaix/build-sif
export BUILD="$PWD/mosaix/build-sif"
export APPTAINERENV_WINDOWS=10
export APPTAINERENV_ORIGINS=0,0,0,0,0,0
export LOGS=$(mktemp -d "$PWD/../daq.XXXXXX")
test -s "$SIF/spadi-devel-full.sif" || apptainer pull "$SIF/spadi-devel-full.sif" "docker://$SPADI_IMAGE"
test -s "$SIF/eic_xl.sif" || apptainer pull "$SIF/eic_xl.sif" "docker://$EIC_IMAGE"
apptainer exec --cleanenv --bind "$PWD/mosaix:/src:ro,$BUILD:/build" \
  "$SIF/eic_xl.sif" /opt/local/sbin/entrypoint.sh bash -lc '
  set -e
  mkdir -p /build/flatbuffers
  cp -RL /opt/local/include/flatbuffers/. /build/flatbuffers/
  flatc --cpp --scoped-enums -o /build /src/MosaixTimeframe.fbs'
apptainer exec --cleanenv --bind "$PWD:/repo:ro,$BUILD:/build" \
  "$SIF/spadi-devel-full.sif" bash -lc '
  set -e
  cmake -S /repo/mosaix -B /build -DCMAKE_PREFIX_PATH=/opt/spadi \
    -DFLATBUFFERS_INCLUDE=/build -DMXTF_GENERATED=/build
  cmake --build /build -j2'
export EIC_WORK="$PWD/../mosaix-eic-apptainer"
if [[ ! -s "$EIC_WORK/current" || ! -s "$(cat "$EIC_WORK/current")/build/tf/MosaixParentAudit.so" || ${1:-} == --rebuild ]]; then
  bash mosaix/eicrecon.sh build apptainer
fi
echo "Logs: $LOGS"
setsid apptainer exec --cleanenv --bind "$PWD/mosaix:/src:ro,$BUILD:/devices:ro,$INPUT:/input:ro,$LOGS:/logs" \
  "$SIF/spadi-devel-full.sif" bash /src/run-apptainer.sh >"$LOGS/daq.log" 2>&1 &
daq=$!
rx=
terms=()
cleanup() {
  trap - EXIT INT TERM
  if [[ -n "$rx" ]]; then kill -TERM -- "-$rx" 2>/dev/null || true; fi
  kill -TERM -- "-$daq" 2>/dev/null || true
  if (( ${#terms[@]} )); then
    for term in "${terms[@]}"; do kill "$term" 2>/dev/null || true; done
  fi
  wait "$daq" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT TERM
for i in {1..240}; do
  if grep -q '^Ready at' "$LOGS/daq.log" && curl -fsS http://127.0.0.1:18080/ >/dev/null 2>&1; then break; fi
  kill -0 "$daq" 2>/dev/null || break
  sleep .5
done
grep -q '^Ready at' "$LOGS/daq.log" || { tail -30 "$LOGS/daq.log"; exit 1; }
curl -fsS http://127.0.0.1:18080/ >/dev/null
if [[ -n ${DISPLAY:-} && ${XTERM:-1} == 1 ]] && command -v xterm >/dev/null; then
  for id in web MXTFB-0 TFB-0 MosaixReplayer-{0..5}; do
    xterm -T "$id" -e tail -n 80 -F "$LOGS/$id.log" &
    terms+=("$!")
  done
fi
log="$LOGS/receiver.log"
setsid bash mosaix/eicrecon.sh receive apptainer >"$log" 2>&1 &
rx=$!
for i in {1..180}; do
  out=$(sed -n 's/^Output: //p' "$log")
  if [[ -n "$out" && -s "$out/ready.json" ]]; then break; fi
  kill -0 "$rx" 2>/dev/null || break
  sleep .5
done
if [[ -z "$out" || ! -s "$out/ready.json" ]]; then tail -30 "$log"; exit 1; fi
echo "Output: $out"
echo "READY: http://127.0.0.1:18080/  INIT DEVICE -> D-R (8) -> INIT TASK -> Rdy (8) -> RUN"
if [[ -n ${DISPLAY:-} && ${OPEN_BROWSER:-1} == 1 ]] && command -v xdg-open >/dev/null; then
  xdg-open http://127.0.0.1:18080/ >/dev/null 2>&1 &
fi
while kill -0 "$rx" 2>/dev/null; do
  if [[ -f "$out/received.jsonl" && $(wc -l < "$out/received.jsonl") -ge 100 ]]; then
    echo '100 TF received. Click STOP now.'
    break
  fi
  kill -0 "$daq" 2>/dev/null || { tail -30 "$LOGS/daq.log"; exit 1; }
  sleep .5
done
wait "$rx" || { tail -30 "$log"; exit 1; }
rx=
python3 -B mosaix/check_replay.py "$out"
echo 'RESET TASK -> RESET DEVICE -> END PROCESS, then press Enter here to close the demo.'
read -r || true
