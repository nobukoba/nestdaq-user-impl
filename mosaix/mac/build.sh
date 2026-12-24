#!/usr/bin/env bash
# Build in the same SPADI image used by container.sh.
set -euo pipefail
cd "$(dirname "$0")"
source ./images.sh
bash prepare-spadi.sh
mkdir -p "$daq_build"
docker run --rm --platform linux/amd64 -v "$PWD/../kek-daq/src/mxtf/mosaix:/src:ro" -v "$daq_build:/build" "$eic" bash -lc '
  set -e
  mkdir -p /build/flatbuffers
  cp -RLp /opt/local/include/flatbuffers/. /build/flatbuffers/
  # The Alliance DAQ image omits the header-only JSON library.
  mkdir -p /build/nlohmann
  cp -RLp /opt/software/*/nlohmann-json-*/include/nlohmann/. /build/nlohmann/
  flatc --cpp --scoped-enums -o /tmp /src/MosaixTimeframe.fbs
  file=MosaixTimeframe_generated.h
  cmp -s /tmp/$file /build/$file || cp /tmp/$file /build/'
docker run --rm --platform linux/amd64 --entrypoint bash -v "$(cd ../.. && pwd):/repo:ro" \
  -v "$daq_build:/build" "$spadi" -lc '
    set -e
    mkdir -p /build/src/mosaix
    cp -p /repo/*Header.h /build/src/
    cp -p /repo/mosaix/kek-daq/src/mxtf/mosaix/* /build/src/mosaix/
    cmake -S /build/src/mosaix -B /build -DCMAKE_PREFIX_PATH=/opt/spadi -DJSON_INCLUDE=/build -DFLATBUFFERS_INCLUDE=/build -DMXTF_GENERATED=/build
    cmake --build /build -j2
    src=/repo/mosaix/mac/full.cpp
    if [[ ! -x /build/full || $src -nt /build/full ]]; then
      g++ -std=c++17 -O2 "$src" -o /build/full
    fi'
