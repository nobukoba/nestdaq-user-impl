endpoint TimeFrameBuilder out type push method bind
endpoint MXTFB in type pull method connect
link TimeFrameBuilder out MXTFB in
endpoint MosaixSTFB_0 out type push method connect
endpoint TimeFrameBuilder in type pull method bind
link MosaixSTFB_0 out TimeFrameBuilder in
endpoint MosaixBridgeSampler_0 data type push method bind
endpoint MosaixSTFB_0 in type pull method connect
link MosaixBridgeSampler_0 data MosaixSTFB_0 in
endpoint MosaixSTFB_1 out type push method connect
endpoint TimeFrameBuilder in type pull method bind
link MosaixSTFB_1 out TimeFrameBuilder in
endpoint MosaixBridgeSampler_1 data type push method bind
endpoint MosaixSTFB_1 in type pull method connect
link MosaixBridgeSampler_1 data MosaixSTFB_1 in
endpoint MosaixSTFB_2 out type push method connect
endpoint TimeFrameBuilder in type pull method bind
link MosaixSTFB_2 out TimeFrameBuilder in
endpoint MosaixBridgeSampler_2 data type push method bind
endpoint MosaixSTFB_2 in type pull method connect
link MosaixBridgeSampler_2 data MosaixSTFB_2 in
endpoint MosaixSTFB_3 out type push method connect
endpoint TimeFrameBuilder in type pull method bind
link MosaixSTFB_3 out TimeFrameBuilder in
endpoint MosaixBridgeSampler_3 data type push method bind
endpoint MosaixSTFB_3 in type pull method connect
link MosaixBridgeSampler_3 data MosaixSTFB_3 in
endpoint MosaixSTFB_4 out type push method connect
endpoint TimeFrameBuilder in type pull method bind
link MosaixSTFB_4 out TimeFrameBuilder in
endpoint MosaixBridgeSampler_4 data type push method bind
endpoint MosaixSTFB_4 in type pull method connect
link MosaixBridgeSampler_4 data MosaixSTFB_4 in
endpoint MosaixSTFB_5 out type push method connect
endpoint TimeFrameBuilder in type pull method bind
link MosaixSTFB_5 out TimeFrameBuilder in
endpoint MosaixBridgeSampler_5 data type push method bind
endpoint MosaixSTFB_5 in type pull method connect
link MosaixBridgeSampler_5 data MosaixSTFB_5 in
endpoint TimeFrameBuilder decimator type push method connect
endpoint FileSink in type pull method bind
link TimeFrameBuilder decimator FileSink in
valkey-cli -p "$REDIS_PORT" -n 4 RPUSH channels:FileSink name=dqm,type=push,method=connect,address=tcp://127.0.0.1:19120
