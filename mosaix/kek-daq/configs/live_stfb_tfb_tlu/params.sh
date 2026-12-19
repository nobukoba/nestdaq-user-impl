source "$KOBAYASH_DIR/configs/live_stfb_tfb_file/params.sh"
mkdir -p "$KOBAYASH_DIR/data/01"
param MosaixBridgeSampler_TLU-0 tcp-mode client tcp-ip 203.0.113.11 tcp-port 24 out-chan-name data
param MxcrSink_TLU-0 in in output-file "$KOBAYASH_DIR/data/01/run{:06d}.mxcr"
