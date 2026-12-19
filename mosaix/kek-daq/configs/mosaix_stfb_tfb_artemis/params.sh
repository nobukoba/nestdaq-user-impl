dest="$KOBAYASH_DIR/replay/data/00"
mkdir -p "$dest"
echo "$dest" >"$out/storage-dir"
param MXTFB-0 windows 12 origins 0,0,0,0,0,0 stream-id 0 eic-endpoint tcp://127.0.0.1:5570 ack-timeout-ms 90000
param TimeFrameBuilder-0 enable-check-hbf false in-chan-name in out-chan-name out buffer-timeout 120000 buffer-depth-limit 12000 decimation-factor 1 decimation-offset 0 poll-timeout 100
param MosaixSTFB_0-0 fem-id 0
param MosaixBridgeSampler_0-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port 19880 out-chan-name data
param MosaixSTFB_1-0 fem-id 1
param MosaixBridgeSampler_1-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port 19881 out-chan-name data
param MosaixSTFB_2-0 fem-id 2
param MosaixBridgeSampler_2-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port 19882 out-chan-name data
param MosaixSTFB_3-0 fem-id 3
param MosaixBridgeSampler_3-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port 19883 out-chan-name data
param MosaixSTFB_4-0 fem-id 4
param MosaixBridgeSampler_4-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port 19884 out-chan-name data
param MosaixSTFB_5-0 fem-id 5
param MosaixBridgeSampler_5-0 tcp-mode server tcp-ip 127.0.0.1 tcp-port 19885 out-chan-name data
param FileSink-0 in-chan-name in prefix "$dest" ext .dat multipart true merge-msg true n-threads 1 max-iteration 0 openmode create
art=$(cat "$RUN_DIR/current-art")
printf "%s/run%06d.dat\n" "$dest" "$run_number" >"$art/sink-path"
