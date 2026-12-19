endpoint MosaixSTFBReplayer out type push method bind numSockets 1 autoSubChannel false
endpoint TimeFrameBuilder in type pull method connect numSockets 1 autoSubChannel false
endpoint TimeFrameBuilder out type push method bind numSockets 1 autoSubChannel false
endpoint FileSink in type pull method connect numSockets 1 autoSubChannel false
link MosaixSTFBReplayer out TimeFrameBuilder in
link TimeFrameBuilder out FileSink in
