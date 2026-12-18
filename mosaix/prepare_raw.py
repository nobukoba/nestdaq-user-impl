"""Fetch the fixed six-plane sample, verify it and prepare a transport-only replay."""
import argparse
import hashlib
from pathlib import Path
import struct
import subprocess
import tarfile
import tempfile

FILE_ID = '1PH86zMENqidgD52rRgSfTCasSMS-81Sc'
SHA = '7889e6eb3b9e1f367bc771eba4fc3e484fc9a0541bad551b45d5e54145655943'
NAME = 'MOSAIX_6planes_sample_20261216.tar.gz'
EXPECTED = [526, 96, 626, 153, 237, 2978]


def save(path, data):
    if path.exists():
        if path.read_bytes() != data:
            raise ValueError(f'Refusing to replace different data at {path}')
    else:
        with path.open('xb') as f:
            f.write(data)


def prepare(raw):
    # Only this pinned sample: its first 1000 local counter values do not wrap.
    start = struct.unpack_from('<H', raw, 10)[0]
    if raw[:8] != b'MXCRAW01' or start < 48:
        raise ValueError('Unexpected MXCR header')
    out = bytearray(raw[:start])
    pos, boundary, previous = start, 10, -1
    while pos + 4 <= len(raw):
        kind, n = struct.unpack_from('<HH', raw, pos)
        if kind not in (1, 2, 3, 4):
            raise ValueError(f'Unknown type at {pos}')
        size = {2: 20, 3: 16}.get(kind, 28 + 2*n)
        if pos + size > len(raw):
            raise ValueError('Truncated input')
        if kind == 1:
            w = struct.unpack_from('<H', raw, pos+4)[0]
            if w < previous:
                raise ValueError('Window order changed')
            previous = w
            while w >= boundary:
                out.extend(struct.pack('<HHIQI', 2, boundary-1, 119+boundary//10, boundary, 0))
                if boundary == 1000:
                    return out
                boundary += 10
            out.extend(raw[pos:pos+size])
        pos += size
    raise ValueError('Missing end of test interval')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--archive', type=Path, help='Use an existing download')
    args = parser.parse_args()
    root = args.directory.resolve()
    root.mkdir(exist_ok=True, parents=True)
    archive = root / NAME
    source = args.archive or archive
    with tempfile.TemporaryDirectory(dir=root) as tmp:
        if not args.archive and not archive.exists():
            source = Path(tmp)/NAME
            subprocess.run(['curl', '-fLsS', '--retry', '2', '--max-time', '120',
                            '--max-filesize', '2000000', '-o', str(source),
                            f'https://drive.google.com/uc?export=download&id={FILE_ID}'], check=True)
        if hashlib.sha256(source.read_bytes()).hexdigest() != SHA:
            raise ValueError('Drive returned unexpected content. Check the file or use --archive.')
        save(archive, source.read_bytes())
    replay = root/'synthetic-trigger'
    original = root/'sample_6planes'
    original.mkdir(exist_ok=True)
    replay.mkdir(exist_ok=True)
    with tarfile.open(archive, 'r:gz') as tar:
        manifest = tar.extractfile('sample_6planes/SHA256SUMS.txt').read()
        sums = {path: digest for digest, path in
                (line.split() for line in manifest.decode().splitlines())}
        save(original/'SHA256SUMS.txt', manifest)
        for i in range(6):
            name = f'plane{i}_20261216_150510_sample.mxcr'
            member = 'sample_6planes/' + name
            data = tar.extractfile(member).read()
            if hashlib.sha256(data).hexdigest() != sums[member]:
                raise ValueError(member)
            save(original/name, data)
            save(replay/f'plane{i}.mxcr', prepare(data))
            print('SHA256 OK', name)
    print('RAW:', original)
    print('Synthetic boundaries, no physical sync:', replay)
    print('Expected 100 TF, hits per FemID:', EXPECTED, 'total:', sum(EXPECTED))


if __name__ == '__main__':
    main()
