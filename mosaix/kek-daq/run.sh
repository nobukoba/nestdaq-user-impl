#!/usr/bin/env bash
if [[ ${KOBAYASH_DAQ_OWNER:-} != /home/spadi/kobayash/run ]]; then
  export KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run
  exec bash "$0" "$@"
fi
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/env.sh"
config=${1:-${DAQ_CONFIG:?Set DAQ_CONFIG first}}
case "$config" in live_stfb_tfb_rcnp|mosaix_stfb_tfb_rcnp|live_stfb_tfb_tlu|live_stfb_tfb_mxtfb_eicrecon|live_stfb_tfb_artemis|live_mxcr|live_file|live_stfb_tfb_file|mosaix_mxcr|mosaix_file|mosaix_stfb_tfb_file|mosaix_stfb_tfb_mxtfb_eicrecon|mosaix_stfb_tfb_artemis) ;; *) echo "Choose a TCP configuration"; exit 2;; esac
dir="$KOBAYASH_DIR/configs/$config"
[[ -d "$dir" ]] || { echo "unknown config: $config" >&2; exit 2; }
export KOBAYASH_DIR
export config
check_valkey || exit 1
[[ $(valkey-cli -p "$REDIS_PORT" -n 4 GET prepared) == "$config" ]] || exit 2
export out=$(cat "$RUN_DIR/current-daq")
command -v tmux >/dev/null
mode=replay
if [[ $config == live_* ]];then
  mode=live
  if [[ $config == @(live_stfb_tfb_mxtfb_eicrecon|live_stfb_tfb_rcnp) ]]; then
    touch "$out/six-planes"
  else
    touch "$out/five-planes"
  fi
fi
if [[ $config == *_rcnp ]]; then
  [[ -f "$out/rcnp-web" ]] || { echo "Restart with updated init.sh"; exit 2; }
  python3 -B - "$out" "$mode" <<'CHECK'
import sys
from pathlib import Path
from rcnp_gate import configured,ready
n=configured()
if n<1 or not ready(Path(sys.argv[1]),sys.argv[2],n):sys.exit(f"Check RCNP READY Run {n} before starting devices")
CHECK
fi
echo "$config" > "$out/config"
if [[ "$config" == *artemis ]]; then
  art=$(cat run/current-art)
  [[ $(cat "$art/mode") == "$mode" && ! -e "$art/mosaix.dat" && ! -e "$art/started" ]] || { echo "Restart ARTEMIS in $mode mode"; exit 2; }
  echo "$art" > "$out/art-dir"
  [[ -n "$(ss -Hltn 'sport = :19120')" && -n "$(ss -Hltn 'sport = :5957')" ]] || exit 2
fi
if [[ "$config" == *eicrecon || "$config" == *artemis ]]; then
  r=$(cat "$RUN_DIR/current-eic")
  [[ $(cat "$r/mode") == "$mode" ]] || { echo "Restart EICrecon in $mode mode"; exit 2; }
  reference="$KOBAYASH_DIR/alignment/run60_mm.txt"
  option=--live04
  if [[ $config == live_stfb_tfb_artemis ]]; then option=--live05; fi
  if [[ $mode == replay ]]; then option=""; fi
  if [[ $config == mosaix_stfb_tfb_artemis ]]; then
    reference="$KOBAYASH_DIR/src/artemis/offsets_mm.txt"
    option=--replay05
  fi
  cmp -s "$r/offsets_mm.txt" "$reference" || { echo "Alignment mismatch. Start monitor with ./eic.sh $option"; exit 2; }
  if [[ $config == live_stfb_tfb_artemis ]]; then
    [[ -f "$art/five-planes" ]] || { echo "Start the five-plane ARTEMIS monitor before live 05"; exit 2; }
    cmp -s "$art/src/offsets_mm.txt" "$reference" || { echo "Alignment mismatch. Check ./art-online.sh --live"; exit 2; }
  fi
  if [[ -f "$r/tracking" && -f "$r/supervised" && -f "$out/cycle-web" ]]; then
    if [[ "$config" == *artemis ]]; then
      [[ -f "$art/supervised" ]] || exit 2
      cp "$r/run-number" "$art/run-number"
    fi
    touch "$out/live-cycle"
  else
    echo "Restart the monitors and init.sh for the updated configuration"; exit 2
  fi
  if [[ $config == mosaix_stfb_tfb_mxtfb_eicrecon ]];then
    [[ $(cat "$out/replay-input") == "$KOBAYASH_DIR/data/00/run000085.mxcr" ]] || exit 2
    cp "$out/replay-input" "$r/replay-input"
  fi
  echo "$r" > "$out/eic-dir"
  if [[ "$config" == *artemis ]]; then echo "$art" > "$r/art-dir"; fi
  [[ -f "$r/receiver/ready.json" && ! -f "$r/receiver/eos.json" ]] || exit 2
  [[ -n "$(ss -Hltn 'sport = :5570')" ]] || exit 2
fi
echo "DAQ output: $out"
mkdir "$out/started" || { echo "Use a fresh init.sh for each trial"; exit 1; }
if [[ "$config" == *artemis ]]; then mkdir "$art/started"; fi
"$dir/start.sh"
if [[ -n ${DAQ_LAUNCH_ID:-} ]];then
  echo "$DAQ_LAUNCH_ID" > "$out/launcher"
fi
if [[ -z ${DISPLAY:-} && ${DAQ_XTERM:-1} == 1 ]]; then
  echo 'DISPLAY is unset. DAQ runs in tmux. To open xterms on the DAQ desktop, run there:' >&2
  echo 'cd /home/spadi/kobayash && ./show-xterms.sh' >&2
fi
