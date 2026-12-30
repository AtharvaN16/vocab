import base64, json, pathlib, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = pathlib.Path(__file__).parent; ex = here.parent; one = ex / 'back-tap'; img = here / 'img'
if len(sys.argv) > 1 and sys.argv[1] != '-':
    src = pathlib.Path(sys.argv[1]); box = json.loads((src / 'boxes.json').read_text()); size = {}
    def cut(f):
        n = f.stem; x, y, w, h = (round(v * 3) / 3 for v in box[n]); size[n] = (x, y, w, h)
        subprocess.run(['cwebp', '-quiet', '-q', '92', '-alpha_q', '100', '-crop', *(str(round(v * 3)) for v in (x, y, w, h)), str(f), '-o', str(img / f'{n}.webp')], check=True)
    with ThreadPoolExecutor(6) as p: list(p.map(cut, [f for f in src.glob('*.png') if f.stem in box])); size['blurred'] = (0, 0, 375, 440)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(one / 'img/book.webp'), '-vf', 'crop=1125:1320:0:0,scale=375:-1,gblur=sigma=13', '-frames:v', '1', '-quality', '60', str(img / 'blurred.webp')], check=True)
    # a light keyboard from the dark picture: page 28 to 214, keys 70 to 255, letters 255 to 0; the blue key stays, without its symbol
    lut = lambda c: f"if(gt(b(X,Y)-r(X,Y),60),{c}(X,Y),if(lt({c}(X,Y),70),214+(max({c}(X,Y),28)-28)*0.976,255-({c}(X,Y)-70)*1.378))"
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(ex / 'look-up-definition/img/keyboard.webp'), '-vf', f"drawbox=625:445:52:50:0x007AFF:fill,format=gbrap,geq=r='{lut('r')}':g='{lut('g')}':b='{lut('b')}':a='alpha(X,Y)'", '-frames:v', '1', '-quality', '92', str(img / 'keysLight.webp')], check=True)
    size['keysLight'] = (0, 477, 375, 335)
    (here / 'size.json').write_text(json.dumps(size)); (here / 'widths.json').write_text((src / 'widths.json').read_text())
size = json.loads((one / 'size.json').read_text()) | json.loads((here / 'size.json').read_text()); files = {f.stem: f for d in (one / 'img', img) for f in d.glob('*.webp')}
widths = json.loads((one / 'widths.json').read_text()) | json.loads((here / 'widths.json').read_text())
files['keyboard'] = ex / 'look-up-definition/img/keyboard.webp'; size['keyboard'] = (0, 477, 375, 335); files['status'] = ex / 'word-cards-next/img/status.webp'; size['status'] = (0, 0, 375, 44)
for n in ('box', 'boxPrompt', 'boxTyped', 'boxSaved', 'card', 'cardAdded', 'deck'): files.pop(n, None)
page = (here / 'page.src.html').read_text()
for n in ('engine.js', 'concepts.js'): page = page.replace(f'/*{n}*/', (here / n).read_text())
page = page.replace('__IMG__', json.dumps({n: 'data:image/webp;base64,' + base64.b64encode(f.read_bytes()).decode() for n, f in sorted(files.items())})).replace('__SIZE__', json.dumps(size)).replace('__WIDTHS__', json.dumps(widths))
(ex / 'back-tap-2.html').write_text(page); print(len(files), 'pictures,', len(page) // 1024, 'KB')
if len(sys.argv) > 2: pathlib.Path(sys.argv[2]).write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<script src="top-two-thirds.js" data-strip></script>', '').replace('<body>', '<body class="inline">'))
