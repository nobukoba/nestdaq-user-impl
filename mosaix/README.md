Language: [English](README.md) | [日本語](README.ja.md)

# KEK PF-AR 2026-12 · MOSAIX / NestDAQ / EICrecon

MosaixSTFB × 6 → TimeFrameBuilder × 1 → MXTFB × 1 → EICrecon (MXTF / ETZ1 v3)

Choose Docker or Apptainer. Run this setup in the same shell first. Set INPUT to the directory containing `plane0.mxcr` through `plane5.mxcr`.

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
export INPUT=/absolute/path/to/input
export SPADI_IMAGE=ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c
export EIC_IMAGE=eicweb/eic_xl@sha256:adfad8d3ad800b2ee3f14a6f62f3294d136ef110e04ab5644cc70ec301386527
```

| Role | OCI image (linux/amd64) | Docker container | Apptainer SIF |
|---|---|---|---|
| NestDAQ + daq-webctl | `ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full` | `mosaix-daq` | `spadi-devel-full.sif` |
| flatc + EICrecon | `eicweb/eic_xl` | `mosaix-eic` | `eic_xl.sif` |

**Receiver prerequisite**　The EIC image alone cannot receive MXTF. The receiver examples require separately built MXTF-compatible `TelescopeStreaming.so` and `MosaixParentAudit.so` plugins from the same EIC image. Neither these plugins nor RAW data are bundled. The older ETFB-only receiver is incompatible. If using your own MXTF receiver, skip the example receiver commands and start it before RUN.

**Choose one environment.** Use A on Mac, B or C on Linux. A and B share the Docker receiver example. Defaults assume synthetic boundaries with 10 windows per TF.

## A · Mac (macOS) + Docker Desktop

Install Docker Desktop and XQuartz. Log out and back in if DISPLAY is unset after installation. Use linux/amd64 even on Apple Silicon. Wait for Docker Desktop and XQuartz to start before building.
```bash
open -a Docker
open -a XQuartz
export PATH="/opt/X11/bin:$PATH"
docker info >/dev/null
xdpyinfo >/dev/null
command -v xterm curl
docker pull --platform linux/amd64 "$SPADI_IMAGE"
docker pull --platform linux/amd64 "$EIC_IMAGE"
bash mosaix/build-spadi.sh
DAQ_NAME=mosaix-daq DAQ_PORT=8080 bash mosaix/start-web.sh "$INPUT"
docker exec mosaix-daq valkey-cli keys '*:fair-mq-state'
```

Continue to the Docker receiver example. Skip section B.

## B · Linux x86_64 + Docker Engine

Use a Linux host with Docker Engine. On Ubuntu/Debian install display utilities if needed with `sudo apt-get install curl xterm x11-utils xdg-utils`.
```bash
uname -m
docker info >/dev/null
command -v xterm xdpyinfo curl xdg-open
xdpyinfo >/dev/null
docker pull --platform linux/amd64 "$SPADI_IMAGE"
docker pull --platform linux/amd64 "$EIC_IMAGE"
bash mosaix/build-spadi.sh
DAQ_NAME=mosaix-daq DAQ_PORT=8080 bash mosaix/start-web.sh "$INPUT"
docker exec mosaix-daq valkey-cli keys '*:fair-mq-state'
```

For headless Linux skip the X checks and replace the launch line with `XTERM=0 OPEN_BROWSER=0 bash mosaix/start-web.sh "$INPUT"`. For remote access run `ssh -N -L 18080:127.0.0.1:8080 user@daq-host` on the Mac and open [the forwarded controller](http://127.0.0.1:18080/).

With a desktop on either OS, nine xterms and the [Web Controller](http://127.0.0.1:8080/) open automatically.

## Docker receiver example

```bash
export PLUGINS=/absolute/path/to/build/tf
export OUT=$(mktemp -d "$PWD/../receiver.XXXXXX")
docker run -d --rm --platform linux/amd64 --name mosaix-eic --network container:mosaix-daq \
  -v "$PLUGINS:/plugins:ro" -v "$OUT:/data" -w /data "$EIC_IMAGE" bash -lc '
  export JANA_PLUGIN_PATH="/plugins:${JANA_PLUGIN_PATH:-}"
  exec eicrecon -Pplugins_to_ignore=default -Pplugins=log,TelescopeStreaming,MosaixParentAudit \
    -Pnthreads=1 -Pmosaix_audit:output=/data/received.jsonl \
    -Ptelescope_zmq_source:run_id=test -Ptelescope_zmq_source:ready_file=/data/ready.json \
    -Ptelescope_zmq_source:eos_file=/data/eos.json mosaix-tf-ack:tcp://127.0.0.1:5569'
