#!/bin/bash
set -eu
cd /home/spadi/kobayash
file=$1/data.dat
for i in {1..3600}; do
  if [[ -s "$file" ]] && tail -c 304 "$file" | head -c 7 | grep -q '^FILETRL'; then
    exec artemis -b -q -l "MosaixCheck.C(\"$file\")"
  fi
  sleep 1
done
exit 1
