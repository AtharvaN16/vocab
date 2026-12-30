import base64, pathlib, re, sys
here = pathlib.Path(__file__).parent
page = (here / 'page.src.html').read_text()
uri = lambda p: f'data:image/{p.suffix[1:]};base64,' + base64.b64encode(p.read_bytes()).decode()
files = [here.parent / f'quiz-blank/img/{n}.png' for n in ('x', 'next')] + sorted((here / 'img').glob('*.webp'))
for p in files: assert f'__{p.stem.upper()}__' in page, p; page = page.replace(f'__{p.stem.upper()}__', uri(p))
(here.parent / 'quiz-flow.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''); assert p.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
