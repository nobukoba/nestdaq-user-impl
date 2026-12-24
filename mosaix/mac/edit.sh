#!/bin/bash
# Edit the Mac file with terminal Emacs from the SPADI image.
set -euo pipefail
cd "$(dirname "$0")"
source ./images.sh
bash prepare-spadi.sh
exec docker run --rm -it --network none --platform linux/amd64 \
  -v "$PWD/settings.sh:/config/settings.sh" -w /config --entrypoint emacs \
  "$spadi" -Q -nw --eval '(setq make-backup-files nil auto-save-default nil create-lockfiles nil file-precious-flag nil)' settings.sh
