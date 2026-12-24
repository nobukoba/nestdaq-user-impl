#!/bin/bash
# Open an isolated SPADI shell with only the Mac settings file mounted.
set -euo pipefail
cd "$(dirname "$0")"
source ./images.sh
bash prepare-spadi.sh
echo 'SPADI: emacs -nw settings.sh'
echo 'After saving and closing Emacs, type exit to return to the Mac.'
exec docker run --rm -it --network none --platform linux/amd64 \
  -v "$PWD/settings.sh:/config/settings.sh" -w /config \
  -e 'PS1=SPADI /config $ ' --entrypoint bash "$spadi" -ec '
    # Keep Emacs from renaming the single-file bind mount on save.
    echo "(setq make-backup-files nil auto-save-default nil create-lockfiles nil file-precious-flag nil)" > "$HOME/.emacs"
    exec bash --noprofile --norc -i
  '
