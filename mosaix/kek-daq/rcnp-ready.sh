#!/bin/bash
set -euo pipefail
cd /home/spadi/kobayash
source ./env.sh
check_valkey
[[ $# == 4 && $1 =~ ^(live|replay)$ && $2 =~ ^[1-9][0-9]*$ ]] || { echo 'Usage: ./rcnp-ready.sh live|replay RUN_NUMBER localhost|IPv4 PORT'; exit 2; }
out=$(cat "$RUN_DIR/current-daq")
[[ -f $out/rcnp-web ]] || { echo 'Use a fresh init.sh'; exit 2; }
endpoint=$(python3 -B rcnp/endpoint.py "$3" "$4")
if [[ $endpoint == tcp://127.0.0.1:* ]]; then
  local_run=$(printf 'run/rcnp-local/%s/run%06d' "$1" "$2")
  [[ -s "$local_run/receiver/ready.json" && ! -e "$local_run/receiver/eos.json" && $(cat "$local_run/endpoint") == "$endpoint" && -n $(ss -Hltn "sport = :$4") ]] || { echo "Start ./rcnp/eicrecon-rcnp.sh $1 $2 localhost $4 first"; exit 2; }
fi
n=$(valkey-cli -p "$REDIS_PORT" --raw GET run_info:run_number)
[[ $2 == "$n" && ! -e "$out/rcnp-issued-$n" ]] || { echo "Check Next Run $n"; exit 2; }
cfg=live_stfb_tfb_rcnp
if [[ $1 == replay ]];then cfg=mosaix_stfb_tfb_rcnp;fi
if [[ -f $out/config ]];then
  [[ $(cat "$out/config") == "$cfg" && $(cat "$out/rcnp-endpoint") == "$endpoint" ]] || { echo 'Configuration or endpoint changed. Reinitialize DAQ.'; exit 2; }
fi
printf '%s %s %s\n' "$1" "$2" "$endpoint" >"$out/rcnp-ready.tmp"
mv "$out/rcnp-ready.tmp" "$out/rcnp-ready"
echo "RCNP selected $1 Run $2 -> $endpoint"
