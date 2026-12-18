import json
import struct
import subprocess
import time
from pathlib import Path

import zmq


def wait_for(log, marker):
    deadline = time.monotonic() + 15
    while time.monotonic() < deadline:
        if log.exists():
            text = log.read_text(errors="replace")
            if marker in text:
                return text
        time.sleep(0.05)
    raise TimeoutError(marker)


log = Path("/tmp/tlog")
wait_for(log, "CONNECTING ---> DEVICE READY")
ctx = zmq.Context()
senders = []
for _ in range(6):
    s = ctx.socket(zmq.PUSH)
    s.immediate = 1
    s.connect("tcp://127.0.0.1:5901")
    senders.append(s)
rx = ctx.socket(zmq.PULL)
rx.connect("tcp://127.0.0.1:5902")
assert all(s.poll(5000, zmq.POLLOUT) for s in senders)
time.sleep(0.3)
subprocess.run(
    [
        "valkey-cli",
        "publish",
        "daqctl",
        json.dumps(
            {
                "command": "change_state",
                "value": "RUN",
                "services": ["TFB"],
                "instances": ["all"],
            }
        ),
    ],
    check=True,
)
assert "number of source = 6" in wait_for(log, "READY ---> RUNNING")


def send(i, idx, fem=None):
    f = i if fem is None else fem
    a = struct.pack("<8sIHHIIIIQQ", b"SUBTIME", 84, 48, 0, idx, 0, f, 1, 0, 0)
    b = struct.pack("<8sIHHHHIQI", b"HRTBEAT", 36, 16, 0, 2, 0, idx, 0, 0)
    senders[i].send_multipart([a, b])


def get(idx, expected):
    assert rx.poll(2000), idx
    p = rx.recv_multipart()
    ids = [struct.unpack_from("<I", x, 24)[0] for x in p[1::2]]
    actual = struct.unpack("<8sIHHII", p[0])
    print("TF", actual, "FemIDs", ids, flush=True)
    assert actual == (b"TIMEFRM\0", 528, 24, 0, idx, 6), actual
    assert sorted(ids) == expected and len(p) == 13


full = list(range(6))
for i in [2, 0, 4, 5, 3]:
    send(i, 120)
assert not rx.poll(60)
send(1, 120)
get(120, full)
for i in full:
    send(i, 121, 4 if i == 5 else i)
get(121, [0, 1, 2, 3, 4, 4])
for i in full[:-1]:
    send(i, 122)
for i in full:
    send(i, 123)
get(123, full)
send(5, 122)
get(122, full)
for i in full[:-1]:
    send(i, 124)
assert not rx.poll(900)
for i in full:
    send(i, 125)
get(125, full)
assert not rx.poll(100)
print(
    "Stock TFB behavior reproduced. Duplicate FemIDs and reordered TFs require downstream validation."
)
