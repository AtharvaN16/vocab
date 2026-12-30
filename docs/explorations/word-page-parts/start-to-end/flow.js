/* ---- the whole flow, from the deck and back to the deck. The inline editing comes from edit-in-place as it is ---- */
/* today's edit page: sizes from WordDetailView, ReorderList and Theme */
const TABS = [['Definitions', 'motif'], ['Examples', 'ex'], ['Synonyms', 'syn'], ['Antonyms', 'ant'], ['Origin', 'org']], ED = { x: 16, y: 116, w: 335, h: 656, step: 343, in: 303, top: 82, foot: 582, gap: 24, icons: 48, hang: 28, grip: 32 };
const high = (cls, html) => memo('z' + cls + html, () => { ruler.className = 't a ' + cls; ruler.innerHTML = html; return ruler.offsetHeight; }), quoted = x => `“${lit(x)}”`;

class Flow extends Sim {
  constructor() {
    super('edit'); this.L = {}; this.Z = {}; 'ed ec tab eh tag edn r0 r1 r2 r3 r4'.split(' ').forEach(n => this.F[n] = new Track(0)); this.F.deck = new Track(1); this.chap = []; this.marks = [[0, 'The deck']];
    Object.assign(this.log[0].s, { deck: 1, hint: 1, ed: 0, tab: 0, held: null, solo: null }); this.settle(-1);
  }
  cut(t) { super.cut(t); for (const o of [this.L, ...Object.values(this.Z)]) for (const k in o) o[k].cut?.(t); }
  refresh(t, how) { super.refresh(t, how); if (this.Z) this.settle(t); }

  /* a held example comes up alone, and the new one takes its place */
  put(t, patch) {
    if (patch.list && patch.aim) { const old = this.s(t).solo, id = patch.aim; if (old && old !== id && this.L[old]?.goal(9e9)) { this.L[old].ease(t, 0, .18); this.act(old).fly.set(t, this.act(old).fly.at(t)).set(t + .2, 0); } (this.L[id] ??= new Track(0)).set(t, 1); patch = { ...patch, solo: id }; } return super.put(t, patch);
  }
  col(s) { return s.what !== 'text' ? [] : [...(s.def ? [this.item(s, s.def === 1 ? s.card.slice(1) : s.def)] : []), ...(s.list ? [this.item(s, s.solo)] : [])].filter(i => i && !i.gone); }
  rows() { return []; }
  /* a rewrite of an example ends like the one of a definition: the text goes home and the page closes around it */
  send(t, style, key, busy) { if (this.s(t).list && key !== 'gen') this.put(t, { home: 1 }); super.send(t, style, key, busy); }
  can(s, dir) { return s.mode === 'rest' && super.can(s, dir); }
  /* a hold is only for a text or a group of words. No drag of the pile, no hold on an empty place */
  grip(t, x, y) { const h = super.grip(t, x, y); return !h || h.what === 'new' ? null : { ...h, hand: false }; }

