import json, os
here = os.path.dirname(os.path.abspath(__file__))
loop = json.load(open(os.path.join(here, "r4-morph.json")))
GLOW = {"ring": {"halo": "#8a7ccc", "haloAmt": 0.75}, "pillow": {"halo": "#9a8cd8", "haloAmt": 0.8}, "bleed": {"halo": "#8a7ccc", "haloAmt": 0.45, "haloSize": 60}}
BLUR = ["soft", "haloSize", "coreSize", "plumeSize", "soft2", "edgeSize", "topSize", "runeGlowSize"]
SIZE = ["hw", "hh", "boxR"]

def logo(name, k):
    d = json.load(open(os.path.join(here, "..", "icons", f"icon-{name}.json")))
    v = dict(d["defaults"]); v.update(d["keys"][0]); v.pop("t", None)
    for f in SIZE + BLUR:
        if f in v: v[f] = v[f] * (k if f in SIZE else k ** 0.6)
    v.update({"runeAmt": 0, "runeGlow": 0, "circ": 0, "diam": 0, "arch": 0, "bgDark": 1, "cornerAmt": 0,
              "bgTop": "#000000", "bgBot": "#000000", "dx": 0, "dy": 0, "scale": 1, "plumeAmt": 0})
    v.update(GLOW.get(name, {}))
    return v

for name, k in [("ring", 0.46), ("pillow", 0.46), ("bleed", 0.3)]:
    d = json.loads(json.dumps(loop))
    d["defaults"]["bgDark"] = 0.82
    for key in d["keys"]: key.setdefault("bgDark", 0.82)
    end = logo(name, k)
    for kk in end:
        if kk not in d["defaults"]: d["defaults"][kk] = end[kk]
    d["keys"].append(dict(end, t=13.6))
    d["keys"].append(dict(end, t=16.5))
    d["length"] = 16.5
    json.dump(d, open(os.path.join(here, f"r5-intro-{name}.json"), "w"), indent=1)
print("ok")
