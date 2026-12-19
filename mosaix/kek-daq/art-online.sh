#!/bin/bash
if [[ ${KOBAYASH_DAQ_OWNER:-} != /home/spadi/kobayash/run ]]; then
  export KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run
  exec bash "$0" "$@"
fi
set -euo pipefail
cd /home/spadi/kobayash
case ${1:-} in
  --live) mode=live;;
  "") mode=replay;;
  *) echo "Usage: $0 [--live]"; exit 2;;
esac
if [[ ${MOSAIX_CYCLE_CHILD:-0} != 1 ]]; then
  export MOSAIX_MONITOR_MODE="$mode"
  export MOSAIX_RUN60_ALIGNMENT=0
  if [[ $mode == live ]]; then export MOSAIX_RUN60_ALIGNMENT=1; fi
  exec python3 -B ./live-monitor.py art
fi
for p in 5957 19120; do [[ -z "$(ss -Hltn "sport = :$p")" ]] || exit 2; done
mkdir -p "$PWD/run/monitor/$mode/artemis"
r="$PWD/run/monitor/$mode/artemis/$(date +%F_%H-%M-%S)"
mkdir -m 700 "$r"
art_src="$PWD/src/artemis"
if [[ ${MOSAIX_RUN60_ALIGNMENT:-0} == 1 ]]; then
  cp -R "$PWD/src/artemis5" "$r/src"
  cp alignment/run60_mm.txt "$r/src/offsets_mm.txt"
  art_src="$r/src"
  echo "ARTEMIS: Run 60 XY offsets (25001-31500)"
fi
echo "$mode" >"$r/mode"
if [[ -n ${MOSAIX_CYCLE_NUMBER:-} ]]; then echo "$MOSAIX_CYCLE_NUMBER" >"$r/run-number"; fi
echo "$r" >run/current-art.tmp
mv run/current-art.tmp run/current-art
mkdir -p "$r/tmp/web"
if [[ $mode == live && -d "$r/src" ]]; then
  cp opt/libMosaixStore5.so "$r/tmp/libMosaixStore.so"
  touch "$r/five-planes"
else
  cp opt/libMosaixStore.so "$r/tmp/"
fi
cp "$art_src"/web/{monitor,planes}.html "$r/tmp/web/"
cp "$art_src"/web/index.html "$r/tmp/web/view.html"
touch "$r/tmp/hits.bin"
echo "ARTEMIS $r"
if [[ $mode == live ]]; then export MOSAIX_ART_LIVE=1; else unset MOSAIX_ART_LIVE; fi
python3 -B ./monitor-http.py 5957 "$$" &
monitor_pid=$!
sleep 0.3
kill -0 "$monitor_pid" || { echo 'Failed to start external monitor' >&2; exit 1; }
echo "Web monitor http://daq-host:5957/tracks/monitor.html?view=tracks"
exec apptainer exec --bind "$art_src:/src:ro,$r:/monitor-data,$r:/stream,$r/tmp:/tmp" --pwd /src ~/kek-2026ARTBL11/containers/spadi-devel-full.sif bash -c '
source /opt/spadi/spadi-setup.sh
set -e
export OPENBLAS_NUM_THREADS=1
PYTHONPATH=/home/spadi/kobayash/opt/python python3 -B collect.py >/stream/collect.log 2>&1 &
collector=$!
python3 -B tracks.py >/stream/track.log 2>&1 &
tracker=$!
trap "kill $collector $tracker 2>/dev/null || true" EXIT
for i in {1..80}; do [[ -e /tmp/monitor-ready ]] && break; sleep .1; done
test -e /tmp/monitor-ready
artemis -l -b ArtemisOnline.C
'
