#!/bin/bash
source "$(dirname "$0")/common.sh"
check_port 8081
check_port 18083
echo "PORTS OK"
df -h "$root"
if [[ $INPUT == drive ]]; then
  drive_input
elif [[ $INPUT != sample ]]; then
  check_files
fi
echo "Run $RUN  INPUT=$INPUT  EICrecon=$EIC  $count layers (${layers[*]})  CHECK OK"
