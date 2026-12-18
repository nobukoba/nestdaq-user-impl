#!/usr/bin/env bash
# Reuse pinned images. The fallback only requests public images and does not edit Docker settings.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for image in "$@"; do
  if docker image inspect "$image" >/dev/null 2>&1; then continue; fi
  if ! docker pull --platform linux/amd64 "$image"; then
    case "$image" in
      ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:*|eicweb/eic_xl@sha256:*) ;;
      *) exit 1;;
    esac
    host=$(docker context inspect --format '{{.Endpoints.docker.Host}}')
    [[ "$host" == unix://* ]] || exit 1
    cli=$(command -v docker)
    echo "Retrying the public image with an anonymous pull."
    PATH=/usr/bin:/bin "$cli" --config "$tmp" --host "$host" pull --platform linux/amd64 "$image"
  fi
done
