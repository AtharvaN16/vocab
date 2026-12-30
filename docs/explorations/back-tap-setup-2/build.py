import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
data = lambda f: 'data:image/webp;base64,' + base64.b64encode(f.read_bytes()).decode()
img = {f.stem: data(f) for f in sorted((here / 'img').glob('*.webp'))} | {'old-' + f.stem: data(f) for f in sorted((here.parent / 'back-tap-setup/img').glob('*.webp'))}
page = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(img))
(here.parent / 'back-tap-setup-2.html').write_text(page); print(len(img), 'pictures,', len(page) // 1024, 'KB')
if len(sys.argv) > 1: pathlib.Path(sys.argv[1]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', '').replace('<body>', '<body class="inline">'))
