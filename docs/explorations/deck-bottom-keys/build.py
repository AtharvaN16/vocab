import base64, json, pathlib
here = pathlib.Path(__file__).parent
def enc(p):
    kind = {'.jpg': 'jpeg', '.webp': 'webp'}.get(p.suffix, 'png')
    return f'data:image/{kind};base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted((here / 'img').iterdir()) if p.suffix in ('.png', '.jpg', '.webp')}
src = here / 'page.src.html'
if src.exists():
    (here.parent / 'deck-bottom-keys.html').write_text(src.read_text().replace('__IMG__', json.dumps(imgs)))
