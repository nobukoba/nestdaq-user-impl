"""Stream Run 85 directly to six nc senders, in common Trigger ID blocks."""
import contextlib
import mmap
import struct
import subprocess
from pathlib import Path

# Run 85 ends mid-record on each link. ID 706393 is the last shared boundary.
LAST = 706393
record = struct.Struct('<HH')
trigger = struct.Struct('<I')

def blocks(path):
    with path.open('rb') as file, mmap.mmap(file.fileno(), 0, access=mmap.ACCESS_READ) as raw:
        pos = struct.unpack_from('<H', raw, 10)[0]
        start = 0
        while pos + 4 <= len(raw):
            kind, n = record.unpack_from(raw, pos)
            if kind == 2:
                ident = trigger.unpack_from(raw, pos+4)[0]
                pos += 20
                if pos > len(raw):
                    break
                if ident == 1 or ident % 256 == 0 or ident == LAST:
                    yield raw[start:pos]
                    start = pos
                if ident == LAST:
                    return
            elif kind == 3:
                pos += 16
            elif kind in (1, 4):
                pos += 28 + 2*n
            else:
                raise ValueError(f'{path}: invalid record at {pos}')
        raise EOFError(f'{path}: incomplete Run 85')

def main():
    with contextlib.ExitStack() as stack:
        inputs = [blocks(Path(f'data/{i:02}/run000085.mxcr')) for i in range(6)]
        senders = [stack.enter_context(subprocess.Popen(
            ['nc', '--send-only', '127.0.0.1', str(19880+i)], stdin=subprocess.PIPE))
            for i in range(6)]
        for batch in zip(*inputs):
            for sender, part in zip(senders, batch):
                sender.stdin.write(part)
        for sender in senders:
            sender.stdin.close()
        for sender in senders:
            if sender.wait():
                raise SystemExit('Run 85 nc send failed')

if __name__ == '__main__':
    main()
