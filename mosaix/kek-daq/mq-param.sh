#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/env.sh"
check_valkey || { echo "Dedicated Valkey unavailable" >&2; exit 1; }
config=${1:-${DAQ_CONFIG:?Set DAQ_CONFIG first}}
case "$config" in live_stfb_tfb_rcnp|mosaix_stfb_tfb_rcnp|live_stfb_tfb_tlu|live_stfb_tfb_mxtfb_eicrecon|live_stfb_tfb_artemis|live_mxcr|live_file|live_stfb_tfb_file|mosaix_mxcr|mosaix_file|mosaix_stfb_tfb_file|mosaix_stfb_tfb_mxtfb_eicrecon|mosaix_stfb_tfb_artemis) ;; *) echo "Choose a TCP configuration"; exit 2;; esac
params="$KOBAYASH_DIR/configs/$config/params.sh"
[[ -r "$params" ]] || { echo "unknown config: $config" >&2; exit 2; }
# Config files use the same param helper as the exp-config scripts.
param() { valkey-cli -p "$REDIS_PORT" -n 2 HSET "parameters:$1" "${@:2}"; }
out=$(cat "$RUN_DIR/current-daq")
[[ $(valkey-cli -p "$REDIS_PORT" -n 4 GET selected) == "$config" ]]
run_number=$(valkey-cli -p "$REDIS_PORT" --raw GET run_info:run_number)
[[ "$run_number" =~ ^[1-9][0-9]*$ ]] || { echo "Invalid DAQ Run number"; exit 1; }
if [[ $config == *eicrecon || $config == *artemis ]]; then
  eic_dir=$(cat "$RUN_DIR/current-eic")
  [[ "$run_number" == "$(cat "$eic_dir/run-number")" ]] || { echo "Run number mismatch. Restart EICrecon before continuing."; exit 1; }
fi
source "$params"
valkey-cli -p "$REDIS_PORT" -n 4 SET prepared "$config"
