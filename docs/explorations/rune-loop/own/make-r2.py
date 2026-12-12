import json, os, sys
here = os.path.dirname(os.path.abspath(__file__))
base = json.load(open(os.path.join(here, "..", "keys.json")))["defaults"]

VOID, NIGHT, DEEP, VIOLET, ORCHID, LILAC, PALE, WHITE = "#08060f", "#120c22", "#2a1858", "#5b3fc4", "#b048c0", "#a48ef0", "#e6d6fa", "#f7f3ff"
BLUE, PINK, INDIGO, SHADE = "#3048c8", "#e888d0", "#141a48", "#1a1236"

MOTIFS = {
    "definitions": (0xA9C6FF, 0x6F8DF5, 0x3A4ED2), "examples": (0xFFDDA0, 0xF2B04F, 0xD9801A),
    "synonyms": (0xBDEED2, 0x6CC99D, 0x2A9068), "antonyms": (0xFFC2C6, 0xEE5A66, 0xB71C33),
    "origin": (0xFFD6C2, 0xE2906A, 0xB0582F), "allwords": (0xFFE6A3, 0xF1C449, 0xC99312),
    "favorites": (0xFFC8D8, 0xF47E9E, 0xC83E69),
}
motif = os.environ.get("MOTIF")
if motif:
    a, m, b = MOTIFS[motif]
    rgb = lambda v: [(v >> 16) & 255, (v >> 8) & 255, v & 255]
    hexs = lambda c: "#%02x%02x%02x" % tuple(max(0, min(255, round(x))) for x in c)
    lift = lambda v, k: hexs([x + (255 - x) * k for x in rgb(v)])
    dim = lambda v, k: hexs([x * k for x in rgb(v)])
    WHITE, PALE, LILAC, PINK, ORCHID = lift(a, 0.75), lift(a, 0.35), hexs(rgb(a)), hexs(rgb(m)), hexs(rgb(m))
    VIOLET, BLUE = hexs(rgb(b)), dim(m, 0.8)
    DEEP, INDIGO, SHADE, NIGHT, VOID = dim(b, 0.32), dim(b, 0.18), dim(b, 0.14), dim(b, 0.08), dim(b, 0.04)

common = dict(base)
common.update({
    "hw": 240, "hh": 336, "boxMix": 1, "boxR": 39, "rad": 5.6, "taper": 0, "scale": 1,
    "glossAmt": 0, "topAmt": 0, "lowAmt": 0, "cornerAmt": 0, "plumeAmt": 0, "topMelt": 0, "top2Amt": 0,
    "bgTop": "#000000" if motif else VOID, "bgBot": "#000000" if motif else VOID, "halo": DEEP, "haloAmt": 0.4, "haloSize": 80, "haloBias": 0.5,
    "fA": DEEP, "fB": LILAC, "rim": LILAC, "mid": DEEP, "core": NIGHT, "coreShift": 0, "coreSize": 100,
    "coreLo": 0.55, "coreHi": 0.95, "edgeSize": 40, "soft": 3, "s1": 0.36, "s2": 0.7,
    "runeAmt": 1, "runeSize": 150, "runeGlow": 0.3, "runeGlowCol": LILAC, "runeGlowSize": 14, "runeCol": WHITE,
})

def body(rim, mid, core, **kw):
    d = {"rim": rim, "mid": mid, "core": core}; d.update(kw); return d

