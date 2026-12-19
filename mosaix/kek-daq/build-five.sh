#!/bin/bash
set -e
cd "$(dirname "$0")"
base=/home/spadi/kobayash
source /opt/spadi/spadi-setup.sh
set -e
cmake -S src/mxtf5 -B build/mxtf5 -DCMAKE_PREFIX_PATH=/opt/spadi -DFLATBUFFERS_INCLUDE="$base/src/flatbuffers/include" -DFLATC="$base/build/flat/flatc"
cmake --build build/mxtf5 --target MXTFB -j2
install -D -m755 build/mxtf5/MXTFB opt/bin/MXTFB5
cd src/artemis5
g++ -I/opt/spadi/src/artemis/sources/loop/streaming-v1 -I/opt/spadi/src/artemis/sources/loop/streaming -shared -fPIC $(root-config --cflags) Store.cxx -o ../../opt/libMosaixStore5.so -L/opt/spadi/lib -lartstreaming-v1 -lRHTTP -lGraf3d
