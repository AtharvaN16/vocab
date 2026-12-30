/* ---- the edit, as values over time. Every action takes a time, so a scene and a finger use the same ones ---- */
const DEF = 312, TX = 48, HOLD = .35, KT = 477, FOG = .7, BLUR = 8, ROW = 54, TOP = 26, SB = 804, ONE = 92, WAIT = 1.25, SPR = .46, DRAWER = bez(.32, .72, 0, 1), tallOf = n => TOP + ROW * n + 24;
const FIRST = [
  { id: 1, text: 'Cheerfully hopeful, even when things look bad.', ex: ['She stayed sanguine all through the trial.'] },
  { id: 2, text: 'Of a deep blood red.', ex: ['A sanguine light filled the hall at dusk.'] },
  { id: 3, text: 'Flushed with health; ruddy.', ex: ['His sanguine face shone in the cold.'] },
];
const NAMES = [['Rewrite in another way', 'Rewriting in another way…'], ['Make it simpler', 'Making it simpler…'], ['Make it shorter', 'Making it shorter…'], ['Add more detail', 'Adding more detail…']];
const SAYS = { 2: ['Red like blood.', 'Dark red.', 'Blood red.', 'Of a deep, dark red, like blood or old wine.'], 3: ['Red-cheeked and full of health.', 'Pink and healthy.', 'Rosy with health.', 'With red cheeks, warm and full of good health.'] };
const BASE = { rw: 'Rewrite', ex: 'Add an example', deck: 'Show in the deck', del: 'Delete' }, DECKED = 'Shows in the deck', HINT = 'Your example';
Track.prototype.sheet = function (t, to, r = .5) { return this.add({ t, k: 'f', to, r }); };
const step0 = step; step = (e, x, v, t) => e && e.k === 'f' ? [mix(x, e.to, DRAWER(cl((t - e.t) / e.r))), 0] : step0(e, x, v, t);

