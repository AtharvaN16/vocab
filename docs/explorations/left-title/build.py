"""Builds ../left-title.html from the pictures in img. With a path: also a version for the thread, without the page background."""
import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; ex = here.parent
b64 = lambda p: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: b64(p) for p in sorted((here / 'img').glob('*.webp'))}; imgs['status'] = b64(ex / 'collections-edit-open' / 'img' / 'status.webp')
page = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs))
(ex / 'left-title.html').write_text(page); print(len(page))
if len(sys.argv) > 1: pathlib.Path(sys.argv[1]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''))
