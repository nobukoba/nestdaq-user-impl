#!/bin/bash
set -eu
source ./images.sh
docker run --rm --platform linux/amd64 -v "$1:/work" -v "$PWD/eic-build.sh:/eic-build.sh:ro" -w /work "$eic" bash -lc 'cd /work && bash -e /eic-build.sh'
