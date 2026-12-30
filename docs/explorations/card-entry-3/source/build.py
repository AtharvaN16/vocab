"""page.src.html -> ../../card-entry-3.html. With a path: also the ideas alone in one file, for a chat."""
import base64, pathlib, re, sys
here = pathlib.Path(__file__).parent; s = (here / 'page.src.html').read_text(); films = here.parent
page = s.replace('%DECK%', 'card-entry-3/deck.mp4').replace('%SIDE%', 'card-entry-3/side.mp4').replace('/*WIDE*/\n', '').replace('/*END*/\n', '')
(films.parent / 'card-entry-3.html').write_text(page)
if len(sys.argv) > 1:
    small = ''':root { --ink: var(--foreground); --ink2: var(--muted-foreground); --ink3: var(--muted-foreground); --tile: var(--secondary); }
body { color: var(--ink); } h1, nav, details, video, figure { display: none !important; } #play { color: var(--background); }
main { display: block; margin-top: 14px; } #ideas { height: auto; } .row { gap: 14px; } .speeds { margin: 0; } #track { flex: 1; margin: 0 8px; top: 6px; }
.player { display: flex; gap: 20px; align-items: center; }
.ideas:has(> .one) { grid-template-columns: 204px minmax(0, 1fr); gap: 12px 24px; } .ideas > .one { width: 204px; } .ideas > .all { grid-template-columns: repeat(5, minmax(0, 1fr)); gap: 8px 12px; } .say p { display: inline; margin-right: 6px; }
.ideas button { font-size: 12px; } .say { min-height: 66px; }
@media (max-width: 560px) { .ideas:has(> .one) { grid-template-columns: minmax(0, 1fr); justify-items: center; } .ideas > .all { grid-template-columns: repeat(3, minmax(0, 1fr)); width: 100%; } .player { flex-wrap: wrap; } #track { flex-basis: 90%; } }
'''
    s = s.replace('<script src="top-two-thirds.js" data-strip></script>\n', '')
    s = re.sub(r'/\*WIDE\*/.*?/\*END\*/\n', lambda m: small, s, flags=re.S)
    s = re.sub(r'/\*FILMS\*/.*?/\*END FILMS\*/', '', s, flags=re.S)
    s = s.replace('min(42vh, 34vw)', '204px')
    s = re.sub(r'/\* two clear areas.*\n|html\.strip .*\n', '', s)
    for n in ['pics', 'ideas']: s = s.replace(f'<script src="card-entry-3/ideas/{n}.js"></script>', '<script>\n' + (films / 'ideas' / (n + '.js')).read_text() + '</script>')
    pathlib.Path(sys.argv[1]).write_text(s)
