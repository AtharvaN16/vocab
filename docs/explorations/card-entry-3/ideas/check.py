# check.py <parts folder> <out.html>: the ideas alone, with the two real screens beside them, for frame sheets and a comparison
import base64, json, pathlib, sys
here = pathlib.Path(__file__).parent; P = pathlib.Path(sys.argv[1])
d = lambda f: 'data:image/' + f.suffix[1:] + ';base64,' + base64.b64encode(f.read_bytes()).decode()
names = ['deck-bare', 'deck-pile', 'page-bare', 'page-white', 'big', 'small', 'copy0', 'copy1', 'copy2', 'copy3', 'copy4', 'meaning']
head = f'const INFO = {(P / "info.json").read_text()}, PIC = {json.dumps({n: d(P / (n + ".png")) for n in names})};\n'
ref = json.dumps({n: d(P / (n + '.png')) for n in ['deck', 'page']})
pathlib.Path(sys.argv[2]).write_text('<!doctype html><meta charset=utf-8><style>body{margin:0;background:#824;display:grid;gap:6px;font:600 13px system-ui;color:#fff}div{display:flex;gap:6px}canvas{display:block}</style><body><script>' + head + (here / 'ideas.js').read_text() + f'''
const REF = {ref};
async function sheet(ids, times, k) {{ document.body.innerHTML = ''; for (const id of ids) {{ const row = document.body.appendChild(document.createElement('div')); for (const t of times) {{ const p = new Phone(row, id); await p.size(k); p.c.style.width = 375 * k + 'px'; p.draw(t); }} }} return 'ok'; }}
async function same() {{ const o = {{}}; for (const [n, at] of [['deck', 0], ['page', 1]]) {{ const i = new Image(); i.src = REF[n]; await i.decode(); const a = canvas(750, 1624), g = a.getContext('2d'); g.drawImage(i, 0, 0); const A = g.getImageData(0, 0, 750, 1624).data;
  for (const id of Object.keys(CON)) {{ const f = new Phone(document.createElement('div'), id); f.S = 2; f.c.width = 750; f.c.height = 1624; f.L = await sizeSet(2); f.tmp = canvas(750, 1624); f.at(at); const B = f.g.getImageData(0, 0, 750, 1624).data; let s = 0, m = 0, far = 0; for (let j = 0; j < A.length; j += 4) {{ const e = Math.abs(A[j] - B[j]); s += e * e; if (e > 24) far++; }} (o[n] ??= {{}})[id] = (10 * Math.log10(65025 / (s / (A.length / 4)))).toFixed(1) + ' dB, ' + far; }} }} return JSON.stringify(o, null, 1); }}
window.ready = loadIdeas();
</script>''')
