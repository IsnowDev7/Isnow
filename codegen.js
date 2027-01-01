// Turns the objects on the canvas into a clean Lua script.
const Codegen = (() => {
  const R = Roblox;
  const n = x => x === Infinity ? 'math.huge' : String(+(+x).toFixed(3)).replace(/^(-?)0\./, '$1.').replace(/^-?0$/, '0');
  const q = s => '"' + String(s).replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\n/g, '\\n').replace(/\r/g, '') + '"';
  const col = h => `Color3.fromHex("#${h.toUpperCase()}")`;
  function lit(v) {
    if (typeof v === 'number') return n(v); if (typeof v === 'boolean') return String(v); if (typeof v === 'string') return q(v);
    if (v.c) return col(v.c);
    if (v.u) { const [a, b, c, d] = v.u; return !a && !c ? (!b && !d ? 'UDim2.new()' : `UDim2.fromOffset(${n(b)}, ${n(d)})`) : !b && !d ? `UDim2.fromScale(${n(a)}, ${n(c)})` : `UDim2.new(${v.u.map(n).join(', ')})`; }
    if (v.d) return `UDim.new(${v.d.map(n).join(', ')})`;
    if (v.v) return `Vector2.new(${v.v.map(x => x >= 1e9 ? 'math.huge' : n(x)).join(', ')})`;
    if (v.e) return 'Enum.' + v.e;
    if (v.s) return v.s.length === 2 && v.s[0][0] === 0 && v.s[1][0] === 1 ? `ColorSequence.new(${col(v.s[0][1])}, ${col(v.s[1][1])})` : `ColorSequence.new({ ${v.s.map(k => `ColorSequenceKeypoint.new(${n(k[0])}, ${col(k[1])})`).join(', ')} })`;
    if (v.n) return v.n.length === 2 && v.n[0][0] === 0 && v.n[1][0] === 1 ? `NumberSequence.new(${n(v.n[0][1])}, ${n(v.n[1][1])})` : `NumberSequence.new({ ${v.n.map(k => `NumberSequenceKeypoint.new(${n(k[0])}, ${n(k[1])})`).join(', ')} })`;
    if (v.r) return `Rect.new(${v.r.map(n).join(', ')})`;
    if (v.f) return `Font.new(${q(v.f[0])}, Enum.FontWeight.${v.f[1]})`;
    return 'nil';
  }
  const KEYW = new Set('and break do else elseif end false for function if in local nil not or repeat return then true until while continue type game workspace script task string table math os print warn pairs ipairs next new parent play animate show hide mover fade scaleOf tapped opens closes draggable switch slider dropdown Enum Instance UDim2 UDim Color3 Vector2 TweenInfo TweenService UserInputService UI'.split(' '));
  const ORDER = ['Name', 'AnchorPoint', 'Position', 'Size'];

  const H = {
    new: `local function new(class, parent, properties)
	local object = Instance.new(class)
	for property, value in pairs(properties) do
		object[property] = value
	end
	object.Parent = parent
	return object
end`,
    play: `local function play(object, info, goal)
	local tween = TweenService:Create(object, info, goal)
	tween:Play()
	return tween
end`,
    tapped: `local function tapped(object, callback)
	if object:IsA("GuiButton") then
		object.Activated:Connect(callback)
	else
		object.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				callback()
			end
		end)
	end
end`,
    show: `local opens, closes, turn = {}, {}, {}

local function show(object)
	turn[object] = (turn[object] or 0) + 1
	object.Visible = true
	for _, open in ipairs(opens[object] or {}) do
		open()
	end
end

local function hide(object)
	turn[object] = (turn[object] or 0) + 1
	local current, longest = turn[object], 0
	for _, close in ipairs(closes[object] or {}) do
		longest = math.max(longest, close())
	end
	task.delay(longest, function()
		if turn[object] == current then
			object.Visible = false
		end
	end)
	return longest
end`,
    animate: `local rests, faded = {}, {}

local function rest(object, property)
	rests[object] = rests[object] or {}
	if rests[object][property] == nil then
		rests[object][property] = object[property]
	end
	return rests[object][property]
end

local function scaleOf(object)
	local scale = object:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = object
	end
	return scale
end

local function fade(object, amount, info)
	if not faded[object] then
		local list = {}
		local function add(item)
			for class, property in pairs({ GuiObject = "BackgroundTransparency", UIStroke = "Transparency" }) do
				if item:IsA(class) then
					table.insert(list, { item, property, item[property] })
				end
			end
			if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
				table.insert(list, { item, "TextTransparency", item.TextTransparency })
			elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
				table.insert(list, { item, "ImageTransparency", item.ImageTransparency })
			end
		end
		if object:IsA("CanvasGroup") then
			table.insert(list, { object, "GroupTransparency", object.GroupTransparency })
		else
			add(object)
			for _, item in ipairs(object:GetDescendants()) do
				add(item)
			end
		end
		faded[object] = list
	end
	for _, entry in ipairs(faded[object]) do
		local item, property, normal = entry[1], entry[2], entry[3]
		local value = normal + (1 - normal) * amount
		if not info then
			item[property] = value
		elseif normal < 1 then
			play(item, info, { [property] = value })
		end
	end
end

local function mover(object, goal)
	local scale = goal.Scale and scaleOf(object)
	local scaleRest = scale and rest(scale, "Scale")
	local active, normal = {}, {}
	for property, value in pairs(goal) do
		if property == "Offset" then
			normal.Position = rest(object, "Position")
			active.Position = normal.Position + UDim2.fromOffset(value.X, value.Y)
		elseif property == "Turn" then
			normal.Rotation = rest(object, "Rotation")
			active.Rotation = normal.Rotation + value
		elseif property ~= "Scale" and property ~= "Fade" and property ~= "Shake" then
			normal[property] = rest(object, property)
			active[property] = value
		end
	end
	return function(on, info)
		local target = on and active or normal
		if scale then
			local value = on and scaleRest * goal.Scale or scaleRest
			if info then
				play(scale, info, { Scale = value })
			else
				scale.Scale = value
			end
		end
		if goal.Fade then
			fade(object, on and goal.Fade or 0, info)
		end
		if next(target) then
			if info then
				play(object, info, target)
			else
				for property, value in pairs(target) do
					object[property] = value
				end
			end
		end
	end
end

local function animate(object, trigger, goal, time, style, direction, wait)
	local move = mover(object, goal)
	local info = TweenInfo.new(time, Enum.EasingStyle[style], Enum.EasingDirection[direction], 0, false, wait or 0)
	if trigger == "Open" then
		opens[object] = opens[object] or {}
		table.insert(opens[object], function()
			move(true)
			move(false, info)
		end)
	elseif trigger == "Close" then
		closes[object] = closes[object] or {}
		table.insert(closes[object], function()
			move(true, info)
			task.delay(time + (wait or 0) + .05, function()
				if not object.Visible then
					move(false)
				end
			end)
			return time + (wait or 0)
		end)
	elseif trigger == "Hover" then
		object.MouseEnter:Connect(function()
			move(true, info)
		end)
		object.MouseLeave:Connect(function()
			move(false, info)
		end)
	elseif trigger == "Press" then
		object.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				move(true, info)
			end
		end)
		object.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				move(false, info)
			end
		end)
	elseif trigger == "Toggle" then
		local on = false
		tapped(object, function()
			on = not on
			move(on, info)
		end)
	elseif trigger == "Click" then
		local busy = false
		tapped(object, function()
			if busy then
				return
			end
			busy = true
			if goal.Shake then
				local start = object.Position
				for step = 1, 6 do
					local side = step % 2 == 0 and 1 or -1
					play(object, TweenInfo.new(time / 7), { Position = start + UDim2.fromOffset(side * goal.Shake, 0) })
					task.wait(time / 7)
				end
				play(object, TweenInfo.new(time / 7), { Position = start })
				task.wait(time / 7)
			else
				move(true, info)
				task.wait(time + (wait or 0))
				move(false, goal.Turn and goal.Turn % 360 == 0 and nil or info)
				task.wait(time)
			end
			busy = false
		end)
	elseif trigger == "Loop" then
		local full = goal.Turn and goal.Turn % 360 == 0
		move(true, TweenInfo.new(time, Enum.EasingStyle[style], Enum.EasingDirection[direction], -1, not full, wait or 0))
	end
end`,
    draggable: `local function draggable(handle, object)
	local drag, origin, start
	handle.Active = true
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			drag, origin, start = input, input.Position, object.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseMovement and drag.UserInputType == Enum.UserInputType.MouseButton1) then
			local move = input.Position - origin
			object.Position = start + UDim2.fromOffset(move.X, move.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == drag or drag and input.UserInputType == drag.UserInputType then
			drag = nil
		end
	end)
end`,
    switch: `local function switch(object, knob, on, onColor, callback)
	local offColor = object.BackgroundColor3
	local info = TweenInfo.new(.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local left = UDim2.new(0, 3, .5, 0)
	local right = UDim2.new(1, -3 - knob.Size.X.Offset, .5, 0)
	knob.AnchorPoint = Vector2.new(0, .5)
	knob.Position = on and right or left
	object.BackgroundColor3 = on and onColor or offColor
	tapped(object, function()
		on = not on
		play(knob, info, { Position = on and right or left })
		play(object, info, { BackgroundColor3 = on and onColor or offColor })
		callback(on)
	end)
end`,
    slider: `local function slider(track, fill, knob, label, min, max, value, callback)
	local drag
	local function set(amount, silent)
		value = math.clamp(math.floor(amount + .5), min, max)
		local alpha = (value - min) / (max - min)
		fill.Size = UDim2.fromScale(alpha, 1)
		knob.Position = UDim2.fromScale(alpha, .5)
		if label then
			label.Text = tostring(value)
		end
		if not silent then
			callback(value)
		end
	end
	local function follow(input)
		set(min + (max - min) * math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1))
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			drag = input
			follow(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseMovement and drag.UserInputType == Enum.UserInputType.MouseButton1) then
			follow(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == drag or drag and input.UserInputType == drag.UserInputType then
			drag = nil
		end
	end)
	set(value, true)
end`,
    dropdown: `local function dropdown(button, list, label, callback)
	list.Visible = false
	tapped(button, function()
		if list.Visible then
			hide(list)
		else
			show(list)
		end
	end)
	for _, option in ipairs(list:GetChildren()) do
		if option:IsA("TextButton") then
			option.Activated:Connect(function()
				label.Text = option.Text
				hide(list)
				callback(option.Text)
			end)
		end
	end
end`,
    openPage: `local function openPage(page, pages)
	for _, other in ipairs(pages) do
		if other ~= page then
			other.Visible = false
		end
	end
	show(page)
end`,
  };
  const DEP = { animate: ['play', 'tapped', 'show'], switch: ['play', 'tapped'], slider: [], dropdown: ['tapped', 'show'], openPage: ['show'], draggable: [], show: [], play: [], tapped: [] };

  const goalLit = g => '{ ' + Object.entries(g).map(([k, v]) => `${k} = ${lit(v)}`).join(', ') + ' }';
  const indent = (s, t = '\t') => s.split('\n').map(l => l ? t + l : l).join('\n');
  const animLine = (v, a) => `animate(${v}, "${a.on}", ${goalLit(a.goal)}, ${n(a.time)}, "${a.style}", "${a.dir}"${a.wait ? ', ' + n(a.wait) : ''})`;
  const helpers = need => { const all = new Set(); const add = k => { if (all.has(k)) return; (DEP[k] || []).forEach(add); all.add(k); }; need.forEach(add); return ['play', 'tapped', 'show', 'animate', 'draggable', 'switch', 'slider', 'dropdown', 'openPage'].filter(k => all.has(k)).map(k => H[k]); };

  // roots: list of saved ScreenGuis (see R.snap)
  function generate(roots) {
    const need = new Set(), names = new Map(), used = new Set(KEYW), byId = new Map(), flat = []; let UIS = false;
    const walk = (o, parent) => { flat.push([o, parent]); byId.set(o.i, o); (o.k || []).forEach(k => walk(k, o)); }; roots.forEach(g => walk(g, null));
    const refs = new Set(); for (const [o, p] of flat) { if (p && !/^UI/.test(o.c)) refs.add(p.i); const m = o.m || {}; if (m.anims?.length || m.act?.type || m.drag || m.comp) refs.add(o.i); [m.act?.to, m.drag].forEach(t => t && refs.add(t)); if (m.act?.type === 'page') { const t = byId.get(m.act.to); } if ((o.k || []).some(k => /^UI/.test(k.c))) refs.add(o.i); }
    const many = flat.filter(([o]) => !/^UI/.test(o.c)).length > 110;
    for (const [o] of flat) { if (/^UI/.test(o.c) && !(o.k || []).length) continue; let b = o.n.replace(/[^A-Za-z0-9_]/g, '') || o.c; if (/^\d/.test(b)) b = '_' + b; let v = b, i = 2; while (used.has(v)) v = b + i++; used.add(v); names.set(o.i, many ? 'UI.' + v : v); }
    const V = id => names.get(id), body = [];
    const act = [], start = [], pages = new Map();
    for (const [o] of flat) if (o.m?.act?.type === 'page' && V(o.m.act.to)) { const t = byId.get(o.m.act.to), par = flat.find(x => x[0] === t)[1]; if (!pages.has(par)) pages.set(par, []); const l = pages.get(par); if (!l.includes(t)) l.push(t); }
    const pageVar = new Map(); let pi = 0;
    for (const [par, l] of pages) { const v = pages.size > 1 ? 'pages' + ++pi : 'pages'; pageVar.set(par, v); act.push(`local ${v} = { ${l.map(t => V(t.i)).join(', ')} }`); }
    const find = (o, name) => { for (const k of o.k || []) { if (k.n === name) return k; const r = find(k, name); if (r) return r; } };
    for (const [o] of flat) {
      const m = o.m; if (!m) continue; const v = V(o.i);
      for (const a of m.anims || []) { need.add('animate'); act.push(animLine(v, a)); if (a.on === 'Open' && o.p.Visible !== false && !start.includes(`show(${v})`)) start.push(`show(${v})`); }
      if (m.drag && V(m.drag)) { need.add('draggable'); UIS = true; act.push(`draggable(${v}, ${V(m.drag)})`); }
      const cb = (arg, def) => `function(${arg})\n${indent((m.code || def).trim())}\nend`;
      if (m.comp === 'toggle') { const k = find(o, 'Knob'); if (k) { need.add('switch'); act.push(`switch(${v}, ${V(k.i)}, ${!!m.on}, ${col(m.onColor || 'E2E5EC')}, ${cb('on', 'print(' + q(o.n) + ', on)')})`); } }
      if (m.comp === 'slider') { const f = find(o, 'Fill'), k = find(o, 'Knob'), l = m.label && V(m.label); if (f && k) { need.add('slider'); UIS = true; act.push(`slider(${v}, ${V(f.i)}, ${V(k.i)}, ${l || 'nil'}, ${n(m.min ?? 0)}, ${n(m.max ?? 100)}, ${n(m.value ?? 50)}, ${cb('value', 'print(' + q(o.n) + ', value)')})`); } }
      if (m.comp === 'dropdown') { const l = find(o, 'List') || byId.get(m.list), t = find(o, 'Value'); if (l && t) { need.add('dropdown'); act.push(`dropdown(${v}, ${V(l.i)}, ${V(t.i)}, ${cb('option', 'print(' + q(o.n) + ', option)')})`); } }
      const A = m.act || {}; if (A.type && A.type !== 'none') {
        const t = V(A.to); let c = '';
        if (A.type === 'toggle' && t) { need.add('show'); c = `if ${t}.Visible then\n\thide(${t})\nelse\n\tshow(${t})\nend`; } else if ((A.type === 'show' || A.type === 'hide') && t) { need.add('show'); c = `${A.type}(${t})`; }
        else if (A.type === 'page' && t) { need.add('openPage'); c = `openPage(${t}, ${pageVar.get(flat.find(x => x[0] === byId.get(A.to))[1])})`; }
        else if (A.type === 'close') { const g = flat[0][0] && roots.find(r => { let f = false; const w = x => { if (x === o) f = true; (x.k || []).forEach(w); }; w(r); return f; }); const win = (g.k || []).filter(k => R.GUI.has(k.c) && k.m?.anims?.some(a => a.on === 'Close')); if (win.length) { need.add('show'); c = `task.wait(${win.length > 1 ? `math.max(${win.map(w => `hide(${V(w.i)})`).join(', ')})` : `hide(${V(win[0].i)})`})\n${V(g.i)}:Destroy()`; } else c = `${V(g.i)}:Destroy()`; }
        else if (A.type === 'copy') c = `if setclipboard then\n\tsetclipboard(${q(A.text || '')})\nend`; else if (A.type === 'print') c = `print(${q(A.text || o.n + ' clicked')})`; else if (A.type === 'code') c = A.text || '';
        if (c) { need.add('tapped'); act.push(`tapped(${v}, function()\n${indent(c.trim())}\nend)`); }
      }
      if (o.c === 'ScreenGui' && m.key && V(m.keyTo)) { need.add('show'); UIS = true; const t = V(m.keyTo); act.push(`local toggleKey\ntoggleKey = UserInputService.InputBegan:Connect(function(input, typing)\n\tif not ${v}.Parent then\n\t\ttoggleKey:Disconnect()\n\telseif not typing and input.KeyCode == Enum.KeyCode.${m.key} then\n\t\tif ${t}.Visible then\n\t\t\thide(${t})\n\t\telse\n\t\t\tshow(${t})\n\t\tend\n\tend\nend)`); }
    }
    const words = new Set((act.join('\n') + start.join('\n')).match(/\w+/g) || []); for (const [o] of flat) if (words.has(names.get(o.i))) refs.add(o.i);
    for (const [o, parent] of flat) {
      const pr = { ...o.p }, base = R.DEF[o.c];
      if (o.c === 'ScreenGui') { pr.ResetOnSpawn = false; }
      if (R.GUI.has(o.c) && pr.BorderSizePixel === undefined) pr.BorderSizePixel = 1;
      if (base.Text !== undefined && pr.Text === undefined) pr.Text = base.Text;
      const list = [['Name', q(o.n)], ...Object.keys(pr).sort((a, b) => (ORDER.indexOf(a) + 1 || 9) - (ORDER.indexOf(b) + 1 || 9)).map(k => [k, lit(pr[k])])];
      if (/^UI/.test(o.c) && o.n === o.c) list.shift(); if (pr.BorderSizePixel === 1) { const i = list.findIndex(x => x[0] === 'BorderSizePixel'); list.splice(i, 1); }
      const inner = list.length ? list.length <= 2 && list.map(x => x.join()).join().length < 60 ? `{ ${list.map(([k, v]) => `${k} = ${v}`).join(', ')} }` : `{\n${list.map(([k, v]) => `\t${k} = ${v},\n`).join('')}}` : '{}';
      const call = `new("${o.c}", ${parent ? V(parent.i) : 'parent'}, ${inner})`, v = V(o.i);
      body.push(!v ? call : many ? `${v} = ${call}` : refs.has(o.i) || !parent ? `local ${v} = ${call}` : call);
      if (!/^UI/.test(o.c) && !(o.k || []).some(k => /^UI/.test(k.c))) body.push('');
      else if (/^UI/.test(o.c) && parent && parent.k.filter(k => /^UI/.test(k.c)).pop() === o) body.push('');
    }
    const hs = helpers(need), txt = hs.join('\n'), head = [];
    if (/TweenService/.test(txt)) head.push('local TweenService = game:GetService("TweenService")'); if (UIS) head.push('local UserInputService = game:GetService("UserInputService")');
    head.push('local parent = gethui and gethui() or game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")');
    const old = `for _, name in ipairs({ ${roots.map(r => q(r.n)).join(', ')} }) do\n\tlocal old = parent:FindFirstChild(name)\n\tif old then\n\t\told:Destroy()\n\tend\nend`;
    return [head.join('\n'), old, H.new, many ? 'local UI = {}' : '', body.join('\n').trim(), hs.join('\n\n'), act.join('\n'), start.join('\n')].filter(Boolean).join('\n\n') + '\n';
  }
  // code that plays one animation on an object that is already on the canvas
  function demo(a) {
    const base = ['local TweenService = game:GetService("TweenService")', ...helpers(new Set(['animate']))].join('\n\n'), L = animLine('TARGET', a), t = a.time + (a.wait || 0);
    const run = { Open: 'show(TARGET)', Close: 'hide(TARGET)', Loop: '', Click: 'for _, c in ipairs({ 1 }) do TAP() end' }[a.on];
    if (a.on === 'Hover' || a.on === 'Press' || a.on === 'Toggle') return `${base}\nlocal move = mover(TARGET, ${goalLit(a.goal)})\nlocal info = TweenInfo.new(${a.time}, Enum.EasingStyle.${a.style}, Enum.EasingDirection.${a.dir}, 0, false, ${a.wait || 0})\nmove(true, info)\ntask.wait(${t + .35})\nmove(false, info)`;
    return `${base}\n${L}\n${run}`;
  }
  return { generate, demo, lit, q };
})();
