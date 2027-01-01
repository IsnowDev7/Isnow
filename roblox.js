// Roblox UI simulator: instances, layout, tweens, input and a canvas renderer.
const Roblox = (() => {
  const { Table, LuaError, S, mk, lib, str, typeOf, truthy, first, isGen, runSync, fail } = Lua;
  const R = { onLog() {}, onClipboard() {}, onStop() {}, files: new Map(), sources: {}, icons: {}, vw: 844, vh: 390 };
  let now = 0, dirty = true, threads = new Set(), timers = [], tweens = new Set(), gen = 0;

  // ---- scheduler ----
  const report = e => R.onLog('error', e instanceof LuaError ? str(e.value) : 'Preview engine: ' + (e && e.message), e);
  class Thread { constructor(f, a) { this.$type = 'thread'; this.f = f; this.a = a; this.status = 'suspended'; this.g = gen; this.chunk = S.chunk; } $get() {} }
  function resume(th, ...args) {
    if (th.status === 'dead' || th.g !== gen) return [false, 'cannot resume dead coroutine'];
    const prev = S.thread, pc = S.chunk; S.thread = th; S.chunk = th.chunk; th.status = 'running';
    try {
      if (!th.it) { const r = Lua.call(th.f, 'function', S.line, ...(th.a || []), ...args); if (!isGen(r)) { th.status = 'dead'; return [true, ...(r || [])]; } th.it = r; args = []; }
      const x = th.it.next(args);
      if (x.done) { th.status = 'dead'; return [true, ...(x.value || [])]; }
      th.status = 'suspended'; const y = x.value;
      if (y.wait !== undefined) { const t0 = now; after(y.wait, () => run(th, now - t0)); return [true]; }
      if (y.signal) { const c = y.signal.connect((...a) => { c.off(); run(th, ...a); }); return [true]; }
      return [true, ...y.co];
    } catch (e) { th.status = 'dead'; th.err = e; return [false, e instanceof LuaError ? e.value : e.message]; } finally { S.thread = prev; S.chunk = pc; }
  }
  const run = (th, ...a) => { const r = resume(th, ...a); if (!r[0] && th.err) { report(th.err); th.err = null; } return th; };
  const spawn = (f, ...a) => f instanceof Thread ? run(f, ...a) : run(new Thread(f), ...a);
  const after = (t, fn) => { const o = { at: now + Math.max(t || 0, 0), fn, n: timers.length }; timers.push(o); return o; };

  class Signal {
    constructor() { this.$type = 'RBXScriptSignal'; this.l = []; }
    connect(fn) { const c = { fn, off: () => { const i = this.l.indexOf(c); if (i >= 0) this.l.splice(i, 1); } }; this.l.push(c); return c; }
    fire(...a) { for (const c of this.l.slice()) if (this.l.includes(c)) c.lua ? spawn(c.fn, ...a) : c.fn(...a); }
    $get(k) {
      if (k === 'Connect' || k === 'Once') return (s, fn) => { if (typeof fn !== 'function') fail('Attempt to connect failed: Passed value is not a function'); const c = this.connect(fn); c.lua = true; if (k === 'Once') { c.lua = false; c.fn = (...a) => { c.off(); spawn(fn, ...a); }; } return [{ $type: 'RBXScriptConnection', $get: p => p === 'Disconnect' ? () => { c.off(); return []; } : p === 'Connected' ? this.l.includes(c) : undefined }]; };
      if (k === 'Wait') return function* () { return yield { signal: this_ }; }; const this_ = this;
      fail(`${k} is not a valid member of RBXScriptSignal`);
    }
  }
  Signal.prototype.$get = (orig => function (k) { const me = this; return k === 'Wait' ? function* () { return yield { signal: me }; } : orig.call(this, k); })(Signal.prototype.$get);

  // ---- value types ----
  const V = (type, keys, methods = {}, ar) => class {
    constructor(...a) { this.$type = type; keys.forEach((k, i) => { this[k] = a[i] === undefined ? 0 : a[i]; }); }
    $get(k) { if (k in methods) return methods[k]; const v = this[k]; if (v === undefined || k[0] === '$') fail(`${k} is not a valid member of ${type}`); return typeof v === 'function' ? undefined : v; }
    $set(k) { fail(`${k} cannot be assigned to`); }
    $eq(o) { return o.$type === type && keys.every(k => this[k] === o[k] || (this[k] && this[k].$eq && this[k].$eq(o[k]))); }
    $str() { return keys.map(k => str(typeof this[k] === 'number' ? +this[k].toFixed(6) : this[k])).join(', '); }
    $arith(op, a, b) { return ar && ar(op, a, b); }
  };
  const vec = (C, keys) => (op, a, b) => { const f = { '+': (x, y) => x + y, '-': (x, y) => x - y, '*': (x, y) => x * y, '/': (x, y) => x / y }[op]; if (!f) return; const g = (o, k) => typeof o === 'number' ? o : o[k]; if ((typeof a === 'number' || typeof b === 'number') && '+-'.includes(op)) return; return new (C())(...keys.map(k => f(g(a, k), g(b, k)))); };
  const mag = (o, ks) => Math.hypot(...ks.map(k => o[k]));
  class Vector2 extends V('Vector2', ['X', 'Y'], { Lerp: (a, b, t) => [new Vector2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t)] }, vec(() => Vector2, ['X', 'Y'])) { get Magnitude() { return mag(this, ['X', 'Y']); } get Unit() { const m = this.Magnitude || 1; return new Vector2(this.X / m, this.Y / m); } }
  class Vector3 extends V('Vector3', ['X', 'Y', 'Z'], { Lerp: (a, b, t) => [new Vector3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t)] }, vec(() => Vector3, ['X', 'Y', 'Z'])) { get Magnitude() { return mag(this, ['X', 'Y', 'Z']); } get Unit() { const m = this.Magnitude || 1; return new Vector3(this.X / m, this.Y / m, this.Z / m); } }
  class UDim extends V('UDim', ['Scale', 'Offset'], {}, (op, a, b) => op === '+' ? new UDim(a.Scale + b.Scale, a.Offset + b.Offset) : op === '-' ? new UDim(a.Scale - b.Scale, a.Offset - b.Offset) : undefined) {}
  const ud = (a, b, t) => new UDim(a.Scale + (b.Scale - a.Scale) * t, a.Offset + (b.Offset - a.Offset) * t);
  class UDim2 extends V('UDim2', ['X', 'Y'], { Lerp: (a, b, t) => [new UDim2(ud(a.X, b.X, t), ud(a.Y, b.Y, t))] }, (op, a, b) => b.$type === 'UDim2' && '+-'.includes(op) ? new UDim2(a.X.$arith(op, a.X, b.X), a.Y.$arith(op, a.Y, b.Y)) : undefined) { get Width() { return this.X; } get Height() { return this.Y; } $str() { return `{${this.X.$str()}}, {${this.Y.$str()}}`; } }
  const U2 = (a = 0, b = 0, c = 0, d = 0) => typeof a === 'object' ? new UDim2(a, b || new UDim()) : new UDim2(new UDim(a, b), new UDim(c, d));
  const h2 = v => Math.round(Math.min(Math.max(v, 0), 1) * 255).toString(16).padStart(2, '0');
  const toHSV = c => { const mx = Math.max(c.R, c.G, c.B), d = mx - Math.min(c.R, c.G, c.B); let h = !d ? 0 : mx === c.R ? ((c.G - c.B) / d) % 6 : mx === c.G ? (c.B - c.R) / d + 2 : (c.R - c.G) / d + 4; h /= 6; return [h < 0 ? h + 1 : h, mx ? d / mx : 0, mx]; };
  class Color3 extends V('Color3', ['R', 'G', 'B'], { Lerp: (a, b, t) => [new Color3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)], ToHSV: toHSV, ToHex: c => [h2(c.R) + h2(c.G) + h2(c.B)] }) {}
  const fromHSV = (h, s, v) => { const f = n => { const k = (n + h * 6) % 6; return v - v * s * Math.max(0, Math.min(k, 4 - k, 1)); }; return new Color3(f(5), f(3), f(1)); };
  class Rect extends V('Rect', ['x0', 'y0', 'x1', 'y1']) { get Min() { return new Vector2(this.x0, this.y0); } get Max() { return new Vector2(this.x1, this.y1); } }
  class TweenInfo extends V('TweenInfo', ['Time', 'EasingStyle', 'EasingDirection', 'RepeatCount', 'Reverses', 'DelayTime']) {}
  class CSK extends V('ColorSequenceKeypoint', ['Time', 'Value']) {}
  class NSK extends V('NumberSequenceKeypoint', ['Time', 'Value', 'Envelope']) {}
  class CSeq extends V('ColorSequence', ['k']) { get Keypoints() { return new Table([...this.k]); } $eq(o) { return o === this; } }
  class NSeq extends V('NumberSequence', ['k']) { get Keypoints() { return new Table([...this.k]); } $eq(o) { return o === this; } }
  class CFrame extends V('CFrame', ['Position', 'LookVector']) { get X() { return this.Position.X; } get Y() { return this.Position.Y; } get Z() { return this.Position.Z; } $str() { return this.Position.$str(); } }
  class Font extends V('Font', ['Family', 'Weight', 'Style']) {}
  const need = (v, t, n, f) => typeOf(v) === t ? v : fail(`invalid argument #${n} to '${f}' (${t} expected, got ${typeOf(v)})`);
  const nums = (C, n) => (...a) => { a.slice(0, n).forEach((v, i) => v === undefined || need(v, 'number', i + 1, 'new')); return [new C(...a)]; };

  // ---- enums ----
  const KEYS = new Set('Unknown Backspace Tab Return Escape Space Zero One Two Three Four Five Six Seven Eight Nine A B C D E F G H I J K L M N O P Q R S T U V W X Y Z F1 F2 F3 F4 F5 F6 F7 F8 F9 F10 F11 F12 Up Down Left Right Insert Home End PageUp PageDown Delete LeftShift RightShift LeftControl RightControl LeftAlt RightAlt LeftSuper RightSuper CapsLock Minus Equals Comma Period Slash Semicolon Quote LeftBracket RightBracket BackSlash Backquote ButtonA ButtonB ButtonX ButtonY'.split(' '));
  const LIMIT = { KeyCode: KEYS, UserInputType: new Set('MouseButton1 MouseButton2 MouseButton3 MouseWheel MouseMovement Touch Keyboard Focus Accelerometer Gyro Gamepad1 TextInput None'.split(' ')) };
  const enums = {};
  const E = (t, n) => { const T = enums[t] || (enums[t] = {}); return T[n] || (T[n] = { $type: 'EnumItem', Name: n, $get: k => k === 'Name' ? n : k === 'Value' ? 0 : k === 'EnumType' ? undefined : fail(`${k} is not a valid member of EnumItem`), $str: () => `Enum.${t}.${n}` }); };
  const EnumG = { $type: 'Enums', $get: t => ({ $type: 'Enum', $str: () => t, $get: n => { if (n === 'GetEnumItems') return () => [mk([...(LIMIT[t] || Object.keys(enums[t] || {}))].map(x => E(t, x)))]; if (typeof n !== 'string' || (LIMIT[t] && !LIMIT[t].has(n))) fail(`${str(n)} is not a valid member of "Enum.${t}"`); return E(t, n); } }) };

  // ---- instances ----
  const W = new Color3(1, 1, 1), BK = new Color3(.106, .165, .208);
  const GUIOBJ = { Active: false, AnchorPoint: new Vector2(), AutomaticSize: E('AutomaticSize', 'None'), BackgroundColor3: new Color3(.64, .635, .647), BackgroundTransparency: 0, BorderColor3: BK, BorderSizePixel: 1, ClipsDescendants: false, LayoutOrder: 0, Position: U2(), Rotation: 0, Selectable: false, Size: U2(), SizeConstraint: E('SizeConstraint', 'RelativeXY'), Visible: true, ZIndex: 1, Interactable: true };
  const TEXT = { Text: '', Font: E('Font', 'SourceSans'), FontFace: undefined, TextSize: 14, TextColor3: BK, TextTransparency: 0, TextStrokeTransparency: 1, TextStrokeColor3: new Color3(), TextXAlignment: E('TextXAlignment', 'Center'), TextYAlignment: E('TextYAlignment', 'Center'), TextWrapped: false, TextScaled: false, TextTruncate: E('TextTruncate', 'None'), RichText: false, LineHeight: 1, MaxVisibleGraphemes: -1 };
  const IMG = { Image: '', ImageColor3: W, ImageTransparency: 0, ScaleType: E('ScaleType', 'Stretch'), SliceCenter: new Rect(0, 0, 0, 0), SliceScale: 1, ImageRectOffset: new Vector2(), ImageRectSize: new Vector2(), ResampleMode: E('ResamplerMode', 'Default'), IsLoaded: true };
  const BTN = { AutoButtonColor: true, Modal: false, Selected: false, Active: true };
  const DEF = {
    Frame: GUIOBJ, CanvasGroup: { ...GUIOBJ, GroupTransparency: 0, GroupColor3: W, ClipsDescendants: true }, TextLabel: { ...GUIOBJ, ...TEXT, Text: 'Label' }, TextButton: { ...GUIOBJ, ...TEXT, ...BTN, Text: 'Button' }, ImageLabel: { ...GUIOBJ, ...IMG }, ImageButton: { ...GUIOBJ, ...IMG, ...BTN },
    TextBox: { ...GUIOBJ, ...TEXT, Text: 'TextBox', Active: true, PlaceholderText: '', PlaceholderColor3: new Color3(.7, .7, .7), ClearTextOnFocus: true, MultiLine: false, TextEditable: true, CursorPosition: -1 },
    ScrollingFrame: { ...GUIOBJ, Active: true, ClipsDescendants: true, CanvasPosition: new Vector2(), CanvasSize: U2(0, 0, 2, 0), AutomaticCanvasSize: E('AutomaticSize', 'None'), ScrollBarThickness: 12, ScrollBarImageColor3: new Color3(), ScrollBarImageTransparency: 0, ScrollingDirection: E('ScrollingDirection', 'XY'), ScrollingEnabled: true, ElasticBehavior: E('ElasticBehavior', 'WhenScrollable'), VerticalScrollBarInset: undefined },
    ViewportFrame: { ...GUIOBJ, Ambient: W, LightColor: W, LightDirection: new Vector3(-1, -1, -1), CurrentCamera: undefined, ImageColor3: W, ImageTransparency: 0 },
    ScreenGui: { DisplayOrder: 0, Enabled: true, IgnoreGuiInset: false, ResetOnSpawn: true, ZIndexBehavior: E('ZIndexBehavior', 'Global') },
    UICorner: { CornerRadius: new UDim(0, 8) }, UIStroke: { Color: new Color3(), Thickness: 1, Transparency: 0, Enabled: true, ApplyStrokeMode: E('ApplyStrokeMode', 'Contextual'), LineJoinMode: E('LineJoinMode', 'Round') },
    UIGradient: { Color: new CSeq([new CSK(0, W), new CSK(1, W)]), Transparency: new NSeq([new NSK(0, 0), new NSK(1, 0)]), Rotation: 0, Offset: new Vector2(), Enabled: true }, UIScale: { Scale: 1 },
    UIPadding: { PaddingTop: new UDim(), PaddingBottom: new UDim(), PaddingLeft: new UDim(), PaddingRight: new UDim() },
    UIListLayout: { FillDirection: E('FillDirection', 'Vertical'), HorizontalAlignment: E('HorizontalAlignment', 'Left'), VerticalAlignment: E('VerticalAlignment', 'Top'), Padding: new UDim(), SortOrder: E('SortOrder', 'Name'), Wraps: false, HorizontalFlex: E('UIFlexAlignment', 'None'), VerticalFlex: E('UIFlexAlignment', 'None'), ItemLineAlignment: E('ItemLineAlignment', 'Automatic') },
    UIGridLayout: { CellSize: U2(0, 100, 0, 100), CellPadding: U2(0, 5, 0, 5), FillDirection: E('FillDirection', 'Horizontal'), FillDirectionMaxCells: 0, HorizontalAlignment: E('HorizontalAlignment', 'Left'), VerticalAlignment: E('VerticalAlignment', 'Top'), SortOrder: E('SortOrder', 'Name'), StartCorner: E('StartCorner', 'TopLeft') },
    UIAspectRatioConstraint: { AspectRatio: 1, AspectType: E('AspectType', 'FitWithinMaxSize'), DominantAxis: E('DominantAxis', 'Width') }, UISizeConstraint: { MinSize: new Vector2(), MaxSize: new Vector2(Infinity, Infinity) }, UITextSizeConstraint: { MinTextSize: 1, MaxTextSize: 100 }, UIFlexItem: { FlexMode: E('UIFlexMode', 'None'), GrowRatio: 0, ShrinkRatio: 0 },
    Camera: { CFrame: new CFrame(new Vector3(0, 5, 10), new Vector3(0, 0, -1)), FieldOfView: 70, ViewportSize: new Vector2(), Focus: undefined, CameraType: undefined }, BlurEffect: { Size: 24, Enabled: true }, WorldModel: {}, Model: { PrimaryPart: undefined }, Folder: {}, Part: { Size: new Vector3(4, 1, 2), Position: new Vector3(), Color: W, Transparency: 0, Anchored: false, CFrame: undefined }, Humanoid: { Health: 100, MaxHealth: 100, WalkSpeed: 16, JumpPower: 50 },
    Player: { UserId: 1, DisplayName: '', AccountAge: 365, Character: undefined, Team: undefined, MembershipType: undefined }, Sound: { SoundId: '', Volume: .5, Looped: false, PlaybackSpeed: 1, TimePosition: 0, Playing: false, RollOffMaxDistance: 10000, SoundGroup: undefined, PlayOnRemove: false }, Lighting: { Brightness: 2, ClockTime: 14, GlobalShadows: true, FogEnd: 100000, FogStart: 0, Ambient: new Color3(), OutdoorAmbient: new Color3(.5, .5, .5), ExposureCompensation: 0, EnvironmentDiffuseScale: 1, EnvironmentSpecularScale: 1 }, BindableEvent: {}, StringValue: { Value: '' }, NumberValue: { Value: 0 }, BoolValue: { Value: false },
  };
  const GUI = new Set(['Frame', 'CanvasGroup', 'TextLabel', 'TextButton', 'ImageLabel', 'ImageButton', 'TextBox', 'ScrollingFrame', 'ViewportFrame']);
  const isA = (c, k) => c === k || k === 'Instance' || (k === 'GuiObject' && GUI.has(c)) || (k === 'GuiButton' && /Button$/.test(c)) || (k === 'GuiLabel' && /Label$/.test(c)) || (k === 'LayerCollector' && c === 'ScreenGui') || (k === 'GuiBase2d' && (GUI.has(c) || c === 'ScreenGui')) || (k === 'BasePart' && c === 'Part') || (k === 'PVInstance' && (c === 'Part' || c === 'Model')) || (k === 'UIComponent' && /^UI/.test(c));
  const EVENTS = new Set('Activated MouseButton1Click MouseButton1Down MouseButton1Up MouseButton2Click MouseEnter MouseLeave MouseMoved InputBegan InputEnded InputChanged Focused FocusLost ChildAdded ChildRemoved DescendantAdded DescendantRemoving AncestryChanged Changed Destroying PlayerAdded PlayerRemoving RenderStepped Heartbeat Stepped WindowFocusReleased WindowFocused CharacterAdded TouchTap TouchLongPress Idled Event JumpRequest Ended Loaded Played Paused Resumed Stopped DidLoop OnTeleport ErrorMessageChanged'.split(' '));
  const WRITE_TYPES = { number: 1, string: 1, boolean: 1 };
  let order = 0; const warned = new Set();

  class Inst {
    constructor(cls, name) { this.$type = 'Instance'; this.cls = cls; this.p = Object.create(DEF[cls] || {}); this.name = name || cls; this.kids = []; this.parent = undefined; this.sig = {}; this.attr = {}; this.abs = { x: 0, y: 0, w: 0, h: 0, s: 1 }; this.id = ++order; this.extra = null; }
    $str() { return this.name; }
    signal(k) { return this.sig[k] || (this.sig[k] = new Signal()); }
    $get(k) {
      const m = METHODS[k]; if (m) return m;
      if (this.extra && k in this.extra) return this.extra[k];
      switch (k) {
        case 'Name': return this.name; case 'ClassName': return this.cls; case 'Parent': return this.parent; case 'Archivable': return true;
        case 'AbsolutePosition': layout(); return new Vector2(this.abs.x, this.abs.y); case 'AbsoluteSize': layout(); return new Vector2(this.abs.w, this.abs.h);
        case 'AbsoluteRotation': return this.p.Rotation; case 'AbsoluteCanvasSize': layout(); return new Vector2(this.abs.cw || 0, this.abs.ch || 0); case 'AbsoluteWindowSize': layout(); return new Vector2(this.abs.w, this.abs.h);
        case 'TextBounds': { const t = wrapText(this, 1e5); return new Vector2(t.w, t.h); } case 'TextFits': return true; case 'ContentText': return this.p.Text;
        case 'CanvasPosition': layout(); return this.p.CanvasPosition;
      }
      if (this.cls === 'Sound') { if (k === 'IsPlaying') return this.p.Playing; if (k === 'IsPaused') return !this.p.Playing; if (k === 'IsLoaded') return !!audioOf(this).src && this.audio.readyState > 0; if (k === 'TimeLength') return audioOf(this).duration || 0; if (k === 'TimePosition') return audioOf(this).currentTime || 0; if (k === 'PlaybackLoudness') return this.p.Playing ? 120 + Math.random() * 120 : 0; }
      if (k in (DEF[this.cls] || {})) return this.p[k];
      if (k === 'AbsoluteContentSize') { layout(); const c = this.content || [0, 0]; return new Vector2(c[0], c[1]); }
      if (this.odd && k in this.odd) return this.odd[k];
      if (EVENTS.has(k)) return this.signal(k);
      const c = this.kids.find(x => x.name === k); if (c) return c;
      fail(`${str(k)} is not a valid member of ${this.cls} "${this.path()}"`);
    }
    $set(k, v) {
      if (k === 'Name') { this.name = str(v); return; }
      if (k === 'Archivable') return;
      if (k === 'Parent') { setParent(this, v); return; }
      const d = DEF[this.cls];
      if (!d || !(k in d)) {
        if (!R.lenient) fail(`${str(k)} is not a valid member of ${this.cls} "${this.path()}"`);
        const w = this.cls + '.' + str(k); if (!warned.has(w)) { warned.add(w); R.onLog('warn', `The preview does not know ${w}, so it was skipped`); }
        (this.odd || (this.odd = {}))[k] = v; return;
      }
      const want = typeOf(d[k]), got = typeOf(v);
      if (k === 'Text' || k === 'PlaceholderText') { if (got === 'number') v = str(v); else if (got !== 'string') fail(`invalid argument #3 (string expected, got ${got})`); }
      else if (want !== 'nil' && want !== 'Instance' && want !== got) {
        if (want === 'EnumItem' && got === 'string') v = EnumG.$get(k).$get(v);
        else fail(`invalid argument #3 (${want} expected, got ${got}) while setting ${k}`);
      }
      if (this.cls === 'Sound' && k === 'TimePosition') { try { audioOf(this).currentTime = v; } catch {} return; }
      const old = this.p[k];
      if (old === v || (old && v && old.$eq && v.$eq && old.$eq(v))) return;
      this.p[k] = v; dirty = true;
      if (k === 'Text' && this === R.focused) R.syncInput(v);
      if (this.cls === 'Sound') { if (k === 'Playing') v ? playSound(this) : METHODS.Pause(this); else audioOf(this); }
      this.changed(k);
    }
    changed(k) { const s = this.sig['$' + k]; if (s) s.fire(); if (this.sig.Changed) this.sig.Changed.fire(k); }
    path() { return this.parent && this.parent !== game ? this.parent.path() + '.' + this.name : this.name; }
  }
  const all = (o, out = []) => { for (const c of o.kids) { out.push(c); all(c, out); } return out; };
  const inside = (o, a) => { for (let p = o.parent; p; p = p.parent) if (p === a) return true; return false; };
  function setParent(o, v) {
    if (o.dead) { if (v !== undefined) fail(`The Parent property of ${o.name} is locked, current parent: NULL, new parent ${v.name}`); return; }
    if (v === o.parent) return;
    if (v !== undefined && typeOf(v) !== 'Instance') fail(`invalid argument #3 (Instance expected, got ${typeOf(v)})`);
    const old = o.parent;
    if (old) { old.kids.splice(old.kids.indexOf(o), 1); if (old.sig.ChildRemoved) old.sig.ChildRemoved.fire(o); }
    o.parent = v; if (v) { v.kids.push(o); if (v.sig.ChildAdded) v.sig.ChildAdded.fire(o); for (let q = v; q; q = q.parent) if (q.sig.DescendantAdded) for (const c of [o, ...all(o)]) q.sig.DescendantAdded.fire(c); }
    dirty = true; o.changed('Parent'); if (o.sig.AncestryChanged) o.sig.AncestryChanged.fire(o, v);
  }
  function destroy(o) {
    if (o.dead) return; if (o.sig.Destroying) o.sig.Destroying.fire();
    setParent(o, undefined); o.dead = true; for (const c of o.kids.slice()) destroy(c);
    if (o.audio) { o.audio.pause(); sounds.delete(o.audio); } for (const k in o.sig) o.sig[k].l = []; if (R.focused === o) R.blur(false);
  }
  const clone = o => { const c = new Inst(o.cls, o.name); Object.assign(c.p, o.p); c.attr = { ...o.attr }; for (const k of o.kids) setParent(clone(k), c); return c; };
  const METHODS = {
    Play: o => playSound(o, true), Resume: o => playSound(o, false), Pause: o => { audioOf(o).pause(); o.p.Playing = false; o.signal('Paused').fire(o.p.SoundId); return []; }, Stop: o => { const a = audioOf(o); a.pause(); try { a.currentTime = 0; } catch {} o.p.Playing = false; o.signal('Stopped').fire(o.p.SoundId); return []; },
    GetNetworkPing: () => [.05], CaptureController: () => [], ClickButton2: () => [], Teleport: () => { fail('Teleport does not work in the preview'); }, TeleportToPlaceInstance: () => { fail('Teleport does not work in the preview'); }, GetState: o => [E('HumanoidStateType', 'Running')], LoadAnimation: o => [o],
    Destroy: o => { destroy(o); return []; }, Remove: o => { setParent(o, undefined); return []; }, ClearAllChildren: o => { o.kids.slice().forEach(destroy); return []; }, Clone: o => [clone(o)],
    IsA: (o, c) => [isA(o.cls, c)], GetChildren: o => [mk(o.kids.slice())], GetDescendants: o => [mk(all(o))], FindFirstChild: (o, n, deep) => [(truthy(deep) ? all(o) : o.kids).find(c => c.name === n)],
    FindFirstChildOfClass: (o, c) => [o.kids.find(k => k.cls === c)], FindFirstChildWhichIsA: (o, c) => [o.kids.find(k => isA(k.cls, c))], FindFirstAncestor: (o, n) => { let p = o.parent; while (p && p.name !== n) p = p.parent; return [p]; }, FindFirstAncestorOfClass: (o, n) => { let p = o.parent; while (p && p.cls !== n) p = p.parent; return [p]; },
    WaitForChild: function* (o, n, t) { const end = now + (t || 20); for (;;) { const c = o.kids.find(k => k.name === n); if (c) return [c]; if (now > end) return [undefined]; yield { wait: .03 }; } },
    IsDescendantOf: (o, a) => [inside(o, a)], IsAncestorOf: (o, a) => [inside(a, o)], GetFullName: o => [o.path()], GetPropertyChangedSignal: (o, k) => [o.signal('$' + k)],
    SetAttribute: (o, k, v) => { if (v === undefined) delete o.attr[k]; else o.attr[k] = v; return []; }, GetAttribute: (o, k) => [o.attr[k]], GetAttributes: o => [mk([], Object.entries(o.attr))],
    TweenPosition: (o, p) => { o.$set('Position', p); return [true]; }, TweenSize: (o, p) => { o.$set('Size', p); return [true]; },
    CaptureFocus: o => { R.focus(o); return []; }, ReleaseFocus: (o, e) => { if (R.focused === o) R.blur(truthy(e)); return []; }, IsFocused: o => [R.focused === o],
    GetBoundingBox: () => [new CFrame(new Vector3(0, 0, 0), new Vector3(0, 0, -1)), new Vector3(4, 5.2, 2)], GetService: (o, n) => [service(n)], FindService: (o, n) => [service(n)], Fire: (o, ...a) => { o.signal('Event').fire(...a); return []; }, GetMouse: () => [mouse],
  };
  const mouse = { $type: 'Instance', $get: k => k === 'X' ? ptr.x : k === 'Y' ? ptr.y : fail(`${k} is not supported on Mouse in the preview`) };
  let deny, coreGui, game, services, workspace, cam, lighting, playerGui, local, RS, UIS;
  const audioOf = o => {
    if (!o.audio) { const a = o.audio = new Audio(); a.onended = () => { o.p.Playing = false; if (!o.p.Looped) o.signal('Ended').fire(o.p.SoundId); }; a.onloadedmetadata = () => o.signal('Loaded').fire(o.p.SoundId); sounds.add(a); }
    if (o.audio.from !== o.p.SoundId) { o.audio.from = o.p.SoundId; const d = o.p.SoundId.startsWith('file://') && R.files.get(o.p.SoundId.slice(7)); if (d) o.audio.src = URL.createObjectURL(new Blob([Uint8Array.from(d, c => c.charCodeAt(0))], { type: 'audio/mpeg' })); else o.audio.removeAttribute('src'); }
    o.audio.volume = Math.min(1, Math.max(0, o.p.Volume)); o.audio.loop = o.p.Looped; return o.audio;
  };
  const sounds = new Set(), playSound = (o, from) => { const a = audioOf(o); if (from) { try { a.currentTime = 0; } catch {} } o.p.Playing = true; if (a.src) a.play().catch(() => {}); o.signal(from ? 'Played' : 'Resumed').fire(o.p.SoundId); return []; };
  const service = n => services[n] || (services[n] = (() => { const s = new Inst('Folder', n); s.cls = n; if (DEF[n]) s.p = Object.create(DEF[n]); s.parent = game; return s; })());

  // ---- text ----
  const mc = (typeof OffscreenCanvas !== 'undefined' ? new OffscreenCanvas(8, 8) : document.createElement('canvas')).getContext('2d');
  const FONT_K = .82;
  const FONTS = { Gotham: 'Montserrat', Montserrat: 'Montserrat', SourceSans: 'Source Sans 3', BuilderSans: 'Source Sans 3', Arial: 'Arimo', Arimo: 'Arimo', Legacy: 'Arimo', Roboto: 'Roboto', RobotoCondensed: 'Roboto Condensed', RobotoMono: 'Roboto Mono', Code: 'Roboto Mono', Ubuntu: 'Ubuntu', Oswald: 'Oswald', Nunito: 'Nunito', Bangers: 'Bangers', FredokaOne: 'Fredoka', LuckiestGuy: 'Luckiest Guy', PermanentMarker: 'Permanent Marker', Michroma: 'Michroma', Arcade: 'Press Start 2P', SciFi: 'Orbitron', Cartoon: 'Comic Neue', Creepster: 'Creepster', SpecialElite: 'Special Elite', IndieFlower: 'Indie Flower', Kalam: 'Kalam', Jura: 'Jura', TitilliumWeb: 'Titillium Web', Merriweather: 'Merriweather', JosefinSans: 'Josefin Sans', AmaticSC: 'Amatic SC', PatrickHand: 'Patrick Hand', Sarpanch: 'Sarpanch', DenkOne: 'Denk One', Fondamento: 'Fondamento', GrenzeGotisch: 'Grenze Gotisch', Garamond: 'EB Garamond', Bodoni: 'Libre Bodoni', Fantasy: 'Grenze Gotisch', Antique: 'EB Garamond', Highway: 'Overpass' };
  R.FONTS = FONTS;
  const WEIGHT = { Thin: 100, ExtraLight: 200, Light: 300, Regular: 400, Medium: 500, SemiBold: 600, Semibold: 600, Bold: 700, ExtraBold: 800, Heavy: 900, Black: 900 };
  const fontOf = (o, px) => { const f = o.FontFace; let n = f ? String(f.Family).split('/').pop().replace('.json', '') : (o.Font || {}).Name || ''; let w = 400, fam = Object.keys(FONTS).filter(k => n.toLowerCase().startsWith(k.toLowerCase())).sort((a, b) => b.length - a.length)[0]; if (f) w = WEIGHT[(f.Weight || {}).Name] || 400; else for (const k in WEIGHT) if (n.endsWith(k)) w = WEIGHT[k]; if (n === 'Gotham') w = 500; return `${w} ${(px * FONT_K).toFixed(2)}px "${FONTS[fam] || 'Montserrat'}",Montserrat,sans-serif`; };
  const wcache = new Map();
  const tw = (s, font) => { const k = font + '|' + s; let w = wcache.get(k); if (w === undefined) { if (wcache.size > 6000) wcache.clear(); mc.font = font; w = mc.measureText(s).width; wcache.set(k, w); } return w; };
  R.resetFonts = () => { wcache.clear(); dirty = true; };
  function breakLines(text, font, max) {
    const out = [];
    for (const para of text.split('\n')) {
      if (tw(para, font) <= max) { out.push(para); continue; }
      let line = '';
      for (const word of para.split(/(?<= )/)) {
        if (line && tw((line + word).trimEnd(), font) > max) { out.push(line.trimEnd()); line = ''; }
        line += word;
        while (tw(line.trimEnd(), font) > max && line.length > 1) { let n = line.length - 1; while (n > 1 && tw(line.slice(0, n), font) > max) n--; out.push(line.slice(0, n)); line = line.slice(n); }
      }
      out.push(line.trimEnd());
    }
    return out;
  }
  function wrapText(o, max, px = o.p.TextSize) { const font = fontOf(o.p, px), l = o.p.TextWrapped ? breakLines(o.p.Text, font, max) : o.p.Text.split('\n'); return { l, w: Math.max(0, ...l.map(x => tw(x, font))), h: l.length * px, font }; }

  // ---- layout ----
  let laying = false;
  function layout() {
    if (!dirty || laying) return; laying = true; dirty = false; R.paint = true;
    const moved = [];
    const au = (v, ax) => v && (v.Name === ax || v.Name === 'XY');
    // Places the children of o and returns how much room they use.
    const kidsOf = (o, cx, cy, cw, ch, s) => {
      const ks = o.kids.filter(k => GUI.has(k.cls)), L = o.kids.find(k => k.cls === 'UIListLayout' || k.cls === 'UIGridLayout');
      let ex = 0, ey = 0;
      if (!L) { for (const k of ks) { place(k, cx, cy, cw, ch, s); if (k.p.Visible) { ex = Math.max(ex, k.abs.x + k.abs.w - cx); ey = Math.max(ey, k.abs.y + k.abs.h - cy); } } return [ex, ey]; }
      const q = L.p, vis = ks.filter(k => k.p.Visible); for (const k of ks) if (!k.p.Visible) place(k, cx, cy, cw, ch, s);
      if (q.SortOrder.Name === 'LayoutOrder') vis.sort((a, b) => a.p.LayoutOrder - b.p.LayoutOrder || a.id - b.id); else vis.sort((a, b) => a.name < b.name ? -1 : a.name > b.name ? 1 : a.id - b.id);
      const ha = { Left: 0, Center: .5, Right: 1 }[q.HorizontalAlignment.Name], va = { Top: 0, Center: .5, Bottom: 1 }[q.VerticalAlignment.Name], hor = q.FillDirection.Name === 'Horizontal';
      if (L.cls === 'UIGridLayout') {
        const w = q.CellSize.X.Scale * cw + q.CellSize.X.Offset * s, h = q.CellSize.Y.Scale * ch + q.CellSize.Y.Offset * s, gx = q.CellPadding.X.Scale * cw + q.CellPadding.X.Offset * s, gy = q.CellPadding.Y.Scale * ch + q.CellPadding.Y.Offset * s;
        let n = Math.max(1, Math.floor(((hor ? cw : ch) + (hor ? gx : gy) + .01) / ((hor ? w + gx : h + gy) || 1))); if (q.FillDirectionMaxCells > 0) n = Math.min(n, q.FillDirectionMaxCells);
        const lines = Math.ceil(vis.length / n), cols = hor ? Math.min(n, vis.length) : lines, rows = hor ? lines : Math.min(n, vis.length); ex = cols * (w + gx) - (cols ? gx : 0); ey = rows * (h + gy) - (rows ? gy : 0);
        vis.forEach((k, i) => { const a = i % n, b = Math.floor(i / n), c = hor ? a : b, r = hor ? b : a; place(k, cx, cy, cw, ch, s, { x: cx + (cw - ex) * ha + c * (w + gx), y: cy + (ch - ey) * va + r * (h + gy), w, h }); });
      } else {
        const gap = q.Padding.Scale * (hor ? cw : ch) + q.Padding.Offset * s, lines = [[]]; let used = 0;
        for (const k of vis) { place(k, cx, cy, cw, ch, s); const m = hor ? k.abs.w : k.abs.h; if (q.Wraps && lines[lines.length - 1].length && used + m > (hor ? cw : ch) + .5) { lines.push([]); used = 0; } lines[lines.length - 1].push(k); used += m + gap; }
        const M = k => hor ? k.abs.w : k.abs.h, C = k => hor ? k.abs.h : k.abs.w, main = l => l.reduce((t, k) => t + M(k), 0) + gap * Math.max(0, l.length - 1), cross = l => Math.max(0, ...l.map(C));
        const tm = Math.max(0, ...lines.map(main)), tc = lines.reduce((t, l) => t + cross(l), 0) + gap * (lines.length - 1); ex = hor ? tm : tc; ey = hor ? tc : tm; let c0 = ((hor ? ch : cw) - tc) * (hor ? va : ha); const one = lines.length === 1;
        for (const l of lines) { const lc = cross(l), flex = (hor ? q.HorizontalFlex : q.VerticalFlex).Name, room = (hor ? cw : ch) - main(l); let m = room * (hor ? ha : va), g = gap, grow = 0; if (flex === 'Fill' && room > 0) { grow = room / l.length; m = 0; } else if (flex === 'SpaceBetween' && l.length > 1 && room > 0) { g += room / (l.length - 1); m = 0; }
          for (const k of l) { const c = one ? ((hor ? ch : cw) - C(k)) * (hor ? va : ha) : c0 + (lc - C(k)) * (hor ? va : ha), ov = hor ? { x: cx + m, y: cy + c } : { x: cx + c, y: cy + m }; if (grow) { if (hor) ov.w = k.abs.w + grow; else ov.h = k.abs.h + grow; } place(k, cx, cy, cw, ch, s, ov); m += M(k) + g; } c0 += lc + gap; }
      }
      const old = L.content; L.content = [ex, ey]; if (L.sig.$AbsoluteContentSize && (!old || old[0] !== ex || old[1] !== ey)) moved.push([L, 'AbsoluteContentSize']);
      return [ex, ey];
    };
    const place = (o, px, py, pw, ph, s, ov) => {
      const p = o.p; let own = 1, pad = null, asp = null, lim = null;
      for (const k of o.kids) { if (k.cls === 'UIScale') own = k.p.Scale; else if (k.cls === 'UIPadding') pad = k.p; else if (k.cls === 'UIAspectRatioConstraint') asp = k.p; else if (k.cls === 'UISizeConstraint') lim = k.p; }
      const S1 = s * own, sz = p.Size, po = p.Position, an = p.AnchorPoint, a = o.abs, ax = au(p.AutomaticSize, 'X'), ay = au(p.AutomaticSize, 'Y');
      let w = Math.max(0, (sz.X.Scale * pw + sz.X.Offset * s) * own), h = Math.max(0, (sz.Y.Scale * ph + sz.Y.Offset * s) * own);
      if (ov && ov.w !== undefined) w = ov.w; if (ov && ov.h !== undefined) h = ov.h;
      const v = (u, t) => u.Scale * t + u.Offset * S1, PD = () => pad ? [v(pad.PaddingLeft, w), v(pad.PaddingTop, h), v(pad.PaddingRight, w), v(pad.PaddingBottom, h)] : [0, 0, 0, 0];
      const limit = () => { if (lim) { w = Math.min(Math.max(w, lim.MinSize.X * S1), Math.max(lim.MaxSize.X, lim.MinSize.X) * S1); h = Math.min(Math.max(h, lim.MinSize.Y * S1), Math.max(lim.MaxSize.Y, lim.MinSize.Y) * S1); } if (asp && asp.AspectRatio > 0) { const r = asp.AspectRatio; if (asp.AspectType.Name === 'FitWithinMaxSize') { if (w / r <= h) h = w / r; else w = h * r; } else if (asp.DominantAxis.Name === 'Width') h = w / r; else w = h * r; } };
      limit();
      if ((ax || ay) && p.Text !== undefined) { const q = PD(), px2 = p.TextSize * S1, f = fontOf(p, px2), t = p.Text || p.PlaceholderText || '', l = p.TextWrapped ? breakLines(t, f, ax ? 1e5 : w - q[0] - q[2]) : t.split('\n'); if (ax) w = Math.max(w, Math.ceil(Math.max(0, ...l.map(x => tw(x, f)))) + q[0] + q[2]); if (ay) h = Math.max(h, l.length * px2 + q[1] + q[3]); limit(); }
      const at = () => ov ? [ov.x, ov.y] : [px + po.X.Scale * pw + po.X.Offset * s - an.X * w, py + po.Y.Scale * ph + po.Y.Offset * s - an.Y * h];
      let [x, y] = at(), q = PD();
      if ((ax || ay) && o.kids.some(k => GUI.has(k.cls))) { const e = kidsOf(o, x + q[0], y + q[1], w - q[0] - q[2], h - q[1] - q[3], S1); if (ax) w = Math.max(w, e[0] + q[0] + q[2]); if (ay) h = Math.max(h, e[1] + q[1] + q[3]); limit(); [x, y] = at(); q = PD(); }
      if ((a.w !== w || a.h !== h) && o.sig.$AbsoluteSize) moved.push([o, 'AbsoluteSize']);
      if ((a.x !== x || a.y !== y) && o.sig.$AbsolutePosition) moved.push([o, 'AbsolutePosition']);
      a.x = x; a.y = y; a.w = w; a.h = h; a.s = S1; a.pad = pad ? q : null; a.ps = s; a.free = !ov;
      let cw = w - q[0] - q[2], ch = h - q[1] - q[3], e = null;
      if (o.cls === 'ScrollingFrame') {
        const cs = p.CanvasSize, d = p.ScrollingDirection.Name, acx = au(p.AutomaticCanvasSize, 'X'), acy = au(p.AutomaticCanvasSize, 'Y');
        a.cw = Math.max(w, cs.X.Scale * w + cs.X.Offset * S1); a.ch = Math.max(h, cs.Y.Scale * h + cs.Y.Offset * S1);
        if (acx || acy) { e = kidsOf(o, x + q[0], y + q[1], cw, ch, S1); if (acx) a.cw = Math.max(a.cw, e[0] + q[0] + q[2]); if (acy) a.ch = Math.max(a.ch, e[1] + q[1] + q[3]); } else { cw = a.cw - q[0] - q[2]; ch = a.ch - q[1] - q[3]; }
        const mx = d === 'Y' ? 0 : a.cw - w, my = d === 'X' ? 0 : a.ch - h, cp = p.CanvasPosition, nx = Math.min(Math.max(cp.X, 0), mx), ny = Math.min(Math.max(cp.Y, 0), my);
        if (nx !== cp.X || ny !== cp.Y) { p.CanvasPosition = new Vector2(nx, ny); moved.push([o, 'CanvasPosition']); }
        a.mx = mx; a.my = my; if (e && !nx && !ny) return; x -= nx; y -= ny;
      }
      kidsOf(o, x + q[0], y + q[1], cw, ch, S1);
    };
    for (const g of R.roots()) { g.abs = { x: 0, y: 0, w: R.vw, h: R.vh, s: 1 }; kidsOf(g, 0, 0, R.vw, R.vh, 1); }
    laying = false;
    for (const [o, k] of moved) o.changed(k);
  }

  // ---- render list ----
  // Each group (ScreenGui or CanvasGroup) is one flat list sorted by ZIndex, the way Global ZIndexBehavior works.
  const inter = (a, b) => { if (!a) return b; const x = Math.max(a[0], b[0]), y = Math.max(a[1], b[1]); return [x, y, Math.max(0, Math.min(a[0] + a[2], b[0] + b[2]) - x), Math.max(0, Math.min(a[1] + a[3], b[1] + b[3]) - y)]; };
  function collect(root, clip, sib = root.cls === 'ScreenGui' && root.p.ZIndexBehavior.Name === 'Sibling') {
    const out = [];
    const go = (o, clip) => {
      for (const k of sib ? o.kids.filter(x => GUI.has(x.cls)).sort((a, b) => a.p.ZIndex - b.p.ZIndex) : o.kids) {
        if (!GUI.has(k.cls) || !k.p.Visible) continue;
        const a = k.abs, box = [a.x, a.y, a.w, a.h]; const it = { o: k, clip, z: k.p.ZIndex, n: out.length }; out.push(it);
        if (k.cls === 'CanvasGroup') { it.sub = collect(k, inter(clip, box), sib); continue; }
        go(k, k.p.ClipsDescendants ? inter(clip, box) : clip);
      }
    };
    go(root, clip); return sib ? out : out.sort((a, b) => a.z - b.z || a.n - b.n);
  }
  let lists = [];
  const kid = (o, c) => { for (let i = o.kids.length - 1; i >= 0; i--) if (o.kids[i].cls === c) return o.kids[i]; };
  const css = (c, a = 1) => `rgba(${Math.round(c.R * 255)},${Math.round(c.G * 255)},${Math.round(c.B * 255)},${a})`;
  const seqAt = (k, t, mix) => { if (t <= k[0].Time) return k[0].Value; for (let i = 1; i < k.length; i++) if (t <= k[i].Time) { const a = k[i - 1], b = k[i]; return mix(a.Value, b.Value, (t - a.Time) / ((b.Time - a.Time) || 1)); } return k[k.length - 1].Value; };
  const mixN = (a, b, t) => a + (b - a) * t, mixC = (a, b, t) => new Color3(mixN(a.R, b.R, t), mixN(a.G, b.G, t), mixN(a.B, b.B, t));
  function fillFor(c, o, color, alpha, x, y, w, h) {
    const g = kid(o, 'UIGradient');
    if (!g || !g.p.Enabled) return css(color, alpha);
    const r = g.p.Rotation * Math.PI / 180, L = (Math.abs(w * Math.cos(r)) + Math.abs(h * Math.sin(r))) / 2, mx = x + w / 2 + g.p.Offset.X * w, my = y + h / 2 + g.p.Offset.Y * h, dx = Math.cos(r) * L, dy = Math.sin(r) * L;
    const f = c.createLinearGradient(mx - dx, my - dy, mx + dx, my + dy), ck = g.p.Color.k, tk = g.p.Transparency.k;
    for (const t of [...new Set([...ck, ...tk].map(k => k.Time))].sort((a, b) => a - b)) { const k = seqAt(ck, t, mixC), tr = seqAt(tk, t, mixN); f.addColorStop(Math.min(Math.max(t, 0), 1), css(new Color3(color.R * k.R, color.G * k.G, color.B * k.B), alpha * (1 - tr))); }
    return f;
  }
  const rr = (c, x, y, w, h, r) => { c.beginPath(); r = Math.max(0, Math.min(r, w / 2, h / 2)); r > .2 ? c.roundRect(x, y, w, h, r) : c.rect(x, y, w, h); };
  const radius = o => { const u = kid(o, 'UICorner'); return u ? Math.min(u.p.CornerRadius.Scale * Math.min(o.abs.w, o.abs.h) + u.p.CornerRadius.Offset * o.abs.s, Math.min(o.abs.w, o.abs.h) / 2) : 0; };

  function drawIcon(c, id, x, y, w, h, style, alpha) {
    const list = Icons.shapes(id, () => { R.paint = true; }); if (!list) return; const s = Math.min(w, h) / 24;
    c.save(); c.translate(x + (w - 24 * s) / 2, y + (h - 24 * s) / 2); c.scale(s, s); c.lineCap = c.lineJoin = 'round'; c.fillStyle = c.strokeStyle = style; const ga = c.globalAlpha * alpha;
    for (const q of list) { c.globalAlpha = ga * q.op; if (q.k === 2) { c.lineWidth = q.w; c.stroke(q.path || (q.path = new Path2D(q.d))); } else c.fill(q.path || (q.path = new Path2D(q.d)), q.k ? 'evenodd' : 'nonzero'); }
    c.restore();
  }
  const pics = new Map();
  const fileImage = path => {
    if (pics.has(path)) return pics.get(path); const d = R.files.get(path); if (!d) return null; const im = new Image(); im.onload = () => { R.paint = true; };
    im.src = 'data:image/' + (d[1] === 'P' ? 'png' : 'jpeg') + ';base64,' + btoa(d.replace(/[^\x00-\xff]/g, '?')); pics.set(path, im); return im;
  };
  function drawImage(c, o, r) {
    const { x, y, w, h } = o.abs, p = o.p, src = p.Image, al = 1 - p.ImageTransparency;
    if (!src || al <= 0 || w < 1 || h < 1) return;
    const iid = (/rbxassetid:\/\/(\d+)/.exec(src) || /[?&]id=(\d+)/.exec(src) || [])[1]; if (iid && Icons.has(iid)) {
      const g = kid(o, 'UIGradient'); let st = css(p.ImageColor3);
      if (g) { const k = Math.min(w, h) / 24, t = Object.create(o); t.kids = o.kids; st = fillFor(c, t, p.ImageColor3, 1, 0, 0, 24, 24); }
      return drawIcon(c, iid, x, y, w, h, st, al);
    }
    if (src.includes('6014261993')) { const m = 24 * o.abs.s; c.save(); c.globalAlpha *= al; c.shadowColor = css(p.ImageColor3, .9); c.shadowBlur = m * R.dpr; c.shadowOffsetX = 20000; c.fillStyle = '#000'; rr(c, x + m - 20000 / R.dpr, y + m, w - 2 * m, h - 2 * m, 14); c.fill(); c.restore(); return; }
    if (src.startsWith('file://')) {
      const im = fileImage(src.slice(7)); if (!im || !im.width) return; const fit = p.ScaleType.Name, iw = im.width, ih = im.height, k = fit === 'Crop' ? Math.max(w / iw, h / ih) : Math.min(w / iw, h / ih), stretch = fit !== 'Crop' && fit !== 'Fit', dw = stretch ? w : iw * k, dh = stretch ? h : ih * k, tint = css(p.ImageColor3);
      let pic = im; if (tint !== 'rgba(255,255,255,1)') { const key = tint; pic = (im.tints || (im.tints = {}))[key]; if (!pic) { const t = document.createElement('canvas'); t.width = iw; t.height = ih; const q = t.getContext('2d'); q.drawImage(im, 0, 0); q.globalCompositeOperation = 'multiply'; q.fillStyle = tint; q.fillRect(0, 0, iw, ih); q.globalCompositeOperation = 'destination-in'; q.drawImage(im, 0, 0); if (Object.keys(im.tints).length > 40) im.tints = {}; pic = im.tints[key] = t; } }
      c.save(); c.globalAlpha *= al; rr(c, x, y, w, h, r); c.clip(); c.drawImage(pic, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh); c.restore(); return;
    }
    c.save(); c.globalAlpha *= al; rr(c, x, y, w, h, r); c.clip();
    if (/AvatarHeadShot|AvatarBust|Avatar/.test(src)) { c.fillStyle = '#33343a'; c.fillRect(x, y, w, h); c.fillStyle = '#c9ccd4'; const s = Math.min(w, h); rr(c, x + w / 2 - s * .17, y + h * .22, s * .34, s * .34, s * .09); c.fill(); rr(c, x + w / 2 - s * .32, y + h * .64, s * .64, s * .5, s * .12); c.fill(); }
    else if (/GameThumbnail|GameIcon/.test(src)) { const g = c.createLinearGradient(0, y, 0, y + h); g.addColorStop(0, '#6f7c90'); g.addColorStop(1, '#3b424f'); c.fillStyle = g; c.fillRect(x, y, w, h); c.fillStyle = '#2b3039'; c.beginPath(); c.moveTo(x, y + h); c.lineTo(x + w * .3, y + h * .45); c.lineTo(x + w * .5, y + h * .75); c.lineTo(x + w * .7, y + h * .55); c.lineTo(x + w, y + h); c.fill(); c.fillStyle = '#d9dde6'; c.beginPath(); c.arc(x + w * .76, y + h * .28, Math.min(w, h) * .09, 0, 7); c.fill(); }
    else if (src.includes('113827603342433')) { c.fillStyle = '#17171a'; c.fillRect(x, y, w, h); c.strokeStyle = '#dfe2ea'; c.lineWidth = w * .12; c.lineCap = 'round'; c.beginPath(); c.moveTo(x + w * .3, y + h * .28); c.lineTo(x + w * .7, y + h * .72); c.moveTo(x + w * .7, y + h * .28); c.lineTo(x + w * .3, y + h * .72); c.stroke(); }
    else { c.fillStyle = 'rgba(120,124,136,.35)'; c.fillRect(x, y, w, h); if (w > 24 && h > 24) drawIcon(c, Icons.id('image'), x + w / 2 - 10, y + h / 2 - 10, 20, 20, '#aab', 1); }
    c.restore();
  }
  function drawText(c, o) {
    const p = o.p, a = o.abs; let t = p.RichText ? p.Text.replace(/<br\s*\/?>/g, '\n').replace(/<[^>]+>/g, '') : p.Text, col = p.TextColor3, al = 1 - p.TextTransparency;
    if (o.cls === 'TextBox') { if (o === R.focused) return; if (!t) { t = p.PlaceholderText; col = p.PlaceholderColor3; } }
    if (!t || al <= 0 || a.w < 1) return;
    const [pl, pt, prr, pb] = a.pad || [0, 0, 0, 0], x = a.x + pl, y = a.y + pt, w = a.w - pl - prr, h = a.h - pt - pb;
    let px = p.TextSize * a.s; if (p.TextScaled) { px = h; while (px > 4 && wrapText({ p: { ...flat(p), Text: t } }, w, px).w > w) px -= 1; }
    const font = fontOf(p, px); let l = p.TextWrapped ? breakLines(t, font, w) : t.split('\n'); const lh = px * (p.LineHeight || 1);
    if (p.TextTruncate.Name !== 'None') {
      const max = Math.max(1, Math.floor((h + 1) / lh)); let cut = l.length > max; if (cut && p.TextWrapped) l = l.slice(0, max);
      l = l.map((s, i) => { const last = cut && i === l.length - 1; if (tw(s, font) <= w + .5 && !last) return s; while (s && tw(s + '…', font) > w) s = s.slice(0, -1); return s.trimEnd() + '…'; });
    }
    c.font = font; c.textBaseline = 'middle'; const xa = p.TextXAlignment.Name, ya = p.TextYAlignment.Name;
    c.textAlign = xa === 'Left' ? 'left' : xa === 'Right' ? 'right' : 'center'; c.fillStyle = fillFor(c, o, col, al, a.x, a.y, a.w, a.h);
    const tx = xa === 'Left' ? x : xa === 'Right' ? x + w : x + w / 2, H = l.length * lh; let ty = (ya === 'Top' ? y : ya === 'Bottom' ? y + h - H : y + (h - H) / 2) + lh / 2;
    const st = kid(o, 'UIStroke'); const ctxStroke = st && st.p.Enabled && st.p.ApplyStrokeMode.Name === 'Contextual';
    for (const s of l) { if (ctxStroke) { c.strokeStyle = css(st.p.Color, 1 - st.p.Transparency); c.lineWidth = st.p.Thickness * 2 * a.s; c.lineJoin = 'round'; c.strokeText(s, tx, ty); } c.fillText(s, tx, ty); ty += lh; }
  }
  const flat = p => { const o = {}; for (const k in p) o[k] = p[k]; return o; };
  const layers = [];
  function drawList(c, list, depth) {
    for (const { o, clip, sub } of list) {
      const a = o.abs, p = o.p; if (clip && (clip[2] <= 0 || clip[3] <= 0)) continue;
      if (clip && (a.x - 60 > clip[0] + clip[2] || a.x + a.w + 60 < clip[0] || a.y - 60 > clip[1] + clip[3] || a.y + a.h + 60 < clip[1])) continue;
      if (sub && p.GroupTransparency >= 1) continue;
      c.save(); if (clip) { c.beginPath(); c.rect(...clip); c.clip(); }
      let T = c, layer = null;
      if (sub && p.GroupTransparency > 0) {
        layer = layers[depth] || (layers[depth] = document.createElement('canvas')); if (layer.width !== c.canvas.width || layer.height !== c.canvas.height) { layer.width = c.canvas.width; layer.height = c.canvas.height; }
        T = layer.getContext('2d'); T.setTransform(1, 0, 0, 1, 0, 0); T.clearRect(0, 0, layer.width, layer.height); T.setTransform(R.dpr, 0, 0, R.dpr, 0, 0);
      }
      if (p.Rotation) { T.translate(a.x + a.w / 2, a.y + a.h / 2); T.rotate(p.Rotation * Math.PI / 180); T.translate(-a.x - a.w / 2, -a.y - a.h / 2); }
      const r = radius(o), bt = 1 - p.BackgroundTransparency;
      if (bt > 0 && a.w > 0 && a.h > 0) {
        let col = p.BackgroundColor3; if (p.AutoButtonColor && ptr.hover === o) col = new Color3(col.R * .7, col.G * .7, col.B * .7);
        T.fillStyle = fillFor(T, o, col, bt, a.x, a.y, a.w, a.h); rr(T, a.x, a.y, a.w, a.h, r); T.fill();
        if (p.BorderSizePixel > 0 && !r) { T.strokeStyle = css(p.BorderColor3, bt); T.lineWidth = p.BorderSizePixel; T.stroke(); }
      }
      if (p.Image !== undefined) drawImage(T, o, r); if (p.Text !== undefined) drawText(T, o); if (o.cls === 'ViewportFrame') drawModel(T, o, r);
      if (sub) { T.save(); rr(T, a.x, a.y, a.w, a.h, r); T.clip(); drawList(T, sub, depth + 1); T.restore(); }
      const st = kid(o, 'UIStroke');
      if (st && st.p.Enabled && st.p.Transparency < 1 && (st.p.ApplyStrokeMode.Name === 'Border' || p.Text === undefined)) { const t = st.p.Thickness * a.s, x = a.x - t / 2, y = a.y - t / 2; T.strokeStyle = fillFor(T, st, st.p.Color, 1 - st.p.Transparency, x, y, a.w + t, a.h + t); T.lineWidth = t; rr(T, x, y, a.w + t, a.h + t, r ? r + t / 2 : 0); T.stroke(); }
      if (o.cls === 'ScrollingFrame' && p.ScrollBarThickness > 0 && p.ScrollBarImageTransparency < 1) {
        const b = p.ScrollBarThickness; T.fillStyle = css(p.ScrollBarImageColor3, 1 - p.ScrollBarImageTransparency);
        if (a.my > .5) { const L = Math.max(16, a.h * a.h / a.ch); rr(T, a.x + a.w - b, a.y + (a.h - L) * p.CanvasPosition.Y / a.my, b, L, b / 2); T.fill(); }
        if (a.mx > .5) { const L = Math.max(16, a.w * a.w / a.cw); rr(T, a.x + (a.w - L) * p.CanvasPosition.X / a.mx, a.y + a.h - b, L, b, b / 2); T.fill(); }
      }
      if (layer) { c.setTransform(1, 0, 0, 1, 0, 0); c.globalAlpha = 1 - p.GroupTransparency; c.drawImage(layer, 0, 0); }
      c.restore();
    }
  }
  const BODY = [[0, 0, 0, 2, 2, 1, '#8d93a1'], [-1.5, 0, 0, 1, 2, 1, '#e3c9a4'], [1.5, 0, 0, 1, 2, 1, '#e3c9a4'], [-.5, -2, 0, 1, 2, 1, '#3d4048'], [.5, -2, 0, 1, 2, 1, '#3d4048'], [0, 1.65, 0, 1.2, 1.2, 1.2, '#e3c9a4'], [-.22, 1.75, -.61, .14, .3, .03, '#17171a'], [.22, 1.75, -.61, .14, .3, .03, '#17171a'], [0, 1.4, -.61, .5, .08, .03, '#17171a']];
  function drawModel(c, o, r) {
    const cm = o.p.CurrentCamera; if (!cm || !o.kids.some(k => k.cls === 'WorldModel' && k.kids.length)) return;
    const a = o.abs, pos = cm.p.CFrame.Position, d = pos.Magnitude || 1, f = [-pos.X / d, -pos.Y / d, -pos.Z / d], rl = Math.hypot(f[0], f[2]) || 1, rt = [-f[2] / rl, 0, f[0] / rl], up = [rt[1] * f[2] - rt[2] * f[1], rt[2] * f[0] - rt[0] * f[2], rt[0] * f[1] - rt[1] * f[0]], k = a.h / 2 / Math.tan(cm.p.FieldOfView * Math.PI / 360);
    const P = v => { const q = [v[0] - pos.X, v[1] - pos.Y, v[2] - pos.Z], dt = (m, n) => m[0] * n[0] + m[1] * n[1] + m[2] * n[2], z = dt(q, f); return [a.x + a.w / 2 + dt(q, rt) / z * k, a.y + a.h / 2 - dt(q, up) / z * k, z]; };
    const faces = []; BODY.forEach((b, bi) => { for (let ax = 0; ax < 3; ax++) for (const s of [-1, 1]) { const ctr = [b[0], b[1], b[2]]; ctr[ax] += s * b[3 + ax] / 2; if ((pos.X - ctr[0]) * (ax === 0 ? s : 0) + (pos.Y - ctr[1]) * (ax === 1 ? s : 0) + (pos.Z - ctr[2]) * (ax === 2 ? s : 0) <= 0) continue; const u = (ax + 1) % 3, v = (ax + 2) % 3, pts = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([m, n]) => { const q = [...ctr]; q[u] += m * b[3 + u] / 2; q[v] += n * b[3 + v] / 2; return P(q); }); faces.push({ pts, z: Math.hypot(pos.X - ctr[0], pos.Y - ctr[1], pos.Z - ctr[2]) - (bi > 5 ? .5 : 0), col: b[6], l: [.82, 1, .92][ax] * (ax === 1 && s < 0 ? .6 : 1) }); } });
    c.save(); rr(c, a.x, a.y, a.w, a.h, r); c.clip(); for (const q of faces.sort((m, n) => n.z - m.z)) { c.beginPath(); q.pts.forEach((t, i) => i ? c.lineTo(t[0], t[1]) : c.moveTo(t[0], t[1])); c.closePath(); c.fillStyle = q.col; c.fill(); c.fillStyle = `rgba(0,0,0,${1 - q.l})`; c.fill(); } c.restore();
  }
  R.render = c => {
    layout(); lists = R.roots().filter(g => g.p.Enabled).sort((a, b) => a.p.DisplayOrder - b.p.DisplayOrder).map(g => collect(g, null));
    c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, c.canvas.width, c.canvas.height); c.setTransform(R.dpr, 0, 0, R.dpr, 0, 0); for (const l of lists) drawList(c, l, 0); R.paint = false;
  };

  // ---- input ----
  const ptr = { x: 0, y: 0, hover: null, over: new Set(), down: null, scroll: null };
  const inputObj = (type, key) => { const s = { $type: 'Instance', cls: 'InputObject', type: E('UserInputType', type), key: E('KeyCode', key || 'Unknown'), pos: new Vector3(ptr.x, ptr.y, 0), state: 'Begin', delta: new Vector3(), $str: () => 'InputObject', $get: k => k === 'UserInputType' ? s.type : k === 'KeyCode' ? s.key : k === 'Position' ? s.pos : k === 'Delta' ? s.delta : k === 'UserInputState' ? E('UserInputState', s.state) : EVENTS.has(k) || k === 'GetPropertyChangedSignal' ? (k === 'Changed' ? (s.ch || (s.ch = new Signal())) : () => [s.ch2 || (s.ch2 = new Signal())]) : fail(`${k} is not a valid member of InputObject`) }; return s; };
  function hits(x, y) {
    layout(); if (R.paint || !lists.length) lists = R.roots().filter(g => g.p.Enabled).sort((a, b) => a.p.DisplayOrder - b.p.DisplayOrder).map(g => collect(g, null));
    const out = []; const go = l => { for (let i = l.length - 1; i >= 0; i--) { const { o, clip, sub } = l[i], a = o.abs; if (sub) go(sub); if (x >= a.x && x <= a.x + a.w && y >= a.y && y <= a.y + a.h && (!clip || (x >= clip[0] && x <= clip[0] + clip[2] && y >= clip[1] && y <= clip[1] + clip[3]))) out.push(o); } };
    for (let i = lists.length - 1; i >= 0; i--) go(lists[i]); return out;
  }
  const sinks = o => o.p.Active || /Button$|TextBox/.test(o.cls);
  const fire = (o, k, ...a) => { if (!o.dead && o.sig[k]) o.sig[k].fire(...a); };
  function hover(h) {
    const s = new Set(h), old = ptr.over; ptr.over = s; for (const o of old) if (!s.has(o)) fire(o, 'MouseLeave', ptr.x, ptr.y); for (const o of s) if (!old.has(o)) fire(o, 'MouseEnter', ptr.x, ptr.y);
    const top = h.find(sinks), b = top && top.p.AutoButtonColor ? top : null; if (b !== ptr.hover) { ptr.hover = b; R.paint = true; }
  }
  R.down = (x, y, button, touch) => {
    ptr.x = x; ptr.y = y; const h = hits(x, y); hover(h);
    const type = touch ? 'Touch' : ['MouseButton1', 'MouseButton3', 'MouseButton2'][button], inp = inputObj(type); let top = null; const got = [];
    for (const o of h) { got.push(o); if (sinks(o)) { top = o; break; } }
    const primary = type === 'Touch' || type === 'MouseButton1';
    if (R.focused && R.focused !== top) R.blur(false);
    const sc = primary && h.find(o => o.cls === 'ScrollingFrame' && o.p.ScrollingEnabled && (o.abs.mx > .5 || o.abs.my > .5));
    ptr.down = { inp, top, got, x, y, primary, sc, sx: 0, sy: 0, moved: false }; ptr.fling = null; if (sc) { ptr.down.sx = sc.p.CanvasPosition.X; ptr.down.sy = sc.p.CanvasPosition.Y; }
    for (const o of got) fire(o, 'InputBegan', inp); if (top && primary) fire(top, 'MouseButton1Down', x, y);
    UIS.signal('InputBegan').fire(inp, !!top);
  };
  R.move = (x, y, touch) => {
    const dx = x - ptr.x, dy = y - ptr.y; ptr.x = x; ptr.y = y; const d = ptr.down; let inp;
    if (d && touch) { inp = d.inp; inp.pos = new Vector3(x, y, 0); } else inp = inputObj('MouseMovement'); inp.state = 'Change'; inp.delta = new Vector3(dx, dy, 0);
    if (d) {
      if (!d.moved && Math.hypot(x - d.x, y - d.y) > 8) d.moved = true;
      if (d.sc && d.moved && d.sc.p.ScrollingEnabled && !d.sc.dead) { const a = d.sc.abs, old = d.sc.p.CanvasPosition; d.sc.$set('CanvasPosition', new Vector2(Math.min(Math.max(d.sx + d.x - x, 0), a.mx), Math.min(Math.max(d.sy + d.y - y, 0), a.my))); const n = d.sc.p.CanvasPosition; if (!n.$eq(old)) d.scrolled = true; d.v = [n.X - old.X, n.Y - old.Y, now]; }
    }
    if (!touch) hover(hits(x, y)); const h = [...ptr.over]; for (const o of h) { fire(o, 'InputChanged', inp); fire(o, 'MouseMoved', x, y); } UIS.signal('InputChanged').fire(inp, false);
  };
  R.up = (x, y, touch) => {
    ptr.x = x; ptr.y = y; const d = ptr.down; if (!d) return; ptr.down = null; d.inp.pos = new Vector3(x, y, 0); d.inp.state = 'End';
    const h = hits(x, y); let top = null; for (const o of h) if (sinks(o)) { top = o; break; }
    for (const o of d.got) fire(o, 'InputEnded', d.inp); if (top && d.primary) fire(top, 'MouseButton1Up', x, y); UIS.signal('InputEnded').fire(d.inp, !!top);
    if (d.scrolled && d.v && now - d.v[2] < .06) ptr.fling = { o: d.sc, x: d.v[0], y: d.v[1] };
    if (top && top === d.top && !d.scrolled && !top.dead) { if (top.cls === 'TextBox') { if (d.primary && top.p.TextEditable) R.focus(top); } else if (d.primary) { fire(top, 'Activated', d.inp, 1); fire(top, 'MouseButton1Click'); } else if (d.inp.type.Name === 'MouseButton2') fire(top, 'MouseButton2Click'); }
    if (touch) hover([]); else hover(hits(x, y));
  };
  R.leave = () => { if (!ptr.down) hover([]); };
  R.wheel = (x, y, dx, dy) => { const s = hits(x, y).find(o => o.cls === 'ScrollingFrame' && o.p.ScrollingEnabled && (o.abs.mx > .5 || o.abs.my > .5)); if (!s) return false; const a = s.abs, c = s.p.CanvasPosition; if (a.my < .5) { dx = dx || dy; } s.$set('CanvasPosition', new Vector2(Math.min(Math.max(c.X + dx, 0), a.mx), Math.min(Math.max(c.Y + dy, 0), a.my))); return true; };
  const KEYMAP = { Space: 'Space', Enter: 'Return', Escape: 'Escape', Backspace: 'Backspace', Tab: 'Tab', ArrowUp: 'Up', ArrowDown: 'Down', ArrowLeft: 'Left', ArrowRight: 'Right', ShiftLeft: 'LeftShift', ShiftRight: 'RightShift', ControlLeft: 'LeftControl', ControlRight: 'RightControl', AltLeft: 'LeftAlt', AltRight: 'RightAlt', Insert: 'Insert', Delete: 'Delete', Home: 'Home', End: 'End', PageUp: 'PageUp', PageDown: 'PageDown', Minus: 'Minus', Equal: 'Equals', Comma: 'Comma', Period: 'Period', Slash: 'Slash', Semicolon: 'Semicolon', Quote: 'Quote', CapsLock: 'CapsLock' };
  const DIG = ['Zero', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine'], held = {};
  R.key = (code, down) => { const k = /^Key/.test(code) ? code.slice(3) : /^Digit/.test(code) ? DIG[code.slice(5)] : /^F\d+$/.test(code) ? code : KEYMAP[code]; if (!k) return; if (down) { if (held[k]) return; held[k] = inputObj('Keyboard', k); UIS.signal('InputBegan').fire(held[k], !!R.focused); } else if (held[k]) { const i = held[k]; delete held[k]; i.state = 'End'; UIS.signal('InputEnded').fire(i, false); } };
  R.focused = null;
  R.focus = o => { if (R.focused === o) return; if (R.focused) R.blur(false); layout(); R.focused = o; if (o.p.ClearTextOnFocus) o.$set('Text', ''); R.showInput(o, fontOf(o.p, o.p.TextSize * o.abs.s), css(o.p.TextColor3)); R.paint = true; fire(o, 'Focused'); };
  R.blur = enter => { const o = R.focused; if (!o) return; R.focused = null; R.hideInput(); R.paint = true; fire(o, 'FocusLost', !!enter, inputObj('Keyboard', 'Return')); };
  R.typed = v => { if (R.focused) R.focused.$set('Text', v); };
  R.showInput = R.hideInput = R.syncInput = () => {};

  // ---- tweens ----
  const bounceOut = t => t < 1 / 2.75 ? 7.5625 * t * t : t < 2 / 2.75 ? 7.5625 * (t -= 1.5 / 2.75) * t + .75 : t < 2.5 / 2.75 ? 7.5625 * (t -= 2.25 / 2.75) * t + .9375 : 7.5625 * (t -= 2.625 / 2.75) * t + .984375;
  const IN = { Linear: t => t, Quad: t => t ** 2, Cubic: t => t ** 3, Quart: t => t ** 4, Quint: t => t ** 5, Sine: t => 1 - Math.cos(t * Math.PI / 2), Exponential: t => t === 0 ? 0 : 2 ** (10 * t - 10), Circular: t => 1 - Math.sqrt(1 - t * t), Back: t => 2.70158 * t ** 3 - 1.70158 * t * t, Elastic: t => t === 0 || t === 1 ? t : -(2 ** (10 * t - 10)) * Math.sin((t * 10 - 10.75) * 2 * Math.PI / 3), Bounce: t => 1 - bounceOut(1 - t) };
  const ease = (t, s, d) => { const f = IN[s] || IN.Quad; return d === 'In' ? f(t) : d === 'InOut' ? (t < .5 ? f(t * 2) / 2 : 1 - f(2 - t * 2) / 2) : 1 - f(1 - t); };
  const mix = (a, b, t) => typeof a === 'number' ? mixN(a, b, t) : a.$type === 'UDim2' ? new UDim2(ud(a.X, b.X, t), ud(a.Y, b.Y, t)) : a.$type === 'UDim' ? ud(a, b, t) : a.$type === 'Color3' ? mixC(a, b, t) : a.$get && /Vector/.test(a.$type) ? a.$get('Lerp')(a, b, t)[0] : t >= 1 ? b : a;
  function tween(o, info, goal) {
    const st = { o, info, goal: goal.entries(), from: null, t0: 0, state: 'Begin' }, done = new Signal();
    for (const [k, v] of st.goal) { const cur = o.$get(k); if (typeOf(cur) !== typeOf(v)) fail(`TweenService:Create property named '${k}' cannot be tweened due to type mismatch (property is a '${typeOf(cur)}', but given type is '${typeOf(v)}')`); }
    st.finish = s => { tweens.delete(st); st.state = s; done.fire(E('PlaybackState', s)); };
    const me = { $type: 'Instance', cls: 'Tween', $str: () => 'Tween', $get: k => k === 'Completed' ? done : k === 'PlaybackState' ? E('PlaybackState', st.state) : k === 'Instance' ? o : k === 'Play' ? () => { for (const t of [...tweens]) if (t !== st && t.o === o && t.goal.some(([a]) => st.goal.some(([b]) => a === b))) t.finish('Cancelled'); st.rev = false; st.from = null; st.t0 = now + info.DelayTime; st.state = 'Playing'; st.reps = 0; tweens.add(st); return []; } : k === 'Cancel' ? () => { if (tweens.has(st)) st.finish('Cancelled'); return []; } : k === 'Pause' ? () => { tweens.delete(st); st.state = 'Paused'; return []; } : k === 'Destroy' ? () => { tweens.delete(st); return []; } : fail(`${k} is not a valid member of Tween`) };
    return me;
  }
  function stepTweens() {
    for (const t of [...tweens]) {
      if (!tweens.has(t)) continue; if (t.o.dead) { tweens.delete(t); continue; } if (now < t.t0) continue;
      if (!t.from) t.from = t.goal.map(([k]) => t.o.$get(k));
      const D = t.info.Time, raw = D > 0 ? Math.min((now - t.t0) / D, 1) : 1, e = raw >= 1 ? 1 : ease(raw, t.info.EasingStyle.Name, t.info.EasingDirection.Name), q = t.rev ? 1 - e : e;
      t.goal.forEach(([k, v], i) => { if (!t.o.dead) t.o.$set(k, raw >= 1 && !t.rev ? v : mix(t.from[i], v, q)); });
      if (raw >= 1) { if (truthy(t.info.Reverses) && t.info.Reverses !== 0 && !t.rev) { t.rev = true; t.t0 = now; } else if (t.info.RepeatCount < 0 || t.reps < t.info.RepeatCount) { t.reps++; t.rev = false; t.t0 = now + t.info.DelayTime; } else t.finish('Completed'); }
    }
  }

  // ---- json ----
  const toJ = v => v instanceof Table ? (v.a.length || !v.m || !v.m.size ? v.a.map(toJ) : Object.fromEntries(v.entries().map(([k, x]) => [str(k), toJ(x)]))) : typeof v === 'object' ? null : v;
  const fromJ = v => Array.isArray(v) ? new Table(v.map(fromJ)) : v && typeof v === 'object' ? mk([], Object.entries(v).map(([k, x]) => [k, fromJ(x)])) : v === null ? undefined : v;

  // ---- world ----
  function build() {
    gen++; for (const a of sounds) { a.pause(); a.removeAttribute('src'); } sounds.clear(); timers = []; tweens.clear(); services = {}; game = new Inst('Folder', 'Game'); game.cls = 'DataModel'; R.focused = null; R.hideInput(); ptr.down = ptr.fling = null; ptr.over = new Set(); for (const k in held) delete held[k];
    DEF.DataModel = {}; DEF.Workspace = { CurrentCamera: undefined, Gravity: 196.2 }; game.extra = { GameId: 1, PlaceId: 1, JobId: '00000000-preview-0000', CreatorId: 1 };
    deny = (o, u) => {
      u = str(u); const s = Object.entries(R.sources).find(([k]) => u.includes(k)); if (s) return [s[1]];
      let body = null; try { const x = new XMLHttpRequest(); x.open('GET', u, false); x.overrideMimeType('text/plain; charset=x-user-defined'); x.send(); if (x.status >= 200 && x.status < 300) { const raw = x.responseText.replace(/[\uf780-\uf7ff]/g, c => String.fromCharCode(c.charCodeAt(0) & 255)); body = /^(\x89PNG|\xff\xd8|GIF8|RIFF|ID3|OggS|\xff[\xe0-\xff])/.test(raw) ? raw : new TextDecoder().decode(Uint8Array.from(raw, c => c.charCodeAt(0))); } } catch {}
      if (body === null) { const f = Object.entries(R.fallback || {}).find(([k]) => u.includes(k)); if (f) body = f[1]; }
      if (body === null) fail('This link could not be loaded here: ' + u); return [body];
    };
    game.extra.HttpGet = deny; game.extra.HttpGetAsync = deny; game.extra.IsLoaded = () => [true];
    workspace = service('Workspace'); workspace.p = Object.create(DEF.Workspace); cam = new Inst('Camera'); cam.p.ViewportSize = new Vector2(R.vw, R.vh); setParent(cam, workspace); workspace.p.CurrentCamera = cam;
    lighting = service('Lighting'); const players = service('Players'); RS = service('RunService'); UIS = service('UserInputService');
    const mkp = (n, d, id, age) => { const p = new Inst('Player', n); p.p.DisplayName = d; p.p.UserId = id; p.p.AccountAge = age; p.parent = players; players.kids.push(p); return p; };
    local = mkp('PreviewPlayer', 'Preview Player', 1, 365); mkp('SamplePlayerA', 'Sample A', 2, 90); mkp('SamplePlayerB', 'Sample B', 3, 1200);
    playerGui = new Inst('Folder', 'PlayerGui'); setParent(playerGui, local); const ch = new Inst('Model', local.name); setParent(new Inst('Humanoid'), ch); setParent(new Inst('Part', 'Head'), ch); setParent(new Inst('Part', 'HumanoidRootPart'), ch); setParent(ch, workspace); local.p.Character = ch;
    players.extra = { LocalPlayer: local, GetPlayers: () => [mk(players.kids.filter(k => k.cls === 'Player'))], MaxPlayers: 12, GetPlayerFromCharacter: (s, c) => [c === ch ? local : undefined] };
    UIS.extra = { OnScreenKeyboardVisible: false, OnScreenKeyboardPosition: new Vector2(), TouchEnabled: true, MouseEnabled: true, KeyboardEnabled: true, GetFocusedTextBox: () => [R.focused || undefined], GetMouseLocation: () => [new Vector2(ptr.x, ptr.y)], IsKeyDown: (s, k) => [!!held[k.Name]], GetPlatform: () => [E('Platform', 'Android')] };
    RS.extra = { IsStudio: () => [false], IsClient: () => [true], IsRunning: () => [true] };
    service('TweenService').extra = { Create: (s, o, i, g) => { need(o, 'Instance', 1, 'Create'); need(i, 'TweenInfo', 2, 'Create'); return [tween(o, i, g)]; }, GetValue: (s, t, a, b) => [ease(t, a.Name, b.Name)] };
    service('TextService').extra = { GetTextSize: (s, t, size, font, f) => { const o = { p: { Text: str(t), TextSize: size, Font: font, TextWrapped: true } }, r = wrapText(o, f.X || 1e5); return [new Vector2(Math.ceil(r.w), Math.ceil(r.h))]; } };
    service('HttpService').extra = { JSONEncode: (s, v) => [JSON.stringify(toJ(v))], JSONDecode: (s, v) => { try { return [fromJ(JSON.parse(v))]; } catch { fail("Can't parse JSON"); } }, UrlEncode: (s, v) => [encodeURIComponent(v)], GenerateGUID: () => ['{' + Math.random().toString(16).slice(2) + '}'] };
    service('MarketplaceService').extra = { GetProductInfo: () => [mk([], [['Name', 'Preview Game'], ['Creator', mk([], [['Name', 'Preview']])]])] };
    const ping = { $type: 'Instance', $get: k => k === 'GetValue' ? () => [48 + Math.random() * 6] : k === 'GetValueString' ? () => ['50 ms'] : undefined }; service('Stats').extra = { Network: lib({ ServerStatsItem: lib({ 'Data Ping': ping }) }) };
    coreGui = service('CoreGui'); service('StarterGui').extra = { SetCore: () => [], GetCore: () => [undefined], SetCoreGuiEnabled: () => [] };
    service('GuiService').extra = { GetGuiInset: () => [new Vector2(0, 0), new Vector2(0, 0)], MenuIsOpen: false, TopbarInset: new Rect(0, 0, 0, 0) }; service('Debris').extra = { AddItem: (s, o, t) => { after(t || 10, () => destroy(o)); return []; } };
    service('ContextActionService').extra = { BindAction: () => [], UnbindAction: () => [] }; RS.extra.BindToRenderStep = (s, n, p, f) => { RS.signal('RenderStepped').$get('Connect')(null, f); return []; }; RS.extra.UnbindFromRenderStep = () => [];
    R.local = local; dirty = true;
  }
  function globals() {
    const G = Lua.makeGlobals(), g = (k, v) => G.set(k, v), log = k => (...a) => { R.onLog(k, a.map(str).join(' ')); return []; };
    g('print', log('print')); g('warn', log('warn')); g('game', game); g('workspace', workspace); g('Enum', EnumG);
    g('Instance', lib({ new: (c, p) => { if (!DEF[c] || ['Player', 'DataModel', 'Workspace'].includes(c)) fail(`Unable to create an Instance of type "${str(c)}"` + (/^UI(List|Grid|Page|Table|Size|Aspect|Text|Flex)/.test(c) ? ' (the preview does not support it yet)' : '')); const o = new Inst(c); if (p) setParent(o, p); return [o]; } }));
    g('Vector2', mk([], [['new', nums(Vector2, 2)], ['zero', new Vector2()], ['one', new Vector2(1, 1)]])); g('Vector3', mk([], [['new', nums(Vector3, 3)], ['zero', new Vector3()], ['one', new Vector3(1, 1, 1)]]));
    g('UDim', lib({ new: nums(UDim, 2) })); g('UDim2', lib({ new: (...a) => [U2(...a)], fromScale: (x, y) => [U2(x, 0, y, 0)], fromOffset: (x, y) => { need(x, 'number', 1, 'fromOffset'); need(y, 'number', 2, 'fromOffset'); return [U2(0, x, 0, y)]; } }));
    g('Color3', lib({ new: nums(Color3, 3), fromRGB: (r = 0, a = 0, b = 0) => [new Color3(r / 255, a / 255, b / 255)], fromHSV: (h, s, v) => [fromHSV(h, s, v)], fromHex: h => { const m = /^#?([\da-f]{6}|[\da-f]{3})$/i.exec(str(h)); if (!m) fail('Unable to convert characters to hex value'); let x = m[1]; if (x.length === 3) x = [...x].map(c => c + c).join(''); return [new Color3(...[0, 2, 4].map(i => parseInt(x.slice(i, i + 2), 16) / 255))]; } }));
    g('Rect', lib({ new: (...a) => [typeof a[0] === 'object' ? new Rect(a[0].X, a[0].Y, a[1].X, a[1].Y) : new Rect(...a)] })); g('Font', lib({ new: (f, w, s) => [new Font(f, w, s)], fromEnum: f => [new Font(f.Name, E('FontWeight', /Bold/.test(f.Name) ? 'Bold' : 'Regular'))] }));
    g('TweenInfo', lib({ new: (t = 1, s, d, r = 0, v = false, dl = 0) => [new TweenInfo(t, s || E('EasingStyle', 'Quad'), d || E('EasingDirection', 'Out'), r, v, dl)] }));
    g('ColorSequenceKeypoint', lib({ new: (t, c) => [new CSK(t, need(c, 'Color3', 2, 'new'))] })); g('NumberSequenceKeypoint', lib({ new: (t, v, e) => [new NSK(t, v, e)] }));
    const seq = (C, K) => (a, b) => [new C(a instanceof Table ? [...a.a] : [new K(0, a), new K(1, b === undefined ? a : b)])]; g('ColorSequence', lib({ new: seq(CSeq, CSK) })); g('NumberSequence', lib({ new: seq(NSeq, NSK) }));
    g('CFrame', lib({ new: (a, b, c) => { const p = typeof a === 'number' ? new Vector3(a, b, c) : a || new Vector3(); return [new CFrame(p, b && b.$type === 'Vector3' ? new Vector3(b.X - p.X, b.Y - p.Y, b.Z - p.Z).Unit : new Vector3(0, 0, -1))]; } }));
    const wait = function* (t) { const r = yield { wait: t || 0 }; return r; };
    g('wait', wait); g('delay', (t, f) => { after(t, () => spawn(f)); return []; }); g('shared', new Table()); g('queue_on_teleport', () => []); g('protectgui', () => []); g('bit32', lib({ band: (a, b) => [(a & b) >>> 0], bor: (a, b) => [(a | b) >>> 0], bxor: (a, b) => [(a ^ b) >>> 0], bnot: a => [~a >>> 0], lshift: (a, n) => [(a << n) >>> 0], rshift: (a, n) => [a >>> n], rrotate: (a, n) => [((a >>> n) | (a << (32 - n))) >>> 0], lrotate: (a, n) => [((a << n) | (a >>> (32 - n))) >>> 0] })); g('utf8', lib({ char: (...c) => [String.fromCodePoint(...c)], len: t => [[...t].length] })); g('spawn', (f, ...a) => [spawn(f, ...a)]); g('tick', () => [Date.now() / 1000]); g('time', () => [now]);
    g('task', lib({ wait, spawn: (f, ...a) => [spawn(f, ...a)], defer: (f, ...a) => { const th = f instanceof Thread ? f : new Thread(f); after(0, () => run(th, ...a)); return [th]; }, delay: (t, f, ...a) => { const th = f instanceof Thread ? f : new Thread(f); after(t, () => run(th, ...a)); return [th]; }, cancel: th => { th.status = 'dead'; return []; } }));
    g('coroutine', lib({ create: f => [new Thread(f)], resume: (t, ...a) => resume(t, ...a), yield: function* (...a) { return yield { co: a }; }, running: () => [S.thread, false], status: t => [t.status], isyieldable: () => [true], close: t => { t.status = 'dead'; return [true]; }, wrap: f => { const t = new Thread(f); return [(...a) => { const r = resume(t, ...a); if (!r[0]) throw new LuaError(r[1]); return r.slice(1); }]; } }));
    const genv = new Table(); g('getgenv', () => [genv]); g('gethui', () => [playerGui]); g('cloneref', o => [o]); g('identifyexecutor', () => ['Preview', '1.0']); g('setclipboard', t => { R.onClipboard(str(t)); return []; }); g('toclipboard', G.get('setclipboard'));
    const F = R.files; g('writefile', (p, d) => { F.set(p, str(d)); R.onFiles && R.onFiles(); return []; }); g('readfile', p => F.has(p) && F.get(p) !== null ? [F.get(p)] : fail('file does not exist: ' + p)); g('appendfile', (p, d) => { F.set(p, (F.get(p) || '') + d); return []; }); g('isfile', p => [F.has(p) && F.get(p) !== null]); g('isfolder', p => [F.get(p) === null || [...F.keys()].some(k => k.startsWith(p + '/'))]); g('makefolder', p => { F.set(p, null); return []; }); g('delfile', p => { F.delete(p); R.onFiles && R.onFiles(); return []; }); g('delfolder', p => { for (const k of [...F.keys()]) if (k === p || k.startsWith(p + '/')) F.delete(k); return []; }); g('listfiles', p => [mk([...F.keys()].filter(k => k.startsWith(p + '/') && !k.slice(p.length + 1).includes('/')))]);
    g('getcustomasset', p => ['file://' + p]); g('__icons', n => [mk([], Icons.pack(n))]); g('request', t => { const b = first(deny(null, t.get('Url'))); return [mk([], [['Body', b], ['StatusCode', 200], ['Success', true]])]; });
    g('loadstring', (s, c) => { try { return [Lua.load(str(s), c || (str(s).length > 1e5 ? 'Library' : 'Code'), G)]; } catch (e) { return [undefined, e.value || e.message]; } });
    return G;
  }
  R.start = (src, chunk = 'Example') => { build(); S.chunk = chunk; const G = globals(); let f; try { f = Lua.load(src, chunk, G); } catch (e) { report(e); return false; } spawn(f); return true; };
  R.resize = (w, h) => { R.vw = w; R.vh = h; dirty = true; R.paint = true; if (cam) { cam.p.ViewportSize = new Vector2(w, h); cam.changed('ViewportSize'); } };
  R.step = dt => {
    now += dt; const due = timers.filter(t => t.at <= now); if (due.length) { timers = timers.filter(t => t.at > now); due.sort((a, b) => a.at - b.at); for (const t of due) t.fn(); }
    if (ptr.fling) { const f = ptr.fling, c = f.o.p.CanvasPosition; if (f.o.dead || Math.hypot(f.x, f.y) < .3) ptr.fling = null; else { f.o.$set('CanvasPosition', new Vector2(Math.min(Math.max(c.X + f.x, 0), f.o.abs.mx), Math.min(Math.max(c.Y + f.y, 0), f.o.abs.my))); f.x *= .94; f.y *= .94; } }
    stepTweens(); RS.signal('RenderStepped').fire(dt); RS.signal('Stepped').fire(now, dt); RS.signal('Heartbeat').fire(dt); layout();
  };
  R.state = () => { const b = lighting.kids.find(k => k.cls === 'BlurEffect' && k.p.Enabled); return { blur: b ? b.p.Size : 0, fov: cam.p.FieldOfView }; };
  R.find = t => all(playerGui).filter(o => o.p.Text === t);
  R.all = () => all(playerGui);
  R.css = css;
  // ---- editor: make, read and save objects without a script ----
  R.roots = () => playerGui ? [...playerGui.kids, ...coreGui.kids].filter(g => g.cls === 'ScreenGui') : [];
  R.blank = () => { build(); return playerGui; };
  const hexOf = c => h2(c.R) + h2(c.G) + h2(c.B), unhex = h => new Color3(...[0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16) / 255));
  const enc = v => { if (typeof v !== 'object') return v; const n = x => +(+x).toFixed(4); switch (v.$type) { case 'Color3': return { c: hexOf(v) }; case 'UDim2': return { u: [v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset].map(n) }; case 'UDim': return { d: [n(v.Scale), n(v.Offset)] }; case 'Vector2': return { v: [v.X, v.Y].map(x => isFinite(x) ? n(x) : 1e9) }; case 'EnumItem': return { e: v.$str().slice(5) }; case 'ColorSequence': return { s: v.k.map(k => [n(k.Time), hexOf(k.Value)]) }; case 'NumberSequence': return { n: v.k.map(k => [n(k.Time), n(k.Value)]) }; case 'Rect': return { r: [v.x0, v.y0, v.x1, v.y1] }; case 'Font': return { f: [v.Family, (v.Weight && v.Weight.Name) || 'Regular'] }; } };
  const dec = v => { if (v === null || typeof v !== 'object') return v; if (v.c) return unhex(v.c); if (v.u) return U2(...v.u); if (v.d) return new UDim(...v.d); if (v.v) return new Vector2(...v.v.map(x => x >= 1e9 ? Infinity : x)); if (v.e) return E(...v.e.split('.')); if (v.s) return new CSeq(v.s.map(([t, c]) => new CSK(t, unhex(c)))); if (v.n) return new NSeq(v.n.map(([t, x]) => new NSK(t, x))); if (v.r) return new Rect(...v.r); if (v.f) return new Font(v.f[0], E('FontWeight', v.f[1]), E('FontStyle', 'Normal')); };
  const SKIP = new Set(['CanvasPosition', 'CurrentCamera', 'CursorPosition', 'LightDirection']);
  const keepable = o => GUI.has(o.cls) || /^UI/.test(o.cls) || o.cls === 'ScreenGui';
  let uid = 1; const nuid = () => 'n' + uid++;
  R.snap = o => { const p = {}; for (const k of Object.keys(o.p)) { if (SKIP.has(k) || o.p[k] === undefined) continue; const d = DEF[o.cls][k], v = o.p[k]; if (v === d || (v && v.$eq && d && d.$eq && v.$eq(d) && v.$type === d.$type)) continue; const e = enc(v); if (e !== undefined) p[k] = e; } const r = { c: o.cls, n: o.name, i: o.uid || (o.uid = nuid()), p }; if (o.meta) r.m = o.meta; const k = o.kids.filter(keepable).map(R.snap); if (k.length) r.k = k; return r; };
  R.restore = (j, parent, fresh) => { const o = new Inst(j.c, j.n); o.uid = fresh ? (fresh[j.i] = nuid()) : j.i || nuid(); const m = /^n(\d+)$/.exec(o.uid); if (m) uid = Math.max(uid, +m[1] + 1); for (const k in j.p) if (k in DEF[j.c]) o.p[k] = dec(j.p[k]); if (j.m) o.meta = JSON.parse(JSON.stringify(j.m)); if (parent) setParent(o, parent); for (const k of j.k || []) R.restore(k, o, fresh); dirty = true; return o; };
  Object.assign(R, { enc, dec, DEF, GUI, inside, destroy, setParent, hits, layout, E, hexOf, isA, kidsAll: all }); Object.defineProperty(R, 'gui', { get: () => playerGui });
  R.exec = (code, vars) => { const G = globals(); for (const k in vars) G.set(k, vars[k]); try { spawn(Lua.load(code, 'Preview', G)); } catch (e) { report(e); } };
  R.touch = () => { dirty = true; };
  return R;
})();
