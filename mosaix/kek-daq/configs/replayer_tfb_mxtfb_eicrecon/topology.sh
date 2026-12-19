endpoint MosaixSTFBReplayer out type push method bind numSockets 1 autoSubChannel false
endpoint TimeFrameBuilder in type pull method connect numSockets 1 autoSubChannel false
endpoint TimeFrameBuilder out type push method bind numSockets 1 autoSubChannel false
endpoint MXTFB in type pull method connect numSockets 1 autoSubChannel false
endpoint MXTFB out type push method bind numSockets 1 autoSubChannel false
endpoint EICrecon in type pull method connect numSockets 1 autoSubChannel false
endpoint EICrecon out type push method bind numSockets 1 autoSubChannel false
endpoint WebMonitor in type pull method connect numSockets 1 autoSubChannel false
link MosaixSTFBReplayer out TimeFrameBuilder in
link TimeFrameBuilder out MXTFB in
link MXTFB out EICrecon in
link EICrecon out WebMonitor in
