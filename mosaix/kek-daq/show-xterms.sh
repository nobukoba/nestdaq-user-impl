#!/bin/bash
set -eu
cd /home/spadi/kobayash
: "${DISPLAY:?Open a terminal on the DAQ desktop and run ./show-xterms.sh}"
if [[ -z ${APPTAINER_CONTAINER:-} ]];then
  export KOBAYASH_DAQ_OWNER="$PWD/run"
  exec systemd-run --user --collect --setenv=DISPLAY --setenv=XAUTHORITY --setenv=KOBAYASH_DAQ_OWNER "$PWD/container.sh" ./show-xterms.sh
fi
out=$(cat run/current-daq)
socket="$out/daq.sock"
unset SESSION_MANAGER
sessions=$(tmux -S "$socket" list-sessions -F '#{session_name}')
i=0
for s in $sessions;do
  [[ $s =~ ^[[:alnum:]_-]+$ ]] || continue
  log="$out/$s.xterm.log"
  if [[ -s $log.pid ]] && kill -0 "$(cat "$log.pid")" 2>/dev/null; then continue;fi
  nohup xterm -fn fixed -geometry "98x24+$((20+i%2*650))+$((45+i/2*65))" -T "NestDAQ | $s" -e tmux -S "$socket" attach-session -t "=$s" </dev/null >>"$log" 2>&1 &
  echo $! >"$log.pid"
  i=$((i+1))
done
sleep 1
tmux -S "$socket" list-sessions
wait
