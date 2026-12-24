#!/bin/bash
# EICrecon and the monitor share one container. Keep serving the final snapshot.
set -eu
mkdir -p /tmp/web/visualization /tmp/web/external
cp -R /work/visualization/mosaix /tmp/web/visualization/
ln -s /work/external/jsroot-7.10.1 /tmp/web/external/jsroot-7.10.1
server=/tmp/web/visualization/mosaix/server.py
# Listen inside the container only. Docker publishes on Mac loopback.
sed -i 's/("127.0.0.1", args.port)/("0.0.0.0", args.port)/;s/else "127.0.0.1"/else "0.0.0.0"/' "$server"
python3 -Bu "$server" --snapshots /data/snapshots --port 8081 >/data/web.log 2>&1 &
web=$!
status=0
bash /receiver.sh "$1" >/data/eic.log 2>&1 || status=$?
echo "$status" >/data/exit-status.tmp
mv /data/exit-status.tmp /data/exit-status
if [[ $status != 0 ]]; then exit "$status"; fi
wait "$web"
