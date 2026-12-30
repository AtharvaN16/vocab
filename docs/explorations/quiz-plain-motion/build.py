import base64, pathlib, re, sys
here = pathlib.Path(__file__).parent
page = (here / 'page.src.html').read_text()
for n in ('x', 'next'): page = page.replace(f'__{n.upper()}__', 'data:image/png;base64,' + base64.b64encode((here.parent / f'quiz-blank/img/{n}.png').read_bytes()).decode())
(here.parent / 'quiz-plain-motion.html').write_text(page); print(len(page))
if len(sys.argv) > 1:
    p = re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', ''); assert p.count('<body>') == 1
    pathlib.Path(sys.argv[1]).write_text(p.replace('<body>', '<body class="inline">'))
