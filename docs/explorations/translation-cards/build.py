import base64, json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).parent
src = (here / 'page.src.html').read_text()
def data(files): return json.dumps({p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in files})
files = sorted((here / 'img').glob('*.webp'))
(here.parent / 'translation-cards.html').write_text(src.replace('__IMG__', data(files)))
if len(sys.argv) > 1:
    small = pathlib.Path(tempfile.mkdtemp())
    for f in files: subprocess.run(['cwebp', '-quiet', '-q', '88', '-resize', '460', '0', f, '-o', small / f.name], check=True)
    inline = src.replace('html { background: #0c0c0c; }', '').replace('min-height: 100vh; ', '').replace('padding: 16px 24px; }\n.panel', 'padding: 0; }\n.panel').replace('innerWidth - 48', 'innerWidth - 20')
    (pathlib.Path(sys.argv[1]) / 'translation-cards-inline.html').write_text(inline.replace('__IMG__', data(sorted(small.glob('*.webp')))))
print(len(files), 'images')
