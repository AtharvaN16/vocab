import base64, json, pathlib
here = pathlib.Path(__file__).parent
imgs = {p.stem: 'data:image/webp;base64,' + base64.b64encode(p.read_bytes()).decode() for p in sorted((here / 'img').glob('*.webp'))}
page = (here / 'page.src.html').read_text().replace('__CODE__', (here / 'code.js').read_text())
page = page.replace('__SIZE__', (here / 'img/size.json').read_text()).replace('__IMG__', json.dumps(imgs))
(here.parent / 'collections-edit-open.html').write_text(page)
print(len(page))
# With a folder as argument, also writes a copy to show inside a chat: no page background, the reader's own theme colours, no vh.
import re, sys
if len(sys.argv) > 1:
    inline = page.replace(':root { color-scheme: dark; --fg: #e0e0e0; --dim: #969696; --line: rgba(127,127,127,.3); --control: #2e2e2e; }', ':root { --fg: var(--foreground); --dim: var(--muted-foreground); --line: rgba(127,127,127,.35); --control: rgba(127,127,127,.25); }')
    inline = re.sub(r'min\((1320px|375px), calc\(.*?\)\);', r'\1;', inline)
    inline = inline.replace('body { margin: 0; padding: 24px; background: #0b0b0b;', 'body { margin: 0; padding: 0;').replace('body { padding: 16px; }', '').replace('</style>', '''.all { max-width: none; min-width: 0; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 24px 16px; }
.one { --w: minmax(0, 300px); } .panel { gap: 16px; } @media (min-width: 560px) { .all .panel, .one .panel { grid-template-columns: minmax(0, 1fr) auto; grid-column: 1 / -1; align-items: end; } .one #names { grid-column: 1 / -1; display: flex; } } @media (max-width: 559px) { .all { grid-template-columns: repeat(2, minmax(0, 1fr)); } .all .panel { grid-column: 1 / -1; } }
</style>''')
    (pathlib.Path(sys.argv[1]) / 'collections-edit-inline.html').write_text(inline)
