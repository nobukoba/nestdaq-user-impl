#!/bin/bash
set -euo pipefail
base=/home/spadi/kobayash
root=/home/spadi/eic/EICTelescopeOnlineAlignment
out=${1:?Specify a fresh output directory}
mkdir -p "$out"
out=$(realpath "$out")
nice -n 16 apptainer exec --cleanenv --bind "$root:/work:ro,$out:/stage" --pwd /stage "$base/opt/eic.sif" /opt/local/sbin/entrypoint.sh bash -ec '
cd /stage
obj=CMakeFiles/MosaixSplitting.dir
mkdir -p "$obj/splitting"
cp /work/build/step1/$obj/splitting/{TimeframeSplitter,MosaixHitReconstruction}.cc.o "$obj/splitting/"
cp /work/build/step1/$obj/{flags.make,link.txt} .
cp /work/localDetEICrecon/experimental/telescope/splitting/{splitting.cc,MosaixSeed_factory.h} .
grep -Fq "const auto first = hits.begin()->second.getPosition();" MosaixSeed_factory.h
sed -i "s/const auto first = hits.begin()->second.getPosition();/auto first = hits.begin()->second.getPosition();\\n    for (const auto\& item : hits) {\\n      const auto point = item.second.getPosition();\\n      if (point.x < first.x) first = point;\\n    }/" MosaixSeed_factory.h
cat > Makefile <<EOF
include flags.make
all:
	/usr/bin/clang++ \$(CXX_DEFINES) \$(CXX_INCLUDES) \$(CXX_FLAGS) -O1 -c splitting.cc -o $obj/splitting/splitting.cc.o
	bash link.txt
EOF
mkdir -p splitting
cp /work/build/step1/splitting/libMosaixTrackCandidateFinder.a splitting/
make -s
'
