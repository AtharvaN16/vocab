"""page.src.html -> ../../card-entry.html. With a path: also one file with the films inside, for a chat."""
import base64, pathlib, re, sys
here = pathlib.Path(__file__).parent; s = (here / 'page.src.html').read_text(); films = here.parent
page = s.replace('%PILE%', 'card-entry/pile.mp4').replace('%DECK%', 'card-entry/deck.mp4').replace('/*WIDE*/\n', '').replace('/*END*/\n', '')
(films.parent / 'card-entry.html').write_text(page)
if len(sys.argv) > 1:
    small = ''':root { --ink: var(--foreground); --ink2: var(--muted-foreground); --ink3: var(--muted-foreground); --tile: var(--secondary); }
#play { color: var(--background); }
body { color: var(--ink); display: grid; grid-template-columns: minmax(0, 1fr) auto; gap: 20px; align-items: start; }
h1 { display: none; } nav button { padding: 10px; } .player { padding: 14px 10px 0; } main { gap: 14px; }
figure { --h: min(440px, calc((100vw - 264px) / 2 * 2.1653)); gap: 6px; } .row { flex-wrap: wrap; } .speeds { margin: 0 0 0 -8px; }
@media (max-width: 560px) { body { grid-template-columns: 1fr; } main { order: -1; } figure { --h: min(440px, calc((100vw - 30px) / 2 * 2.1653)); } }
'''
    s = s.replace('<script src="top-two-thirds.js" data-strip></script>\n', '')
    s = re.sub(r'/\*WIDE\*/.*?/\*END\*/\n', lambda m: small, s, flags=re.S)
    data = lambda n: 'data:video/mp4;base64,' + base64.b64encode((pathlib.Path(sys.argv[2]) / (n + '.mp4')).read_bytes()).decode()
    pathlib.Path(sys.argv[1]).write_text(s.replace('%PILE%', data('pile')).replace('%DECK%', data('deck')))
