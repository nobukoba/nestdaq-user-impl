#!/bin/bash
source "$(dirname "$0")/session.sh"
require_daq
docker exec "$name" curl -fsS http://127.0.0.1:8080/ >/dev/null || { echo "Run ./init.sh first"; exit 1; }
mkdir "$out/started" || { echo "Already started"; exit 1; }
echo "Output: $out"
full=$(cat "$out/full")
if [[ $full == 1 ]]; then
  files=()
  while IFS= read -r -d '' file; do files+=("$file"); done < "$out/files"
  target=0
else
  target=$(cat "$out/target")
fi
cleanup() {
  if [[ -n ${producer:-} ]]; then kill "$producer" 2>/dev/null || true; fi
  docker exec "$DAQ_NAME" bash -c 'tail -n 40 /tmp/{TFB-0,MXTFB-0,MosaixReplayer-*}.log' > "$out/daq.log" 2>/dev/null || true
  docker stop "$name" >/dev/null 2>&1 || true
  if ! docker inspect "$cid" >/dev/null 2>&1; then
    docker network rm "$MOSAIX_NETWORK" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM
launch() {
  local id=$1
  shift
  docker exec -d "$name" bash -lc 'exec "$@" >"/tmp/$0.log" 2>&1' "$id" "$@"
}
common=(-S /opt/spadi/lib -P daq_service -P metrics --network-interface lo --startup-state idle
        --metrics-uri tcp://127.0.0.1:6379/1 --severity info --color false)
launch MXTFB-0 /devices/MXTFB "${common[@]}" --service-name MXTFB --id MXTFB-0 \
  --layer-mask "$mask" --whole-run "${full:-0}" --notify-at "$target" --live-input 1 --ack-timeout-ms 90000 --stream-id "$RUN" --windows 12 --origins 0,0,0,0,0,0 \
  --eic-endpoint "${EIC_ENDPOINT:-tcp://127.0.0.1:5569}" \
  --channel-config name=in,type=pull,method=connect,address=tcp://127.0.0.1:5902
launch TFB-0 TimeFrameBuilder "${common[@]}" --service-name TFB --id TFB-0 --enable-check-hbf false --buffer-timeout 120000 \
  --channel-config name=in,type=pull,method=bind,address=tcp://127.0.0.1:5901 name=out,type=push,method=bind,address=tcp://127.0.0.1:5902
follow=()
if [[ ${full:-0} == 1 ]]; then follow=(--completion-file /data/input/done); fi
devices=(MXTFB-0 TFB-0)
for i in "${layers[@]}"; do
  devices+=("MosaixReplayer-$i")
  launch "MosaixReplayer-$i" /devices/MosaixSTFB "${common[@]}" --service-name MosaixReplayer --id "MosaixReplayer-$i" \
    "${follow[@]+"${follow[@]}"}" --stf-send-timeout-ms 120000 --fem-id "$i" --mxcr-file "/data/input/plane$i.mxcr" \
    --channel-config name=out,type=push,method=connect,address=tcp://127.0.0.1:5901
done
for id in "${devices[@]}"; do
  docker exec "$name" bash -c 'for i in {1..100}; do grep -qs "state : IDLE" "/tmp/$0.log" && exit 0; sleep .1; done; tail -20 "/tmp/$0.log"; exit 1' "$id"
done
echo "$count layers (${layers[*]})  ${#devices[@]} devices"
source ./control.sh
echo "DAQ Controller  http://127.0.0.1:18083/"
echo "EICrecon Web Monitor     http://127.0.0.1:8081/"
if [[ $full == 1 ]]; then
  echo "Run $RUN: streaming all common TF"
  if [[ $INPUT == drive ]]; then
    docker exec "$name" python3 -B drive.py "$RUN" "${files[@]}" --out /data &
  else
    docker exec "$name" /devices/full /data "${files[@]}" &
  fi
  producer=$!
  # Open the bind-mounted inputs only after the first aligned data is visible.
  if [[ $INPUT == drive ]]; then
    echo "Waiting for the first aligned frames from Drive"
    while kill -0 "$producer" 2>/dev/null; do
      ready=1
      for i in "${layers[@]}"; do
        if [[ ! -s "$out/input/plane$i.mxcr" ]]; then ready=0; fi
      done
      if [[ $ready == 1 ]]; then break; fi
      sleep 1
    done
    if ! kill -0 "$producer" 2>/dev/null; then
      wait "$producer"
      producer=''
      target=$(cat "$out/target")
    fi
  fi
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
  if [[ $(docker inspect -f '{{.State.Running}}' "$cid" 2>/dev/null) != true ]]; then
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
while [[ ! -s "$out/exit-status" ]]; do
  docker inspect "$cid" >/dev/null 2>&1 || { echo "EICrecon stopped early"; exit 1; }
  sleep 1
done
[[ $(cat "$out/exit-status") == 0 ]] || { tail -n 30 "$out/eic.log"; exit 1; }
docker exec "$DAQ_NAME" cat /tmp/MXTFB-0.log > "$out/mxtfb.log"
grep "EOS ACK TF=$target " "$out/mxtfb.log"
docker exec "$name" python3 -B verify.py /data
if [[ ${AUTO:-0} == 1 ]]; then
  transition "RESET TASK" "DEVICE READY"
  transition "RESET DEVICE" IDLE
  transition END EXITING
else
  echo "RESET TASK → RESET DEVICE → END PROCESS. Press Enter to close."
  read -r
fi
