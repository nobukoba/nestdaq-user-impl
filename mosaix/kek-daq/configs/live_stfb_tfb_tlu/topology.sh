source "$KOBAYASH_DIR/configs/live_stfb_tfb_file/topology.sh"
endpoint MosaixBridgeSampler_TLU data type push method bind
endpoint MxcrSink_TLU in type pull method connect
link MosaixBridgeSampler_TLU data MxcrSink_TLU in
