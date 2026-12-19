#!/bin/bash
set -eu
cd /home/spadi/kobayash
input=${1:-run/raw9500}
if [[ $input == data/00/run000085.mxcr ]]; then
  exec python3 -B ./replay85.py
fi
case "$input" in run/raw9500|run/replay04-run000060|run/replay04-run000060-13000) ;; *) exit 2;; esac
pids=()
for i in {0..5}; do
  nc --send-only 127.0.0.1 "$((19880+i))" < "$input/plane$i.mxcr" &
  pids+=("$!")
done
for p in "${pids[@]}"; do wait "$p"; done
