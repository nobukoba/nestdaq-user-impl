#!/bin/bash
set -e
cd "$(dirname "$0")"
base=/home/spadi/kobayash
apptainer exec --cleanenv --bind "$base/src/eic:/work:ro,$PWD:/addon" --pwd /addon "$base/opt/eic.sif" /opt/local/sbin/entrypoint.sh bash -lc '
set -e
cd /addon
dir=/work/build/daq-monitor/CMakeFiles/MosaixParentAudit.dir
flags=$(sed -n "s/^CXX_[A-Z]* = //p" "$dir/flags.make")
clang++ $flags -O1 -c Live04Reco.cc -o Live04Reco.o
libs=$(sed "s/^.*MosaixParentAudit.cc.o  *//" "$dir/link.txt")
cd /work/build/daq-monitor
clang++ -shared -o /addon/Live04Reco.so.new /addon/Live04Reco.o $libs
cd /addon
mv Live04Reco.so.new Live04Reco.so
'
