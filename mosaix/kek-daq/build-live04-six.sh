#!/bin/bash
set -eu
cd "$(dirname "$0")"
base=/home/spadi/kobayash
cmake -S src/live04-six -B build/live04-six -DCMAKE_PREFIX_PATH=/opt/spadi -DFLATBUFFERS_INCLUDE="$base/src/flatbuffers/include" -DFLATC="$base/build/flat/flatc" -DCMAKE_CXX_FLAGS=-O2
cmake --build build/live04-six -j2
for name in MXTFB MosaixSTFB; do install -Dm755 "build/live04-six/$name" "opt/bin/${name}04"; done
