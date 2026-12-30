import base64, json, pathlib, sys
here = pathlib.Path(__file__).parent


def build(src, out):
    imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.webp'))}
    page = (src / 'page.src.html').read_text()
    for name in ('engine.js', 'concepts.js', 'panel.js'):
        page = page.replace(f'/*{name}*/', (src / name if (src / name).exists() else here / name).read_text())
    for key, value in {'__PATHS__': (here / 'img/paths.json').read_text(), '__RECTS__': (here / 'img/rects.json').read_text(), '__IMG__': json.dumps(imgs)}.items():
        page = page.replace(key, value)
    (here.parent / out).write_text(page)


build(here, 'card-open.html')
build(here / 'one', 'card-open-one.html')
