#!/usr/bin/env bash
set -euo pipefail
cd /home/spadi/kobayash
source ./env.sh
check_valkey
config=${1:-${DAQ_CONFIG:?Set DAQ_CONFIG first}}
case "$config" in live_stfb_tfb_rcnp|mosaix_stfb_tfb_rcnp|live_stfb_tfb_tlu|live_stfb_tfb_mxtfb_eicrecon|live_stfb_tfb_artemis|live_mxcr|live_file|live_stfb_tfb_file|mosaix_mxcr|mosaix_file|mosaix_stfb_tfb_file|mosaix_stfb_tfb_mxtfb_eicrecon|mosaix_stfb_tfb_artemis) ;; *) echo "Choose a TCP configuration"; exit 2;; esac
if [[ $config == *_rcnp ]]; then
  out=$(cat "$RUN_DIR/current-daq")
  mode=live
  if [[ $config == mosaix_* ]];then mode=replay;fi
  read -r m n ep <"$out/rcnp-ready" || { echo 'Confirm RCNP READY first'; exit 2; }
  [[ $mode == "$m" && $n == "$(valkey-cli -p "$REDIS_PORT" --raw GET run_info:run_number)" ]] || { echo 'RCNP Run or mode mismatch'; exit 2; }
fi
declare -A spec
endpoint() { spec["$1:$2"]="name=$2,type=$4,method=$6"; }
port=19100
link() {
  [[ -z "$(ss -Hltn "sport = :$port")" ]] || exit 2
  local addr=tcp://127.0.0.1:$port
  if [[ $3 == TimeFrameBuilder && $1 == MosaixSTFB_* ]]; then addr=tcp://127.0.0.1:19101; fi
  valkey-cli -p "$REDIS_PORT" -n 4 RPUSH "channels:$1" "${spec[$1:$2]},address=$addr"
  if [[ $3 == TimeFrameBuilder && $1 == MosaixSTFB_[1-5] ]]; then ((port+=1)); return; fi
  valkey-cli -p "$REDIS_PORT" -n 4 RPUSH "channels:$3" "${spec[$3:$4]},address=$addr"
  ((port+=1))
}
valkey-cli -p "$REDIS_PORT" -n 4 SET selected "$config" NX | grep -qx OK || { echo 'Restart dedicated control before changing topology'; exit 1; }
source "configs/$config/topology.sh"
