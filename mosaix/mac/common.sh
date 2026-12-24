set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd -P)
cd "$here"
source ./settings.sh
case "$INPUT" in
  sample) RUN=1 ;;
  drive|run|planes|files) [[ "$RUN" =~ ^[1-9][0-9]{0,5}$ ]] || { echo "settings.sh: use RUN=60 without leading zeros"; exit 2; } ;;
  *) echo 'settings.sh: INPUT=drive, run, files, sample or planes' >&2; exit 2 ;;
esac
source ./inputs.sh
root=${WORK_DIR:-$here/work}
mkdir -p "$root"
root=$(cd "$root" && pwd -P)
python3 -c 'import sys; sys.exit("Python 3.9+ required") if sys.version_info < (3,9) else None'
docker info >/dev/null
check_port() {
  python3 - "$1" <<'PY'
import socket, sys
port=int(sys.argv[1])
with socket.socket() as sock:
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        sock.bind(('127.0.0.1', port))
    except OSError:
        raise SystemExit(f'Port {port} is busy. Check existing sessions.')
PY
}
