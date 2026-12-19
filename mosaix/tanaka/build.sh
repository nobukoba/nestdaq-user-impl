#!/usr/bin/env bash
# Build in a new directory. Leave both upstream checkouts untouched.
set -euo pipefail
src=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$src/build"
build=$(mktemp -d "$src/build/tanaka.XXXXXX")
echo "Build: $build"
source "$src/tanaka/images.sh"
snapshot() {
  local repo=$1 rev=$2 dest=$3
  if ! git -C "$repo" cat-file -e "$rev^{commit}" 2>/dev/null; then
    git clone --no-checkout "$repo" "$dest.git"
    repo=$dest.git
    git -C "$repo" cat-file -e "$rev^{commit}" || git -C "$repo" fetch origin "$rev"
  fi
  mkdir "$dest"
  git -C "$repo" archive "$rev" | tar -x -C "$dest"
}
snapshot "${TANAKA_REPO:-https://github.com/kokircnp/MosaixSTFBuilder.git}" 9513af8661586d9d3cb7ecba7349fa76535da1f5 "$build/stfb"
snapshot "${EIC_REPO:-https://github.com/11kumaoka/EICTelescopeOnlineAlignment.git}" 2a58000f4da4ee95888d7214e62dd51a9fb62be0 "$build/eic"
(cd "$build/stfb" && patch -p1 < "$src/tanaka/stfb.patch")
mkdir "$build/bin"
wheel=pyzmq-26.4.0-cp39-cp39-manylinux_2_12_x86_64.manylinux2010_x86_64.whl
if [[ -f "$src/build/$wheel" ]]; then
  cp "$src/build/$wheel" "$build/bin/"
else
  python3 -m pip download --only-binary=:all: --platform manylinux2014_x86_64 --python-version 39 --abi cp39 --no-deps -d "$build/bin" pyzmq==26.4.0
fi
echo "9434540f333332224ecb02ee6278b6c6f11ea1266b48526e73c903119b2f420f  $build/bin/$wheel" | shasum -a 256 -c -
docker run --rm --platform linux/amd64 -e MOSAIX_RUN9500=1 -v "$build/eic:/work" -v "$src:/adapter:ro" -v "$build/bin:/build" "$eic" bash -lc '
 set -eu
 mkdir /build/flatbuffers
 cp -RL /opt/local/include/flatbuffers/. /build/flatbuffers/
 flatc --cpp --scoped-enums -o /build /adapter/MosaixTimeframe.fbs
 bash /adapter/build-compat.sh'
docker run --rm --platform linux/amd64 --entrypoint bash -v "$src/..:/repo:ro" -v "$build/stfb:/tanaka:ro" -v "$build/bin:/build" "$spadi" -lc '
 set -eu
 cmake -S /repo/mosaix -B /build -DCMAKE_PREFIX_PATH=/opt/spadi -DFLATBUFFERS_INCLUDE=/build -DMXTF_GENERATED=/build -DTANAKA_STFB_DIR=/tanaka
 cmake --build /build -j2 --target MosaixSTFBuilder MXTFB'
echo "$build" > "$src/build/tanaka-current"
