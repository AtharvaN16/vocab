import base64, pathlib
here = pathlib.Path(__file__).parent; ex = here.parent
ICONS = {'status': 'collections-edit-open/img/status.webp', 'x': 'word-next-level/img/s-x.webp', 'check': 'word-page-parts/p7/img/s-check.webp', 'undo': 'describe-collection-2/img/g-undo.webp', 'pencil': 'collections-edit-open/img/g-pencil.webp',
         'lens': 'deck-bottom-keys/img/s-lens.png', 'cards': 'card-open/img/d-cards.webp', 'shuffle': 'card-open/img/d-shuffle.webp', 'dumb': 'deck-bottom-keys/img/s-study-dumbbell.png', 'plus': 'word-page-parts/p7/img/s-plus.webp'}
uri = lambda p: f"url(data:image/{p.suffix[1:]};base64,{base64.b64encode(p.read_bytes()).decode()})"
page = (here / 'page.src.html').read_text().replace('__ICONS__', ' '.join(f'--i-{n}: {uri(ex / p)};' for n, p in ICONS.items()))
for f in ('engine.js', 'flows.js'): page = page.replace(f'/*{f}*/', (here / f).read_text())
(ex / 'card-wall.html').write_text(page); print(len(page))
