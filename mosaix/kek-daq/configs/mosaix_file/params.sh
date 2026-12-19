dest="$KOBAYASH_DIR/replay/data"
mkdir -p "$dest"/{00..05}
echo "$dest" >"$out/storage-dir"
param MosaixBridgeSampler_0-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+0))" out-chan-name data
param FileSink_0-0 in-chan-name in multipart true prefix "$dest/00" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_1-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+1))" out-chan-name data
param FileSink_1-0 in-chan-name in multipart true prefix "$dest/01" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_2-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+2))" out-chan-name data
param FileSink_2-0 in-chan-name in multipart true prefix "$dest/02" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_3-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+3))" out-chan-name data
param FileSink_3-0 in-chan-name in multipart true prefix "$dest/03" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_4-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+4))" out-chan-name data
param FileSink_4-0 in-chan-name in multipart true prefix "$dest/04" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_5-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port "$((19880+5))" out-chan-name data
param FileSink_5-0 in-chan-name in multipart true prefix "$dest/05" ext .dat n-threads 1 openmode create