  /* ---- the edit page behind the pencil: where everything stands, in points of its card ---- */
  sheet(s) {
    const out = {}, far = [0, 0, 0, 0, 0], d = this.defs(s), many = d.length > 1, add = (key, tab, kind, x, y, h, more) => { out[key] = { key, tab, kind, x, y, h, ...more }; far[tab] = Math.max(far[tab], y + h); }; let y = ED.top;
    if (many) { add('tag', 0, 'tag', ED.grip, 70, 20); y = 104; } if (!d.length) add('no0', 0, 'none', 0, y + 9, 22, { t: 'No definitions added yet.' });
    for (const i of d) { const h = 9 + high('r', esc(i.text)) + ED.icons; add('r' + i.id, 0, 'row', 0, y, h, { id: i.id }); y += h + ED.gap; }
    y = ED.top; if (!d.length) add('no1', 1, 'none', 0, y + 9, 22, { t: 'No examples added yet.' });
    d.forEach((i, n) => {
      const x = many ? ED.hang : 0, h = Math.max(44, 9 + high(many ? 'h' : 'h one', esc(i.text))); add('h' + i.id, 1, 'mean', 0, y, h, { id: i.id, mark: many ? `(${'abcdefgh'[n]})` : '' }); y += h + 8; const e = this.exs(s, i.id); if (!e.length) { add('n' + i.id, 1, 'none', x, y + 9, 20, { t: 'No examples yet' }); y += 29; }
      e.forEach((v, k) => { const h = 9 + high(many ? 'q2' : 'q2 one', quoted(v.text)) + ED.icons; add('q' + v.id, 1, 'ex', x, y, h, { id: v.id, one: !many }); y += h + (k < e.length - 1 ? ED.gap : 0); }); y += ED.gap;
    });
    y = ED.top; const o = this.org(s); if (o) { const h = 9 + high('r wide', esc(o.text)) + ED.icons; add('ro', 4, 'org', 0, y, h, { id: 'o' }); y += h + 24; } else { add('no4', 4, 'none', 0, y + 9, 22, { t: 'No origin added yet.' }); y += 55; } add('same', 4, 'same', 0, y, 20); y += 32;
    [[2, 'S'], [3, 'A'], [4, 'R']].forEach(([tab, g]) => { let x = 0, v = tab === 4 ? y : ED.top; if (!s.words[g].length && tab < 4) add('no' + tab, tab, 'none', 0, v + 9, 22, { t: `No ${CARDS[g][0].toLowerCase()} added yet.` }); for (const w of s.words[g]) { const n = wide('tl', w.t) + 55; if (x && x + n > ED.in) { x = 0; v += 54; } add('w' + w.id, tab, 'word', x, v, 44, { id: w.id, g, w: n, t: w.t, saved: w.saved }); x += n + 10; } });
    return { out, far };
  }
  /* what is new fades in, what is deleted stops taking room at once, the others close up in 0.3 s as in ReorderList */
  settle(t) {
    const s = this.s(t), seen = this.F.ed.at(t) > .002, { out, far } = this.sheet(s); for (const key of new Set([...Object.keys(this.Z), ...Object.keys(out)])) {
      const q = out[key], z = this.Z[key]; if (!q) { if (z.o.goal(9e9)) seen ? z.o.ease(t, 0, .18) : z.o.set(t, 0); continue; } if (!z) { const o = new Track(+!seen); this.Z[key] = { x: new Track(q.x), y: new Track(q.y), o }; if (seen) o.ease(t, 1, .24); continue; }
      if (q.kind !== 'row' || q.id !== s.held) for (const n of 'xy') if (Math.abs(z[n].goal(9e9) - q[n]) > .01) seen && z.o.at(t) > .02 ? z[n].go(t, q[n], .3) : z[n].set(t, q[n]); if (!z.o.goal(9e9)) seen ? z.o.ease(t, 1, .24) : z.o.set(t, 1);
    }
    far.forEach((v, i) => { const k = this.F['r' + i], max = this.deep(v); if (k.goal(9e9) > max) k.go(t, max, .3); });
  }
  deep(v) { return Math.max(0, v + 12 - ED.foot); }
  /* the old page goes in 0.12 s, the new one comes in 0.25 s after 0.06 s: the timing of the app */
  pencil(t) { const s = this.s(t), F = this.F, tab = s.open ? { S: 2, A: 3, O: 4 }[s.card] ?? 0 : 0; this.hush(t); this.put(t, { ed: 1, tab, hint: 0, held: null, was: null, na: 0 }); F.tab.set(t, tab); for (let i = 0; i < 5; i++) F['r' + i].set(t, 0); this.settle(t); F.ed.ease(t, 1, .14); F.ec.out(t + .06, 1, .25); }
  shut(t) { const s = this.s(t), F = this.F, there = s.open && this.cards(s).includes(s.card); if (s.held) this.letgo(t); this.hush(t); this.put(t, { ed: 0, na: 0, ...(s.open && !there ? { open: 0, card: null } : {}) }); if (there) F.at.set(t, this.place(this.s(t), s.card)); else if (s.open) F.lift.set(t, 0); F.ec.ease(t, 0, .12); F.ed.ease(t + .06, 0, .25); this.refresh(t); }
  /* the order: the row goes with the finger, the others make way when it is over half of them */
  pick(t, id) { const s = this.s(t); if (s.held) return; this.hush(t); this.put(t, { held: id, was: id, hy: this.Z['r' + id].y.at(t), ord: this.defs(s).map(i => i.id) }); this.F.eh.out(t, 1, .2); this.says(t); }
  pull(t, dy) {
    const s = this.s(t); if (!s.held) return; const ids = s.ord, a = ids.indexOf(s.held), out = this.sheet(s).out, h = id => out['r' + id].h + ED.gap; let to = a, gone = 0; if (dy > 0) for (let j = a + 1; j < ids.length && dy > gone + h(ids[j]) / 2; j++) { to = j; gone += h(ids[j]); } else for (let j = a - 1; j >= 0 && -dy > gone + h(ids[j]) / 2; j--) { to = j; gone += h(ids[j]); }
    this.Z['r' + s.held].y.set(t, s.hy + dy); const next = ids.filter(id => id !== s.held); next.splice(to, 0, s.held); if (next.join() !== this.defs(s).map(i => i.id).join()) { const list = next.map(id => this.item(s, id)); this.put(t, { items: [...list, ...s.items.filter(i => !list.includes(i))] }); this.refresh(t); this.says(t); }
  }
  letgo(t) { const s = this.s(t), id = s.held; if (!id) return; this.put(t, { held: null }); this.Z['r' + id].y.go(t, this.sheet(s).out['r' + id].y, .3); this.F.eh.out(t, 0, .2); if (this.F.tag.goal(9e9)) this.F.tag.ease(t + 1, 0, .4); }
  /* the line over the first place is bright while your row is there, and one second longer */
  says(t) { const s = this.s(t), on = +(this.defs(s)[0]?.id === s.held); if (this.F.tag.goal(9e9) !== on) this.F.tag.ease(t, on, .2); }
  flip(t, tab) { this.put(t, { tab: cl(tab, 0, 4), na: 0 }); this.F.tab.go(t, this.s(t).tab, .36); }
  off(t, id) { const s = this.s(t), i = this.item(s, id), back = { id, text: i.text, leaf: this.leaf(s, i.of) }; this.away(t, id); this.refresh(t); this.say(t, short(i.text), back); }
  offWord(t, id) { const s = this.s(t), g = Object.keys(s.words).find(g => s.words[g].some(w => w.id === id)), was = s.words[g]; this.put(t, { words: { ...s.words, [g]: was.filter(w => w.id !== id) } }); this.refresh(t); this.say(t, was.find(w => w.id === id).t, { g, was }); }

