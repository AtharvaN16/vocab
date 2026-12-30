import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.webp'))}
page = (here / 'page.src.html').read_text()
for name in ['engine', 'stack', 'paint', 'versions']: page = page.replace(f'/*{name}.js*/', (here / f'{name}.js').read_text())
page = page.replace('__IMG__', json.dumps(imgs))
(here.parent / 'pile-one-stack.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'stack_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
