import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
parts = here.parent / 'word-page-parts'
sys.path.insert(0, str(parts / 'p16')); sys.dont_write_bytecode = True
from marks import MARKS
files = [*sorted((parts / 'p14' / 'img').glob('*.webp')), here / 'img' / 'face.webp']
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in files}
flags = {n: MARKS[k] for n, k in {'Latin': 'vatican'}.items()}
page = (here / 'page.src.html').read_text()
for name in ('pictures', 'cards'):
    page = page.replace(f'/*{name}.js*/', (here / f'{name}.js').read_text().strip())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__FLAGS__', json.dumps(flags))
(here.parent / 'leaning-cards.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'leaning_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
