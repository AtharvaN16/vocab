/* light or dark iPhone: pictures with a D at the end are the dark ones */
let dark = false; Phone.prototype.pic = function (n, to = this.in) { const [x, y, w, h] = SIZE[n]; return node(to, 'l', `left:${x}px;top:${y}px;width:${w}px;height:${h}px;background-image:url(${IMG[dark && IMG[n + 'D'] ? n + 'D' : n]})`); };
const type = a => [0, .15, .32, .46, .63, .77, .94].map(x => a + x), FOOT = 11 + 46 + 12, ASK = 44;
/* Apple's glass panel at the top of the screen. What is inside moves with it. */
function panel(p) {
  const g = p.layer(), box = node(g, 'glass'), back = p.pic('blurred', box); node(box, 'veil'); back.style.left = '-8px'; back.style.top = '-48px';
  const f = (t, at, off, h) => { const far = h + 70, y = calm ? 0 : -far * (1 - spring(t - at, .5)) - far * OUT((t - off) / .34), on = t > at && t < off + .34; g.style.visibility = on ? 'visible' : 'hidden'; g.style.opacity = !on ? 0 : calm ? span(t, at, off, .25, .2) : 1; if (!on) return; g.style.transform = up(y); back.style.transform = up(-y); box.style.height = h.toFixed(1) + 'px'; };
  f.g = g; return f;
}
const press = (t, at) => 1 - .12 * span(t, at - .08, at + .06, .08, .16);
/* the effect: line by line. key: where the way into Rune stands */
let key = 'arrow';
const GO = .32, DONE = .6, OPEN = DONE + .1, ROW = 57, LINE = [0, 1, 2, 3].map(i => 42 + 33 * i), LATE = [0, .075, .135, .23], HIGH = n => SIZE[n][3], NAME = { typed: 72.3, wrong: 84.5 };
const cut = (to, n, x, y, w, h) => node(to, 'l', `left:${x}px;top:${y}px;width:${w}px;height:${h}px;background:url(${IMG[dark ? n + 'D' : n]}) -${x}px -${y}px / 335px ${HIGH(n)}px no-repeat`);
/* the lines of one card: the meaning has four, a message has one. waited: grey lines stood there, so the text rises less */
function text(g, n) {
  const k = LINE.slice(0, n === 'icon' ? 4 : 1).map(y => cut(g, n, 0, y, 335, 33));
  return (t, a, b = 1e9, waited = false) => { const out = 1 - OUT((t - b) / .16); k.forEach((e, i) => { const s = t - a - (waited ? LATE[i] : Math.min(LATE[i], .18)), u = OUT(s / .42); set(e, s > 0 ? u * out : 0, up((waited ? 5 : 10 - i) * (1 - u)), blur(6 * (1 - u) + 4 * (1 - out))); }); };
}
/* the wait: one grey line for each line that will come */
function wait(g) {
  const k = [280, 253, 192].map((w, i) => node(g, 'l', `left:14px;top:${LINE[i] + 9}px;width:${w}px;height:17px;border-radius:8.5px;background:rgba(${dark ? '255,255,255' : '0,0,0'},.13)`));
  return (t, a, b) => { const w = t - a, breath = calm ? 1 : 1 - .42 * (.5 - .5 * Math.cos(2 * Math.PI * Math.max(0, w - .3) / 2.2)); k.forEach((e, i) => set(e, sm(w / .3) * breath * (1 - OUT((t - b - LATE[i]) / .26)))); };
}
/* the way into Rune, in one of three places */
function open(g, w) {
  if (key === 'arrow') return [node(g, 'l', `left:287px;top:1px;width:36px;height:36px;background-image:url(${IMG[dark ? 'openArrowD' : 'openArrow']})`), [325, 79]];
  if (key === 'name') return [node(g, 'l', `left:${51 + w + 5}px;top:5px;width:14px;height:28px;background-image:url(${IMG[dark ? 'openNameD' : 'openName']})`), [20 + 51 + w / 2, 80]];
  return [node(g, 'l', `left:0;top:0;width:335px;height:46px;background-image:url(${IMG[dark ? 'openRowD' : 'openRow']})`), null];
}
/* o.field, o.typed: what was typed. o.card: [picture, in, out, waited]. o.wait: [from, to]. o.high: [time, height]. o.last: [keys, from]. o.tap: the tap on the blue key. o.leave: the card goes. o.open: Rune opens. o.fix: the word is corrected */
function way(o) {
  const L = type(-3), low = e => (e.style.marginTop = ASK + 'px', e), c = {
    light: 1, make(p) {
      const base = p.base = p.layer(); p.pic('book', base); p.status(!dark, base); p.bar(!dark, base); p.ph.classList.toggle('dark', dark); const f = p.panel = panel(p); p.q = p.pic('askBold', f.g); p.word = low(p.pic(o.field, f.g)); p.caret = low(node(f.g, 'caret', `background:#0a84ff;top:72px;height:22px;width:2px;left:${o.field === 'fieldMiss' ? 106.5 : 96.5}px`));
      const g = p.card = node(f.g, 'l', `left:20px;top:60px;width:335px;height:290px`), first = o.card[0][0]; cut(g, first, 14, 5, 28, 28); p.name = cut(g, first, 51, 3, 130, 32); if (o.fix) p.name2 = cut(g, 'icon', 51, 3, 130, 32); p.gap = o.wait && wait(g); p.text = o.card.map(x => text(g, x[0]));
      [p.go, p.goAt] = open(g, o.field === 'fieldMiss' && !o.fix ? NAME.wrong : NAME.typed); p.k0 = p.pic('cancelDone', f.g); p.k = o.last.map(x => p.pic(x[0], f.g)); p.keys(0, 9, 9, []); if (dark) p.cap.style.background = 'rgba(255,255,255,.3)';
      if (o.open) { const a = p.a = p.app(); p.pic('search', a); p.layer('background:rgba(15,15,15,.7)', a); p.pic('sheetFound', a); p.status(0, a); p.bar(0, a); }
      const y = o.tap && SIZEOF(o, o.tap); c.taps = [[DONE, 274, 60 + ASK + 46 + 11 + 23], ...(o.tap ? [[o.tap, 274, 60 + y + 11 + 23]] : []), ...(o.open ? [[o.open, ...(p.goAt || [187.5, 60 + SIZEOF(o, o.open) - ROW + 11 + 23])]] : [])];
    },
    draw(p, t) {
      const u = calm ? +(t > OPEN) : spring(t - OPEN, .42), H = SIZEOF(o, t), h = mix(ASK + 46, H, u), go = OUT((t - OPEN) / .12); p.panel(t, -9, o.leave || (o.open ? o.open + .04 : 99), 12 + h + FOOT);
      p.q.style.opacity = p.word.style.opacity = 1 - go; p.caret.style.opacity = (t + 3) % 1 < .55 && t < OPEN ? 1 : 0;
      p.card.style.opacity = OUT((t - OPEN) / .16); p.card.style.clipPath = `inset(0 0 ${Math.max(0, 290 - h).toFixed(1)}px 0)`;
      if (p.gap) p.gap(t, ...o.wait); o.card.forEach((x, i) => p.text[i](t, x[1], x[2], x[3]));
      if (p.name2) { const s = sm((t - o.fix) / .3); set(p.name, 1 - s, '', blur(4 * s)); set(p.name2, s, '', blur(4 * (1 - s))); }
      const push = o.open ? press(t, o.open) : 1, shift = key === 'name' && o.fix ? mix(12.2, 0, OUT((t - o.fix - .14) / .3)) : 0; p.go.style.opacity = push; p.go.style.transform = key === 'row' ? up(H - ROW + 11) : shift ? `translateX(${shift.toFixed(2)}px)` : '';
      p.k0.style.transform = up(h + 11); p.k0.style.opacity = t < OPEN ? press(t, DONE) : 0; p.k.forEach((e, i) => { const a = o.last[i][1], b = o.last[i + 1]?.[1] ?? 99; e.style.transform = up(h + 11); e.style.opacity = t < OPEN || t < a ? 0 : t >= b + .2 ? 0 : (o.tap && t < b ? press(t, o.tap) : 1) * (i ? OUT((t - a) / .2) : 1); e.style.clipPath = i && t < a + .2 ? 'inset(0 0 0 173px)' : ''; });
      p.keys(t, -9, DONE + .05, L); if (p.a) p.open(p.a, t, o.open + .1);
    },
  };
  return { ...o, ...c, knock: -9, marks: o.marks };
}
const SIZEOF = (o, t) => { let h = o.high[0][1]; for (const [a, v] of o.high.slice(1)) h = mix(h, v, calm ? +(t > a) : spring(t - a, .28)); return h + (key === 'row' ? ROW : 0); };
const T = OPEN + GO, SLOW = 3.3, FULL = HIGH('icon'), THREE = 153;
const CASES = {
  good: { name: 'Good network', line: 'The meaning comes fast, line by line. No grey lines.', still: 2, end: 3.4, field: 'fieldTyped', card: [['icon', T]], high: [[0, FULL]], last: [['cancelAdd', 0]],
    marks: [[0, 'The word is typed'], [DONE, 'Done'], [OPEN, 'The card opens'], [T, 'The meaning comes in'], [T + .7, 'Read']] },
  slow: { name: 'Slow network', line: 'The card opens at once with your word. Grey lines hold the place until the meaning comes.', still: 2.1, end: 5.4, field: 'fieldTyped', wait: [OPEN + .35, SLOW], card: [['icon', SLOW, 1e9, true]], high: [[0, THREE], [SLOW, FULL]], last: [['cancelAdd', 0]],
    marks: [[0, 'The word is typed'], [DONE, 'Done'], [OPEN, 'The card opens'], [OPEN + .35, 'No meaning yet: grey lines'], [SLOW, 'The meaning comes in'], [SLOW + .7, 'Read']] },
  none: { name: 'No connection', line: 'Only the reason. Add still keeps the word, and Rune gets the meaning later.', still: 2, end: 3.9, field: 'fieldTyped', card: [['none', T]], high: [[0, HIGH('none')]], last: [['cancelAdd', 0]], tap: 2.7, leave: 2.86,
    marks: [[0, 'The word is typed'], [DONE, 'Done'], [OPEN, 'The card opens'], [T, 'It says why there is no meaning'], [2.7, 'Add: the word waits in Rune'], [3.2, 'Back in the book']] },
  miss: { name: 'Word not found', line: 'Only the reason. Look up finds the right word, and the name above changes to it.', still: 2, end: 6, field: 'fieldMiss', wait: [2.62, 4], fix: 4, card: [['miss', T, 2.52], ['icon', 4, 1e9, true]], high: [[0, HIGH('miss')], [2.56, THREE], [4, FULL]], last: [['cancelLook', 0], ['cancelAdd', 2.56]], tap: 2.5,
    marks: [[0, 'A misspelled word'], [DONE, 'Done'], [OPEN, 'The card opens'], [T, 'Word not found'], [2.5, 'Look up'], [4, 'The closest word, with its meaning'], [4.8, 'Read']] },
  open: { name: 'Open in Rune', line: 'Rune opens with the word you looked up. The key is there in every state.', still: 3.6, end: 4.6, field: 'fieldTyped', card: [['icon', T]], high: [[0, FULL]], last: [['cancelAdd', 0]], open: 2.3,
    marks: [[0, 'The word is typed'], [DONE, 'Done'], [T, 'The meaning comes in'], [2.3, 'Tap the key'], [2.4, 'Rune opens'], [3, 'The word in Rune']] },
};
