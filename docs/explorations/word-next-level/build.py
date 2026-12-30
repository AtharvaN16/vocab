import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(here.parent / 'word-page-parts' / 'p16'))
from marks import MARKS
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.webp'))}
page = (here / 'page.src.html').read_text()
for name in ['page.css', 'base.js', 'shape.js', 'concepts.js']:
    page = page.replace(f'/*{name}*/', (here / name).read_text())
page = page.replace('__IMG__', json.dumps(imgs)).replace('__LATIN__', json.dumps(MARKS['vatican']))
(here.parent / 'word-next-level.html').write_text(page)
if len(sys.argv) > 1:
    pathlib.Path(sys.argv[1]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
