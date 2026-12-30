import base64, json, pathlib, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = pathlib.Path(__file__).parent; ex = here.parent; img = here / 'img'
if len(sys.argv) > 1:
    src = pathlib.Path(sys.argv[1]); box = json.loads((src / 'boxes.json').read_text()); full = {'deck': (0, 150, 375, 550), 'search': (0, 0, 375, 480), 'toast': (72, 300, 231, 231)}; size = {}
    def one(f):
        n = f.stem
        if n in ('w0', 'w1', 'w2', 'w3', 'say', 'deckCard'): size[n] = box[n]
        if n == 'deckCard': return
        x, y, w, h = full.get(n) or (int(box[n][0]) - 1, int(box[n][1]) - 1, int(box[n][2]) + 4, int(box[n][3]) + 4)
        x, y = max(0, x), max(0, y); w, h = min(375 - x, w), min(812 - y, h); size[n + '-pic' if n[0] == 'w' else n] = (x, y, w, h)
        subprocess.run(['cwebp', '-quiet', '-q', '90', '-alpha_q', '100', '-crop', *map(str, (x * 3, y * 3, w * 3, h * 3)), str(f), '-o', str(img / f'{n}.webp')], check=True)
    with ThreadPoolExecutor(6) as p: list(p.map(one, src.glob('*.png')))
    (here / 'size.json').write_text(json.dumps(size)); (here / 'widths.json').write_text((src / 'widths.json').read_text())
size = json.loads((here / 'size.json').read_text()); files = {f.stem: f for f in img.glob('*.webp')}
files['keyboard'] = ex / 'look-up-definition/img/keyboard.webp'; size['keyboard'] = (0, 477, 375, 335)
for n, r in {'k-settings': (20, 52, 48, 48), 'k-plus': (307, 52, 48, 48), 'k-list': (20, 710, 56, 56), 'k-shuffle': (123.5, 706, 128, 64), 'k-study': (299, 710, 56, 56), 'status': (0, 0, 375, 44)}.items(): files[n] = ex / f'word-cards-next/img/{n}.webp'; size[n] = r
page = (here / 'page.src.html').read_text()
for n in ('engine.js', 'concepts.js'): page = page.replace(f'/*{n}*/', (here / n).read_text())
page = page.replace('__IMG__', json.dumps({n: 'data:image/webp;base64,' + base64.b64encode(f.read_bytes()).decode() for n, f in sorted(files.items())})).replace('__SIZE__', json.dumps(size)).replace('__WIDTHS__', (here / 'widths.json').read_text())
(ex / 'back-tap.html').write_text(page); print(len(files), 'pictures,', len(page) // 1024, 'KB')
if len(sys.argv) > 2: pathlib.Path(sys.argv[2]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
