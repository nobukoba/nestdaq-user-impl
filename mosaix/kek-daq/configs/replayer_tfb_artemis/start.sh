#!/usr/bin/env bash
set -euo pipefail
input="${KOBAYASH_INPUT_FILE:?set KOBAYASH_INPUT_FILE to the recorded file}"
"$KOBAYASH_DIR/launch.sh" MosaixSTFBReplayer --service-name MosaixSTFBReplayer --mxcr-file "$input" --fem-id "${KOBAYASH_FEM_ID:?set plane number 0..5}"
"$KOBAYASH_DIR/launch.sh" TimeFrameBuilder --service-name TimeFrameBuilder --enable-check-hbf false --in-chan-name in --out-chan-name out
"$KOBAYASH_DIR/launch.sh" FileSink --service-name FileSink --in-chan-name in --multipart true --path "$KOBAYASH_DIR/run/data/$config.dat"
# The ARTEMIS FairMQ bridge executable and its launch arguments must be set from the DAQ-side guide.
