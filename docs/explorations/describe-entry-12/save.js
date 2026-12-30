/* ==== after you tap Save. Every time counts from the tap ==== */
const TAPPED = 1, ROW_Y = 556, LEADS = [0, 1, 2, 3], NAME20 = '700 20px', L20 = LS * 20 / 28, CARD_SHADE = .13;
const home = i => ({ x: 24 + GW / 2 + i % 2 * (GW + GG), y: TOP + 6 + SMALL.h / 2 + Math.floor(i / 2) * (SMALL.h + GG), k: K, l: 0 }), inFan = j => ({ x: FANS.x + j * FANS.step, y: ROW_Y + 72 + FANS.drop[j] + 42.2, k: MINI_K, l: FANS.tilt[j] });
const tileText = (g, y, a = 1) => { if (a < .004) return; const w = measure(ASK, NAME20, L20), x = 187.5 - (w + 72) / 2; pic(g, 'icon-c4', x, y + 22, 24, 24, a); text(g, ASK, x + 32, y + 41, NAME20, INK, a, L20); text(g, '20', x + 40 + w, y + 41, NAME20, INK4, a, -.3); };
const box = (g, [x, y, w, h, r], c, a = 1) => { if (a < .004) return; g.save(); g.globalAlpha *= a; g.fillStyle = c; round(g, x, y, w, h, r); g.restore(); }, between = (a, b, u) => a.map((v, i) => mix(v, b[i], u));
const TILE = [24, ROW_Y, 327, TILE_H, 28], KEY20 = [94, BAR.key - 28, 187, 56, 28], SCREEN = [0, 0, 375, 812, 46], FULL = [24, DECK[1], 327, DECK[3], 28 * 327 / CW];

