#!/usr/bin/env bash
# Start an isolated local NestDAQ session. The Web Controller owns all state changes.
set -euo pipefail
if [[ ${1:-} != --down && $# == 1 ]]; then src=$(cd "$1" && pwd -P); fi
cd "$(dirname "$0")"
name=${DAQ_NAME:-mosaix-mac-daq}
port=${DAQ_PORT:-18083}
if [[ ${1:-} == --down ]]; then
  [[ $(docker inspect -f '{{index .Config.Labels "mosaix.session"}}' "$name") == mac ]] || exit 1
  docker stop "$name"
  exit
fi
[[ $# == 1 ]] || { echo "Usage: bash start-web.sh INPUT_DIRECTORY | --down"; exit 2; }
bin=$(cd build && pwd -P)
for i in {0..5}; do test -r "$src/plane$i.mxcr" || { echo "Missing plane$i.mxcr"; exit 1; }; done
for f in MosaixSTFB MXTFB; do test -x "$bin/$f" || { echo "Missing $bin/$f"; exit 1; }; done
source ./images.sh
docker run -d --rm --platform linux/amd64 --name "$name" --label mosaix.session=mac \
  -p "127.0.0.1:$port:8080" -v "$src:/input:ro" -v "$bin:/devices:ro" \
  --entrypoint bash "$spadi" -lc 'exec valkey-server --bind 127.0.0.1 --dir /tmp --loadmodule /opt/spadi/lib/redistimeseries.so --save ""'
trap 'docker stop "$name" >/dev/null || true' ERR
for i in {1..100}; do
  if docker exec "$name" valkey-cli ping 2>/dev/null | grep -q PONG; then break; fi
  sleep .1
done
docker exec "$name" valkey-cli set run_info:run_number "$RUN"
launch() {
  local id=$1
  shift
  docker exec -d "$name" bash -lc 'exec "$@" >"/tmp/$0.log" 2>&1' "$id" "$@"
}
launch web daq-webctl --http-uri http://0.0.0.0:8080
common=(-S /opt/spadi/lib -P daq_service -P metrics --network-interface lo --startup-state idle
        --metrics-uri tcp://127.0.0.1:6379/1 --severity info --color false)
launch MXTFB-0 /devices/MXTFB "${common[@]}" --service-name MXTFB --id MXTFB-0 \
  --whole-run "${full:-0}" --notify-at "$target" --live-input 1 --ack-timeout-ms 90000 --stream-id "$RUN" --windows 12 --origins 0,0,0,0,0,0 \
  --eic-endpoint "${EIC_ENDPOINT:-tcp://127.0.0.1:5569}" \
  --channel-config name=in,type=pull,method=connect,address=tcp://127.0.0.1:5902
launch TFB-0 TimeFrameBuilder "${common[@]}" --service-name TFB --id TFB-0 --enable-check-hbf false --buffer-timeout 120000 \
  --channel-config name=in,type=pull,method=bind,address=tcp://127.0.0.1:5901 name=out,type=push,method=bind,address=tcp://127.0.0.1:5902
follow=()
if [[ ${full:-0} == 1 ]]; then follow=(--completion-file /input/done); fi
for i in {0..5}; do
  launch "MosaixReplayer-$i" /devices/MosaixSTFB "${common[@]}" --service-name MosaixReplayer --id "MosaixReplayer-$i" \
    "${follow[@]+"${follow[@]}"}" --stf-send-timeout-ms 120000 --fem-id "$i" --mxcr-file "/input/plane$i.mxcr" \
    --channel-config name=out,type=push,method=connect,address=tcp://127.0.0.1:5901
done
url="http://127.0.0.1:$port/"
for i in {1..50}; do if curl -fs "$url" >/dev/null; then break; fi; sleep .2; done
curl -fsS "$url" >/dev/null
for id in MXTFB-0 TFB-0 MosaixReplayer-{0..5}; do
  docker exec "$name" bash -c 'for i in {1..100}; do grep -q "state : IDLE" "/tmp/$0.log" && exit 0; sleep .1; done; tail -20 "/tmp/$0.log"; exit 1' "$id"
done
trap - ERR
