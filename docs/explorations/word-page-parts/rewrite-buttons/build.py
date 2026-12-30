import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
files = [p for d in ('p14', 'p21', 'p22', 'p28') for p in sorted((here.parent / d / 'img').glob('*.webp'))]
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in files}
imgs |= {p.stem: 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.png'))}
page = (here / 'page.src.html').read_text()
for name, value in (('__IMG__', imgs), ('__FRAG__', (here.parent / 'p22' / 'horizon.frag').read_text())):
    page = page.replace(name, json.dumps(value))
(here.parent / 'rewrite-buttons.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'rewrite-buttons_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
