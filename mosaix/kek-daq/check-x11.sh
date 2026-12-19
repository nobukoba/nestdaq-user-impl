#!/bin/bash
set -eu
cd /home/spadi/kobayash
if [[ -z ${APPTAINER_CONTAINER:-} ]]; then where=host; else where=Apptainer; fi
echo "$where: DISPLAY=${DISPLAY:-unset}"
if [[ -z ${DISPLAY:-} ]]; then
  echo "No X11 display. Check the local X server and reconnect with SSH X11 forwarding. Do not copy DISPLAY from another session." >&2
  exit 1
fi
timeout 8 python3 - <<'PY'
import ctypes as c
x = c.CDLL("libX11.so.6")
x.XOpenDisplay.restype = c.c_void_p
d = x.XOpenDisplay(None)
if not d:
    raise SystemExit("Cannot open X11 display. Check SSH forwarding and X11 authorization.")
x.XCloseDisplay(c.c_void_p(d))
print("X11 OK")
PY
if [[ $where == host ]]; then exec ./container.sh ./check-x11.sh; fi