docker logs --tail 20 mosaix-eic
for i in {1..60}; do test -s "$OUT/ready.json" && break; sleep 1; done
test -s "$OUT/ready.json" && echo "Receiver ready"
```

Wait for Receiver ready, then use [Run control](#run-control). After STOP and receiver exit, shut down the DAQ with the following command.
```bash
bash mosaix/start-web.sh --down
```

## C · Linux x86_64 + Apptainer

Use Apptainer on Linux and Docker on macOS. The launch script reached Idle with eight devices in the SPADI Docker image. Execution as SIF remains untested. Reserve host ports 6379, 5901, 5902, 8080 and 5569. Stop the Docker setup before starting these commands.

```bash
apptainer version
export SIF="$PWD/../kek-pf-ar-202612-sif"
mkdir -p "$SIF" mosaix/build-sif
export BUILD="$PWD/mosaix/build-sif"
export APPTAINERENV_WINDOWS=10
export APPTAINERENV_ORIGINS=0,0,0,0,0,0
export LOGS=$(mktemp -d "$PWD/../daq.XXXXXX")
apptainer pull "$SIF/spadi-devel-full.sif" "docker://$SPADI_IMAGE"
apptainer pull "$SIF/eic_xl.sif" "docker://$EIC_IMAGE"
apptainer exec --cleanenv --bind "$PWD/mosaix:/src:ro,$BUILD:/build" \
  "$SIF/eic_xl.sif" /opt/local/sbin/entrypoint.sh bash -lc '
  set -e
  mkdir -p /build/flatbuffers
  cp -RL /opt/local/include/flatbuffers/. /build/flatbuffers/
  flatc --cpp --scoped-enums -o /build /src/MosaixTimeframe.fbs'
apptainer exec --cleanenv --bind "$PWD:/repo:ro,$BUILD:/build" \
  "$SIF/spadi-devel-full.sif" bash -lc '
  set -e
  cmake -S /repo/mosaix -B /build -DCMAKE_PREFIX_PATH=/opt/spadi \
    -DFLATBUFFERS_INCLUDE=/build -DMXTF_GENERATED=/build
  cmake --build /build -j2'
apptainer exec --cleanenv --bind "$PWD/mosaix:/src:ro,$BUILD:/devices:ro,$INPUT:/input:ro,$LOGS:/logs" \
  "$SIF/spadi-devel-full.sif" bash /src/run-apptainer.sh &
DAQ_PID=$!
```

After Ready appears, run this in the same terminal with X11 and xterm available.
```bash
for id in web MXTFB-0 TFB-0 MosaixSTFB-{0..5}; do
  xterm -T "$id" -e tail -n 80 -F "$LOGS/$id.log" &
done
xdg-open http://127.0.0.1:8080/
```

### Apptainer receiver example

```bash
export PLUGINS=/absolute/path/to/build/tf
export OUT=$(mktemp -d "$PWD/../receiver.XXXXXX")
apptainer exec --cleanenv --bind "$PLUGINS:/plugins:ro,$OUT:/data" --pwd /data \
  "$SIF/eic_xl.sif" /opt/local/sbin/entrypoint.sh bash -lc '
  export JANA_PLUGIN_PATH="/plugins:${JANA_PLUGIN_PATH:-}"
  exec eicrecon -Pplugins_to_ignore=default -Pplugins=log,TelescopeStreaming,MosaixParentAudit \
    -Pnthreads=1 -Pmosaix_audit:output=/data/received.jsonl \
    -Ptelescope_zmq_source:run_id=test -Ptelescope_zmq_source:ready_file=/data/ready.json \
    -Ptelescope_zmq_source:eos_file=/data/eos.json mosaix-tf-ack:tcp://127.0.0.1:5569' >"$OUT/eic.log" 2>&1 &
