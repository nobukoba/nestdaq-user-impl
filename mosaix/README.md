Language: [English](README.md) | [日本語](README.ja.md)

# KEK PF-AR 2026-12 · MOSAIX / NestDAQ / EICrecon

MosaixReplayer × 6 → TimeFrameBuilder × 1 → MXTFB × 1 → EICrecon (MXTF / ETZ1 v3)

[Run the recorded triggers through Koki Tanaka’s C++ STFB, stock TFB, MXTFB and EICrecon](tanaka/README.md) · Mac + Docker Desktop

## December 17 at 19:32:54 with recorded triggers (9,500 intervals)

Run from the repository root on Mac or Linux. Python 3.9+ and curl fetch the [six-plane ZIP](https://drive.google.com/file/d/15JnWWmA3J06Y-7s6tap1elknSV0ZYf6B/view), verify SHA-256 and write six unmodified streams into a new directory.

```bash
python3 mosaix/run9500.py ../raw-9500
```

Expect 9,502 triggers per plane. ID 42335 starts the slice, 42336–51835 close the target intervals, and 51836 is the guard. Each interval contains 12 windows (600 µs). Keep this run separate from the 10-window demo below. Do not apply --transport.

For an existing uncompressed NestDAQ v1 FileSink file containing all 9,502 frames, check the six byte streams and count 499,817 hits. Install pyzmq and flatbuffers and place the 2a58000 EICTelescopeOnlineAlignment checkout next to this repository.

```bash
PYTHONPATH=../EICTelescopeOnlineAlignment python3 mosaix/run9500.py ../raw-9500 --sink ../mosaix.dat
```

There are 12 out-of-range empty packets in six intervals. Out-of-range hits stop the replay. Use --endpoint only with a 12-window MXTF receiver. The wire sequence is the closing ID minus 42336.

## Mac quick start

Install Git, Python 3.9+, curl, Docker Desktop and XQuartz. Start Docker Desktop and XQuartz, then paste this block into a terminal in a fresh directory. On Linux, use the [Apptainer demo](#linux-demo).

The demo downloads the [six-plane RAW sample from Google Drive](https://drive.google.com/file/d/1PH86zMENqidgD52rRgSfTCasSMS-81Sc/view), verifies SHA-256, makes replay copies, builds the software and starts nine xterms and EICrecon. **This transport test uses real hits and synthetic triggers.** Original files stay intact.

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
bash mosaix/demo-mac.sh
```

For an existing checkout of this experiment branch, run these two lines from the repository root instead.

```bash
git pull --ff-only
bash mosaix/demo-mac.sh --rebuild
```

1. Wait for the initial build and READY in the terminal. Open the [demo Web Controller](http://127.0.0.1:18080/). The containers are `mosaix-demo-daq` and `mosaix-demo-eic`, separate from the normal session on port 8080.
2. **INIT DEVICE** → 8 D-R → **INIT TASK** → 8 Rdy → **RUN**. Click **STOP** when the terminal reports `100 TF received`.
3. Expect `PASS: 100 TF, 4616 hits, EOS 100` and hit counts 526, 96, 626, 153, 237 and 2,978. Results remain in the directory printed as Output.
4. Wait for 8 Rdy → **RESET TASK** → 8 D-R → **RESET DEVICE** → 8 Idle → **END PROCESS**. Shut down with the command below. Repeat the launch command for another run or use `bash mosaix/demo-mac.sh --rebuild` after source changes.

```bash
bash mosaix/demo-mac.sh --down
```

The demo ends here. Continue only if you want to launch the components separately.

<a id="linux-demo"></a>

## Linux x86_64 + Apptainer

Start the Linux demo with the block below. Install Git, Python 3.9+, curl, Apptainer, ss and setsid. For X11, install xterm and xdg-open. Reserve TCP ports 6379, 5901, 5902, 5569 and 18080. **Execution with SIF on Linux is unverified.**

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
bash mosaix/demo-apptainer.sh
```

For an existing experiment checkout, run `git pull --ff-only` and then `bash mosaix/demo-apptainer.sh --rebuild` at the repository root. The demo uses real hits from six Google Drive files with synthetic triggers. The first run pulls `spadi-devel-full.sif` and `eic_xl.sif` and builds the DAQ and EICrecon.

1. Wait for READY, then open the [demo Web Controller](http://127.0.0.1:18080/). For a headless remote host, run `ssh -N -L 18080:127.0.0.1:18080 user@daq-host` on your local machine.
2. **INIT DEVICE** → 8 D-R → **INIT TASK** → 8 Rdy → **RUN**. Click **STOP** after `100 TF received`.
3. Check for `PASS: 100 TF, 4616 hits, EOS 100`. Wait for 8 Rdy → **RESET TASK** → 8 D-R → **RESET DEVICE** → 8 Idle → **END PROCESS**. Press Enter in the launch terminal to shut down. Logs and results remain in the printed Logs and Output directories.

Use the manual steps in B only for separate component launches. Do not run both methods at once.

<a id="manual"></a>

## Manual setup for macOS and Linux

Install Git, Python 3.9+ and curl. On Mac start Docker Desktop and XQuartz. Use Apptainer on Linux. Run the following block in a fresh directory. For an existing checkout of this branch, run `git pull --ff-only` at the repository root and start at the python3 line.

The script downloads the [six-plane RAW sample from Google Drive](https://drive.google.com/file/d/1PH86zMENqidgD52rRgSfTCasSMS-81Sc/view). The December 18 link points to the same `MOSAIX_6planes_sample_20261216.tar.gz` as the December 16 sample. It checks SHA-256 for the archive and all six files, keeping originals in `../mosaix-raw-20261216/sample_6planes/`. Only FemIDs 1 and 3 have real triggers. Replay copies use each original header and DATA from local windows 0–999 with synthetic triggers every 10 windows. This tests transport and cannot establish physical synchronization or correlations.

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
python3 mosaix/prepare_raw.py ../mosaix-raw-20261216
export INPUT="$PWD/../mosaix-raw-20261216/synthetic-trigger"
export SPADI_IMAGE=ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c
export EIC_IMAGE=eicweb/eic_xl@sha256:adfad8d3ad800b2ee3f14a6f62f3294d136ef110e04ab5644cc70ec301386527
```

If Google returns an interstitial, download the archive in your browser and use the command below. Skip it if you already saw six SHA256 OK lines.

```bash
python3 mosaix/prepare_raw.py ../mosaix-raw-20261216 --archive "$HOME/Downloads/MOSAIX_6planes_sample_20261216.tar.gz"
```

## Images for manual operation

| Role | OCI image (linux/amd64) | Docker container | Apptainer SIF |
|---|---|---|---|
| NestDAQ + daq-webctl | `ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full` | `mosaix-daq` | `spadi-devel-full.sif` |
| flatc + EICrecon | `eicweb/eic_xl` | `mosaix-eic` | `eic_xl.sif` |

### Which process replays the files?

Select **MosaixReplayer** in Web Controller. The six xterms named `MosaixReplayer-0` through `MosaixReplayer-5` correspond to `plane0.mxcr` through `plane5.mxcr`. Each runs [MosaixSTFB](MosaixSTFB.cxx) in file mode, for example `MosaixSTFB --fem-id 0 --mxcr-file /input/plane0.mxcr`. The launcher registers all six. No separate Python sender or replay process is needed. Each RUN starts at the beginning. Use six files with matching TRIGGER records.

### Which EICrecon receiver?

This adapts the readiness, RUN and EOS sequence in [Kumaoka’s MOSAIX Beam Test guide](https://docs.google.com/document/d/15EEeyG1HfL8JujpLnzjQhbRwRAMpibMvcaGkm2IRX5E/edit) to [public commit 2a58000](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/commit/2a58000f4da4ee95888d7214e62dd51a9fb62be0). No Git bundle is needed. [eicrecon.sh](eicrecon.sh) fetches the public source, applies the [MXTF adapter](convert.h) to a separate copy and builds TelescopeStreaming and MosaixParentAudit. The original checkout stays intact.

This verifies **RawTrackerHit creation**. The adapter uses `mosaix-tf-ack`, 50 µs per window, 10 windows per TF, placeholder run 0 and charge 1. It does not require the guide’s 50313e6 receiver URI `mosaix-mxtf-ack` or `active_layer_mask`. Port 8080 controls NestDAQ. Port 8081 Hit Monitoring, monitoring.root and tracking are unavailable in this setup.

**Follow A on macOS or B on Linux.** Defaults assume synthetic boundaries with 10 windows per TF.

## A · Mac (macOS) + Docker Desktop · Manual launch

Install Docker Desktop and XQuartz. Log out and back in if DISPLAY is unset after installation. Use linux/amd64 even on Apple Silicon. Wait for Docker Desktop and XQuartz to start before building.
```bash
open -a Docker
open -a XQuartz
export PATH="/opt/X11/bin:$PATH"
docker info >/dev/null
xdpyinfo >/dev/null
command -v xterm curl
bash mosaix/pull-images.sh "$SPADI_IMAGE" "$EIC_IMAGE"
bash mosaix/build-spadi.sh
DAQ_NAME=mosaix-daq DAQ_PORT=8080 bash mosaix/start-web.sh "$INPUT"
docker exec mosaix-daq valkey-cli keys '*:fair-mq-state'
```

Nine xterms and the [Web Controller](http://127.0.0.1:8080/) open on the Mac.

### Mac · Docker · EICrecon

Use the same shell after launching NestDAQ above. Build once. Run receive once per RUN and keep the terminal open while it waits for data.

```bash
docker exec mosaix-daq ls /tmp/MosaixReplayer-0.log
bash mosaix/eicrecon.sh build docker
bash mosaix/eicrecon.sh receive docker
```

In a second terminal at the checkout root, run the following. Confirm OUT matches the receiver’s `Output:` line and ready.json is present before following [Run control](#run-control).

```bash
OUT=$(ls -td ../mosaix-eic-docker/run.*/ | head -1)
echo "$OUT"
cat "$OUT/ready.json"
```

During RUN use the first line below to count received TFs. Wait for all six EOFs and the expected TF count before STOP. Once EICrecon exits, use the remaining lines to check EOS and hits. After RESET TASK, RESET DEVICE and END PROCESS, run the shutdown command in the first terminal.

```bash
wc -l "$OUT/received.jsonl"
```

**After STOP**, wait for the receiver to exit, then run:

```bash
cat "$OUT/eos.json"
python3 -c 'import json,sys; print(sum(len(json.loads(line)[4]) for line in open(sys.argv[1])))' "$OUT/received.jsonl"
```

Shutdown

```bash
bash mosaix/start-web.sh --down
```

## B · Linux x86_64 + Apptainer · Manual launch

Use Apptainer on Linux. Execution as SIF remains untested. Reserve host ports 6379, 5901, 5902, 8080 and 5569.

```bash
apptainer version
export SIF="$PWD/../kek-pf-ar-202612-sif"
mkdir -p "$SIF" mosaix/build-sif
export BUILD="$PWD/mosaix/build-sif"
export APPTAINERENV_WINDOWS=10
export APPTAINERENV_ORIGINS=0,0,0,0,0,0
export LOGS=$(mktemp -d "$PWD/../daq.XXXXXX")
test -s "$SIF/spadi-devel-full.sif" || apptainer pull "$SIF/spadi-devel-full.sif" "docker://$SPADI_IMAGE"
test -s "$SIF/eic_xl.sif" || apptainer pull "$SIF/eic_xl.sif" "docker://$EIC_IMAGE"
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
for id in web MXTFB-0 TFB-0 MosaixReplayer-{0..5}; do
  xterm -T "$id" -e tail -n 80 -F "$LOGS/$id.log" &
done
xdg-open http://127.0.0.1:8080/
```

### Linux · Apptainer · EICrecon

Use the same shell after launching NestDAQ above. Build once. Run receive once per RUN and keep the terminal open while it waits for data.

```bash
ls "$LOGS/MosaixReplayer-0.log"
bash mosaix/eicrecon.sh build apptainer
bash mosaix/eicrecon.sh receive apptainer
```

In a second terminal at the checkout root, run the following. Confirm OUT matches the receiver’s `Output:` line and ready.json is present before following [Run control](#run-control).

```bash
OUT=$(ls -td ../mosaix-eic-apptainer/run.*/ | head -1)
echo "$OUT"
cat "$OUT/ready.json"
```

During RUN use the first line below to count received TFs. Wait for all six EOFs and the expected TF count before STOP. Once EICrecon exits, use the remaining lines to check EOS and hits. After RESET TASK, RESET DEVICE and END PROCESS, run the shutdown command in the first terminal.

```bash
wc -l "$OUT/received.jsonl"
```

**After STOP**, wait for the receiver to exit, then run:

```bash
cat "$OUT/eos.json"
python3 -c 'import json,sys; print(sum(len(json.loads(line)[4]) for line in open(sys.argv[1])))' "$OUT/received.jsonl"
```

Shutdown

```bash
kill -TERM "$DAQ_PID"
wait "$DAQ_PID" || true
```

[Apptainer pull](https://apptainer.org/docs/user/latest/cli/apptainer_pull.html) · [Apptainer exec](https://apptainer.org/docs/user/latest/cli/apptainer_exec.html)

## Reading the results

**This Drive sample has 100 TFs and 4,616 hits.** For the separate December 17 synthetic-trigger sample, expect 100 lines in received.jsonl, both data_messages_emitted and eos_sequence equal to 100, and 4,086 hits. Compare other inputs with the STF count per layer. If ready.json is missing, inspect the receiver terminal and eicrecon.log before RUN. Avoid a second receiver on port 5569. Keep EICrecon running until STOP sends EOS.

## When the stock TimeFrameBuilder works

Connect all six senders before INIT TASK. Every layer must supply exactly one STF per ID in the same order and within the timeout. The launchers disable the TDC-specific delimiter check with `--enable-check-hbf false`. MXTFB checks the closing MXCR TRIGGER instead.

On macOS, run `bash mosaix/test-tfb.sh` from the checkout root. This standalone Docker test uses synthetic STFs and requires no receiver. Python 3 and pip on the host fetch a container-specific pyzmq wheel on first use.

| Input | Observed stock TFB behavior |
|---|---|
| Different layer arrival order | Waits for six STFs, then emits a 13-part TF |
| FemIDs 0,1,2,3,4,4 | Marks six STFs complete. MXTFB rejects duplicate IDs |
| 123 completes before the last STF of 122 | Emits 123 then 122. MXTFB stops on a sequence error |
| Missing layer for 124 | Drops 124 after timeout and emits 125 |

The test uses 500 ms instead of the normal 10 seconds. Completion is based on the number of connected senders. Missing final TFs cannot be detected by a subsequent sequence check. Compare each sender's STF count with the MXTFB EOS count. Missing TFs are never synthesized.

## Run control

1. Select all services and instances. Check Idle counts for MosaixReplayer (6), TFB (1) and MXTFB (1). Set RUN #.
2. Click **INIT DEVICE**, wait for eight D-R entries, click **INIT TASK**, wait for eight Rdy entries, then click **RUN**. TFB counts connected sources at task initialization.
3. Wait for all six EOF messages and the expected receiver count before **STOP**. Early STOP can leave data in flight. MXTFB sends EOS on STOP and logs `MXTFB EOS ACK` with totals. ACK confirms receipt only.
4. Click **RESET TASK**, wait for D-R, then **RESET DEVICE** to return to Idle. Restart the receiver if it exits on EOS before the next RUN. To finish, choose **END PROCESS** and use the shutdown command for your runtime.

Each layer closes its STF with the original TRIGGER. The little-endian 32-bit value at offset 4 is the timeFrameId. FemIDs are 0–5. The first HBF includes the original file header. No padding is added. Unclosed tails are not sent. For a raw byte stream, omit `--mxcr-file` and configure a FairMQ input named in per MosaixSTFB.

MXTFB checks the 13 parts, starts sequence at zero per RUN and uses ETZ1 v3 REQ/REP with file identifier MXTF. The launcher defaults `WINDOWS=10` and `ORIGINS=0,0,0,0,0,0` describe synthetic boundaries. Supply the actual fixed width and six synchronized origins for hardware. No automatic synchronization is performed. Invalid IDs, duplicate or out-of-range records and ACK failures abort processing.

For the macOS launcher, set `DAQ_PORT` to change port 8080 or `DAQ_SEVERITY=debug` for per-TF ACK logs. Headless tests can use `XTERM=0 OPEN_BROWSER=0`.

## Optional Python reference processor (separate from MosaixReplayer)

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

## Check another six-plane run

From the repo root, put one extracted run in ../raw-run (plane0_*.mxcr through plane5_*.mxcr with matching suffixes, or plane0.mxcr through plane5.mxcr). The first command reads all records without changing any files. The second is optional.

```bash
python3 mosaix/read_run.py ../raw-run
python3 mosaix/read_run.py ../raw-run --transport ../test-frames
```

Check TRIGGER counts, discontinuities and common_ids before interpreting coincidences. Equal IDs alone do not establish clock alignment. The Dec 18 morning link currently matches the Dec 16 archive (zero common IDs).

Only --transport writes new files. It retains the original header and DATA for local windows 0–999 at 50 µs, drops all other records and inserts 100 synthetic boundaries (IDs 120–219). Sparse runs need a subsequent DATA record to confirm coverage. Use a fresh destination. For the manual steps after building, use `bash mosaix/start-web.sh "$PWD/../test-frames"` on Mac or set `INPUT="$(cd ../test-frames && pwd -P)"` before the Linux Apptainer DAQ bind. The demo scripts and check_replay.py still target the pinned sample. Never use synthetic timing to identify particle tracks.
