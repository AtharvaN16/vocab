/* ---- Soft light: the same drawing as in leaning-cards (Pictures, Soft light): field, tones, blur, grain and speed.
   The light never lies on a card. It lies on the page, behind the cards, so a card looks the same with and without it.
   x and y count cells from the middle of the light, half is its half height ---- */
const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), blend = (a, b, t) => { const A = rgb(a), B = rgb(b); return '#' + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, '0')).join(''); };
const hash = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };
const FIELD = {
  /* a star that opens from its middle */
  def: (x, y, t, half) => { const a = 8 * (Math.atan2(y, x) + t * .07), s = Math.hypot(x, y) / (half * (.84 + .14 * Math.cos(a))); return s > 1.02 ? 0 : (.5 + .5 * Math.cos(s * 6.6 - t * 1.05)) * .62 + .3 * (.5 + .5 * Math.cos(a)) + .16; },
  /* lines that run side by side */
  syn: (x, y, t) => cl(.42 + .62 * Math.sin((y + 1.9 * Math.sin(x * .42 + t * .6)) * 1.12)) * (.8 + .24 * Math.sin(x * .3 - t * .8)),
  /* two sides that run against each other */
  ant: (x, y, t) => { const s = x < 0 ? -1 : 1, d = Math.abs(x); return cl(.4 + .6 * Math.sin(y * .78 + s * t * .95 + d * .26 + (s > 0 ? 2.4 : 0))) * (s < 0 ? 1 : .72) * (1.04 - .035 * d); },
  /* streams that meet in one root */
  ori: (x, y, t, half) => { const d = cl((half - y) / (2 * half)); let v = 0; for (let k = -2; k <= 2; k++) { const at = k * 4.5 * d ** .75; v = Math.max(v, cl(1.25 - Math.abs(x - at) * .62) * (.56 + .42 * Math.sin(y * .62 - t * 1.7 + k * 1.9))); } return v; },
};
const pad = () => { const c = document.createElement('canvas'); return [c, c.getContext('2d')]; }, [spare, SP] = pad(), [mist, MI] = pad(), noise = (() => { const [n, c] = pad(); n.width = n.height = 128; const d = c.createImageData(128, 128); for (let i = 0; i < d.data.length; i += 4) { const v = hash(i, i * .37) * 255; d.data[i] = d.data[i + 1] = d.data[i + 2] = v; d.data[i + 3] = 255; } c.putImageData(d, 0, 0); return n; })();
/* o: x y w h the part of the page it covers, cx cy its middle on the page, cell = points per cell, half, T = five tones, t, kind, env(x, y) = how much of it shows at a point of the page */
function softLight(cv, o, dens) {
  const g = o.cell / 2, m = 3, w = Math.ceil(o.w / g) + 2 * m, h = Math.ceil(o.h / g) + 2 * m, F = FIELD[o.kind]; spare.width = w; spare.height = h; const d = SP.createImageData(w, h), D = d.data, T = o.T;
  for (let j = 0, p = 0; j < h; j++) for (let i = 0; i < w; i++, p += 4) { const X = o.x + (i - m + .5) * g, Y = o.y + (j - m + .5) * g, e = o.env(X, Y); if (e < .004) { D[p] = T[1][0]; D[p + 1] = T[1][1]; D[p + 2] = T[1][2]; continue; } const v = cl(4 * F((X - o.cx) / o.cell, (Y - o.cy) / o.cell, o.t, o.half) * e, 0, 3.999), l = v | 0; for (let n = 0; n < 3; n++) D[p + n] = T[l][n] + (T[l + 1][n] - T[l][n]) * (v - l); D[p + 3] = 255 * sm(cl(v * .9)); }
  SP.putImageData(d, 0, 0); mist.width = Math.ceil(o.w / 2); mist.height = Math.ceil(o.h / 2); MI.filter = `blur(${o.cell / 3}px)`; MI.imageSmoothingQuality = 'high'; MI.drawImage(spare, 0, 0, w, h, -m * g / 2, -m * g / 2, w * g / 2, h * g / 2);
  const W = Math.round(o.w * dens), H = Math.round(o.h * dens), c = cv.getContext('2d'); if (cv.width !== W || cv.height !== H) { cv.width = W; cv.height = H; } else { c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, W, H); }
  c.imageSmoothingQuality = 'high'; c.globalCompositeOperation = 'source-over'; c.globalAlpha = 1; c.drawImage(mist, 0, 0, W, H); c.globalCompositeOperation = 'source-atop'; c.globalAlpha = .13; c.scale(dens / 2, dens / 2); c.fillStyle = c.createPattern(noise, 'repeat'); c.fillRect(0, 0, o.w * 2, o.h * 2); c.globalCompositeOperation = 'source-over'; c.globalAlpha = 1;
}
const PAGE = '#191919', PALE = '#b8b8b8', DEEP = { def: ['#1f3f96', '#bcd4ff'], syn: ['#0f4a35', '#bdeed2'], ant: ['#74122a', '#ffc2c6'], ori: ['#9c4522', '#ffd6c2'] };
const TONES = {}, tonesOf = sec => TONES[sec + opt.hue] ??= (() => { const [deep, pale] = DEEP[sec]; return [PAGE, ...(opt.hue === 'on' ? [blend(PAGE, deep, .6), blend(deep, pale, .16), blend(deep, pale, .42), blend(deep, pale, .74)] : [.13, .32, .58, .86].map(k => blend(PAGE, PALE, k)))].map(rgb); })();

