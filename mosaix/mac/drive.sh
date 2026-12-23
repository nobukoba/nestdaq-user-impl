#!/bin/bash
# Google Drive for desktop のマウント先に合わせて変更。
RUN=${RUN:-60}
RAW_DIR=${RAW_DIR:-"$HOME/Google Drive/Shared drives/SPADI Alliance/WG7/RawDataExample/KEK_PF_AR_MAPS_202612/daid-mini-01_home_spadi_kobayash/data"}
export RUN RAW_DIR
exec bash "$(dirname "$0")/local.sh"
