#!/bin/bash
source "$(dirname "$0")/common.sh"
bash prepare-spadi.sh
check_port 8081
check_port 18083
echo "PORTS OK"
df -h "$root"
if [[ $INPUT == drive ]]; then
  docker run --rm --platform linux/amd64 "${app_mounts[@]}" --entrypoint python3 \
    "$spadi" -B /app/drive.py "$RUN" "${files[@]}"
elif [[ $INPUT != sample ]]; then
  check_files
fi
echo "Run $RUN  INPUT=$INPUT  EICrecon=$EIC  $count layers (${layers[*]})  CHECK OK"
