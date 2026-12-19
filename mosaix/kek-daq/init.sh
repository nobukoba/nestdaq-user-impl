#!/usr/bin/env bash
if [[ ${KOBAYASH_DAQ_OWNER:-} != /home/spadi/kobayash/run ]]; then
  export KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run
  exec bash "$0" "$@"
fi
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/env.sh"
mkdir -p "$RUN_DIR"/{logs,data,pids}
for cmd in valkey-server valkey-cli daq-webctl ss; do command -v "$cmd" >/dev/null; done
for port in "$REDIS_PORT" "$WEB_PORT" "$WEB_BACKEND_PORT"; do
  used=$(ss -H -ltn "sport = :$port")
  [[ -z "$used" ]] || { echo "Port $port already in use" >&2; exit 1; }
done
valkey-server --loadmodule /opt/spadi/lib/redistimeseries.so --bind 127.0.0.1 --port "$REDIS_PORT" --dir "$RUN_DIR" --save "" --notify-keyspace-events KEA --dbfilename kobayash-16381.rdb >"$RUN_DIR/logs/valkey.log" 2>&1 &
vpid=$!
echo "$vpid" > "$RUN_DIR/pids/valkey.pid"
trap 'kill "$vpid" 2>/dev/null || true' EXIT
for i in {1..50}; do check_valkey 2>/dev/null && break; sleep .1; done
check_valkey
mkdir -p "$RUN_DIR/data"
out="$RUN_DIR/logs/daq-$(date +%F_%H-%M-%S)"
mkdir -m 700 "$out"
echo "$out" > "$RUN_DIR/current-daq"
number=$(python3 -B "$KOBAYASH_DIR/numbering.py" --save)
valkey-cli -p "$REDIS_PORT" SET run_info:run_number "$number"
echo "$number" > "$out/initial-run-number"
echo "Next Run: $number"
daq-webctl --redis-uri "$REDIS_URI" --http-uri "$DAQ_WEB_URL" --threads 1 >"$RUN_DIR/logs/daq-webctl.log" 2>&1 &
wpid=$!
echo "$wpid" > "$RUN_DIR/pids/daq-webctl.pid"
for i in {1..50}; do
  if ss -Hltnp "sport = :$WEB_BACKEND_PORT" | grep -F "pid=$wpid," >/dev/null; then
    # Keep the original HTTP endpoint on loopback. Serve HTTPS on every IPv4 interface.
    "$KOBAYASH_DIR/web-https.sh" "$WEB_PORT" "$WEB_BACKEND_PORT" >"$RUN_DIR/logs/web-https.log" 2>&1 &
    tls_pid=$!
    echo "$tls_pid" >"$RUN_DIR/pids/web-https.pid"
    trap 'kill "$tls_pid" "$wpid" "$vpid" 2>/dev/null || true' EXIT
    for attempt in {1..80}; do
      if ! kill -0 "$tls_pid" 2>/dev/null;then break;fi
      if grep -q '^https://daq-host:' "$RUN_DIR/logs/web-https.log" &&
         curl --noproxy '*' --max-time 2 -fsS --cacert "$KOBAYASH_DIR/run/web-private/server.crt" \
           --resolve "daq-host:$WEB_PORT:127.0.0.1" \
           "https://daq-host:$WEB_PORT/daq-webctl.html" -o /dev/null;then
        trap - EXIT
        echo "https://daq-host:$WEB_PORT/daq-webctl.html"
        exit 0
      fi
      sleep .1
    done
    echo "HTTPS startup failed. Check $RUN_DIR/logs/web-https.log" >&2
    exit 1
  fi
  sleep .1
done
kill "$wpid" 2>/dev/null || true
echo "Check $RUN_DIR/logs/daq-webctl.log" >&2
exit 1
