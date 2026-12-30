import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent; parts = here.parent
used = 's-x s-ask s-save s-edit s-speaker look status keyboard trash tick plus undo turn motif syn ant'.split()
files = [p for d in ('p14', 'p21', 'p22', 'p28') for p in sorted((parts / d / 'img').glob('*.webp'))] + sorted((parts / 'hold-to-edit/img').glob('*.png')) + sorted((parts / 'edit-in-place/img').glob('*.*g'))
imgs = {p.stem.removeprefix('m-'): f'data:image/{p.suffix[1:].replace("jpg", "jpeg")};base64,' + base64.b64encode(p.read_bytes()).decode() for p in files if p.stem.removeprefix('m-') in used}
assert not set(used) - set(imgs), set(used) - set(imgs)
js = '\n'.join(p.read_text() for p in (parts / 'edit-in-place/base.js', here / 'films.js', here / 'phone.js', here / 'page.js'))
page = (here / 'page.src.html').read_text().replace('__IMG__', json.dumps(imgs)).replace('__JS__', js)
(parts / 'edit-sheet.html').write_text(re.sub(r'/\*FRAME\*/|/\*END\*/', '', page)); print(len(page))
if len(sys.argv) > 1:
    pathlib.Path(sys.argv[1]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/|/\*FRAME\*/.*?/\*END\*/', '', page, flags=re.S).replace('padding: 12px 24px; }', 'padding: 0; }').replace('const nested = ', 'const nested = true || '))
