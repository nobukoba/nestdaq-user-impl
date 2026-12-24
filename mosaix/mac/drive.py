"""Read selected MXCR members over HTTP ranges. Never fetch a complete ZIP."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import io
from pathlib import Path
import re
import shutil
import signal
import subprocess
import tempfile
import zipfile
from raw import extract

BLOCK = 8 * 1024 * 1024


def request(url, start, length):
    """Return exactly the requested bytes or reject the response."""
    span = f'-{length}' if start is None else f'{start}-{start+length-1}'
    # Header data is kept separate from the binary body.
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)/'headers'
        body = subprocess.check_output([
            'curl', '-q', '-fsSL', '--proto', '=https', '--retry', '2',
            '--connect-timeout', '15', '--max-time', '120',
            '--max-filesize', str(length), '--range', span,
            '-D', str(path), url])
        meta = path.read_bytes()
    ranges = re.findall(rb'(?im)^Content-Range: *bytes (\d+)-(\d+)/(\d+)\s*$', meta)
    if not ranges:
        raise ValueError('Drive did not return a range. Check sharing or use INPUT=run.')
    first, last, total = map(int, ranges[-1])
    expected = total-length if start is None else start
    if first != expected or last != expected+length-1 or len(body) != length or last >= total:
        raise ValueError('unexpected Google Drive byte range')
    return body, total


class DriveZip(io.RawIOBase):
    def __init__(self, link):
        match = re.fullmatch(r'https://drive\.google\.com/file/d/([\w-]+)/view(?:\?.*)?', link)
        if not match:
            raise ValueError('use a Google Drive file link ending in /view')
        self.url = ('https://drive.usercontent.google.com/download?id=' +
                    match[1] + '&export=download&confirm=t')
        self.tail, self.size = request(self.url, None, 65536)
        self.pos = 0
        self.cache = b''
        self.base = 0

    def seekable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, offset, whence=0):
        self.pos = (0, self.pos, self.size)[whence] + offset
        if not 0 <= self.pos <= self.size:
            raise OSError('outside ZIP')
        return self.pos

    def read(self, n=-1):
        a = self.pos
        b = self.size if n < 0 else min(a+n, self.size)
        if b-a > BLOCK:
            raise ValueError('oversized ZIP read')
        tail = self.size-len(self.tail)
        if a >= tail:
            data = self.tail[a-tail:b-tail]
        else:
            if not (self.base <= a and b <= self.base+len(self.cache)):
                self.base = a
                self.cache, total = request(self.url, a, min(self.size-a, max(4096, b-a)))
                if total != self.size:
                    raise ValueError('ZIP changed during replay')
            data = self.cache[a-self.base:b-self.base]
        self.pos = b
        return data


def member(item):
    i, link, run = item
    name = f'{i:02}/run{run:06}.mxcr.zst'
    archive = zipfile.ZipFile(DriveZip(link))
    entries = [e for e in archive.infolist() if e.filename == name]
    if len(entries) != 1 or entries[0].file_size <= 13:
        raise ValueError(f'L{i}: missing or empty {name}. Check RUN and ZIP{i}.')
    info = entries[0]
    if info.compress_type != zipfile.ZIP_STORED:
        raise ValueError(f'{name}: expected a stored .zst member')
    print(f'L{i}  {name}  {info.file_size:,} bytes', flush=True)
    return i, archive, info


def feed(archive, info, decoder):
    with decoder.stdin as pipe, archive.open(info) as stream:
        shutil.copyfileobj(stream, pipe, BLOCK)  # ZipExtFile checks the CRC at EOF.


def drain(pipe):
    while pipe.read(1024*1024):
        pass


def stream(entries, out, start, frames):
    decoders = {}
    child = None
    pool = ThreadPoolExecutor(max_workers=12)
    try:
        paths = ['']*6
        jobs = []
        for i, archive, info in entries:
            proc = subprocess.Popen(['zstd', '-qdc'], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
            decoders[i] = proc
            paths[i] = f'/dev/fd/{proc.stdout.fileno()}'
            jobs.append(pool.submit(feed, archive, info, proc))
        if frames is None:
            child = subprocess.Popen(['build/full', out, *paths],
                                     pass_fds=[p.stdout.fileno() for p in decoders.values()])
            if child.wait():
                raise ValueError('MXCR alignment failed')
        else:
            cuts = [pool.submit(extract, Path(paths[i]), out/'input'/f'plane{i}.mxcr',
                                start, frames, True) for i in decoders]
            for cut in cuts:
                cut.result()
        # Aligned data may end before the last layer ends. Finish CRC checks.
        drains = [pool.submit(drain, p.stdout) for p in decoders.values()]
        for job in jobs + drains:
            job.result()
        for i, proc in decoders.items():
            if proc.wait():
                raise ValueError(f'L{i}: zstd failed')
        if frames is not None:
            (out/'target').write_text(str(frames)+'\n')
        print('Drive ZIP checks passed', flush=True)
    finally:
        for proc in [child, *decoders.values()]:
            if proc is not None and proc.poll() is None:
                proc.kill()
                proc.wait()
        pool.shutdown()
        for proc in decoders.values():
            proc.stdout.close()
            proc.stdin.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('run', type=int)
    parser.add_argument('links', nargs=6)
    parser.add_argument('--out', type=Path)
    parser.add_argument('--start', type=int)
    parser.add_argument('--frames', type=int)
    args = parser.parse_args()
    if not shutil.which('zstd'):
        parser.error('Install zstd on the Mac (brew install zstd).')
    if (args.start is None) != (args.frames is None) or (args.frames is not None and
                                                        (args.frames < 1 or args.start < 0)):
        parser.error('set START and FRAMES together')
    items = [(i, link, args.run) for i, link in enumerate(args.links) if link]
    if len(items) < 5:
        parser.error('select five or six ZIP links')
    with ThreadPoolExecutor(max_workers=6) as pool:
        entries = list(pool.map(member, items))
    print(f'Drive: {sum(info.file_size for _, _, info in entries):,} compressed bytes', flush=True)
    if args.out:
        stream(entries, args.out, args.start, args.frames)


if __name__ == '__main__':
    signal.signal(signal.SIGTERM, lambda *_: exit(130))
    try:
        main()
    except Exception as exc:
        raise SystemExit(f'Drive replay failed: {exc}')
