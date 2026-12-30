import json, base64, pathlib, re, sys
here = pathlib.Path(__file__).parent; parts = here.parent; inline = parts / 'edit-in-place'
# the inline editing is not copied: its own files are loaded as they are
source = (inline / 'build.py').read_text(); used = re.search(r"used = '([^']+)'", source)[1].split()
files = [p for d in ('p14', 'p21', 'p22', 'p28') for p in sorted((parts / d / 'img').glob('*.webp'))] + sorted((parts / 'hold-to-edit/img').glob('*.png')) + sorted((inline / 'img').glob('*.*g')) + sorted((parts.parent / 'card-open/img').glob('*.webp'))
imgs = {p.stem.removeprefix('m-'): f'data:image/{p.suffix[1:].replace("jpg", "jpeg")};base64,' + base64.b64encode(p.read_bytes()).decode() for p in files if p.stem.removeprefix('m-') in used}
assert not set(used) - set(imgs), set(used) - set(imgs)
style = (inline / 'page.src.html').read_text(); style = style[style.index('\n.scr {'):style.index('</style>')]; style = '\n'.join(l for l in style.split('\n') if not l.startswith('main {'))
js = '\n'.join(p.read_text() for p in [inline / n for n in ('base.js', 'data.js', 'sim.js', 'phone.js')] + [here / 'fold.js', here / 'page.js'])
hand = (inline / 'page.js').read_text(); js = js.replace('/*HANDS*/', hand[hand.index("let g = null;"):hand.index('/* ---- the page ---- */')])
page = (here / 'page.src.html').read_text().replace('/*INLINE*/', style).replace('__IMG__', json.dumps(imgs)).replace('__JS__', js)
(parts / 'order-one-change.html').write_text(re.sub(r'/\*FRAME\*/|/\*END\*/', '', page)); print(len(page))
if len(sys.argv) > 1: pathlib.Path(sys.argv[1]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/|/\*FRAME\*/.*?/\*END\*/', '', page, flags=re.S).replace('padding: 8px 16px; }', 'padding: 0; }').replace('const nested = ', 'const nested = true || '))
