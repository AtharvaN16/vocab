import base64, json, pathlib
here = pathlib.Path(__file__).parent
img = here.parent / 'gesture-hints' / 'img'
files = [p for p in sorted(img.glob('*.png')) if not p.stem.startswith('toast')] + sorted((here / 'img').glob('*.png'))
imgs = json.dumps({p.stem: 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode() for p in files})
ref = (here.parent / 'counter-word-list-picker.html').read_text()
start = ref.index('.proto-picker {'); end = ref.index('.proto-picker[data-position="top"]'); end = ref.index('\n', end) + 1
page = (here / 'page.src.html').read_text().replace('/*PICKER*/', ref[start:end]).replace('__IMG__', imgs)
(here.parent / 'gestures-page-picker.html').write_text(page)
