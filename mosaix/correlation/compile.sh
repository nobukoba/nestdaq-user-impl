set -eu
cd /work/build/tf
d=CMakeFiles/MosaixParentAudit.dir
eval "$(sed -nE 's/^(CXX_[A-Z]+) = (.*)$/\1="\2"/p' $d/flags.make)"
clang++ $CXX_DEFINES $CXX_INCLUDES $CXX_FLAGS -O1 -I/opt/local/include/EICrecon -I/opt/local/include -I/opt/local/include/eigen3 -c /code/Audit.cc -o $d/tools/MosaixParentAudit.cc.o
bash -c "$(cat $d/link.txt) -L/opt/local/lib -lalgorithms_tracking -lDDRec"
