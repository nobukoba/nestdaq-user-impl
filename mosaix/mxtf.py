"""NestDAQ v1 PULL -> six MOSAIX layers -> MXTF REQ. Fixed calibrated window ranges."""

import argparse
import io
import json
import struct
import sys
from collections import Counter

import flatbuffers
import zmq
from mosaixReplayer.mxcr import decode_payload, uta_to_gta

FILE_HEADER = struct.Struct("<8sHHII")
DATA_HEADER = struct.Struct("<4H5I")


def read_exact(source, size):
    data = source.read(size)
    if len(data) != size:
        raise ValueError(f"truncated MXCR record at byte {source.tell() - len(data)}")
    return data


def read_header(source):
    prefix = read_exact(source, FILE_HEADER.size)
    magic, version, header_size, _, metadata_size = FILE_HEADER.unpack(prefix)
    if magic != b"MXCRAW01" or version != 2 or header_size != 48 + metadata_size:
        raise ValueError("expected the observed MXCRAW01 version 2 header")
    rest = read_exact(source, header_size - len(prefix))
    metadata = json.loads(rest[48 - len(prefix) :])
    if metadata.get("schema") != "mxcr-metadata-v1":
        raise ValueError("unexpected MXCR metadata schema")
    return prefix + rest


FIXED = {2: 20, 3: 16}


def records(source):
    """Yield (file offset, type, original bytes) after the file header."""
    while prefix := source.read(4):
        offset = source.tell() - len(prefix)
        if len(prefix) != 4:
            raise ValueError(f"truncated record prefix at byte {offset}")
        tag, field = struct.unpack("<HH", prefix)
        if tag in (1, 4):
            size = DATA_HEADER.size + 2 * field
        elif tag in FIXED:
            size = FIXED[tag]
        else:
            raise ValueError(f"unknown MXCR type {tag:#x} at byte {offset}")
        yield offset, tag, prefix + read_exact(source, size - 4)


TF = struct.Struct("<8sIHHII")
STF = struct.Struct("<8sIHHIIIIQQ")
HBF = struct.Struct("<8sIHH")
MAX = 64 * 1024 * 1024


def fmt(n):
    return f"0x{n:08X}"


def heartbeat_id(hbf):
    # No ID field in the standard 16-byte HBF header. Last record is 20 bytes.
    if len(hbf) < 36 or HBF.unpack_from(hbf) != (b"HRTBEAT\0", len(hbf), 16, 0):
        raise ValueError("invalid HBF header")
    if hbf[-20:-18] != b"\x02\x00":
        raise ValueError("no closing TRIGGER")
    return struct.unpack_from("<I", hbf, len(hbf) - 16)[0]


def read_tf(stream):
    """Read one complete, flat TF. Validate each original MXCR record boundary."""
    head = read_exact(stream, TF.size)
    magic, size, hlen, status, ident, count = TF.unpack(head)
    if (magic, hlen, status, count) != (b"TIMEFRM\0", 24, 0, 6):
        raise ValueError("not a complete six-plane TF")
    payloads = {}
    consumed = 24
    for _ in range(count):
        m, n, h, t, i, _, f, k, _, _ = STF.unpack(read_exact(stream, 48))
        if (
            (m, h, t, i, k) != (b"SUBTIME\0", 48, 0, ident, 1)
            or f not in range(6)
            or f in payloads
        ):
            raise ValueError("bad STF header, duplicate femId or ID mismatch")
        if not 84 <= n <= min(size - consumed, MAX):
            raise ValueError("bad STF length")
        hbf = read_exact(stream, n - 48)
        if heartbeat_id(hbf) != ident:
            raise ValueError("heartbeat ID mismatch")
        body = hbf[16:]
        src = io.BytesIO(body)
        if body.startswith(b"MXCRAW01"):
            read_header(src)
        triggers = 0
        for _, tag, _ in records(src):
            if triggers:
                raise ValueError("data after boundary")
            triggers += int(tag == 2)
        if triggers != 1:
            raise ValueError("missing TRIGGER")
        payloads[f] = body
        consumed += n
    if consumed != size:
        raise ValueError("TF length mismatch")
    return ident, payloads


header = struct.Struct(">4sHBBQQQ")


def serialize(seq, hits):
    b = flatbuffers.Builder(1024)
    b.StartVector(12, len(hits), 4)
    for layer, tile, col, row, w in reversed(hits):
        if not (
            0 <= layer < 6
            and 0 <= tile < 12
            and 0 <= col < 156
            and 0 <= row < 444
            and 0 <= w < 2**32
        ):
            raise ValueError("invalid MXTF hit")
        b.Prep(4, 12)
        b.PrependUint32(w)
        b.Pad(2)
        b.PrependUint16(row)
        b.PrependUint16(col)
        b.PrependUint8(tile)
        b.PrependUint8(layer)
    v = b.EndVector()
    b.StartObject(2)
    b.PrependUOffsetTRelativeSlot(1, v, 0)
    b.PrependUint64Slot(0, seq, None)
    b.Finish(b.EndObject(), file_identifier=b"MXTF")
    return bytes(b.Output())


