"""Whole-run boundary tests with synthetic, non-physics records."""
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest
from raw import records
from test_raw import trigger, data


class FullRunTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        cls.binary = Path(cls.tmp.name)/'full'
        subprocess.run(['clang++', '-std=c++17', 'full.cpp', '-o', cls.binary],check=True)

    def run_planes(self, inputs):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        output = Path(tmp.name)
        (output/'input').mkdir()
        paths = []
        meta = b'{"schema":"mxcr-metadata-v1"}'
        header = struct.pack('<8sHH4xI28x', b'MXCRAW01',2,48+len(meta),len(meta))+meta
        for i, raw in enumerate(inputs):
            if raw is None:
                paths.append('')
                continue
            path = output/f'{i}.mxcr'
            path.write_bytes(header+raw)
            paths.append(path)
        result = subprocess.run([self.binary,output,*paths],capture_output=True,text=True)
        return output,result

    def test_whole_common_range(self):
        inputs = [b''.join(trigger(j) for j in range(i,15+i)) for i in range(6)]
        output,res = self.run_planes(inputs)
        self.assertEqual(res.returncode,0,res.stderr)
        self.assertEqual((output/'target').read_text().strip(),'9')
        for i in range(6):
            with (output/'input'/f'plane{i}.mxcr').open('rb') as f:
                self.assertEqual([b for t,b in records(f) if t==2],[trigger(j) for j in range(5,15)])

    def test_irregular_width_and_delayed_hits(self):
        # 65532 to 9 crosses counter wrap and spans 13 windows.
        close = struct.pack('<HHIQI',2,9,1,0,0)
        raw = trigger(0)+data(8,4)+close+data(8,5)
        output,res = self.run_planes([raw]*6)
        self.assertEqual(res.returncode,0,res.stderr)
        with (output/'input/plane0.mxcr').open('rb') as f:
            self.assertEqual([b for t,b in records(f) if t],
                             [trigger(0),data(8,4),data(8,5),close])

    def test_bad_input_cannot_signal_completion(self):
        for raw in (trigger(0)+trigger(2),trigger(0)+trigger(1)[:-1],trigger(0)):
            output,res = self.run_planes([raw]*6)
            self.assertNotEqual(res.returncode,0)
            self.assertFalse((output/'input/done').exists())

    def test_partial_tail_after_closed_tf(self):
        output,res = self.run_planes([trigger(0)+trigger(1)+trigger(2)[:7]]*6)
        self.assertEqual(res.returncode,0,res.stderr)
        self.assertIn('partial_bytes=7', (output/'range.txt').read_text())
        self.assertEqual((output/'target').read_text().strip(),'1')

    def test_five_layers_keep_indices(self):
        for missing in range(6):
            with self.subTest(missing=missing):
                inputs = [trigger(0)+trigger(1)]*6
                inputs[missing] = None
                out, res = self.run_planes(inputs)
                self.assertEqual(res.returncode, 0, res.stderr)
                sizes = list(map(int, (out/'input/done').read_text().split()))
                self.assertEqual(len(sizes), 6)
                self.assertEqual(sizes[missing], 0)
                for i in range(6):
                    path = out/'input'/f'plane{i}.mxcr'
                    self.assertEqual(path.exists(), i != missing)
                    if path.exists():
                        self.assertEqual(sizes[i], path.stat().st_size)

    def test_four_rejected(self):
        _, res = self.run_planes([trigger(0)+trigger(1)]*4+ [None, None])
        self.assertNotEqual(res.returncode, 0)
