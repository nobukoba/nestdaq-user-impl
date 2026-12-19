"""Dedicated FileSink DQM drain for the bounded 9500-TF replay."""
import struct
from pathlib import Path
import zmq, os, itertools
live=bool(os.getenv("MOSAIX_ART_LIVE"))


def capture(sock, output):
    expected=None if live else 42335
    for _ in (itertools.count() if live else range(9502)):
        parts = sock.recv_multipart()
        if len(parts) != 11 or len(parts[0]) != 24:
            raise ValueError(f"bad multipart at {expected}")
        magic, size, header, tid, count = struct.unpack("<8sIIII", parts[0])
        if expected is None: expected=tid
        if (magic, size, header, tid, count) != (
                b"TIMEFRM\0", sum(map(len, parts)), 24, expected, 5):
            raise ValueError(f"expected TF {expected}, received {tid}")
        if any(len(s) != 48 or len(h) < 36 or
               struct.unpack_from("<I", s, 8)[0] != 48 + len(h)
               for s, h in zip(parts[1::2], parts[2::2])):
            raise ValueError(f"bad STF/HBF boundary at {expected}")
        output.write(b"".join(parts))
        expected=(expected+1) % (1<<32)
        if live or (expected-1) % 32 == 0:
            output.flush()
    output.flush()


if __name__ == "__main__":
    with zmq.Context() as ctx, ctx.socket(zmq.PULL) as sock:
        sock.rcvhwm = 10000
        sock.rcvtimeo = -1 if live else 600000
        sock.bind("tcp://127.0.0.1:19120")
        with open("/monitor-data/stream.tf", "xb", buffering=1024*1024) as out:
            Path("/tmp/monitor-ready").touch()
            capture(sock, out)
