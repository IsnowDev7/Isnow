// Finds, loads and draws icons. Each style is its own file and is loaded the first time it is needed.
const Icons = (() => {
  const loaded = {}, waiting = {}, byId = new Map(), names = {}, cache = new Map();
  const STYLES = { lucide: 'Lucide', linear: 'Solar Linear', bold: 'Solar Bold', 'bold-duotone': 'Solar Bold Duotone', 'line-duotone': 'Solar Line Duotone', broken: 'Solar Broken', outline: 'Solar Outline' };
  const list = [];
  for (const style in STYLES) for (const row of ICON_INDEX[style].split('\n')) { const [name, id] = row.split(' '); const o = { name, id, style }; list.push(o); byId.set(id, o); names[(style === 'lucide' ? 'lucide:' : 'solar:') + name] = id; }
  const need = (style, done) => {
    if (loaded[style]) return done(); if (waiting[style]) { waiting[style].push(done); return; } waiting[style] = [done];
    const s = document.createElement('script'); s.src = 'icons-' + style + '.js'; s.onerror = () => { delete waiting[style]; }; document.head.append(s);
  };
  const parse = (str, lucide) => str.split('~').map(q => { const i = q.indexOf('|'), h = q.slice(0, i), o = /o([\d.]+)/.exec(h), w = /w([\d.]+)/.exec(h); return { k: +h[0], op: o ? +o[1] : 1, w: w ? +w[1] : lucide ? 2 : 1.5, d: q.slice(i + 1) }; });
  const get = i => { let p = cache.get(i.id); if (!p) { const raw = loaded[i.style][i.name]; if (raw === undefined) return null; p = parse(raw, i.style === 'lucide'); cache.set(i.id, p); } return p; };
  return {
    STYLES, list, need, ready: s => !!loaded[s], has: id => byId.has(id), info: id => byId.get(id), id: (n, set = 'lucide') => names[set + ':' + n],
    add(style, data) { loaded[style] = data; const w = waiting[style] || []; delete waiting[style]; w.forEach(f => f()); },
    shapes(id, later) { const i = byId.get(id); if (!i) return null; if (!loaded[i.style]) { need(i.style, later); return null; } return get(i); },
    pack: set => list.filter(i => (i.style === 'lucide') === (set === 'lucide') && ['lucide', 'solar'].includes(set)).map(i => [i.name, 'rbxassetid://' + i.id]),
    svg(i) { const p = get(i); if (!p) return ''; return '<svg viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round">' + p.map(q => q.k === 2 ? `<path d="${q.d}" stroke="currentColor" stroke-width="${q.w}" opacity="${q.op}"/>` : `<path d="${q.d}" fill="currentColor" opacity="${q.op}"${q.k ? ' fill-rule="evenodd"' : ''}/>`).join('') + '</svg>'; },
  };
})();
