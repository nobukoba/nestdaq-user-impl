#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/env.sh"
check_valkey || { echo "Dedicated Valkey PID mismatch"; exit 1; }
out=$(cat "$RUN_DIR/current-daq")
if tmux -S "$out/daq.sock" list-sessions >/dev/null 2>/dev/null; then
  echo "Use End in daq-webctl and wait for the devices to exit." >&2
  exit 1
fi
pid=$(cat "$RUN_DIR/pids/daq-webctl.pid")
if [[ "$pid" =~ ^[0-9]+$ ]] && grep -zFxq -- "$DAQ_WEB_URL" "/proc/$pid/cmdline" && [[ $(cat "/proc/$pid/comm") == daq-webctl ]]; then
  kill "$pid"
  for i in {1..100}; do
    ! kill -0 "$pid" 2>/dev/null && break
    sleep .1
  done
  ! kill -0 "$pid" 2>/dev/null || { echo "Web controller still running"; exit 1; }
fi
check_valkey && kill "$(cat "$RUN_DIR/pids/valkey.pid")"
