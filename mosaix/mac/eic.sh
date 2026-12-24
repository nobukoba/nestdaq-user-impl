#!/bin/bash
source "$(dirname "$0")/common.sh"
check_port 8081
profile=$EIC
case $profile in
  kumaoka) rev=50313e60db12b69a7237258100491d8538f5ab1c ;;
  kek) rev=06963e0a4e5912f8c3ab14cdb1978749b07e8874 ;;
  *) echo 'EIC=kumaoka or EIC=kek' >&2; exit 2 ;;
esac
src="$root/$profile-$rev"
if [[ ! -e "$src" ]]; then
  tmp=$(mktemp -d "$root/source.XXXXXXXX")
  git init -q "$tmp"
  git -C "$tmp" fetch --depth=1 https://github.com/11kumaoka/EICTelescopeOnlineAlignment.git "$rev"
  git -C "$tmp" checkout -q --detach FETCH_HEAD
  if [[ $profile == kek ]]; then git -C "$tmp" apply "$here/../kek-daq/patches/eic.patch"; fi
  mv "$tmp" "$src"
fi
[[ $(git -C "$src" rev-parse HEAD) == "$rev" ]]
if [[ ! -f "$src/.built" ]]; then
  echo "Building EICrecon ($profile, $rev)"
  bash compile.sh "$src"
  touch "$src/.built"
fi
out=$(mktemp -d "$root/run.XXXXXXXX")
echo "Output: $out"
mkdir "$out/receiver" "$out/snapshots"
echo "$RUN" > "$out/run-number"
shasum -a 256 settings.sh > "$out/settings.sha256"
echo "${layers[*]}" > "$out/layers"
network="mosaix-${out##*/}"
docker network create --internal "$network" >/dev/null
cleanup() {
  if [[ -n ${web:-} ]]; then kill "$web" 2>/dev/null || true; fi
  if [[ -n ${cid:-} ]]; then
    docker stop "$cid" >/dev/null 2>&1 || true
    docker rm "$cid" >/dev/null 2>&1 || true
  fi
  if [[ $(docker inspect -f '{{index .Config.Labels "mosaix.session"}}' mosaix-mac-daq 2>/dev/null) == "${out##*/}" ]]; then
    docker stop mosaix-mac-daq >/dev/null 2>&1 || true
  fi
  docker network rm "$network" >/dev/null 2>&1 || true
}
trap cleanup EXIT
trap 'exit 130' INT TERM
python3 -Bu "$src/visualization/mosaix/server.py" --snapshots "$out/snapshots" --port 8081 >"$out/web.log" 2>&1 &
web=$!
source ./images.sh
cid=$(docker run -d --init --platform linux/amd64 --name mosaix-mac-eic --network "$network" --network-alias receiver \
  --label "mosaix.session=${out##*/}" \
  -v "$src:/work:ro" -v "$out:/data" -v "$here/receiver.sh:/receiver.sh:ro" -w /work \
  "$eic" bash -lc 'bash /receiver.sh "$1" > /data/eic.log 2>&1' replay "$RUN")
for i in {1..180}; do
  [[ ! -s "$out/receiver/ready.json" ]] || break
  [[ $(docker inspect -f '{{.State.Running}}' "$cid") == true ]] || break
  sleep 1
done
if [[ ! -s "$out/receiver/ready.json" ]] || ! kill -0 "$web"; then
  tail -n 30 "$out/eic.log" "$out/web.log"; exit 1
fi
curl -fsS http://127.0.0.1:8081/ >/dev/null
echo "$cid" > "$out/ready"
echo "EICrecon READY  Run $RUN  $profile"
echo "EICrecon Web Monitor  http://127.0.0.1:8081/"
echo "Terminal A: ./container.sh then ./init.sh then ./run-replay.sh"
status=$(docker wait "$cid")
echo "$status" > "$out/exit-status"
if [[ $status != 0 || ! -s "$out/receiver/eos.json" ]]; then
  tail -n 30 "$out/eic.log"
  exit 1
fi
echo "EOS received. EICrecon Web Monitor is still available."
echo "After closing terminal A's session, press Enter to close the monitor."
read -r || true
