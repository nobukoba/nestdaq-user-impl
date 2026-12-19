# MosaixSTFBReplayer → TFB → FileSink → ARTEMIS

Set `KOBAYASH_INPUT_FILE` in the host shell to the replay data path available inside `spadi-devel-full`. Apply topology and parameters for `replayer_tfb_artemis`, start the config's xterm devices, initialize/connect them in daq-webctl, then run the playback after Artemis is ready.

The local FileSink records the stream; the ARTEMIS node is still a placeholder until its integration guide and executable are supplied. Confirm the replay file format and MosaixSTFBReplayer options against the requested source before replaying.
