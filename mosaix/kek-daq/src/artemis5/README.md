Language: [English](README.md) | [日本語](README.ja.md)

# MOSAIX handoff — ARTEMIS, JSROOT and EICrecon reception

Check out `feature/mosaix-artemis-online`. For the integrated monitor, run the build and download commands below, then substitute `bash mosaix/tanaka/online.sh ../raw-9500` for the last command. No XQuartz is needed. The default run.sh tests reception alone.

To capture snapshots, run `MOSAIX_RECORD=1 bash mosaix/tanaka/online.sh ../raw-9500`. Once complete, open [browser replay](http://127.0.0.1:5958/tracks/monitor.html?replay=1) on the Docker host. Use screen recording to create a movie. Remove only your own replay container with `docker rm -f mosaix-jsroot-replay`.

Check filesink-verification.txt for 241,098,340 matching bytes, verification.txt for 499,817 raw hits and Tracks.root.json for 410 lines and 2,460 centroids. The 3D fit runs independently of EICrecon. This branch verifies parent reception. Full TrackerHit reconstruction and ACTS are separate work. Keep TFB out exclusive to MXTFB. If updates stall, inspect FileSink.log, TFB.log, stream.tf growth and free disk space before retrying.

## Six-plane replay with Koki Tanaka’s MOSAIX STFB

On macOS use Docker Desktop with linux/amd64 support, Git, patch, Python 3 with pip, curl and shasum. From the root of the checkout containing this change, run the following commands.

```bash
bash mosaix/tanaka/build.sh
python3 mosaix/run9500.py ../raw-9500
bash mosaix/tanaka/run.sh ../raw-9500
```

The download is the Dec 17, 19:32:54 recorded-trigger slice. Skip the download if you already have plane0.mxcr through plane5.mxcr in the input directory. Repeat the last command for another run. Rebuild after source changes. The [images](images.sh) are pinned. TANAKA_REPO and EIC_REPO can point to local Git checkouts containing the pinned commits. Builds live under mosaix/build/tanaka.* and each run writes logs under mosaix/build/test9500.*. The test runs in dedicated containers without publishing ports. It issues the RunControl RUN command automatically and finishes at the guard trigger.

## Data path

1. feed.py replays unchanged MXCR chunks through six PUSH sockets. Each C++ MosaixSTFBuilder calls MxcrParser and MosaixSTFSplitter from HandleData. The build applies [the patch](stfb.patch) to a copy of [Koki Tanaka’s sources](https://github.com/kokircnp/MosaixSTFBuilder/tree/9513af8661586d9d3cb7ecba7349fa76535da1f5).
2. The original splitter requires ID 1 first, uses opening ID minus one, skips backward DATA and omits status, heartbeat and file headers. The integration accepts an arbitrary initial ID, checks continuity, includes the closing TRIGGER and uses its ID. It preserves records in arrival order, adds the original MXCR header to the first STF and wraps each payload in a 16-byte HBF header without padding.
3. Stock SPADI TimeFrameBuilder runs with the TDC-specific HBF check disabled. MXTFB validates 13 parts, six distinct FemIDs, lengths, TF/STF/closing IDs and the 12-window interval for every plane.
4. MXTFB --run9500 --windows 12 uses 42335 to initialize IWC per plane, maps closing IDs 42336–51835 to sequences 0–9499, and emits EOS at guard 51836. Out-of-window empty DATA are counted. Out-of-window hits fail the run. The normal 10-window demo uses separate settings.
5. ETZ1 v3 carries MXTF FlatBuffers to [Kumaoka’s TelescopeZmqEventSource](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/tree/2a58000f4da4ee95888d7214e62dd51a9fb62be0) built with the 12-window compatibility code. MosaixParentAudit writes received.jsonl.

## Verification

Check MXTFB.log for EOS ACK and eos.json for 9500 data messages. verify.py compares every parent sequence, start time and hit multiset (cell ID, signal, relative time) against a separate decode of the six input files. Expect the following result.

```text
MATCH 9500 parent timeslices, 499817 RawTrackerHits [60467, 7865, 70750, 13417, 21584, 325734]
```

TimesliceSource and TimesliceMap1 each finish 9500 parents. JANA reports zero physical events because this test stops at parent timeslices. It uses nominal 50 µs windows and development cell IDs. It does not test physics trigger unfolding, ACTS tracking or sustained hardware throughput. The replayer throttles batches using ACKs.

## ARTEMIS Web monitor on macOS with Docker Desktop

After building and obtaining the RAW files above, use this command in place of run.sh from the repository root.

```bash
bash mosaix/tanaka/online.sh ../raw-9500
```

If automatic launch fails, open the [combined JSROOT view](http://127.0.0.1:5957/tracks/monitor.html?view=tracks) on this Mac. The final display stays available after replay. Stop and remove the monitor before starting another replay.

```bash
docker rm -f mosaix-jsroot-dqm
```

- ARTEMIS in spadi-devel-full runs [Online.C](Online.C) with a read-only THttpServer published on host loopback only. No X11 is required.
- TFB out stays exclusive to MXTFB → EICrecon. The standard TFB decimator sends every TF to FileSink in (5904). FileSink writes uncompressed mosaix.dat and forwards multipart copies through dqm (PUSH → PULL, 5903) to the [collector](collect.py). After 9502 messages including guards, the isolated controller sends STOP to FileSink. A max-iteration stop skips the trailer in this image. check_sink.py verifies both 304-byte wrappers and compares all payload bytes with DQM. ARTEMIS follows complete frames in a new build/monitor.*/stream.tf file (about 482 MB including mosaix.dat). Closing the browser leaves the collector running. A stalled collector or full disk can block TFB output. Use this setup only for the bounded 9500-TF test.
- The display accumulates IDs 42336–51835. Plane rates use unmasked hits divided by nominal acquisition time (600 µs per TF). Each bin covers 8 × 8 pixels in provisional coordinates. Grey tiles have no in-window DATA. White bins inside active tiles have zero hits. Idle indicates no update for two seconds. Complete indicates receipt of the guard. On a decoding error the last valid distribution remains visible with the error. Check the terminal separately for EICrecon verification.
- To test decoding and HTTP JSON production with a saved uncompressed FileSink on macOS without listening on a port, run the following command.

```bash
root -l -b -q 'mosaix/tanaka/Online.C("../run9500/mosaix.dat",true)'
```


### 3D track candidates

The combined page uses JSROOT for both Overview and Tracks. Their TF counters update independently during replay. TrackView.h builds a TCanvas with TH3D, TPolyMarker3D and TPolyLine3D from tracks.py results. Drag to rotate, scroll to zoom, and select the interval and candidate. The [legacy view](http://127.0.0.1:5957/tracks/view.html) remains available. Store.cxx builds inside the image. The art::v1::TStreamingEventStore subclass uses IsOnline=1, Process and GetTimeFrame with a custom complete-frame TDataSource and MOSAIX GetHeartBeatFrame override. It bypasses Redis discovery and the default SUB input.
tracks.py fits live hits independently of EICrecon. The provisional offsets come from the first half. The mask uses pixels with at least 100 hits in this entire run and P5 GTA 2 and 11. Plane order 1,0,2,3,4,5. Use ±1 window around P0, 200 µm maximum residual for five and six planes and 300 µm P5 extrapolation. Deduplication can revise candidates during replay. Expect 210 first-half and 200 second-half candidates in build/monitor.*/tracks.json.

The 3D tile grid is enabled by default. Uncheck the tile boundaries option to hide it. Planes and centroids share the same XY translation, without rotation.
