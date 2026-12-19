#!/bin/bash
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
umask 077
d=run/web-private
mkdir -p -m700 "$d"
if [[ ! -e $d/server.crt && ! -e $d/server.key ]];then
 openssl req -x509 -newkey rsa:3072 -nodes -days 365 -subj '/CN=daq-host' -addext 'subjectAltName=DNS:daq-host,DNS:daq-host.example.org,IP:192.0.2.10' -addext 'basicConstraints=critical,CA:FALSE' -addext 'extendedKeyUsage=serverAuth' -keyout "$d/server.key" -out "$d/server.crt"
fi
openssl x509 -in "$d/server.crt" -checkend 0 -noout
export KOBAYASH_DAQ_OWNER=/home/spadi/kobayash/run
export PYTHONPATH="$PWD/opt/https-python"
exec python3 -B web-https.py "${1:-18083}" "${2:-18086}"
