#!/bin/bash
set -euo pipefail
cd /home/spadi/kobayash
echo "Host: $(hostname)   Display: ${DISPLAY:-none}"
df -h .
ports=$(ss -Hltn | awk '$4 ~ /:(16381|18083|18086|18084|5570|5957|19120|1910[0-9]|1911[0-3]|1888[0-4]|1988[0-5])$/ {print $4}')
if [[ $ports ]];then printf 'BUSY\n%s\n' "$ports"; exit 1;fi
echo 'PORTS OK'
