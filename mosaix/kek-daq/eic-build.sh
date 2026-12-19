#!/bin/bash
set -eu
cd /home/spadi/kobayash
apptainer exec --cleanenv --bind "$PWD/src/eic:/work" --pwd /work opt/eic.sif /opt/local/sbin/entrypoint.sh bash -lc '
set -e
cd /work
cmake -S localDetEICrecon/experimental/telescope -B build/daq-monitor -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON -DTELESCOPE_BUILD_MOSAIX_MONITORING=ON -DTELESCOPE_BUILD_MOSAIX_SPLITTING=ON -DTELESCOPE_BUILD_STREAMING_SERIALIZATION=ON -DTELESCOPE_BUILD_ZMQ_TRANSPORT=ON -DTELESCOPE_BUILD_ZMQ_EVENT_SOURCE=ON
cmake --build build/daq-monitor -j3 --target TelescopeStreaming MosaixParentAudit MosaixSplitting MosaixMonitoring MosaixTracking
mkdir -p external/jsroot-7.10.1
cp "$(root-config --prefix)/share/root/js/build/jsroot.js" external/jsroot-7.10.1/
'
