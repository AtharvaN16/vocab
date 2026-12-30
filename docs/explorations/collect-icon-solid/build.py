"""Puts the pull of ../card-drop-land, icons.js and the pictures into ../collect-icon-solid.html. Give a path to also get a copy for a thread."""
import base64, pathlib, re, sys
here = pathlib.Path(__file__).parent; old = here.parent / 'card-drop-land'
light = (here.parent / 'ask-backlight/light.js').read_text(); light = "const VERT = 'attribute vec2 a; varying vec2 v; void main(){ v = a; gl_Position = vec4(a, 0., 1.); }';\n" + light[light.index('function program('):light.index('\n}\n', light.index('function program(')) + 3]
page = (here / 'page.src.html').read_text()
for k, f in (('SIM', old / 'sim.js'), ('ICONS', here / 'icons.js')): assert page.count(f'/*{k}*/') == 1, k; page = page.replace(f'/*{k}*/', f.read_text())
page = page.replace('/*LIGHT*/', light)
for n in set(re.findall(r'__([A-Z0-9-]+)__', page)): page = page.replace(f'__{n}__', 'data:image/webp;base64,' + base64.b64encode((old / f'img/{n.lower()}.webp').read_bytes()).decode())
(here.parent / 'collect-icon-solid.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    page = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''); assert page.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(page.replace('<body>', '<body class="inline">'))
