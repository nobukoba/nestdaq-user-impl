# linux/amd64. Keep JSROOT, JANA, EICrecon and the FlatBuffers generator together.
eic=eicweb/eic_xl@sha256:67c914295a92396040c3051360d70786df9c1ee8458264ad0b83cd1a8ccf3d05
# Official release from https://github.com/spadi-alliance/spadi-container
spadi_sha=0602b3822bccf3523f057bfb294c33acc29f968a31a61f935c08f28dd6bde03f
spadi_url=https://github.com/spadi-alliance/spadi-container/releases/download/build-20260930-1233utc-36715523239/spadi-devel-daq-20260930-1233utc.sif
spadi_base="mosaix-local/spadi-devel-daq:${spadi_sha:0:12}"
daq_build="$PWD/build/daq-${spadi_sha:0:12}"
spadi="mosaix-local/spadi-replay:${spadi_sha:0:12}-$(git hash-object spadi.Dockerfile)"
