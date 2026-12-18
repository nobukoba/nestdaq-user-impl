"""No beam data or running DAQ required."""

import json
import struct
import unittest

from mxtf import HBF, STF, TF, Processor, serialize


def sample(ident=120, first=True, with_data=True):
    meta = json.dumps({"schema": "mxcr-metadata-v1", "tiles": ["UTA[0,0,0]"]}).encode()
    header = (
        struct.pack("<8sHHII28x", b"MXCRAW01", 2, 48 + len(meta), 0, len(meta)) + meta
    )
    parts = []
    for i in reversed(range(6)):
        body = header if first else b""
        if with_data:
            w = (65535 + i) % 65536
            body += struct.pack(
                "<4H5I4H",
                1,
                4,
                w,
                1,
                0,
                0,
                0,
                0,
                0,
                0xA000,
                0xAC00 | (w % 256),
                64 * i + 3,
                0xB000,
            )
        body += struct.pack("<HHIQI", 2, 0, ident, 0, 0)
        parts.extend(
            [
                STF.pack(b"SUBTIME\0", 64 + len(body), 48, 0, ident, 0, i, 1, 0, 0),
                HBF.pack(b"HRTBEAT\0", 16 + len(body), 16, 0) + body,
            ]
        )
    return [TF.pack(b"TIMEFRM\0", 24 + sum(map(len, parts)), 24, 0, ident, 6), *parts]


class TestProcessor(unittest.TestCase):
    def setUp(self):
        self.p = Processor([65535] * 6, 10)
        self.parts = sample()

    def test_order_and_wrap(self):
        hits = self.p.convert(self.parts)
        self.assertEqual(hits, [(i, 0, 3, i, i) for i in range(6)])
        for ident in (120, 122):
            with self.assertRaises(ValueError):
                self.p.convert(sample(ident, False, False))
        self.assertEqual(self.p.convert(sample(121, False, False)), [])

    def test_corrupt(self):
        for index in (0, 1, 2, 12):
            bad = self.parts.copy()
            bad[index] = bad[index][:-1]
            with self.assertRaises(ValueError):
                self.p.convert(bad)
        bad = self.parts.copy()
        bad[1] = bad[1][:24] + struct.pack("<I", 4) + bad[1][28:]
        with self.assertRaises(ValueError):
            self.p.convert(bad)
        bad = self.parts.copy()
        bad[-1] = bad[-1][:-16] + struct.pack("<I", 121) + bad[-1][-12:]
        with self.assertRaises(ValueError):
            self.p.convert(bad)

    def test_offsets(self):
        with self.assertRaises(ValueError):
            Processor([1] * 6, 10).convert(self.parts)
        h = Processor([(65535 + i) % 65536 for i in range(6)], 10).convert(self.parts)
        self.assertEqual([x[4] for x in h], [0] * 6)

    def test_wire(self):
        for hits in [[], self.p.convert(self.parts)]:
            data = serialize(0, hits)
            self.assertEqual(data[4:8], b"MXTF")

            def u32(i, data=data):
                return struct.unpack_from("<I", data, i)[0]

            root = u32(0)
            vt = root - u32(root)
            tfid, vec = struct.unpack_from("<HH", data, vt + 4)
            self.assertTrue(tfid and vec)
            self.assertEqual(struct.unpack_from("<Q", data, root + tfid)[0], 0)
            start = root + vec + u32(root + vec)
            self.assertEqual(u32(start), len(hits))
            self.assertEqual(
                list(struct.iter_unpack("<BBHH2xI", data[start + 4 :])), hits
            )


if __name__ == "__main__":
    unittest.main()
