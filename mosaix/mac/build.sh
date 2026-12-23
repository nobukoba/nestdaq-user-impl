#!/usr/bin/env bash
# Build in the same SPADI image used by start-web.sh.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
source ./images.sh
docker run --rm --platform linux/amd64 -v "$PWD/../kek-daq/src/mxtf/mosaix:/src:ro" -v "$PWD/build:/build" "$eic" bash -lc '
  set -e
  mkdir -p /build/flatbuffers
  cp -RLp /opt/local/include/flatbuffers/. /build/flatbuffers/
  flatc --cpp --scoped-enums -o /tmp /src/MosaixTimeframe.fbs
  file=MosaixTimeframe_generated.h
  cmp -s /tmp/$file /build/$file || cp /tmp/$file /build/'
docker run --rm --platform linux/amd64 --entrypoint bash -v "$(cd ../.. && pwd):/repo:ro" \
  -v "$PWD/build:/build" "$spadi" -lc '
    set -e
    mkdir -p /build/src/mosaix
    cp -p /repo/*Header.h /build/src/
    cp -p /repo/mosaix/kek-daq/src/mxtf/mosaix/* /build/src/mosaix/
    cmake -S /build/src/mosaix -B /build -DCMAKE_PREFIX_PATH=/opt/spadi -DFLATBUFFERS_INCLUDE=/build -DMXTF_GENERATED=/build
    cmake --build /build -j2'
