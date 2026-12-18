#!/usr/bin/env bash
# Start an isolated local NestDAQ session. The Web Controller owns all state changes.
set -euo pipefail
if [[ ${1:-} != --down && $# == 1 ]]; then src=$(cd "$1" && pwd -P); fi
cd "$(dirname "$0")"
name=${DAQ_NAME:-mosaix-daq}
port=${DAQ_PORT:-8080}
if [[ ${1:-} == --down ]]; then
  [[ $(docker inspect -f '{{index .Config.Labels "mosaix.session"}}' "$name") == web ]] || exit 1
  docker stop "$name"
  exit
fi
[[ $# == 1 ]] || { echo "Usage: bash start-web.sh INPUT_DIRECTORY | --down"; exit 2; }
bin=$(cd "${DAQ_BIN:-build}" && pwd -P)
for i in {0..5}; do test -r "$src/plane$i.mxcr" || { echo "Missing plane$i.mxcr"; exit 1; }; done
for f in MosaixSTFB MXTFB; do test -x "$bin/$f" || { echo "Missing $bin/$f"; exit 1; }; done
export PATH="/opt/X11/bin:$PATH"
if [[ ${XTERM:-1} == 1 ]]; then
  command -v xterm >/dev/null
  xdpyinfo >/dev/null
fi
image=${SPADI_IMAGE:-ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c}
docker run -d --rm --platform linux/amd64 --name "$name" --label mosaix.session=web \
  -p "127.0.0.1:$port:8080" -v "$src:/input:ro" -v "$bin:/devices:ro" \
  --entrypoint bash "$image" -lc 'exec valkey-server --bind 127.0.0.1 --dir /tmp --loadmodule /opt/spadi/lib/redistimeseries.so --save ""'
trap 'docker stop "$name" >/dev/null || true' ERR
for i in {1..100}; do
  if docker exec "$name" valkey-cli ping 2>/dev/null | grep -q PONG; then break; fi
  sleep .1
done
docker exec "$name" valkey-cli set run_info:run_number 1
idx=0
launch() {
  local id=$1
  shift
  docker exec -d "$name" bash -lc 'exec "$@" >"/tmp/$0.log" 2>&1' "$id" "$@"
  if [[ ${XTERM:-1} == 1 ]]; then
    local geom="84x14+$((idx%3*455))+$((idx/3*252))"
    nohup xterm -T "$name $id" -geometry "$geom" -fn fixed -sl 3000 -e \
      "$(command -v docker)" exec "$name" tail -n 80 -F "/tmp/$id.log" </dev/null >/dev/null 2>&1 &
  fi
  idx=$((idx+1))
}
launch web daq-webctl --http-uri http://0.0.0.0:8080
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
url="http://127.0.0.1:$port/"
for i in {1..50}; do if curl -fs "$url" >/dev/null; then break; fi; sleep .2; done
curl -fsS "$url" >/dev/null
for id in MXTFB-0 TFB-0 MosaixReplayer-{0..5}; do
  docker exec "$name" bash -c 'for i in {1..100}; do grep -q "state : IDLE" "/tmp/$0.log" && exit 0; sleep .1; done; tail -20 "/tmp/$0.log"; exit 1' "$id"
done
trap - ERR
echo "$url  (start the MXTF receiver before RUN)"
if [[ ${OPEN_BROWSER:-1} == 1 ]]; then
  if [[ $(uname) == Darwin ]]; then open "$url"; else xdg-open "$url"; fi
fi
