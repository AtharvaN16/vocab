import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
sys.path.insert(0, str(here.parent / 'p16')); from marks import MARKS
kind = {'.webp': 'webp', '.png': 'png'}
imgs = {p.stem: f"data:image/{kind[p.suffix]};base64," + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').iterdir()) if p.suffix in kind}
src = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs)).replace('__FLAGS__', json.dumps({'la': MARKS['vatican'], 'fr': MARKS['french'], 'en': MARKS['english']}))
(here.parent / 'p14.html').write_text(src)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'p14_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', src, flags=re.S))
