#!/bin/bash
if [[ ${KOBAYASH_DAQ_OWNER:-} != /home/spadi/kobayash/run ]]; then
  export KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run
  exec bash "$0" "$@"
fi
set -euo pipefail
cd /home/spadi/kobayash
case ${1:-} in
  --live|--live04) mode=live; export MOSAIX_EIC_LIVE_ARG=--live04;;
  --live05|--live05-local|--live-local) mode=live; export MOSAIX_EIC_LIVE_ARG="$1";;
  ""|--replay05) mode=replay;;
  *) echo "Usage: $0 [--live04|--live|--live05|--live05-local|--live-local|--replay05]"; exit 2;;
esac
if [[ ${MOSAIX_CYCLE_CHILD:-0} != 1 ]]; then
  export MOSAIX_MONITOR_MODE="$mode"
  export MOSAIX_RUN60_ALIGNMENT=1
  if [[ ${1:-} == --replay05 ]]; then export MOSAIX_RUN60_ALIGNMENT=0; fi
  exec python3 -B ./live-monitor.py eic
fi
extra_bind=""
if [[ $mode == live && ${MOSAIX_EIC_LIVE_ARG:-} == --live0[45] ]]; then
  ext=/home/spadi/eic/EICTelescopeOnlineAlignment/build/step1
  addon="$PWD/src/live04-reco"
  for f in "$ext"/{TelescopeStreaming,MosaixParentAudit,MosaixSplitting,MosaixTracking,MosaixMonitoring,libTestbenchBarrelMetadata}.so "$ext/libTestbenchBarrelMetadata.components" "$addon/Live04Reco.so"; do
    [[ -s "$f" ]] || { echo "Missing $f"; exit 2; }
  done
  extra_bind=",$ext:/external04:ro,$addon:/live04-reco:ro"
  if [[ $MOSAIX_EIC_LIVE_ARG == --live04 ]]; then
    mille_lib="${ext%/build/step1}/external/install/lib"
    test -s "$ext/MosaixMille.so" && test -s "$mille_lib/libMille2.so" || { echo "Missing MosaixMille or libMille2"; exit 2; }
    extra_bind+=",$mille_lib:/mille-lib:ro"
    provider="${ext%/build/step1}/result/libalgorithms_tracking.so"
    test -s "$provider" || { echo "Missing alignment geometry provider"; exit 2; }
    extra_bind+=",$provider:/mille-provider.so:ro"
    seed="$PWD/opt/seed04/MosaixSplitting.so"
    test -s "$seed" || { echo "Missing $seed. Run build-seed04.sh opt/seed04"; exit 2; }
    extra_bind+=",$seed:/seed04/MosaixSplitting.so:ro"
    mille04="$PWD/opt/seed04/MosaixMille.so"
    test -s "$mille04" || { echo "Missing $mille04. Build with build-mille04.sh"; exit 2; }
    extra_bind+=",$mille04:/seed04/MosaixMille.so:ro"
  fi
  echo "Live ${MOSAIX_EIC_LIVE_ARG#--live} EICrecon plugins: $ext"
fi
if [[ $mode == live && -z $extra_bind ]]; then echo "Local EICrecon plugins: $PWD/src/eic/build/daq-monitor"; fi
for p in 5570 18084; do
  [[ -z "$(ss -Hltn "sport = :$p")" ]] || { echo "BUSY $p. Existing monitor unchanged. Finish the current session before switching."; exit 2; }
done
mkdir -p "$PWD/run/monitor/$mode/eicrecon"
r="$PWD/run/monitor/$mode/eicrecon/$(date +%F_%H-%M-%S)"
mkdir -m 700 "$r"
mkdir "$r/receiver" "$r/snapshots"
if [[ -n ${MOSAIX_MONITOR_MODE:-} ]]; then
  if [[ ${MOSAIX_RUN60_ALIGNMENT:-0} == 1 ]]; then
    cp alignment/run60_mm.txt "$r/offsets_mm.txt"
    echo "EICrecon: Run 60 XY offsets (25001-31500)"
  else
    cp src/artemis/offsets_mm.txt "$r/offsets_mm.txt"
  fi
  cp kek_geometry.py "$r/kek_geometry.py"
  touch "$r/tracking" "$r/kek-geometry"
