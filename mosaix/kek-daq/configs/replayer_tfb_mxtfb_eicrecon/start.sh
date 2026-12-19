#!/usr/bin/env bash
set -euo pipefail
input="${KOBAYASH_INPUT_FILE:?set KOBAYASH_INPUT_FILE to the recorded file}"
"$KOBAYASH_DIR/launch.sh" MosaixSTFBReplayer --service-name MosaixSTFBReplayer --mxcr-file "$input" --fem-id "${KOBAYASH_FEM_ID:?set plane number 0..5}"
"$KOBAYASH_DIR/launch.sh" TimeFrameBuilder --service-name TimeFrameBuilder --enable-check-hbf false --in-chan-name in --out-chan-name out
"$KOBAYASH_DIR/launch.sh" MXTFB --service-name MXTFB --in in --out out
"$KOBAYASH_DIR/launch.sh" EICrecon --service-name EICrecon --in in --out out