  spots(t) {
    const s = this.s(t); if (!s.ed) return super.spots(t); const out = [], add = (n, x, y, w, h, id) => out.push({ n, x, y, w, h, id }), done = wide('tl', 'Done') + 36, up = ED.y - this.F['r' + s.tab].at(t), page = this.sheet(s).out;
    if (s.toast && this.F.toast.at(t) > .5 && this.F.toast.goal(t)) add('toast', 103.5, 322, 168, 168); add('edone', 355 - done, 52, done, 44); add('eadd', ED.x + 60, ED.y + 596, 259, 44);
    for (const q of Object.values(page)) { const y = up + q.y, x = ED.x + 16 + q.x; if (q.tab !== s.tab || y > ED.y + ED.foot || y + q.h < ED.y + 10) continue; if (q.kind === 'word') { add('ecross', x - 3, y - 4, q.w + 6, 52, q.id); continue; } if (q.kind === 'mean') { add('eplus', ED.x + 275, y, 44, 44, q.id); continue; } if (!['row', 'ex', 'org'].includes(q.kind)) continue; const x0 = x + (q.kind === 'row' ? ED.grip : 0) - 16; add('epen', x0, y + q.h - 48, 48, 48, q.id); add('ebin', x0 + 48, y + q.h - 48, 48, 48, q.id); if (q.kind !== 'org') add('erw', x0 + 96, y + q.h - 48, 48, 48, q.id); if (q.kind === 'row') add('erow', ED.x + 6, y - 6, ED.w - 12, q.h + 12, q.id); }
    return out;
  }
  touch(t, sp, x, y) {
    const n = sp.n; if (n === 'pen') return this.pencil(t); if (!this.s(t).ed) return super.touch(t, sp, x, y); if (n === 'toast') return this.takeBack(t); if (n === 'edone') return this.shut(t); if (n === 'ebin') return this.off(t, sp.id); if (n === 'ecross') return this.offWord(t, sp.id); if (n !== 'erow') this.put(t, { na: 1 });
  }
  push(t, n, on, id) { if (n === 'edone') this.F.edn.go(t, on, on ? .12 : .2); else if (n?.[0] !== 'e' || n === 'ex') super.push(t, n, on, id); }

