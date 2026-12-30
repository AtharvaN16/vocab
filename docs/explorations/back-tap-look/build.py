import base64, json, pathlib, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = pathlib.Path(__file__).parent; ex = here.parent; one = ex / 'back-tap'; two = ex / 'back-tap-2'; img = here / 'img'
if len(sys.argv) > 1 and sys.argv[1] != '-':
    src = pathlib.Path(sys.argv[1]); box = json.loads((src / 'boxes.json').read_text()); size = {}
    def cut(f):
        n = f.stem; x, y, w, h = (round(v * 3) / 3 for v in box[n]); size[n] = (x, y, w, h)
        subprocess.run(['cwebp', '-quiet', '-q', '92', '-alpha_q', '100', '-crop', *(str(round(v * 3)) for v in (x, y, w, h)), str(f), '-o', str(img / f'{n}.webp')], check=True)
    with ThreadPoolExecutor(6) as p: list(p.map(cut, [f for f in src.glob('*.png') if f.stem in box]))
    (here / 'size.json').write_text(json.dumps(size))
size = json.loads((one / 'size.json').read_text()) | json.loads((two / 'size.json').read_text()) | json.loads((here / 'size.json').read_text())
files = {f.stem: f for f in img.glob('*.webp')} | {n: two / f'img/{n}.webp' for n in ('blurred', 'keysLight', 'cancelDone', 'cancelAdd', 'field', 'fieldTyped')} | {'book': one / 'img/book.webp', 'status': ex / 'word-cards-next/img/status.webp'}; size['status'] = (0, 0, 375, 44)
page = (here / 'page.src.html').read_text().replace('/*engine.js*/', (two / 'engine.js').read_text()).replace('/*looks.js*/', (here / 'looks.js').read_text())
page = page.replace('__IMG__', json.dumps({n: 'data:image/webp;base64,' + base64.b64encode(f.read_bytes()).decode() for n, f in sorted(files.items())})).replace('__SIZE__', json.dumps({n: size[n] for n in files})).replace('__WIDTHS__', (two / 'widths.json').read_text())
(ex / 'back-tap-look.html').write_text(page); print(len(files), 'pictures,', len(page) // 1024, 'KB')
if len(sys.argv) > 2: pathlib.Path(sys.argv[2]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js"></script>', '').replace('<body>', '<body class="inline">'))