/* ---- six places for the light. s: the state of the phone. Each gives a list of lights: card n, how strong, and where ---- */
const SIZE = { def: [27, 12.6], syn: [21, 12], ant: [23, 12], ori: [29, 10] };
/* distance from a card's edge, 0 inside */
const beside = (b, x, y) => { const r = 28, c = Math.cos(b.lean ?? 0), s = Math.sin(b.lean ?? 0), u = x - b.x, v = y - b.y, X = Math.abs(u * c + v * s) - b.w / 2 + r, Y = Math.abs(v * c - u * s) - b.h / 2 + r; return Math.max(0, Math.hypot(Math.max(X, 0), Math.max(Y, 0)) + Math.min(Math.max(X, Y), 0) - r); }, deep = (b, x, y) => Math.abs(x - b.x) < b.w / 2 - 34 && Math.abs(y - b.y) < b.h / 2 - 34;
const around = (b, kind, reach) => { const k = b.w / 327, [cell, half] = SIZE[kind], x = Math.max(0, b.x - b.w / 2 - reach), y = Math.max(0, b.y - b.h / 2 - reach); return { x, y, w: Math.min(375, b.x + b.w / 2 + reach) - x, h: Math.min(812, b.y + b.h / 2 + reach) - y, cx: b.x, cy: b.y, cell: cell * k, half, env: (X, Y) => deep(b, X, Y) ? 0 : 1 - sm(cl(beside(b, X, Y) / reach)) }; };
/* the light stays low behind the word and its pronunciation */
const quiet = (X, Y) => 1 - .82 * (1 - sm(win(Y, 196, 232))) * sm(win(Y, 84, 124)) * (1 - sm(win(X, 200, 300)));
const PLACE = {
  /* the next and the previous card shine in at the sides. The light of a card goes out as the card arrives */
  next: s => [-1, 0, 1].map(d => s.i + d).filter(n => s.has(n)).map(n => { const a = Math.abs(n - s.z), b = s.box(n); return { n, on: .85 * sm(s.c) * sm(win(a, .1, .8)) * (1 - sm(win(a, 1.05, 1.5))), ...around(b, s.sec[n], 84) }; }),
  /* the open card stands in front of its light */
  behind: s => [-1, 0, 1].map(d => s.i + d).filter(n => s.has(n)).map(n => ({ n, on: .85 * (n === s.i ? sm(win(s.p, .05, .8)) : 1) * (1 - sm(win(Math.abs(n - s.z), .1, .8))), ...(l => ({ ...l, env: (X, Y) => l.env(X, Y) * quiet(X, Y) }))(around(s.box(n), s.sec[n], 74)) })),
  /* the card leaves light in its place. It goes out while you read, and comes back when the card does */
  place: s => { const b = s.slot(s.i), k = s.sec[s.i], [cell, half] = SIZE[k]; return [{ n: s.i, on: s.flare, under: 2 * s.i + 1, ...around(b, k, 80), cell: cell * .8, half: half * .98, env: (X, Y) => 1 - sm(cl(beside(b, X, Y) / 80)) }]; },
  /* every card in the pile lets a little of its own light out from under it */
  pile: s => s.sec.map((k, n) => { const b = s.slot(n), l = around(b, k, 38); return { n, on: .85 * (1 - sm(s.c)), under: 2 * n + 1, ...l, h: Math.min(l.h, 210), cell: SIZE[k][0] * .62, half: SIZE[k][1] * 1.1, env: (X, Y) => (1 - sm(cl(beside(b, X, Y) / 38))) * (1 - sm(win(Y, b.y - b.h / 2 + 50, b.y - b.h / 2 + 150))) }; }).filter(l => l.y < 812 && l.h > 8 && l.y + l.h > 160),
  /* the word stands in the light of the card that is open */
  word: s => [-1, 0, 1].map(d => s.i + d).filter(n => s.has(n)).map(n => { const k = s.sec[n]; return { n, top: 1, on: .7 * sm(win(s.c, .1, .9)) * (1 - sm(win(Math.abs(n - s.z), .05, .75))), x: 0, y: 0, w: 375, h: 210, cx: 187.5, cy: 112, cell: SIZE[k][0] * .56, half: k === 'ori' ? 7 : 7.5, env: (X, Y) => (1 - sm(win(Y, 96, 176))) * sm(win(Y, -30, 60)) }; }),
  /* the whole page is lit, the card lies on it */
  page: s => [-1, 0, 1].map(d => s.i + d).filter(n => s.has(n)).flatMap(n => { const k = s.sec[n], b = s.box(s.i), l = { n, on: .62 * sm(s.c) * (1 - sm(win(Math.abs(n - s.z), .05, .95))), x: 0, y: 0, w: 375, h: 812, cx: 187.5, cy: k === 'ori' ? 330 : 420, cell: SIZE[k][0] * 1.5, half: k === 'def' ? 12 : 11, env: (X, Y) => deep(b, X, Y) ? 0 : quiet(X, Y) ** 2 }; return [l, { ...l, top: 1, h: 214 }]; }),
};
