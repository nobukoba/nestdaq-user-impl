# MosaixSTFBReplayer → TFB → FileSink

Set the input file and run in the private container:

```bash
export KOBAYASH_INPUT_FILE=/absolute/path/to/input   # on the host; forwarded by container.sh
./container.sh ./topology.sh replayer_tfb_file
./container.sh ./mq-param.sh replayer_tfb_file
./container.sh ./configs/replayer_tfb_file/start.sh
```

Initialize devices in daq-webctl, connect sink-to-source, then run. The source replay file must be readable inside the container. Stop the run when replay completes. The private binary is intended at `kobayash/opt/bin/MosaixSTFBReplayer`; this binary has not yet been built because the requested branch source could not be fetched. Confirm its input option and output channel against that source before use.
