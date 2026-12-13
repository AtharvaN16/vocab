import base64, json, pathlib
here = pathlib.Path(__file__).parent
imgs = json.dumps({p.stem: 'data:image/png;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.png'))})
page = (here / 'page.src.html').read_text()
start = page.index('.proto-picker {'); end = page.index('.proto-picker[data-position="top"]'); end = page.index('\n', end) + 1
picker_css = page[start:end]
(here.parent / 'pinch-collections-picker.html').write_text(page.replace('__IMG__', imgs))
rows = (here / 'rows.src.html').read_text().replace('/*PICKER*/', picker_css).replace('__IMG__', imgs)
(here.parent / 'collection-rows-picker.html').write_text(rows)
