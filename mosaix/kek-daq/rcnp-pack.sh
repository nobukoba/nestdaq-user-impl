#!/bin/bash
set -euo pipefail
cd /home/spadi/kobayash
# Stream the receiver runtime to stdout only on explicit operator request.
[[ ! -t 1 ]] || { echo 'Redirect the receiver archive to a file' >&2; exit 2; }
exec tar -chf - --exclude='__pycache__' --transform='s,^rcnp/,,' \
 rcnp/eicrecon-rcnp.sh rcnp/endpoint.py opt/eic.sif kek_geometry.py alignment/run60_mm.txt src/artemis/offsets_mm.txt \
 src/eic/build/daq-monitor/{TelescopeStreaming,MosaixParentAudit,MosaixSplitting,MosaixTracking,MosaixMonitoring}.so src/eic/build/daq-monitor/libTestbenchBarrelMetadata.{so,components} \
 src/eic/geometry src/eic/visualization/mosaix src/eic/external/jsroot-7.10.1/jsroot.js \
 src/{kek-correlation5,kek-correlation}/{render.py,check_tiles.py,index.html}
