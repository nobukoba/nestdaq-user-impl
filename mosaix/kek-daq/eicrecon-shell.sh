#!/usr/bin/env bash
set -euo pipefail
image="${EICRECON_APPTAINER_IMAGE:?Set EICRECON_APPTAINER_IMAGE to the official eic-shell Apptainer image}"
[[ -r "$image" ]] || { echo "Apptainer image not readable: $image" >&2; exit 2; }
exec apptainer exec --cleanenv --bind /home/spadi:/home/spadi "$image" "$@"
