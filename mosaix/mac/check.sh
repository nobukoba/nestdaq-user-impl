#!/bin/bash
source "$(dirname "$0")/common.sh"
check_port 8081
check_port 18083
echo "PORTS OK"
df -h "$root"
if [[ $INPUT != sample ]]; then
  for i in {0..5}; do
    file=$(printf '%s/0%d/run%06d.mxcr' "$RAW_DIR" "$i" "$RUN")
    if [[ $INPUT == planes ]]; then file="$RAW_DIR/plane$i.mxcr"; fi
    [[ -r $file && -s $file ]] || { echo "Missing or empty: $file"; exit 1; }
    echo "$file"
  done
fi
echo "Run $RUN  INPUT=$INPUT  EICrecon=$EIC  CHECK OK"
