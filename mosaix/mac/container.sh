#!/bin/bash
source "$(dirname "$0")/session.sh"
check_port 18083
echo "Output: $out"
full=0
args=()
if [[ $INPUT == sample ]]; then
  raw="$HOME/mosaix/raw9500"
  args+=(--sample)
elif [[ $INPUT == planes ]]; then
  raw=$RAW_DIR
  if [[ -z $START && -z $FRAMES ]]; then full=1; fi
  if [[ -n $FRAMES ]]; then args+=(--frames "$FRAMES"); fi
  if [[ -n $START ]]; then args+=(--start "$START"); fi
else
  raw=$RAW_DIR
  if [[ -z $START && -z $FRAMES ]]; then
    full=1
  else
    [[ -n $START && -n $FRAMES ]] || { echo "Set both START and FRAMES"; exit 2; }
    args+=(--run "$RUN" --start "$START" --frames "$FRAMES")
  fi
fi
export full
if [[ $full == 1 ]]; then
  if [[ $INPUT != drive ]]; then check_files; fi
  mkdir "$out/input"
  for i in "${layers[@]}"; do touch "$out/input/plane$i.mxcr"; done
  mkdir -p "$here/build"
  clang++ -std=c++17 -O2 "$here/full.cpp" -o "$here/build/full"
  target=0
else
  if [[ $INPUT == drive ]]; then
    mkdir "$out/input"
    drive_input --out "$out"
  else
    if [[ $INPUT == files ]]; then
      check_files
      args+=(--mxcr "${files[@]}")
    fi
    python3 -B "$here/raw.py" "$raw" "$out/input" "${args[@]+"${args[@]}"}"
  fi
  if [[ $INPUT == sample ]]; then touch "$out/sample"; fi
  target=$(cat "$out/target")
fi
export target
bash build.sh
src="$out/input"
echo "$full" > "$out/full"
if [[ $full == 1 ]]; then printf '%s\0' "${files[@]}" > "$out/files"; fi
source ./images.sh
bin=$daq_build
for i in "${layers[@]}"; do test -r "$src/plane$i.mxcr" || { echo "Missing plane$i.mxcr"; exit 1; }; done
for f in MosaixSTFB MXTFB; do test -x "$bin/$f" || { echo "Missing $bin/$f"; exit 1; }; done
docker run -d --rm --platform linux/amd64 --name "$name" --label mosaix.session="$session" \
  -p "127.0.0.1:$port:8080" -v "$src:/input:ro" -v "$bin:/devices:ro" \
  --entrypoint bash "$spadi" -lc 'exec valkey-server --bind 127.0.0.1 --dir /tmp --loadmodule /opt/spadi/lib/redistimeseries.so --save ""'
trap 'docker stop "$name" >/dev/null || true' ERR
docker network connect "$MOSAIX_NETWORK" "$name"
for i in {1..100}; do
  if docker exec "$name" valkey-cli ping 2>/dev/null | grep -q PONG; then break; fi
  sleep .1
done
docker exec "$name" valkey-cli ping | grep -x PONG
trap - ERR
echo "Docker READY. Next: ./init.sh"
