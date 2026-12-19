#!/bin/bash
set -euo pipefail
cd /home/spadi/kobayash
[[ ! -t 1 ]] || { echo 'Redirect stdout to a new tar file' >&2; exit 2; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
python3 -B rcnp/prepare.py "$tmp"
tar -cf - -C "$tmp" . -C "$PWD" opt/eic.sif
