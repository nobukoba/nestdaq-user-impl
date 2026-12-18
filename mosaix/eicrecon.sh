#!/usr/bin/env bash
# Public beam-test checkout + MXTF compatibility layer for the six-plane replay test.
set -euo pipefail
mode=${1:-}
runtime=${2:-}
root=${EIC_WORK:-"$PWD/../mosaix-eic-$runtime"}
adapter=$(cd "$(dirname "$0")" && pwd -P)
rev=2a58000f4da4ee95888d7214e62dd51a9fb62be0
image=${EIC_IMAGE:-eicweb/eic_xl@sha256:adfad8d3ad800b2ee3f14a6f62f3294d136ef110e04ab5644cc70ec301386527}
[[ "$mode" == build || "$mode" == receive ]] && [[ "$runtime" == docker || "$runtime" == apptainer ]] || {
  echo 'Usage: bash mosaix/eicrecon.sh build|receive docker|apptainer' >&2; exit 2;
}
if [[ "$mode" == build ]]; then
  mkdir -p "$root"
  root=$(cd "$root" && pwd -P)
  if [[ ! -d "$root/upstream/.git" ]]; then
    git clone --branch feature/mosaix-beamtest --single-branch https://github.com/11kumaoka/EICTelescopeOnlineAlignment.git "$root/upstream"
  fi
  git -C "$root/upstream" cat-file -e "$rev^{commit}" || git -C "$root/upstream" fetch origin "$rev"
  src=$(mktemp -d "$root/build.XXXXXX")
  git -C "$root/upstream" archive "$rev" | tar -x -C "$src"
else
  root=$(cd "$root" && pwd -P)
  src=$(cat "$root/current")
  for plugin in TelescopeStreaming MosaixParentAudit; do test -s "$src/build/tf/$plugin.so" || exit 1; done
  out=$(mktemp -d "$root/run.XXXXXX")
  echo "Output: $out"
fi
if [[ "$runtime" == docker ]]; then
  cmd=(docker run --rm --init --platform linux/amd64)
  if [[ "$mode" == build ]]; then
    cmd+=(-v "$src:/work" -v "$adapter:/adapter:ro" -w /work)
  else
    cmd+=(--name "${EIC_NAME:-mosaix-eic}" --network "container:${DAQ_NAME:-mosaix-daq}" -v "$src:/work:ro" -v "$out:/data" -w /data)
  fi
  cmd+=("$image")
else
  sif=${SIF:?Set SIF to the directory containing eic_xl.sif}/eic_xl.sif
  cmd=(apptainer exec --cleanenv)
  if [[ "$mode" == build ]]; then
    cmd+=(--bind "$src:/work,$adapter:/adapter:ro" --pwd /work)
  else
    cmd+=(--bind "$src:/work:ro,$out:/data" --pwd /data)
  fi
  cmd+=("$sif" /opt/local/sbin/entrypoint.sh)
fi
if [[ "$mode" == build ]]; then
  "${cmd[@]}" bash -lc 'bash /adapter/build-compat.sh'
  printf '%s\n' "$src" > "$root/current"
  echo "Built $rev with the replay adapter in $src"
  exit
fi
"${cmd[@]}" bash -lc '
  export JANA_PLUGIN_PATH="/work/build/tf:${JANA_PLUGIN_PATH:-}"
  exec eicrecon -Pplugins_to_ignore=default -Pplugins=log,TelescopeStreaming,MosaixParentAudit \
    -Pnthreads=1 -Pmosaix_audit:output=/data/received.jsonl \
    -Ptelescope_zmq_source:run_id=replay -Ptelescope_zmq_source:ready_file=/data/ready.json \
    -Ptelescope_zmq_source:eos_file=/data/eos.json mosaix-tf-ack:tcp://127.0.0.1:5569
' 2>&1 | tee "$out/eicrecon.log"
test -s "$out/eos.json"
cat "$out/eos.json"
wc -l "$out/received.jsonl"
