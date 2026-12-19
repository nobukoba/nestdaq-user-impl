"""Independently decode the original six RAW files and check every parent hit."""
import collections
import json
import struct
import sys
from pathlib import Path
from geometry.mosaix.cellid import encode
from mosaixReplayer.mxcr import decode_payload

def plane(path, layer):
    raw = path.read_bytes()
    if raw[:8] != b'MXCRAW01':
        raise ValueError(path)
    pos = struct.unpack_from('<H',raw,10)[0]
    start = None
    expected = 25000
    hits = []
    while pos < len(raw):
        tag, n = struct.unpack_from('<HH',raw,pos)
        if tag == 2:
            closing = struct.unpack_from('<I',raw,pos+4)[0]
            if closing != expected or (start is not None and (n-start)%65536 != 12):
                raise ValueError((layer, closing, 'wrong boundary'))
            if 25000 < closing < 38001:
                yield hits
            start = n
            hits = []
            expected += 1
            pos += 20
        elif tag in (1,4):
            if tag == 1:
                w = struct.unpack_from('<H',raw,pos+4)[0]
                tile = struct.unpack_from('<I',raw,pos+12)[0]
                if n != 1 or struct.unpack_from('<H',raw,pos+28)[0] != (0xe000 | (w & 255)):
                    packet = decode_payload(struct.unpack_from(f'<{n}H',raw,pos+28))
                    if packet['window8'] != w%256 or packet.get('gta',tile) != tile:
                        raise ValueError((layer,pos,'payload'))
                    for _,x,y in packet['pixels']:
                        local = (w-start)%65536
                        if local >= 12:
                            raise ValueError((layer,pos,'outside hit'))
                        hits.append((encode(layer,tile,x,y),1,local*50000000))
            pos += 28 + 2*n
        elif tag == 3:
            pos += 16
        else:
            raise ValueError((path,pos))
    if expected != 38001 or pos != len(raw):
        raise ValueError('invalid guard or EOF')

def main(src, out):
    streams = [plane(src/f'plane{i}.mxcr',i) for i in range(6)]
    counts = [0]*6
    eos = json.loads((out/'eos.json').read_text())
    meta=out.parent/'run-number'
    run_number=int(meta.read_text()) if meta.exists() else eos['stream_id']
    if (eos['data_messages_emitted'],eos['eos_sequence'],eos['stream_id']) != (13000,13000,run_number):
        raise ValueError('incorrect EICrecon EOS')
    with (out/'events.jsonl').open() as audit:
        for seq in range(13000):
            row = json.loads(next(audit))
            ref = collections.Counter()
            for p,reader in enumerate(streams):
                hits = next(reader)
                counts[p] += len(hits)
                ref.update(hits)
            if row[0] != seq or row[1] != run_number or row[2] != 0 or collections.Counter(map(tuple,row[4])) != ref:
                raise ValueError(f'parent mismatch at closing TRIGGER {25001+seq}')
        if next(audit,None) is not None or any(next(s,None) is not None for s in streams):
            raise ValueError('extra frames')
    if counts != [89648,12870,102535,20385,24116,765175]:
        raise ValueError(counts)
    if sum(1 for line in (out/'reco.jsonl').open())!=13000: raise ValueError('reco count')
    print('MATCH 13000 Run 60 parent timeslices,',sum(counts),'RawTrackerHits',counts)

if __name__ == '__main__':
    main(*map(Path,sys.argv[1:]))
