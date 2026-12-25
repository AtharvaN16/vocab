import base64, json, pathlib
here = pathlib.Path(__file__).parent
art = here.parent / 'deck-bottom-keys' / 'img'
kind = {'.jpg': 'jpeg', '.webp': 'webp', '.png': 'png'}
files = sorted((here / 'img').glob('*.png')) + [art / 'card.webp', art / 'today.jpg']
imgs = {p.stem: f"data:image/{kind[p.suffix]};base64," + base64.b64encode(p.read_bytes()).decode() for p in files}
for src, out in [('page.src.html', 'deck-icons.html'), ('page2.src.html', 'deck-icons-2.html'), ('page3.src.html', 'deck-icons-3.html')]:
    (here.parent / out).write_text((here / src).read_text().replace('__IMG__', json.dumps(imgs)))