class Save {
  constructor(host, id) { this.big = new Easel(host); this.C = SAVES[id]; const v = this.v = {}; for (const [n, x] of Object.entries({ bg: 1, chrome: 1, name: 0, key: 0, fo: 0, u: 0, c: 0, lab: 0, glow: 0, z: 1, list: 1, w: 0, ex: 0, ...this.C.tracks })) v[n] = new Track(x); this.c = Array.from({ length: 6 }, (_, i) => { const h = home(i); return Object.fromEntries(Object.entries({ ...h, a: 1, lf: 0, xa: 1 }).map(([k, x]) => [k, new Track(x)])); });
    v.fo.tween(TAPPED - .14, 1, .1); v.fo.tween(TAPPED + .05, 0, .16); v.key.tween(TAPPED - .06, 1, .09); v.key.tween(TAPPED, 0, .2); this.C.go(this, v, TAPPED); this.B = { end: TAPPED + this.C.len }; }
  size(k, faces) { this.big.size(k, faces); }
  at(n) { return this.v[n].at(this.t); }
  /* what goes away: the cards that do not fly, and the X on each card */
  drop(t, r = .16, all) { this.c.forEach((c, i) => { c.xa.tween(t, 0, .12); if (all || !LEADS.includes(i)) c.a.tween(t, 0, r); }); }
  fly(t, r, wait) { LEADS.forEach(i => { const G = inFan(i), c = this.c[i], s = t + wait(i); for (const k of ['x', 'y', 'k', 'l']) c[k].go(s, G[k], r); c.lf.tween(s, 1, r * .8); }); }
  card(g, i, o = {}) { const c = this.c[i], P = {}; for (const k in c) P[k] = c[k].at(this.t); drawTile(SMALL, g, i, { fl: 1, asp: 1, sz: 1, xp: 0, zz: 0, nt: 1, tx: 1, ink: 0, pr: 0, up: 0, ...P, ...o }, this.big.faces, 0); }
  /* your collections, moved up so that the new one is in view. top: where the new tile starts; the others hang on it */
  shelf(g, top = ROW_Y, tone = .105, own = 1, a = 1, z = 1) { g.fillStyle = PG; g.fillRect(0, 0, 375, 812); g.globalAlpha = a; ['c0', 'fav', 'all'].forEach((id, j) => { const y = top - (j + 1) * STEP; if (y > -TILE_H) tile(g, id, y, 2 - j); }); g.globalAlpha = 1; if (own) { g.save(); g.translate(187.5, ROW_Y + TILE_H / 2); g.scale(z, z); g.translate(-187.5, -ROW_Y - TILE_H / 2); box(g, TILE, grey(tone)); tileText(g, ROW_Y); if (own === 2) for (let j = 3; j >= 0; j--) this.card(g, j, { ...inFan(j), a: 1, lf: 1, xa: 0 }); g.restore(); g.globalAlpha = 1; } }
  bar(g, a = 1, ground = 1) { g.save(); g.globalAlpha = ground; g.fillStyle = PG; g.fillRect(0, 0, 375, 100); fade(g, 99.5, 128); g.globalAlpha = a; disc(g, 327, 74, 24, grey(.18)); pic(g, 'g-pencil', 312, 59, 30, 30); text(g, 'Collections', 187.5, 82.5, '700 24px', INK, 1, -.4, 'center'); g.restore(); }
  /* the page with the cards: its ground, its fade at the bottom, its keys */
  ground(g) { g.globalAlpha = this.at('bg'); g.fillStyle = PG; g.fillRect(0, 0, 375, 812); g.globalAlpha = 1; }
  foot(g) { g.save(); g.globalAlpha = this.at('chrome'); g.fillStyle = PG; g.fillRect(0, 676, 375, 140); fade(g, 676.5, 590); g.restore(); g.globalAlpha = 1; }
  keys(g, save = 1) { const a = this.at('chrome'), y = BAR.key; if (a < .004) return; g.save(); g.globalAlpha = a; text(g, ASK, 187.5, 81, NAME20, INK, 1, -.3, 'center'); disc(g, 54, y, 28, grey(.2)); pic(g, 'g-undo', 36, y - 18, 36, 36, .3); disc(g, 321, y, 28, grey(.2)); pic(g, 'g-pencil', 302.65, y - 18.35, 36.7, 36.7); text(g, HINT, 187.5, BAR.text, '600 16px', INK3, 1, -.2, 'center'); g.restore(); if (save) capsule(g, 187.5, y, 187, 'Save 20', 1, a, this.at('key')); }
  draw(t) { this.t = t; const g = this.big.clear(); this.C.paint(this, g); g.globalAlpha = 1; g.filter = 'none'; pic(g, 'status', 0, 0, 375, 44); if (!this.C.lead) pic(g, 'k-close', 24, 50, 48, 48); this.big.finger(187.5, BAR.key, cl(this.at('fo'))); }
}
const rest = (S, g, L) => { [5, 4].forEach(i => S.card(g, i)); S.foot(g); [...L].reverse().forEach(i => S.card(g, i)); };

const SAVES = {
  page: { name: 'The page shrinks', len: 2.7, line: 'The same move as when you pinch a deck: all of the page shrinks into its tile, and the other tiles hang on its edge.',
    go(S, v, t) { v.chrome.tween(t, 0, .14); S.drop(t, .14); v.u.go(t + .02, 1, .5); S.fly(t + .02, .5, () => 0); v.c.tween(t + .02, 1, .2, IO); v.name.tween(t + .26, 1, .22, LIN); v.list.tween(t + .2, 1, .25, LIN); }, tracks: { list: 0 },
    say: [[0, .14, 'The other cards and keys fade', '0.14 s, fast start, slow end'], [.02, .5, 'The page shrinks into the tile', '0.50 s spring, no bounce'], [.02, .5, 'Four cards shrink with it', 'the same spring, all at once'], [.02, .5, 'Your other tiles come from the top', 'the same spring; they hang on the edge of the page'], [.2, .25, '“Collections” appears', '0.25 s fade'], [.26, .22, 'The name appears', '0.22 s fade']],
    paint(S, g) { const R = between(SCREEN, TILE, S.at('u')); S.shelf(g, R[1], .105, 0); S.bar(g, S.at('list'), sm(win(R[1], 30, 110))); box(g, R, grey(mix(.06, .105, S.at('c')))); if (S.at('chrome') > .004) { rest(S, g, []); S.keys(g); } tileText(g, R[1], S.at('name')); [3, 2, 1, 0].forEach(i => S.card(g, i)); } },
};
