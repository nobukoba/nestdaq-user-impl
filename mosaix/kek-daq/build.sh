#!/bin/bash
set -eu
cd /home/spadi/kobayash
source /opt/spadi/spadi-setup.sh
set -e
mkdir -p opt/bin opt/lib
targets=(MosaixSTFBReplayer MosaixBridgeSampler MosaixSTFB TimeFrameBuilder MxcrSink FileSink)
cmake -S src/nestdaq-user-impl -B build -DCMAKE_PREFIX_PATH=/opt/spadi -DCMAKE_INSTALL_PREFIX="$PWD/opt" -DCMAKE_CXX_STANDARD=17
cmake --build build --target "${targets[@]}" -j3
cmake -S src/flatbuffers -B build/flat -DFLATBUFFERS_BUILD_TESTS=OFF
cmake --build build/flat --target flatc -j3
cmake -S src/mxtf/mosaix -B build/mxtf -DCMAKE_PREFIX_PATH=/opt/spadi -DFLATBUFFERS_INCLUDE="$PWD/src/flatbuffers/include" -DFLATC="$PWD/build/flat/flatc"
cmake --build build/mxtf --target MXTFB -j3
for t in "${targets[@]}"; do install -m755 "build/$t" opt/bin/; done
install -m755 build/mxtf/MXTFB opt/bin/
cd src/artemis
g++ -I/opt/spadi/src/artemis/sources/loop/streaming-v1 -I/opt/spadi/src/artemis/sources/loop/streaming -shared -fPIC $(root-config --cflags) Store.cxx -o ../../opt/libMosaixStore.so -L/opt/spadi/lib -lartstreaming-v1 -lRHTTP -lGraf3d
