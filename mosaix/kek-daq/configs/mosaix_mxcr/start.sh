#!/bin/bash
set -eu
cd /home/spadi/kobayash
socket="$out/daq.sock"
tmux -S "$socket" -f /dev/null new-session -d -s MxcrSink -n MxcrSink-0 ./start_device.sh MxcrSink_0 MxcrSink 0
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t MxcrSink: -n MxcrSink-1 ./start_device.sh MxcrSink_1 MxcrSink 1
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t MxcrSink: -n MxcrSink-2 ./start_device.sh MxcrSink_2 MxcrSink 2
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t MxcrSink: -n MxcrSink-3 ./start_device.sh MxcrSink_3 MxcrSink 3
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t MxcrSink: -n MxcrSink-4 ./start_device.sh MxcrSink_4 MxcrSink 4
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t MxcrSink: -n MxcrSink-5 ./start_device.sh MxcrSink_5 MxcrSink 5
sleep 0.15
tmux -S "$socket" list-windows -t MxcrSink
if [[ -n "${DISPLAY:-}" && "${DAQ_XTERM:-1}" == 1 ]]; then
  xterm -fn fixed -geometry 98x24 -T "NestDAQ | MxcrSink" -e tmux -S "$socket" attach-session -t MxcrSink >"$out/MxcrSink.xterm.log" 2>&1 &
fi
tmux -S "$socket" -f /dev/null new-session -d -s Sampler -n Sampler-0 ./start_device.sh MosaixBridgeSampler_0 Sampler 0
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t Sampler: -n Sampler-1 ./start_device.sh MosaixBridgeSampler_1 Sampler 1
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t Sampler: -n Sampler-2 ./start_device.sh MosaixBridgeSampler_2 Sampler 2
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t Sampler: -n Sampler-3 ./start_device.sh MosaixBridgeSampler_3 Sampler 3
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t Sampler: -n Sampler-4 ./start_device.sh MosaixBridgeSampler_4 Sampler 4
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t Sampler: -n Sampler-5 ./start_device.sh MosaixBridgeSampler_5 Sampler 5
sleep 0.15
tmux -S "$socket" list-windows -t Sampler
if [[ -n "${DISPLAY:-}" && "${DAQ_XTERM:-1}" == 1 ]]; then
  xterm -fn fixed -geometry 98x24 -T "NestDAQ | Sampler" -e tmux -S "$socket" attach-session -t Sampler >"$out/Sampler.xterm.log" 2>&1 &
fi