```

For the example receiver, wait for `$OUT/ready.json` before RUN. After STOP, reset and END PROCESS, run this in the original terminal.
```bash
kill -TERM "$DAQ_PID"
wait "$DAQ_PID" || true
```

[Apptainer pull](https://apptainer.org/docs/user/latest/cli/apptainer_pull.html) · [Apptainer exec](https://apptainer.org/docs/user/latest/cli/apptainer_exec.html)

## When the stock TimeFrameBuilder works

Connect all six senders before INIT TASK. Every layer must supply exactly one STF per ID in the same order and within the timeout. The launchers disable the TDC-specific delimiter check with `--enable-check-hbf false`. MXTFB checks the closing MXCR TRIGGER instead.

Run `bash mosaix/test-tfb.sh` from the checkout root. This standalone Docker test uses synthetic STFs and requires no receiver. Python 3 and pip on the host fetch a container-specific pyzmq wheel on first use.

| Input | Observed stock TFB behavior |
|---|---|
| Different layer arrival order | Waits for six STFs, then emits a 13-part TF |
| FemIDs 0,1,2,3,4,4 | Marks six STFs complete. MXTFB rejects duplicate IDs |
| 123 completes before the last STF of 122 | Emits 123 then 122. MXTFB stops on a sequence error |
| Missing layer for 124 | Drops 124 after timeout and emits 125 |

The test uses 500 ms instead of the normal 10 seconds. Completion is based on the number of connected senders. Missing final TFs cannot be detected by a subsequent sequence check. Compare each sender's STF count with the MXTFB EOS count. Missing TFs are never synthesized.

## Run control

1. Select all services and instances. Check Idle counts for MosaixSTFB (6), TFB (1) and MXTFB (1). Set RUN #.
2. Click **INIT DEVICE**, wait for eight D-R entries, click **INIT TASK**, wait for eight Rdy entries, then click **RUN**. TFB counts connected sources at task initialization.
3. Wait for all six EOF messages and the expected receiver count before **STOP**. Early STOP can leave data in flight. MXTFB sends EOS on STOP and logs `MXTFB EOS ACK` with totals. ACK confirms receipt only.
4. Click **RESET TASK**, wait for D-R, then **RESET DEVICE** to return to Idle. Restart the receiver if it exits on EOS before the next RUN. To finish, choose **END PROCESS** and use the shutdown command for your runtime.

Each layer closes its STF with the original TRIGGER. The little-endian 32-bit value at offset 4 is the timeFrameId. FemIDs are 0–5. The first HBF includes the original file header. No padding is added. Unclosed tails are not sent. For a raw byte stream, omit `--mxcr-file` and configure a FairMQ input named in per MosaixSTFB.

MXTFB checks the 13 parts, starts sequence at zero per RUN and uses ETZ1 v3 REQ/REP with file identifier MXTF. The launcher defaults `WINDOWS=10` and `ORIGINS=0,0,0,0,0,0` describe synthetic boundaries. Supply the actual fixed width and six synchronized origins for hardware. No automatic synchronization is performed. Invalid IDs, duplicate or out-of-range records and ACK failures abort processing.

Set `DAQ_PORT` to change port 8080 or `DAQ_SEVERITY=debug` for per-TF ACK logs. Headless tests can use `XTERM=0 OPEN_BROWSER=0`.

## Python reference processor

This standalone Python process receives the unmodified TimeFrameBuilder's ZeroMQ PUSH output via PULL. It sends one FlatBuffers MXTF per six-layer timeframe to an EICrecon REP endpoint. No FileSink or FairMQ build changes are required. The process does not implement FairMQ run control.

## Setup and synthetic tests

Run from the root of this checkout with Python 3.9 or newer. The external beam-test decoder stays in its own repository.

```sh
python3 -m venv ../mxtf-env
. ../mxtf-env/bin/activate
python3 -m pip install flatbuffers==26.12.11 pyzmq==26.4.0
git clone -b feature/mosaix-beamtest https://github.com/11kumaoka/EICTelescopeOnlineAlignment.git ../mxtf-decoder
git -C ../mxtf-decoder checkout --detach 2a58000f4da4ee95888d7214e62dd51a9fb62be0
export PYTHONPATH="$(cd ../mxtf-decoder && pwd)"
python3 -m unittest discover -s mosaix -p 'test_mxtf.py' -v
```

## Run

Start the MXTF-capable receiver first. The decoder checkout above supplies Python decoding functions only. Its original ETFB-only EventSource cannot receive encoding 3. Start this processor before sending the first TF. The example assumes a fixed 10-window interval and already synchronized counters starting at zero on all six layers.

```sh
python3 mosaix/mxtf.py --input tcp://127.0.0.1:5902 \
  --endpoint tcp://127.0.0.1:5569 --stream 12345 --count 100 \
  --windows 10 --origins 0 0 0 0 0 0
```

* Input is NestDAQ v1 with 13 parts per TF. One 24-byte TF header is followed by six pairs of a 48-byte STF header and one HBF with a 16-byte header. Each FemID 0–5 occurs once. The first HBF of each layer carries its original MXCRAW01 v2 header. Every HBF ends with a 20-byte TRIGGER whose index agrees with the STF and TF. No padding is added.
* ID gaps, duplicates, bad lengths and inconsistent DATA fail the stream. The counter origin for each FemID must refer to the same physical start. The transmitted window is (layer counter − layer origin − sequence × windows per TF) modulo 65536. Out-of-range values are rejected. This does not infer synchronization, correct clock drift or establish tile coverage. Only DATA contributes hits. Empty hit vectors are sent.
* DATA uses two ZeroMQ frames. The 32-byte big-endian header has layout >4sHBBQQQ (ETZ1, version 3, kind 1, encoding 3, stream, zero-based sequence, payload bytes). The second frame follows MosaixTimeframe.fbs. The processor waits for a matching ACK (kind 3, encoding 0, empty payload) before continuing. After count frames, EOS (kind 2, encoding 0, sequence equal to count, empty payload) also requires an ACK. ACK confirms receipt only.
* The per-TF JSON lines on stdout preserve the original heartbeat ID and hit counts by FemID. The summary goes to stderr. The default input timeout is 30 seconds and ACK timeout is 15 seconds. Failures stop the process without automatic retry. A second PULL on the same PUSH output would split traffic. Use explicit fan-out for simultaneous recording.

The local integration test used spadi-devel-full, synthetic trigger boundaries, 50 microsecond windows and an adapted EICrecon receiver. All 100 TFs and 4086 hits matched the FileSink reference. Real beam synchronization and tracking were outside this test.
