#!/usr/bin/env bash
set -euo pipefail
export PYTHONPATH=/tmp/py
python3 -m zipfile -e /binapp/pyzmq-*.whl /tmp/py
valkey-server --bind 127.0.0.1 --dir /tmp --loadmodule /opt/spadi/lib/redistimeseries.so --daemonize yes --save ""
for i in {1..100}; do if valkey-cli ping 2>/dev/null | grep -q PONG; then break; fi; sleep .05; done
valkey-cli set run_info:run_number 1
common=(-S /opt/spadi/lib -P daq_service --network-interface lo --startup-state device-ready --severity debug --color false)
monitor=()
if [[ ${MOSAIX_MONITOR:-0} == 1 ]]; then
 python3 -B /src/tanaka/collect.py &
 collector=$!
 for i in {1..200}; do test -f /tmp/monitor-ready && break; kill -0 "$collector"; sleep .05; done
 test -f /tmp/monitor-ready
 # Keep the MXTFB output exclusive. FileSink forwards its own multipart copy.
 FileSink "${common[@]}" --service-name FileSink --id FileSink-0 \
   --path /monitor-data/mosaix.dat --multipart true --merge-msg true \
   --n-threads 1 --max-iteration 0 --channel-config \
   name=in,type=pull,method=bind,address=tcp://127.0.0.1:5904 \
   name=dqm,type=push,method=connect,address=tcp://127.0.0.1:5903 >/logs/FileSink.log 2>&1 &
 monitor=(name=decimator,type=push,method=connect,address=tcp://127.0.0.1:5904 --decimation-factor 1 --decimation-offset 0 --poll-timeout 100)
fi
TimeFrameBuilder "${common[@]}" -P metrics --metrics-uri tcp://127.0.0.1:6379/1 --service-name TFB --id TFB-0 --enable-check-hbf false --buffer-timeout 30000 --output-incomplete-tf false --channel-config name=in,type=pull,method=bind,address=tcp://127.0.0.1:5901 name=out,type=push,method=bind,address=tcp://127.0.0.1:5902 "${monitor[@]}" >/logs/TFB.log 2>&1 &
/binapp/MXTFB "${common[@]}" --service-name MXTFB --id MXTFB-0 --run9500 --windows 12 --stream-id 17193254 --ack-timeout-ms 30000 --channel-config name=in,type=pull,method=connect,address=tcp://127.0.0.1:5902 >/logs/MXTFB.log 2>&1 &
for i in {0..5}; do
 sleep 0.15
 /binapp/MosaixSTFBuilder "${common[@]}" --service-name STFB --id "STFB-$i" --fem-id "$i" --channel-config name=in,type=pull,method=bind,address=tcp://127.0.0.1:$((6100+i)) name=out,type=push,method=connect,address=tcp://127.0.0.1:5901 >"/logs/STF$i.log" 2>&1 &
done
python3 -u /src/tanaka/feed.py
if [[ -n ${collector:-} ]]; then
 wait "$collector"
 # A max-iteration stop skips PostRun (including FILETRL) in this image.
 valkey-cli publish daqctl '{"command":"change_state","value":"STOP","services":["FileSink"],"instances":["all"]}'
 for i in {1..300}; do
   if grep -q 'RUNNING ---> READY' /logs/FileSink.log; then break; fi
   sleep .05
 done
 grep -q 'RUNNING ---> READY' /logs/FileSink.log || { tail /logs/FileSink.log; exit 1; }
 python3 -B /src/tanaka/check_sink.py | tee /logs/filesink-verification.txt
fi
