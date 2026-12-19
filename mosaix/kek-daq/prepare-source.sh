#!/usr/bin/env bash
# Run from the Git checkout, with an empty output directory.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(git -C "$here" rev-parse --show-toplevel)
dest=${1:-/home/spadi/kobayash}
umask 077
mkdir "$dest"
dest=$(cd "$dest" && pwd)
git -C "$repo" archive HEAD:mosaix/kek-daq | tar -x -C "$dest"
mkdir -p "$dest"/{opt/bin,build,run/logs,run/pids,src/nestdaq-user-impl}
git -C "$repo" archive HEAD -- . ':(exclude)mosaix' | tar -x -C "$dest/src/nestdaq-user-impl"
cd "$dest"
fetch_source() {
    git init -q "$1"
    git -C "$1" fetch --depth=1 "$2" "$3"
    git -C "$1" checkout -q --detach FETCH_HEAD
    test "$(git -C "$1" rev-parse HEAD)" = "$3"
}
fetch_source src/eic https://github.com/11kumaoka/EICTelescopeOnlineAlignment.git 06963e0a4e5912f8c3ab14cdb1978749b07e8874
git -C src/eic apply "$dest/patches/eic.patch"
fetch_source src/flatbuffers https://github.com/google/flatbuffers.git 1c514626e83c20fffa8557e75641848e1e15cd5e
echo "Prepared $dest. Configure the site addresses and container images before building."
