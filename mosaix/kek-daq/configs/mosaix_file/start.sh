#!/bin/bash
set -eu
cd /home/spadi/kobayash
socket="$out/daq.sock"
tmux -S "$socket" -f /dev/null new-session -d -s FileSink -n FileSink-0 ./start_device.sh FileSink_0 FileSink 0
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t FileSink: -n FileSink-1 ./start_device.sh FileSink_1 FileSink 1
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t FileSink: -n FileSink-2 ./start_device.sh FileSink_2 FileSink 2
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t FileSink: -n FileSink-3 ./start_device.sh FileSink_3 FileSink 3
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t FileSink: -n FileSink-4 ./start_device.sh FileSink_4 FileSink 4
sleep 0.15
tmux -S "$socket" -f /dev/null new-window -d -t FileSink: -n FileSink-5 ./start_device.sh FileSink_5 FileSink 5
sleep 0.15
tmux -S "$socket" list-windows -t FileSink
if [[ -n "${DISPLAY:-}" && "${DAQ_XTERM:-1}" == 1 ]]; then
  xterm -fn fixed -geometry 98x24 -T "NestDAQ | FileSink" -e tmux -S "$socket" attach-session -t FileSink >"$out/FileSink.xterm.log" 2>&1 &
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
