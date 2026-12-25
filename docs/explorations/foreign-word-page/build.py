import base64, json, pathlib, re
here = pathlib.Path(__file__).parent; up = here.parent
src = (here / 'page.src.html').read_text()
dirs = [up / 'translate-search/img', up / 'translate-halves/img', up / 'word-page-parts/p9/img']
files = {p.stem: p for d in dirs for p in d.iterdir() if p.suffix in ('.webp', '.png')}
imgs = {n: f"data:image/{p.suffix[1:]};base64," + base64.b64encode(p.read_bytes()).decode() for n, p in sorted(files.items()) if re.search(r"['\"`]%s['\"`]" % re.escape(n), src)}
(up / 'foreign-word-page.html').write_text(src.replace('__IMG__', json.dumps(imgs)))
print(len(imgs), 'images')
