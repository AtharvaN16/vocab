import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
sys.path.insert(0, str(here.parent / 'word-page-parts' / 'p16')); sys.dont_write_bytecode = True
from marks import MARKS
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here.parent / 'word-page-parts' / 'p14' / 'img').glob('*.webp'))}
page = (here / 'page.src.html').read_text()
for k, v in {'__IMG__': json.dumps(imgs), '__LATIN__': json.dumps(MARKS['vatican']), '__FRAG__': json.dumps((here / 'light.frag').read_text())}.items(): page = page.replace(k, v)
(here.parent / 'generate-light.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'generate_light_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
