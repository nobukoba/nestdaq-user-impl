set -eu
cd /work
r=/data
run_number=$1
export JANA_PLUGIN_PATH="/work/build/daq-monitor:${JANA_PLUGIN_PATH:-}"
python3 -B -c 'from geometry.mosaix import Geometry; Geometry().write_xml("/data/receiver/mosaix.xml", acts_metadata=False)'
opts=(-PMosaixSplitting:reconstructOnly=1)
exec eicrecon \
      -Pplugins_to_ignore=default \
      -Pplugins=log,TelescopeStreaming,MosaixParentAudit,dd4hep,evaluator,acts,algorithms_init,beam,MosaixSplitting,MosaixMonitoring \
      -Pnthreads=1 -Ptelescope_zmq_source:high_water_mark=10000 \
      -Pdd4hep:xml_files="$r/receiver/mosaix.xml" \
      "${opts[@]}" \
      -Ptelescope_zmq_source:run_id="mosaix-run-${run_number}" \
      -Ptelescope_zmq_source:run_number="$run_number" \
      -Ptelescope_zmq_source:integration_window_ps=50000000 \
      -Ptelescope_zmq_source:advertised_endpoint=tcp://127.0.0.1:5569 \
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
      "mosaix-mxtf-ack:tcp://127.0.0.1:5569"
