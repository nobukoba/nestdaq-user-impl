#!/bin/bash
set -e
cd "$(dirname "$0")"
source /opt/spadi/spadi-setup.sh
set -e
mkdir -p opt/bin
g++ -O2 -std=c++17 -I/opt/spadi/include -I/opt/spadi/include/fairlogger/bundled src/MosaixBridgeSampler04.cxx -L/opt/spadi/lib -Wl,-rpath,/opt/spadi/lib -lFairMQ -lFairMQStateMachine -lFairLogger -lboost_program_options -lpthread -o opt/bin/MosaixBridgeSampler04.new
mv opt/bin/MosaixBridgeSampler04.new opt/bin/MosaixBridgeSampler04
