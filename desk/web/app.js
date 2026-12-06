// arizona: what a can of green tea really costs, printed on the can
'use strict';
const API = '/apps/arizona/api';
const $ = (id) => document.getElementById(id);
const SRC = { store: 'store', crowd: 'shelf', kroger: 'kroger', sight: 'mine' };
const COL = { store: '#00866f', crowd: '#ef6a9c', kroger: '#2d5fd0', sight: '#9a6f00' };
const MSRP = 990; // tenths of a cent: the 99¢ on the can

let S = null;
const on = new Set(Object.keys(SRC));

// values are tenths of a cent per 22 fl oz
const fmt = (v) => !v ? '—' : v < 1000 ? Math.round(v / 10) + '¢' : '$' + (v / 1000).toFixed(2);
const money = (c) => c < 100 ? c + '¢' : '$' + (c / 100).toFixed(2);
const day = (s) => new Date(s * 1000).toISOString().slice(0, 10);
const ago = (s) => {
  const m = Math.round((Date.now() / 1000 - s) / 60);
  return m < 1 ? 'just now' : m < 60 ? m + 'm ago' : m < 1440 ? Math.round(m / 60) + 'h ago' : Math.round(m / 1440) + 'd ago';
};
const esc = (t) => String(t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const size = (r) => (r.oz / 10) + 'oz' + (r.count > 1 ? '×' + r.count : '');
const median = (a) => {
  if (!a.length) return 0;
  const s = [...a].sort((x, y) => x - y), n = s.length;
  return n % 2 ? s[n >> 1] : Math.round((s[n / 2 - 1] + s[n / 2]) / 2);
};
const mk = (k) => `<svg class="mk" viewBox="0 0 10 10">${
  k === 'store' ? `<rect x="1" y="1" width="8" height="8" rx="1.5" fill="${COL[k]}"/>`
  : k === 'crowd' ? `<circle cx="5" cy="5" r="4.3" fill="${COL[k]}"/>`
  : k === 'kroger' ? `<path d="M5 .8L9.4 9H.6Z" fill="${COL[k]}"/>`
  : `<rect x="2" y="2" width="6" height="6" transform="rotate(45 5 5)" fill="${COL[k]}"/>`}</svg>`;

// 99¢ carried forward by cpi-u, as [unix, tenths of a cent]
const cpiLine = () => S.cpi.map(([t, v]) => [t, Math.round(MSRP * v / S.cpi1992)]);

async function load() {
  try {
    const r = await fetch(API + '/state', { credentials: 'include' });
    if (!r.ok) throw new Error(r.status);
    S = await r.json();
    render();
  } catch (e) {
    $('status').innerHTML = '<span class="err">offline</span>';
  }
}

async function post(path, body) {
  const r = await fetch(API + path, {
    method: 'POST', credentials: 'include',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(body || {}),
  });
  if (r.status === 200) { S = await r.json(); render(); }
  return r;
}

const counted = () => S.refs.filter((r) => r.in && on.has(r.src));

function render() {
  const cs = counted();
  const idx = median(cs.map((r) => r.bce));
  const cl = cpiLine(), cpiNow = cl.length ? cl[cl.length - 1][1] : 0;
  $('big').textContent = fmt(idx);
  $('cpi').textContent = fmt(cpiNow);
  const pct = (a, b) => (a >= b ? '+' : '') + Math.round((a - b) / b * 100) + '%';
  const bits = [];
  if (idx) bits.push(`can ${pct(idx, MSRP)} since 1992`);
  if (cpiNow) bits.push(`CPI ${pct(cpiNow, MSRP)}`);
  if (idx && cpiNow) bits.push(`${Math.round(idx / cpiNow * 100)}% of inflation-adjusted`);
  $('delta').textContent = bits.join(' · ');

  const by = (k) => S.refs.filter((r) => r.in && r.src === k).length;
  $('fs').innerHTML = `${cs.length} prices counted · ${Object.keys(SRC).map((k) => `${SRC[k]} ${by(k)}`).join(' · ')}`;
  $('status').innerHTML = (S.error ? `<span class="err">${esc(S.error)}</span> · ` : '') +
    (S.busy ? `fetching ${S.busy}…` : S.last ? `fetched ${ago(S.last)}` : 'not fetched yet') +
    ' · CPI-U: BLS · shelf: Open Prices';

  legend();
  chart(idx, cl);
  rows();
  krCfg();
}

function krCfg() {
  const k = S.kroger, f = $('kr');
  if (!f.contains(document.activeElement)) {
    f.id.value = k.id;
    f.zips.value = k.zips.join(' ');
  }
  $('krs').textContent = !k.on ? 'off' : `${k.stores.length} stores · ${k.token ? 'token ok' : 'no token'}`;
}

function legend() {
  $('legend').innerHTML =
    `<span><i class="l-idx"></i>index</span><span><i class="l-cpi"></i>99¢ + CPI</span><span><i class="l-99"></i>99¢</span>` +
    Object.keys(SRC).map((k) => `<span data-s="${k}" class="${on.has(k) ? '' : 'off'}">${mk(k)}${SRC[k]}</span>`).join('');
}

// ---- chart ----
function chart(idx, cl) {
  const W = 400, H = 190, L = 30, R = 46, T = 8, B = 16;
  const byKey = Object.fromEntries(S.refs.map((r) => [r.key, r]));
  const pts = [];
  for (const [k, h] of Object.entries(S.hist)) {
    const r = byKey[k];
    if (!r || !r.oz || !on.has(r.src)) continue;
    for (const [t, c] of h) pts.push({ t, v: Math.floor(c * 2200 / (r.oz * r.count)), r, c });
  }
  const col = { store: 2, crowd: 3, sight: 4, kroger: 6 };
  const line = S.index.map((s) => ({
    t: s[0], v: on.size === Object.keys(SRC).length ? s[1] : median([...on].map((k) => s[col[k]]).filter(Boolean)),
  })).filter((p) => p.v);

  const now = Date.now() / 1000;
  const ts = pts.map((p) => p.t).concat(line.map((p) => p.t), cl.map((p) => p[0]));
  if (!ts.length) { $('plot').innerHTML = ''; return; }
  let t0 = Math.min(...ts), t1 = now;
  if (t1 - t0 < 86400 * 30) t0 = t1 - 86400 * 30;
  const vmax = Math.max(MSRP, ...pts.map((p) => p.v), ...line.map((p) => p.v), ...cl.map((p) => p[1]));
  const step = vmax > 3000 ? 1000 : 500;
  const v1 = Math.ceil(vmax * 1.1 / step) * step;
  const x = (t) => L + (t - t0) / (t1 - t0) * (W - L - R);
  const y = (v) => T + (1 - v / v1) * (H - T - B);

  let g = '';
  for (let v = 0; v <= v1; v += step) {
    g += `<line class="grid" x1="${L}" x2="${W - R}" y1="${y(v)}" y2="${y(v)}"/>` +
      `<text x="${L - 4}" y="${y(v) + 3}" text-anchor="end">${v ? fmt(v) : '0'}</text>`;
  }
  const years = new Date(t1 * 1000).getUTCFullYear() - new Date(t0 * 1000).getUTCFullYear();
  for (let i = 0; i <= 4; i++) {
    const t = t0 + (t1 - t0) * i / 4, d = new Date(t * 1000).toISOString();
    g += `<text x="${x(t)}" y="${H - 3}" text-anchor="${i === 0 ? 'start' : i === 4 ? 'end' : 'middle'}">${years >= 1 ? d.slice(0, 7) : d.slice(5, 10)}</text>`;
  }
  g += `<line x1="${L}" x2="${W - R}" y1="${y(MSRP)}" y2="${y(MSRP)}" stroke="#12443c" stroke-width="1" stroke-dasharray="1 3"/>`;
  if (cl.length) {
    const d = cl.map(([t, v], i) => `${i ? 'L' : 'M'}${x(t).toFixed(1)},${y(v).toFixed(1)}`).join('') + `H${x(now)}`;
    g += `<path d="${d}" fill="none" stroke="#12443c" stroke-width="1.6" stroke-dasharray="5 3"/>`;
  }
  const mark = (p) => {
    const cx = x(p.t), cy = y(p.v), c = COL[p.r.src];
    const sh = p.r.src === 'store' ? `<rect x="${cx - 3.5}" y="${cy - 3.5}" width="7" height="7" rx="1.2"`
      : p.r.src === 'kroger' ? `<path d="M${cx} ${cy - 4.2}L${cx + 4} ${cy + 3}H${cx - 4}Z"`
      : p.r.src === 'sight' ? `<rect x="${cx - 3}" y="${cy - 3}" width="6" height="6" transform="rotate(45 ${cx} ${cy})"`
      : `<circle cx="${cx}" cy="${cy}" r="3.6"`;
    return `${sh} fill="${c}" stroke="#d6f2e8" stroke-width="1.5"/>`;
  };
  g += pts.map(mark).join('');
  if (line.length) {
    const d = line.map((p, i) => (i ? `H${x(p.t).toFixed(1)}V` : `M${x(p.t).toFixed(1)},`) + y(p.v).toFixed(1)).join('') + `H${x(now)}`;
    g += `<path d="${d}" fill="none" stroke="#12443c" stroke-width="2.2" stroke-linejoin="round"/>`;
  }
  // direct labels at the right end, nudged apart
  const ends = [];
  if (idx) ends.push({ v: idx, txt: fmt(idx) });
  if (cl.length) ends.push({ v: cl[cl.length - 1][1], txt: fmt(cl[cl.length - 1][1]) + ' cpi' });
  ends.sort((a, b) => b.v - a.v);
  let lastY = -99;
  for (const e of ends) {
    const yy = Math.max(y(e.v) + 3, lastY + 11);
    g += `<text class="end" x="${W - R + 4}" y="${yy}">${e.txt}</text>`;
    lastY = yy;
  }
  g += `<line id="hair" y1="${T}" y2="${H - B}" stroke="#12443c" stroke-width=".8" opacity="0"/>`;
  $('plot').innerHTML = `<svg viewBox="0 0 ${W} ${H}">${g}</svg>`;

  const svg = $('plot').firstChild, hair = svg.querySelector('#hair');
  svg.onmousemove = (e) => {
    const b = svg.getBoundingClientRect();
    const mx = (e.clientX - b.left) / b.width * W, my = (e.clientY - b.top) / b.height * H;
    if (mx < L || mx > W - R) { hair.setAttribute('opacity', 0); tip(); return; }
    let best = null, bd = 12 * 12;
    for (const p of pts) {
      const dx = x(p.t) - mx, dy = y(p.v) - my, d = dx * dx + dy * dy;
      if (d < bd) { bd = d; best = p; }
    }
    const t = t0 + (mx - L) / (W - L - R) * (t1 - t0);
    hair.setAttribute('x1', mx); hair.setAttribute('x2', mx); hair.setAttribute('opacity', .3);
    if (best) {
      const r = best.r;
      tip(e, `${r.where || SRC[r.src]}\n${size(r)} · ${money(best.c)} → ${fmt(best.v)}\n${day(best.t)}`);
    } else {
      const li = line.filter((p) => p.t <= t).pop();
      const ci = cl.filter((p) => p[0] <= t).pop();
      tip(e, `${day(t)}\nindex ${li ? fmt(li.v) : '—'}\n99¢ + CPI ${ci ? fmt(ci[1]) : '—'}`);
    }
  };
  svg.onmouseleave = () => { hair.setAttribute('opacity', 0); tip(); };
}

function tip(e, txt) {
  const el = $('tip');
  if (!e) { el.style.display = 'none'; return; }
  el.textContent = txt;
  el.style.display = 'block';
  el.style.left = Math.min(e.clientX + 12, innerWidth - el.offsetWidth - 6) + 'px';
  el.style.top = (e.clientY + 14) + 'px';
}

// ---- price facts rows: counted first, newest first ----
function rows() {
  const rs = S.refs.filter((r) => on.has(r.src))
    .sort((a, b) => (b.in - a.in) || (b.seen - a.seen));
  $('rows').innerHTML = rs.map((r) => {
    const where = r.src === 'store' ? 'drinkarizona.com' : r.where || SRC[r.src];
    const w = r.url ? `<a href="${esc(r.url)}" target="_blank" rel="noopener">${esc(where)}</a>` : esc(where);
    const note = [day(r.seen), r.sale ? 'sale' : '', r.src === 'store' && !r.live ? 'out of stock' : ''].filter(Boolean).join(' · ');
    const del = r.src === 'sight' ? `<button class="x" data-del="${esc(r.key)}" title="remove">×</button>` : '';
    return `<div class="fr${r.in ? '' : ' out'}">${mk(r.src)}` +
      `<span class="w"><b>${w}</b><small>${esc(note)}</small>${del}</span>` +
      `<span class="p">${money(r.cents)} / ${size(r)}</span>` +
      `<span class="v">${fmt(r.bce)}</span>` +
      `<span class="pc">${Math.round(r.bce / MSRP * 100)}%</span></div>`;
  }).join('') || '<div class="fr"><span></span><span class="w">no prices yet</span></div>';
}

// ---- cherry blossoms ----
function bloom() {
  const svg = document.querySelector('.bloom');
  const w = svg.clientWidth, h = svg.clientHeight;
  if (!w || !h) return;
  let seed = 11;
  const rand = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const petal = (r) => `M0 0C${-r * .62} ${-r * .3} ${-r * .58} ${-r * .92} ${-r * .16} ${-r}L0 ${-r * .84}L${r * .16} ${-r}C${r * .58} ${-r * .92} ${r * .62} ${-r * .3} 0 0Z`;
  const flower = (cx, cy, r, rot) => {
    let p = '';
    for (let i = 0; i < 5; i++) p += `<path d="${petal(r)}" transform="rotate(${rot + i * 72})"/>`;
    let st = '';
    for (let i = 0; i < 7; i++) {
      const a = (rot + i * 51) * Math.PI / 180, l = r * .45;
      st += `<line x1="0" y1="0" x2="${(Math.cos(a) * l).toFixed(1)}" y2="${(Math.sin(a) * l).toFixed(1)}"/><circle cx="${(Math.cos(a) * l).toFixed(1)}" cy="${(Math.sin(a) * l).toFixed(1)}" r="${(r * .06).toFixed(1)}"/>`;
    }
    return `<g transform="translate(${cx.toFixed(1)} ${cy.toFixed(1)})"><g fill="url(#pet)" stroke="#c9507f" stroke-width=".7">${p}</g>` +
      `<circle r="${(r * .16).toFixed(1)}" fill="#d14d7e"/><g stroke="#9c2f5a" stroke-width=".6" fill="#9c2f5a">${st}</g></g>`;
  };
  const bud = (cx, cy, r, a) =>
    `<g transform="translate(${cx.toFixed(1)} ${cy.toFixed(1)}) rotate(${a})"><ellipse rx="${r * .55}" ry="${r}" fill="#f39abb" stroke="#c9507f" stroke-width=".6"/><path d="M${-r * .5} ${r * .4}Q0 ${r * 1.4} ${r * .5} ${r * .4}" fill="#6b8f3a"/></g>`;
  // a tapered branch from (x, y) heading at angle a, with flowers and buds along it
  let out = '';
  const branch = (x, y, a, n, wdt, scale) => {
    let segs = '', fl = '';
    for (let i = 0; i < n; i++) {
      const len = (34 + rand() * 26) * scale;
      a += (rand() - .5) * .7;
      const nx = x + Math.cos(a) * len, ny = y + Math.sin(a) * len;
      const sw = Math.max(1.5, wdt * (1 - i / n));
      segs += `<path d="M${x.toFixed(1)} ${y.toFixed(1)}L${nx.toFixed(1)} ${ny.toFixed(1)}" stroke-width="${sw.toFixed(1)}"/>`;
      if (i > 0 && rand() < .55) {
        const s = a + (rand() < .5 ? -1 : 1) * (.6 + rand() * .5), sl = 16 * scale;
        segs += `<path d="M${x.toFixed(1)} ${y.toFixed(1)}l${(Math.cos(s) * sl).toFixed(1)} ${(Math.sin(s) * sl).toFixed(1)}" stroke-width="${(sw * .5).toFixed(1)}"/>`;
        fl += bud(x + Math.cos(s) * sl, y + Math.sin(s) * sl, 4.5 * scale, s * 180 / Math.PI + 90);
      }
      if (i > 0 && rand() < .5) fl += flower(nx + (rand() - .5) * 10, ny + (rand() - .5) * 10, (11 + rand() * 7) * scale, rand() * 72);
      x = nx; y = ny;
    }
    fl += flower(x, y, 15 * scale, rand() * 72);
    out += `<g stroke="#5b3a29" stroke-linecap="round" fill="none">${segs}</g>${fl}`;
  };
  const s = Math.min(1.2, w / 460);
  // top-left over the wordmark, a sprig top-right, and two along the
  // bottom band under the price facts panel
  branch(-6, 130 * s, -.1, 4, 7, s);
  branch(w + 6, 70 * s, Math.PI + .3, 3, 5, s * .8);
  branch(w + 6, h - 40 * s, Math.PI - .08, 5, 7, s * .85);
  branch(-6, h - 28 * s, -.08, 3, 5, s * .7);
  svg.innerHTML = `<defs><radialGradient id="pet" cx=".5" cy="1" r="1"><stop offset="0" stop-color="#f27fa8"/><stop offset=".55" stop-color="#f8bcd2"/><stop offset="1" stop-color="#fde3ec"/></radialGradient></defs>${out}`;
}

// ---- events ----
$('legend').onclick = (e) => {
  const s = e.target.closest('[data-s]')?.dataset.s;
  if (!s) return;
  on.has(s) ? on.delete(s) : on.add(s);
  if (!on.size) on.add(s);
  render();
};
$('rows').onclick = async (e) => {
  const k = e.target.dataset.del;
  if (k) await post('/sighting/del', { key: k });
};
$('gear').onclick = () => { $('kr').hidden = !$('kr').hidden; };
$('kr').onsubmit = async (e) => {
  e.preventDefault();
  const f = e.target;
  await post('/kroger', { id: f.id.value.trim(), secret: f.secret.value.trim(), zips: f.zips.value });
  f.secret.value = '';
  let n = 0;
  const poll = setInterval(async () => {
    await load();
    if ((S && !S.busy) || ++n > 40) clearInterval(poll);
  }, 1500);
};
$('refresh').onclick = async () => {
  await post('/refresh');
  $('status').textContent = 'fetching…';
  let n = 0;
  const poll = setInterval(async () => {
    await load();
    if ((S && !S.busy) || ++n > 40) clearInterval(poll);
  }, 1500);
};
$('sight').onsubmit = async (e) => {
  e.preventDefault();
  const f = new FormData(e.target);
  const raw = String(f.get('price'));
  const num = raw.replace(/[$¢\s]/g, '');
  const body = {
    name: 'Green Tea', where: f.get('where'),
    price: /¢/.test(raw) || (Number(num) >= 10 && !num.includes('.')) ? (Number(num) / 100).toFixed(2) : num,
    oz: String(f.get('oz')), count: Number(f.get('count') || 1),
  };
  if (f.get('date')) body.date = f.get('date');
  const r = await post('/sighting', body);
  if (r.ok) { e.target.where.value = ''; e.target.price.value = ''; }
};

new ResizeObserver(bloom).observe(document.querySelector('.body'));
load();
setInterval(load, 60000);
