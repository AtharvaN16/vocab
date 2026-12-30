import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; used = 's-x s-ask s-save s-edit s-speaker status keyboard trash tick send plus undo rewrite turn pile motif'.split()
files = [p for d in ('p14', 'p21', 'p22', 'p28') for p in sorted((here.parent / d / 'img').glob('*.webp'))] + sorted((here.parent / 'hold-to-edit/img').glob('*.png')) + sorted((here / 'img').glob('*.*g'))
imgs = {p.stem: f'data:image/{p.suffix[1:].replace('jpg', 'jpeg')};base64,' + base64.b64encode(p.read_bytes()).decode() for p in files if p.stem in used}
assert not set(used) - set(imgs), set(used) - set(imgs)
js = '\n'.join((here / n).read_text() for n in ('base.js', 'data.js', 'sim.js', 'phone.js', 'page.js'))
page = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs)).replace('__JS__', js)
(here.parent / 'examples-together.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'examples-together_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">')); (pathlib.Path(sys.argv[1]) / 'examples.js').write_text(js)
print(len(page))