variants = {
  "focus": [
    dict(t=0.0, soft=60, scale=0.84, halo=INDIGO, haloAmt=0.55, haloSize=130, fA=DEEP, fB=ORCHID, runeAmt=0, runeGlow=0, **body(DEEP, VIOLET, PINK, mid2=ORCHID, coreSize=120, coreLo=0.4)),
    dict(t=2.2, soft=34, scale=0.93, haloAmt=0.6, haloSize=110, fB=LILAC, runeAmt=0, runeGlow=0, **body(VIOLET, ORCHID, PALE, mid2=PINK, coreSize=110, coreLo=0.45)),
    dict(t=3.1, soft=12, scale=0.98, haloAmt=0.5, haloSize=90, fA=VIOLET, fB=PALE, runeAmt=0, runeGlow=0, **body(PALE, BLUE, VIOLET, mid2=VIOLET, coreSize=105, coreLo=0.5)),
    dict(t=3.9, soft=3, scale=1.0, halo=INDIGO, haloAmt=0.45, haloSize=70, fA=LILAC, fB=WHITE, runeAmt=0.25, runeGlow=0.1, glossAmt=0.5, gloss=WHITE, glossTop=0.9, glossSide=0.6, **body(PALE, BLUE, NIGHT, mid2=INDIGO, coreSize=100, coreLo=0.55)),
    dict(t=5.0, runeAmt=1, runeGlow=0.5, glossAmt=0.35, **body(PALE, VIOLET, NIGHT, mid2=DEEP)),
    dict(t=7.0, soft=4, halo=ORCHID, haloAmt=0.75, haloSize=90, top=WHITE, topAmt=0.55, topOff=90, topSize=55, runeGlow=0.6, glossAmt=0.2, **body(WHITE, PINK, VIOLET, mid2=ORCHID, coreShift=-40)),
    dict(t=9.0, soft=4, halo=INDIGO, haloAmt=0.5, topAmt=0.15, runeGlow=0.4, glossAmt=0.4, **body(PALE, BLUE, NIGHT, mid2=INDIGO, coreShift=0)),
    dict(t=10.6, soft=28, scale=0.95, haloAmt=0.5, haloSize=110, fA=DEEP, fB=ORCHID, topAmt=0, runeAmt=0, runeGlow=0, glossAmt=0, **body(VIOLET, ORCHID, PINK, mid2=ORCHID, coreSize=115, coreLo=0.45)),
  ],
  "tide": [
    dict(t=0.0, halo=INDIGO, haloAmt=0.35, haloBias=0.9, fB=VIOLET, **body(SHADE, NIGHT, SHADE, mid2=NIGHT, coreShift=230)),
    dict(t=2.2, halo=VIOLET, haloAmt=0.5, haloBias=0.95, fB=LILAC, **body(DEEP, INDIGO, PINK, mid2=ORCHID, coreShift=170)),
    dict(t=4.6, halo=ORCHID, haloAmt=0.6, haloBias=0.7, fB=PALE, **body(VIOLET, BLUE, PALE, mid2=PINK, coreShift=70)),
    dict(t=6.6, halo=ORCHID, haloAmt=0.8, haloBias=0.5, fB=WHITE, glossAmt=0.3, gloss=WHITE, glossTop=0.9, glossSide=0.6, **body(LILAC, PINK, WHITE, mid2=PALE, coreShift=-10)),
    dict(t=8.6, halo=VIOLET, haloAmt=0.6, haloBias=0.1, fB=LILAC, top=WHITE, topAmt=0.45, topOff=90, topSize=55, glossAmt=0.15, **body(DEEP, VIOLET, PALE, mid2=LILAC, coreShift=-150)),
    dict(t=10.6, halo=INDIGO, haloAmt=0.35, haloBias=0.3, fB=VIOLET, topAmt=0, glossAmt=0, **body(SHADE, NIGHT, DEEP, mid2=SHADE, coreShift=-240)),
  ],
  "ink": [
    dict(t=0.0, bgTop="#efe9fc", bgBot="#d9cdf6", halo="#7a68b8", haloAmt=0.35, haloSize=70, haloBias=0.8, fA="#6a58a8", fB=DEEP, soft=4, **body(DEEP, NIGHT, NIGHT)),
    dict(t=3.0, haloAmt=0.4, **body(DEEP, NIGHT, VIOLET, coreSize=110, coreLo=0.5)),
    dict(t=5.4, halo=LILAC, haloAmt=0.6, haloBias=0.5, scale=1.02, **body(VIOLET, ORCHID, PALE, mid2=PINK, coreSize=105, coreLo=0.45)),
    dict(t=7.4, halo=LILAC, haloAmt=0.7, scale=1.03, fA=LILAC, fB=VIOLET, glossAmt=0.4, gloss=WHITE, glossTop=0.9, glossSide=0.6, **body(BLUE, PINK, WHITE, mid2=PALE, coreLo=0.4)),
    dict(t=9.6, halo="#7a68b8", haloAmt=0.4, haloBias=0.8, scale=1.0, fA="#6a58a8", fB=DEEP, glossAmt=0, **body(DEEP, NIGHT, DEEP, coreLo=0.55)),
  ],
  "spark": [
    dict(t=0.0, haloAmt=0.3, runeAmt=0.35, runeGlow=0.0, runeGlowSize=10, **body(DEEP, NIGHT, VOID)),
    dict(t=1.4, runeAmt=1, runeGlow=0.85, runeGlowSize=34, **body(DEEP, NIGHT, VOID)),
    dict(t=3.2, runeGlow=0.6, runeGlowSize=40, **body(DEEP, NIGHT, VIOLET, coreSize=60, coreLo=0.85, coreHi=1.0)),
    dict(t=5.2, runeGlow=0.4, halo=VIOLET, haloAmt=0.55, **body(BLUE, ORCHID, PALE, mid2=PINK, coreSize=95, coreLo=0.45, coreHi=0.95)),
    dict(t=7.0, halo=ORCHID, haloAmt=0.85, haloSize=95, fA=LILAC, fB=WHITE, glossAmt=0.4, gloss=WHITE, glossTop=0.9, glossSide=0.6, runeGlow=0.3, **body(WHITE, PINK, LILAC, mid2=PALE, coreLo=0.4)),
    dict(t=9.0, halo=VIOLET, haloAmt=0.6, haloSize=85, glossAmt=0.25, runeGlow=0.25, **body(PALE, BLUE, NIGHT, mid2=INDIGO, coreSize=110, coreLo=0.5)),
    dict(t=10.8, halo=DEEP, haloAmt=0.3, haloSize=80, fA=DEEP, fB=LILAC, glossAmt=0, runeAmt=0.35, runeGlow=0, **body(DEEP, NIGHT, VOID, coreLo=0.55)),
  ],
}

for name, keys in variants.items():
    json.dump({"length": 12, "defaults": common, "keys": keys}, open(os.path.join(here, f"r2-{name}-{motif}.json" if motif else f"r2-{name}.json"), "w"), indent=1)
print("ok")
