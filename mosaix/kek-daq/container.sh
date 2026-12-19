#!/bin/bash
set -eu
cd /home/spadi/kobayash
# One host-side watcher for the terminal that starts the devices.
if (( $# == 0 )) || [[ $1 == bash ]]; then
  export DAQ_LAUNCH_ID="$(cat /proc/sys/kernel/random/uuid)"
  ./wait-end.sh "$$" "$DAQ_LAUNCH_ID" </dev/null >>run/logs/end.log 2>&1 &
fi
exec apptainer exec "$PWD/opt/spadi-devel-full" bash -c 'source /opt/spadi/spadi-setup.sh; export LANG=C LC_ALL=C; cd /home/spadi/kobayash; if (($#)); then exec "$@"; else exec bash --norc -i; fi' bash "$@"
