import base64, json, pathlib
here = pathlib.Path(__file__).parent
deck = here.parent / 'deck-bottom-keys' / 'img'
files = sorted((here / 'img').glob('*.webp')) + [deck / n for n in ('card.webp', 'heart.png', 's-ellipsis.png', 's-study-dumbbell.png', 'today.jpg')]
files.append(here.parent / 'word-page-parts' / 'p6' / 'img' / 'today-long.png')
kind = {'.jpg': 'jpeg', '.webp': 'webp', '.png': 'png'}
imgs = {p.stem: f'data:image/{kind[p.suffix]};base64,' + base64.b64encode(p.read_bytes()).decode() for p in files}
(here.parent / 'center-toast.html').write_text((here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs)))