class Edit {
  constructor() {
    for (const n of 'fog hi ok sh lvl out work kb car think exs gone toast pull fo'.split(' ')) this[n] = new Track(0); this.fx = new Track(200); this.fy = new Track(600); this.H = new Track(tallOf(4));
    this.st = [[-1, { on: false, lvl: 0, busy: false, kb: false, field: 'd', cur: 0, keyAt: 0, defs: FIRST, at: 1, rows: ['rw', 'ex', 'deck', 'del'], decked: false, draft: null, pick: 1, wrote: -9, back: null }]]; this.taps = []; this.beats = [[0, 'The card is open']]; this.end = 8;
  }
  get tracks() { return Object.values(this).filter(v => v instanceof Track); }
  s(t) { return this.st.findLast(o => o[0] <= t)[1]; }
  to(t, patch) { const now = this.s(t); this.st = this.st.filter(o => o[0] <= t); this.st.push([t, { ...now, ...patch }]); }
  cut(t) { this.tracks.forEach(k => k.cut(t)); this.st = this.st.filter(o => o[0] <= t); this.taps = this.taps.filter(o => o[0] <= t); this.beats = this.beats.filter(o => o[0] <= t); }
  beat(t, say) { this.beats.push([t, say]); }
  def(s) { return s.defs[s.at]; }
  words(t, text) { const s = this.s(t); this.to(t, { defs: s.defs.map((d, i) => i === s.at ? { ...d, text } : d) }); }
  /* the page goes into the fog. The sentence does not move */
  press(t) { this.fog.ease(t, .22, HOLD); } free(t) { this.fog.ease(t, 0, .3); }
  open(t, write, i = 0) {
    const s = this.s(t), rows = ['rw', 'ex', ...(s.at ? ['deck'] : []), 'del'], up = this.sh.at(t) > .03; this.to(t, { on: true, lvl: 0, busy: false, kb: false, rows, decked: false, draft: null, back: null });
    for (const [k, v] of [[this.H, tallOf(rows.length)], [this.lvl, 0], [this.out, 0], [this.work, 0]]) up ? k.go(t, v, SPR) : k.set(t, v); this.pull.set(t, 0); this.exs.set(t, 0); this.toast.ease(t, 0, .2);
    this.fog.ease(t, 1, .45); this.hi.ease(t, 1, .3); this.ok.ease(t + .1, 1, .25); this.sh.sheet(t, 1); if (write) this.write(t, i, 'd', .5);
  }
  write(t, cur, field = 'd', r = .42) { const s = this.s(t); if (field === 'e' && s.draft === null) { this.to(t, { draft: '' }); this.exs.ease(t + .1, 1, .35); } this.to(t, { kb: true, field, cur, keyAt: t }); this.kb.sheet(t, 1, r); this.car.ease(t + .12, 1, .12); }
  lower(t) { const s = this.s(t); this.kb.sheet(t, 0, .4); this.car.ease(t, 0, .12); this.to(t, { kb: false, ...(s.draft === '' ? { draft: null } : {}) }); if (s.draft === '') this.exs.ease(t, 0, .2); }
  level(t, n) { const s = this.s(t); this.to(t, { lvl: n }); this.lvl.go(t, n, SPR); this.H.go(t, tallOf(n ? 5 : s.rows.length), SPR); }
  /* the app's own rewrite: the text goes quiet, the new words come in the same place, then the page closes by itself */
  ask(t, n) {
    const s = this.s(t), d = this.def(s), said = SAYS[d.id] ?? SAYS[2], a = t + WAIT; let x = said[n]; if (x === d.text) x = said[(n + 3) % 4]; this.to(t, { busy: true, pick: n }); this.out.ease(t, 1, .16); this.work.go(t + .09, 1, SPR); this.H.go(t + .09, ONE, SPR); this.think.ramp(t, 1, .5);
    this.think.ramp(a, 0, .2); this.words(a, x); this.to(a, { wrote: a }); this.close(a + .5); return a + .5;
  }
  close(t) {
    const s = this.s(t), d = this.def(s); if (s.kb) { this.kb.sheet(t, 0, .4); this.car.ease(t, 0, .1); } if (s.draft) this.to(t, { defs: s.defs.map((o, i) => i === s.at ? { ...o, ex: [...o.ex, s.draft[0].toUpperCase() + s.draft.slice(1)] } : o) });
    this.to(t, { on: false, kb: false, busy: false }); this.exs.ease(t, 0, .22); this.sh.sheet(t, 0, .4); this.pull.sheet(t, 0, .4); this.ok.ease(t, 0, .18); this.fog.ease(t, 0, .7); this.hi.ease(t, 0, .7);
  }
  deck(t) { const s = this.s(t); if (s.decked) return; const d = this.def(s); this.to(t, { decked: true, defs: [d, ...s.defs.filter(o => o !== d)], at: 0 }); }
  drop(t) { const s = this.s(t); this.gone.ease(t, 1, .25); this.close(t); this.to(t + .26, { defs: s.defs.filter((_, i) => i !== s.at), at: Math.min(s.at, s.defs.length - 2), back: { defs: s.defs, at: s.at } }); this.gone.ease(t + .3, 0, .4); this.toast.go(t + .22, 1, .35); this.toast.ease(t + 3, 0, .2); }
  undo(t) { const { back } = this.s(t); if (!back) return; this.toast.ease(t, 0, .2); this.gone.ease(t, 1, .18); this.to(t + .18, { ...back, back: null }); this.gone.ease(t + .2, 0, .35); }
  /* letters */
  put(t, c) { const s = this.s(t), e = s.field === 'e', x = e ? s.draft ?? '' : this.def(s).text, i = Math.min(s.cur, x.length), y = c === 'back' ? x.slice(0, Math.max(0, i - 1)) + x.slice(i) : x.slice(0, i) + c + x.slice(i); if (c !== 'back' && y.length > 120) return; e ? this.to(t, { draft: y }) : this.words(t, y); this.to(t, { cur: c === 'back' ? Math.max(0, i - 1) : i + c.length, keyAt: t }); }
  type(t, back, more) { for (let n = 0; n < back; n++, t += .07) this.put(t, 'back'); t += back ? .14 : 0; for (const c of more) { this.put(t, c); t += c === ' ' ? .11 : .075; } return t; }
  /* the hand of a scene */
  finger(t, x, y) { this.fx.set(t - .16, x); this.fy.set(t - .16, y); this.fo.ramp(t - .16, 1, .12); }
  hold(t, x, y, say, write, i) { this.finger(t, x, y); this.beat(t, say); this.press(t); this.fo.ramp(t + .62, 0, .16); this.open(t + HOLD, write, i); return t + HOLD; }
  tap(t, id, x, y, say) { this.finger(t, x, y); this.fo.ramp(t + .08, 0, .16); this.taps.push([t, id]); if (say) this.beat(t, say); return t; }
  row(t, i) { return SB - this.H.goal(t) + TOP + ROW * (i + .5); }
}
const SCENES = {
  rewrite: ['Rewrite', m => {
    m.hold(1, 200, 520, 'Hold the card'); let t = m.tap(2.7, 'rw', 118, m.row(2.7, 0), 'Tap “Rewrite”'); m.level(t, 1);
    t = m.tap(4.2, 'n1', 130, m.row(4.2, 2), 'Tap “Make it simpler”'); const e = m.ask(t, 1); m.beat(t + WAIT, 'The new words, in the same place'); m.end = e + 2.2;
  }],
  write: ['Write', m => {
    let t = m.hold(1, 152, 331, 'Hold the words: write there', true, 9); t = m.type(t + .75, 4, 'dark'); t = m.tap(t + .5, 'ret', 325, 712, 'Close the keyboard: the sheet is there'); m.lower(t); t = m.tap(t + 1.5, 'ok', 333, 74, 'Done'); m.close(t); m.end = t + 2;
  }],
  example: ['Example', m => {
    m.hold(1, 200, 520, 'Hold the card'); let t = m.tap(2.5, 'ex', 128, m.row(2.5, 1), 'Tap “Add an example”'); m.write(t, 0, 'e'); t = m.type(t + .7, 0, 'The sky turned sanguine.'); t = m.tap(t + .5, 'ret', 325, 712, 'Close the keyboard'); m.lower(t); t = m.tap(t + 1.1, 'ok', 333, 74, 'Done'); m.close(t); m.end = t + 2;
  }],
  deck: ['Deck', m => {
    m.hold(1, 200, 520, 'Hold the card'); let t = m.tap(2.6, 'deck', 128, m.row(2.6, 2), 'Tap “Show in the deck”'); m.deck(t); t = m.tap(t + 1.3, 'ok', 333, 74, 'Done: it is first now'); m.close(t); m.end = t + 2;
  }],
  remove: ['Delete', m => {
    m.hold(1, 200, 520, 'Hold the card'); let t = m.tap(2.6, 'del', 84, m.row(2.6, 3), 'Tap “Delete”'); m.drop(t); t = m.tap(t + 1.7, 'toast', 188, 430, 'Tap for Undo'); m.undo(t); m.end = t + 2;
  }],
};
/* what the page says about each part, and the moment its small picture shows */
const ABOUT = {
  rewrite: [3.6, 'Hold the card. The sheet comes, and the sentence stays in its place. The new words land in that same place.'],
  write: [3,'Hold the words. The cursor starts there, and the keyboard stands in front of the sheet. Close the keyboard: the sheet is there.'],
  example: [4.6, 'Tap “Add an example”. You write it under the sentence.'],
  deck: [3.3, 'One tap: the deck shows this meaning. The sheet stays open.'],
  remove: [3.6, 'One tap. A tap on the square brings the card back.'],
};
const scene = id => { const m = new Edit(); SCENES[id][1](m); return m; };
