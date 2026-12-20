function edgeInit(scr, onIndex, onTap, hooks = {}) {
  const pill = scr.querySelector('.epill'), win = pill.querySelector('.win'), pg = scr.querySelector('.pg'), dim = scr.querySelector('.pgdim'), dentP = scr.querySelector('svg.dent path'), finger = scr.querySelector('.efinger');
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const BOX_W = 260, BLUR = 8, DIM = 0.3, TOP = hooks.top ?? 236, BOT = hooks.bot ?? 700, H = 60, DOT = hooks.dot ?? 8, PULL_X = 10, M_REST = 7, M_HELD = 38, DEPTH = 18, FLAT = 26, L = 42, R = 14, F = 16, WAVE = 80, DENT_MIN = 78, DENT_MAX = 712;
  const spring = (v, response, damping) => ({ v, t: v, vel: 0, response, damping });
  const step = (s, dt) => {
    const k = (2 * Math.PI / s.response) ** 2, c = 4 * Math.PI * s.damping / s.response, n = 6, h = dt / n;
    for (let i = 0; i < n; i++) { s.vel += (-k * (s.v - s.t) - c * s.vel) * h; s.v += s.vel * h; }
    if (Math.abs(s.v - s.t) < 1e-4 && Math.abs(s.vel) < 1e-3) { s.v = s.t; s.vel = 0; }
  };
  const S = { hold: spring(0, 0.3, 0.78), dent: spring(0, 0.26, 0.72), y: spring(TOP, 0.3, 0.9), dy: spring(TOP, 0.09, 0.6), pull: spring(0, 0.2, 0.85) };
  const PITCH = 60, rim = pill.querySelector('.erim');
  let rate = 1;
  const pending = []; let clock = 0;
  const later = (sec, fn) => pending.push({ at: clock + sec, fn });
  const ctx = document.createElement('canvas').getContext('2d');
  const textW = t => { ctx.font = '700 23px -apple-system, system-ui, sans-serif'; return ctx.measureText(t).width; };
  const yAt = i => TOP + i / (N - 1) * (BOT - TOP);
  const indexAt = y => Math.max(0, Math.min(N - 1, Math.round((y - TOP) / (BOT - TOP) * (N - 1))));
  let shown = -1;
  const WIDTHS = SECTIONS.map(s => textW(s.label) + (hooks.pad ?? 86));
  win.innerHTML = `<div class="strip">${SECTIONS.map((s, i) => `<div style="top:${i * PITCH}px">${s.label}</div>`).join('')}</div>`;
  const strip = win.firstChild;
  const qOf = y => (y - TOP) / (BOT - TOP) * (N - 1);
  const widthAt = q => { const c = Math.max(0, Math.min(N - 1, q)), i0 = Math.floor(c), i1 = Math.min(N - 1, i0 + 1); return WIDTHS[i0] + (WIDTHS[i1] - WIDTHS[i0]) * (c - i0); };
  const setLabel = i => {
    if (i === shown) return;
    shown = i; wake(); onIndex(i);
  };
  let touch = null, swipe = null;
  const ELASTIC = 0.2, band = v => v < TOP ? TOP - (TOP - v) * ELASTIC : v > BOT ? BOT + (v - BOT) * ELASTIC : v;
  const track = (o, y, x) => { const dt = clock - o.t; if (dt > 0.008) { o.vy = 0.7 * ((y - o.ly) / dt) + 0.3 * (o.vy || 0); if (x != null) { o.vx = 0.7 * ((x - (o.lx ?? x)) / dt) + 0.3 * (o.vx || 0); o.lx = x; } o.ly = y; o.t = clock; } };
  const down = (x, y) => {
    touch = { off: Math.abs(y - S.y.v) < 34 ? S.y.v - y : 0, x, y, ly: y, t: clock, vy: 0 };
    if (S.dent.v < 0.05) { S.dy.v = S.dy.t = band(y + touch.off); S.dy.vel = 0; }
    S.hold.response = 0.4; S.hold.damping = 0.86; S.hold.t = 1;
    later(0.05, () => { if (touch) { S.dent.response = 0.36; S.dent.damping = 0.8; S.dent.t = 1; } });
    wake(); drag(x, y);
  };
  const drag = (x, y) => {
    if (!touch) return;
    touch.x = x; touch.y = y; track(touch, y);
    const py = band(y + touch.off);
    S.y.v = S.y.t = py; S.y.vel = 0; wake();
    const i = indexAt(Math.max(TOP, Math.min(BOT, py))); if (i !== shown) setLabel(i);
  };
  const up = () => {
    if (!touch) return;
    S.y.t = Math.max(TOP, Math.min(BOT, S.y.v)); S.y.vel = S.y.t !== S.y.v ? touch.vy * ELASTIC : 0;
    touch = null;
    S.dent.response = 0.09; S.dent.damping = 1; S.dent.t = 0;
    later(0.05, () => { if (!touch) { S.hold.response = 0.3; S.hold.damping = 0.95; S.hold.t = 0; } });
    wake();
  };
  const local = e => { const r = scr.getBoundingClientRect(), k = r.width / 375; return { x: (e.clientX - r.left) / k, y: (e.clientY - r.top) / k }; };
  const pillRect = () => { const g = Math.max(0, S.hold.v), w = DOT + (widthAt(qOf(S.y.v)) - DOT) * g, mr = M_REST + (M_HELD - M_REST) * g; return { x: 375 - mr - w, w, y: S.y.v }; };
  const showFinger = q => { finger.style.left = q.x + 'px'; finger.style.top = q.y + 'px'; finger.classList.add('on'); };
  scr.addEventListener('pointerdown', e => {
    if (touch || swipe) return;
    scr.setPointerCapture(e.pointerId);
    const q = local(e), r = pillRect();
    if (q.x > 375 - 44 || (q.x > r.x - 20 && Math.abs(q.y - r.y) < 34)) { down(q.x, q.y); showFinger(q); }
    else swipe = { ...q, ly: q.y, t: clock, vy: 0 };
  });
  scr.addEventListener('pointermove', e => {
    const q = local(e);
    if (touch) { drag(q.x, q.y); showFinger(q); }
    else if (swipe) {
      track(swipe, q.y, q.x);
      const fq = hooks.move ? hooks.move(q.y - swipe.y, shown, q.x - swipe.x) : null;
      if (fq != null) { swipe.follow = true; S.y.v = S.y.t = band(TOP + fq / (N - 1) * (BOT - TOP)); S.y.vel = 0; const i = indexAt(Math.max(TOP, Math.min(BOT, S.y.v))); if (i !== shown) setLabel(i); wake(); }
    }
  });
  const end = e => {
    finger.classList.remove('on');
    if (touch) up();
    else if (swipe) {
      const q = local(e), dy = q.y - swipe.y, dx = q.x - swipe.x, vy = swipe.vy, swipe0vx = swipe.vx || 0, follow = swipe.follow; swipe = null;
      const go = i => {
        if (i != null && i !== shown) { setLabel(i); S.y.t = yAt(i); wake(); }
        if (follow) { S.y.t = yAt(i ?? shown); S.y.vel = hooks.qStep ? -vy * (BOT - TOP) / (N - 1) / hooks.qStep : 0; wake(); }
      };
      if (onTap && Math.abs(dx) < 6 && Math.abs(dy) < 6) { if (hooks.end) hooks.end(0, 0, shown); go(onTap(e, shown)); }
      else if (hooks.end) go(hooks.end(dy, vy, shown, dx, swipe0vx));
      else if (Math.abs(dy) > 30 || Math.abs(vy) > 500) go(Math.max(0, Math.min(N - 1, shown + ((Math.abs(dy) > 30 ? dy : vy) < 0 ? 1 : -1))));
    }
  };
  scr.addEventListener('pointerup', end); scr.addEventListener('pointercancel', end);
  const tabDepth = (z, r, f) => {
    if (z <= 0) return 1;
    if (z <= r) return (f + Math.sqrt(Math.max(0, r * r - z * z))) / (r + f);
    if (z <= r + f) { const q = z - r - f; return (f - Math.sqrt(Math.max(0, f * f - q * q))) / (r + f); }
    return 0;
  };
  const dentPath = (yc, e, st = 0, pull = 0) => {
    if (e <= 0.002) return '';
    const ec = Math.min(1, Math.max(0, e)), d = DEPTH * e * (1 + 0.6 * pull) * (1 - 0.15 * Math.abs(st)), a = FLAT * ec * (1 - 0.4 * Math.abs(st));
    const kk = Math.min(1, Math.max(0, (ec - 0.3) / 0.7)), k = kk * kk * (3 - 2 * kk);
    const lUp = L * (1 + 1.1 * Math.max(0, st) - 0.3 * Math.max(0, -st)), lDown = L * (1 + 1.1 * Math.max(0, -st) - 0.3 * Math.max(0, st));
    const spanUp = Math.max(a + lUp, WAVE * (1 - k) + (a + lUp) * k), spanDown = Math.max(a + lDown, WAVE * (1 - k) + (a + lDown) * k);
    const soft = (z, l) => { if (z <= 0) return 1; if (z >= l) return 0; const t = z / l; return 1 - t * t * t * (t * (6 * t - 15) + 10); };
    const y0 = yc - spanUp, y1 = yc + spanDown, pts = [`M376 ${y0.toFixed(1)}`];
    for (let y = y0; y <= y1 + 0.01; y += 1) {
      const dy = Math.abs(y - yc), wave = dy < WAVE ? 0.5 * (1 + Math.cos(Math.PI * dy / WAVE)) : 0;
      pts.push(`L${(375 - d * (wave * (1 - k) + soft(dy - a, y < yc ? lUp : lDown) * k)).toFixed(2)} ${y.toFixed(1)}`);
    }
    pts.push(`L376 ${y1.toFixed(1)}Z`);
    return pts.join('');
  };
  let last = 0, manual = false, running = false;
  const settled = () => !touch && !pending.length && Object.values(S).every(s => s.v === s.t && s.vel === 0);
  const tick = now => {
    if (!scr.isConnected || manual) { running = false; return; }
    const dt = Math.min(0.05, (now - last) / 1000) * rate; last = now;
    advance(dt);
    if (settled()) { running = false; return; }
    requestAnimationFrame(tick);
  };
  function wake() { if (running || manual) return; running = true; last = performance.now(); requestAnimationFrame(tick); }
  setLabel(0);
  const advance = dt => {
    clock += dt;
    for (let i = pending.length - 1; i >= 0; i--) if (pending[i].at <= clock) pending.splice(i, 1)[0].fn();
    for (const k in S) step(S[k], dt);
    const g = S.hold.v, gc = Math.max(0, Math.min(1, g)), gs = Math.max(0, g);
    const q = qOf(S.y.v), sz = reduce ? 1 : gs, w = DOT + (widthAt(q) - DOT) * sz, h = DOT + (H - DOT) * sz, mr = reduce ? M_HELD : M_REST + (M_HELD - M_REST) * g;
    const cx = 375 - mr - w / 2 - PULL_X * S.pull.v, ix = Math.max(0, (BOX_W - w) / 2), iy = Math.max(0, (H - h) / 2);
    pill.style.transform = `translate(${(cx - BOX_W / 2).toFixed(2)}px, ${(S.y.v - H / 2).toFixed(2)}px)`;
    pill.style.clipPath = `inset(${iy.toFixed(2)}px ${ix.toFixed(2)}px round ${(h / 2).toFixed(2)}px)`;
    pill.style.background = reduce ? 'var(--pf)' : `color-mix(in srgb, var(--pf) ${Math.round(gc * 100)}%, ${hooks.dotInk ?? 'var(--ink3)'})`;
    pill.style.opacity = reduce ? gc.toFixed(3) : '';
    const t = reduce ? 1 : Math.max(0, Math.min(1, (gc - 0.35) / 0.55));
    win.style.opacity = t * t * (3 - 2 * t);
    strip.style.transform = `translateY(${(-(reduce ? Math.round(q) : q) * PITCH).toFixed(2)}px)`;
    if (rim) { const rs = rim.style; rs.left = ix.toFixed(2) + 'px'; rs.top = iy.toFixed(2) + 'px'; rs.width = w.toFixed(2) + 'px'; rs.height = h.toFixed(2) + 'px'; rs.borderRadius = (h / 2).toFixed(2) + 'px'; rs.opacity = gc.toFixed(3); }
    if (hooks.frame) hooks.frame(q, !!touch);
    pg.style.filter = gc > 0.005 && !reduce && !hooks.live ? `blur(${(BLUR * gc).toFixed(2)}px)` : 'none';
    dim.style.opacity = ((hooks.live ? 0 : DIM) * gc).toFixed(3);
    const fy = touch ? band(touch.y + touch.off) : S.y.v;
    S.dy.t = fy;
    S.pull.t = touch && hooks.fluid ? Math.max(0, Math.min(1, (375 - 44 - touch.x) / 140)) : 0;
    const yc = hooks.fluid ? S.dy.v : fy, st = hooks.fluid ? Math.max(-1, Math.min(1, S.dy.vel / 1400)) : 0;
    dentP.setAttribute('d', reduce ? '' : dentPath(Math.max(DENT_MIN, Math.min(DENT_MAX, yc)), S.dent.v, st, hooks.fluid ? S.pull.v : 0));
  };
  wake();
  scr.__edge = { go: (i, snap) => { if (i !== shown) setLabel(i); S.y.t = yAt(i); if (snap) { S.y.v = S.y.t; S.y.vel = 0; } wake(); },
    setQ: q => { S.y.v = S.y.t = TOP + q / (N - 1) * (BOT - TOP); S.y.vel = 0; const i = indexAt(S.y.v); if (i !== shown) setLabel(i); wake(); },
    q: () => qOf(S.y.v), target: () => qOf(S.y.t), rate: r => { rate = r; }, down, drag, up, swipeDown: (x, y) => { swipe = { x, y, ly: y, t: clock, vy: 0 }; }, swipeMove: y => { track(swipe, y); if (hooks.move) hooks.move(y - swipe.y, shown); }, step: sec => { manual = true; for (let i = 0; i < Math.round(sec * 240); i++) advance(1 / 240); } };
}
