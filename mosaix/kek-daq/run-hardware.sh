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
for i in {0..4}; do
 port=$((DAQ_PORT+i))
 [[ -z "$(ss -Hltn "sport = :$port")" ]] || { echo "TCP port $port occupied"; exit 2; }
 echo "plane$i -> $DAQ_BIND:$port"
done
if [[ $config == live_stfb_tfb_tlu ]]; then
  [[ $DAQ_BIND == 203.0.113.10 ]] || { echo "No loopback input configured for TLU"; exit 2; }
  echo "TLUSampler -> 203.0.113.11:24"
fi
./topology.sh "$config"
./mq-param.sh "$config"
exec ./run.sh "$config"
