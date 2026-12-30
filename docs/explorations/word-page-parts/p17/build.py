import base64, json, pathlib, re, sys
here = pathlib.Path(__file__).parent
sys.path.insert(0, str(here.parent / 'p16')); from marks import MARKS
b64 = lambda p, kind: f'data:{kind};base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: b64(p, 'image/webp') for p in sorted((here.parent / 'p14' / 'img').glob('*.webp'))}
flags = {'la': MARKS['vatican'], 'fr': MARKS['french'], 'en': MARKS['english'], 'es': MARKS['spanish']}
voice = json.loads((here / 'voice' / 'times.json').read_text())
for i, v in enumerate(voice): v['src'] = b64(here / 'voice' / f'v{i}.m4a', 'audio/mp4')
page = (here / 'page.src.html').read_text()
for key, value in (('__IMG__', imgs), ('__FLAGS__', flags), ('__VOICE__', voice)): page = page.replace(key, json.dumps(value))
(here.parent / 'p17.html').write_text(page)
if len(sys.argv) > 1:
    (pathlib.Path(sys.argv[1]) / 'p17_inline.html').write_text(re.sub(r'/\*alone\*/.*?/\*end\*/', '', page, flags=re.S).replace('<body>', '<body class="inline">'))
print(len(page))
