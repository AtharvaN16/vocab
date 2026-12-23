import base64, json, pathlib
here = pathlib.Path(__file__).parent
def enc(p):
    return 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted((here / 'img').glob('*.png'))}
imgs |= {'sym/' + p.stem: enc(p) for p in sorted((here / 'img' / 'sym').glob('*.png'))}
page = (here / 'page.src.html').read_text()
(here.parent / 'card-drop-zones.html').write_text(page.replace('__IMG__', json.dumps(imgs)))
start = page.index('/* picker: verbatim'); end = page.index('</style>')
picker_css = page[start:end]
start = page.index('// picker wiring'); end = page.index('</script>')
picker_js = page[start:end]
r2 = (here / 'r2.src.html').read_text().replace('/*PICKER_CSS*/', picker_css).replace('//PICKER_JS', picker_js)
(here.parent / 'card-drop-zones-r2.html').write_text(r2.replace('__IMG__', json.dumps(imgs)))
r3 = (here / 'r3.src.html').read_text().replace('/*PICKER_CSS*/', picker_css).replace('//PICKER_JS', picker_js)
(here.parent / 'card-drop-zones-r3.html').write_text(r3.replace('__IMG__', json.dumps(imgs)))
hifi = (here / 'hifi.src.html').read_text().replace('/*PICKER_CSS*/', picker_css).replace('//PICKER_JS', picker_js.replace('requested - 1 : 0)', 'requested - 1 : 1)'))
(here.parent / 'card-drop-zones-hifi.html').write_text(hifi.replace('__IMG__', json.dumps(imgs)))
rel = (here / 'release.src.html').read_text().replace('/*PICKER_CSS*/', picker_css).replace('//PICKER_JS', picker_js)
(here.parent / 'card-drop-release.html').write_text(rel.replace('__IMG__', json.dumps(imgs)))
cho = (here / 'choreo.src.html').read_text().replace('/*PICKER_CSS*/', picker_css).replace('//PICKER_JS', picker_js.replace('requested - 1 : 0)', 'requested - 1 : 1)'))
(here.parent / 'card-drop-choreo.html').write_text(cho.replace('__IMG__', json.dumps(imgs)))
touch = (here / 'touch.src.html').read_text()
(here.parent / 'card-drop-touch.html').write_text(touch.replace('__IMG__', json.dumps(imgs)))
