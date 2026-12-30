"""page.src.html -> ../../card-entry-4.html. With two paths (page, small film): also one file with the film inside, for a chat."""
import base64, pathlib, re, sys
here = pathlib.Path(__file__).parent; s = (here / 'page.src.html').read_text()
(here.parent.parent / 'card-entry-4.html').write_text(s.replace('%FILM%', 'card-entry-4/picks.mp4').replace('/*WIDE*/\n', '').replace('/*END*/\n', ''))
if len(sys.argv) > 2:
    small = ''':root { --ink: var(--foreground); --ink2: var(--muted-foreground); --ink3: var(--muted-foreground); --tile: var(--secondary); --on: var(--background); }
body { display: grid; grid-template-columns: minmax(0, 1fr) 190px; gap: 20px; align-items: start; } main { order: -1; gap: 16px; } h1, details, .words { display: none; } .player { padding-top: 12px; }
figure { --h: min(460px, calc((100vw - 250px) / 2 * 2.1653)); }
@media (max-width: 560px) { body { grid-template-columns: minmax(0, 1fr); } figure { --h: calc((100vw - 34px) / 2 * 2.1653); } nav { grid-template-columns: 1fr 1fr; } }
'''
    s = s.replace('<script src="top-two-thirds.js" data-strip></script>\n', '')
    s = re.sub(r'/\*WIDE\*/.*?/\*END\*/\nhtml\.strip .*?\n', lambda m: small, s, flags=re.S)
    s = s.replace('<p><a href="card-entry-3.html">The page before this one</a></p>', '')
    pathlib.Path(sys.argv[1]).write_text(s.replace('%FILM%', 'data:video/mp4;base64,' + base64.b64encode(pathlib.Path(sys.argv[2]).read_bytes()).decode()))
