#!/bin/bash
if [[ ${KOBAYASH_DAQ_OWNER:-} != /home/spadi/kobayash/run ]]; then
  export KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run
  exec bash "$0" "$@"
fi
set -euo pipefail
cd /home/spadi/kobayash
source ./env.sh
check_valkey
config=${1:-${DAQ_CONFIG:?Set DAQ_CONFIG first}}
[[ $config == mosaix_* ]] || exit 2
out=$(cat run/current-daq)
n=6
input=run/raw9500
if [[ $config == mosaix_stfb_tfb_mxtfb_eicrecon ]]; then
  input=data/00/run000085.mxcr
  printf '%s\n' "$PWD/$input" >"$out/replay-input"
  echo "Replay 04: Run 85, data/00..05/run000085.mxcr, trigger IDs 1..706393"
fi
command -v nc >/dev/null
for ((i=0;i<n;i++)); do
  key="MosaixBridgeSampler_$i"
  [[ $(valkey-cli -p "$REDIS_PORT" -n 2 HGET "parameters:$key-0" tcp-ip) == 127.0.0.1 ]]
  [[ -z $(ss -Hltn "sport = :$((19880+i))") ]]
  if [[ $config == mosaix_stfb_tfb_mxtfb_eicrecon ]]; then
    test -s "data/0$i/run000085.mxcr"
  else
    test -s "$input/plane$i.mxcr"
  fi
done
./run.sh "$config"
echo "Waiting for Web Run. Output: $out"
touch "$out/repeat-enabled"
(
 # Only one sender per launch. Stop leaves the tmux server alive.
 last=0
 while [[ $(cat run/current-daq) == "$out" && -S "$out/daq.sock" ]]; do
   sleep .4
   # Use current listening sockets, never a listening line from a prior Run.
   sockets=$(ss -Hltn | awk '{print $4}')
   ready=1
   for ((i=0;i<n;i++)); do
     if [[ $'\n'$sockets$'\n' != *$'\n'"127.0.0.1:$((19880+i))"$'\n'* ]]; then
       ready=0
       break
     fi
   done
   (( ready )) || continue
   check_valkey || exit 1
   number=$(valkey-cli -p "$REDIS_PORT" --raw GET run_info:run_number)
   [[ "$number" =~ ^[1-9][0-9]*$ ]] || exit 1
   (( number > last )) || continue
   if [[ -f "$out/live-cycle" ]]; then
     monitor=$(cat "$out/eic-dir")
     [[ -f "$monitor/issued" && $(cat "$monitor/run-number") == "$number" ]] || continue
   fi
   [[ $(cat run/current-daq) == "$out" && -S "$out/daq.sock" ]] || exit 0
   last=$number
   echo "$number sending" >"$out/replay-state.tmp"
   mv "$out/replay-state.tmp" "$out/replay-state"
   echo "nc sending Run $number"
   if ./nc6.sh "$input"; then
     state=completed
   else
     state=failed
   fi
   echo "$number $state" >"$out/replay-state.tmp"
   mv "$out/replay-state.tmp" "$out/replay-state"
   echo "nc $state Run $number"
   [[ $state == completed ]] || exit 1
   case "$config" in
     mosaix_stfb_tfb_mxtfb_eicrecon|mosaix_stfb_tfb_artemis|mosaix_mxcr|mosaix_file|mosaix_stfb_tfb_file|mosaix_stfb_tfb_rcnp) ;;
     *) exit 0 ;;
   esac
 done
) >"$out/nc.log" 2>&1 &
