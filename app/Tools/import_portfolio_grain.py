import os, struct, sys, zlib

GAIN = 0.8

CONTENTS = """{
  "images" : [
    { "filename" : "light.png", "idiom" : "universal", "scale" : "3x" },
    {
      "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ],
      "filename" : "dark.png", "idiom" : "universal", "scale" : "3x"
    }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""

PILE_CONTENTS = """{
  "images" : [ { "filename" : "grain.png", "idiom" : "universal", "scale" : "3x" } ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""


def png_gray(n, px):
    raw = b"".join(b"\x00" + bytes(row) for row in px)
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 0, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def read_png(path):
    data = open(path, "rb").read()
    pos, idat, w = 8, b"", 0
    while pos < len(data):
        n, t = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        if t == b"IHDR":
            w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
            assert depth == 8 and interlace == 0 and ctype in (2, 6), (depth, ctype, interlace)
            bpp = 3 if ctype == 2 else 4
        elif t == b"IDAT":
            idat += body
        pos += 12 + n
    raw, stride, rows, prev = zlib.decompress(idat), w * bpp, [], bytearray(w * bpp)
    for y in range(h):
        f, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - bpp] if i >= bpp else 0
            b, c = prev[i], prev[i - bpp] if i >= bpp else 0
            if f == 1: line[i] = (line[i] + a) & 255
            elif f == 2: line[i] = (line[i] + b) & 255
            elif f == 3: line[i] = (line[i] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line); prev = line
    return [[row[x * bpp] for x in range(w)] for row in rows]


shot, catalog = sys.argv[1], sys.argv[2]
px = read_png(shot)
N = 384
light = [row[:N] for row in px[:N]]
mean = sum(map(sum, light)) / N / N

d = os.path.join(catalog, "CardGrain.imageset")
os.makedirs(d, exist_ok=True)
for name, base in (("light.png", 228), ("dark.png", 33)):
    tile = [[max(0, min(255, round(base + (v - mean) * GAIN))) for v in row] for row in light]
    data = png_gray(N, tile)
    open(os.path.join(d, name), "wb").write(data)
    vals = [v for row in tile for v in row]
    print(f"{name}: {len(data) / 1024:.1f} KB, mean {sum(vals) / len(vals):.2f}, range {min(vals)}-{max(vals)}")
open(os.path.join(d, "Contents.json"), "w").write(CONTENTS)

pile = os.path.join(catalog, "PileGrain.imageset")
os.makedirs(pile, exist_ok=True)
tile = [[max(0, min(255, round(38 + (v - mean) * GAIN))) for v in row] for row in light]
open(os.path.join(pile, "grain.png"), "wb").write(png_gray(N, tile))
open(os.path.join(pile, "Contents.json"), "w").write(PILE_CONTENTS)