def replay(data, endpoint, stream, on_ack=None):
    with zmq.Context() as ctx, ctx.socket(zmq.REQ) as s:
        s.linger = 0
        s.sndtimeo = s.rcvtimeo = 15000
        s.connect(endpoint)

        def send(i, kind, body):
            s.send_multipart(
                [
                    header.pack(
                        b"ETZ1", 3, kind, 3 if kind == 1 else 0, stream, i, len(body)
                    ),
                    body,
                ]
            )
            if s.recv_multipart() != [header.pack(b"ETZ1", 3, 3, 0, stream, i, 0), b""]:
                raise ValueError(f"invalid ACK for sequence {i}")

        count = total = 0
        for i, h in enumerate(data):
            send(i, 1, serialize(i, h))
            count += 1
            total += len(h)
            if on_ack:
                on_ack(i, h)
        send(count, 2, b"")
        print(f"{count} DATA ACK, EOS ACK, {total} hits", file=sys.stderr)


class Processor:
    def __init__(self, starts, width):
        if (
            len(starts) != 6
            or not all(0 <= x < 65536 for x in starts)
            or not 1 <= width <= 65536
        ):
            raise ValueError("need six uint16 origins and 1..65536 windows/TF")
        self.starts, self.width = starts, width
        self.previous = None
        self.tiles = {}
        self.seq = 0

    def convert(self, parts):
        if len(parts) != 13 or len(parts[0]) != 24:
            raise ValueError("expected one TF header plus six STF/HBF pairs")
        for stf, hbf in zip(parts[1::2], parts[2::2]):
            if (
                len(stf) != STF.size
                or len(hbf) < HBF.size
                or STF.unpack(stf)[1] != len(stf) + len(hbf)
                or HBF.unpack_from(hbf)[1] != len(hbf)
            ):
                raise ValueError("invalid multipart lengths")
        src = io.BytesIO(b"".join(parts))
        ident, planes = read_tf(src)
        if src.read(1):
            raise ValueError("trailing bytes")
        if self.previous is not None and ident != (self.previous + 1) % 2**32:
            raise ValueError(f"nonconsecutive heartbeat ID {fmt(ident)}")
        tiles = dict(self.tiles)
        hits = []
        for layer, body in sorted(planes.items()):
            data = io.BytesIO(body)
            if self.seq == 0:
                meta = json.loads(read_header(data)[48:])
                tiles[layer] = {uta_to_gta(*json.loads(v[3:])) for v in meta["tiles"]}
            elif body.startswith(b"MXCRAW01"):
                raise ValueError("unexpected new run header")
            origin = (self.starts[layer] + self.seq * self.width) % 65536
            seen = set()
            for _, tag, raw in records(data):
                if tag != 1:
                    continue
                _, n, w, flags, loc, lane = struct.unpack_from("<4H2I", raw)
                local = (w - origin) % 65536
                if local >= self.width or (local, lane) in seen:
                    raise ValueError(
                        f"layer {layer} duplicate or out-of-range DATA window {w}, tile {lane}"
                    )
                seen.add((local, lane))
                d = decode_payload(struct.unpack_from(f"<{n}H", raw, 28))
                if (
                    not flags & 1
                    or loc != 16 * lane
                    or lane not in tiles[layer]
                    or d["window8"] != w % 256
                    or d.get("gta", lane) != lane
                ):
                    raise ValueError(f"layer {layer} DATA lane/window mismatch")
                hits.extend((layer, lane, x, y, local) for _, x, y in d["pixels"])
        self.tiles = tiles
        self.previous = ident
        self.seq += 1
        return hits


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--input", default="tcp://127.0.0.1:5902")
    p.add_argument("--endpoint", default="tcp://127.0.0.1:5569")
    p.add_argument("--stream", type=int, required=True)
    p.add_argument("--count", type=int, required=True, help="TFs before EOS")
    p.add_argument("--windows", type=int, required=True)
    p.add_argument(
        "--origins",
        type=int,
        nargs=6,
        required=True,
        help="first synchronized window counter per femId",
    )
    p.add_argument("--timeout-ms", type=int, default=30000)
    a = p.parse_args()
    if not 0 <= a.stream < 2**64:
        p.error("stream must be uint64")
    if a.count < 1 or a.timeout_ms < 1:
        p.error("count and timeout must be positive")
    proc = Processor(a.origins, a.windows)

    def ack(i, hits):
        counts = Counter(h[0] for h in hits)
        print(
            json.dumps(
                {
                    "heartbeat_id": fmt(proc.previous),
                    "timeframe_id": i,
                    "hits": [counts[k] for k in range(6)],
                    "ack": True,
                }
            ),
            flush=True,
        )

    with zmq.Context() as ctx, ctx.socket(zmq.PULL) as sock:
        sock.linger = 0
        sock.rcvhwm = 8
        sock.rcvtimeo = a.timeout_ms
        sock.connect(a.input)

        def incoming():
            for _ in range(a.count):
                yield proc.convert(sock.recv_multipart())

        replay(incoming(), a.endpoint, a.stream, ack)


if __name__ == "__main__":
    main()
