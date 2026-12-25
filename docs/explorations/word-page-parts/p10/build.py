import base64, json, pathlib
here = pathlib.Path(__file__).parent
kind = {'.webp': 'webp', '.png': 'png'}
imgs = {p.stem: f"data:image/{kind[p.suffix]};base64," + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').iterdir()) if p.suffix in kind}
(here.parent / 'p10.html').write_text((here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs)))
