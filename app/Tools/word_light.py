import math, pathlib, random, struct, zlib

WIDE, UP, DOWN, SCALE = 375, 130, 330, 2
PEAK, POWER, REACH = 0.07, 1.35, 1.2
OUT = pathlib.Path(__file__).resolve().parent.parent / "Vocab/Assets.xcassets/WordLight.imageset/light.png"


def strength(r):
    return PEAK * (0.5 + 0.5 * math.cos(math.pi * min(1, r))) ** POWER


def main():
    random.seed(62)
    wide, tall, rows = WIDE * SCALE, (UP + DOWN) * SCALE, bytearray()
    for y in range(tall):
        down = ((y + 0.5) / SCALE - UP) / DOWN
        rows.append(0)
        for x in range(wide):
            r = math.hypot(((x + 0.5) / wide - 0.5) / REACH, down)
            light = 255 * strength(r)
            rows += bytes((255, max(0, round(light + random.random() - 0.5)) if light > 0.5 else round(light)))

    def chunk(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))

    OUT.parent.mkdir(exist_ok=True)
    OUT.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", wide, tall, 8, 4, 0, 0, 0))
                    + chunk(b"sRGB", b"\0") + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))
    print(OUT.name, wide, tall, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
