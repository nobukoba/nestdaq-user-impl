#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source ./images.sh
bash prepare-spadi.sh
docker run --rm --network none --platform linux/amd64 -v "$PWD:/app:ro" \
  -w /app --entrypoint python3 "$spadi" -B -m unittest discover
