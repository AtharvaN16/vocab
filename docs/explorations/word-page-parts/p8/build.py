import base64, json, pathlib, sys
here = pathlib.Path(__file__).parent
kind = {'.webp': 'webp', '.png': 'png'}
pack = lambda d: {p.stem: f"data:image/{kind[p.suffix]};base64," + base64.b64encode(p.read_bytes()).decode() for p in sorted(pathlib.Path(d).iterdir()) if p.suffix in kind}
page = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(pack(here / 'img')))
# with a folder of reference crops as argument 1 and a target file as argument 2, a copy that shows them is written there
if len(sys.argv) > 2: pathlib.Path(sys.argv[2]).write_text(page.replace('const REF = {}', 'const REF = ' + json.dumps(pack(sys.argv[1]))))
else: (here.parent / 'p8.html').write_text(page)
