#!/bin/bash
set -e
cd "$(dirname "$0")"
source /opt/spadi/spadi-setup.sh
set -e
mkdir -p opt/bin
for name in MosaixBridgeSampler04 MxcrSink04; do
  g++ -O2 -std=c++17 -I/opt/spadi/include -I/opt/spadi/include/fairlogger/bundled src/${name}.cxx -L/opt/spadi/lib -Wl,-rpath,/opt/spadi/lib -lFairMQ -lFairMQStateMachine -lFairLogger -lboost_program_options -lpthread -o opt/bin/${name}.new
  mv opt/bin/${name}.new opt/bin/${name}
done
