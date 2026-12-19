#!/usr/bin/env bash
set -euo pipefail
cd /home/spadi/kobayash
source ./env.sh
check_valkey
key=$1
service=$2
index=$3
id="$service-$index"
binary=${key%%_*}
mapfile -t channels < <(valkey-cli -p "$REDIS_PORT" -n 4 --raw LRANGE "channels:$key" 0 -1)
mapfile -t params < <(valkey-cli -p "$REDIS_PORT" -n 2 --raw HGETALL "parameters:$key-0")
args=()
for ((i=0;i<${#params[@]};i+=2)); do args+=("--${params[i]}" "${params[i+1]}"); done
[[ -n "${channels[0]:-}" ]] || exit 2
out=$(cat run/current-daq)
if [[ $key == MXTFB && $(cat "$out/config") == live_* ]]; then binary=MXTFB5; fi
# Run 85 has variable trigger spacing. Use the same decoder as live 04.
if [[ $key == MXTFB && $(cat "$out/config") == mosaix_stfb_tfb_mxtfb_eicrecon ]]; then binary=MXTFB04; fi
if [[ $(cat "$out/config") == @(live_stfb_tfb_mxtfb_eicrecon|live_stfb_tfb_rcnp) ]]; then
  case "$key" in
    MosaixBridgeSampler_[0-5]) binary=MosaixBridgeSampler04;;
    MosaixSTFB_[0-5]) binary=MosaixSTFB04;;
    MxcrSink_[0-5]) binary=MxcrSink04;;
    MXTFB) binary=MXTFB04;;
  esac
fi
exec > >(tee "$out/$key.log") 2>&1
level=info
if [[ $service == TFB ]]; then level=${TFB_LOG_LEVEL:-debug}; fi
exec "$BIN_DIR/$binary" -S "$PLUGIN_DIR" -P daq_service -P metrics --network-interface lo --startup-state idle --color false --service-name "$service" --id "$id" \
 --registry-uri "$REDIS_URI/0" --metrics-uri "$REDIS_URI/1" --severity "$level" "${args[@]}" --channel-config "${channels[@]}"
