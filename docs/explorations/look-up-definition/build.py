import base64, json, pathlib, subprocess, sys
here = pathlib.Path(__file__).parent
CARD, KEYS = (30, 300, 315, 424), (20, 722, 335, 60)
SOFT = {f'soft{n}': (0, 0, 375, 480) for n in (2, 4, 6, 8)}
CROP = SOFT | {'sheet': (0, 240, 375, 572), 'shadow': CARD, 'surface': CARD, 'ghost': CARD, 'title': (70, 338, 236, 330), 'sentence': (70, 338, 236, 330),
        'search': (0, 0, 375, 480), 'prompt': (30, 124, 320, 48), 'typed': (30, 124, 320, 48), 'searching': (100, 280, 175, 40),
        'keyboard': (0, 477, 375, 335), 'bar': (0, 0, 375, 44), 'looking': (70, 338, 236, 330), 'meaning': (70, 338, 236, 330), 'status': (100, 280, 175, 40)}
if len(sys.argv) > 1:
    for f in sorted(pathlib.Path(sys.argv[1]).glob('*.png')):
        x, y, w, h = CROP.get(f.stem, KEYS)
        subprocess.run(['cwebp', '-quiet', '-q', '95', '-alpha_q', '100', '-crop', str(x * 3), str(y * 3), str(w * 3), str(h * 3), f, '-o', here / 'img' / (f.stem + '.webp')], check=True)
    (here / 'widths.json').write_text((pathlib.Path(sys.argv[1]) / 'widths.json').read_text())
files = sorted((here / 'img').glob('*.webp'))
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in files}
page = (here / 'page.src.html').read_text()
for k, v in {'__IMG__': json.dumps(imgs), '__BOX__': json.dumps({p.stem: CROP.get(p.stem, KEYS) for p in files}),
             '__WIDTHS__': (here / 'widths.json').read_text(), '__FRAG__': json.dumps((here / 'light.frag').read_text())}.items(): page = page.replace(k, v)
(here.parent / 'look-up-definition.html').write_text(page)
if len(sys.argv) > 2: pathlib.Path(sys.argv[2]).write_text(page.replace('<body>', '<body class="inline">').replace('html { background: #0c0c0c; }', '').replace('min-height: 100vh; ', ''))
print(len(files), 'images', len(page))
