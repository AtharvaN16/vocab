import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
b64 = lambda p, kind: f'data:{kind};base64,' + base64.b64encode(p.read_bytes()).decode()
fonts = ''.join(f"@font-face{{font-family:'{p.stem}';src:url({b64(p, 'font/woff2')});font-weight:100 900}}" for p in sorted((here.parent / 'quiz-blank/fonts').glob('Caveat.woff2')))
page = (here / 'page.src.html').read_text().replace('/*fonts*/', fonts)
for n in ('x', 'next'): page = page.replace(f'__{n.upper()}__', b64(here.parent / f'quiz-blank/img/{n}.png', 'image/png'))
(here.parent / 'quiz-blank-3.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''); assert p.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
