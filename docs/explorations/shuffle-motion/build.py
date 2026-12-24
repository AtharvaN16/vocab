import base64, json, pathlib
here = pathlib.Path(__file__).parent
art = here.parent / 'deck-bottom-keys' / 'img'
names = ['card.webp', 'heart.png', 's-ellipsis.png', 's-study-dumbbell.png', 'today.jpg']
kind = {'.jpg': 'jpeg', '.webp': 'webp', '.png': 'png'}
imgs = {pathlib.Path(n).stem: f"data:image/{kind[pathlib.Path(n).suffix]};base64," + base64.b64encode((art / n).read_bytes()).decode() for n in names}
(here.parent / 'shuffle-motion.html').write_text((here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs)))
