# Keep the original logical layer IDs even if a middle plane is absent.
files=()
layers=()
mask=0
if [[ $INPUT == drive ]]; then
  files=("$ZIP0" "$ZIP1" "$ZIP2" "$ZIP3" "$ZIP4" "$ZIP5")
elif [[ $INPUT == files ]]; then
  files=("${MXCR0-}" "${MXCR1-}" "${MXCR2-}" "${MXCR3-}" "${MXCR4-}" "${MXCR5-}")
fi
for i in {0..5}; do
  case "$INPUT" in
    drive|files) [[ -n ${files[i]} ]] || continue ;;
    run) files[i]=$(printf '%s/0%d/run%06d.mxcr' "$RAW_DIR" "$i" "$RUN") ;;
    planes) files[i]="$RAW_DIR/plane$i.mxcr" ;;
    sample) files[i]="$HOME/mosaix/raw9500/plane$i.mxcr" ;;
  esac
  layers+=("$i")
  mask=$((mask | (1 << i)))
done
count=${#layers[@]}
(( count >= 5 )) || { echo "Select 5 or 6 MXCR files in settings.sh" >&2; exit 2; }
drive_input() {
  local options=()
  if [[ -n $START || -n $FRAMES ]]; then
    options=(--start "$START" --frames "$FRAMES")
  fi
  python3 -B drive.py "$RUN" "${files[@]}" "${options[@]+"${options[@]}"}" "$@"
}
check_files() {
  local i j
  for i in "${layers[@]}"; do
    [[ -f ${files[i]} && -r ${files[i]} && -s ${files[i]} ]] || {
      echo "Missing or empty L$i: ${files[i]}" >&2; return 1;
    }
    if [[ $INPUT == files && ${files[i]##*/} =~ ^run([0-9]{6})[.]mxcr$ ]]; then
      if (( 10#${BASH_REMATCH[1]} != RUN )); then
        echo "Run mismatch: RUN=$RUN but L$i is ${files[i]}" >&2; return 1
      fi
    fi
    for j in "${layers[@]}"; do
      [[ $j != "$i" ]] || break
      if [[ ${files[i]} -ef ${files[j]} ]]; then
        echo "Duplicate MXCR for L$j and L$i" >&2; return 1
      fi
    done
    echo "L$i  ${files[i]}"
  done
}