  /* ---- the film: eight steps, one after the other, on one page ---- */
  step(t, name, say, hand) { this.chap.push({ t, name, say, hand, still: t }); }
  look(t) { this.chap.at(-1).still = t; }
  scene() {
    const D = (t, n) => this.nth(t, n); let t;
    this.step(0, 'Open the word', 'You start on the deck. A tap opens the word page, with all its cards in a pile.', 'Tap the card.'); this.press(1.1, 'deck', 'Tap the card'); this.look(2.2);
    t = 2.7; this.step(t, 'Open a card', 'The first time, one line under the card says that you can hold the text.', 'Tap a small card.'); this.tapCard(t + .4, D(t, 0)); this.look(t + 2.1);
    t = 6; this.step(t, 'Change a definition', 'Hold the text. It stays in its place and has the cursor. Rewrite puts its lines on the text. The new words land there and the page closes.', 'Hold the definition, then type or tap Rewrite.'); t = this.hold(t + .3, D(t, 0), 120, 90, 10); this.press(t + 1.4, 'rw', 'Tap Rewrite'); this.look(t + 2.5); this.press(t + 3, 'simpler', 'Tap a line');
    t = this.done + 1.3; this.step(t, 'Add an example', 'A held example comes up alone, just over the keys. “Another” gives an empty one. Write it, or tap Generate.', 'Hold the example, then tap Another.'); t = this.hold(t + .3, D(t, 0), 90, 420, 18); this.look(t + 1.1); this.press(t + 1.7, 'ex', 'Tap Another'); this.press(t + 2.9, 'gen', 'Tap Generate'); this.press(this.done + 1.1, 'ok', 'Done'); t = this.done + 1.1;
    t += 1.2; this.step(t, 'Delete, and undo', 'Swipe to the next card and hold its text. The bin deletes it. The message brings it back.', 'Swipe to a card, hold it, tap the bin.'); this.sweep(t + .2, 1, 'Swipe to the next card'); t = this.hold(t + 1.2, D(t, 1), 120, 90, 8); this.press(t + 1.1, 'bin', 'Tap the bin'); this.look(t + 2); this.press(t + 2.9, 'toast', 'Tap Undo'); t += 2.9;
    t += 1.3; this.step(t, 'Remove a word', 'Hold Synonyms. Each word gets a cross. Tap one and it is gone, or tap the empty one to add.', 'Open Synonyms, hold it, tap a word.'); this.tapCard(t + .3, 'S'); t = this.hold(t + 1.3, 'S', 150, 44); this.press(t + 1.1, 'word', 'Tap a word', this.s(t).words.S.find(w => w.t === 'Rosy').id); this.look(t + 1); this.press(t + 2.2, 'ok', 'Done'); this.press(t + 3.6, 'x', 'Close the card'); t += 3.6;
    t += .9; this.step(t, 'The pencil', 'It opens today’s edit page. One line is new: “Shows in the deck”, over the first place.', 'Tap the pencil. Hold a row and drag it to the top.'); this.press(t + .3, 'pen', 'Tap the pencil'); t = this.dragRow(t + 1.7, this.defs(this.s(t))[1].id, -1, .8); this.look(t - .15); this.press(t + 1.5, 'edone', 'Done'); t += 1.5;
    t += 1.2; this.step(t, 'Back to the deck', 'The deck card now shows the definition that you put first.', 'Tap the cross.'); this.press(t + .3, 'x', 'Close the word page'); this.look(t + 1.6); this.end = t + 3; return this;
  }
  dragRow(t, id, by, r) {
    const s = this.s(t), out = this.sheet(s).out, q = out['r' + id], x = ED.x + 29, y = ED.y + q.y + 22, ids = this.defs(s).map(i => i.id), to = out['r' + ids[ids.indexOf(id) + by]].y - q.y - 4; this.finger(t, x, y); this.mark(t, 'Hold a row'); const u0 = t + .3; this.pick(u0, id); this.mark(u0 + .2, 'Drag it to the top');
    for (let u = 0; u <= r + 1e-6; u += 1 / 60) { const v = INOUT(u / r); this.F.fy.set(u0 + .2 + u, y + to * v); this.F.fx.set(u0 + .2 + u, x); this.pull(u0 + .2 + u, to * v); } const e = u0 + .2 + r + .4; this.mark(e, 'Let go'); this.F.fo.ramp(e, 0, .16); this.letgo(e); return e;
  }
}

