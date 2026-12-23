#!/bin/bash
# ここを変更。RAW_DIR は 00〜05 の親フォルダー。
RUN=${RUN:-60}
RAW_DIR=${RAW_DIR:-"$HOME/mosaix/data"}
EIC=${EIC:-kumaoka}  # kumaoka または kek
export RUN RAW_DIR EIC
exec bash "$(dirname "$0")/replay.sh"
