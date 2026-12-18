#!/usr/bin/env bash
# Build in the same SPADI image used by start-web.sh.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
eic=${EIC_IMAGE:-eicweb/eic_xl@sha256:adfad8d3ad800b2ee3f14a6f62f3294d136ef110e04ab5644cc70ec301386527}
spadi=${SPADI_IMAGE:-ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c}
docker run --rm --platform linux/amd64 -v "$PWD:/src:ro" -v "$PWD/build:/build" "$eic" bash -lc '
  set -e
  mkdir -p /build/flatbuffers
  cp -RL /opt/local/include/flatbuffers/. /build/flatbuffers/
  flatc --cpp --scoped-enums -o /build /src/MosaixTimeframe.fbs'
docker run --rm --platform linux/amd64 --entrypoint bash -v "$(cd .. && pwd):/repo:ro" \
  -v "$PWD/build:/build" "$spadi" -lc '
    set -e
    cmake -S /repo/mosaix -B /build -DCMAKE_PREFIX_PATH=/opt/spadi -DFLATBUFFERS_INCLUDE=/build -DMXTF_GENERATED=/build
    cmake --build /build -j2'
