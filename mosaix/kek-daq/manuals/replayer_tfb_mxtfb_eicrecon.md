# MosaixSTFBReplayer → TFB → MXTFB → EICrecon → web monitoring

Set `KOBAYASH_INPUT_FILE` in the host shell to an absolute path visible inside `spadi-devel-full`. Apply `topology.sh` and `mq-param.sh` using ID `replayer_tfb_mxtfb_eicrecon`, then launch the configuration's `start.sh`. Initialize and connect downstream-to-upstream in daq-webctl; start the Apptainer EICrecon and web-monitoring services before replay.

The replay processor source, EICrecon runtime, FairMQ integration, monitoring plugin, ports, and channel names still need validation from the linked upstream documents. This is a draft topology only; no processing binary or monitor plugin was built in this workspace.
