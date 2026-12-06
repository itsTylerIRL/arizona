// arizona: price index for arizona iced tea, drawn on a can
'use strict';
const API = '/apps/arizona/api';
const $ = (id) => document.getElementById(id);
const SRC = { store: 'store', crowd: 'shelf', sight: 'mine' };
const COL = { store: '#00866f', crowd: '#ef6a9c', sight: '#9a6f00' };
const MSRP = 990;
// source marker: square store, circle shelf, diamond mine (shape + color)
const mk = (k) => `<svg class="mk" viewBox="0 0 10 10">${
  k === 'store' ? `<rect x="1" y="1" width="8" height="8" rx="1.5" fill="${COL[k]}"/>`
  : k === 'crowd' ? `<circle cx="5" cy="5" r="4.2" fill="${COL[k]}"/>`
  : `<rect x="2" y="2" width="6" height="6" transform="rotate(45 5 5)" fill="${COL[k]}"/>`}</svg>`; // tenths of a cent: the 99¢ on the can

let S = null;
let on = new Set(['store', 'crowd', 'sight']);
let sortK = 'bce', sortD = 1;

// bce values are tenths of a cent
const fmt = (v) => !v ? '—' : v < 1000 ? Math.round(v / 10) + '¢' : '$' + (v / 1000).toFixed(2);
const money = (c, cur) => cur === 'USD' ? (c < 100 ? c + '¢' : '$' + (c / 100).toFixed(2)) : (c / 100).toFixed(2) + ' ' + cur;
const day = (s) => new Date(s * 1000).toISOString().slice(0, 10);
const ago = (s) => {
  const m = Math.round((Date.now() / 1000 - s) / 60);
  return m < 1 ? 'now' : m < 60 ? m + 'm' : m < 1440 ? Math.round(m / 60) + 'h' : Math.round(m / 1440) + 'd';
};
const esc = (t) => String(t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const size = (r) => (r.oz / 10) + 'oz' + (r.count > 1 ? '×' + r.count : '');
const median = (a) => {
  if (!a.length) return 0;
  const s = [...a].sort((x, y) => x - y), n = s.length;
  return n % 2 ? s[n >> 1] : Math.round((s[n / 2 - 1] + s[n / 2]) / 2);
};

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

function counted() { return S.refs.filter((r) => r.in && on.has(r.src)); }

function render() {
  const cs = counted();
  const idx = median(cs.map((r) => r.bce));
  $('big').textContent = fmt(idx);
  if (idx) {
    const d = (idx - MSRP) / MSRP * 100;
    const lo = Math.min(...cs.map((r) => r.bce)), hi = Math.max(...cs.map((r) => r.bce));
    $('delta').textContent = `${d >= 0 ? '+' : ''}${d.toFixed(0)}% vs 99¢ · n=${cs.length} · ${fmt(lo)}–${fmt(hi)}`;
  } else $('delta').textContent = '';

  $('tiles').innerHTML = Object.keys(SRC).map((k) => {
    const rs = S.refs.filter((r) => r.in && r.src === k);
    return `<div class="tile"><span>${mk(k)}${SRC[k]} ${rs.length}</span><b>${fmt(median(rs.map((r) => r.bce)))}</b></div>`;
  }).join('');

  $('chips').innerHTML = Object.keys(SRC).map((k) =>
    `<button data-s="${k}" class="${on.has(k) ? 'on' : ''}">${SRC[k]}</button>`).join('');

  const st = $('status');
  st.innerHTML = (S.error ? `<span class="err">${esc(S.error)}</span> · ` : '') +
    (S.busy ? `fetching ${S.busy}…` : S.last ? `${ago(S.last)} ago` : 'never');

  chart();
  table();
}

// ---- chart: index line, every observation as a dot, 99¢ baseline ----
function chart() {
  const W = 760, H = 210, L = 40, R = 10, T = 10, B = 22;
  const byKey = Object.fromEntries(S.refs.map((r) => [r.key, r]));
  const pts = [];
  for (const [k, h] of Object.entries(S.hist)) {
    const r = byKey[k];
    if (!r || r.cur !== 'USD' || !r.oz || !on.has(r.src)) continue;
    for (const [t, c] of h) pts.push({ t, v: Math.floor(c * 2200 / (r.oz * r.count)), r, c });
  }
  const col = { store: 2, crowd: 3, sight: 4 };
  const line = S.index.map((s) => {
    // recompute the median for the visible sources only when all are on
    const v = on.size === 3 ? s[1] : median([...on].map((k) => s[col[k]]).filter(Boolean));
    return { t: s[0], v };
  }).filter((p) => p.v);

  const all = pts.concat(line);
  if (!all.length) { $('plot').innerHTML = ''; $('legend').innerHTML = ''; return; }
  const now = Date.now() / 1000;
  let t0 = Math.min(...all.map((p) => p.t)), t1 = Math.max(now, ...all.map((p) => p.t));
  if (t1 - t0 < 86400 * 7) t0 = t1 - 86400 * 7;
  const vs = all.map((p) => p.v).concat([MSRP]);
  const v0 = 0, v1 = Math.ceil(Math.max(...vs) * 1.08 / 250) * 250;
  const x = (t) => L + (t - t0) / (t1 - t0) * (W - L - R);
  const y = (v) => T + (1 - (v - v0) / (v1 - v0)) * (H - T - B);

  let g = '';
  const step = v1 > 4000 ? 1000 : 500;
  for (let v = 0; v <= v1; v += step) {
    g += `<line class="grid" x1="${L}" x2="${W - R}" y1="${y(v)}" y2="${y(v)}"/>` +
      `<text x="${L - 4}" y="${y(v) + 3}" text-anchor="end">${fmt(v) === '—' ? '0' : fmt(v)}</text>`;
  }
  const span = t1 - t0, ticks = 5;
  for (let i = 0; i <= ticks; i++) {
    const t = t0 + span * i / ticks, d = new Date(t * 1000);
    const lab = span > 86400 * 200 ? d.toISOString().slice(0, 7) : d.toISOString().slice(5, 10);
    g += `<text x="${x(t)}" y="${H - 6}" text-anchor="${i === 0 ? 'start' : i === ticks ? 'end' : 'middle'}">${lab}</text>`;
  }
  g += `<line x1="${L}" x2="${W - R}" y1="${y(MSRP)}" y2="${y(MSRP)}" stroke="#6d5d4b" stroke-width="1.5" stroke-dasharray="5 4"/>`;

  const mark = (p, i) => {
    const cx = x(p.t), cy = y(p.v), c = COL[p.r.src];
    const sh = p.r.src === 'store' ? `<rect x="${cx - 4}" y="${cy - 4}" width="8" height="8" rx="1.5"`
      : p.r.src === 'sight' ? `<rect x="${cx - 3.5}" y="${cy - 3.5}" width="7" height="7" transform="rotate(45 ${cx} ${cy})"`
      : `<circle cx="${cx}" cy="${cy}" r="4"`;
    return `${sh} fill="${c}" stroke="#fbf6e9" stroke-width="2" data-i="${i}"/>`;
  };
  g += pts.map(mark).join('');
  if (line.length) {
    const d = line.map((p, i) => (i ? 'H' + x(p.t) + 'V' : 'M' + x(p.t) + ',') + y(p.v)).join('') + 'H' + x(now);
    g += `<path d="${d}" fill="none" stroke="#2b2118" stroke-width="2" stroke-linejoin="round"/>`;
  }
  g += `<line id="hair" y1="${T}" y2="${H - B}" stroke="#2b2118" stroke-width="1" opacity="0"/>`;
  g += `<rect id="hit" x="${L}" y="${T}" width="${W - L - R}" height="${H - T - B}" fill="transparent"/>`;
  $('plot').innerHTML = `<svg viewBox="0 0 ${W} ${H}" preserveAspectRatio="none">${g}</svg>`;

  $('legend').innerHTML = `<span><i class="ln"></i>index</span>` +
    [...on].map((k) => `<span>${mk(k)}${SRC[k]}</span>`).join('') +
    `<span><i class="bl"></i>99¢</span>`;

  // hover: nearest dot within reach, else the index at that time
  const svg = $('plot').firstChild, hair = svg.querySelector('#hair');
  svg.onmousemove = (e) => {
    const b = svg.getBoundingClientRect();
    const mx = (e.clientX - b.left) / b.width * W, my = (e.clientY - b.top) / b.height * H;
    let best = null, bd = 14 * 14;
    for (const p of pts) {
      const dx = x(p.t) - mx, dy = y(p.v) - my, d = dx * dx + dy * dy;
      if (d < bd) { bd = d; best = p; }
    }
    const t = t0 + (mx - L) / (W - L - R) * (t1 - t0);
    hair.setAttribute('x1', mx); hair.setAttribute('x2', mx); hair.setAttribute('opacity', .25);
    let txt;
    if (best) {
      const r = best.r;
      txt = `${r.name}\n${r.where}\n${size(r)} · ${money(best.c, r.cur)} → ${fmt(best.v)}/22oz\n${day(best.t)}`;
    } else {
      const cur = line.filter((p) => p.t <= t).pop();
      txt = `${new Date(t * 1000).toISOString().slice(0, 10)}\nindex ${cur ? fmt(cur.v) : '—'}`;
    }
    tip(e, txt);
  };
  svg.onmouseleave = () => { hair.setAttribute('opacity', 0); tip(); };
}

function tip(e, txt) {
  const el = $('tip');
  if (!e) { el.style.display = 'none'; return; }
  el.textContent = txt;
  el.style.display = 'block';
  const w = el.offsetWidth;
  el.style.left = Math.min(e.clientX + 12, innerWidth - w - 6) + 'px';
  el.style.top = (e.clientY + 14) + 'px';
}

// ---- table ----
function table() {
  const key = {
    src: (r) => r.src, name: (r) => r.name.toLowerCase(), where: (r) => r.where.toLowerCase(),
    size: (r) => r.oz * r.count, cents: (r) => r.cents, bce: (r) => (r.in ? r.bce : 1e12 + r.bce), seen: (r) => -r.seen,
  }[sortK];
  const rs = S.refs.filter((r) => on.has(r.src)).sort((a, b) => {
    const p = key(a), q = key(b);
    return (p < q ? -1 : p > q ? 1 : 0) * sortD;
  });
  document.querySelectorAll('.refs th').forEach((th) => th.classList.toggle('sorted', th.dataset.k === sortK));
  const idx = median(counted().map((r) => r.bce));
  $('rows').innerHTML = rs.map((r) => {
    const n = (S.hist[r.key] || []).length;
    const cls = !r.in ? '' : r.bce <= MSRP ? 'cheap' : idx && r.bce > idx * 1.5 ? 'dear' : '';
    const nm = r.url ? `<a href="${esc(r.url)}" target="_blank" rel="noopener">${esc(r.name)}</a>` : esc(r.name);
    return `<tr class="${r.in ? '' : 'out'}" title="${n > 1 ? n + ' prices seen' : ''}">` +
      `<td>${mk(r.src)}</td>` +
      `<td class="nm">${nm}${r.sale ? '<span class="tag">sale</span>' : ''}${r.src === 'store' && !r.live ? '<span class="tag">out</span>' : ''}` +
      `${r.src === 'sight' ? ` <button class="x" data-del="${esc(r.key)}">×</button>` : ''}</td>` +
      `<td class="wh">${esc(r.where)}</td>` +
      `<td class="r">${size(r)}</td>` +
      `<td class="r">${money(r.cents, r.cur)}</td>` +
      `<td class="r ${cls}">${r.cur === 'USD' ? fmt(r.bce) : '—'}</td>` +
      `<td class="r">${day(r.seen)}</td></tr>`;
  }).join('');
}

// ---- blossoms: drawn to fit the can ----
function bloom() {
  const svg = document.querySelector('.bloom');
  const w = svg.clientWidth, h = svg.clientHeight;
  if (!w || !h) return;
  let rnd = 7;
  const rand = () => (rnd = (rnd * 16807) % 2147483647) / 2147483647;
  let out = '';
  const flower = (cx, cy, r, rot) => {
    let p = '';
    for (let i = 0; i < 5; i++) {
      const a = rot + i * 72;
      p += `<ellipse cx="${cx}" cy="${cy - r * .55}" rx="${r * .42}" ry="${r * .58}" transform="rotate(${a} ${cx} ${cy})"/>`;
    }
    return `<g fill="#f6c4d6" stroke="#e46f9a" stroke-width="1">${p}</g><circle cx="${cx}" cy="${cy}" r="${r * .2}" fill="#c9a24a"/>`;
  };
  // a branch from each side, every ~420px down the can
  for (let y0 = 60, side = 0; y0 < h; y0 += 420, side ^= 1) {
    let x = side ? w + 10 : -10, y = y0, dir = side ? -1 : 1, ang = 0.25;
    let d = `M${x},${y}`;
    const nodes = [];
    for (let i = 0; i < 7; i++) {
      ang += (rand() - .5) * .9;
      x += dir * (40 + rand() * 30) * Math.cos(ang);
      y += (40 + rand() * 30) * Math.sin(ang) * .8;
      d += `L${x.toFixed(1)},${y.toFixed(1)}`;
      nodes.push([x, y]);
    }
    out += `<path d="${d}" fill="none" stroke="#5b3a29" stroke-width="5" stroke-linecap="round" stroke-linejoin="round" opacity=".55"/>`;
    for (const [nx, ny] of nodes) {
      if (rand() < .3) continue;
      out += flower(nx + (rand() - .5) * 30, ny + (rand() - .5) * 26, 9 + rand() * 9, rand() * 72);
    }
  }
  svg.innerHTML = `<g opacity=".75">${out}</g>`;
}

// ---- events ----
$('chips').onclick = (e) => {
  const s = e.target.dataset.s;
  if (!s) return;
  on.has(s) ? on.delete(s) : on.add(s);
  if (!on.size) on.add(s);
  render();
};
document.querySelector('.refs thead').onclick = (e) => {
  const k = e.target.dataset.k;
  if (!k) return;
  sortD = sortK === k ? -sortD : 1;
  sortK = k;
  table();
};
$('rows').onclick = async (e) => {
  const k = e.target.dataset.del;
  if (k) await post('/sighting/del', { key: k });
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
  const price = String(f.get('price')).replace(/[$¢\s]/g, '');
  const body = {
    name: f.get('name'), where: f.get('where'),
    price: /¢/.test(f.get('price')) ? (Number(price) / 100).toFixed(2) : price,
    oz: String(f.get('oz')), count: Number(f.get('count') || 1),
  };
  if (f.get('date')) body.date = f.get('date');
  const r = await post('/sighting', body);
  if (r.ok) { e.target.name.value = ''; e.target.price.value = ''; }
};

new ResizeObserver(bloom).observe(document.querySelector('.body'));
load();
setInterval(load, 60000);
