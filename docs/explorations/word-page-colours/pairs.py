import json, math
def lin(c): c /= 255; return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
def unl(c): c = max(0, min(1, c)); return round(255 * (12.92 * c if c <= .0031308 else 1.055 * c ** (1 / 2.4) - .055))
def rgb(h): return [lin(int(h[i:i + 2], 16)) for i in (1, 3, 5)]
def lab(v):
    r, g, b = v; l = (.4122214708 * r + .5363325363 * g + .0514459929 * b) ** (1 / 3); m = (.2119034982 * r + .6806995451 * g + .1073969566 * b) ** (1 / 3); s = (.0883024619 * r + .2817188376 * g + .6299787005 * b) ** (1 / 3)
    return .2104542553 * l + .793617785 * m - .0040720468 * s, 1.9779984951 * l - 2.428592205 * m + .4505937099 * s, .0259040371 * l + .7827717662 * m - .808675766 * s
def hx(L, C, H):
    a, b = C * math.cos(math.radians(H)), C * math.sin(math.radians(H)); l = (L + .3963377774 * a + .2158037573 * b) ** 3; m = (L - .1055613458 * a - .0638541728 * b) ** 3; s = (L - .0894841775 * a - 1.291485548 * b) ** 3
    return '#%02x%02x%02x' % (unl(4.0767416621 * l - 3.3077115913 * m + .2309699292 * s), unl(-1.2684380046 * l + 2.6097574011 * m - .3413193965 * s), unl(-.0041960863 * l - .7034186147 * m + 1.707614701 * s))
def con(a, b): y = [sum(w * c for w, c in zip((.2126, .7152, .0722), rgb(h))) + .05 for h in (a, b)]; return max(y) / min(y)
"""Machado 2009, full deuteranopia"""
DEU = [[.367322, .860646, -.227968], [.280085, .672501, .047413], [-.01182, .04294, .968881]]
def far(a, b, blind=0):
    v = [[max(0, sum(m * c for m, c in zip(row, rgb(h)))) for row in DEU] if blind else rgb(h) for h in (a, b)]; return math.dist(lab(v[0]), lab(v[1])) * 100
def tone(on, ink): return dict(on=hx(*on), onInk=hx(*ink), off=hx(.31, on[1] * .42, on[2]), offInk=hx(.72, min(.06, ink[1] * .8 + .012), ink[2]), a=hx(.88, min(.08, on[1] + .02), on[2]), b=hx(.74, min(.12, on[1] * 1.5), on[2]))
P = dict(
    now=[dict(on='#1f5a43', onInk='#c8f3dc', off='#1f332b', offInk='#83b59d', a='#bdeed2', b='#6cc99d'), dict(on='#6c2039', onInk='#fbc3d6', off='#3a212a', offInk='#cb93a5', a='#ffc2c6', b='#ee5a66'), dict(on='#733c20', onInk='#ffd9c4', off='#3b291f', offInk='#c99c83', a='#ffd6c2', b='#e2906a')],
    navy=[tone((.37, .055, 260), (.86, .07, 58)), tone((.42, .068, 40), (.92, .035, 70)), tone((.42, .055, 85), (.9, .07, 92))],
    olive=[tone((.41, .05, 118), (.88, .085, 92)), tone((.37, .058, 342), (.86, .06, 355)), tone((.43, .06, 60), (.91, .05, 75))],
    teal=[tone((.4, .043, 195), (.9, .065, 172)), tone((.36, .065, 2), (.86, .06, 350)), tone((.43, .065, 70), (.92, .05, 85))],
    blue=[tone((.42, .048, 238), (.92, .035, 225)), tone((.45, .058, 85), (.94, .055, 95)), tone((.41, .06, 40), (.91, .04, 50))],
    greens=[tone((.46, .058, 155), (.95, .045, 150)), tone((.35, .036, 168), (.86, .06, 160)), tone((.4, .035, 125), (.91, .04, 120))],
    pine=[tone((.4, .04, 165), (.91, .035, 160)), tone((.46, .032, 75), (.94, .03, 80)), tone((.42, .04, 45), (.91, .03, 55))],
    slate=[tone((.42, .032, 250), (.92, .02, 245)), tone((.42, .048, 8), (.92, .03, 5)), tone((.42, .035, 60), (.92, .025, 65))],
    grey=[tone((.41, .015, 245), (.93, .01, 240)), tone((.41, .02, 55), (.93, .015, 65)), tone((.41, .012, 95), (.93, .01, 95))],
)
PAIRS = {k: dict(zip(('syn', 'ant', 'ori'), v)) for k, v in P.items()}
if __name__ == '__main__':
    for k, v in PAIRS.items():
        s, a = v['syn'], v['ant']; low = min(con(t['on'], t['onInk']) for t in v.values()), min(con(t['off'], t['offInk']) for t in v.values())
        print(f"{k:7} {s['on']} {a['on']} text saved {low[0]:.1f} new {low[1]:.1f} | tile on card: saved {min(con(t['on'],'#262626') for t in v.values()):.2f} new {min(con(t['off'],'#262626') for t in v.values()):.2f} | apart saved {far(s['on'],a['on']):.0f} blind {far(s['on'],a['on'],1):.0f}, new {far(s['off'],a['off']):.0f} blind {far(s['off'],a['off'],1):.0f}")
