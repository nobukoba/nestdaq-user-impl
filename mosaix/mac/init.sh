#!/bin/bash
source "$(dirname "$0")/session.sh"
require_daq
docker exec "$name" valkey-cli set run_info:run_number "$RUN"
launch() {
  local id=$1
  shift
  docker exec -d "$name" bash -lc 'exec "$@" >"/tmp/$0.log" 2>&1' "$id" "$@"
}
launch web daq-webctl --http-uri http://0.0.0.0:8080
url="http://127.0.0.1:$port/"
docker exec "$name" bash -ec '
  for i in {1..50}; do
    if curl -fs http://127.0.0.1:8080/ >/dev/null; then exit 0; fi
    sleep .2
  done
  curl -fsS http://127.0.0.1:8080/ >/dev/null'
echo "DAQ Controller  $url"
echo "Run $RUN   Next: ./run-replay.sh"
