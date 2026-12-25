import base64, json, pathlib, re
here = pathlib.Path(__file__).parent
src = (here / 'page.src.html').read_text()
files = {p.stem: p for d in (here.parent / 'translate-search/img', here / 'img') for p in d.glob('*.webp')}
used = {n: p for n, p in files.items() if re.search(r"['\"`]%s['\"`]" % re.escape(n), src) or n.startswith(('c-12-', 'glyph-', 'lens-', 'spark-'))}
imgs = {n: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for n, p in sorted(used.items())}
(here.parent / 'translate-halves.html').write_text(src.replace('__IMG__', json.dumps(imgs)))
