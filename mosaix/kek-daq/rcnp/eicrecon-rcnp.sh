#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$(readlink -f "$0")")"
scripts=$PWD
if [[ ! -f opt/eic.sif && -f ../opt/eic.sif ]]; then cd ..; fi
mode=${1:-}
n=${2:-}
[[ $# -ge 2 && $# -le 4 && $mode =~ ^(live|replay)$ && $n =~ ^[1-9][0-9]*$ ]] || { echo 'Usage: ./eicrecon-rcnp.sh live|replay RUN_NUMBER [localhost|IPv4 [PORT]]'; exit 2; }
for cmd in ss python3 apptainer; do command -v "$cmd" >/dev/null; done
for file in opt/eic.sif src/eic/build/daq-monitor/{MosaixMille,Live04Reco,libMille2,libalgorithms_tracking,MosaixMonitoring,MosaixParentAudit,TelescopeStreaming,MosaixSplitting,MosaixTracking}.so src/eic/build/daq-monitor/libTestbenchBarrelMetadata.{so,components}; do
  [[ -s $file ]] || { echo "Missing $file"; exit 2; }
done
# KEK to RCNP: TCP 20000-22000 for MXTF, 8000-8099 for HTTP.
default_port=20570
web_port=8084
case ${3:-receiver-host} in
  localhost|127.0.0.1) default_port=20570; web_port=8084 ;;
esac
port_number=${4:-$default_port}
endpoint=$(python3 -B "$scripts/endpoint.py" "${3:-receiver-host}" "$port_number")
ip=${endpoint#tcp://}
ip=${ip%:*}
echo "RCNP receiver $endpoint"
python3 - "$ip" <<'PY'
import socket,sys
with socket.socket() as s:
    s.bind((sys.argv[1],0))
PY
for port in "$port_number" "$web_port"; do
  [[ -z $(ss -Hltn "sport = :$port") ]] || { echo "BUSY $port"; exit 2; }
done
root=run
if [[ $ip == 127.0.0.1 ]]; then
  root=run/rcnp-local
  echo "Local sender selected, all interfaces listening: run rcnp-ready.sh on this same computer"
fi
mkdir -p "$root/$mode"
printf -v r '%s/%s/%s/run%06d' "$PWD" "$root" "$mode" "$n"
mkdir "$r" || { echo "Use a new Run number. Existing data preserved."; exit 2; }
mkdir "$r/receiver" "$r/snapshots"
echo "$endpoint" >"$r/endpoint"
echo "$n" >"$r/run-number"
echo "$mode" >"$r/mode"
cp kek_geometry.py "$r/"
if [[ $mode == live ]]; then
  cp alignment/run60_mm.txt "$r/offsets_mm.txt"
else
  cp src/artemis/offsets_mm.txt "$r/offsets_mm.txt"
fi
echo "RCNP $mode Run $n -> $r"
target=$ip
# KEK resolves this name to the NAT address. The receiver has the private address.
if [[ $ip == 198.51.100.21 ]]; then target=receiver-host; fi
echo "Monitor http://$target:$web_port/"
python3 -B src/eic/visualization/mosaix/server.py --snapshots "$r/snapshots" --port "$web_port" >"$r/web.log" 2>&1 &
web=$!
watcher=
cleanup() {
  if [[ -n $watcher ]]; then kill "$watcher" 2>/dev/null || true; fi
  kill "$web" 2>/dev/null || true
}
trap cleanup EXIT
sleep .5
kill -0 "$web" || { cat "$r/web.log"; exit 1; }
(
  while [[ ! -s "$r/receiver/ready.json" ]]; do sleep .5; done
  python3 - "$r/receiver/ready.json" "$n" "$mode" "$endpoint" "$target" <<'PY'
import json,sys
m=json.load(open(sys.argv[1]))
n=int(sys.argv[2])
if m.get('run_number')!=n or m.get('run_id')!=f'mosaix-run-{n}':sys.exit("Run mismatch")
mode,ep=sys.argv[3:5]
if m.get('advertised_endpoint')!=ep or m.get('bound_endpoint')!='tcp://0.0.0.0:'+ep.rsplit(':',1)[1]:sys.exit('Unexpected receiver endpoint')
ip,port=ep[6:].split(':')
print(f'RCNP READY Run {n} {mode} {ep}',flush=True)
print(f'./rcnp-ready.sh {mode} {n} {sys.argv[5]} {port}',flush=True)
PY
) &
watcher=$!
apptainer exec --cleanenv --bind "$PWD/src/eic:/work:ro,$r:/data" --pwd /work opt/eic.sif /opt/local/sbin/entrypoint.sh bash -lc '
set -e
cd /work
r=/data
endpoint=$(cat /data/endpoint)
run_number=$(cat /data/run-number)
export LD_LIBRARY_PATH="/work/build/daq-monitor:${LD_LIBRARY_PATH:-}"
PYTHONPATH=/work python3 -B /data/kek_geometry.py /data/receiver/mosaix.xml /data/offsets_mm.txt
export JANA_PLUGIN_PATH="/work/build/daq-monitor:${JANA_PLUGIN_PATH:-}"
export LD_PRELOAD=/work/build/daq-monitor/libalgorithms_tracking.so
exec eicrecon \
      -Pplugins_to_ignore=default \
      -Pplugins=log,TelescopeStreaming,MosaixParentAudit,dd4hep,evaluator,acts,algorithms_init,beam,MosaixSplitting,MosaixTracking,MosaixMille,MosaixMonitoring,Live04Reco \
      -PMosaixSplitting:eventAlignment=1 -Ptelescope_zmq_source:alignment_volume=8528073 \
      -Ptelescope_zmq_source:alignment_first_sequence=18446744073709551615 -Ptelescope_zmq_source:alignment_global_y_mm=0 \
      -PMosaixMille:output=/data/mille -PMosaixMille:versioned=1 -PMosaixMille:acceptedTracksPerBatch=100 \
      -Pnthreads=1 -Ptelescope_zmq_source:high_water_mark=10000 \
      -Pdd4hep:xml_files="$r/receiver/mosaix.xml" \
      -Pacts:MaterialMap= -Pmosaix_seed_tracks=1 -PMosaixMonitoring:trackEnabled=1 \
      -Ptelescope_zmq_source:run_id="mosaix-run-${run_number}" \
      -Ptelescope_zmq_source:run_number="$run_number" \
      -Ptelescope_zmq_source:integration_window_ps=50000000 \
      -Ptelescope_zmq_source:advertised_endpoint=$endpoint \
      -Ptelescope_zmq_source:ready_file="$r/receiver/ready.json" \
      -Ptelescope_zmq_source:progress_file="$r/receiver/progress.json" \
      -Ptelescope_zmq_source:eos_file="$r/receiver/eos.json" \
      -Pmosaix_audit:check_rec_hits=1 \
      -Pmosaix_audit:output="$r/receiver/events.jsonl" \
      -PMosaixMonitoring:referenceLayer=0 \
      -PMosaixMonitoring:output="$r/receiver/monitoring.root" \
      -PMosaixMonitoring:snapshotEnabled=1 \
      -PMosaixMonitoring:snapshotIntervalSeconds=1 \
      -PMosaixMonitoring:snapshotDirectory="$r/snapshots" \
      -PMosaixMonitoring:snapshotRetentionSeconds=60 \
      "mosaix-mxtf-ack:tcp://0.0.0.0:${endpoint##*:}"
' 2>&1 | tee "$r/receiver/eicrecon.log"
wait "$watcher"
watcher=
echo "RCNP RESULTS $r"
if [[ -t 0 ]]; then echo "Press Enter to close the monitor"; read -r answer; fi
