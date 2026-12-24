# Automatic Web Controller transitions for unattended replay.
transition() {
  local command=$1 state=$2
  echo "$command → $state"
  docker exec "$DAQ_NAME" valkey-cli publish daqctl \
    "{\"command\":\"change_state\",\"value\":\"$command\",\"services\":[\"all\"],\"instances\":[\"all\"]}" >/dev/null
  docker exec "$DAQ_NAME" bash -c '
    for i in {1..600}; do
      ready=0
      for f in /tmp/{MXTFB-0,TFB-0,MosaixReplayer-*}.log; do
        last=$(grep -F "Plugin state : " "$f" | tail -1)
        case "${last##*state : }" in
          ERROR) tail -30 "$f"; exit 1 ;;
          "$1") ready=$((ready+1)) ;;
        esac
      done
      [[ $ready != "$2" ]] || exit 0
      sleep .2
    done
    echo "Timed out waiting for $1" >&2
    exit 1' wait-state "$state" "${#devices[@]}"
}
