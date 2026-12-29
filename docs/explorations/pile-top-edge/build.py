import base64, json, pathlib
here = pathlib.Path(__file__).parent
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.webp'))}
page = (here / 'page.src.html').read_text()
for name in ['paint', 'concepts']: page = page.replace(f'/*{name}.js*/', (here / f'{name}.js').read_text())
page = page.replace('__IMG__', json.dumps(imgs))
(here.parent / 'pile-top-edge.html').write_text(page)
print(len(page))
import sys
if len(sys.argv) > 1:
    css = '''
:root { --fg: var(--foreground, #dadada); --dim: var(--muted-foreground, #8c8c8c); --key: var(--secondary, #1e1e1e); --bg: var(--background, #0c0c0c); } body { background: none; }
main, main.one, main.two { display: flex; flex-direction: column; align-items: center; min-height: 0; padding: 0; gap: 18px; } .panel { display: contents; } .panel > div { width: 100%; } .panel > div:first-child { order: 0; display: grid; grid-template-columns: 1fr 210px; gap: 4px 20px; align-items: center; } #now { grid-column: 1; grid-row: 2; margin: 0; } .seg[data-k=speed] { grid-column: 2; grid-row: 1; }
.phones { order: 2; } .grid { order: 1; width: 100%; } main #note { order: 3; min-height: 168px; max-width: 620px; } .panel > div:last-child { order: 4; max-width: 620px; }
@media (max-width: 520px) { .panel > div:first-child { grid-template-columns: 1fr; } .seg[data-k=speed] { grid-column: 1; grid-row: 3; } }
</style>'''
    inline = page.replace(':root { color-scheme: dark; --fg: #dadada; --dim: #8c8c8c; --key: #1e1e1e; --bg: #0c0c0c; }\n', '').replace('</style>', css, 1)
    a, b = inline.index('  const w = document.documentElement.clientWidth'), inline.index("  const d = Math.max(1.5")
    inline = inline[:a] + "  const w = document.querySelector('main').clientWidth, cols = w > 520 ? 6 : 3, k = Math.min((w - 20) / 750, .76), s = (w - 4 - 12 * (cols - 1)) / cols / 375;\n" + inline[b:]
    inline = inline.replace('min-height: 100vh; ', '').replace(' await new Promise(r => { requestAnimationFrame(r); setTimeout(r, 60); });', '').replace('<main class="wait">', '<main>')
    pathlib.Path(sys.argv[1]).write_text(inline)
