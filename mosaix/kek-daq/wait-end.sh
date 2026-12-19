#!/bin/bash
set -eu
cd /home/spadi/kobayash
# Ignore other sessions, including those that only inspect DAQ status.
while kill -0 "$1" 2>/dev/null;do
  d=$(cat run/current-daq 2>/dev/null || true)
  if [[ -f "$d/launcher" && $(cat "$d/launcher") == "$2" ]];then break;fi
  sleep 1
done
[[ -n ${d:-} && -f "$d/launcher" && $(cat "$d/launcher") == "$2" ]] || exit 0
# End closes the last tmux session. Stop alone leaves the sessions alive.
while [[ $(cat run/current-daq) == "$d" ]];do
  if ! awk -v path="$d/daq.sock" '$8==path && $4=="00010000" {seen=1} END {exit !seen}' /proc/net/unix; then
    if grep -qs 'IDLE ---> EXITING' "$d"/*.log;then
      echo "$(date -Is) End $d"
      ./shutdown-daq.sh "$d"
    fi
    exit
  fi
  sleep 2
done
