"""Offline tests for the Drive ZIP reader, with no physics data."""
import io
import unittest
from unittest.mock import patch
import zipfile
import drive


class DriveTest(unittest.TestCase):
    def setUp(self):
        self.name = '02/run000058.mxcr.zst'
        self.link = 'https://drive.google.com/file/d/Example/view'
        data = io.BytesIO()
        with zipfile.ZipFile(data, 'w') as z:
            z.writestr('before', bytes(100000))
            z.writestr(self.name, b'x'*180000)
            z.writestr('after', bytes(100000))
        self.blob = data.getvalue()
        self.reads = []

    def fetch(self, url, start, length):
        self.reads.append((start, length))
        if start is None:
            start = len(self.blob)-length
        return self.blob[start:start+length], len(self.blob)

    def test_read_selected_member(self):
        with patch.object(drive, 'request', self.fetch):
            _, archive, info = drive.member((2, self.link, 58))
            self.assertEqual(self.reads, [(None, 65536)])
            with archive.open(info) as f:
                self.assertEqual(b''.join(iter(lambda: f.read(35000), b'')), b'x'*180000)
            self.assertLess(sum(n for _, n in self.reads), len(self.blob))

    def test_crc(self):
        self.blob = self.blob.replace(b'x'*30, b'y'*30, 1)
        with patch.object(drive, 'request', self.fetch):
            _, archive, info = drive.member((2, self.link, 58))
            with self.assertRaises(zipfile.BadZipFile):
                archive.read(info)

    def test_wrong_run(self):
        with patch.object(drive, 'request', self.fetch), self.assertRaises(ValueError):
            drive.member((2, self.link, 60))

    def test_unexpected_url(self):
        with self.assertRaises(ValueError):
            drive.DriveZip('https://example.org/file/d/id/view')

    def test_server_ignores_range(self):
        def respond(cmd):
            drive.Path(cmd[cmd.index('-D')+1]).write_bytes(b'HTTP/2 200 OK\r\n')
            return b'html'
        with patch.object(drive.subprocess, 'check_output', respond), self.assertRaises(ValueError):
            drive.request(self.link, 4, 4)

    @unittest.skipUnless(drive.shutil.which('zstd'), 'requires zstd')
    def test_five_streams_with_interval(self):
        from test_raw import trigger
        import struct
        meta = b'{"schema":"mxcr-metadata-v1"}'
        header = struct.pack('<8sHH4xI28x', b'MXCRAW01', 2, 48+len(meta), len(meta))+meta
        raw = header+trigger(0)+trigger(1)+trigger(2)
        packet = drive.subprocess.check_output(['zstd', '-qc'], input=raw)
        with drive.tempfile.TemporaryDirectory() as tmp, zipfile.ZipFile(io.BytesIO(), 'w') as z:
            out = drive.Path(tmp)
            (out/'input').mkdir()
            z.writestr(self.name, packet)
            drive.stream([(i, z, z.getinfo(self.name)) for i in (0, 1, 3, 4, 5)], out, 0, 1)
            self.assertEqual((out/'target').read_text(), '1\n')
            self.assertFalse((out/'input/plane2.mxcr').exists())
            self.assertEqual((out/'input/plane5.mxcr').read_bytes(), header+trigger(0)+trigger(1))
