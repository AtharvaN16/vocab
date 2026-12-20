import zlib, struct, pathlib
here = pathlib.Path(__file__).parent
src = here.parents[2] / 'app/Vocab/Assets.xcassets/CardGrain.imageset/dark.png'
d = src.read_bytes()
i, idat = 8, b''
while i < len(d):
    l, t = struct.unpack('>I4s', d[i:i+8]); c = d[i+8:i+8+l]
    if t == b'IHDR': w, h = struct.unpack('>II', c[:8])
    if t == b'IDAT': idat += c
    i += 12 + l
raw = zlib.decompress(idat); prev = bytearray(w); rows = []; pos = 0
for y in range(h):
    f = raw[pos]; line = bytearray(raw[pos+1:pos+1+w]); pos += 1 + w
    for x in range(w):
        a = line[x-1] if x else 0; b = prev[x]; c = prev[x-1] if x else 0
        if f == 1: line[x] = (line[x] + a) & 255
        elif f == 2: line[x] = (line[x] + b) & 255
        elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
        elif f == 4:
            p = a + b - c; pa, pb, pc = abs(p-a), abs(p-b), abs(p-c)
            line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
    rows.append(bytes(max(0, min(255, round(128 + (v - 28) * 128 / 28))) for v in line)); prev = line
def chunk(t, b): return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b))
png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 0, 0, 0, 0)) \
    + chunk(b'IDAT', zlib.compress(b''.join(b'\x00' + r for r in rows), 9)) + chunk(b'IEND', b'')
(here / 'img/grain.png').write_bytes(png)
