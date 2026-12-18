#!/usr/bin/env bash
# Run inside the SPADI SIF. No Docker daemon, port publishing or privileged network.
set -euo pipefail
export PATH=/opt/spadi/bin:$PATH
export LD_LIBRARY_PATH=/opt/spadi/lib:/opt/spadi/lib64:${LD_LIBRARY_PATH:-}
cd /logs
for i in {0..5}; do test -r "/input/plane$i.mxcr" || { echo "Missing plane$i.mxcr"; exit 1; }; done
for port in 6379 5901 5902 "${DAQ_PORT:-8080}"; do
  listeners=$(ss -H -ltn "sport = :$port")
  [[ -z "$listeners" ]] || { echo "TCP port $port in use"; exit 1; }
done
pids=()
cleanup() {
  trap - EXIT INT TERM
  for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done
  wait || true
}
trap cleanup EXIT
trap 'exit 130' INT TERM
launch() {
  local id=$1
  shift
  "$@" >"$id.log" 2>&1 &
  pids+=("$!")
}
launch valkey valkey-server --bind 127.0.0.1 --dir /logs --loadmodule /opt/spadi/lib/redistimeseries.so --save ""
for i in {1..100}; do
  if valkey-cli ping 2>/dev/null | grep -q PONG; then break; fi
  sleep .1
done
kill -0 "${pids[0]}"
valkey-cli set run_info:run_number 1
launch web daq-webctl --http-uri "http://127.0.0.1:${DAQ_PORT:-8080}"
common=(-S /opt/spadi/lib -P daq_service -P metrics --network-interface lo --startup-state idle
        --metrics-uri tcp://127.0.0.1:6379/1 --severity "${DAQ_SEVERITY:-info}" --color false)
launch MXTFB-0 /devices/MXTFB "${common[@]}" --service-name MXTFB --id MXTFB-0 \
  --windows "${WINDOWS:-10}" --origins "${ORIGINS:-0,0,0,0,0,0}" \
  --eic-endpoint "${EIC_ENDPOINT:-tcp://127.0.0.1:5569}" \
  --channel-config name=in,type=pull,method=connect,address=tcp://127.0.0.1:5902
launch TFB-0 TimeFrameBuilder "${common[@]}" --service-name TFB --id TFB-0 --enable-check-hbf false \
  --channel-config name=in,type=pull,method=bind,address=tcp://127.0.0.1:5901 name=out,type=push,method=bind,address=tcp://127.0.0.1:5902
for i in {0..5}; do
  launch "MosaixReplayer-$i" /devices/MosaixSTFB "${common[@]}" --service-name MosaixReplayer --id "MosaixReplayer-$i" \
    --fem-id "$i" --mxcr-file "/input/plane$i.mxcr" \
    --channel-config name=out,type=push,method=connect,address=tcp://127.0.0.1:5901
done

for id in MXTFB-0 TFB-0 MosaixReplayer-{0..5}; do
  for i in {1..150}; do
    if grep -q 'state : IDLE' "$id.log"; then break; fi
    sleep .1
  done
  grep -q 'state : IDLE' "$id.log" || { tail -20 "$id.log"; exit 1; }
done
echo "Ready at http://127.0.0.1:${DAQ_PORT:-8080}/ (Ctrl-C after STOP and reset)"
wait
