#!/bin/bash
source "$(dirname "$0")/session.sh"
bash prepare-spadi.sh
check_port 18083
echo "Output: $out"
full=0
if [[ $INPUT != sample && -z $START && -z $FRAMES ]]; then
  full=1
elif [[ $INPUT == drive || $INPUT == run || $INPUT == files ]]; then
  [[ -n $START && -n $FRAMES ]] || { echo "Set both START and FRAMES"; exit 2; }
fi

# Selected local files are read-only inside SPADI. The DAQ writes only to this run.
mounts=()
paths=("" "" "" "" "" "")
if [[ $INPUT == drive ]]; then
  paths=("${files[@]}")
elif [[ $INPUT == sample && ! -d $HOME/mosaix/raw9500 ]]; then
  mkdir -p "$HOME/mosaix"
  cache=$(mktemp -d "$HOME/mosaix/sample.XXXXXXXX")
  mounts+=(-v "$cache:/sample")
else
  check_files
  for i in "${layers[@]}"; do
    file=${files[i]}
    [[ $file == /* ]] || file="$here/$file"
    paths[i]="/raw/plane$i.mxcr"
    mounts+=(-v "$file:${paths[i]}:ro")
  done
fi
mkdir "$out/input"
echo "$full" > "$out/full"
printf '%s\0' "${paths[@]}" > "$out/files"
bash build.sh
bin=$daq_build
for f in MosaixSTFB MXTFB full; do test -x "$bin/$f" || exit 1; done
docker run -d --rm --init --platform linux/amd64 --name "$name" --label mosaix.session="$session" \
  --network "$MOSAIX_NETWORK" -p "127.0.0.1:$port:8080" \
  -v "$out:/data" -v "$bin:/devices:ro" -v "$bin:/app/build:ro" \
  "${app_mounts[@]}" "${mounts[@]+"${mounts[@]}"}" -w /app \
  --entrypoint bash "$spadi" -lc 'exec valkey-server --bind 127.0.0.1 --dir /tmp --loadmodule /opt/spadi/lib/redistimeseries.so --save ""'
trap 'docker stop "$name" >/dev/null || true' ERR
if [[ $full == 1 ]]; then
  for i in "${layers[@]}"; do touch "$out/input/plane$i.mxcr"; done
elif [[ $INPUT == drive ]]; then
  docker exec "$name" python3 -B drive.py "$RUN" "${paths[@]}" --out /data --start "$START" --frames "$FRAMES"
else
  args=(/raw /data/input)
  if [[ $INPUT == sample && -n ${cache:-} ]]; then
    args=(/sample/raw9500 /data/input --sample)
  else
    args+=(--mxcr "${paths[@]}")
    if [[ $INPUT == files || $INPUT == run ]]; then args+=(--run "$RUN"); fi
    if [[ $INPUT != sample ]]; then
      if [[ -n $START ]]; then args+=(--start "$START"); fi
      if [[ -n $FRAMES ]]; then args+=(--frames "$FRAMES"); fi
    fi
  fi
  docker exec "$name" python3 -B raw.py "${args[@]}"
  if [[ $INPUT == sample ]]; then
    touch "$out/sample"
    if [[ -n ${cache:-} ]]; then mv "$cache/raw9500" "$HOME/mosaix/raw9500"; fi
  fi
fi
for i in {1..100}; do
  if docker exec "$name" valkey-cli ping 2>/dev/null | grep -q PONG; then break; fi
  sleep .1
done
docker exec "$name" valkey-cli ping | grep -x PONG
trap - ERR
echo "Docker READY. Next: ./init.sh"
