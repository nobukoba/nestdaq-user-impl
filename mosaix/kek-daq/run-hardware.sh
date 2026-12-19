#!/bin/bash
if [[ ${KOBAYASH_DAQ_OWNER:-} != /home/spadi/kobayash/run ]]; then
  export KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run
  exec bash "$0" "$@"
fi
set -euo pipefail
cd /home/spadi/kobayash
source ./env.sh
check_valkey
case ${1:-} in
 mosaix_stfb_tfb_rcnp|mosaix_stfb_tfb_tlu|mosaix_mxcr|mosaix_file|mosaix_stfb_tfb_file|mosaix_stfb_tfb_mxtfb_eicrecon|mosaix_stfb_tfb_artemis) config=live_${1#mosaix_};;
 *) echo "Hardware input: mosaix_stfb_tfb_rcnp, mosaix_stfb_tfb_tlu, mosaix_mxcr, mosaix_file, mosaix_stfb_tfb_file, mosaix_stfb_tfb_mxtfb_eicrecon or mosaix_stfb_tfb_artemis"; exit 2;;
esac
case ${2:-live} in
 live) export DAQ_BIND=203.0.113.10 DAQ_PORT=18880
   ip -4 -o addr show dev enp4s0 | grep -Fq " $DAQ_BIND/" || exit 2;;
 --loopback-test) export DAQ_BIND=127.0.0.1 DAQ_PORT=19880;;
 *) exit 2;;
esac
inputs=(0 1 2 3 4)
if [[ $config == @(live_stfb_tfb_mxtfb_eicrecon|live_stfb_tfb_rcnp) ]]; then inputs+=(6); fi
for i in "${!inputs[@]}"; do
 port=$((DAQ_PORT+inputs[i]))
 [[ -z "$(ss -Hltn "sport = :$port")" ]] || { echo "TCP port $port occupied"; exit 2; }
 echo "plane$i -> $DAQ_BIND:$port"
done
if [[ $config == live_stfb_tfb_tlu ]]; then
  [[ $DAQ_BIND == 203.0.113.10 ]] || { echo "No loopback input configured for TLU"; exit 2; }
  echo "TLUSampler -> 203.0.113.11:24"
fi
# Check the requested monitor before writing topology into Valkey.
case $config in
 live_stfb_tfb_mxtfb_eicrecon|live_stfb_tfb_artemis)
   expected=--live04
   if [[ $config == live_stfb_tfb_artemis ]]; then expected=--live05; fi
   r=$(cat "$RUN_DIR/current-eic" 2>/dev/null || true)
   arg=$(cat "$r/live-arg" 2>/dev/null || true)
   local_arg=--live-local
   if [[ $expected == --live05 ]]; then local_arg=--live05-local; fi
   if [[ $arg != "$expected" && $arg != "$local_arg" ]]; then
     echo "Monitor mismatch. Finish the previous session, then run ./eic.sh $expected in terminal B." >&2
     exit 2
   fi
   if [[ $arg == "$expected" && ! -s $r/external04 ]]; then echo "External EICrecon plugins not selected. Restart with ./eic.sh $expected or ./eic.sh $local_arg" >&2; exit 2; fi
   echo "EICrecon monitor: $arg"
   ;;
esac
./topology.sh "$config"
./mq-param.sh "$config"
exec ./run.sh "$config"
