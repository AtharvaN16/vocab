import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
parts = here.parent / 'word-page-parts'
sys.path[:0] = [str(parts / 'p16'), str(here)]; sys.dont_write_bytecode = True
from marks import MARKS
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((parts / 'p14' / 'img').glob('*.webp'))}
imgs['keyboard'] = 'data:image/webp;base64,' + base64.b64encode((parts / 'p21' / 'img' / 'keyboard.webp').read_bytes()).decode()
from pairs import PAIRS
page = (here / 'page.src.html').read_text().replace('__PAIRS__', json.dumps(PAIRS)).replace('__IMG__', json.dumps(imgs)).replace('__LATIN__', json.dumps(MARKS['vatican']))
(here.parent / 'word-page-colours.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'colours_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
