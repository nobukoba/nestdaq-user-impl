#!/usr/bin/env bash
KOBAYASH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN_DIR="${KOBAYASH_RUN_DIR:-$KOBAYASH_DIR/run}"
REDIS_PORT=16381
REDIS_URI="tcp://127.0.0.1:$REDIS_PORT"
WEB_PORT=18083
WEB_BACKEND_PORT=18086
DAQ_WEB_URL="http://127.0.0.1:$WEB_BACKEND_PORT"
check_valkey() {
  local pid
  pid=$(cat "$RUN_DIR/pids/valkey.pid") || return 1
  [[ "$pid" =~ ^[0-9]+$ ]] && valkey-cli -p "$REDIS_PORT" INFO server | tr -d '\r' | grep -Fx "process_id:$pid" >/dev/null
}
CONTAINER_NAME="${KOBAYASH_CONTAINER_NAME:-spadi-devel-full}"
NESTDAQ_PREFIX="${NESTDAQ_PREFIX:-/opt/spadi}"
USER_IMPL_PREFIX="${USER_IMPL_PREFIX:-$KOBAYASH_DIR/opt}"
BIN_DIR="${KOBAYASH_BIN_DIR:-$USER_IMPL_PREFIX/bin}"
PLUGIN_DIR="${NESTDAQ_PREFIX}/lib"
