"""Builds ../left-title-2.html. The deck and today's headers are the pictures of round 1. With a path: also a version for the thread."""
import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; ex = here.parent
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: b64(p) for p in sorted((here / 'img').glob('*.webp')) + sorted((ex / 'left-title' / 'img').glob('today-*.webp'))}; imgs['status'] = b64(ex / 'collections-edit-open' / 'img' / 'status.webp')
page = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs)).replace('__HIGH__', (here / 'heights.json').read_text())
(ex / 'left-title-2.html').write_text(page); print(len(page))
if len(sys.argv) > 1: pathlib.Path(sys.argv[1]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''))
