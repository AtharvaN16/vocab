import base64, json, pathlib, sys
here = pathlib.Path(__file__).parent
parts = here.parent / 'word-page-parts'
sys.path.insert(0, str(parts / 'p16')); from marks import MARKS
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((parts / 'p14/img').glob('*.webp'))}
code = '\n'.join((here / f).read_text() for f in ('core.js', 'concepts.js', 'gravity.js', 'panel.js'))
page = (here / 'page.src.html').read_text().replace('__CODE__', code).replace('__IMG__', json.dumps(imgs)).replace('__FLAGS__', json.dumps({'la': MARKS['vatican'], 'fr': MARKS['french']}))
(here.parent / 'related-words.html').write_text(page)
print(len(page))