fi
if [[ -n $extra_bind ]]; then echo "$ext" >"$r/external04"; fi
if [[ $mode == live ]]; then echo "$MOSAIX_EIC_LIVE_ARG" > "$r/live-arg"; fi
echo "$mode" >"$r/mode"
if [[ -n ${MOSAIX_CYCLE_NUMBER:-} ]];then
  echo "$MOSAIX_CYCLE_NUMBER" >"$r/run-number"
else
  python3 -B ./numbering.py >"$r/run-number"
fi
echo "EIC Run: $(cat "$r/run-number")"
echo "$r" > run/current-eic.tmp
mv run/current-eic.tmp run/current-eic
python3 -B ./monitor-http.py 18084 "$$" &
monitor_pid=$!
sleep 0.3
kill -0 "$monitor_pid" || { echo 'Failed to start external monitor' >&2; exit 1; }
echo "Web monitor http://daq-host:18084/"
dashboard=src/eic/visualization/mosaix/server.py
if [[ -n $extra_bind ]]; then
  dashboard=external-dashboard.py
  echo "Web dashboard: /home/spadi/eic (Statistics)"
fi
python3 -B "$dashboard" --snapshots "$r/snapshots" --port 18084 >"$r/web.log" 2>&1 &
web=$!
trap 'kill "$web" 2>/dev/null || true' EXIT
sleep 0.4
kill -0 "$web" || { cat "$r/web.log" >&2; exit 1; }
echo "Snapshots: $r"
apptainer exec --cleanenv --env "KOBAYASH_DAQ_OWNER=$KOBAYASH_DAQ_OWNER" --bind "$PWD/src/eic:/work,$r:/data$extra_bind" --pwd /work opt/eic.sif /opt/local/sbin/entrypoint.sh bash -lc '
set -e
cd /work
r=/data
run_number=$(cat /data/run-number)
plugins=/work/build/daq-monitor
addon=""
if [[ -s /data/external04 ]]; then
  plugins=/external04:/live04-reco
  addon=",Live04Reco"
fi
export LD_LIBRARY_PATH="$plugins:${LD_LIBRARY_PATH:-}"
extra=""
opts=(-PMosaixSplitting:reconstructOnly=1)
metadata=False
if [[ -f /data/tracking ]]; then
  metadata=True
  extra=",MosaixTracking"
  opts=(-Pacts:MaterialMap= -Pmosaix_seed_tracks=1 -PMosaixMonitoring:trackEnabled=1)
fi
if [[ -s /data/external04 && -f /data/tracking && $(cat /data/live-arg) == --live04 ]]; then
  extra+=",MosaixMille"
  plugins="/seed04:$plugins"
  export LD_LIBRARY_PATH="/mille-lib:$LD_LIBRARY_PATH"
  # Initialize alignment at v0 without applying a scheduled displacement.
  opts+=(-PMosaixSplitting:eventAlignment=1
         -Ptelescope_zmq_source:alignment_volume=8528073
         -Ptelescope_zmq_source:alignment_first_sequence=18446744073709551615
         -Ptelescope_zmq_source:alignment_global_y_mm=0
         -PMosaixMille:output=/data/mille -PMosaixMille:versioned=1
         -PMosaixMille:acceptedTracksPerBatch=100)
fi
if [[ -f /data/kek-geometry ]]; then
  PYTHONPATH=/work python3 -B /data/kek_geometry.py /data/receiver/mosaix.xml /data/offsets_mm.txt
else
  python3 -B -c "from geometry.mosaix import Geometry; Geometry().write_xml(\"/data/receiver/mosaix.xml\", acts_metadata=$metadata)"
