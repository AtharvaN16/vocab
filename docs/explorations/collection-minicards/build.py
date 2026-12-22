import base64, json, pathlib
here = pathlib.Path(__file__).parent / 'hifi'
def enc(p):
    mime = 'image/jpeg' if p.suffix == '.jpg' else 'image/png'
    return f'data:{mime};base64,' + base64.b64encode(p.read_bytes()).decode()
imgs = {p.stem: enc(p) for p in sorted(here.glob('con-*.jpg'))}
imgs['header'] = enc(here / 'header.png')
page = (here.parent / 'page.src.html').read_text()
(here.parent.parent / 'collection-minicards.html').write_text(page.replace('__IMG__', json.dumps(imgs)))
