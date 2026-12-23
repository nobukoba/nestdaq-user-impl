import json
from pathlib import Path
import struct
import tempfile
import unittest
from raw import extract


def trigger(i):
    return struct.pack('<HHIQI', 2, (65532 + 12*i)%65536, i, 0, 0)


def data(w, n):
    return struct.pack('<HHHHII12x', 1, n, w, 1, 0, 0) + b'\0\xe0'*n


class RawTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.src = Path(folder.name)/'raw'
        self.dst = Path(folder.name)/'out'
        meta = json.dumps({'schema':'mxcr-metadata-v1'}).encode()
        self.header = struct.pack('<8sHH4xI28x', b'MXCRAW01', 2, 48+len(meta), len(meta))+meta

    def test_late_data_wrap_and_duplicate_empty(self):
        packet = data(0,4)
        raw = self.header+trigger(0)+data(0,1)+trigger(1)+packet+trigger(2)
        self.src.write_bytes(raw)
        extract(self.src, self.dst, 0, 1, True)
        self.assertEqual(self.dst.read_bytes(), self.header+trigger(0)+packet+trigger(1))
        self.assertEqual(self.src.read_bytes(), raw)

    def test_conflicting_hits(self):
        self.src.write_bytes(self.header+trigger(0)+data(0,4)*2+trigger(1)+trigger(2))
        with self.assertRaisesRegex(ValueError, 'duplicate'):
            extract(self.src, self.dst, 0, 1, True)

    def test_gap(self):
        self.src.write_bytes(self.header+trigger(0)+trigger(2))
        with self.assertRaisesRegex(ValueError, 'bad trigger'):
            extract(self.src, self.dst, None, 1, False)

    def test_short(self):
        self.src.write_bytes(self.header+trigger(0)+trigger(1)[:-1])
        with self.assertRaisesRegex(ValueError, 'truncated'):
            extract(self.src, self.dst, 0, 1, True)

    def test_empty_packet_delayed_by_21_frames(self):
        packet = data(0, 1)
        markers = [trigger(i) for i in range(24)]
        self.src.write_bytes(self.header+b''.join(markers[:22])+packet+b''.join(markers[22:]))
        extract(self.src, self.dst, 0, 22, True)
        self.assertEqual(self.dst.read_bytes(), self.header+markers[0]+packet+b''.join(markers[1:23]))
