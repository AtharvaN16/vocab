"""Round root marks from circle-flags (MIT, github.com/HatScripts/circle-flags) in the app's own flag colours (Theme.swift)."""
import pathlib, re
RED, BLUE, YELLOW, INK, GREEN = '#d23c46', '#2f58b8', '#f0bd45', '#dadada', '#3f8f5c'
box = lambda x, y, w, h, c: f'<path fill="{c}" d="M{x} {y}h{w}v{h}h-{w}z"/>'

def papal():
    key = lambda turn, c: f'<g transform="translate(18.7 13) rotate({turn})" fill="none" stroke="{c}" stroke-width="1.7"><circle cy="4.2" r="1.7"/><path d="M0 2.6V-5.6M-.1 -4.8h2.6"/></g>'
    return box(0, 0, 13, 26, YELLOW) + box(13, 0, 13, 26, INK) + key(34, '#b98a1e') + key(-34, '#7d7d7d')

APP = {'#d80027': RED, '#a2001d': RED, '#ffda44': YELLOW, '#0052b4': BLUE, '#338af3': BLUE, '#eee': INK, '#6da544': GREEN, '#ff9811': '#e8893c', '#333': '#474747', '#acabb1': '#7d7d7d'}

def library(name):
    body = re.search(r'<g mask="url\(#a\)">(.*)</g></svg>', (pathlib.Path(__file__).parent / 'circle-flags' / f'{name}.svg').read_text(), re.S)[1]
    return '<g transform="scale(.05078125)">' + re.sub(r'#[0-9a-f]{3,6}\b', lambda m: APP[m[0]], body) + '</g>'

MARKS = {k: library(f) for k, f in {'laurel': 'latin', 'greek': 'greek', 'french': 'french', 'english': 'old-english', 'german': 'german', 'norse': 'old-norse', 'italian': 'italian', 'spanish': 'spanish', 'hindi': 'hindi', 'dutch': 'dutch', 'vatican': 'vatican'}.items()}
MARKS |= {
    'rome': box(0, 0, 13, 26, '#97304a') + box(13, 0, 13, 26, '#e3a93c'),
    'papal': papal(),
    'papal-plain': box(0, 0, 13, 26, YELLOW) + box(13, 0, 13, 26, INK),
}
mark = lambda k, cls='flag': f'<svg class="{cls}" viewBox="0 0 26 26" aria-hidden="true">{MARKS[k]}</svg>'
