import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; ex = here.parent; one = ex / 'back-tap'; two = ex / 'back-tap-2'; img = here / 'img'
# the big word and the big icon are drawn by pieces.swift; all other pictures are the ones of the look pages
last = ex / 'back-tap-look-2'; look = ex / 'back-tap-look-3'
high = json.loads((last / 'high.json').read_text()); size = {n: (20, 60, 335, h) for n, h in high.items() if n[-1] != 'D'} | {'askBold': (20, 60, 335, 34), 'iconBig': (0, 0, 84, 84), 'book': (0, 0, 375, 812), 'blurred': (0, 0, 375, 440), 'keysLight': (0, 477, 375, 335), 'status': (0, 0, 375, 44)}
files = {f.stem: f for d in (last / 'img', look / 'img', img) for f in d.glob('*.webp') if not f.stem.startswith(('askSign', 'askName', 'askBoth', 'askPlain', 'plain', 'sign'))} | {'book': one / 'img/book.webp', 'blurred': two / 'img/blurred.webp', 'keysLight': two / 'img/keysLight.webp', 'status': ex / 'word-cards-next/img/status.webp'}
page = (here / 'page.src.html').read_text().replace('/*engine.js*/', (two / 'engine.js').read_text()).replace('/*looks.js*/', (here / 'looks.js').read_text())
page = page.replace('__IMG__', json.dumps({n: 'data:image/webp;base64,' + base64.b64encode(f.read_bytes()).decode() for n, f in sorted(files.items())})).replace('__SIZE__', json.dumps(size)).replace('__WIDTHS__', (two / 'widths.json').read_text())
(ex / 'back-tap-motion.html').write_text(page); print(len(files), 'pictures,', len(page) // 1024, 'KB')
if len(sys.argv) > 2: pathlib.Path(sys.argv[2]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', '').replace('<body>', '<body class="inline">'))
