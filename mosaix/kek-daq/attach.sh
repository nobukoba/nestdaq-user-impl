#!/bin/bash
set -eu
cd /home/spadi/kobayash
socket="$(cat run/current-daq)/daq.sock"
if [[ $# == 0 ]]; then exec tmux -S "$socket" list-sessions; fi
exec tmux -S "$socket" attach-session -t "=$1"
