import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
parts = here.parent / 'word-page-parts'
sys.path.insert(0, str(parts / 'p16')); sys.dont_write_bytecode = True
from marks import MARKS
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((parts / 'p14' / 'img').glob('*.webp'))}
page = (here / 'page.src.html').read_text().replace('/*engine.js*/', (here / 'engine.js').read_text()).replace('/*paint.js*/', (here / 'paint.js').read_text()).replace('/*concepts.js*/', (here / 'concepts.js').read_text()).replace('__IMG__', json.dumps(imgs)).replace('__LATIN__', json.dumps(MARKS['vatican']))
(here.parent / 'pile-open.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'pile_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
