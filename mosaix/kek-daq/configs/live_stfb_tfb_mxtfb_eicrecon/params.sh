dest="$KOBAYASH_DIR/data"
mkdir -p "$dest"/{00..05}
echo "$dest" > "$out/storage-dir"
param MXTFB-0 live-input 1 windows 12 origins 0,0,0,0,0,0 stream-id 0 eic-endpoint tcp://127.0.0.1:5570 ack-timeout-ms 90000
param TimeFrameBuilder-0 enable-check-hbf false in-chan-name in out-chan-name out buffer-timeout 120000 buffer-depth-limit 12000
param MosaixSTFB_0-0 fem-id 0
param MosaixBridgeSampler_0-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+0))" out-chan-name data mxcr-dir "$dest/00"
param MosaixSTFB_1-0 fem-id 1
param MosaixBridgeSampler_1-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+1))" out-chan-name data mxcr-dir "$dest/01"
param MosaixSTFB_2-0 fem-id 2
param MosaixBridgeSampler_2-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+2))" out-chan-name data mxcr-dir "$dest/02"
param MosaixSTFB_3-0 fem-id 3
param MosaixBridgeSampler_3-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+3))" out-chan-name data mxcr-dir "$dest/03"
param MosaixSTFB_4-0 fem-id 4
param MosaixBridgeSampler_4-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+4))" out-chan-name data mxcr-dir "$dest/04"
param MosaixSTFB_5-0 fem-id 6
param MosaixBridgeSampler_5-0 tcp-mode server tcp-ip "$DAQ_BIND" tcp-port "$((DAQ_PORT+6))" out-chan-name data mxcr-dir "$dest/05"
