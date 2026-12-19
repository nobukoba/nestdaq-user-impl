#!/bin/bash
set -eu
cd /home/spadi/kobayash
socket="$out/daq.sock"
for service in TLUFileSink TLUSampler; do
  key=MxcrSink_TLU
  if [[ $service == TLUSampler ]]; then key=MosaixBridgeSampler_TLU; fi
  tmux -S "$socket" -f /dev/null new-session -d -s "$service" -n "$service-0" ./start_device.sh "$key" "$service" 0
  sleep 0.15
  tmux -S "$socket" list-windows -t "$service"
  if [[ -n ${DISPLAY:-} && ${DAQ_XTERM:-1} == 1 ]]; then
    xterm -fn fixed -geometry 98x24 -T "NestDAQ | $service" -e tmux -S "$socket" attach-session -t "$service" >"$out/$service.xterm.log" 2>&1 &
  fi
done
exec "$KOBAYASH_DIR/configs/live_stfb_tfb_file/start.sh"
