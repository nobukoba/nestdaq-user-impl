read -r m n ep <"$out/rcnp-ready"
[[ $m == live && $n == "$run_number" ]] || { echo 'RCNP Run or mode mismatch'; exit 2; }
printf '%s\n' "$ep" >"$out/rcnp-endpoint"
dest="$KOBAYASH_DIR/data"
mkdir -p "$dest"/{00..05}
echo "$dest" > "$out/storage-dir"
param MXTFB-0 live-input 1 windows 12 origins 0,0,0,0,0,0 stream-id 0 eic-endpoint "$ep" ack-timeout-ms 90000 monitor-hwm 64
param TimeFrameBuilder-0 enable-check-hbf false in-chan-name in out-chan-name out buffer-timeout 120000 buffer-depth-limit 12000
param MosaixSTFB_0-0 fem-id 0
param MosaixBridgeSampler_0-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+0))" out-chan-name data raw-chan-name raw
param MxcrSink_0-0 in in output-file "$dest/00/run{:06d}.mxcr"
param MosaixSTFB_1-0 fem-id 1
param MosaixBridgeSampler_1-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+1))" out-chan-name data raw-chan-name raw
param MxcrSink_1-0 in in output-file "$dest/01/run{:06d}.mxcr"
param MosaixSTFB_2-0 fem-id 2
param MosaixBridgeSampler_2-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+2))" out-chan-name data raw-chan-name raw
param MxcrSink_2-0 in in output-file "$dest/02/run{:06d}.mxcr"
param MosaixSTFB_3-0 fem-id 3
param MosaixBridgeSampler_3-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+3))" out-chan-name data raw-chan-name raw
param MxcrSink_3-0 in in output-file "$dest/03/run{:06d}.mxcr"
param MosaixSTFB_4-0 fem-id 4
param MosaixBridgeSampler_4-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+4))" out-chan-name data raw-chan-name raw
param MxcrSink_4-0 in in output-file "$dest/04/run{:06d}.mxcr"
param MosaixSTFB_5-0 fem-id 6
param MosaixBridgeSampler_5-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+6))" out-chan-name data raw-chan-name raw
param MxcrSink_5-0 in in output-file "$dest/05/run{:06d}.mxcr"
