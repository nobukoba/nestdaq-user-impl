# MOSAIX NestDAQ to MXTF processor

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