fi
export JANA_PLUGIN_PATH="$plugins:${JANA_PLUGIN_PATH:-}"
if [[ -f /mille-provider.so ]]; then export LD_PRELOAD=/mille-provider.so; fi
exec eicrecon \
      -Pplugins_to_ignore=default \
      -Pplugins=log,TelescopeStreaming,MosaixParentAudit,dd4hep,evaluator,acts,algorithms_init,beam,MosaixSplitting${extra},MosaixMonitoring${addon} \
      -Pnthreads=1 -Ptelescope_zmq_source:high_water_mark=10000 \
      -Pdd4hep:xml_files="$r/receiver/mosaix.xml" \
      "${opts[@]}" \
      -Ptelescope_zmq_source:run_id="mosaix-run-${run_number}" \
      -Ptelescope_zmq_source:run_number="$run_number" \
      -Ptelescope_zmq_source:integration_window_ps=50000000 \
      -Ptelescope_zmq_source:advertised_endpoint=tcp://127.0.0.1:5570 \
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
      "mosaix-mxtf-ack:tcp://127.0.0.1:5570"
' 2>&1 | tee "$r/receiver/eicrecon.log"
# The EICrecon pipeline above has exited normally. Keep the last view until
# the next explicit Web Run. Never scan the event files on the 04 transition.
# Already-running legacy live controllers record tfb-offset and still wait
# for the former verification path. Do not change their protocol mid-session.
if [[ -s "$r/daq-dir" && ( $mode == replay || ! -f "$r/tfb-offset" ) ]]; then
  case $(cat "$(cat "$r/daq-dir")/config") in
    live_stfb_tfb_mxtfb_eicrecon|mosaix_stfb_tfb_mxtfb_eicrecon)
      echo "EICrecon finished Run $(cat "$r/run-number"). Waiting for next Web Run."
      while [[ ! -s "$r/advance" ]]; do sleep 0.5; done
      exit 0
      ;;
  esac
fi
test -s "$r/receiver/eos.json"
wc -l "$r/receiver/events.jsonl"
if [[ -f "$r/tracking" && -s "$r/daq-dir" ]]; then
  [[ $(cat "$r/daq-dir") == "$(cat run/current-daq)" ]] || exit 1
  if ( bash results.sh "$r" && python3 -B verify-monitor.py "$r" &&
       if [[ $mode == live ]]; then ./verify-live.sh
       elif [[ -s "$r/art-dir" ]]; then
         for i in {1..30}; do
           if ./verify-art.sh; then exit 0; fi
           sleep 1
         done
         exit 1
       fi ) 2>&1 | tee "$r/cycle-check.log"; then
    touch "$r/verified"
    if [[ -s "$r/gap-warning" ]]; then
      echo "VERIFIED Run $(cat "$r/run-number") WITH DATA LOSS. $(cat "$r/gap-warning")"
    else
      echo "VERIFIED Run $(cat "$r/run-number"). Ready for next Web Run."
    fi
  else
    touch "$r/failed"
    echo "Verification failed. Do not start the next Run." >&2
  fi
  wait "$web"
elif [[ $mode == live && -s "$r/daq-dir" ]]; then
  [[ $(cat "$r/daq-dir") == "$(cat run/current-daq)" ]] || exit 1
  if ( bash results.sh "$r" && ./verify-live.sh ) 2>&1 | tee "$r/verification.txt"; then
    touch "$r/verified"
    if [[ -s "$r/gap-warning" ]]; then
      echo "VERIFIED Run $(cat "$r/run-number") WITH DATA LOSS. $(cat "$r/gap-warning")"
    else
      echo "VERIFIED Run $(cat "$r/run-number"). Ready for next Web Run."
    fi
  else
    echo "Verification failed. Do not start the next Run." >&2
    touch "$r/failed"
  fi
  # Keep serving these snapshots until the next explicit Web RUN or End.
  wait "$web"
else
  bash results.sh "$r"
  if [[ -t 0 ]]; then read -rp "Press Enter to stop monitor " answer; fi
fi
