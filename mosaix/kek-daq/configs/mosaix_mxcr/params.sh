dest="$KOBAYASH_DIR/replay/data"
mkdir -p "$dest"/{00..05}
echo "$dest" >"$out/storage-dir"
param MosaixBridgeSampler_0-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+0))" out-chan-name data
param MxcrSink_0-0 in in output-file "$dest/00/run{:06d}.mxcr"
param MosaixBridgeSampler_1-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+1))" out-chan-name data
param MxcrSink_1-0 in in output-file "$dest/01/run{:06d}.mxcr"
param MosaixBridgeSampler_2-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+2))" out-chan-name data
param MxcrSink_2-0 in in output-file "$dest/02/run{:06d}.mxcr"
param MosaixBridgeSampler_3-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+3))" out-chan-name data
param MxcrSink_3-0 in in output-file "$dest/03/run{:06d}.mxcr"
param MosaixBridgeSampler_4-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+4))" out-chan-name data
param MxcrSink_4-0 in in output-file "$dest/04/run{:06d}.mxcr"
param MosaixBridgeSampler_5-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+5))" out-chan-name data
param MxcrSink_5-0 in in output-file "$dest/05/run{:06d}.mxcr"
