dest="$KOBAYASH_DIR/replay/data/00"
mkdir -p "$dest"
echo "$dest" >"$out/storage-dir"
param FileSink-0 in-chan-name in multipart true prefix "$dest" ext .dat n-threads 1 openmode create
param TimeFrameBuilder-0 enable-check-hbf false in-chan-name in out-chan-name out buffer-timeout 120000 buffer-depth-limit 12000
param MosaixBridgeSampler_0-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+0))" out-chan-name data
param MosaixSTFB_0-0 fem-id 0
param MosaixBridgeSampler_1-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+1))" out-chan-name data
param MosaixSTFB_1-0 fem-id 1
param MosaixBridgeSampler_2-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+2))" out-chan-name data
param MosaixSTFB_2-0 fem-id 2
param MosaixBridgeSampler_3-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+3))" out-chan-name data
param MosaixSTFB_3-0 fem-id 3
param MosaixBridgeSampler_4-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+4))" out-chan-name data
param MosaixSTFB_4-0 fem-id 4
param MosaixBridgeSampler_5-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+5))" out-chan-name data
param MosaixSTFB_5-0 fem-id 5
