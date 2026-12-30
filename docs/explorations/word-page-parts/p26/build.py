import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
sys.path.insert(0, str(here.parent / 'p16')); sys.dont_write_bytecode = True
from marks import MARKS
files = [p for d in ('p14', 'p21', 'p22') for p in sorted((here.parent / d / 'img').glob('*.webp'))]
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in files}
page = (here / 'page.src.html').read_text()
for name, value in (('__IMG__', imgs), ('__FRAG__', (here.parent / 'p22' / 'horizon.frag').read_text()), ('__LATIN__', MARKS['vatican'])):
    page = page.replace(name, json.dumps(value))
(here.parent / 'p26.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'p26_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
