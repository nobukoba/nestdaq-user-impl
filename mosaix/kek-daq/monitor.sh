#!/bin/bash
if [[ ${KOBAYASH_DAQ_OWNER:-} != /home/spadi/kobayash/run ]]; then
  export KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run
  exec bash "$0" "$@"
fi
set -eu
cd /home/spadi/kobayash
r=${1:-$(cat run/current-eic)}
python3 -B ./monitor-http.py 18084 "$$" &
monitor_pid=$!
sleep 0.3
kill -0 "$monitor_pid" || { echo 'Failed to start external monitor' >&2; exit 1; }
echo "Web monitor http://daq-host:18084/"
exec python3 src/eic/visualization/mosaix/server.py --snapshots "$r/snapshots" --port 18084
