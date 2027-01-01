{
const $ = i => document.getElementById(i), R = Roblox, E = R.E;
const el = (t, p = {}, ...k) => { const o = document.createElement(t); for (const a in p) a in o && a !== 'list' ? o[a] = p[a] : o.setAttribute(a, p[a]); o.append(...k.filter(x => x != null)); return o; };
const svg = name => Icons.svg(Icons.info(Icons.id(name)) || Icons.info(Icons.id('square')));
const KEY = 'isnow-builder';
let sel = null, mode = 'edit', tab = 'Add', project = null, loaded = false, past = [], future = [], code = '', scale = 1, rot = false, full = false, zoom = 1, snapOn = true, downloads = null, loadText = '', logs = [];
const say = (t, bad) => { $('status').textContent = t; $('status').className = bad ? 'bad' : ''; };
R.lenient = true; R.sources = LOCAL_SOURCES; R.fallback = FALLBACK_SOURCES; R.dpr = 2;
R.onLog = (k, t) => { const l = logs[logs.length - 1]; if (l && l[1] === t) return; logs.push([k, t]); if (logs.length > 200) logs.shift(); if (k === 'error') say(t, true); const b = $('log'); if (b) { b.append(el('div', { className: k, textContent: t })); b.scrollTop = b.scrollHeight; } };
const copyText = t => navigator.clipboard.writeText(t).then(() => true, () => { const a = el('textarea', { value: t }); document.body.append(a); a.select(); let ok = false; try { ok = document.execCommand('copy'); } catch {} a.remove(); return ok; });
R.onClipboard = t => { R.onLog('ok', 'Copied: ' + t); copyText(t); };
if (self.claude && claude.use) claude.use('downloads').then(d => downloads = d).catch(() => {});

// ---- project ----
const snapAll = () => R.roots().map(R.snap);
const roots = () => R.roots();
const everyone = () => roots().flatMap(g => [g, ...R.kidsAll(g)]);
const byUid = id => everyone().find(o => o.uid === id);
function load(list, keep) { const id = keep && sel && sel.uid; R.blank(); for (const j of list) R.restore(j, R.gui); sel = id ? byUid(id) || null : null; }
function remap(o, map) { for (const x of [o, ...R.kidsAll(o)]) { const m = x.meta; if (!m) continue; const f = (a, k) => { if (a && a[k] && map[a[k]]) a[k] = map[a[k]]; }; f(m.act, 'to'); f(m, 'drag'); f(m, 'label'); f(m, 'keyTo'); } }
let last = '', genTimer = 0;
function commit() { const s = JSON.stringify(snapAll()); if (s === last) return; if (last) { past.push(last); if (past.length > 40) past.shift(); } future = []; last = s; changed(); }
function changed() { try { localStorage.setItem(KEY, last); } catch {} $('undo').disabled = !past.length; $('redo').disabled = !future.length; clearTimeout(genTimer); genTimer = setTimeout(writeCode, 120); }
function travel(a, b) { if (!a.length || mode !== 'edit') return; b.push(last); last = a.pop(); load(JSON.parse(last), true); changed(); draw(); }
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
function writeCode() {
  code = Codegen.generate(JSON.parse(last)); const lines = code.split('\n').length - 1; $('lines').textContent = lines + ' lines';
  $('code').innerHTML = code.length > 90000 ? esc(code) : esc(code).replace(/("(?:\\.|[^"\\])*")|\b(local|function|end|if|then|else|elseif|for|in|do|return|and|or|not|true|false|nil|while)\b|\b(\d*\.?\d+)\b/g, (m, s, k, n) => s ? `<span class=s>${s}</span>` : k ? `<span class=k>${k}</span>` : `<span class=n>${n}</span>`);
}

// ---- play / load ----
function setMode(m) { mode = m; $('play').innerHTML = ''; $('play').append(el('i', { innerHTML: svg(m === 'edit' ? 'play' : 'square') }), m === 'edit' ? 'Play' : 'Stop'); $('takebar').hidden = !(m === 'play' && loaded); for (const i of ['up', 'dup', 'del', 'snap']) $(i).disabled = m !== 'edit'; if (m !== 'edit') $('sel').style.display = 'none'; }
function play() { stopDemo(); commit(); project = last; loaded = false; logs = []; setMode('play'); say('Playing. Tap your UI to test it.'); R.start(code = Codegen.generate(JSON.parse(last)), 'MyUI'); draw(); }
function stop() { R.blur(false); load(JSON.parse(project || '[]'), true); loaded = false; setMode('edit'); say('Editing'); draw(); }
function runSource(src) {
  stopDemo(); if (!src.trim()) return say('Paste a script first', true); if (/^https?:\/\/\S+$/.test(src.trim())) src = `loadstring(game:HttpGet("${src.trim()}"))()`;
  if (mode === 'edit') { commit(); project = last; } loaded = true; logs = []; setMode('play'); $('takemsg').textContent = 'Your script is running.'; say('');
  if (R.start(src, 'Script')) say('Open the screen you want, then press Make it editable'); $('wrap').scrollIntoView({ block: 'nearest', behavior: 'smooth' }); draw();
}
function take() {
  const list = snapAll().filter(g => g.p.Enabled !== false); if (!list.length) return say('This script made no UI to take', true);
  let lost = 0; const swap = o => { const i = o.p.Image; if (typeof i === 'string' && i.startsWith('file://')) { const n = i.split('/').pop().replace(/\.\w+$/, ''), id = Icons.id(n, 'solar') || Icons.id(n); if (id) o.p.Image = 'rbxassetid://' + id; else { o.p.Image = ''; lost++; } } (o.k || []).forEach(swap); }; list.forEach(swap);
  for (const g of list) g.n = g.n || 'LoadedUI'; loaded = false; load(list); setMode('edit'); tab = 'Layers'; commit(); say('Now editable. Looks are copied; the old script functions are not.' + (lost ? ` ${lost} pictures need a new image.` : '')); draw();
}
let demo = null; function stopDemo() { if (!demo) return; clearTimeout(demo); demo = null; load(JSON.parse(last), true); }
function tryAnim(a) { commit(); stopDemo(); const o = sel; if (!o) return; if (a.on === 'Close' || a.on === 'Open') o.p.Visible = true; R.exec(Codegen.demo(a), { TARGET: o }); if (a.on === 'Click') o.signal(/Button/.test(o.cls) ? 'Activated' : 'InputBegan').fire({ $type: 'Instance', $get: k => k === 'UserInputType' ? E('UserInputType', 'Touch') : undefined }); demo = setTimeout(() => { stopDemo(); }, (a.on === 'Loop' ? 3200 : (a.time + (a.wait || 0)) * 2300 + 700)); }

// ---- editing ----
const pick = o => { sel = o; if (tab !== 'Add' && tab !== 'Load') draw(); else if (o) status(); };
const status = () => say(sel ? `${sel.name} (${sel.cls})` : 'Nothing selected');
const isG = o => o && R.GUI.has(o.cls);
function add(json, parent) {
  if (mode !== 'edit') stop(); stopDemo(); if (!roots().length) R.restore({ c: 'ScreenGui', n: 'MyUI', p: { ResetOnSpawn: false, IgnoreGuiInset: true, DisplayOrder: 100, ZIndexBehavior: { e: 'ZIndexBehavior.Global' } } }, R.gui);
  let p = parent || sel || roots()[0]; while (!parent && p.parent && !(/Frame$|CanvasGroup|ScreenGui/.test(p.cls) && p.cls !== 'ViewportFrame')) p = p.parent; if (p === R.gui) p = roots()[0];
  if (json.n === 'Window' || json.n === 'Notification') { p = sel ? rootOf(sel) : roots()[0]; }
  const map = {}, o = R.restore(json, p, map); remap(o, map); if (isG(o)) { const names = new Set(everyone().filter(x => x !== o).map(x => x.name)); const b = o.name.replace(/\d+$/, ''); let i = 2; while (names.has(o.name)) o.name = b + i++; R.layout(); if (o.p.Position.$eq(R.DEF.Frame.Position) && o.abs.free !== false && !/^UI/.test(json.c)) { const P = p.cls === 'ScreenGui' ? { w: R.vw, h: R.vh, s: 1 } : p.abs; o.p.Position = R.dec({ u: [0, Math.max(0, Math.round((P.w - o.abs.w) / 2 / (P.s || 1))), 0, Math.max(0, Math.round((P.h - o.abs.h) / 2 / (P.s || 1)))] }); R.touch(); }
    const g = p.kids.filter(isG); if (p.kids.some(k => /UI(List|Grid)Layout/.test(k.cls)) && !json.p.LayoutOrder) o.p.LayoutOrder = Math.max(0, ...g.map(k => k.p.LayoutOrder)) + 1; sel = o; }
  commit(); status(); return o;
}
const rootOf = o => { while (o.parent && o.parent !== R.gui && o.cls !== 'ScreenGui') o = o.parent; return o; };
function remove() { if (!sel || mode !== 'edit') return; const p = sel.parent; stopDemo(); R.destroy(sel); sel = isG(p) || (p && p.cls === 'ScreenGui') ? p : null; commit(); draw(); }
function dup() { if (!isG(sel)) return; const j = R.snap(sel), p = sel.parent, map = {}; const o = R.restore(j, p, map); remap(o, map); const b = o.name.replace(/\d+$/, ''), names = new Set(everyone().filter(x => x !== o).map(x => x.name)); let i = 2; while (names.has(o.name)) o.name = b + i++; const q = R.enc(o.p.Position).u; o.p.Position = R.dec({ u: [q[0], q[1] + 12, q[2], q[3] + 12] }); o.p.LayoutOrder = sel.p.LayoutOrder; R.touch(); sel = o; commit(); draw(); }
const setP = (o, k, v) => { try { o.$set(k, v); return true; } catch (e) { say(String(e.value || e.message).replace(/^.*?: /, ''), true); return false; } };

// ---- stage ----
function scene() { const w = R.vw, h = R.vh, c = $('scene').getContext('2d'); $('scene').width = w; $('scene').height = h; let g = c.createLinearGradient(0, 0, 0, h * .6); g.addColorStop(0, '#5d8fc4'); g.addColorStop(1, '#c3dbec'); c.fillStyle = g; c.fillRect(0, 0, w, h); c.fillStyle = '#8fa9b5'; c.beginPath(); c.moveTo(0, h * .6); for (const [x, y] of [[.12, .42], [.22, .52], [.38, .35], [.55, .53], [.72, .4], [.86, .5], [1, .44], [1, .6]]) c.lineTo(w * x, h * y); c.fill(); g = c.createLinearGradient(0, h * .58, 0, h); g.addColorStop(0, '#7c9b62'); g.addColorStop(1, '#54733f'); c.fillStyle = g; c.fillRect(0, h * .58, w, h); for (const [x, y, s] of [[.1, .66, 1.1], [.24, .61, .7], [.8, .63, .8], [.92, .72, 1.4]]) { const X = w * x, Y = h * y, z = h * .16 * s; c.fillStyle = '#6b5138'; c.fillRect(X - z * .12, Y - z * .4, z * .24, z * .9); c.fillStyle = '#4c7040'; c.fillRect(X - z * .55, Y - z * 1.3, z * 1.1, z); c.fillStyle = '#5d854d'; c.fillRect(X - z * .4, Y - z * 1.7, z * .8, z * .5); } }
function fit() {
  const wrap = $('wrap'), st = $('stage').style, [w, h] = $('size').value.split('x').map(Number), W = wrap.clientWidth; rot = full && innerHeight > innerWidth * 1.1; const aw = rot ? innerHeight : W, ah = full ? (rot ? W : innerHeight) : innerWidth >= 960 ? innerHeight * .62 : 1e9; const z = full ? 1 : zoom;
  scale = Math.min(aw / w, ah / h) * z; if (w !== R.vw || h !== R.vh) R.resize(w, h); scene(); st.width = w + 'px'; st.height = h + 'px'; st.setProperty('--k', 1 / scale); const sw = w * scale, sh = h * scale; wrap.style.height = full ? '' : Math.min(sh, sh / z) + 'px';
  st.transform = rot ? `translate(${(W + sh) / 2}px,${(innerHeight - sw) / 2}px) rotate(90deg) scale(${scale})` : `translate(${Math.max(0, (W - sw) / 2)}px,${full ? (innerHeight - sh) / 2 : 0}px) scale(${scale})`; st.marginBottom = -(h - sh) + 'px'; st.marginRight = -(w - sw) + 'px';
  const e = $('exit').style; rot ? (e.transform = 'rotate(90deg)', e.right = '0', e.bottom = '16px', e.top = 'auto') : (e.transform = '', e.right = '8px', e.top = '8px', e.bottom = 'auto');
  R.dpr = Math.min(3, Math.max(1, (devicePixelRatio || 1) * scale)); $('ui').width = Math.round(w * R.dpr); $('ui').height = Math.round(h * R.dpr); R.paint = true;
}
const pos = e => { const b = $('stage').getBoundingClientRect(), x = e.clientX - b.left, y = e.clientY - b.top; return rot ? [y / scale, (b.width - x) / scale] : [x / scale, y / scale]; };
const comp = (o) => { for (let p = o; p && isG(p); p = p.parent) if (p.meta && p.meta.comp) return p; return o; };
let active = null, act = null;
const inBox = (o, x, y) => isG(o) && x >= o.abs.x && y >= o.abs.y && x <= o.abs.x + o.abs.w && y <= o.abs.y + o.abs.h;
$('stage').addEventListener('pointerdown', e => {
  if (e.target === $('box') || active !== null) return; active = e.pointerId; try { $('stage').setPointerCapture(e.pointerId); } catch {} const [x, y] = pos(e), t = e.pointerType === 'touch'; if (mode === 'play') return R.down(x, y, e.button, t);
  stopDemo(); const h = e.target.dataset.h, hit = R.hits(x, y), top = hit[0] && (sel && R.inside(hit[0], comp(hit[0])) && sel !== comp(hit[0]) && !R.inside(sel, comp(hit[0])) ? comp(hit[0]) : sel ? hit[0] : comp(hit[0]));
  const o = h ? sel : inBox(sel, x, y) && (hit.includes(sel) || !hit.length) ? sel : top; act = { h, o, top, x, y, sx: e.clientX, sy: e.clientY, pl: $('wrap').scrollLeft, pt: $('wrap').scrollTop, moved: false, was: sel, p: o && isG(o) && R.enc(o.p.Position).u, s: o && isG(o) && R.enc(o.p.Size).u, an: o && isG(o) && o.p.AnchorPoint };
});
$('stage').addEventListener('pointermove', e => {
  if (active !== null && e.pointerId !== active) return; const [x, y] = pos(e), t = e.pointerType === 'touch'; if (mode === 'play') { if (active !== null || !t) R.move(x, y, t); return; } if (!act) return;
  if (!act.moved && Math.hypot(e.clientX - act.sx, e.clientY - act.sy) < 6) return; if (!act.moved) { act.moved = true; if (act.o) sel = act.o; }
  const o = act.o; if (!o || !isG(o)) { $('wrap').scrollLeft = act.pl - (e.clientX - act.sx); $('wrap').scrollTop = act.pt - (e.clientY - act.sy); return; }
  const g = snapOn ? 2 : 1, r = v => Math.round(v / g) * g; let dx = (x - act.x) / (o.abs.ps || 1), dy = (y - act.y) / (o.abs.ps || 1);
  if (act.h) { const fx = act.an.X < 1 ? 1 / (1 - act.an.X) : 1, fy = act.an.Y < 1 ? 1 / (1 - act.an.Y) : 1, s = act.s.slice(); if (act.h !== 'b') s[1] = r(s[1] + dx * fx); if (act.h !== 'r') s[3] = r(s[3] + dy * fy); setP(o, 'Size', R.dec({ u: s })); }
  else if (o.abs.free === false) say('A list or grid controls this position. Change Order in Edit instead.'); else { const p = act.p.slice(); p[1] = r(p[1] + dx); p[3] = r(p[3] + dy); setP(o, 'Position', R.dec({ u: p })); }
});
const up = e => {
  if (e.pointerId !== active) return; active = null; const [x, y] = pos(e); if (mode === 'play') return R.up(x, y, e.pointerType === 'touch'); const a = act; act = null; if (!a) return;
  if (a.moved) { if (a.o) { commit(); pick(sel); } return; } if (a.h) return; if (!a.top) return pick(null);
  const all = R.hits(x, y); if (a.was && all.includes(a.was)) { const own = comp(all[0]); if (a.was === own && all[0] !== own) return pick(all[0]); const i = all.indexOf(a.was), next = all.slice(i + 1).find(o => R.inside(a.was, o)); pick(a.was === all[0] && next ? next : a.was === all[0] ? a.was : all[0]); } else pick(a.top);
};
$('stage').addEventListener('pointerup', up); $('stage').addEventListener('pointercancel', up); $('stage').addEventListener('pointerleave', () => mode === 'play' && R.leave());
$('stage').addEventListener('mousedown', e => { if (e.target !== $('box')) { e.preventDefault(); if (document.activeElement && document.activeElement !== $('box')) document.activeElement.blur(); } }); $('stage').addEventListener('contextmenu', e => e.preventDefault());
$('stage').addEventListener('wheel', e => { const [x, y] = pos(e); if (R.wheel(x, y, e.deltaX, e.deltaY)) e.preventDefault(); }, { passive: false });
const typing = e => /TEXTAREA|SELECT|INPUT/.test(e.target.tagName) && e.target !== $('box');
addEventListener('keydown', e => {
  if (typing(e)) return; if (mode === 'play') { if (e.target === $('box') && e.key === 'Enter') { e.preventDefault(); R.blur(true); return; } if (!e.repeat) R.key(e.code, true); return; }
  const c = e.ctrlKey || e.metaKey; if (c && e.key.toLowerCase() === 'z') { e.preventDefault(); e.shiftKey ? travel(future, past) : travel(past, future); } else if (c && e.key.toLowerCase() === 'y') { e.preventDefault(); travel(future, past); } else if (c && e.key.toLowerCase() === 'd') { e.preventDefault(); dup(); } else if (e.key === 'Delete' || e.key === 'Backspace') { remove(); }
  else if (/^Arrow/.test(e.key) && isG(sel) && e.target === document.body) { e.preventDefault(); const n = e.shiftKey ? 10 : 1, p = R.enc(sel.p.Position).u; p[1] += e.key === 'ArrowLeft' ? -n : e.key === 'ArrowRight' ? n : 0; p[3] += e.key === 'ArrowUp' ? -n : e.key === 'ArrowDown' ? n : 0; setP(sel, 'Position', R.dec({ u: p })); commit(); }
}); addEventListener('keyup', e => { if (!typing(e) && mode === 'play') R.key(e.code, false); });
let cur = null; const box = $('box'); const placeBox = () => { const a = cur.abs, d = a.pad || [0, 0, 0, 0]; Object.assign(box.style, { left: a.x + d[0] + 'px', top: a.y + d[1] + 'px', width: a.w - d[0] - d[2] + 'px', height: a.h - d[1] - d[3] + 'px' }); };
R.showInput = (o, font, color) => { cur = o; Object.assign(box.style, { display: 'block', font, color, textAlign: o.p.TextXAlignment.Name.toLowerCase() }); box.value = o.p.Text; placeBox(); box.focus({ preventScroll: true }); }; R.hideInput = () => { cur = null; box.style.display = 'none'; box.blur(); }; R.syncInput = v => { if (box.value !== v) box.value = v; };
box.addEventListener('input', () => R.typed(box.value)); box.addEventListener('blur', () => { if (cur) R.blur(false); });

// ---- panels ----
const TABS = { Add: 'plus', Edit: 'sliders-horizontal', Animate: 'sparkles', Icons: 'shapes', Layers: 'layers', Load: 'upload' };
function draw() {
  $('tabs').replaceChildren(...Object.entries(TABS).map(([t, i]) => el('button', { role: 'tab', 'aria-pressed': t === tab, onclick: () => { tab = t; draw(); } }, t)));
  const p = $('panel'), y = p.dataset.tab === tab ? scrollY : null; p.dataset.tab = tab; p.replaceChildren(...PANEL[tab]().filter(Boolean)); if (y !== null) scrollTo(0, y);
}
const h3 = t => el('h3', { textContent: t }), note = t => el('p', { textContent: t }), B = (t, f, c = '') => el('button', { textContent: t, onclick: f, className: c });
const tile = (t, i, f) => el('button', { onclick: f }, el('i', { innerHTML: svg(i) }), t);
const field = (t, c) => el('div', { className: 'f' }, el('span', { textContent: t }), c);
const live = (i, set) => { i.oninput = () => { if (set(i) !== false) R.paint = true; }; i.onchange = () => { set(i); commit(); }; return i; };
const numI = (v, set, label, step = 'any') => live(el('input', { type: 'number', step, value: v === Infinity ? 1e9 : +(+v).toFixed(4), 'aria-label': label, title: label, inputMode: 'text' }), i => i.value === '' || isNaN(+i.value) ? false : set(+i.value));
const colorI = (h, set, label) => { const a = el('input', { type: 'color', value: '#' + h, 'aria-label': label }), b = el('input', { value: '#' + h.toUpperCase(), 'aria-label': label + ' hex' }); live(a, i => { b.value = i.value.toUpperCase(); set(i.value.slice(1)); }); live(b, i => { const m = /^#?([\da-f]{6})$/i.exec(i.value.trim()); if (!m) return false; a.value = '#' + m[1]; set(m[1].toLowerCase()); }); return el('div', { className: 'col' }, a, b); };
const selI = (v, opts, set, label) => { const s = el('select', { 'aria-label': label }, ...opts.map(o => Array.isArray(o) ? el('option', { value: o[0], textContent: o[1] }) : el('option', { value: o, textContent: o }))); s.value = v; s.onchange = () => { set(s.value); commit(); }; return s; };
const chk = (v, set, label) => { const c = el('input', { type: 'checkbox', checked: v, 'aria-label': label }); c.onchange = () => { set(c.checked); commit(); }; return c; };
const ENUM = { AutomaticSize: ['None', 'X', 'Y', 'XY'], TextXAlignment: ['Left', 'Center', 'Right'], TextYAlignment: ['Top', 'Center', 'Bottom'], TextTruncate: ['None', 'AtEnd'], ScaleType: ['Stretch', 'Fit', 'Crop', 'Slice', 'Tile'], ScrollingDirection: ['X', 'Y', 'XY'], FillDirection: ['Horizontal', 'Vertical'], HorizontalAlignment: ['Left', 'Center', 'Right'], VerticalAlignment: ['Top', 'Center', 'Bottom'], SortOrder: ['LayoutOrder', 'Name'], ApplyStrokeMode: ['Border', 'Contextual'], LineJoinMode: ['Round', 'Bevel', 'Miter'], ZIndexBehavior: ['Sibling', 'Global'], UIFlexAlignment: ['None', 'Fill', 'SpaceBetween'], StartCorner: ['TopLeft', 'TopRight', 'BottomLeft', 'BottomRight'], AspectType: ['FitWithinMaxSize', 'ScaleWithParentSize'], DominantAxis: ['Width', 'Height'],
  Font: 'MontserratBold MontserratMedium MontserratBlack GothamBold GothamMedium GothamBlack BuilderSans BuilderSansBold SourceSans SourceSansBold Roboto RobotoMono Code Ubuntu Oswald Nunito Arial ArialBold FredokaOne LuckiestGuy Bangers Cartoon PermanentMarker IndieFlower Kalam PatrickHand AmaticSC SciFi Michroma Arcade Jura Sarpanch TitilliumWeb JosefinSans Merriweather Garamond SpecialElite Creepster DenkOne'.split(' ') };
const NAMES = { BackgroundColor3: 'Color', BackgroundTransparency: 'See-through', BorderSizePixel: 'Border', ClipsDescendants: 'Cut overflow', TextColor3: 'Text color', TextTransparency: 'Text see-through', TextXAlignment: 'Align', TextYAlignment: 'Align up/down', ImageColor3: 'Image color', ImageTransparency: 'Image see-through', LayoutOrder: 'Order', AnchorPoint: 'Anchor', ZIndex: 'Layer', GroupTransparency: 'Group see-through', TextWrapped: 'Wrap text', TextScaled: 'Auto text size', PlaceholderText: 'Hint text', PlaceholderColor3: 'Hint color', AutomaticSize: 'Grow to fit', AutomaticCanvasSize: 'Scroll grows to fit' };
const pretty = k => NAMES[k] || k.replace(/([a-z])([A-Z])/g, '$1 $2');
function editor(o, k) {
  const v = o.p[k], d = R.DEF[o.cls][k], set = x => setP(o, k, x), enc = R.enc(v), t = typeof v === 'object' && v ? v.$type : typeof v, L = pretty(k);
  if (t === 'boolean') return chk(v, set, L); if (t === 'number') return numI(v, set, L, /Transparency/.test(k) ? '.05' : 'any');
  if (t === 'string') return live(k === 'Text' ? el('textarea', { value: v, rows: 2, 'aria-label': L }) : el('input', { value: v, 'aria-label': L }), i => set(i.value)); if (t === 'Color3') return colorI(enc.c, h => set(R.dec({ c: h })), L);
  const multi = (arr, names, mk, four) => { const a = arr.slice(); return el('div', { className: 'v' + (four ? ' four' : '') }, ...a.map((x, i) => numI(x, n => { const now = R.enc(o.p[k]); const c = (now.u || now.d || now.v || now.r).slice(); c[i] = n; set(mk(c)); }, names[i])).map((e, i) => el('label', {}, el('small', { textContent: names[i] }), e))); };
  if (t === 'UDim2') return multi(enc.u, ['X scale', 'X pixels', 'Y scale', 'Y pixels'], u => R.dec({ u }), true); if (t === 'UDim') return multi(enc.d, ['Scale', 'Pixels'], d => R.dec({ d })); if (t === 'Vector2') return multi(enc.v, ['X', 'Y'], v => R.dec({ v }));
  if (t === 'EnumItem') { const [T, n] = enc.e.split('.'), l = ENUM[T]; if (!l) return null; return selI(n, l.includes(n) ? l : [n, ...l], x => set(E(T, x)), L); }
  if (t === 'ColorSequence' || t === 'NumberSequence') { const key = t === 'ColorSequence' ? 's' : 'n', put = a => { a[0][0] = 0; a[a.length - 1][0] = 1; set(R.dec({ [key]: a.slice().sort((x, y) => x[0] - y[0]) })); }, w = el('div'), get = () => R.enc(o.p[k])[key]; get().forEach((q, i, all) => w.append(el('div', { className: 'stop' }, numI(q[0], n => { const a = get(); a[i][0] = Math.min(1, Math.max(0, n)); put(a); }, 'Position 0 to 1'), key === 's' ? colorI(q[1], h => { const a = get(); a[i][1] = h; put(a); }, 'Color') : numI(q[1], n => { const a = get(); a[i][1] = n; put(a); }, 'Value'), all.length > 2 && i && i < all.length - 1 ? B('x', () => { const a = get(); a.splice(i, 1); put(a); commit(); draw(); }) : null))); w.append(B('Add point', () => { const a = get(); a.splice(a.length - 1, 0, [.5, a[0][1]]); put(a); commit(); draw(); })); return w; }
  return null;
}
const MAIN = ['Text', 'PlaceholderText', 'Image', 'BackgroundColor3', 'BackgroundTransparency', 'TextColor3', 'TextSize', 'Font', 'TextXAlignment', 'ImageColor3', 'Position', 'Size', 'AnchorPoint', 'Visible', 'ZIndex', 'LayoutOrder'];
const HIDE = new Set(['Selectable', 'BorderColor3', 'SizeConstraint', 'FontFace', 'MaxVisibleGraphemes', 'CursorPosition', 'CanvasPosition', 'CurrentCamera', 'ResampleMode', 'IsLoaded', 'ImageRectOffset', 'ImageRectSize', 'SliceCenter', 'Selected', 'Modal', 'LightDirection', 'VerticalScrollBarInset', 'ElasticBehavior', 'GroupColor3', 'ItemLineAlignment', 'TextEditable', 'Ambient', 'LightColor', 'SliceScale', 'ResetOnSpawn']);
const fields = (o, ks) => ks.map(k => { const e = k in R.DEF[o.cls] && editor(o, k); return e && field(pretty(k), e); }).filter(Boolean);
const choose = (skip, label) => [['', label || 'Choose...'], ...everyone().filter(o => isG(o) && o !== skip).map(o => [o.uid, o.name])];
const needSel = () => [note('Tap something on the screen, or pick it in Layers.')];
function actions(o) {
  const m = o.meta || (o.meta = {}), a = m.act || (m.act = { type: 'none' }), w = [field('When tapped', selI(a.type || 'none', [['none', 'Nothing'], ['toggle', 'Show or hide a part'], ['show', 'Show a part'], ['hide', 'Hide a part'], ['page', 'Open a page'], ['close', 'Close the whole UI'], ['copy', 'Copy text'], ['print', 'Print text'], ['code', 'Run my code']], t => { a.type = t; draw(); }, 'When tapped'))];
  if (/toggle|show|hide|page/.test(a.type)) w.push(field('Which part', selI(a.to || '', choose(), x => a.to = x, 'Which part'))); if (/copy|print/.test(a.type)) w.push(field('Text', live(el('input', { value: a.text || '', 'aria-label': 'Text' }), i => { a.text = i.value; }))); if (a.type === 'code') w.push(field('Code', live(el('textarea', { value: a.text || '', rows: 4, 'aria-label': 'Code', spellcheck: false }), i => { a.text = i.value; })));
  if (m.comp === 'toggle') w.push(field('Starts on', chk(!!m.on, x => m.on = x, 'Starts on')), field('On color', colorI((m.onColor || 'e2e5ec').toLowerCase(), h => { m.onColor = h; }, 'On color'))); if (m.comp === 'slider') w.push(...[['min', 'Lowest'], ['max', 'Highest'], ['value', 'Starts at']].map(([k, t]) => field(t, numI(m[k], x => { m[k] = x; }, t))));
  if (m.comp) { const arg = { toggle: 'on', slider: 'value', dropdown: 'option' }[m.comp]; w.push(field(`Code (${arg})`, live(el('textarea', { value: m.code || `print("${o.name}", ${arg})`, rows: 4, 'aria-label': 'Code when it changes', spellcheck: false }), i => { m.code = i.value; }))); }
  w.push(field('Drag to move', selI(m.drag || '', [['', 'Off'], ...everyone().filter(x => isG(x) && (x === o || R.inside(o, x))).map(x => [x.uid, x === o ? 'This part' : x.name])], x => { m.drag = x; }, 'Drag to move'))); return w;
}
function align(x, y) { if (!isG(sel)) return; const u = [0, 0, 0, 0], P = R.enc(sel.p.Position).u, A = [sel.p.AnchorPoint.X, sel.p.AnchorPoint.Y]; if (x !== null) { P[0] = x; P[1] = 0; A[0] = x; } if (y !== null) { P[2] = y; P[3] = 0; A[1] = y; } setP(sel, 'AnchorPoint', R.dec({ v: A })); setP(sel, 'Position', R.dec({ u: P })); commit(); draw(); }
function convert(toScale) { const o = sel, s = o.abs.ps || 1, pr = o.parent, W = pr.cls === 'ScreenGui' ? R.vw : pr.abs.w, H = pr.cls === 'ScreenGui' ? R.vh : pr.abs.h; for (const k of ['Position', 'Size']) { const u = R.enc(o.p[k]).u; setP(o, k, R.dec({ u: toScale ? [u[0] + u[1] * s / W, 0, u[2] + u[3] * s / H, 0] : [0, Math.round(u[1] + u[0] * W / s), 0, Math.round(u[3] + u[2] * H / s)] })); } commit(); draw(); }
let iconQ = '', iconSet = 'lucide', shown = 120;
const TRIG = [['Open', 'When it opens'], ['Close', 'When it closes'], ['Hover', 'Mouse over'], ['Press', 'While pressed'], ['Click', 'When tapped'], ['Toggle', 'Tap on, tap off'], ['Loop', 'Always playing']]; let trig = 'Open';
const STYLES = ['Linear', 'Sine', 'Quad', 'Cubic', 'Quart', 'Quint', 'Exponential', 'Circular', 'Back', 'Bounce', 'Elastic'];
const clone = x => JSON.parse(JSON.stringify(x));
function goalRow(a, k) {
  const v = a.goal[k], put = x => { a.goal[k] = x; }, T = { Scale: 'Scale', Fade: 'Fade 0 to 1', Offset: 'Move by X, Y', Turn: 'Turn degrees', Shake: 'Shake pixels' }[k] || pretty(k); let e;
  if (typeof v === 'number') e = numI(v, put, T, '.05'); else if (v.c) e = colorI(v.c.toLowerCase(), h => put({ c: h }), T); else if (v.v || v.u || v.d) { const key = v.v ? 'v' : v.u ? 'u' : 'd'; e = el('div', { className: 'v' + (key === 'u' ? ' four' : '') }, ...v[key].map((x, i) => numI(x, n => { a.goal[k][key][i] = n; }, T + ' ' + (i + 1)))); } else return null;
  return field(T, el('div', { className: 'col' }, e, Object.keys(a.goal).length > 1 ? B('x', () => { delete a.goal[k]; commit(); draw(); }) : null));
}
const PANEL = {
  Add: () => [h3('Start from'), el('div', { className: 'grid' }, ...Parts.TEMPLATES.map(([t, i, f]) => tile(t, i, () => { if (mode !== 'edit') stop(); commit(); R.blank(); const map = {}, o = R.restore(f(), R.gui, map); remap(o, map); sel = null; commit(); say(t + ' added. Undo brings the old UI back.'); draw(); }))), ...Object.entries(Parts.PARTS).flatMap(([g, l]) => [h3(g), el('div', { className: 'grid' }, ...l.map(([t, i, f]) => tile(t, i, () => add(f()))))]), note('Parts go inside the frame you selected.')],
  Edit: () => {
    if (mode !== 'edit') return [note('Press Stop to edit.')]; const o = sel; if (!o) return [...needSel(), ...roots().map(g => B('Edit ' + g.name, () => pick(g), 'wide'))];
    const ks = Object.keys(R.DEF[o.cls]).filter(k => !HIDE.has(k)), main = ks.length < 12 ? ks : MAIN.filter(k => ks.includes(k)), rest = ks.filter(k => !main.includes(k)), nm = live(el('input', { value: o.name, 'aria-label': 'Name' }), i => { if (!i.value.trim()) return false; o.name = i.value.trim(); });
    const out = [field('Name', nm)]; if (o.cls === 'ScreenGui') { const m = o.meta || (o.meta = {}); return [...out, ...fields(o, ks), h3('Keyboard shortcut'), field('Key', selI(m.key || '', [['', 'None'], 'RightControl', 'RightShift', 'LeftAlt', 'Insert', 'Delete', 'F', 'G', 'K', 'L', 'M', 'P'], x => { m.key = x; }, 'Key')), field('Shows or hides', selI(m.keyTo || '', choose(), x => { m.keyTo = x; }, 'Shows or hides'))]; }
    if (!isG(o)) return [...fields(o, ks)];
    if ('Image' in R.DEF[o.cls]) out.push(B('Pick an icon', () => { tab = 'Icons'; draw(); }, 'wide')); out.push(...fields(o, main), el('div', { className: 'chips' }, B('Center', () => align(.5, .5)), B('Left', () => align(0, null)), B('Right', () => align(1, null)), B('Top', () => align(null, 0)), B('Bottom', () => align(null, 1)), B('Use scale', () => convert(true)), B('Use pixels', () => convert(false))));
    for (const k of o.kids.filter(k => /^UI/.test(k.cls))) { const n = (Parts.MODS.find(m => m[0] === k.cls) || [0, k.cls])[1]; out.push(el('details', { open: true }, el('summary', { textContent: n }), ...fields(k, Object.keys(R.DEF[k.cls]).filter(x => !HIDE.has(x))), B('Remove ' + n.toLowerCase(), () => { R.destroy(k); commit(); draw(); }))); }
    out.push(h3('Add style'), el('div', { className: 'chips' }, ...Parts.MODS.filter(m => !o.kids.some(k => k.cls === m[0])).map(([c, t, p]) => B(t, () => { R.restore({ c, n: c, p: clone(p) }, o); commit(); draw(); })))); out.push(h3('Action'), ...actions(o)); if (rest.length) out.push(el('details', {}, el('summary', { textContent: 'More settings' }), ...fields(o, rest))); return out;
  },
  Animate: () => {
    if (mode !== 'edit') return [note('Press Stop to edit.')]; if (!isG(sel)) return needSel(); const o = sel, m = o.meta || (o.meta = {}), l = m.anims || (m.anims = []);
    const out = [el('h2', { textContent: o.name }), field('When', selI(trig, TRIG, x => { trig = x; draw(); }, 'When')), el('div', { className: 'chips' }, ...Parts.PRESETS[trig].map(p => B(p.name, () => { const a = { on: trig, goal: clone(p.goal), time: p.time, style: p.style, dir: p.dir, wait: 0, name: p.name }; const i = l.findIndex(x => x.on === trig); if (i >= 0) l[i] = a; else l.push(a); commit(); draw(); tryAnim(a); })))];
    if (!l.length) out.push(note('Pick one to add it. It plays right away.'));
    l.forEach((a, i) => { const props = ['Scale', 'Fade', 'Offset', 'Turn', 'BackgroundColor3', 'BackgroundTransparency', 'Size', 'Position', ...('TextColor3' in R.DEF[o.cls] ? ['TextColor3'] : []), ...('ImageColor3' in R.DEF[o.cls] ? ['ImageColor3'] : [])].filter(k => !(k in a.goal)), DEFV = { Scale: 1.1, Fade: .5, Offset: { v: [0, -10] }, Turn: 10 };
      out.push(el('div', { className: 'anim' }, el('div', { className: 'bar' }, el('b', { textContent: TRIG.find(t => t[0] === a.on)[1] + (a.name ? ': ' + a.name : '') }), el('span', { className: 'sp' }), B('Play', () => tryAnim(a), 'main')), field('Seconds', numI(a.time, x => { if (x <= 0) return false; a.time = x; }, 'Seconds', '.05')), field('Wait first', numI(a.wait || 0, x => { a.wait = Math.max(0, x); }, 'Wait first', '.05')), field('Style', selI(a.style, STYLES, x => { a.style = x; }, 'Style')), field('Direction', selI(a.dir, ['In', 'Out', 'InOut'], x => { a.dir = x; }, 'Direction')), ...Object.keys(a.goal).map(k => goalRow(a, k)).filter(Boolean),
        a.goal.Shake ? null : field('Also change', selI('', [['', 'Add a property'], ...props.map(k => [k, { Offset: 'Move', Turn: 'Turn' }[k] || pretty(k)])], k => { if (k) { a.goal[k] = DEFV[k] ?? R.enc(o.p[k]); draw(); } }, 'Also change')),
        el('div', { className: 'chips' }, B('Copy to every ' + o.cls, () => { let n = 0; for (const x of everyone()) if (x.cls === o.cls && x !== o) { const M = x.meta || (x.meta = {}), L = M.anims || (M.anims = []), c = clone(a), j = L.findIndex(y => y.on === a.on); j >= 0 ? L[j] = c : L.push(c); n++; } commit(); say(`Copied to ${n} more`); }), B('Remove', () => { l.splice(i, 1); commit(); draw(); })))); });
    return out;
  },
  Icons: () => {
    const grid = el('div', { className: 'icons' }), count = note(''), more = B('Show more', () => { shown += 240; fill(); }, 'wide'), q = el('input', { className: 'wide', type: 'search', placeholder: 'Search icons', value: iconQ, 'aria-label': 'Search icons' }), s = el('select', { className: 'wide', 'aria-label': 'Icon set' }, ...Object.entries(Icons.STYLES).map(([v, t]) => el('option', { value: v, textContent: t })), el('option', { value: 'all', textContent: 'Everything' })); s.value = iconSet; s.style.marginTop = '8px';
    const fill = () => { const w = iconQ.toLowerCase().trim().split(/[\s-]+/).filter(Boolean), list = Icons.list.filter(i => (iconSet === 'all' || i.style === iconSet) && w.every(x => i.name.includes(x))); count.textContent = `${list.length.toLocaleString()} icons${sel && 'Image' in (R.DEF[sel.cls] || {}) ? '. Tap one to put it in ' + sel.name : '. Tap one to add it'}`; more.hidden = list.length <= shown; const part = list.slice(0, shown), sets = [...new Set(part.map(i => i.style))];
      const put = () => { grid.replaceChildren(...part.map(i => el('button', { title: i.name, 'aria-label': i.name, innerHTML: Icons.svg(i), onclick: () => useIcon(i) }))); }; let n = sets.length; if (!n) grid.replaceChildren(); else { if (!sets.every(Icons.ready)) grid.textContent = 'Loading...'; sets.forEach(x => Icons.need(x, () => { if (!--n && grid.isConnected !== false) put(); })); } };
    q.oninput = () => { iconQ = q.value; shown = 120; fill(); }; s.onchange = () => { iconSet = s.value; shown = 120; fill(); }; fill(); return [q, s, count, grid, more, note('Lucide (ISC). Solar by 480 Design (CC BY 4.0).')];
  },
  Layers: () => {
    if (mode !== 'edit') return [note('Press Stop to edit.')]; const t = el('div', { className: 'tree' }), ICON = { ScreenGui: 'monitor', Frame: 'square', TextLabel: 'type', TextButton: 'mouse-pointer-click', TextBox: 'text-cursor-input', ImageLabel: 'image', ImageButton: 'image-plus', ScrollingFrame: 'scroll-text', CanvasGroup: 'layers', ViewportFrame: 'box' }; let n = 0;
    const walk = (o, d) => { if (++n > 700) return; const b = el('button', { 'aria-pressed': o === sel, className: o.p.Visible === false ? 'off' : '', onclick: () => pick(o) }, el('i', { innerHTML: svg(ICON[o.cls] || 'circle') }), o.name); b.style.paddingLeft = 8 + d * 14 + 'px'; t.append(b); o.kids.filter(isG).forEach(k => walk(k, d + 1)); }; roots().forEach(g => walk(g, 0));
    const ok = isG(sel), mv = d => { const k = sel.parent.kids, i = k.indexOf(sel), j = i + d; if (j < 0 || j >= k.length) return; k.splice(i, 1); k.splice(j, 0, sel); sel.p.ZIndex = Math.max(1, sel.p.ZIndex); R.touch(); commit(); draw(); };
    return [ok ? el('div', { className: 'chips' }, B(sel.p.Visible ? 'Hide' : 'Show', () => { setP(sel, 'Visible', !sel.p.Visible); commit(); draw(); }), B('Earlier', () => mv(-1)), B('Later', () => mv(1))) : null, ok ? field('Move into', selI('', [['', 'Choose...'], ...everyone().filter(x => x !== sel && x !== sel.parent && !R.inside(x, sel) && (x.cls === 'ScreenGui' || isG(x))).map(x => [x.uid, x.name])], id => { const p = byUid(id); if (p) { R.setParent(sel, p); draw(); } }, 'Move into')) : null, t, n > 700 ? note('Only the first 700 parts are listed. Tap the screen to pick others.') : null];
  },
  Load: () => {
    const t = el('textarea', { className: 'src', value: loadText, spellcheck: false, placeholder: 'loadstring(game:HttpGet("https://..."))()\n\nor paste the full source code', 'aria-label': 'Script to load' }); t.oninput = () => loadText = t.value; const file = el('input', { type: 'file', accept: '.lua,.luau,.txt,.json', hidden: true });
    file.onchange = async () => { const f = file.files[0]; if (!f) return; const s = await f.text(); if (/\.json$/i.test(f.name)) { try { const j = JSON.parse(s); if (!Array.isArray(j) || !j.every(g => g.c === 'ScreenGui')) throw 0; if (mode !== 'edit') stop(); commit(); load(j); commit(); say('Project opened'); draw(); } catch { say('That is not a builder project', true); } } else { loadText = t.value = s; runSource(s); } file.value = ''; };
    return [el('h2', { textContent: 'Load any UI script' }), note('Paste a loadstring, a link or source code. Only run scripts you trust.'), t, el('div', { className: 'chips' }, B('Run', () => runSource(loadText), 'main'), B('Open file', () => file.click()), B('My Isnow UI', () => { loadText = t.value = ISNOW_EXAMPLE; runSource(ISNOW_EXAMPLE); }), B('Current code', () => { loadText = t.value = code; })), file, h3('Messages'), el('div', { id: 'log' }, ...logs.map(([k, x]) => el('div', { className: k, textContent: x }))), h3('Project'), el('div', { className: 'chips' }, B('Save project', () => saveFile((roots()[0] ? roots()[0].name : 'MyUI') + '.json', mode === 'edit' ? last : project || last)))];
  },
};
function useIcon(i) { if (mode !== 'edit') stop(); stopDemo(); const src = 'rbxassetid://' + i.id; if (sel && 'Image' in (R.DEF[sel.cls] || {})) { setP(sel, 'Image', src); setP(sel, 'ScaleType', E('ScaleType', 'Fit')); commit(); status(); } else if (sel && sel.cls === 'ImageButton') setP(sel, 'Image', src); else { add({ c: 'ImageLabel', n: 'Icon', p: { Image: src, BackgroundTransparency: 1, BorderSizePixel: 0, Size: { u: [0, 28, 0, 28] }, ImageColor3: { c: 'f5f5f8' }, ScaleType: { e: 'ScaleType.Fit' } } }); } say(i.name + ' added'); }
async function saveFile(name, data) {
  name = name.replace(/[^\w. -]/g, ''); if (self.claude && claude.use) { const d = downloads || await claude.use('downloads'); if (!d) return say('Files cannot be saved here. Use Copy.', true); try { await d.save({ filename: name, data: new Blob([data], { type: 'text/plain' }) }); say(name + ' saved'); } catch { say('Not saved. You can use Copy instead.', true); } return; }
  const a = el('a', { href: URL.createObjectURL(new Blob([data], { type: 'text/plain' })), download: name }); document.body.append(a); a.click(); a.remove(); say(name + ' saved');
}

// ---- buttons ----
for (const b of document.querySelectorAll('[data-i]')) b.dataset.name = b.dataset.i;
const paintIcons = () => { for (const b of document.querySelectorAll('[data-i]')) b.innerHTML = svg(b.dataset.i); };
$('play').onclick = () => mode === 'edit' ? play() : stop(); $('take').onclick = take; $('undo').onclick = () => { stopDemo(); travel(past, future); }; $('redo').onclick = () => { stopDemo(); travel(future, past); }; $('del').onclick = remove; $('dup').onclick = dup;
$('up').onclick = () => { if (sel && sel.parent && sel.parent !== R.gui) pick(sel.parent); status(); }; $('snap').onclick = () => { snapOn = !snapOn; $('snap').setAttribute('aria-pressed', snapOn); say(snapOn ? 'Snap on' : 'Snap off'); };
$('zoom').onclick = () => { zoom = zoom === 1 ? 2 : zoom === 2 ? 3 : 1; fit(); if (zoom > 1 && isG(sel)) { $('wrap').scrollLeft = (sel.abs.x + sel.abs.w / 2) * scale - $('wrap').clientWidth / 2; $('wrap').scrollTop = (sel.abs.y + sel.abs.h / 2) * scale - $('wrap').clientHeight / 2; } else if (zoom > 1) { $('wrap').scrollLeft = (R.vw * scale - $('wrap').clientWidth) / 2; $('wrap').scrollTop = (R.vh * scale - $('wrap').clientHeight) / 2; } say(zoom > 1 ? `Zoom ${zoom}x. Drag an empty spot to move around.` : 'Zoom off'); };
const setFull = v => { full = v; document.documentElement.classList.toggle('full', v); fit(); }; $('full').onclick = () => setFull(true); $('exit').onclick = () => setFull(false); $('size').onchange = fit;
$('copy').onclick = () => { if (mode === 'edit') { commit(); writeCode(); } copyText(code).then(ok => say(ok ? 'Code copied' : 'Copy was blocked. Use File instead.', !ok)); }; $('save').onclick = () => { if (mode === 'edit') { commit(); writeCode(); } const r = JSON.parse(last)[0]; saveFile((r ? r.n : 'MyUI') + '.lua', code); };
addEventListener('resize', fit); new ResizeObserver(() => { if (!full) fit(); }).observe($('left'));

// ---- start ----
let t0 = 0; const frame = t => { const dt = Math.min((t - t0) / 1000 || .016, .1); t0 = t; R.step(dt); const s = R.state(); $('scene').style.filter = mode === 'play' && s.blur ? `blur(${s.blur / 3}px)` : ''; if (cur) placeBox(); if (R.paint) R.render($('ui').getContext('2d')); const b = $('sel').style; if (mode === 'edit' && isG(sel) && !demo) { const a = sel.abs; b.display = 'block'; b.left = a.x + 'px'; b.top = a.y + 'px'; b.width = a.w + 'px'; b.height = a.h + 'px'; } else b.display = 'none'; requestAnimationFrame(frame); };
Icons.need('lucide', () => {
  let saved = null; try { saved = JSON.parse(localStorage.getItem(KEY)); } catch {} try { if (saved && saved.length) load(saved); else throw 0; } catch { R.blank(); const map = {}, o = R.restore(Parts.TEMPLATES.find(t => t[0] === 'Empty')[2](), R.gui, map); remap(o, map); }
  paintIcons(); setMode('edit'); commit(); changed(); fit(); draw(); say(everyone().length > 1 ? 'Tap a part to edit it, drag to move it' : 'Blank. Add your first part.'); requestAnimationFrame(frame); R.resetFonts(); document.fonts.ready.then(() => R.resetFonts()); document.fonts.addEventListener('loadingdone', () => R.resetFonts());
});
self.Builder = { get code() { return code; }, get sel() { return sel; }, pick, play, stop, runSource, take, byName: n => everyone().find(o => o.name === n), commit, draw };
}
