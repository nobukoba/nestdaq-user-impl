#!/usr/bin/env bash
# Disposable network namespace. Never publish test commands to a running DAQ.
set -euo pipefail
cd "$(dirname "$0")"
image=${SPADI_IMAGE:-ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c}
mkdir -p build
wheel=pyzmq-26.4.0-cp39-cp39-manylinux_2_12_x86_64.manylinux2010_x86_64.whl
if [[ ! -f build/$wheel ]]; then
  python3 -m pip download --only-binary=:all: --platform manylinux2014_x86_64 --python-version 39 --abi cp39 --no-deps -d build pyzmq==26.4.0
fi
docker run --rm --platform linux/amd64 --entrypoint bash -v "$PWD:/src:ro" -w /src "$image" -lc '
  set -eu
  echo "9434540f333332224ecb02ee6278b6c6f11ea1266b48526e73c903119b2f420f  build/$1" | sha256sum -c -
  export PYTHONPATH=/tmp/py
  python3 -m zipfile -e "build/$1" /tmp/py
  valkey-server --bind 127.0.0.1 --dir /tmp --loadmodule /opt/spadi/lib/redistimeseries.so --daemonize yes --save ""
  for i in {1..100}; do if valkey-cli ping 2>/dev/null | grep -q PONG; then break; fi; sleep .05; done
  valkey-cli set run_info:run_number 1
  TimeFrameBuilder -S /opt/spadi/lib -P daq_service -P metrics --network-interface lo \
    --service-name TFB --id TFB-0 --startup-state device-ready --metrics-uri tcp://127.0.0.1:6379/1 \
    --severity debug --color false --enable-check-hbf false --buffer-timeout 500 --output-incomplete-tf false \
    --channel-config name=in,type=pull,method=bind,address=tcp://127.0.0.1:5901 name=out,type=push,method=bind,address=tcp://127.0.0.1:5902 >/tmp/tlog 2>&1 &
  python3 -B probe_tfb.py || { tail -40 /tmp/tlog; exit 1; }
  grep "TFB Timeout: TF ID: 124" /tmp/tlog
' bash "$wheel"
