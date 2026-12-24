#!/bin/bash
source "$(dirname "$0")/common.sh"
if ! info=$(docker inspect -f '{{.Id}} {{index .Config.Labels "mosaix.session"}} {{.State.Running}}' mosaix-mac-eic 2>/dev/null); then
  echo "Start eic.sh in terminal B and wait for EICrecon READY." >&2
  exit 1
fi
read -r cid session active <<< "$info"
[[ $session =~ ^run[.][a-zA-Z0-9]+$ ]] || exit 1
out="$root/$session"
if [[ $active != true || ! -f "$out/ready" || $(cat "$out/ready") != "$cid" ]]; then
  echo "Wait for EICrecon READY in terminal B. Use the same checkout." >&2
  exit 1
fi
if [[ $(cat "$out/run-number") != "$RUN" ]]; then
  echo "Run mismatch: receiver $(cat "$out/run-number"), replayer $RUN. Restart terminal B." >&2
  exit 1
fi

[[ $(git hash-object settings.sh) == "$(cat "$out/settings.hash")" ]] || {
  echo "settings.sh changed. Restart EICrecon in terminal B." >&2; exit 1;
}
export MOSAIX_NETWORK="mosaix-$session"
export EIC_ENDPOINT=tcp://receiver:5569
export RUN DAQ_NAME=mosaix-mac-daq DAQ_PORT=18083

name=$DAQ_NAME
port=$DAQ_PORT
require_daq() {
  [[ $(docker inspect -f '{{index .Config.Labels "mosaix.session"}}' "$name" 2>/dev/null) == "$session" ]] || { echo "Run ./container.sh first"; exit 1; }
}
