import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
kind = {'.webp': 'webp', '.png': 'png'}
imgs = {p.stem: f"data:image/{kind[p.suffix]};base64," + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').iterdir()) if p.suffix in kind}
page = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs))
(here.parent / 'p11.html').write_text(page)
if len(sys.argv) > 1:
    page = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S)
    pathlib.Path(sys.argv[1]).write_text(page)
