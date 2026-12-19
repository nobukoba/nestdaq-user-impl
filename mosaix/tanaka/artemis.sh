#!/usr/bin/env bash
set -eu
cd /src
g++ -I/opt/spadi/src/artemis/sources/loop/streaming-v1 -I/opt/spadi/src/artemis/sources/loop/streaming -shared -fPIC $(root-config --cflags) Store.cxx -o /tmp/libMosaixStore.so -L/opt/spadi/lib -lartstreaming-v1 -lRHTTP -lGraf3d
mkdir -p /tmp/web
cp web/monitor.html /tmp/web/
cp web/planes.html /tmp/web/
cp web/index.html /tmp/web/view.html
: > /tmp/hits.bin
OPENBLAS_NUM_THREADS=1 python3 -B tracks.py &
exec /opt/spadi/bin/artemis -l -b "$@"
