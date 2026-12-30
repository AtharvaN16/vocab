/* The same phone as round 1, plus what the directions add: small cards of a collection, its colour in the row, a name field with a keyboard. */
const TONES = { fav: '#7d3550', lit: '#99490f', gre: '#8a7210', poe: '#1f7736', law: '#1f3fae', sea: '#0a6962', let: '#6e3493', odd: '#625f58' };
const LETTERS = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
class Phone2 extends Phone {
  constructor(host, k) {
    super(host, k); const scr = this.el.scr, add = (cls, html, before) => { const d = document.createElement('div'); d.className = cls; d.innerHTML = html; scr.insertBefore(d, before); return d; };
    this.el.fans = add('fans', '', this.el.held); this.el.keys = add('keys', LETTERS.map(r => `<p>${[...r].map(c => `<i>${c}</i>`).join('')}</p>`).join('') + '<p><i class="sp"></i></p>', this.el.hap);
    this.el.tt[0].parentElement.insertAdjacentHTML('beforeend', `<b>New collection</b><span class="pill l">${img('pill-cancel', 87, 48)}</span><span class="pill r">${img('pill-save', 72, 48)}</span>`); this.el.ask = [...this.el.tt[0].parentElement.children].slice(3);
  }
  fill(rows) {
    if (this.names === rows) return; super.fill(rows);
    this.rows.forEach((r, i) => { if (rows[i] !== 'new') r.insertAdjacentHTML('beforeend', `<span class="own">${img(`row-${rows[i]}-off`, W, ROW_H)}</span>`); if (rows[i] === 'new') r.insertAdjacentHTML('beforeend', '<div class="name"><span></span></div>'); });
    this.el.fans.innerHTML = rows.filter(r => r !== 'new').map(r => [1, 0].map(j => `<div class="mini">${img(`mini-${r}-${j}`, W, H)}</div>`).join('')).join(''); this.minis = [...this.el.fans.children];
  }
  draw(s) {
    if (s.on !== null && s instanceof Sim2) this.said = s.rows[s.on];
    super.draw(s); if (!(s instanceof Sim2)) return; const e = this.el, kb = Math.max(0, s.kb.x), top = 812 - s.sheet(), low = EDGE - KEYS_H * kb;
    if (kb > .001) { const o = s.open.x; e.sheet.style.clipPath = `inset(${TOP * (1 - o)}px 0 ${Math.max(0, top + FULL - low)}px 0 round 32px)`; e.foot.style.top = `${low - top - 36}px`; }
    const more = ROWS + s.rows.length * STEP_H - s.scroll > low - top + 4; if (!more) e.foot.style.opacity = 0;
    e.keys.style.transform = `translateY(${812 - KEYS_H * kb}px)`; e.keys.style.visibility = kb > .001 ? 'visible' : 'hidden';
    const f = s.naming ? s.field.x : 0, name = s.made ? 1 : f; if (name > 0) for (const b of e.tt.slice(0, 3)) b.style.opacity = +b.style.opacity * (1 - name);
    e.ask.forEach((b, i) => { b.style.opacity = !i ? name : f * (i === 2 && !s.typed ? .4 : 1); b.style.filter = (i ? f : name) < .98 ? `blur(${4 * (1 - f)}px)` : 'none'; });
    this.rows.forEach((r, i) => {
      const id = s.rows[i]; const deep = s.look.colour && s.lit === i; r.style.background = deep ? TONES[id] : ''; r.classList.toggle('deep', !!deep); r.style.visibility = ROWS - s.scroll + i * STEP_H + ROW_H < 56 ? 'hidden' : ''; if (id !== 'new') return;
      r.classList.toggle('on', s.made); const [a, b, n] = r.children, g = s.on === i ? s.field.x : 0; a.style.opacity = s.made ? 0 : 1 - g; b.style.opacity = 1 - g; n.style.opacity = g; const t = NAME.slice(0, s.typed); n.firstChild.textContent = t || 'Collection name'; n.classList.toggle('empty', !t);
      if (s.naming && !s.made) r.classList.toggle('lit', false);
    });
    const h = s.pose().held; s.rows.filter(r => r !== 'new').forEach((r, i) => [0, 1].forEach(j => { const x = s.look.join ? s.fans[i].x : 0, m = this.minis[i * 2 + 1 - j].style; if (!h || x < .01) { m.visibility = 'hidden'; return; } const up = j ? 41 : 21; m.visibility = 'visible'; m.opacity = h.a; m.filter = `brightness(${j ? .74 : .88})${h.b > .05 ? ` blur(${(h.b / h.s).toFixed(1)}px)` : ''}`; m.transform = `translate(${h.x - W / 2 + (j ? 3 : -2) * x}px, ${h.y - H / 2 - up * x}px) rotate(${(j ? 3 : -2.5) * x}deg) scale(${h.s * (1 - (j ? .1 : .05) * x)})`; }));
  }
}
