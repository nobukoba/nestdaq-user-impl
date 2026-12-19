#!/bin/bash
set -euo pipefail
base=/home/spadi/kobayash
root=/home/spadi/eic/EICTelescopeOnlineAlignment
out=${1:?Specify a fresh output directory}
mkdir -p "$out"
out=$(realpath "$out")
nice -n 16 apptainer exec --cleanenv --bind "$root:/work:ro,$out:/stage" --pwd /stage "$base/opt/eic.sif" /opt/local/sbin/entrypoint.sh bash -ec '
cd /stage
obj=CMakeFiles/MosaixMille.dir
mkdir -p "$obj/alignment"
cp /work/build/step1/$obj/alignment/MilleRecordOutput.cc.o "$obj/alignment/"
cp /work/build/step1/$obj/{flags.make,link.txt} .
cp /work/localDetEICrecon/experimental/telescope/alignment/MosaixMille.cc .
grep -Fq "const auto& first = states.at(activeLayers.front());" MosaixMille.cc
sed -i "s/const auto\& first = states.at(activeLayers.front());/auto upstream = states.begin();\\n    for (auto it = states.begin(); it != states.end(); ++it) {\\n      if (it->second.referenceSurface().center(gctx).x() < upstream->second.referenceSurface().center(gctx).x()) upstream = it;\\n    }\\n    const auto\& first = upstream->second;/" MosaixMille.cc
cat > Makefile <<EOF
include flags.make
all:
	/usr/bin/clang++ -I/work/localDetEICrecon/experimental/telescope/alignment \$(CXX_DEFINES) \$(CXX_INCLUDES) \$(CXX_FLAGS) -O1 -c MosaixMille.cc -o $obj/alignment/MosaixMille.cc.o
	bash link.txt
EOF
for path in libNativeMilleModel.a streaming_mille streaming_zeromq;do ln -sfn /work/build/step1/$path "$path";done
make -s
'
