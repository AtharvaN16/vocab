import base64, json, pathlib, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = pathlib.Path(__file__).parent; ex = here.parent; one = ex / 'back-tap'; two = ex / 'back-tap-2'; img = here / 'img'
if len(sys.argv) > 1 and sys.argv[1] != '-':
    src = pathlib.Path(sys.argv[1]); high = json.loads((src / 'high.json').read_text()); (here / 'high.json').write_text(json.dumps(high))
    web = lambda f, v, out, q: ['ffmpeg', '-v', 'error', '-y', '-i', str(f), '-vf', v, '-frames:v', '1', '-quality', str(q), str(img / f'{out}.webp')]
    jobs = [['cwebp', '-quiet', '-q', '92', '-alpha_q', '100', str(src / f'{n}.png'), '-o', str(img / f'{n}.webp')] for n in high]
    # dark mode: the book page with its colours turned round, and the dark keyboard without the symbol on its blue key
    jobs += [web(one / 'img/book.webp', 'negate', 'bookD', 88), web(two / 'img/blurred.webp', 'negate', 'blurredD', 60), web(ex / 'look-up-definition/img/keyboard.webp', 'drawbox=625:445:52:50:0x007AFF:fill', 'keysLightD', 92)]
    with ThreadPoolExecutor(6) as p: list(p.map(lambda j: subprocess.run(j, check=True), jobs))
high = json.loads((here / 'high.json').read_text()); size = {n: (20, 60, 335, h) for n, h in high.items() if n[-1] != 'D'} | {'book': (0, 0, 375, 812), 'blurred': (0, 0, 375, 440), 'keysLight': (0, 477, 375, 335), 'status': (0, 0, 375, 44)}
files = {f.stem: f for f in img.glob('*.webp')} | {'book': one / 'img/book.webp', 'blurred': two / 'img/blurred.webp', 'keysLight': two / 'img/keysLight.webp', 'status': ex / 'word-cards-next/img/status.webp'}
page = (here / 'page.src.html').read_text().replace('/*engine.js*/', (two / 'engine.js').read_text()).replace('/*looks.js*/', (here / 'looks.js').read_text())
page = page.replace('__IMG__', json.dumps({n: 'data:image/webp;base64,' + base64.b64encode(f.read_bytes()).decode() for n, f in sorted(files.items())})).replace('__SIZE__', json.dumps(size)).replace('__WIDTHS__', (two / 'widths.json').read_text())
(ex / 'back-tap-look-2.html').write_text(page); print(len(files), 'pictures,', len(page) // 1024, 'KB')
if len(sys.argv) > 2: pathlib.Path(sys.argv[2]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', '').replace('<body>', '<body class="inline">'))
