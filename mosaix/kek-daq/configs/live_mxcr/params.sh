dest="$KOBAYASH_DIR/data"
mkdir -p "$dest"/{00..04}
echo "$dest" >"$out/storage-dir"
param MosaixBridgeSampler_0-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+0))" out-chan-name data
param MxcrSink_0-0 in in output-file "$dest/00/run{:06d}.mxcr"
param MosaixBridgeSampler_1-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+1))" out-chan-name data
param MxcrSink_1-0 in in output-file "$dest/01/run{:06d}.mxcr"
param MosaixBridgeSampler_2-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+2))" out-chan-name data
param MxcrSink_2-0 in in output-file "$dest/02/run{:06d}.mxcr"
param MosaixBridgeSampler_3-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+3))" out-chan-name data
param MxcrSink_3-0 in in output-file "$dest/03/run{:06d}.mxcr"
param MosaixBridgeSampler_4-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+4))" out-chan-name data
param MxcrSink_4-0 in in output-file "$dest/04/run{:06d}.mxcr"
