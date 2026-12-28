import base64, json, pathlib, subprocess, sys
here = pathlib.Path(__file__).parent
if len(sys.argv) > 1:
    for f in sorted(pathlib.Path(sys.argv[1]).glob('*.png')):
        subprocess.run(['cwebp', '-quiet', '-q', '92', '-alpha_q', '100', f, '-o', here / 'img' / (f.stem.replace('check-today', 'now') + '.webp')], check=True)
    subprocess.run(['cwebp', '-quiet', '-q', '94', here / 'today.png', '-o', here / 'img' / 'today.webp'], check=True)
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.webp'))}
(here.parent / 'word-not-found.html').write_text((here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs)))
print(len(imgs), 'images')
if len(sys.argv) > 2:
    small = pathlib.Path(sys.argv[2]); small.mkdir(exist_ok=True)
    for f in (here / 'img').glob('*.webp'):
        subprocess.run(['cwebp', '-quiet', '-q', '84', '-resize', '520', '0', f, '-o', small / f.name], check=True)
    imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted(small.glob('*.webp'))}
    page = (here / 'page.src.html').read_text().replace('html { background: #0c0c0c; }', '').replace('min-height: 100vh; ', '').replace('padding: 16px 24px; }', 'padding: 0; }').replace('innerWidth - 48', 'innerWidth - 18')
    page = page.replace('two = innerWidth <= 760', 'two = true').replace("wide ? (innerHeight - 72) / 812 : 1", "1")
    page = page.replace('height: calc(812px * var(--k)); border-radius: calc(46px * var(--k))', 'height: calc(596px * var(--k)); border-radius: calc(46px * var(--k))')
    page = page.replace('inset: 0; width: 100%; height: 100%;', 'left: 0; bottom: 0; width: 100%; height: auto;').replace('@media (max-width: 1000px) { #phones.two', '@media (min-width: 0px) { #phones.two')
    (small.parent / 'inline.html').write_text(page.replace('__IMG__', json.dumps(imgs)))
