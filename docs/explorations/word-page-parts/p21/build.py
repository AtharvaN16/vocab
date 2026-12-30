import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
files = sorted((here.parent / 'p14' / 'img').glob('*.webp')) + sorted((here / 'img').glob('*.webp'))
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in files}
page = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs))
(here.parent / 'p21.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'p21_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
