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
source ./images.sh
docker info >/dev/null
check_port() {
  docker run --rm --platform linux/amd64 -p "127.0.0.1:$1:$1"  --entrypoint /bin/true "$spadi" || {
    echo "Cannot publish port $1. Check Docker and existing sessions." >&2
    return 1
  }
}