/* ---- the phone, with the edit page over it ---- */
class FlowPhone extends Phone {
  constructor(host) {
    super(host); this.nodes = {}; const L = this.ed = this.mk('edit', '', 95), I = this.ein = el('a edin'); L.append(I); I.append(el('a etitle', '', 'Edit')); this.edone = el('a edone', '', 'Done'); I.append(this.edone);
    this.ec = TABS.map(([name, pic], i) => { const e = el('a ecard'), body = el('a ebody'), pill = (n, icon) => `<div class="epill">${icon}${n}</div>`; e.body = body; e.head = el('a ehead', '', `<img src="${IMG[pic]}" width="32" height="32" alt="">${name}`); body.append(e.head); e.append(body, el('a efoot', '', ([0, 2, 3].includes(i) ? pill('Add', CROSS) : '') + pill('Generate', star(15)))); I.append(e); return e; });
  }
  row(q) {
    if (this.nodes[q.key]) return this.nodes[q.key]; const icon = n => `<span>${sym(n, 30)}</span>`, icons = (x, last) => `<div class="a eicons" style="left:${x - 16}px">${icon('s-edit')}${icon('trash')}${last ? icon('rewrite') : ''}</div>`, k = q.kind;
    const e = el('a erow', '', { row: `<div class="a eplate"></div><div class="a egrip">${GRIPS}</div><div class="a t r"></div>${icons(ED.grip, 1)}`, ex: `<div class="a t q2${q.one ? ' one' : ''}"></div>${icons(0, 1)}`, org: `<div class="a t r wide"></div>${icons(0)}`, mean: `<div class="a emark"></div><div class="a t h"></div><div class="a eplus">${sym('plus', 34)}</div>`, word: `<b></b>${'<svg width="11" height="11" viewBox="0 0 11 11" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M1.5 1.5l8 8M9.5 1.5l-8 8"/></svg>'}`, tag: 'Shows in the deck', same: 'Same root', none: '' }[k]); e.classList.add('k-' + k); if (k === 'row') e.pl = e.firstChild; e.tx = e.querySelector('.t, b'); this.ec[q.tab].body.append(e); return this.nodes[q.key] = e;
  }
  draw(m, t, calm) {
    super.draw(m, t, calm); const F = m.F, s = m.s(t), v = cl(F.ed.at(t)); show(this.ed, v); if (v < .004) return; const c = cl(F.ec.at(t)); show(this.ein, c); soft(this.ein, calm ? 0 : 2 * (1 - c)); const tab = F.tab.at(t), { out, far } = m.sheet(s); this.edone.style.transform = `scale(${1 - .03 * F.edn.at(t)})`;
    this.ec.forEach((e, i) => { const d = i - tab; show(e, Math.abs(d) < 1.2 ? 1 : 0); move(e, ED.x + d * ED.step, ED.y); const y = F['r' + i].at(t); move(e.head, 16, 22 - y); const deep = m.deep(far[i]), a = cl(y / 20), b = cl((deep - y) / 20), g = `linear-gradient(rgba(0,0,0,${1 - a}),#000 28px,#000 ${ED.foot - 28}px,rgba(0,0,0,${1 - b}))`; if (e.g !== g) { e.g = g; e.body.style.webkitMaskImage = e.body.style.maskImage = a + b > .01 ? g : 'none'; } });
    for (const key of new Set([...Object.keys(this.nodes), ...Object.keys(out)])) {
      const z = m.Z[key], e = out[key] ? this.row(out[key]) : this.nodes[key], q = e.q = out[key] ?? e.q; if (!z || !q) { show(e, 0); continue; } const o = cl(z.o.at(t)); show(e, o); if (o < .004) continue; const up = q.kind === 'row' && q.id === (s.held ?? s.was) ? F.eh.at(t) : 0, i = q.id && m.item(s, q.id);
      e.style.height = q.h + 'px'; move(e, 16 + z.x.at(t), z.y.at(t) - F['r' + q.tab].at(t), calm ? 1 : 1 + .02 * up); soft(e, calm ? 0 : 2 * (1 - o)); if (q.kind === 'row') { e.pl.style.opacity = up; e.style.zIndex = up > .01 ? 5 : 1; }
      if (q.kind === 'word') { e.style.width = q.w + 'px'; e.classList.toggle('new', !q.saved); text(e.tx, esc(q.t)); } else if (q.kind === 'none') text(e, q.t); else if (q.kind === 'tag') e.style.color = rgb(mix(102, 224, cl(F.tag.at(t)))); else if (i && e.tx) { text(e.tx, q.kind === 'ex' ? quoted(i.text) : esc(i.text)); if (q.kind === 'mean') { text(e.firstChild, q.mark); e.tx.classList.toggle('one', !q.mark); } }
    }
  }
}
