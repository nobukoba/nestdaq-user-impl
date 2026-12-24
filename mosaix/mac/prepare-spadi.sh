#!/bin/bash
# Convert the published SPADI root filesystem once, without installing Apptainer.
set -euo pipefail
cd "$(dirname "$0")"
source ./images.sh
if docker image inspect "$spadi" >/dev/null 2>&1; then
  [[ $(docker image inspect "$spadi" --format '{{index .Config.Labels "org.spadi.sif.sha256"}}') == "$spadi_sha" ]] ||
    { echo "Unexpected local image: $spadi" >&2; exit 1; }
  exit 0
fi
mkdir -p build
sif="$PWD/build/spadi-devel-daq-${spadi_sha:0:12}.sif"
if [[ ! -f "$sif" ]]; then
  echo "Downloading SPADI Alliance spadi-devel-daq"
  tmp=$(mktemp "$sif.XXXXXXXX")
  trap 'rm -f "$tmp"' EXIT
  curl -fL --retry 3 -o "$tmp" "$spadi_url"
  echo "$spadi_sha  $tmp" | shasum -a 256 -c -
  mv "$tmp" "$sif"
else
  echo "$spadi_sha  $sif" | shasum -a 256 -c -
fi
# The verified release has its SquashFS partition at byte 40960.
helper=alpine@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f
echo "Importing SPADI Alliance into Docker (linux/amd64)"
id=$(docker run --rm -v "$sif:/image.sif:ro" "$helper" sh -ec '
  apk add --no-cache squashfs-tools tar >&2
  unsquashfs -no-progress -no-xattrs -offset 40960 -d /rootfs /image.sif >&2
  tar -C /rootfs -cf - .
' | docker import --platform linux/amd64 \
  --change "LABEL org.spadi.sif.sha256=$spadi_sha" \
  --change "LABEL org.opencontainers.image.source=https://github.com/spadi-alliance/spadi-container" \
  --change "ENV PATH=/opt/spadi/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
  --change "ENV LD_LIBRARY_PATH=/opt/spadi/lib:/opt/spadi/lib64" \
  --change "ENV SPADI_ROOT=/opt/spadi" --change "ENV SPADI_IMAGE_KIND=devel" \
  --change "ENV CMAKE_PREFIX_PATH=/opt/spadi" --change 'CMD ["/bin/bash"]' -)
docker run --rm --platform linux/amd64 --network none "$id" bash -ec '
  for cmd in cmake valkey-server daq-webctl TimeFrameBuilder; do command -v "$cmd"; done
  test -f /opt/spadi/lib/redistimeseries.so'
docker tag "$id" "$spadi"
echo "SPADI READY  $spadi"
