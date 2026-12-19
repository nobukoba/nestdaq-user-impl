#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/env.sh"
service="$1"; shift
if ! command -v xterm >/dev/null; then echo 'xterm is required (DISPLAY must be forwarded into spadi-devel-full)' >&2; exit 127; fi
mkdir -p "$RUN_DIR/logs"
stamp="$(date +%Y%m%d_%H%M%S)"
printf -v args_q '%q ' "$@"
printf -v service_q '%q' "$service"
xterm -T "$service" -e bash -c "cd '$KOBAYASH_DIR'; exec ./start_device.sh $service_q $args_q" \
  >"$RUN_DIR/logs/${service}_${stamp}.launcher.log" 2>&1 &
echo "$service xterm pid=$!"
