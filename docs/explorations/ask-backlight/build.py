"""Puts the pictures, light.js and sim.js into ../ask-backlight.html. Give a path to also get a copy for a thread."""
import base64, pathlib, re, sys
here = pathlib.Path(__file__).parent
page = (here / 'page.src.html').read_text().replace('/*LIGHT*/', (here / 'light.js').read_text()).replace('/*SIM*/', (here / 'sim.js').read_text())
for p in [here.parent / f'quiz-flow/img/{n}.webp' for n in ('pile', 'top', 'bottom')] + sorted((here / 'img').glob('*.webp')):
    key = f'__{p.stem.upper()}__'; assert key in page, p; page = page.replace(key, 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode())
(here.parent / 'ask-backlight.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    page = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''); assert page.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(page.replace('<body>', '<body class="inline">'))
