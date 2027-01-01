// Small Luau engine: compiles a script to JavaScript generators so task.wait and coroutines work.
const Lua = (() => {
  class LuaError extends Error { constructor(v) { super(typeof v === 'string' ? v : 'error object'); this.value = v; } }
  const S = { line: 0, chunk: 'script', thread: null };
  // Every compiled chunk gets its own range of line numbers, so an error names the right script.
  const chunks = ['script'], BASE = 1e6;
  const where = () => chunks[Math.floor(S.line / BASE)] + ':' + S.line % BASE;
  const fail = m => { throw new LuaError(where() + ': ' + m); };
  const truthy = v => v !== undefined && v !== false && v !== null;

  class Table {
    constructor(arr) { this.a = arr || []; this.m = null; this.meta = null; this.trim(); }
    trim() { const a = this.a; while (a.length && a[a.length - 1] === undefined) a.pop(); }
    get(k) {
      if (typeof k === 'number' && k > 0 && k <= this.a.length && Number.isInteger(k)) return this.a[k - 1];
      return this.m ? this.m.get(k) : undefined;
    }
    set(k, v) {
      if (k === undefined) fail('table index is nil');
      if (typeof k === 'number' && Number.isInteger(k) && k > 0) {
        const a = this.a;
        if (k <= a.length) { a[k - 1] = v; if (v === undefined && k === a.length) this.trim(); return; }
        if (k === a.length + 1) {
          if (v === undefined) { if (this.m) this.m.delete(k); return; }
          a.push(v);
          if (this.m && this.m.size) { this.m.delete(k); let n = k + 1; while (this.m.has(n)) { a.push(this.m.get(n)); this.m.delete(n++); } }
          return;
        }
      }
      if (v === undefined) { if (this.m) this.m.delete(k); } else (this.m || (this.m = new Map())).set(k, v);
    }
    entries() {
      const out = [];
      this.a.forEach((v, i) => { if (v !== undefined) out.push([i + 1, v]); });
      if (this.m) for (const e of this.m) out.push(e);
      return out;
    }
  }

  const typeOf = v => v === undefined || v === null ? 'nil' : v instanceof Table ? 'table' : typeof v === 'object' ? (v.$type || 'userdata') : typeof v;
  const baseType = v => { const t = typeOf(v); return ['nil', 'table', 'boolean', 'number', 'string', 'function', 'thread'].includes(t) ? t : 'userdata'; };
  const num2s = n => n === Infinity ? 'inf' : n === -Infinity ? '-inf' : n !== n ? 'nan' : Number.isInteger(n) ? String(n) : String(+n.toPrecision(14));
  let ids = 0; const idm = new WeakMap();
  const addr = o => { if (!idm.has(o)) idm.set(o, (0x55d0000 + ++ids * 32).toString(16)); return '0x' + idm.get(o); };
  const str = v => {
    if (v === undefined || v === null) return 'nil';
    if (typeof v === 'number') return num2s(v);
    if (typeof v === 'string') return v;
    if (typeof v === 'boolean') return String(v);
    if (v instanceof Table) { const f = v.meta && v.meta.get('__tostring'); return f ? str(first(runSync(f, v))) : 'table: ' + addr(v); }
    if (typeof v === 'function') return 'function: ' + addr(v);
    return v.$str ? v.$str() : typeOf(v) + ': ' + addr(v);
  };
  const first = r => r ? r[0] : undefined;
  const isGen = r => r && typeof r.next === 'function';
  const runSync = (f, ...a) => {
    let r = call(f, 'function', S.line, ...a);
    if (isGen(r)) { const x = r.next(); if (!x.done) fail('attempt to yield across a callback'); r = x.value; }
    return r;
  };

  let stringLib;
  const index = (o, k) => {
    if (o instanceof Table) {
      const v = o.get(k);
      if (v !== undefined || !o.meta) return v;
      const h = o.meta.get('__index');
      return h === undefined ? undefined : typeof h === 'function' ? first(runSync(h, o, k)) : index(h, k);
    }
    if (typeof o === 'string') return stringLib.get(k);
    if (o === undefined || o === null) fail(`attempt to index nil with '${str(k)}'`);
    if (typeof o === 'object') return o.$get(k);
    fail(`attempt to index ${typeOf(o)} with '${str(k)}'`);
  };
  const setindex = (o, k, v) => {
    if (o instanceof Table) {
      if (o.meta && o.get(k) === undefined) {
        const h = o.meta.get('__newindex');
        if (h) { typeof h === 'function' ? runSync(h, o, k, v) : setindex(h, k, v); return; }
      }
      o.set(k, v); return;
    }
    if (o === undefined || o === null) fail(`attempt to index nil with '${str(k)}'`);
    if (typeof o === 'object' && o.$set) { o.$set(k, v); return; }
    fail(`attempt to index ${typeOf(o)} with '${str(k)}'`);
  };
  const call = (f, name, line, ...a) => {
    S.line = line;
    if (typeof f === 'function') return f(...a);
    if (f instanceof Table && f.meta && f.meta.get('__call')) return f.meta.get('__call')(f, ...a);
    fail(`attempt to call a ${typeOf(f)} value` + (name ? ` (${name})` : ''));
  };
  const method = (o, name, line, ...a) => {
    S.line = line;
    const f = index(o, name);
    if (typeof f !== 'function') fail(`attempt to call missing method '${name}' of ${typeOf(o)}`);
    return f(o, ...a);
  };
  const tonum = v => typeof v === 'number' ? v : typeof v === 'string' && v.trim() !== '' && !isNaN(+v) ? +v : undefined;
  const OPS = { '+': ['__add', (a, b) => a + b], '-': ['__sub', (a, b) => a - b], '*': ['__mul', (a, b) => a * b], '/': ['__div', (a, b) => a / b],
    '%': ['__mod', (a, b) => b === Infinity ? a : a - Math.floor(a / b) * b], '^': ['__pow', (a, b) => a ** b], '//': ['__idiv', (a, b) => Math.floor(a / b)] };
  const arith = (op, a, b, line) => {
    if (typeof a === 'number' && typeof b === 'number') return OPS[op][1](a, b);
    S.line = line;
    const x = tonum(a), y = tonum(b);
    if (x !== undefined && y !== undefined) return OPS[op][1](x, y);
    for (const o of [a, b]) {
      if (o instanceof Table && o.meta && o.meta.get(OPS[op][0])) return first(runSync(o.meta.get(OPS[op][0]), a, b));
      if (o && o.$arith) { const r = o.$arith(op, a, b); if (r !== undefined) return r; }
    }
    fail(`attempt to perform arithmetic (${OPS[op][0].slice(2)}) on ${typeOf(a)}` + (typeOf(a) === typeOf(b) ? '' : ` and ${typeOf(b)}`));
  };
  const eq = (a, b) => a === b || (a && b && a.$eq && b.$eq ? a.$eq(b) : a === null && b === undefined);
  const less = (a, b, line, orEq) => {
    if (typeof a === typeof b && (typeof a === 'number' || typeof a === 'string')) return orEq ? a <= b : a < b;
    S.line = line; fail(`attempt to compare ${typeOf(a)} ${orEq ? '<=' : '<'} ${typeOf(b)}`);
  };
  const concat = (a, b, line) => {
    const ok = v => typeof v === 'string' || typeof v === 'number';
    if (ok(a) && ok(b)) return str(a) + str(b);
    S.line = line; fail(`attempt to concatenate ${typeOf(a)} with ${typeOf(b)}`);
  };
  const len = (o, line) => {
    if (typeof o === 'string') return o.length;
    if (o instanceof Table) return o.a.length;
    S.line = line; fail(`attempt to get length of a ${typeOf(o)} value`);
  };
  const unm = (v, line) => typeof v === 'number' ? -v : v && v.$arith ? v.$arith('*', v, -1) : arith('*', v, -1, line);

  const NEXT = (t, k) => {
    const e = t.entries();
    if (k === undefined) return e[0];
    const i = e.findIndex(x => x[0] === k);
    return e[i + 1];
  };
  const INEXT = (t, i) => { const v = index(t, i + 1); return v === undefined ? undefined : [i + 1, v]; };
  const iter = (ex, line) => {
    S.line = line;
    let [f, s, c] = ex;
    if (f instanceof Table) { s = f; f = NEXT; }
    if (f === NEXT) {
      const e = s.entries(); let i = 0;
      return { n() { while (i < e.length) { const k = e[i++][0], v = s.get(k); if (v !== undefined) return [k, v]; } } };
    }
    if (f === INEXT) { let i = 0; return { n() { const r = INEXT(s, i); i++; return r; } }; }
    if (typeof f !== 'function') fail(`attempt to iterate over a ${typeOf(f)} value`);
    return { f, s, c };
  };

  // ---- lexer ----
  const KW = new Set('and break do else elseif end false for function if in local nil not or repeat return then true until while'.split(' '));
  function lex(src, chunk) {
    const t = []; let i = 0, line = 1;
    const err = m => { throw new LuaError(`${chunk}:${line}: ${m}`); };
    const long = () => { const m = /^\[(=*)\[/.exec(src.slice(i, i + 40)); if (!m) return null; const close = ']' + m[1] + ']'; const e = src.indexOf(close, i); if (e < 0) err('unfinished long string'); let s = src.slice(i + m[0].length, e); i = e + close.length; const n = (s.match(/\n/g) || []).length; if (s[0] === '\n') s = s.slice(1); line += n; return s; };
    const esc = () => {
      const c = src[i++];
      const map = { n: '\n', t: '\t', r: '\r', a: '\x07', b: '\b', f: '\f', v: '\v', '\\': '\\', '"': '"', "'": "'", '`': '`', '{': '{' };
      if (map[c] !== undefined) return map[c];
      if (c === '\n') { line++; return '\n'; }
      if (c === 'x') { const h = src.slice(i, i + 2); i += 2; return String.fromCharCode(parseInt(h, 16)); }
      if (c === 'z') { while (/\s/.test(src[i])) { if (src[i] === '\n') line++; i++; } return ''; }
      if (c === 'u') { const e = src.indexOf('}', i); const h = src.slice(i + 1, e); i = e + 1; return String.fromCodePoint(parseInt(h, 16)); }
      if (/\d/.test(c)) { let d = c; while (d.length < 3 && /\d/.test(src[i])) d += src[i++]; return String.fromCharCode(+d); }
      err('invalid escape sequence');
    };
    while (i < src.length) {
      const c = src[i];
      if (c === '\n') { line++; i++; continue; }
      if (c === ' ' || c === '\t' || c === '\r' || c === '\ufeff') { i++; continue; }
      if (c === '-' && src[i + 1] === '-') { i += 2; if (long() === null) { while (i < src.length && src[i] !== '\n') i++; } continue; }
      if (/[A-Za-z_]/.test(c)) { let j = i + 1; while (j < src.length && /\w/.test(src[j])) j++; const w = src.slice(i, j); i = j; t.push({ k: KW.has(w) ? w : 'name', v: w, line }); continue; }
      if (/\d/.test(c) || (c === '.' && /\d/.test(src[i + 1] || ''))) {
        const m = /^(0[xX][\da-fA-F_]+|0[bB][01_]+|(\d[\d_]*)?\.?[\d_]*([eE][+-]?\d+)?)/.exec(src.slice(i, i + 60)); i += m[0].length;
        const v = Number(m[0].replace(/_/g, '')); if (isNaN(v)) err('malformed number'); t.push({ k: 'num', v, line }); continue;
      }
      if (c === '"' || c === "'") {
        const l0 = line; let s = ''; i++;
        while (src[i] !== c) { if (i >= src.length || src[i] === '\n') err('unfinished string'); if (src[i] === '\\') { i++; s += esc(); } else s += src[i++]; }
        i++; t.push({ k: 'str', v: s, line: l0 }); continue;
      }
      if (c === '`') {
        const parts = []; let s = ''; i++;
        while (src[i] !== '`') {
          if (i >= src.length) err('unfinished string');
          if (src[i] === '\\') { i++; s += esc(); } else if (src[i] === '{') { let d = 1, j = i + 1; while (d && j < src.length) { if (src[j] === '{') d++; if (src[j] === '}') d--; j++; } parts.push(s, lex(src.slice(i + 1, j - 1), chunk)); s = ''; i = j; } else s += src[i++];
        }
        i++; parts.push(s); t.push({ k: 'interp', v: parts, line }); continue;
      }
      if (c === '[') { const l0 = line, s = long(); if (s !== null) { t.push({ k: 'str', v: s, line: l0 }); continue; } }
      const op = ['...', '..=', '//=', '..', '==', '~=', '<=', '>=', '//', '::', '->', '+=', '-=', '*=', '/=', '%=', '^='].find(o => src.startsWith(o, i)) || c;
      if (!/^[-+*/%^#=~<>(){}\[\];:,.?|&]/.test(op)) err(`unexpected symbol near '${c}'`);
      i += op.length; t.push({ k: op, v: op, line });
    }
    t.push({ k: 'eof', v: '<eof>', line });
    return t;
  }

  // ---- compiler ----
  function compile(src, chunk = 'script') {
    const base = (chunks.push(chunk) - 1) * BASE;
    let T = lex(src, chunk), p = 0, uid = 0, scope = null;
    const q = JSON.stringify;
    const err = m => { throw new LuaError(`${chunk}:${T[p].line}: ${m}`); };
    const is = k => T[p].k === k, line = () => base + T[p].line;
    const acc = k => is(k) && (p++, true);
    const exp = k => { if (!is(k)) err(`expected '${k}' near '${T[p].v}'`); return T[p++]; };
    const push = () => { scope = { v: new Map(), up: scope }; }, pop = () => { scope = scope.up; };
    const decl = n => { const id = (/^\w+$/.test(n) ? n : 'v') + '$' + (++uid); scope.v.set(n, id); return id; };
    const find = n => { for (let s = scope; s; s = s.up) if (s.v.has(n)) return s.v.get(n); };
    const name = () => exp('name').v;
    const skipType = () => {
      do {
        if (is('{') || is('(')) { const o = T[p].k, c = o === '{' ? '}' : ')'; let d = 0; do { if (is(o)) d++; if (is(c)) d--; p++; } while (d && !is('eof')); if (acc('->')) skipType(); }
        else { if (is('nil') || is('true') || is('false') || is('str')) p++; else { name(); while (acc('.')) name(); if (is('<')) { let d = 0; do { if (is('<')) d++; if (is('>')) d--; p++; } while (d && !is('eof')); } } }
        acc('?');
      } while (acc('|') || acc('&'));
    };
    const optType = () => { if (acc(':')) skipType(); };
    const ends = new Set(['end', 'else', 'elseif', 'until', 'eof']);

    function block() { let o = ''; while (!ends.has(T[p].k)) { if (is('return')) { o += ret(); break; } o += stat(); } return o; }
    function scoped() { push(); const b = block(); pop(); return b; }
    function ret() { p++; let r = '[]'; if (!ends.has(T[p].k) && !is(';')) r = multi(exprs()); acc(';'); if (!ends.has(T[p].k)) err(`expected 'end' near '${T[p].v}'`); return `return ${r};\n`; }
    // expression nodes: {c: js, m: 'call' | 'va' | undefined}
    const one = e => e.m === 'call' ? `first(${e.c})` : e.m === 'va' ? 'va[0]' : e.c;
    const multi = l => {
      if (l.length === 1 && l[0].m) return l[0].m === 'va' ? 'va' : `(${l[0].c}||[])`;
      return '[' + args(l) + ']';
    };
    const args = l => l.map((e, i) => i === l.length - 1 && e.m ? (e.m === 'va' ? '...va' : `...(${e.c}||[])`) : one(e)).join(',');
    const exprs = () => { const l = [expr()]; while (acc(',')) l.push(expr()); return l; };
    const gen = c => ({ c: `(isGen($=${c})?yield* $:$)`, m: 'call' });

    function stat() {
      const L = line();
      if (acc(';')) return '';
      if (acc('if')) {
        let o = `if(truthy(${one(expr())})){\n`; exp('then'); o += scoped() + '}';
        for (;;) {
          if (acc('elseif')) { o += `else if(truthy(${one(expr())})){\n`; exp('then'); o += scoped() + '}'; }
          else if (acc('else')) { o += 'else{\n' + scoped() + '}'; exp('end'); break; }
          else { exp('end'); break; }
        }
        return o + '\n';
      }
      if (acc('while')) { const c = one(expr()); exp('do'); const b = scoped(); exp('end'); return `while(truthy(${c})){\n${b}}\n`; }
      if (acc('do')) { const b = scoped(); exp('end'); return `{\n${b}}\n`; }
      if (acc('repeat')) { push(); const b = block(); exp('until'); const c = one(expr()); pop(); return `for(;;){\n${b}if(truthy(${c}))break;}\n`; }
      if (acc('for')) {
        const n = [name()]; optType();
        if (acc('=')) {
          const a = one(expr()); exp(','); const b = one(expr()); const s = acc(',') ? one(expr()) : '1'; exp('do');
          push(); const v = decl(n[0]), i = '_i' + ++uid, e = '_e' + uid, st = '_s' + uid; const body = block(); pop(); exp('end');
          return `for(let ${i}=${a},${e}=${b},${st}=${s};${st}>0?${i}<=${e}:${i}>=${e};${i}+=${st}){let ${v}=${i};\n${body}}\n`;
        }
        while (acc(',')) { n.push(name()); optType(); }
        exp('in'); const ex = multi(exprs()); exp('do'); push(); const vs = n.map(decl); const body = block(); pop(); exp('end');
        const I = '_t' + ++uid, V = '_v' + uid;
        return `for(let ${I}=iter(${ex},${L});;){const ${V}=${I}.n?${I}.n():(isGen($=${I}.f(${I}.s,${I}.c))?yield* $:$);if(!${V}||${V}[0]===undefined)break;${I}.c=${V}[0];let [${vs}]=${V};\n${body}}\n`;
      }
      if (acc('function')) {
        const n = name(); let t = null;
        while (is('.') || is(':')) { const self = is(':'); p++; const k = name(); t = { o: t ? `index(${t.o},${t.k})` : ref(n), k: q(k) }; if (self) return `setindex(${t.o},${t.k},${fn(true)});\n`; }
        const f = fn(false);
        return t ? `setindex(${t.o},${t.k},${f});\n` : store(n, f) + ';\n';
      }
      if (acc('local')) {
        if (acc('function')) { const v = decl(name()); return `let ${v}=${fn(false)};\n`; }
        const n = []; do { n.push(name()); if (acc('<')) { name(); exp('>'); } optType(); } while (acc(','));
        if (!acc('=')) return `let ${n.map(decl).join(',')};\n`;
        const ex = exprs();
        if (n.length === ex.length) { const c = ex.map(one); return 'let ' + n.map((x, i) => `${decl(x)}=${c[i]}`).join(',') + ';\n'; }
        const m = multi(ex); return `let [${n.map(decl)}]=${m};\n`;
      }
      if (acc('break')) return 'break;\n';
      if (is('name') && T[p].v === 'continue' && !['=', '.', '(', ':', '[', ',', '+=', '-='].includes(T[p + 1].k)) { p++; return 'continue;\n'; }
      if (is('name') && (T[p].v === 'type' || T[p].v === 'export') && T[p + 1].k === 'name') { if (T[p].v === 'export') p++; p++; name(); exp('='); skipType(); return ''; }
      const e = suffixed();
      if (is('=') || is(',')) {
        const t = [e]; while (acc(',')) t.push(suffixed()); exp('='); const ex = exprs();
        if (t.length === 1 && ex.length === 1) return put(t[0], one(ex[0])) + ';\n';
        const V = '_m' + ++uid; return `{const ${V}=${multi(ex)};` + t.map((x, i) => put(x, `${V}[${i}]`)).join(';') + '}\n';
      }
      const m = /^(\.\.|\/\/|[-+*/%^])=$/.exec(T[p].k);
      if (m) { p++; const r = one(expr()); const o = m[1]; return put(e, o === '..' ? `concat(${one(e)},${r},${L})` : `arith(${q(o)},${one(e)},${r},${L})`) + ';\n'; }
      if (e.m !== 'call') err(`incomplete statement near '${T[p].v}'`);
      return e.c + ';\n';
    }
    const ref = n => find(n) || `G.get(${q(n)})`;
    const store = (n, v) => { const l = find(n); return l ? `${l}=${v}` : `G.set(${q(n)},${v})`; };
    const put = (e, v) => e.n ? store(e.n, v) : e.o ? `setindex(${e.o},${e.k},${v})` : err('cannot assign to this expression');

    function fn(self) {
      push(); const ps = self ? [decl('self')] : []; let va = '';
      if (is('<')) skipGeneric();
      exp('(');
      if (!is(')')) do { if (acc('...')) { va = ',...va'; optType(); break; } ps.push(decl(name())); optType(); } while (acc(','));
      exp(')'); if (acc(':')) skipType();
      const b = block(); pop(); exp('end');
      return `(function*(${(ps.join(',') + va).replace(/^,/, '')}){let $;\n${b}})`;
    }
    const skipGeneric = () => { while (!acc('>')) p++; };
    function table() {
      const L = line(); exp('{'); const arr = [], kv = [];
      while (!is('}')) {
        if (acc('[')) { const k = one(expr()); exp(']'); exp('='); kv.push(`[${k},${one(expr())}]`); }
        else if (is('name') && T[p + 1].k === '=') { const k = q(name()); p++; kv.push(`[${k},${one(expr())}]`); }
        else arr.push(expr());
        if (!acc(',') && !acc(';')) break;
      }
      if (!is('}')) err(`expected '}' (to close '{' at line ${L - base}) near '${T[p].v}'`);
      p++;
      return { c: `mk([${args(arr)}]${kv.length ? `,[${kv}]` : ''})` };
    }
    function primary() {
      if (is('name')) { const n = name(); return { c: ref(n), n }; }
      if (acc('(')) { const e = one(expr()); exp(')'); return { c: `(${e})` }; }
      err(`unexpected '${T[p].v}'`);
    }
    function suffixed() {
      let e = primary();
      for (;;) {
        const L = line();
        if (acc('.')) { const k = q(name()); const o = one(e); e = { c: `at(${o},${k},${L})`, o, k, nm: JSON.parse(k) }; }
        else if (acc('[')) { const k = one(expr()); exp(']'); const o = one(e); e = { c: `at(${o},${k},${L})`, o, k }; }
        else if (is(':') && T[p + 1].k === 'name') { p++; const m = name(); const a = callArgs(); e = gen(`method(${one(e)},${q(m)},${L}${a && ',' + a})`); }
        else if (is('(') || is('{') || is('str')) { const nm = e.n || e.nm || ''; const a = callArgs(); e = gen(`call(${one(e)},${q(nm)},${L}${a && ',' + a})`); }
        else if (acc('::')) { skipType(); e = { c: one(e) }; }
        else return e;
      }
    }
    function callArgs() {
      if (is('str')) return q(T[p++].v);
      if (is('{')) return table().c;
      exp('('); if (acc(')')) return ''; const a = args(exprs()); exp(')'); return a;
    }
    function simple() {
      const t = T[p];
      switch (t.k) {
        case 'num': p++; return { c: t.v === Infinity ? 'Infinity' : String(t.v) };
        case 'str': p++; return { c: q(t.v) };
        case 'nil': p++; return { c: 'undefined' };
        case 'true': case 'false': p++; return { c: t.k };
        case '...': p++; return { c: 'va', m: 'va' };
        case '{': return table();
        case 'function': p++; return { c: fn(false) };
        case 'interp': { p++; const parts = t.v.map(x => { if (typeof x === 'string') return q(x); const sT = T, sp = p; T = x; p = 0; const c = one(expr()); T = sT; p = sp; return `str(${c})`; }); return { c: '(' + parts.join('+') + ')' }; }
        case 'if': {
          p++; let c = `(truthy(${one(expr())})?`; exp('then'); c += one(expr()); let n = 1;
          while (acc('elseif')) { c += `:truthy(${one(expr())})?`; exp('then'); c += one(expr()); }
          exp('else'); return { c: c + ':' + one(expr()) + ')' };
        }
      }
      return suffixed();
    }
    const PRI = { or: [1, 1], and: [2, 2], '<': [3, 3], '>': [3, 3], '<=': [3, 3], '>=': [3, 3], '~=': [3, 3], '==': [3, 3], '..': [5, 4], '+': [6, 6], '-': [6, 6], '*': [7, 7], '/': [7, 7], '//': [7, 7], '%': [7, 7], '^': [10, 9] };
    function expr(lim = 0) {
      const L = line(); let l;
      if (acc('not')) l = { c: `!truthy(${one(expr(8))})` };
      else if (acc('-')) { const e = one(expr(8)); l = { c: /^[\d.]+$/.test(e) ? `(-${e})` : `unm(${e},${L})` }; }
      else if (acc('#')) l = { c: `len(${one(expr(8))},${L})` };
      else l = simple();
      for (;;) {
        const o = T[p].k, pr = PRI[o]; if (!pr || pr[0] <= lim) return l;
        const ln = line(); p++; const a = one(l), b = one(expr(pr[1]));
        l = { c: o === 'and' ? `(truthy($=${a})?${b}:$)` : o === 'or' ? `(truthy($=${a})?$:${b})` : o === '==' ? `eq(${a},${b})` : o === '~=' ? `!eq(${a},${b})`
          : o === '<' ? `less(${a},${b},${ln})` : o === '>' ? `less(${b},${a},${ln})` : o === '<=' ? `less(${a},${b},${ln},true)` : o === '>=' ? `less(${b},${a},${ln},true)`
          : o === '..' ? `concat(${a},${b},${ln})` : `arith(${q(o)},${a},${b},${ln})` };
      }
    }
    push(); const body = block(); if (!is('eof')) err(`unexpected '${T[p].v}'`);
    return `(function*(...va){let $;\n${body}})`;
  }
  const mk = (arr, kv) => { const t = new Table(arr); if (kv) for (const [k, v] of kv) if (v !== undefined) t.set(k, v); return t; };
  const at = (o, k, line) => { S.line = line; return index(o, k); };

  function load(src, chunk, G) {
    const js = compile(src, chunk);
    const key = '__lua' + Math.random().toString(36).slice(2);
    const env = { G, S, truthy, first, isGen, index, setindex, call, method, arith, eq, less, concat, len, unm, iter, mk, at, str };
    globalThis[key] = env;
    const code = `globalThis[${JSON.stringify(key)}].f=(({${Object.keys(env)}})=>${js})(globalThis[${JSON.stringify(key)}]);`;
    if (typeof document !== 'undefined') { const s = document.createElement('script'); s.textContent = code; document.head.append(s); s.remove(); } else (0, eval)(code);
    const f = env.f; delete globalThis[key];
    if (!f) throw new LuaError(chunk + ': could not be compiled');
    return f;
  }

  // ---- patterns ----
  function match(s, pat, init, anchorOnly) {
    let caps, level;
    const cls = (c, cl) => {
      const l = cl.toLowerCase(); let r;
      switch (l) { case 'a': r = /[A-Za-z]/.test(c); break; case 'd': r = /\d/.test(c); break; case 'l': r = /[a-z]/.test(c); break; case 's': r = /\s/.test(c); break; case 'u': r = /[A-Z]/.test(c); break; case 'w': r = /[A-Za-z0-9]/.test(c); break; case 'x': r = /[\da-fA-F]/.test(c); break; case 'p': r = /[!-\/:-@\[-`{-~]/.test(c); break; case 'c': r = c.charCodeAt(0) < 32; break; case 'g': r = c > ' ' && c < '\x7f'; break; default: return cl === c; }
      return cl === l ? r : !r;
    };
    const cend = p => { const c = pat[p++]; if (c === '%') return p + 1; if (c === '[') { if (pat[p] === '^') p++; do { if (p >= pat.length) fail('malformed pattern'); if (pat[p++] === '%') p++; } while (pat[p] !== ']'); return p + 1; } return p; };
    const single = (i, p, e) => {
      if (i >= s.length) return false; const c = s[i];
      if (pat[p] === '.') return true; if (pat[p] === '%') return cls(c, pat[p + 1]);
      if (pat[p] === '[') { let neg = false, k = p + 1; if (pat[k] === '^') { neg = true; k++; } for (; k < e - 1; k++) { if (pat[k] === '%') { k++; if (cls(c, pat[k])) return !neg; } else if (pat[k + 1] === '-' && k + 2 < e - 1) { if (pat[k] <= c && c <= pat[k + 2]) return !neg; k += 2; } else if (pat[k] === c) return !neg; } return neg; }
      return pat[p] === c;
    };
    const go = (i, p) => {
      if (p >= pat.length) return i;
      if (pat[p] === '(') { const pos = pat[p + 1] === ')'; caps[level] = { s: i, l: pos ? -2 : -1 }; level++; const r = go(i, p + (pos ? 2 : 1)); if (r < 0) level--; return r; }
      if (pat[p] === ')') { let l = level - 1; while (l >= 0 && caps[l].l !== -1) l--; caps[l].l = i - caps[l].s; const r = go(i, p + 1); if (r < 0) caps[l].l = -1; return r; }
      if (pat[p] === '$' && p === pat.length - 1) return i === s.length ? i : -1;
      if (pat[p] === '%' && pat[p + 1] === 'b') { if (s[i] !== pat[p + 2]) return -1; let d = 1, j = i + 1; for (; j < s.length; j++) { if (s[j] === pat[p + 3]) { if (--d === 0) return go(j + 1, p + 4); } else if (s[j] === pat[p + 2]) d++; } return -1; }
      const e = cend(p), q = pat[e];
      if (q === '?') { if (single(i, p, e)) { const r = go(i + 1, e + 1); if (r >= 0) return r; } return go(i, e + 1); }
      if (q === '*' || q === '+') { let n = 0; while (single(i + n, p, e)) n++; for (const m = q === '+' ? 1 : 0; n >= m; n--) { const r = go(i + n, e + 1); if (r >= 0) return r; } return -1; }
      if (q === '-') { for (;;) { const r = go(i, e + 1); if (r >= 0) return r; if (single(i, p, e)) i++; else return -1; } }
      return single(i, p, e) ? go(i + 1, e) : -1;
    };
    const anchor = pat[0] === '^';
    for (let i = init; i <= s.length; i++) {
      caps = []; level = 0; const e = go(i, anchor ? 1 : 0);
      if (e >= 0) return { i, e, caps: caps.slice(0, level).map(c => c.l === -2 ? c.s + 1 : s.slice(c.s, c.s + c.l)) };
      if (anchor) break;
    }
    return null;
  }
  const fmt = (f, a) => { let n = 0; return f.replace(/%([-+ #0]*)(\d*)(?:\.(\d+))?([diuoxXcsqeEfgG%*])/g, (m, fl, w, pr, c) => {
    if (c === '%') return '%'; const v = a[n++]; let o; const num = () => { const x = tonum(v); if (x === undefined) fail(`invalid argument #${n + 1} to 'format' (number expected, got ${typeOf(v)})`); return x; };
    switch (c) { case 'd': case 'i': case 'u': o = String(Math.trunc(num())); if (pr) o = o.padStart(+pr, '0'); break; case 'x': o = num().toString(16); break; case 'X': o = num().toString(16).toUpperCase(); break; case 'o': o = num().toString(8); break; case 'c': o = String.fromCharCode(num()); break;
      case 'f': o = num().toFixed(pr === undefined ? 6 : +pr); break; case 'e': case 'E': o = num().toExponential(pr === undefined ? 6 : +pr); break; case 'g': case 'G': o = String(+num().toPrecision(+(pr || 6) || 1)); break; case 'q': o = JSON.stringify(str(v)); break; default: o = str(v); if (pr !== undefined) o = o.slice(0, +pr); }
    if (fl.includes('+') && typeof v === 'number' && v >= 0) o = '+' + o;
    return fl.includes('-') ? o.padEnd(+w) : o[0] === '-' && fl.includes('0') ? '-' + o.slice(1).padStart(w - 1, '0') : o.padStart(+w, fl.includes('0') && c !== 's' ? '0' : ' '); }); };

  const lib = o => mk([], Object.entries(o));
  const S_ = v => typeof v === 'number' ? str(v) : typeof v === 'string' ? v : fail(`invalid argument #1 (string expected, got ${typeOf(v)})`);
  const rng = (s, i, j) => { let a = i === undefined ? 1 : i, b = j === undefined ? -1 : j; if (a < 0) a = Math.max(s.length + a + 1, 1); else if (a === 0) a = 1; if (b < 0) b = s.length + b + 1; return [a, Math.min(b, s.length)]; };
  function makeGlobals() {
    const G = new Table();
    const set = (k, v) => G.set(k, v);
    stringLib = lib({
      len: s => [S_(s).length], lower: s => [S_(s).toLowerCase()], upper: s => [S_(s).toUpperCase()], rep: (s, n, sep = '') => [n > 0 ? Array(n).fill(S_(s)).join(sep) : ''], reverse: s => [[...S_(s)].reverse().join('')],
      sub: (s, i, j) => { s = S_(s); const [a, b] = rng(s, i, j); return [a > b ? '' : s.slice(a - 1, b)]; },
      byte: (s, i = 1, j = i) => { s = S_(s); const [a, b] = rng(s, i, j), o = []; for (let k = a; k <= b; k++) o.push(s.charCodeAt(k - 1)); return o; },
      char: (...c) => [String.fromCharCode(...c)], format: (f, ...a) => [fmt(S_(f), a)],
      find: (s, pt, init = 1, plain) => { s = S_(s); pt = S_(pt); let i = init < 0 ? Math.max(0, s.length + init) : Math.max(0, init - 1); if (i > s.length) return [undefined]; if (truthy(plain)) { const k = s.indexOf(pt, i); return k < 0 ? [undefined] : [k + 1, k + pt.length]; } const m = match(s, pt, i); return m ? [m.i + 1, m.e, ...m.caps] : [undefined]; },
      match: (s, pt, init = 1) => { s = S_(s); const m = match(s, S_(pt), Math.max(0, init - 1)); return m ? (m.caps.length ? m.caps : [s.slice(m.i, m.e)]) : [undefined]; },
      gmatch: (s, pt) => { s = S_(s); let i = 0, last = -1; return [() => { while (i <= s.length) { const m = match(s, pt, i); if (!m) { i = s.length + 1; return [undefined]; } if (m.e === last && m.e === m.i) { i = m.i + 1; continue; } i = last = m.e; if (m.e === m.i) i++; return m.caps.length ? m.caps : [s.slice(m.i, m.e)]; } return [undefined]; }]; },
      gsub: (s, pt, r, max = Infinity) => {
        s = S_(s); let o = '', i = 0, n = 0;
        while (n < max) { const m = match(s, pt, i); if (!m) break; n++; o += s.slice(i, m.i); const whole = s.slice(m.i, m.e), c = m.caps.length ? m.caps : [whole]; let v;
          if (typeof r === 'function') v = first(runSync(r, ...c)); else if (r instanceof Table) v = index(r, c[0]); else v = str(r).replace(/%(.)/g, (_, d) => d === '0' ? whole : /\d/.test(d) ? str(c[d - 1]) : d);
          o += truthy(v) ? str(v) : whole; if (m.e === m.i) { if (m.i < s.length) o += s[m.i]; i = m.i + 1; } else i = m.e; if (i > s.length || pt[0] === '^') break; }
        return [o + s.slice(i), n];
      },
      split: (s, sep = ',') => [mk(S_(s).split(sep))],
    });
    set('string', stringLib);
    const T_ = t => t instanceof Table ? t : fail(`invalid argument #1 (table expected, got ${typeOf(t)})`);
    const unpack = (t, i = 1, j) => { const o = []; for (let k = i, e = j === undefined ? t.a.length : j; k <= e; k++) o.push(t.get(k)); return o; };
    set('table', lib({
      insert: (...x) => { const t = T_(x[0]); if (x.length < 3) t.set(t.a.length + 1, x[1]); else t.a.splice(x[1] - 1, 0, x[2]); return []; },
      remove: (t, i) => { const a = T_(t).a; if (!a.length) return [undefined]; if (i === undefined) { const v = a.pop(); t.trim(); return [v]; } if (i < 1 || i > a.length) return [undefined]; const v = a.splice(i - 1, 1)[0]; t.trim(); return [v]; },
      concat: (t, sep = '', i = 1, j) => [unpack(T_(t), i, j).map(v => typeof v === 'string' || typeof v === 'number' ? str(v) : fail(`invalid value (${typeOf(v)}) in table for 'concat'`)).join(sep)],
      unpack, pack: (...a) => { const t = new Table([...a]); t.set('n', a.length); return [t]; }, find: (t, v, i = 1) => { for (let k = i - 1; k < T_(t).a.length; k++) if (eq(t.a[k], v)) return [k + 1]; return [undefined]; },
      clear: t => { t.a.length = 0; t.m = null; return []; }, clone: t => { const c = new Table([...t.a]); if (t.m) c.m = new Map(t.m); return [c]; }, create: (n, v) => [new Table(Array(n).fill(v))], freeze: t => [t], isfrozen: () => [false],
      sort: (t, f) => { const lt = f ? (a, b) => truthy(first(runSync(f, a, b))) : (a, b) => less(a, b, S.line); t.a.sort((a, b) => lt(a, b) ? -1 : lt(b, a) ? 1 : 0); return []; }, move: (a, f, e, t, b = a) => { const v = unpack(a, f, e); v.forEach((x, i) => b.set(t + i, x)); return [b]; },
    }));
    set('unpack', unpack);
    const M = {}; for (const k of 'abs ceil floor sqrt sin cos tan asin acos exp max min'.split(' ')) M[k] = (...a) => { for (const v of a) if (typeof v !== 'number') fail(`invalid argument to '${k}' (number expected, got ${typeOf(v)})`); return [Math[k](...a)]; };
    set('math', lib({ ...M, pi: Math.PI, huge: Infinity, atan: (a, b) => [b === undefined ? Math.atan(a) : Math.atan2(a, b)], atan2: (a, b) => [Math.atan2(a, b)], deg: a => [a * 180 / Math.PI], rad: a => [a * Math.PI / 180], pow: (a, b) => [a ** b], fmod: (a, b) => [a % b], modf: a => [Math.trunc(a), a - Math.trunc(a)], log: (a, b) => [b ? Math.log(a) / Math.log(b) : Math.log(a)], sign: a => [Math.sign(a)], round: a => [Math.sign(a) * Math.round(Math.abs(a))],
      clamp: (v, a, b) => { if (a > b) fail('max must be greater than or equal to min'); return [Math.min(Math.max(v, a), b)]; }, random: (a, b) => [a === undefined ? Math.random() : b === undefined ? 1 + Math.floor(Math.random() * a) : a + Math.floor(Math.random() * (b - a + 1))], randomseed: () => [], noise: () => [0] }));
    set('pairs', t => [NEXT, T_(t)]); set('ipairs', t => [INEXT, T_(t), 0]); set('next', (t, k) => NEXT(t, k) || [undefined]);
    set('type', v => [baseType(v)]); set('typeof', v => [typeOf(v)]); set('tostring', v => [str(v)]);
    set('tonumber', (v, b) => [b ? (x => isNaN(x) ? undefined : x)(parseInt(v, b)) : tonum(v)]);
    set('select', (n, ...a) => n === '#' ? [a.length] : a.slice(n < 0 ? n : n - 1));
    set('error', (v, l = 1) => { throw new LuaError(typeof v === 'string' && l > 0 ? `${where()}: ${v}` : v); });
    set('assert', (...a) => { if (!truthy(a[0])) throw new LuaError(a[1] === undefined ? 'assertion failed!' : a[1]); return a; });
    const ev = e => e instanceof LuaError ? e.value : e instanceof RangeError ? 'stack overflow' : 'engine: ' + e.message;
    set('pcall', function* (f, ...a) { try { let r = call(f, 'function', S.line, ...a); if (isGen(r)) r = yield* r; return [true, ...(r || [])]; } catch (e) { return [false, ev(e)]; } });
    set('xpcall', function* (f, h, ...a) { try { let r = call(f, 'function', S.line, ...a); if (isGen(r)) r = yield* r; return [true, ...(r || [])]; } catch (e) { return [false, ...(runSync(h, ev(e)) || [])]; } });
    set('setmetatable', (t, m) => { t.meta = m || null; return [t]; }); set('getmetatable', t => [t && t.meta || undefined]);
    set('rawget', (t, k) => [t.get(k)]); set('rawset', (t, k, v) => { t.set(k, v); return [t]; }); set('rawequal', (a, b) => [a === b]); set('rawlen', t => [len(t)]);
    const pad = n => String(n).padStart(2, '0'), DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'], MON = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    set('os', lib({ clock: () => [performance.now() / 1000], time: () => [Math.floor(Date.now() / 1000)], date: (f = '%c', t) => { const d = t === undefined ? new Date() : new Date(t * 1000); f = f.replace(/^!/, ''); if (f === '*t') return [lib({ year: d.getFullYear(), month: d.getMonth() + 1, day: d.getDate(), hour: d.getHours(), min: d.getMinutes(), sec: d.getSeconds() })]; return [f.replace(/%(.)/g, (_, c) => ({ Y: d.getFullYear(), y: pad(d.getFullYear() % 100), m: pad(d.getMonth() + 1), d: pad(d.getDate()), H: pad(d.getHours()), I: pad(d.getHours() % 12 || 12), M: pad(d.getMinutes()), S: pad(d.getSeconds()), p: d.getHours() < 12 ? 'AM' : 'PM', A: DAYS[d.getDay()], a: DAYS[d.getDay()].slice(0, 3), B: MON[d.getMonth()], b: MON[d.getMonth()].slice(0, 3), X: `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`, x: d.toLocaleDateString(), c: d.toLocaleString(), '%': '%' })[c] ?? '')]; } }));
    set('_G', G); set('_VERSION', 'Luau');
    return G;
  }
  return { Table, LuaError, S, compile, load, makeGlobals, mk, lib, str, typeOf, truthy, first, isGen, runSync, call, fail, index, eq };
})();
if (typeof module !== 'undefined') module.exports = Lua;
