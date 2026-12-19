dest="$KOBAYASH_DIR/data"
mkdir -p "$dest"/{00..04}
echo "$dest" >"$out/storage-dir"
param MosaixBridgeSampler_0-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+0))" out-chan-name data
param FileSink_0-0 in-chan-name in multipart true prefix "$dest/00" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_1-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+1))" out-chan-name data
param FileSink_1-0 in-chan-name in multipart true prefix "$dest/01" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_2-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+2))" out-chan-name data
param FileSink_2-0 in-chan-name in multipart true prefix "$dest/02" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_3-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+3))" out-chan-name data
param FileSink_3-0 in-chan-name in multipart true prefix "$dest/03" ext .dat n-threads 1 openmode create
param MosaixBridgeSampler_4-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+4))" out-chan-name data
param FileSink_4-0 in-chan-name in multipart true prefix "$dest/04" ext .dat n-threads 1 openmode create
