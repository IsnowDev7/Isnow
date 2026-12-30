local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local player = Players.LocalPlayer
local parent = (gethui and gethui()) or player:WaitForChild("PlayerGui")

for _, n in ipairs({ "VyrexWindow", "XyroWindow" }) do
	local old = parent:FindFirstChild(n)
	if old then
		old:Destroy()
	end
end

local env = (getgenv and getgenv()) or {}
local IconsV2 = env.VyrexIcons

if not IconsV2 then
	pcall(function()
		IconsV2 = loadstring(game:HttpGetAsync("https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua"))()
		if IconsV2.SetIconsType then
			IconsV2.SetIconsType("lucide")
		end
		env.VyrexIcons = IconsV2
	end)
end

local setColor

local function lucideIcon(p, name, x, y, size, color)
	local img = Instance.new("ImageLabel")
	img.Position = UDim2.fromOffset(x, y)
	img.Size = UDim2.fromOffset(size, size)
	img.BackgroundTransparency = 1
	setColor(img, "ImageColor3", color)
	img.ZIndex = 6

	pcall(function()
		local ic = IconsV2 and IconsV2.GetIcon and IconsV2.GetIcon(name)
		if type(ic) == "string" then
			img.Image = ic
		end
	end)

	img.Parent = p
	return img
end

local gui
local LOGO = "rbxthumb://type=Asset&id=113827603342433&w=420&h=420"

local function hex(h)
	return Color3.fromHex(h)
end

local BORDER, CARD, CARD2, LIGHT, GRAY, DIM, GREEN = hex("#2A2A2E"), hex("#161618"), hex("#1E1E20"), hex("#F5F5F8"), hex("#9E9EA6"), hex("#696971"), hex("#2DFF8C")
local BOLD = Enum.Font.MontserratBold
local SIDE = 150
local PLAN = "FREE"
local DISCORD = "https://discord.gg/pj23hdhga"

local Themes = {
	Dark = { Identity = true },
	Light = {
		Background = hex("#F1F1F4"),
		Text = hex("#141417"),
		Accent = hex("#12894B"),
		Light = true,
	},
	Glass = { Identity = true, Glass = .38 },
}

local themeName, theme = "Dark", nil
theme = Themes.Dark
local colorOf, colorCount, colorLimit = {}, 0, 1500
local glassList = {}

local function mapColor(c)
	if theme.Identity or (c.R == 1 and c.G == 1 and c.B == 1) then
		return c
	end
	local hi, lo = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
	local lum = .299 * c.R + .587 * c.G + .114 * c.B

	if hi - lo > .12 then
		if theme.Accent and c.G > .95 and c.R < .3 then
			return theme.Accent
		end
		if not theme.Light then
			return c
		end
		if lum < .3 then
			return theme.Background:Lerp(Color3.new(c.R / hi, c.G / hi, c.B / hi), .18)
		end
		local k = lum > .55 and .6 or .85
		return Color3.new(c.R * k, c.G * k, c.B * k)
	end

	return theme.Background:Lerp(theme.Text, math.clamp((lum - .045) / .915, 0, 1))
end

local function mapSequence(seq)
	if theme.Identity then
		return seq
	end
	local keys = {}
	for i, k in ipairs(seq.Keypoints) do
		keys[i] = ColorSequenceKeypoint.new(k.Time, mapColor(k.Value))
	end
	return ColorSequence.new(keys)
end

local function record(o, k, v)
	local list = colorOf[o]

	if not list then
		if colorCount > colorLimit and gui then
			for inst in pairs(colorOf) do
				if not inst:IsDescendantOf(gui) then
					colorOf[inst] = nil
					colorCount = colorCount - 1
				end
			end

			colorLimit = math.max(1500, colorCount * 2)
		end

		list = {}
		colorOf[o] = list
		colorCount = colorCount + 1
	end

	list[k] = v
end

local function forget(o)
	if colorOf[o] then
		colorOf[o] = nil
		colorCount = colorCount - 1
	end
	glassList[o] = nil
end

local function themed(o, k, v)
	local t = typeof(v)

	if t == "Color3" then
		record(o, k, v)
		return mapColor(v)
	elseif t == "ColorSequence" then
		record(o, k, v)
		return mapSequence(v)
	end

	return v
end

function setColor(o, k, v)
	o[k] = themed(o, k, v)
end

local function glassy(o)
	glassList[o] = o.BackgroundTransparency
	if theme.Glass then
		o.BackgroundTransparency = theme.Glass
	end
end

local function make(c, p, to)
	local o = Instance.new(c)
	for k, v in pairs(p) do
		o[k] = themed(o, k, v)
	end
	o.Parent = to
	return o
end

local function round(o, r)
	make("UICorner", { CornerRadius = UDim.new(0, r) }, o)
end

local function stroke(o, c, t)
	return make(
		"UIStroke",
		{
			Color = c or BORDER,
			Thickness = math.max(t or 1, 1),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		},
		o
	)
end

local activeTweens = {}
local animationsEnabled = true

local function tween(o, t, p, style, dir)
	t = animationsEnabled and t or 0

	for k, v in pairs(p) do
		if typeof(v) == "Color3" then
			p[k] = themed(o, k, v)
		end
	end

	local list = activeTweens[o] or {}
	activeTweens[o] = list

	for i = #list, 1, -1 do
		local record = list[i]
		local conflict = false

		for property in pairs(p) do
			if record.properties[property] then
				conflict = true
				break
			end
		end

		if conflict then
			table.remove(list, i)
			record.tween:Cancel()
		end
	end

	activeTweens[o] = list
	local tw = TS:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), p)
	local properties = {}
	for property in pairs(p) do
		properties[property] = true
	end
	local record = { tween = tw, properties = properties, goal = p }
	table.insert(list, record)

	tw.Completed:Connect(function()
		local current = activeTweens[o]
		if not current then
			return
		end
		local index = table.find(current, record)
		if index then
			table.remove(current, index)
		end
		if #current == 0 then
			activeTweens[o] = nil
		end
	end)

	tw:Play()
	return tw
end

local function stopTweens(o)
	local list = activeTweens[o]
	if not list then
		return
	end
	activeTweens[o] = nil
	for _, record in ipairs(list) do
		record.tween:Cancel()
	end
end

local function finishColor(o)
	local list = activeTweens[o]
	if not list then
		return
	end

	for i = #list, 1, -1 do
		local rec = list[i]

		if rec then
			local hasColor = false

			for _, v in pairs(rec.goal) do
				if typeof(v) == "Color3" then
					hasColor = true
				end
			end

			if hasColor then
				table.remove(list, i)
				rec.tween:Cancel()
				for k, v in pairs(rec.goal) do
					o[k] = v
				end
			end
		end
	end
end

local function applyTheme(name)
	themeName = name
	theme = Themes[name]

	for o, list in pairs(colorOf) do
		for k, v in pairs(list) do
			if typeof(v) == "Color3" then
				finishColor(o)
				o[k] = mapColor(v)
			else
				o[k] = mapSequence(v)
			end
		end
	end

	for o, normal in pairs(glassList) do
		o.BackgroundTransparency = theme.Glass or normal
	end
end

local function text(to, str, pos, size, fs, color, align)
	return make(
		"TextLabel",
		{
			Text = str,
			Position = pos,
			Size = size,
			BackgroundTransparency = 1,
			Font = BOLD,
			TextSize = fs,
			TextColor3 = color or LIGHT,
			TextXAlignment = align or Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 6,
		},
		to
	)
end

local function box(to, x, y, w, h, color, r)
	local f = make(
		"Frame",
		{
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
		},
		to
	)

	if r then
		round(f, r)
	end
	return f
end

local function gradient(o, rot, stops)
	return make("UIGradient", { Rotation = rot, Color = ColorSequence.new(stops) }, o)
end

local function grad(o, rot)
	return gradient(o, rot or 120, {
		ColorSequenceKeypoint.new(0, hex("#FFFFFF")),
		ColorSequenceKeypoint.new(.45, hex("#B8B8C0")),
		ColorSequenceKeypoint.new(1, hex("#66666E")),
	})
end

local function fadeLine(parent, x, y, w, h, vertical)
	local f = box(parent, x, y, w, h, hex("#3A3A3E"))
	f.ZIndex = 5

	make(
		"UIGradient",
		{
			Rotation = vertical and 90 or 0,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(.15, .6),
				NumberSequenceKeypoint.new(.35, .25),
				NumberSequenceKeypoint.new(.5, .1),
				NumberSequenceKeypoint.new(.65, .25),
				NumberSequenceKeypoint.new(.85, .6),
				NumberSequenceKeypoint.new(1, 1),
			}),
		},
		f
	)

	return f
end

gui = make(
	"ScreenGui",
	{
		Name = "XyroWindow",
		ResetOnSpawn = false,
		DisplayOrder = 999,
		IgnoreGuiInset = true,
	},
	parent
)

local main = make(
	"Frame",
	{
		AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.fromScale(.5, .5),
		Size = UDim2.fromOffset(660, 392),
		BackgroundColor3 = hex("#0B0B0D"),
		BorderSizePixel = 0,
		ClipsDescendants = false,
	},
	gui
)

round(main, 14)
local mainStroke = stroke(main, hex("#4A4A52"))
mainStroke.LineJoinMode = Enum.LineJoinMode.Round

make(
	"UIGradient",
	{
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("#55555F")),
			ColorSequenceKeypoint.new(.5, hex("#2A2A2E")),
			ColorSequenceKeypoint.new(1, hex("#17171A")),
		}),
	},
	mainStroke
)

gradient(main, 115, {
	ColorSequenceKeypoint.new(0, hex("#1D1D21")),
	ColorSequenceKeypoint.new(.35, hex("#0B0B0D")),
	ColorSequenceKeypoint.new(.7, hex("#040405")),
	ColorSequenceKeypoint.new(1, hex("#15151A")),
})

glassy(main)
local scale = make("UIScale", {}, main)

local bottomLine = make(
	"Frame",
	{
		AnchorPoint = Vector2.new(.5, 1),
		Position = UDim2.new(.5, 0, 1, -1),
		Size = UDim2.new(1, -180, 0, 2),
		BackgroundColor3 = hex("#FFFFFE"),
		BackgroundTransparency = .55,
		BorderSizePixel = 0,
		ZIndex = 50,
	},
	main
)

round(bottomLine, 1)

gradient(bottomLine, 0, {
	ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(.5, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
})

bottomLine:FindFirstChildOfClass("UIGradient").Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(.25, .45),
	NumberSequenceKeypoint.new(.75, .45),
	NumberSequenceKeypoint.new(1, 1),
})

local shadow = make(
	"ImageLabel",
	{
		AnchorPoint = Vector2.new(.5, .5),
		Size = UDim2.fromOffset(708, 440),
		BackgroundTransparency = 1,
		Image = "rbxassetid://6014261993",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = .4,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450),
		ZIndex = 0,
	},
	gui
)

local shadowScale = make("UIScale", {}, shadow)

local function syncShadow()
	shadow.Position = main.Position + UDim2.fromOffset(0, 6)
	shadow.Visible = main.Visible
	shadowScale.Scale = scale.Scale
end

main:GetPropertyChangedSignal("Position"):Connect(syncShadow)
main:GetPropertyChangedSignal("Visible"):Connect(syncShadow)
scale:GetPropertyChangedSignal("Scale"):Connect(syncShadow)
syncShadow()

local liveConns = {}

local function connect(signal, fn)
	local c = signal:Connect(fn)
	liveConns[c] = true
	return c
end

local function dropConn(c)
	if c then
		liveConns[c] = nil
		c:Disconnect()
	end
end

local function isPress(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1
		or i.UserInputType == Enum.UserInputType.Touch
end

local maximized = false
local shown = true
local mainPos
local defaultSize = 85
local userScale = defaultSize / 100

local function baseScale()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return math.clamp(math.min(1, (v.X - 70) / 660, (v.Y - 56) / 392) * userScale, .35, userScale)
end

local function maxScale()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return math.max(.35, math.min(1.8, (v.X - 16) / 660, (v.Y - 72) / 392))
end

local base = baseScale()
local defaultScale = base
local camConn

local function hookCamera()
	if camConn then
		camConn:Disconnect()
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		defaultScale = baseScale()
		base = defaultScale
		if main.Visible and shown then
			tween(scale, .25, { Scale = base })
		end
	end)
end

hookCamera()
scale.Scale = base
local cameraChangedConn = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera)

local headerBg = box(main, 1, 1, 658, 40, hex("#0E0E10"), 15)

gradient(headerBg, 0, {
	ColorSequenceKeypoint.new(0, hex("#1A1A1F")),
	ColorSequenceKeypoint.new(.5, hex("#0A0A0C")),
	ColorSequenceKeypoint.new(1, hex("#17171C")),
})

local BG_URL = "https://raw.githubusercontent.com/XyroLab/XyroScript/refs/heads/main/Meta_AI_vyrex_anime_20261229_015807.png"

do
	local getAsset = getcustomasset or getsynasset

	if getAsset and writefile then
		local bg = make(
			"ImageLabel",
			{
				Name = "Background",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ImageTransparency = .3,
				ScaleType = Enum.ScaleType.Crop,
				ZIndex = 1,
			},
			main
		)

		round(bg, 14)

		task.spawn(function()
			local ok, err = pcall(function()
				local data = game:HttpGet(BG_URL)
				assert(data:sub(2, 4) == "PNG", "link bukan file PNG")
				writefile("xyro_bg.png", data)
				if bg:GetAttribute("src") then
					return
				end
				bg.Image = getAsset("xyro_bg.png")
				if gui.Parent and not bg:GetAttribute("src") then
					headerBg.BackgroundTransparency = .5
				end
			end)

			if not ok then
				warn("BG gagal: " .. tostring(err))
			end
		end)
	else
		warn("BG: executor tidak support getcustomasset/writefile")
	end
end

local top = make(
	"Frame",
	{
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 5,
	},
	main
)

local logoBg = box(top, 10, 5, 30, 30, CARD, 9)

local logo = make(
	"ImageLabel",
	{
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = LOGO,
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 6,
	},
	logoBg
)

round(logo, 9)
local titleLabel = text(top, "XYRO | " .. PLAN, UDim2.fromOffset(48, 4), UDim2.fromOffset(170, 18), 14)
local subLabel = text(top, "Use the script wisely.", UDim2.fromOffset(48, 22), UDim2.fromOffset(150, 13), 10, GRAY)
subLabel.Font = Enum.Font.GothamBold
local logoLetter = text(logoBg, "X", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 16, GREEN, Enum.TextXAlignment.Center)
logoLetter.ZIndex = 7
logoLetter.Visible = false
fadeLine(top, SIDE, 11, 1, 18, true)

local info = make(
	"Frame",
	{
		AnchorPoint = Vector2.new(.5, 0),
		Position = UDim2.new(.5, 0, 0, 3),
		Size = UDim2.fromOffset(190, 35),
		BackgroundTransparency = 1,
		ZIndex = 6,
	},
	top
)

local gameText = text(
	info,
	"Loading...",
	UDim2.fromOffset(0, 0),
	UDim2.new(1, 0, 0, 19),
	13,
	LIGHT,
	Enum.TextXAlignment.Center
)

gameText.TextTruncate = Enum.TextTruncate.AtEnd

task.spawn(function()
	local ok, data = pcall(function()
		return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
	end)
	gameText.Text = ok and data.Name or "Unknown Game"
end)

local dcBtn = make(
	"TextButton",
	{
		Text = DISCORD,
		Position = UDim2.fromOffset(0, 19),
		Size = UDim2.new(1, 0, 0, 15),
		BackgroundTransparency = 1,
		Font = BOLD,
		TextSize = 10,
		TextColor3 = GRAY,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
	},
	info
)

dcBtn.Activated:Connect(function()
	local copy = setclipboard or toclipboard
	local ok = copy and pcall(copy, DISCORD)
	dcBtn.Text = ok and "Tersalin!" or "Gagal menyalin"
	task.delay(1.5, function()
		dcBtn.Text = DISCORD
	end)
end)

local function topBtn(x)
	local b = make(
		"TextButton",
		{
			Text = "",
			Position = UDim2.new(1, x, 0, 5),
			Size = UDim2.fromOffset(30, 30),
			BackgroundColor3 = CARD2,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			ZIndex = 6,
		},
		top
	)

	round(b, 8)
	return b
end

local minBtn = topBtn(-66)
lucideIcon(minBtn, "minus", 7, 7, 16, GRAY)
local closeBtn = topBtn(-34)
lucideIcon(closeBtn, "x", 7, 7, 16, GRAY)

local function pressFx(btn, hover)
	btn.MouseEnter:Connect(function()
		tween(btn, .2, { BackgroundColor3 = hover or CARD2, BackgroundTransparency = 0 })
	end)
	btn.MouseLeave:Connect(function()
		tween(btn, .25, { BackgroundTransparency = 1 })
	end)
	btn.MouseButton1Down:Connect(function()
		tween(btn, .12, { BackgroundColor3 = hover or CARD2, BackgroundTransparency = 0 })
	end)
	btn.MouseButton1Up:Connect(function()
		tween(btn, .25, { BackgroundTransparency = 1 })
	end)
end

pressFx(minBtn)
pressFx(closeBtn, hex("#BE2D37"))

fadeLine(main, 14, 40, 632, 1, false)
local vLine = fadeLine(main, SIDE, 40, 1, 340, true)

local content = make(
	"Frame",
	{
		Position = UDim2.fromOffset(SIDE + 1, 41),
		Size = UDim2.new(1, -SIDE - 1, 1, -88),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	},
	main
)

local sections = {}
local features = {}

local sideScroll = make(
	"ScrollingFrame",
	{
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.fromOffset(SIDE, 256),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = hex('#3A3A42'),
		CanvasSize = UDim2.new(),
		ZIndex = 5,
	},
	main
)

local sideMode = "left"

local function layoutSections(anim)
	if sideMode ~= "left" then
		local at = sideMode == "mini" and 6 or 0

		for _, sec in ipairs(sections) do
			sec.head.Visible = false
			if sec.line then
				sec.line.Visible = false
			end

			for _, sb in ipairs(sec.subs) do
				local tw = sb.name == "" and 0
					or game:GetService("TextService"):GetTextSize(sb.name, 12, BOLD, Vector2.new(400, 50)).X
				local pos = sideMode == "mini" and UDim2.fromOffset(7, at) or UDim2.fromOffset(at, 4)
				local size = sideMode == "mini" and UDim2.fromOffset(36, 34) or UDim2.fromOffset(tw + 46, 30)
				sb.btn.Visible = true
				tween(sb.btn, anim and .35 or 0, { Position = pos, Size = size })
				tween(sb.icon, anim and .25 or 0, {
					ImageTransparency = 0,
					Position = sideMode == "mini" and UDim2.fromOffset(10, 9) or UDim2.fromOffset(10, 7),
				})
				tween(sb.tx, anim and .25 or 0, { TextTransparency = sideMode == "mini" and 1 or 0 })
				sb.tx.Size = UDim2.fromOffset(sideMode == "mini" and 0 or tw + 4, 30)
				at = at + (sideMode == "mini" and 38 or tw + 52)
			end
		end

		sideScroll.CanvasSize = sideMode == "mini" and UDim2.fromOffset(0, at + 4) or UDim2.fromOffset(at, 0)
		return
	end

	local y = 6

	for _, sec in ipairs(sections) do
		if anim then
			tween(sec.head, .35, { Position = UDim2.fromOffset(10, y) })
		else
			sec.head.Position = UDim2.fromOffset(10, y)
		end

		for i, sb in ipairs(sec.subs) do
			local targetPos = sec.open and UDim2.fromOffset(26, y + i * 28) or UDim2.fromOffset(26, y + 32)
			local targetSize = UDim2.fromOffset(SIDE - 36, sec.open and 26 or 0)

			if anim then
				tween(sb.btn, .35, { Position = targetPos, Size = targetSize })
				tween(sb.icon, .25, { ImageTransparency = sec.open and 0 or 1 })
				tween(sb.tx, .25, { TextTransparency = sec.open and 0 or 1 })
			else
				sb.btn.Position = targetPos
				sb.btn.Size = targetSize
				sb.icon.ImageTransparency = sec.open and 0 or 1
				sb.tx.TextTransparency = sec.open and 0 or 1
			end
		end

		if sec.line then
			local lh = sec.open and (#sec.subs * 28 - 2) or 0
			if sec.open then
				sec.line.Visible = true
			end

			if anim then
				tween(sec.line, .35, {
					Position = UDim2.fromOffset(17, y + 34),
					Size = UDim2.fromOffset(1, lh),
				})
			else
				sec.line.Position = UDim2.fromOffset(17, y + 34)
				sec.line.Size = UDim2.fromOffset(1, lh)
				sec.line.Visible = sec.open
			end

			if anim and not sec.open then
				local gen = sec.gen

				task.delay(.36, function()
					if sec.gen == gen and not sec.open then
						sec.line.Visible = false
					end
				end)
			end
		end

		y = y + 32 + (sec.open and #sec.subs * 28 or 0)
	end

	sideScroll.CanvasSize = UDim2.fromOffset(0, y + 4)
end

local function setSection(sec, open)
	if sec.open == open then
		return
	end
	sec.open = open
	sec.gen = (sec.gen or 0) + 1
	local gen = sec.gen

	tween(
		sec.chev,
		.35,
		{ Rotation = open and 180 or 0 },
		Enum.EasingStyle.Sine,
		Enum.EasingDirection.InOut
	)

	if open then
		for _, sb in ipairs(sec.subs) do
			sb.btn.Visible = true
			sb.btn.Size = UDim2.fromOffset(SIDE - 36, 0)
			sb.icon.ImageTransparency = 1
			sb.tx.TextTransparency = 1
		end
	else
		for _, sb in ipairs(sec.subs) do
			sb.btn.Visible = true
		end
	end

	layoutSections(true)

	if not open then
		task.delay(.36, function()
			if sec.gen == gen and not sec.open then
				for _, sb in ipairs(sec.subs) do
					sb.btn.Visible = false
				end
			end
		end)
	end
end

local pageTitle = text(content, "", UDim2.fromOffset(18, 14), UDim2.fromOffset(200, 22), 16)
pageTitle.ZIndex = 20
local pages = {}
local currentPage = nil
local indicator = box(sideScroll, 18, 0, 6, 6, hex("#FFFFFE"), 3)
indicator.ZIndex = 12
indicator.Visible = false
local activeBtn

local function moveIndicator(anim)
	if not activeBtn then
		return
	end
	indicator.Visible = activeBtn.Visible and sideMode == "left"
	local pos = UDim2.fromOffset(26 + (SIDE - 36) - 16, activeBtn.Position.Y.Offset + 12)

	if anim then
		tween(indicator, .3, { Position = pos })
	else
		indicator.Position = pos
	end
end

local onOpenPage

local function openPage(nm)
	for _, sec in ipairs(sections) do
		for _, sb in ipairs(sec.subs) do
			if sb.name == nm then
				setSection(sec, true)
			end
		end
	end

	if currentPage == nm then
		return
	end
	currentPage = nm

	for _, sec in ipairs(sections) do
		for _, sb in ipairs(sec.subs) do
			local on = sb.name == nm
			sb.btn:SetAttribute('active', on)
			stopTweens(sb.btn)
			setColor(sb.btn, "BackgroundColor3", on and hex("#26262C") or CARD2)
			sb.btn.BackgroundTransparency = on and 0 or 1
		end
	end

	for _, sec in ipairs(sections) do
		for _, sb in ipairs(sec.subs) do
			if sb.name == nm then
				activeBtn = sb.btn
			end
			if sideMode == "mini" then
				tween(sb.icon, .2, { ImageColor3 = sb.name == nm and LIGHT or GRAY })
			end
		end
	end

	moveIndicator(indicator.Visible)
	local pg = pages[nm]
	if not pg then
		return
	end

	for k, o in pairs(pages) do
		if k ~= nm then
			o.Visible = false
			o.GroupTransparency = 1
		end
	end

	currentPage = nm
	if onOpenPage then
		onOpenPage(nm)
	end
	pg.Visible = true
	pg.GroupTransparency = 1
	pg.Position = UDim2.fromOffset(10, 20)
	tween(pg, .45, { Position = UDim2.fromOffset(10, 6), GroupTransparency = 0 })
	pageTitle.Visible = false
	pageTitle.Text = nm
	pageTitle.Position = UDim2.fromOffset(18, 22)
	pageTitle.TextTransparency = 1
	tween(pageTitle, .4, { Position = UDim2.fromOffset(18, 14), TextTransparency = 0 })
end

local categoryMap = {}

local function createSidebarSection(name)
	name = tostring(name or "Menu")
	local key = string.lower(name)
	if categoryMap[key] then
		return categoryMap[key]
	end

	local head = make(
		"TextButton",
		{
			Text = "",
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.fromOffset(SIDE - 20, 32),
			BackgroundColor3 = CARD2,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			ZIndex = 6,
		},
		sideScroll
	)

	round(head, 8)
	local lb = text(head, name, UDim2.fromOffset(12, 0), UDim2.new(1, -48, 1, 0), 12)
	local chev = lucideIcon(head, "chevron-down", SIDE - 44, 9, 14, DIM)
	chev.Rotation = 180

	local sec = {
		head = head,
		label = lb,
		chev = chev,
		subs = {},
		open = true,
		name = name,
		gen = 0,
	}

	categoryMap[key] = sec
	sections[#sections + 1] = sec
	head.MouseEnter:Connect(function()
		tween(head, .2, { BackgroundTransparency = 0 })
	end)
	head.MouseLeave:Connect(function()
		tween(head, .25, { BackgroundTransparency = 1 })
	end)
	head.Activated:Connect(function()
		setSection(sec, not sec.open)
	end)
	layoutSections(false)
	return sec
end

local function addPage(nm, iconName, categoryName)
	nm = tostring(nm or "Page")
	if pages[nm] then
		return pages[nm]
	end
	local sec = createSidebarSection(categoryName or "Menu")

	local sub = make(
		"TextButton",
		{
			Text = "",
			Position = UDim2.fromOffset(26, 52),
			Size = UDim2.fromOffset(SIDE - 36, 26),
			BackgroundColor3 = CARD2,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			ZIndex = 9,
			Visible = sec.open,
		},
		sideScroll
	)

	round(sub, 8)
	local ic = lucideIcon(sub, iconName or "circle", 8, 5, 15, GRAY)
	local tx = text(sub, nm, UDim2.fromOffset(30, 0), UDim2.fromOffset(80, 26), 12)
	tx.ZIndex = 10
	ic.ZIndex = 10

	sub.MouseEnter:Connect(function()
		if not sub:GetAttribute('active') then
			tween(sub, .2, { BackgroundColor3 = CARD2, BackgroundTransparency = 0 })
		end
		tween(ic, .2, { ImageColor3 = LIGHT })
	end)

	sub.MouseLeave:Connect(function()
		if not sub:GetAttribute('active') then
			tween(sub, .25, { BackgroundTransparency = 1 })
		end
		tween(ic, .25, { ImageColor3 = GRAY })
	end)

	sec.subs[#sec.subs + 1] = { btn = sub, icon = ic, tx = tx, name = nm }

	local function follow()
		if activeBtn == sub then
			moveIndicator(false)
		end
	end

	sub:GetPropertyChangedSignal("Position"):Connect(follow)
	sub:GetPropertyChangedSignal("Visible"):Connect(follow)
	sub.Activated:Connect(function()
		openPage(nm)
	end)

	pages[nm] = make(
		"CanvasGroup",
		{
			GroupTransparency = 0,
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.new(1, -20, 1, -12),
			BackgroundColor3 = hex("#141418"),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 10,
		},
		content
	)

	layoutSections(false)
	if not currentPage then
		openPage(nm)
	end
	return pages[nm]
end

fadeLine(main, 14, 346, 632, 1, false)
local verPill = box(main, 0, 0, 44, 18, hex("#0E2E1B"), 9)
verPill.AnchorPoint = Vector2.new(.5, 0)
verPill.Position = UDim2.new(.5, 0, 1, -32)
verPill.ZIndex = 22
stroke(verPill, GREEN, 1)

local verTx = text(
	verPill,
	"V1.0.0",
	UDim2.fromOffset(0, 0),
	UDim2.fromScale(1, 1),
	10,
	GREEN,
	Enum.TextXAlignment.Center
)

verTx.ZIndex = 23

local clockPill = box(main, 0, 0, 66, 20, hex("#101013"), 10)
clockPill.AnchorPoint = Vector2.new(1, 0)
clockPill.Position = UDim2.new(1, -24, 1, -33)
stroke(clockPill, hex("#3A3A3E"), 1)
lucideIcon(clockPill, "clock", 8, 4, 12, GRAY)
local clockText = text(clockPill, os.date("%H:%M"), UDim2.fromOffset(25, 0), UDim2.fromOffset(34, 20), 11, GRAY)

task.spawn(function()
	while gui.Parent do
		clockText.Text = os.date("%H:%M")
		task.wait(1)
	end
end)

local avatar = make(
	"ImageLabel",
	{
		Position = UDim2.fromOffset(12, 353),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = CARD,
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150",
		ZIndex = 6,
	},
	main
)

round(avatar, 14)
stroke(avatar)
local dotOnline = box(main, 33, 375, 9, 9, GREEN, 5)
dotOnline.ZIndex = 7
stroke(dotOnline, hex("#050506"), 2)
local nameText = text(main, player.DisplayName, UDim2.fromOffset(49, 352), UDim2.fromOffset(95, 15), 12)
nameText.TextTruncate = Enum.TextTruncate.AtEnd
local userText = text(main, PLAN, UDim2.fromOffset(49, 368), UDim2.fromOffset(95, 13), 11, DIM)
userText.TextTruncate = Enum.TextTruncate.AtEnd

local searchBg = make(
	"Frame",
	{
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -68, 0, 5),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = hex("#0B0B0D"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 8,
	},
	top
)

round(searchBg, 8)

local searchBtn = make(
	"TextButton",
	{
		Text = "",
		Size = UDim2.fromOffset(30, 30),
		BackgroundTransparency = 1,
		ZIndex = 10,
	},
	searchBg
)

local searchIcon = lucideIcon(searchBtn, "search", 15, 15, 16, GRAY)
searchIcon.AnchorPoint = Vector2.new(.5, .5)
searchIcon.ZIndex = 11
local iconScale = make("UIScale", {}, searchIcon)
local searchStroke = stroke(searchBg, hex("#2A2A2E"))
searchStroke.Transparency = 1

local searchBox = make(
	"TextBox",
	{
		Position = UDim2.fromOffset(25, 0),
		Size = UDim2.new(1, -29, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = LIGHT,
		PlaceholderText = "Search...",
		PlaceholderColor3 = DIM,
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
		TextTransparency = 1,
		ZIndex = 9,
	},
	searchBg
)

local results = make(
	"ScrollingFrame",
	{
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -68, 0, 42),
		Size = UDim2.fromOffset(230, 0),
		BackgroundColor3 = hex("#0B0B0D"),
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		CanvasSize = UDim2.new(),
		Visible = false,
		ZIndex = 40,
	},
	main
)

round(results, 8)
stroke(results)
local searchOpen = false
local searchGen, resultGen = 0, 0

local function showResults(height)
	resultGen = resultGen + 1
	local g = resultGen

	if height > 0 then
		if not results.Visible then
			results.Size = UDim2.fromOffset(230, 0)
			results.Position = UDim2.new(1, -68, 0, 34)
			results.BackgroundTransparency = 1
		end

		results.Visible = true

		tween(
			results,
			.3,
			{
				Size = UDim2.fromOffset(230, height),
				Position = UDim2.new(1, -68, 0, 42),
				BackgroundTransparency = 0,
			},
			Enum.EasingStyle.Back
		)
	elseif results.Visible then
		tween(
			results,
			.2,
			{
				Size = UDim2.fromOffset(230, 0),
				Position = UDim2.new(1, -68, 0, 34),
				BackgroundTransparency = 1,
			},
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In
		)

		task.delay(.21, function()
			if g == resultGen then
				results.Visible = false
			end
		end)
	end
end

local searchPath, searchGo, setSearch

local function renderResults()
	if not searchOpen then
		return
	end

	for _, o in ipairs(results:GetChildren()) do
		if o:IsA("TextButton") then
			for _, d in ipairs(o:GetDescendants()) do
				stopTweens(d)
				forget(d)
			end
			stopTweens(o)
			forget(o)
			o:Destroy()
		end
	end

	local q = string.lower(searchBox.Text)
	local n = 0

	local function add(label, path, go)
		if n >= 40 or q == "" or not string.find(string.lower(label), q, 1, true) then
			return
		end

		local row = make(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				Position = UDim2.fromOffset(4, 4 + n * 42),
				Size = UDim2.new(1, -8, 0, 40),
				BackgroundColor3 = CARD,
				BorderSizePixel = 0,
				ZIndex = 41,
			},
			results
		)

		round(row, 6)
		local t1 = text(row, label, UDim2.fromOffset(9, 5), UDim2.new(1, -16, 0, 16), 12, LIGHT)
		t1.ZIndex = 42
		t1.TextTruncate = Enum.TextTruncate.AtEnd
		local t2 = text(row, path, UDim2.fromOffset(9, 21), UDim2.new(1, -16, 0, 13), 10, DIM)
		t2.ZIndex = 42
		t2.TextTruncate = Enum.TextTruncate.AtEnd

		row.BackgroundTransparency = 1
		t1.TextTransparency = 1
		t2.TextTransparency = 1

		task.delay(math.min(n, 8) * .04, function()
			if row.Parent then
				tween(row, .25, { BackgroundTransparency = 0 })
				tween(t1, .25, { TextTransparency = 0 })
				tween(t2, .25, { TextTransparency = 0 })
			end
		end)

		n = n + 1
		row.Activated:Connect(function()
			setSearch(false)
			go()
		end)
	end

	for _, sec in ipairs(sections) do
		for _, sb in ipairs(sec.subs) do
			add(sb.name, "Tab", function()
				openPage(sb.name)
			end)
		end
	end

	for _, f in ipairs(features) do
		if f.el.visible then
			local path = searchPath(f.el)
			add(f.label, path .. " -> " .. f.label, function()
				searchGo(f.el)
			end)

			if f.el.searchItems then
				for _, item in ipairs(f.el.searchItems()) do
					add(item, path .. " -> " .. f.label .. " -> " .. item, function()
						searchGo(f.el, item)
					end)
				end
			end
		end
	end

	showResults(n > 0 and math.min(n * 42 + 6, 174) or 0)
	results.CanvasSize = UDim2.fromOffset(0, n * 42 + 6)
	results.CanvasPosition = Vector2.new()
end

function setSearch(open)
	if open == searchOpen then
		return
	end
	searchOpen = open
	searchGen = searchGen + 1
	local g = searchGen

	local hideInfo = open and main.Size.X.Offset < 620

	if hideInfo then
		tween(gameText, .15, { TextTransparency = 1 })
		tween(dcBtn, .15, { TextTransparency = 1 })

		task.delay(.16, function()
			if g == searchGen then
				info.Visible = false
			end
		end)
	else
		info.Visible = true
		tween(gameText, .3, { TextTransparency = 0 })
		tween(dcBtn, .3, { TextTransparency = 0 })
	end

	iconScale.Scale = .6
	tween(iconScale, .4, { Scale = 1 }, Enum.EasingStyle.Back)
	searchIcon.Rotation = open and -90 or 90
	tween(searchIcon, .4, { Rotation = 0, ImageColor3 = open and LIGHT or GRAY }, Enum.EasingStyle.Back)

	if open then
		searchBox.Visible = true

		tween(
			searchBg,
			.45,
			{
				Size = UDim2.fromOffset(125, 24),
				Position = UDim2.new(1, -70, 0, 8),
				BackgroundTransparency = 0,
			},
			Enum.EasingStyle.Back
		)

		tween(
			searchIcon,
			.45,
			{ Position = UDim2.fromOffset(13, 12), Size = UDim2.fromOffset(12, 12) },
			Enum.EasingStyle.Back
		)

		tween(searchStroke, .35, { Transparency = 0 })
		tween(searchBox, .35, { TextTransparency = 0 })

		task.delay(.1, function()
			if g == searchGen then
				searchBox:CaptureFocus()
			end
		end)
	else
		searchBox:ReleaseFocus()
		showResults(0)
		tween(searchBox, .15, { TextTransparency = 1 })
		tween(searchStroke, .25, { Transparency = 1 })

		tween(
			searchBg,
			.35,
			{
				Size = UDim2.fromOffset(30, 30),
				Position = UDim2.new(1, -68, 0, 5),
				BackgroundTransparency = 1,
			},
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.InOut
		)

		tween(searchIcon, .35, { Position = UDim2.fromOffset(15, 15), Size = UDim2.fromOffset(16, 16) })

		task.delay(.36, function()
			if g == searchGen then
				searchBox.Text = ""
				searchBox.Visible = false
			end
		end)
	end
end

searchBtn.Activated:Connect(function()
	setSearch(not searchOpen)
end)
searchBox:GetPropertyChangedSignal("Text"):Connect(renderResults)

searchBox.FocusLost:Connect(function()
	if searchBox.Text == "" then
		task.delay(.15, function()
			if searchBox.Text == "" and not searchBox:IsFocused() then
				setSearch(false)
			end
		end)
	end
end)

local searchConn = UIS.InputBegan:Connect(function(input)
	if not searchOpen then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local q = input.Position

	local function inside(o)
		local a, z = o.AbsolutePosition, o.AbsoluteSize
		return q.X >= a.X and q.X <= a.X + z.X and q.Y >= a.Y and q.Y <= a.Y + z.Y
	end

	if not inside(searchBg) and not (results.Visible and inside(results)) then
		setSearch(false)
	end
end)

gui.Destroying:Connect(function()
	searchConn:Disconnect()
end)
minBtn.Activated:Connect(function()
	setSearch(false)
end)
closeBtn.Activated:Connect(function()
	setSearch(false)
end)

local openBtn = make(
	"ImageButton",
	{
		ZIndex = 200,
		Position = UDim2.new(0, 19, .506, 0),
		Size = UDim2.fromOffset(58, 58),
		BackgroundColor3 = hex("#0A0A0C"),
		AutoButtonColor = false,
		Image = LOGO,
		ScaleType = Enum.ScaleType.Crop,
	},
	gui
)

round(openBtn, 14)
local obStroke = stroke(openBtn)
obStroke.LineJoinMode = Enum.LineJoinMode.Round
local openScale = make("UIScale", { Scale = 1 }, openBtn)
mainPos = main.Position
local Lighting = game:GetService("Lighting")
local oldBlur = Lighting:FindFirstChild("VyrexBlur")
if oldBlur then
	oldBlur:Destroy()
end
local blur = make("BlurEffect", { Name = "VyrexBlur", Size = 0, Enabled = false }, Lighting)

gui.Destroying:Connect(function()
	if blur then
		blur:Destroy()
	end
end)

local function setBlur(on)
	blur.Enabled = true
	local tw = tween(blur, on and .45 or .3, { Size = on and 14 or 0 })

	if not on then
		tw.Completed:Connect(function(st)
			if st == Enum.PlaybackState.Completed and blur.Size == 0 then
				blur.Enabled = false
			end
		end)
	end
end

local showGen = 0

local function show(vis)
	shown = vis
	showGen = showGen + 1
	local g = showGen
	setBlur(vis)

	if vis then
		main.Visible = true
		scale.Scale = base * .96
		main.Position = UDim2.new(mainPos.X.Scale, mainPos.X.Offset, mainPos.Y.Scale, mainPos.Y.Offset + 44)
		tween(scale, .55, { Scale = base })
		tween(main, .55, { Position = mainPos })
	else
		local tw = tween(scale, .35, { Scale = base * .96 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)

		tween(
			main,
			.35,
			{
				Position = UDim2.new(mainPos.X.Scale, mainPos.X.Offset, mainPos.Y.Scale, mainPos.Y.Offset + 44),
			},
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.In
		)

		tw.Completed:Connect(function(st)
			if st == Enum.PlaybackState.Completed and g == showGen then
				main.Visible = false
				main.Position = mainPos
			end
		end)

		return tw
	end
end

setBlur(true)

local function minimize()
	if shown then
		show(false)
	end
end

minBtn.Activated:Connect(minimize)

local function sameDrag(began, input)
	return input == began or (began.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseMovement)
end

local opening = false
local obDrag, obMoved, obStart, obPos, obInput = false, false
local obChanged, obEnded

openBtn.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	obDrag = true
	obMoved = false
	obStart = input.Position
	obInput = input
	local vp0 = workspace.CurrentCamera.ViewportSize
	obPos = Vector2.new(
		vp0.X * openBtn.Position.X.Scale + openBtn.Position.X.Offset,
		vp0.Y * openBtn.Position.Y.Scale + openBtn.Position.Y.Offset
	)
end)

obChanged = UIS.InputChanged:Connect(function(input)
	if not obDrag or not obInput or not sameDrag(obInput, input) then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local d = input.Position - obStart
	if d.Magnitude > 7 then
		obMoved = true
	end
	if not obMoved then
		return
	end
	local vp = gui.AbsoluteSize
	local x = math.clamp(obPos.X + d.X, 4, vp.X - 62)
	local y = math.clamp(obPos.Y + d.Y, 4, vp.Y - 62)
	openBtn.Position = UDim2.fromOffset(x, y)
end)

obEnded = UIS.InputEnded:Connect(function(input)
	if input == obInput then
		obInput = nil

		if obDrag then
			task.delay(.05, function()
				obDrag = false
			end)
		end
	end
end)

gui.Destroying:Connect(function()
	if obChanged then
		obChanged:Disconnect()
	end
	if obEnded then
		obEnded:Disconnect()
	end
end)

openBtn.Activated:Connect(function()
	if obMoved then
		obMoved = false
		return
	end
	openScale.Scale = .82
	tween(openScale, .35, { Scale = 1 }, Enum.EasingStyle.Back)
	setSearch(false)

	if shown then
		show(false)
	else
		show(true)
	end
end)

local statHook

do
	local RunService = game:GetService("RunService")
	local Stats = game:GetService("Stats")

	local pill = make(
		"TextButton",
		{
			Text = "",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(.5, 0),
			Position = UDim2.new(.075, 0, .175, 0),
			Size = UDim2.fromOffset(116, 23),
			BackgroundColor3 = hex("#0C0C0E"),
			BorderSizePixel = 0,
			ZIndex = 200,
		},
		gui
	)

	round(pill, 7)

	local rim = stroke(pill, Color3.new(1, 1, 1), 1.2)

	gradient(rim, 90, {
		ColorSequenceKeypoint.new(0, hex("#D5DAE3")),
		ColorSequenceKeypoint.new(.18, hex("#55565E")),
		ColorSequenceKeypoint.new(.5, hex("#222226")),
		ColorSequenceKeypoint.new(1, hex("#303036")),
	})

	lucideIcon(pill, "gauge", 9, 6, 11, GRAY)
	local fpsText = text(pill, "--", UDim2.fromOffset(24, 0), UDim2.fromOffset(22, 23), 10, GREEN)
	box(pill, 49, 6, 1, 11, hex("#3A3A3E"))
	lucideIcon(pill, "wifi", 55, 6, 11, GRAY)
	local pingText = text(pill, "-- ms", UDim2.fromOffset(71, 0), UDim2.fromOffset(42, 23), 10, GREEN)

	for _, o in ipairs(pill:GetDescendants()) do
		if o:IsA("GuiObject") then
			o.ZIndex = 201
		end
	end

	local input0, start, startPos

	connect(pill.InputBegan, function(i)
		if isPress(i) then
			input0, start, startPos = i, i.Position, pill.Position
		end
	end)

	connect(UIS.InputChanged, function(i)
		if not input0 then
			return
		end
		if i ~= input0 and not (input0.UserInputType == Enum.UserInputType.MouseButton1
			and i.UserInputType == Enum.UserInputType.MouseMovement) then
			return
		end
		local d, v = i.Position - start, gui.AbsoluteSize
		local x = v.X * startPos.X.Scale + startPos.X.Offset + d.X
		local y = v.Y * startPos.Y.Scale + startPos.Y.Offset + d.Y
		pill.Position = UDim2.fromOffset(math.clamp(x, 58, math.max(58, v.X - 58)), math.clamp(y, 0, math.max(0, v.Y - 23)))
	end)

	connect(UIS.InputEnded, function(i)
		if i == input0 then
			input0 = nil
		end
	end)

	local frames, last = 0, os.clock()

	connect(RunService.RenderStepped, function()
		frames = frames + 1
		local now = os.clock()
		if now - last < .5 then
			return
		end
		fpsText.Text = tostring(math.floor(frames / (now - last) + .5))
		local ok, ping = pcall(function()
			return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		pingText.Text = ok and math.floor(ping + .5) .. " ms" or "-- ms"
		if statHook then
			statHook(math.floor(frames / (now - last) + .5), ok and math.floor(ping + .5) or 0)
		end
		frames, last = 0, now
	end)
end

local popupOpen = false

local function popup(opts)
	if popupOpen then
		return false
	end
	popupOpen = true

	local bodyH = math.clamp(
		math.ceil(game:GetService("TextService"):GetTextSize(tostring(opts.content or ""), 12, BOLD, Vector2.new(236, 500)).Y) + 2,
		32,
		96
	)

	local H = 196 + bodyH - 32 + (opts.input and 44 or 0)
	local inputBox
	local RINGBG, RING, ICON = hex("#2A1216"), hex("#E5484D"), hex("#FF6B70")
	if opts.silver then
		RINGBG, RING, ICON = hex("#1E1E22"), hex("#9E9EA6"), hex("#F5F5F8")
	end

	local dim = make(
		"TextButton",
		{
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = hex("#050507"),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 50,
		},
		main
	)

	round(dim, 14)
	tween(dim, .25, { BackgroundTransparency = .45 })

	local glow = make(
		"Frame",
		{
			AnchorPoint = Vector2.new(.5, .5),
			Position = UDim2.fromScale(.5, .56),
			Size = UDim2.fromOffset(316, H + 16),
			BackgroundColor3 = RING,
			BackgroundTransparency = .92,
			BorderSizePixel = 0,
			ZIndex = 50,
		},
		dim
	)

	round(glow, 24)

	local card = make(
		"Frame",
		{
			AnchorPoint = Vector2.new(.5, .5),
			Position = UDim2.fromScale(.5, .56),
			Size = UDim2.fromOffset(300, H),
			BackgroundColor3 = hex("#141418"),
			BackgroundTransparency = .04,
			BorderSizePixel = 0,
			ZIndex = 51,
		},
		dim
	)

	round(card, 14)

	tween(
		glow,
		.32,
		{ Position = UDim2.fromScale(.5, .5) },
		Enum.EasingStyle.Quint,
		Enum.EasingDirection.Out
	)

	local cs = stroke(card, hex("#3A3A44"), 1)
	cs.Transparency = .35

	local grad2 = make(
		"UIGradient",
		{
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, hex("#2A2A32")),
				ColorSequenceKeypoint.new(1, hex("#101014")),
			}),
			Rotation = 90,
		},
		card
	)

	local sc = make("UIScale", { Scale = .88 }, card)

	tween(
		card,
		.32,
		{ Position = UDim2.fromScale(.5, .5) },
		Enum.EasingStyle.Quint,
		Enum.EasingDirection.Out
	)

	tween(sc, .32, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local ring = box(card, 126, 18, 48, 48, RINGBG, 24)
	ring.ZIndex = 52
	local ringStroke = stroke(ring, RING, 1)
	ringStroke.Transparency = .45
	local picon = lucideIcon(card, opts.icon or "power", 138, 30, 24, ICON)
	picon.ZIndex = 53
	local ttl = text(card, opts.title or "", UDim2.fromOffset(24, 76), UDim2.fromOffset(252, 24), 16, LIGHT)
	ttl.ZIndex = 53
	ttl.TextXAlignment = Enum.TextXAlignment.Center

	local body = text(
		card,
		opts.content or "",
		UDim2.fromOffset(32, 100),
		UDim2.fromOffset(236, bodyH),
		12,
		opts.silver and GRAY or DIM
	)

	body.ZIndex = 53
	body.TextWrapped = true
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextXAlignment = Enum.TextXAlignment.Center
	body.Font = Enum.Font.GothamBold

	task.spawn(function()
		while dim.Parent do
			tween(ring, .7, { BackgroundTransparency = .35 })
			task.wait(.75)
			if not dim.Parent then
				break
			end
			tween(ring, .7, { BackgroundTransparency = 0 })
			task.wait(.75)
		end
	end)

	if opts.input then
		local f = box(card, 20, 104 + bodyH, 260, 34, hex("#0B0B0E"), 9)
		f.ZIndex = 52
		stroke(f, hex("#3A3A3E"), 1)

		inputBox = make(
			"TextBox",
			{
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -24, 1, 0),
				BackgroundTransparency = 1,
				Font = BOLD,
				TextSize = 12,
				TextColor3 = LIGHT,
				PlaceholderText = opts.input.placeholder or "Type here...",
				PlaceholderColor3 = DIM,
				Text = tostring(opts.input.default or ""),
				ClearTextOnFocus = false,
				ClipsDescendants = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 53,
			},
			f
		)
	end

	local closed = false

	local function closePopup()
		if closed then
			return false
		end
		closed = true
		popupOpen = false
		tween(dim, .2, { BackgroundTransparency = 1 })

		tween(
			card,
			.24,
			{ Position = UDim2.fromScale(.5, .56) },
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.In
		)

		tween(
			glow,
			.24,
			{ Position = UDim2.fromScale(.5, .56) },
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.In
		)

		tween(sc, .24, { Scale = .9 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		task.delay(.26, function()
			dim:Destroy()
		end)
	end

	local options = opts.options or { { text = "OK" } }
	local bw = math.floor((300 - 40 - (#options - 1) * 10) / #options)

	for i, opt in ipairs(options) do
		local danger = opt.style == "danger"
		local silver = opt.style == "silver"
		local BG = danger and hex("#E5484D") or silver and hex("#D5DAE3") or hex("#23232B")
		local HOVER = danger and hex("#F0565B") or silver and hex("#F5F5F8") or hex("#282830")

		local b = make(
			"TextButton",
			{
				Text = opt.text or "OK",
				Position = UDim2.fromOffset(20 + (i - 1) * (bw + 10), H - 54),
				Size = UDim2.fromOffset(bw, 38),
				BackgroundColor3 = BG,
				BackgroundTransparency = (danger or silver) and 0 or .15,
				TextColor3 = silver and hex("#0B0B0E") or LIGHT,
				Font = BOLD,
				TextSize = 13,
				AutoButtonColor = false,
				BorderSizePixel = 0,
				ZIndex = 53,
				Active = true,
			},
			card
		)

		round(b, 12)
		if not danger then
			local bs = stroke(b, hex("#34343E"), 1)
			bs.Transparency = .4
		end
		local bsc = make("UIScale", { Scale = 1 }, b)
		b.MouseEnter:Connect(function()
			tween(b, .15, { BackgroundColor3 = HOVER })
		end)
		b.MouseLeave:Connect(function()
			tween(b, .2, { BackgroundColor3 = BG })
			tween(bsc, .15, { Scale = 1 })
		end)
		b.MouseButton1Down:Connect(function()
			tween(bsc, .1, { Scale = .96 })
		end)
		b.MouseButton1Up:Connect(function()
			tween(bsc, .15, { Scale = 1 })
		end)

		b.Activated:Connect(function()
			if closePopup() == false then
				return
			end
			if opt.callback then
				opt.callback(inputBox and inputBox.Text)
			end
		end)
	end
end

closeBtn.Activated:Connect(function()
	popup({
		title = "Close XYRO?",
		content = "The script will close completely. You will need to execute it again to reopen.",
		options = {
			{ text = "Cancel" },
			{
				text = "Close",
				style = "danger",
				callback = function()
					local tw = show(false)
					if tw then
						tw.Completed:Wait()
					end
					gui:Destroy()
				end,
			},
		},
	})
end)

local window
local snapEdge, lockPos = false, false
local dragging = false
local dragInput
local dragStart, startCenter

local dragHandle = make(
	"TextButton",
	{
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0, .5),
		Position = UDim2.new(1, 2, .5, 0),
		Size = UDim2.fromOffset(28, 150),
		BackgroundTransparency = 1,
		ZIndex = 60,
	},
	main
)

local dragLine = make(
	"Frame",
	{
		AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.fromScale(.5, .5),
		Size = UDim2.fromOffset(5, 100),
		BackgroundColor3 = hex("#F5F5F8"),
		BackgroundTransparency = .55,
		BorderSizePixel = 0,
		ZIndex = 61,
	},
	dragHandle
)

round(dragLine, 3)

local function clampPos(x, y)
	local v = gui.AbsoluteSize
	local halfW = main.Size.X.Offset * base / 2
	local minX = -v.X / 2 - halfW
	local maxX = math.max(minX, v.X / 2 - halfW - 30 * base)
	return math.clamp(x, minX, maxX), math.clamp(y, -v.Y / 2, math.max(-v.Y / 2, v.Y / 2 - 40))
end

dragHandle.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if lockPos or dragging or maximized then
		return
	end
	dragging = true
	dragInput = input
	dragStart = input.Position
	stopTweens(main)
	mainPos = main.Position
	startCenter = main.Position
	tween(dragLine, .15, { BackgroundTransparency = 0, Size = UDim2.fromOffset(6, 120) })
end)

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	task.defer(function()
		if not gui.Parent then
			return
		end

		if maximized then
			if window and window.Refit then
				window.Refit()
			end
			return
		end

		local x, y = clampPos(mainPos.X.Offset, mainPos.Y.Offset)
		mainPos = UDim2.new(.5, x, .5, y)
		main.Position = mainPos
	end)
end)

local c1 = UIS.InputChanged:Connect(function(input)
	if not dragging or not dragInput or not sameDrag(dragInput, input) then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local delta = input.Position - dragStart
	local x, y = clampPos(startCenter.X.Offset + delta.X, startCenter.Y.Offset + delta.Y)
	main.Position = UDim2.new(0.5, x, 0.5, y)
	mainPos = main.Position
end)

local c2 = UIS.InputEnded:Connect(function(input)
	if input == dragInput then
		dragging = false
		dragInput = nil
		tween(dragLine, .2, { BackgroundTransparency = .55, Size = UDim2.fromOffset(5, 100) })
	end
end)

local c3 = UIS.WindowFocusReleased:Connect(function()
	if dragging then
		dragging = false
		dragInput = nil
		tween(dragLine, .2, { BackgroundTransparency = .55, Size = UDim2.fromOffset(5, 100) })
	end
end)

gui.Destroying:Connect(function()
	c1:Disconnect()
	c2:Disconnect()
	c3:Disconnect()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	if cameraChangedConn then
		cameraChangedConn:Disconnect()
		cameraChangedConn = nil
	end
	for c in pairs(liveConns) do
		c:Disconnect()
	end
	table.clear(liveConns)
	for _, fn in ipairs(window and window.destroyList and window.destroyList() or {}) do
		pcall(fn)
	end
	for o in pairs(activeTweens) do
		stopTweens(o)
	end
	table.clear(activeTweens)
	table.clear(colorOf)
	table.clear(glassList)
end)

window = {
	Popup = function(self, opts)
		popup(opts or self)
	end,
}

window.AddPage = function(self, nm, iconName, categoryName)
	return addPage(nm, iconName, categoryName)
end
window.CreateSidebarSection = function(self, name)
	return createSidebarSection(name)
end

window.Internal = {
	UIS = UIS,
	gui = gui,
	make = make,
	round = round,
	stroke = stroke,
	hex = hex,
	tween = tween,
	text = text,
	box = box,
	gradient = gradient,
	lucideIcon = lucideIcon,
	features = features,
	connect = connect,
	isPress = isPress,
	BORDER = BORDER,
	CARD = CARD,
	LIGHT = LIGHT,
	GRAY = GRAY,
	DIM = DIM,
	GREEN = GREEN,
	BOLD = BOLD,
	pages = pages,
}

local X = {
	flags = {},
	panes = {},
	binds = {},
	statListeners = {},
	stats = { fps = 0, ping = 0 },
	planListeners = {},
}

X.openPage = openPage
X.current = function()
	return currentPage
end
X.show = show
local sideW = SIDE
X.pageWidth = function()
	return main.Size.X.Offset - (sideMode == "topbar" and 0 or sideW + 1) - 20 - 10
end

X.setSidebar = function(m)
	if m == sideMode then
		return
	end
	sideMode = m
	sideW = m == "mini" and 50 or SIDE
	if not X.sideSize then
		X.sideSize = sideScroll.Size
		X.lineSize = vLine.Size
	end
	local topbar = m == "topbar"
	vLine.Visible = not topbar
	vLine.Position = UDim2.fromOffset(sideW, 40)
	vLine.Size = m == "mini" and UDim2.new(0, 1, 1, -88) or X.lineSize
	sideScroll.ScrollingDirection = topbar and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y
	sideScroll.ScrollBarThickness = topbar and 0 or 3
	sideScroll.CanvasPosition = Vector2.new()
	sideScroll.Position = topbar and UDim2.fromOffset(12, 43) or UDim2.fromOffset(0, 44)
	sideScroll.Size = topbar and UDim2.new(1, -24, 0, 38) or UDim2.new(0, sideW, 1, -100)
	content.Position = topbar and UDim2.fromOffset(0, 82) or UDim2.fromOffset(sideW + 1, 41)
	content.Size = topbar and UDim2.new(1, 0, 1, -129) or UDim2.new(1, -sideW - 1, 1, -88)

	if m == "left" then
		for _, sec in ipairs(sections) do
			sec.head.Visible = true

			for _, sb in ipairs(sec.subs) do
				sb.btn.Visible = sec.open
				sb.icon.Position = UDim2.fromOffset(8, 5)
				sb.tx.Size = UDim2.fromOffset(80, 26)
			end
		end
	end

	layoutSections(true)

	task.delay(.36, function()
		if gui.Parent then
			moveIndicator(false)
		end
	end)

	moveIndicator(false)
	X.onResize()
end

;(function()
	local TextService = game:GetService("TextService")
	local ROW, RADIUS, PAD, GAP, TITLE_H = 48, 10, 14, 8, 18
	local FIELD, SILVER, LINE, LINE_HOVER, INK = hex("#0E0E11"), hex("#D5DAE3"), hex("#4A4A52"), hex("#9E9EA6"), hex("#0B0B0E")
	X.ROW, X.RADIUS, X.PAD, X.GAP, X.FIELD, X.SILVER, X.INK = ROW, RADIUS, PAD, GAP, FIELD, SILVER, INK

	X.DANGER = {
		bg = hex("#2A1216"),
		hover = hex("#36171C"),
		press = hex("#431C22"),
		line = hex("#8A2F35"),
		lineHover = hex("#E5484D"),
		title = hex("#FF6B70"),
		desc = hex("#B98A8D"),
	}

	X.NORMAL = {
		bg = CARD,
		hover = CARD2,
		press = hex("#26262C"),
		line = LINE,
		lineHover = LINE_HOVER,
		title = LIGHT,
		desc = GRAY,
	}

	local back, out = Enum.EasingStyle.Back, Enum.EasingDirection.Out

	local sizes, sizeCount = {}, 0

	function X.textSize(str, size, width)
		local key = size .. "|" .. math.floor(width) .. "|" .. str
		local v = sizes[key]
		if v then
			return v
		end
		if sizeCount > 600 then
			sizes = {}
			sizeCount = 0
		end
		v = TextService:GetTextSize(str, size, BOLD, Vector2.new(width, 2000))
		sizes[key] = v
		sizeCount = sizeCount + 1
		return v
	end

	function X.setIcon(img, name)
		local id = ""

		if type(name) == "number" then
			id = "rbxassetid://" .. name
		elseif type(name) == "string" and name ~= "" then
			if string.find(name, "://", 1, true) then
				return X.loadImage(img, name)
			else
				pcall(function()
					local ic = IconsV2 and IconsV2.GetIcon and IconsV2.GetIcon(name)
					if type(ic) == "string" then
						id = ic
					end
				end)
			end
		end

		img.Image = id
	end

	local queue, busy, cache = {}, 0, {}

	local function pump()
		while busy < 3 and #queue > 0 do
			local job = table.remove(queue, 1)
			busy = busy + 1

			task.spawn(function()
				pcall(function()
					local getAsset = getcustomasset or getsynasset
					if not (getAsset and writefile) then
						return
					end

					if not cache[job.url] then
						local data = game:HttpGet(job.url)
						local ext = (string.sub(data, 2, 4) == "PNG" and "png")
							or (string.byte(data, 1) == 255 and string.byte(data, 2) == 216 and "jpg")
						if not ext then
							return
						end

						if makefolder and isfolder then
							if not isfolder("XYRO") then
								makefolder("XYRO")
							end
							if not isfolder("XYRO/images") then
								makefolder("XYRO/images")
							end
						end

						local h = 5381
						for i = 1, #job.url do
							h = (h * 33 + string.byte(job.url, i)) % 4294967296
						end
						local path = "XYRO/images/" .. string.format("%.0f", h) .. "." .. ext
						writefile(path, data)
						cache[job.url] = getAsset(path)
					end

					if job.img.Parent and job.img:GetAttribute("src") == job.url then
						job.img.Image = cache[job.url]
						if job.done then
							job.done()
						end
					end
				end)

				busy = busy - 1
				if gui.Parent then
					pump()
				end
			end)
		end
	end

	function X.loadImage(img, src, done)
		if type(src) == "number" then
			src = "rbxassetid://" .. src
		end
		src = tostring(src or "")
		img:SetAttribute("src", src)

		if string.find(src, "^https?://") then
			img.Image = cache[src] or ""

			if cache[src] then
				if done then
					done()
				end
			else
				queue[#queue + 1] = { img = img, url = src, done = done }
				pump()
			end
		else
			img.Image = src
			if done and src ~= "" then
				done()
			end
		end
	end

	function X.call(title, fn, ...)
		if type(fn) ~= "function" then
			return
		end
		local args = table.pack(...)

		task.spawn(function()
			local ok, err = pcall(function()
				fn(table.unpack(args, 1, args.n))
			end)
			if not ok then
				warn("[XYRO] Callback error (" .. tostring(title) .. "): " .. tostring(err))
			end
		end)
	end

	function X.label(to, str, x, y, w, h, size, color, align)
		local l = text(to, str, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), size, color, align)
		l.ZIndex = 14
		l.TextTruncate = Enum.TextTruncate.AtEnd
		return l
	end

	function X.icon(to, name, x, y, size, color)
		local i = lucideIcon(to, "", x, y, size, color)
		i.ZIndex = 14
		X.setIcon(i, name)
		return i
	end

	function X.raw(o, prop, c)
		if colorOf[o] then
			colorOf[o][prop] = nil
		end
		stopTweens(o)
		o[prop] = c
	end

	function X.frame(to, x, y, w, h, color, r)
		local f = box(to, x, y, w, h, color, r)
		f.ZIndex = 13
		return f
	end

	function X.field(to, x, y, w, h)
		local f = X.frame(to, x, y, w, h, FIELD, 8)
		stroke(f, hex("#2A2A2E"), 1)
		return f
	end

	function X.textbox(to, placeholder, size)
		return make(
			"TextBox",
			{
				Position = UDim2.fromOffset(10, 0),
				Size = UDim2.new(1, -20, 1, 0),
				BackgroundTransparency = 1,
				Font = BOLD,
				TextSize = size or 12,
				TextColor3 = LIGHT,
				PlaceholderText = placeholder or "",
				PlaceholderColor3 = DIM,
				Text = "",
				ClearTextOnFocus = false,
				ClipsDescendants = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 15,
			},
			to
		)
	end

	function X.mini(to, label, iconName, style, fn)
		local s = style == "danger" and X.DANGER or style == "silver" and {
			bg = SILVER,
			hover = hex("#F5F5F8"),
			press = hex("#B8B8C0"),
			line = SILVER,
			title = INK,
		} or {
			bg = hex("#23232B"),
			hover = hex("#2C2C35"),
			press = hex("#34343E"),
			line = hex("#3A3A44"),
			title = LIGHT,
		}

		local b = make(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = s.bg,
				BorderSizePixel = 0,
				ZIndex = 14,
				Size = UDim2.fromOffset(80, 30),
			},
			to
		)

		round(b, 8)
		local st = stroke(b, s.line, 1)
		st.Transparency = .35
		local sc = make("UIScale", { Scale = 1 }, b)
		local ic = lucideIcon(b, "", 0, 0, 14, s.title)
		ic.ZIndex = 15
		local tx = text(b, "", UDim2.new(), UDim2.fromScale(1, 1), 12, s.title, Enum.TextXAlignment.Center)
		tx.ZIndex = 15
		tx.TextTruncate = Enum.TextTruncate.AtEnd
		local m = { btn = b, icon = ic, text = tx, scale = sc }

		function m.set(str, iconN)
			if str ~= nil then
				label = str
			end
			if iconN ~= nil then
				iconName = iconN
			end
			local hasIcon = iconName ~= nil and iconName ~= false and iconName ~= ""
			tx.Text = label or ""
			ic.Visible = hasIcon
			if hasIcon then
				X.setIcon(ic, iconName)
			end

			if hasIcon and (label or "") == "" then
				ic.AnchorPoint = Vector2.new(.5, .5)
				ic.Position = UDim2.fromScale(.5, .5)
				tx.Visible = false
			elseif hasIcon then
				local w = X.textSize(label, 12, 400).X
				tx.Visible = true
				ic.AnchorPoint = Vector2.new(.5, .5)
				ic.Position = UDim2.new(.5, -w / 2 - 3, .5, 0)
				tx.Position = UDim2.fromOffset(9, 0)
			else
				tx.Visible = true
				tx.Position = UDim2.new()
			end
		end

		function m.width()
			return X.textSize(label or "", 12, 400).X + (iconName and 44 or 26)
		end

		m.set()
		b.MouseEnter:Connect(function()
			tween(b, .15, { BackgroundColor3 = s.hover })
		end)
		b.MouseLeave:Connect(function()
			tween(b, .2, { BackgroundColor3 = s.bg })
			tween(sc, .2, { Scale = 1 })
		end)

		b.InputBegan:Connect(function(i)
			if isPress(i) then
				tween(sc, .1, { Scale = .94 })
				tween(b, .1, { BackgroundColor3 = s.press })
				X.onRelease(function()
					tween(sc, .2, { Scale = 1 })
					tween(b, .2, { BackgroundColor3 = s.bg })
				end)
			end
		end)

		b.Activated:Connect(function()
			if fn then
				fn(m)
			end
		end)

		return m
	end

	local releases, drag, press = {}, nil, nil

	function X.onRelease(fn)
		releases[#releases + 1] = fn
	end

	function X.beginDrag(input, pane, move, done)
		if drag then
			return
		end
		drag = { input = input, move = move, done = done, pane = pane }
		if pane and pane.scroll then
			pane.scroll.ScrollingEnabled = false
		end
		move(input.Position)
	end

	local function endDrag()
		local d = drag
		if not d then
			return
		end
		drag = nil
		if d.pane and d.pane.scroll and d.pane.scroll.Parent then
			d.pane.scroll.ScrollingEnabled = true
		end
		if d.done then
			d.done()
		end
	end

	X.endDrag = endDrag

	connect(UIS.InputChanged, function(i)
		if drag and sameDrag(drag.input, i) then
			drag.move(i.Position)
		end
		if press and sameDrag(press.input, i) and (i.Position - press.start).Magnitude > 10 then
			press = nil
		end
	end)

	connect(UIS.InputEnded, function(i)
		if drag and drag.input == i then
			endDrag()
		end

		if isPress(i) then
			press = nil
			local list = releases
			releases = {}
			for _, fn in ipairs(list) do
				fn()
			end
		end
	end)

	connect(UIS.WindowFocusReleased, function()
		endDrag()
		press = nil
	end)

	local tip, tipText, tipOwner, menu

	local function popScale()
		return math.max(base, .78)
	end

	local function guiPoint(o)
		local a, g = o.AbsolutePosition, gui.AbsolutePosition
		return a.X - g.X, a.Y - g.Y
	end

	function X.hideTip()
		if not tip then
			return
		end
		tipOwner = nil
		local t = tip
		tween(t, .15, { GroupTransparency = 1 })

		task.delay(.16, function()
			if not tipOwner and t.Parent then
				t.Visible = false
			end
		end)
	end

	function X.showTip(o, str)
		if not str or str == "" or menu then
			return
		end

		if not tip then
			tip = make(
				"CanvasGroup",
				{
					BackgroundColor3 = hex("#101013"),
					BorderSizePixel = 0,
					GroupTransparency = 1,
					Visible = false,
					ZIndex = 320,
				},
				gui
			)

			round(tip, 8)
			make("UIScale", {}, tip)
			stroke(tip, LINE, 1)
			tipText = text(tip, "", UDim2.fromOffset(10, 7), UDim2.new(), 11, LIGHT)
			tipText.ZIndex = 321
			tipText.TextWrapped = true
		end

		tipOwner = o
		local s = popScale()
		tip:FindFirstChildOfClass("UIScale").Scale = s
		local z = X.textSize(str, 11, 220)
		tipText.Text = str
		tipText.Size = UDim2.fromOffset(z.X + 2, z.Y)
		tip.Size = UDim2.fromOffset(z.X + 22, z.Y + 14)
		local x, y = guiPoint(o)
		local v = gui.AbsoluteSize
		local w, h = (z.X + 22) * s, (z.Y + 14) * s
		y = y - h - 6
		if y < 4 then
			y = y + h + o.AbsoluteSize.Y + 12
		end
		tip.Position = UDim2.fromOffset(math.clamp(x, 4, math.max(4, v.X - w - 4)), math.clamp(y, 4, math.max(4, v.Y - h - 4)))
		tip.Visible = true
		tween(tip, .18, { GroupTransparency = 0 })
	end

	function X.closeMenu()
		if not menu then
			return
		end
		local m = menu
		menu = nil
		m.catch:Destroy()
		tween(m.frame, .15, { GroupTransparency = 1 })
		tween(m.scale, .15, { Scale = popScale() * .92 })
		task.delay(.16, function()
			m.frame:Destroy()
		end)
	end

	function X.openMenu(pos, items)
		X.closeMenu()
		X.hideTip()
		if type(items) ~= "table" or #items == 0 then
			return
		end
		local s = popScale()
		local w, h = 170, #items * 34 + 8
		local v = gui.AbsoluteSize
		local g = gui.AbsolutePosition

		local catch = make(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 309,
			},
			gui
		)

		local f = make(
			"CanvasGroup",
			{
				Position = UDim2.fromOffset(
					math.clamp(pos.X - g.X, 4, math.max(4, v.X - w * s - 4)),
					math.clamp(pos.Y - g.Y, 4, math.max(4, v.Y - h * s - 4))
				),
				Size = UDim2.fromOffset(w, h),
				BackgroundColor3 = hex("#101013"),
				BorderSizePixel = 0,
				GroupTransparency = 1,
				ZIndex = 310,
			},
			gui
		)

		round(f, 10)
		stroke(f, LINE, 1)
		local sc = make("UIScale", { Scale = s * .92 }, f)
		menu = { frame = f, catch = catch, scale = sc }

		catch.InputBegan:Connect(function(i)
			if isPress(i) then
				X.closeMenu()
			end
		end)

		for i, it in ipairs(items) do
			local danger = string.lower(tostring(it.Style or "")) == "danger"

			local b = make(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					Position = UDim2.fromOffset(4, 4 + (i - 1) * 34),
					Size = UDim2.fromOffset(w - 8, 34),
					BackgroundColor3 = CARD2,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ZIndex = 311,
				},
				f
			)

			round(b, 7)
			local c = danger and X.DANGER.title or LIGHT

			if it.Icon then
				local ic = lucideIcon(b, "", 10, 10, 14, c)
				ic.ZIndex = 312
				X.setIcon(ic, it.Icon)
			end

			text(
				b,
				tostring(it.Title or ""),
				UDim2.fromOffset(it.Icon and 32 or 10, 0),
				UDim2.new(1, -40, 1, 0),
				12,
				c
			).ZIndex = 312

			b.MouseEnter:Connect(function()
				tween(b, .12, { BackgroundTransparency = 0 })
			end)
			b.MouseLeave:Connect(function()
				tween(b, .15, { BackgroundTransparency = 1 })
			end)
			b.Activated:Connect(function()
				X.closeMenu()
				X.call(it.Title, it.Callback)
			end)
		end

		tween(f, .18, { GroupTransparency = 0 })
		tween(sc, .25, { Scale = s }, back)
	end

	function X.attachPopover(o, el, getTip, getMenu)
		local hoverId = 0

		o.MouseEnter:Connect(function()
			hoverId = hoverId + 1
			local id = hoverId
			if not getTip() then
				return
			end

			task.delay(.45, function()
				if id == hoverId and o.Parent and main.Visible then
					X.showTip(o, getTip())
				end
			end)
		end)

		o.MouseLeave:Connect(function()
			hoverId = hoverId + 1
			if tipOwner == o then
				X.hideTip()
			end
		end)

		o.InputBegan:Connect(function(i)
			if el then
				el.suppress = false
			end
			if i.UserInputType == Enum.UserInputType.MouseButton2 and getMenu() then
				X.openMenu(i.Position, getMenu())
				return
			end
			if not isPress(i) then
				return
			end
			hoverId = hoverId + 1
			if not (getTip() or getMenu()) then
				return
			end
			local p = { input = i, start = i.Position }
			press = p

			task.delay(.5, function()
				if press ~= p or not o.Parent then
					return
				end
				press = nil

				if getMenu() then
					if el then
						el.suppress = true
					end
					X.openMenu(p.start, getMenu())
				elseif i.UserInputType == Enum.UserInputType.Touch then
					if el then
						el.suppress = true
					end
					X.showTip(o, getTip())

					task.delay(2.2, function()
						if tipOwner == o then
							X.hideTip()
						end
					end)
				end
			end)
		end)
	end

	local capture

	function X.parseKey(v)
		if v == nil or v == "" or v == "None" then
			return nil
		end
		if typeof(v) == "EnumItem" then
			return v
		end
		local ok, r = pcall(function()
			return Enum.KeyCode[v]
		end)
		if ok and r then
			return r
		end
		ok, r = pcall(function()
			return Enum.UserInputType[v]
		end)
		if ok and r then
			return r
		end
		return nil
	end

	function X.keyText(k)
		if not k then
			return "None"
		end
		local n = k.Name
		n = string.gsub(n, "MouseButton", "Mouse ")
		n = string.gsub(n, "^Left(%u)", "L%1")
		n = string.gsub(n, "^Right(%u)", "R%1")
		return n
	end

	function X.capture(fn)
		if capture then
			capture(false)
		end
		capture = fn
	end

	local function isKey(i, k)
		return k and (i.KeyCode == k or i.UserInputType == k)
	end

	connect(UIS.InputBegan, function(i, processed)
		if capture then
			local t = i.UserInputType
			local key

			if t == Enum.UserInputType.Keyboard then
				key = i.KeyCode
			elseif t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.MouseButton3 then
				key = t
			elseif not isPress(i) then
				return
			end

			local fn = capture
			capture = nil

			if key == nil then
				fn(false)
			elseif key == Enum.KeyCode.Escape then
				fn(nil)
			else
				fn(key)
			end

			return
		end

		if processed or UIS:GetFocusedTextBox() then
			return
		end

		for _, b in ipairs({ table.unpack(X.binds) }) do
			if isKey(i, b.key()) and not b.el.locked then
				b.held = true
				b.down()
			end
		end
	end)

	connect(UIS.InputEnded, function(i)
		for _, b in ipairs({ table.unpack(X.binds) }) do
			if b.held and isKey(i, b.key()) then
				b.held = false
				if b.up then
					b.up()
				end
			end
		end
	end)

	function X.keyChip(el, to, key, changed)
		local m

		m = X.mini(to, X.keyText(key), nil, nil, function()
			m.set("...")

			X.capture(function(k)
				if k ~= false then
					key = k
					changed(k)
				end
				m.set(X.keyText(key))
			end)
		end)

		m.setKey = function(k)
			key = k
			m.set(X.keyText(k))
		end
		return m
	end

	function X.bind(el, b)
		b.el = el
		X.binds[#X.binds + 1] = b

		el.cleanups[#el.cleanups + 1] = function()
			local i = table.find(X.binds, b)
			if i then
				table.remove(X.binds, i)
			end
		end
	end

	local function place(o, anim, props)
		if anim then
			tween(o, .28, props)
		else
			stopTweens(o)
			for k, v in pairs(props) do
				o[k] = v
			end
		end
	end

	function X.layout(pane, anim)
		if not pane.scroll.Parent then
			return
		end

		if pane.tab.name ~= X.current() then
			pane.dirty = true
			if anim then
				anim = false
			end
		end

		local w = X.pageWidth()
		local y = 2

		for _, sec in ipairs(pane.sections) do
			if sec.visible then
				local head = sec.title ~= "" and 28 or 0
				local cols = sec.columns == 2 and w >= 300 and 2 or 1
				local cw = cols == 2 and math.floor((w - GAP) / 2) or w
				local ys = { 0, 0 }
				local nextCol = 1

				for _, el in ipairs(sec.elements) do
					if el.visible then
						local full = cols == 1 or el.full
						local col = 1

						if full then
							ys[1] = math.max(ys[1], ys[2])
							ys[2] = ys[1]
						else
							col = (el.column == 1 or el.column == 2) and el.column
								or (ys[2] < ys[1] and 2 or 1)
						end

						local h = el.measure(full and w or cw)
						local fresh = not el.placed
						el.placed = true
						place(el.holder, anim and not fresh, {
							Position = UDim2.fromOffset(col == 2 and cw + GAP or 0, ys[col]),
							Size = UDim2.fromOffset(full and w or cw, h),
						})
						ys[col] = ys[col] + h + GAP
						if full then
							ys[2] = ys[1]
						end
					end
				end

				local bh = sec.open and math.max(ys[1], ys[2]) or 0
				sec.y = y
				place(sec.frame, anim, {
					Position = UDim2.fromOffset(2, y),
					Size = UDim2.fromOffset(w, head + bh),
				})
				place(sec.body, anim, {
					Position = UDim2.fromOffset(-2, head - 2),
					Size = UDim2.fromOffset(w + 4, bh > 0 and bh + 2 or 0),
				})
				y = y + head + bh + 6
			end
		end

		pane.height = y
		pane.scroll.CanvasSize = UDim2.fromOffset(0, y + 4)
	end

	X.onOpen = function(name)
		for _, p in ipairs(X.panes) do
			if p.tab.name == name and p.dirty then
				p.dirty = false
				X.layout(p, false)
			end
		end
	end

	X.onResize = function()
		for _, p in ipairs(X.panes) do
			if p.tab.name == X.current() then
				X.layout(p, false)
			else
				p.dirty = true
			end
		end

		if X.hubResize then
			X.hubResize()
		end
	end

	main:GetPropertyChangedSignal("Size"):Connect(X.onResize)

	function X.element(sec, kind, opts, conf)
		local pane = sec.pane

		local el = {
			kind = kind,
			visible = true,
			locked = false,
			cleanups = {},
			conf = conf,
			opts = opts,
			pane = pane,
			sec = sec,
			full = opts.FullWidth or conf.full,
			column = opts.Column,
			style = X.NORMAL,
			Title = tostring(opts.Title or conf.title or kind),
			Desc = opts.Desc and tostring(opts.Desc) or "",
			Icon = opts.Icon,
		}

		if conf.noHeader and opts.Title == nil then
			el.Title = ""
		end
		local holder = make("Frame", { Name = kind, BackgroundTransparency = 1, ZIndex = 11 }, sec.body)
		el.holder = holder

		local card = make(
			"TextButton",
			{
				Name = "Card",
				Text = "",
				AutoButtonColor = false,
				AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.fromScale(.5, .5),
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = CARD,
				BackgroundTransparency = conf.flat and 1 or 0,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 11,
			},
			holder
		)

		el.card = card
		local line, scale_

		if not conf.flat then
			round(card, RADIUS)
			glassy(card)
			line = stroke(card, LINE, 1)
			gradient(line, 90, {
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, hex("#8A8A92")),
			})
		end

		scale_ = make("UIScale", { Scale = 1 }, card)
		local icon = lucideIcon(card, "", PAD, 0, 18, LIGHT)
		icon.ZIndex = 14
		el.iconImg = icon
		local title = text(card, "", UDim2.new(), UDim2.new(), 13)
		title.ZIndex = 14
		title.TextTruncate = Enum.TextTruncate.AtEnd
		el.titleLbl = title
		local desc = text(card, "", UDim2.new(), UDim2.new(), 11, GRAY)
		desc.ZIndex = 14
		desc.TextWrapped = true
		desc.TextYAlignment = Enum.TextYAlignment.Top
		el.descLbl = desc
		local ctl = make("Frame", { BackgroundTransparency = 1, ZIndex = 13 }, card)
		el.ctl = ctl
		local below = make("Frame", { BackgroundTransparency = 1, ZIndex = 13 }, card)
		el.below = below

		function el.paint(t)
			local s = el.style
			tween(card, t, {
				BackgroundColor3 = el.pressed and s.press or el.hover and s.hover or s.bg,
			})
			if line then
				tween(line, t, { Color = (el.hover or el.pressed) and s.lineHover or s.line })
			end
			if conf.press then
				tween(scale_, t, { Scale = el.pressed and .975 or 1 })
			end
			tween(title, t, { TextColor3 = s.title })
			tween(desc, t, { TextColor3 = s.desc })
			tween(icon, t, { ImageColor3 = s.title })
		end

		function el.measure(w)
			local x, topH = PAD, 0
			local hasIcon = el.Icon ~= nil and el.Icon ~= false and el.Icon ~= ""
			if hasIcon then
				x = PAD + 30
			end
			local cw = type(conf.ctlW) == "function" and conf.ctlW(w) or conf.ctlW or 0
			local header = el.Title ~= "" or el.Desc ~= "" or hasIcon

			if not conf.noHeader or header then
				local stacked = cw > 0 and (w - x - PAD - cw - 10) < 92
				local tw = math.max(30, w - x - PAD - ((cw > 0 and not stacked) and cw + 10 or 0))
				local dh = el.Desc ~= "" and math.ceil(X.textSize(el.Desc, 11, tw).Y) + 2 or 0
				local th = el.Title ~= "" and TITLE_H or 0
				local block = th + (dh > 0 and dh + 1 or 0)
				topH = math.max(conf.rowH or ROW, block + 18)
				local top = math.floor((topH - block) / 2)
				title.Visible = th > 0
				title.Position = UDim2.fromOffset(x, top)
				title.Size = UDim2.fromOffset(tw, TITLE_H)
				desc.Visible = dh > 0
				desc.Position = UDim2.fromOffset(x, top + (th > 0 and TITLE_H + 1 or 0))
				desc.Size = UDim2.fromOffset(tw, dh)
				icon.Visible = hasIcon
				icon.Position = UDim2.fromOffset(PAD, math.floor(topH / 2) - 9)
				local ch = conf.ctlH or 30

				if cw > 0 then
					if stacked then
						local sw = math.min(conf.stretch and w - PAD * 2 or cw, w - PAD * 2)
						ctl.Size = UDim2.fromOffset(sw, ch)
						ctl.Position = UDim2.fromOffset(conf.stretch and PAD or w - PAD - sw, topH - 6)
						topH = topH + ch + 6
					else
						ctl.Size = UDim2.fromOffset(cw, ch)
						ctl.Position = UDim2.fromOffset(w - PAD - cw, math.floor((topH - ch) / 2))
					end

					if conf.onCtl then
						conf.onCtl(ctl.Size.X.Offset)
					end
				end
			else
				title.Visible = false
				desc.Visible = false
				icon.Visible = false
				topH = conf.flat and 0 or 12
			end

			ctl.Visible = cw > 0
			local iw = conf.flat and w or w - PAD * 2
			local bh = conf.below and conf.below(iw) or 0
			below.Visible = bh > 0 or el.keepBelow == true
			below.Position = UDim2.fromOffset(conf.flat and 0 or PAD, topH)
			below.Size = UDim2.fromOffset(iw, bh)
			return topH + (bh > 0 and bh + (conf.flat and 0 or 12) or 0)
		end

		function el.refresh()
			title.Text = el.Title
			desc.Text = el.Desc
			X.setIcon(icon, el.Icon)
			if el.feature then
				el.feature.label = el.Title
			end
		end

		function el.relayout(anim)
			if not el.dead and el.placed then
				X.layout(pane, anim)
			end
		end

		function el.conn(signal, fn)
			local c = connect(signal, fn)
			el.cleanups[#el.cleanups + 1] = function()
				dropConn(c)
			end
			return c
		end

		function el.alive()
			return not el.dead and holder.Parent ~= nil
		end

		card.MouseEnter:Connect(function()
			if conf.flat then
				return
			end
			el.hover = true
			el.paint(.2)
		end)

		card.MouseLeave:Connect(function()
			if conf.flat then
				return
			end
			el.hover = false
			el.pressed = false
			el.paint(.25)
		end)

		card.InputBegan:Connect(function(i)
			if conf.flat or not isPress(i) or not conf.tap then
				return
			end
			el.pressed = true
			el.paint(.1)

			X.onRelease(function()
				if el.dead then
					return
				end
				el.pressed = false
				if i.UserInputType == Enum.UserInputType.Touch then
					el.hover = false
				end
				el.paint(.2)
			end)
		end)

		card.Activated:Connect(function()
			if el.locked or el.dead or el.suppress then
				el.suppress = false
				return
			end
			if conf.tap then
				conf.tap()
			end
		end)

		X.attachPopover(
			card,
			el,
			function()
				return el.opts.Tooltip
			end,
			function()
				return not el.locked and el.opts.ContextMenu or nil
			end
		)

		el.refresh()
		return el
	end

	function X.finish(el, impl, api)
		api = api or {}
		impl = impl or {}
		el.impl = impl
		api.Type = el.kind

		api.Set = api.Set or function(self, v, silent)
			if not el.dead and impl.set then
				impl.set(v, silent)
			end
			return self
		end

		api.Get = api.Get or function()
			if impl.get then
				return impl.get()
			end
			return el.Title
		end

		api.SetTitle = function(self, v)
			if el.dead then
				return self
			end
			el.Title = tostring(v)
			el.refresh()
			if impl.title then
				impl.title()
			end
			el.relayout(true)
			return self
		end

		api.SetDesc = function(self, v)
			if el.dead then
				return self
			end
			el.Desc = v and tostring(v) or ""
			el.refresh()
			el.relayout(true)
			return self
		end

		api.SetVisible = function(self, v)
			if el.dead then
				return self
			end
			el.visible = v and true or false
			el.holder.Visible = el.visible
			el.placed = el.visible and el.placed
			X.layout(el.pane, true)
			return self
		end

		api.SetCallback = function(self, fn)
			el.opts.Callback = fn
			return self
		end

		api.Lock = function(self)
			if el.dead or el.locked then
				return self
			end
			el.locked = true
			el.pressed = false
			el.hover = false
			if not el.conf.flat then
				el.paint(.2)
			end

			if not el.lockUi then
				local cover = make(
					"TextButton",
					{
						Text = "",
						AutoButtonColor = false,
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = CARD,
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ZIndex = 40,
					},
					el.card
				)

				round(cover, RADIUS)
				local ic = lucideIcon(cover, "lock", 0, 0, 18, LIGHT)
				ic.AnchorPoint = Vector2.new(.5, .5)
				ic.Position = UDim2.fromScale(.5, .5)
				ic.ZIndex = 41
				ic.ImageTransparency = 1
				el.lockUi = { cover = cover, icon = ic }
			end

			el.lockUi.cover.Visible = true
			tween(el.lockUi.cover, .2, { BackgroundTransparency = .28 })
			tween(el.lockUi.icon, .2, { ImageTransparency = 0 })
			if impl.lock then
				impl.lock(true)
			end
			return self
		end

		api.Unlock = function(self)
			if el.dead or not el.locked then
				return self
			end
			el.locked = false
			local u = el.lockUi
			tween(u.cover, .2, { BackgroundTransparency = 1 })
			tween(u.icon, .2, { ImageTransparency = 1 })

			task.delay(.21, function()
				if not el.locked and not el.dead then
					u.cover.Visible = false
				end
			end)

			return self
		end

		api.IsLocked = function()
			return el.locked
		end
		api.IsVisible = function()
			return el.visible
		end

		api.Destroy = function()
			if el.dead then
				return
			end
			el.dead = true
			for _, fn in ipairs(el.cleanups) do
				fn()
			end
			if impl.destroy then
				impl.destroy()
			end
			local list = el.sec.elements
			local i = table.find(list, el)
			if i then
				table.remove(list, i)
			end
			i = table.find(features, el.feature)
			if i then
				table.remove(features, i)
			end
			if el.opts.Flag and X.flags[el.opts.Flag] == el then
				X.flags[el.opts.Flag] = nil
			end
			for _, o in ipairs(el.holder:GetDescendants()) do
				stopTweens(o)
				forget(o)
			end
			stopTweens(el.holder)
			forget(el.holder)
			el.holder:Destroy()
			X.layout(el.pane, true)
		end

		el.api = api
		if el.Title ~= "" and not el.conf.flat then
			el.feature = { label = el.Title, el = el }
			features[#features + 1] = el.feature
		end
		if el.opts.Flag then
			X.flags[el.opts.Flag] = el
		end
		el.sec.elements[#el.sec.elements + 1] = el
		X.layout(el.pane, false)
		if el.opts.Locked then
			api:Lock()
		end
		if el.opts.Visible == false then
			api:SetVisible(false)
		end
		return api
	end

	function X.path(el)
		local t = el.pane.tab.name
		if el.pane.name then
			t = t .. " -> " .. el.pane.name
		end
		return t
	end

	function X.goTo(el, after)
		if el.dead then
			return
		end
		if not main.Visible or not shown then
			X.show(true)
		end
		X.openPage(el.pane.tab.name)
		if el.pane.select then
			el.pane.select()
		end
		if not el.visible then
			return
		end
		if not el.sec.open then
			el.sec.setOpen(true)
		end
		if after then
			after()
		end
		X.layout(el.pane, false)
		local head = el.sec.title ~= "" and 28 or 0
		local y = el.sec.y + head + el.holder.Position.Y.Offset
		local view = el.pane.scroll.AbsoluteSize.Y / math.max(.01, scale.Scale)
		local maxY = math.max(0, el.pane.height + 4 - view)
		tween(el.pane.scroll, .45, {
			CanvasPosition = Vector2.new(0, math.clamp(y - 24, 0, maxY) * scale.Scale),
		})

		local ring = make(
			"Frame",
			{
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 45,
			},
			el.card
		)

		round(ring, RADIUS)
		local rs = stroke(ring, SILVER, 3)
		rs.Transparency = 1

		task.spawn(function()
			for _ = 1, 2 do
				tween(rs, .3, { Transparency = 0 })
				task.wait(.35)
				if not ring.Parent then
					return
				end
				tween(rs, .4, { Transparency = 1 })
				task.wait(.42)
				if not ring.Parent then
					return
				end
			end

			ring:Destroy()
		end)
	end

	local tabs = {}

	local function newPane(tab, name, parent)
		local pane = { tab = tab, name = name, sections = {}, height = 0 }

		pane.scroll = make(
			"ScrollingFrame",
			{
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 3,
				ScrollBarImageColor3 = hex("#3A3A42"),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				CanvasSize = UDim2.new(),
				ZIndex = 10,
			},
			parent
		)

		X.panes[#X.panes + 1] = pane
		return pane
	end

	local function createSection(pane, o)
		o = type(o) == "table" and o or { Title = o }

		local sec = {
			pane = pane,
			elements = {},
			title = tostring(o.Title or ""),
			columns = o.Columns,
			open = o.Opened ~= false,
			visible = true,
		}

		sec.frame = make("Frame", { Name = "Section", BackgroundTransparency = 1, ZIndex = 10 }, pane.scroll)
		sec.body = make("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 10 }, sec.frame)
		make("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2) }, sec.body)

		local head = make(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.new(1, 0, 0, 24),
				BackgroundTransparency = 1,
				ZIndex = 12,
				Visible = sec.title ~= "",
			},
			sec.frame
		)

		local lx = 2
		if o.Icon then
			X.icon(head, o.Icon, 2, 5, 14, GRAY)
			lx = 22
		end
		local lb = text(head, sec.title, UDim2.fromOffset(lx, 0), UDim2.new(1, -lx - 26, 1, 0), 12, GRAY)
		lb.ZIndex = 12
		local chev

		if o.Collapsible then
			chev = X.icon(head, "chevron-down", 0, 0, 14, GRAY)
			chev.AnchorPoint = Vector2.new(.5, .5)
			chev.Position = UDim2.new(1, -12, .5, 0)
			chev.Rotation = sec.open and 180 or 0
		end

		function sec.setOpen(v)
			v = v and true or false
			if sec.open == v then
				return
			end
			sec.open = v
			if chev then
				tween(chev, .28, { Rotation = v and 180 or 0 })
			end
			X.layout(pane, true)
		end

		head.Activated:Connect(function()
			if o.Collapsible then
				sec.setOpen(not sec.open)
			end
		end)

		if not o.Collapsible then
			sec.open = true
		end
		pane.sections[#pane.sections + 1] = sec
		X.layout(pane, false)
		local api = { Type = "Section" }
		sec.api = api

		for name, fn in pairs(X.create) do
			api["Create" .. name] = function(_, options)
				return fn(sec, type(options) == "table" and options or { Title = options })
			end
		end

		function api:Set(v)
			return self:SetTitle(v)
		end

		function api:Get()
			return sec.title
		end

		function api:SetTitle(v)
			sec.title = tostring(v)
			lb.Text = sec.title
			head.Visible = sec.title ~= ""
			X.layout(pane, true)
			return self
		end

		function api:Open()
			sec.setOpen(true)
			return self
		end

		function api:Close()
			if o.Collapsible then
				sec.setOpen(false)
			end
			return self
		end

		function api:IsOpen()
			return sec.open
		end

		function api:SetVisible(v)
			sec.visible = v and true or false
			sec.frame.Visible = sec.visible
			X.layout(pane, true)
			return self
		end

		function api:Lock()
			for _, e in ipairs(sec.elements) do
				e.api:Lock()
			end
			return self
		end

		function api:Unlock()
			for _, e in ipairs(sec.elements) do
				e.api:Unlock()
			end
			return self
		end

		function api:Destroy()
			for _, e in ipairs({ table.unpack(sec.elements) }) do
				e.api:Destroy()
			end
			local i = table.find(pane.sections, sec)
			if i then
				table.remove(pane.sections, i)
			end
			stopTweens(sec.frame)
			stopTweens(sec.body)
			sec.frame:Destroy()
			X.layout(pane, true)
		end

		return api
	end

	X.create = {}

	window.CreateTab = function(self, opts)
		opts = type(opts) == "table" and opts or { Title = opts }
		local name = tostring(opts.Title or "Tab")
		if tabs[name] then
			return tabs[name].api
		end
		local page = addPage(name, opts.Icon, opts.Category)
		local tab = { name = name, page = page, subs = {} }
		tabs[name] = tab

		local host = make(
			"Frame",
			{
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 10,
			},
			page
		)

		tab.first = newPane(tab, nil, host)
		local api = { Type = "Tab" }
		tab.api = api
		local strip, indicator2, used, selected

		local function select(sub, anim)
			if selected == sub then
				return
			end
			selected = sub

			for _, s in ipairs(tab.subs) do
				local on = s == sub
				s.pane.scroll.Visible = on
				tween(s.text, .2, { TextColor3 = on and LIGHT or GRAY })
				if s.icon then
					tween(s.icon, .2, { ImageColor3 = on and LIGHT or GRAY })
				end
			end

			local p = {
				Position = UDim2.fromOffset(sub.x, 3),
				Size = UDim2.fromOffset(sub.w, 26),
			}

			if anim then
				tween(indicator2, .3, p)
				sub.pane.scroll.Position = UDim2.fromOffset(0, 10)
				tween(sub.pane.scroll, .3, { Position = UDim2.new() })
			else
				indicator2.Position = p.Position
				indicator2.Size = p.Size
			end

			sub.pane.dirty = false
			X.layout(sub.pane, false)
		end

		local function addSub(title, iconName, pane)
			if not strip then
				strip = make(
					"ScrollingFrame",
					{
						Size = UDim2.new(1, 0, 0, 32),
						BackgroundColor3 = FIELD,
						BorderSizePixel = 0,
						ScrollBarThickness = 0,
						ScrollingDirection = Enum.ScrollingDirection.X,
						CanvasSize = UDim2.new(),
						ZIndex = 12,
					},
					page
				)

				round(strip, 9)
				indicator2 = X.frame(strip, 3, 3, 40, 26, hex("#26262C"), 7)
				used = 3
				host.Position = UDim2.fromOffset(0, 40)
				host.Size = UDim2.new(1, 0, 1, -40)
			end

			pane.name = title
			local w = X.textSize(title, 12, 400).X + (iconName and 46 or 28)

			local b = make(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					Position = UDim2.fromOffset(used, 3),
					Size = UDim2.fromOffset(w, 26),
					BackgroundTransparency = 1,
					ZIndex = 14,
				},
				strip
			)

			local sub = { pane = pane, x = used, w = w }
			if iconName then
				sub.icon = X.icon(b, iconName, 11, 6, 14, GRAY)
			end

			sub.text = text(
				b,
				title,
				UDim2.fromOffset(iconName and 31 or 0, 0),
				UDim2.new(1, iconName and -31 or 0, 1, 0),
				12,
				GRAY,
				iconName and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
			)

			sub.text.ZIndex = 14
			used = used + w + 3
			strip.CanvasSize = UDim2.fromOffset(used, 0)
			tab.subs[#tab.subs + 1] = sub
			pane.select = function()
				select(sub, true)
			end
			b.Activated:Connect(pane.select)

			if #tab.subs == 1 then
				select(sub, false)
			else
				pane.scroll.Visible = false
			end
		end

		function api:CreateSection(o)
			return createSection(tab.first, o)
		end

		function api:CreateSubTab(o)
			o = type(o) == "table" and o or { Title = o }
			local title = tostring(o.Title or "Sub Tab")
			local pane
			if #tab.subs == 0 and #tab.first.sections > 0 then
				addSub(tostring(opts.MainTitle or "General"), nil, tab.first)
			end

			if #tab.subs == 0 then
				pane = tab.first
			else
				pane = newPane(tab, title, host)
			end

			addSub(title, o.Icon, pane)

			return {
				Type = "SubTab",
				CreateSection = function(_, s)
					return createSection(pane, s)
				end,
				Open = function()
					X.openPage(name)
					pane.select()
				end,
			}
		end

		function api:Open()
			X.openPage(name)
			return self
		end

		return api
	end
end)()

;(function()
	local C = X.create
	local PAD, GAP, FIELD, SILVER, INK = X.PAD, X.GAP, X.FIELD, X.SILVER, X.INK
	local expo, back = Enum.EasingStyle.Exponential, Enum.EasingStyle.Back
	local LEFT, CENTER, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
	local WHITE = Color3.new(1, 1, 1)

	local function call(el, ...)
		X.call(el.Title, el.opts.Callback, ...)
	end

	local function clear(frame, class)
		for _, o in ipairs(frame:GetChildren()) do
			if o:IsA(class or "GuiObject") then
				for _, d in ipairs(o:GetDescendants()) do
					stopTweens(d)
					forget(d)
				end
				stopTweens(o)
				forget(o)
				o:Destroy()
			end
		end
	end

	local function mode(opts, default)
		return string.lower(string.gsub(tostring(opts.Type or opts.Style or default), "%s", ""))
	end

	local function copyText(value)
		local copy = setclipboard or toclipboard
		return value ~= nil and copy and pcall(copy, tostring(value)) and true or false
	end

	X.copyText = copyText
	X.clear = clear
	X.mode = mode

	local function flash(m, ok, label, iconName)
		local id = {}
		m.flashId = id
		m.set(ok and "Copied" or "Failed", ok and "check" or "x")

		task.delay(1.2, function()
			if m.flashId == id and m.btn.Parent then
				m.set(label, iconName)
			end
		end)
	end

	X.flash = flash

	local function raw(class, props, to)
		local o = Instance.new(class)
		for k, v in pairs(props) do
			o[k] = v
		end
		o.Parent = to
		return o
	end

	X.rawMake = raw

	C.Button = function(sec, opts)
		local kind = mode(opts, "Normal")
		local el, right, feedback = nil, nil, 0

		local function rightIcon()
			return kind == "copy" and "copy" or "chevron-right"
		end

		el = X.element(sec, "Button", opts, {
			ctlW = 18,
			ctlH = 18,
			press = true,
			tap = function()
				if kind == "copy" then
					local value = opts.CopyText
					if type(value) == "function" then
						local ok, r = pcall(value)
						value = ok and r or nil
					end
					local ok = copyText(value)
					feedback = feedback + 1
					local id = feedback
					el.titleLbl.Text = ok and "Copied!" or "Copy failed"
					X.setIcon(right, ok and "check" or "x")

					task.delay(1.2, function()
						if el.dead or id ~= feedback then
							return
						end
						el.titleLbl.Text = el.Title
						X.setIcon(right, rightIcon())
					end)

					if ok then
						call(el, tostring(value))
					end
				else
					call(el)
				end
			end,
		})

		right = X.icon(el.ctl, rightIcon(), 1, 1, 16, GRAY)
		if kind == "danger" then
			el.style = X.DANGER
			setColor(right, "ImageColor3", X.DANGER.desc)
		end
		el.paint(0)

		return X.finish(el, {
			set = function(v)
				if type(v) ~= "table" then
					v = { Title = v }
				end
				feedback = feedback + 1
				if v.Title ~= nil then
					el.Title = tostring(v.Title)
				end
				if v.Desc ~= nil then
					el.Desc = v.Desc and tostring(v.Desc) or ""
				end
				if v.Icon ~= nil then
					el.Icon = v.Icon
				end
				if v.CopyText ~= nil then
					opts.CopyText = v.CopyText
				end
				if v.Callback ~= nil then
					opts.Callback = v.Callback
				end
				X.setIcon(right, rightIcon())
				el.refresh()
				el.relayout(true)
			end,
			get = function()
				return {
					Title = el.Title,
					Desc = el.Desc,
					Icon = el.Icon,
					CopyText = opts.CopyText,
					Locked = el.locked,
					Visible = el.visible,
				}
			end,
			title = function()
				feedback = feedback + 1
			end,
		})
	end

	local function buildSwitch(to, x, y)
		local track = X.frame(to, x, y, 50, 21, hex("#000001"), 15)
		track.BackgroundTransparency = .55
		local ts = stroke(track, LIGHT, 1)
		ts.Transparency = .85
		local knob = X.frame(track, 3, 2, 25, 17, LIGHT, 9)
		knob.ZIndex = 15
		knob.BackgroundTransparency = .8
		local ks = stroke(knob, LIGHT, 1)
		ks.Transparency = .7

		return function(on, t)
			tween(
				knob,
				t,
				{
					Position = UDim2.fromOffset(on and 22 or 3, 2),
					BackgroundColor3 = on and SILVER or LIGHT,
					BackgroundTransparency = on and 0 or .8,
				},
				expo
			)

			tween(ks, t, { Transparency = on and 0 or .7 }, expo)
			tween(ts, t, { Transparency = on and .5 or .85 }, expo)
		end
	end

	X.buildSwitch = buildSwitch

	local function buildCheck(to, x, y)
		local b = X.frame(to, x, y, 24, 24, FIELD, 7)
		local s = stroke(b, hex("#55555F"), 1.4)
		local ic = X.icon(b, "check", 12, 12, 16, INK)
		ic.AnchorPoint = Vector2.new(.5, .5)
		ic.ZIndex = 16
		local sc = make("UIScale", { Scale = .3 }, ic)
		ic.ImageTransparency = 1

		return function(on, t)
			tween(b, t * .5, { BackgroundColor3 = on and SILVER or FIELD })
			tween(s, t * .5, { Color = on and SILVER or hex("#55555F") })
			tween(ic, t * .4, { ImageTransparency = on and 0 or 1 })
			tween(sc, t * .6, { Scale = on and 1 or .3 }, on and back or nil)
		end
	end

	X.buildCheck = buildCheck

	C.Toggle = function(sec, opts)
		local kind = mode(opts, "Switch")
		local value = opts.Default == true
		local key = X.parseKey(opts.Keybind)
		local hasKey = opts.Keybind ~= nil
		local w = kind == "checkbox" and 24 or 50
		local render, el, chip

		local function set(v, silent)
			v = v and true or false
			if v == value then
				return
			end
			value = v
			render(v, .6)
			if not silent then
				call(el, v)
			end
		end

		el = X.element(sec, "Toggle", opts, {
			ctlW = w + (hasKey and 72 or 0),
			ctlH = 30,
			press = true,
			tap = function()
				set(not value)
			end,
		})

		render = kind == "checkbox" and buildCheck(el.ctl, hasKey and 72 or 0, 3)
			or buildSwitch(el.ctl, hasKey and 72 or 0, 4)

		if hasKey then
			chip = X.keyChip(el, el.ctl, key, function(k)
				key = k
			end)
			chip.btn.Size = UDim2.fromOffset(62, 26)
			chip.btn.Position = UDim2.fromOffset(0, 2)

			X.bind(el, {
				key = function()
					return key
				end,
				down = function()
					set(not value)
				end,
			})
		end

		render(value, 0)

		local api = X.finish(el, {
			set = set,
			get = function()
				return value
			end,
		})

		api.SetKey = function(self, k)
			key = X.parseKey(k)
			if chip then
				chip.setKey(key)
			end
			return self
		end

		return api
	end

	C.Slider = function(sec, opts)
		local kind = mode(opts, "Normal")
		local alpha = kind == "transparency"
		local range = kind == "range"
		local input = kind == "input" or kind == "withinput"
		local lo, hi = alpha and 0 or tonumber(opts.Min) or 0, alpha and 1 or tonumber(opts.Max) or 100
		if hi < lo then
			lo, hi = hi, lo
		end
		if hi == lo then
			hi = lo + 1
		end
		local step = alpha and .01 or tonumber(opts.Step) or 1
		if step <= 0 then
			step = 1
		end
		local suffix = opts.Suffix or ""
		local dec = 0
		while dec < 6 and math.abs(step * 10 ^ dec - math.floor(step * 10 ^ dec + .5)) > 1e-9 do
			dec = dec + 1
		end

		local function snap(v)
			v = tonumber(v) or lo
			v = lo + math.floor((v - lo) / step + .5) * step
			v = math.clamp(v, lo, hi)
			return tonumber(string.format("%." .. dec .. "f", v))
		end

		local function fmt(v)
			if alpha then
				return math.floor(v * 100 + .5) .. "%"
			end
			return string.format("%." .. dec .. "f", v) .. suffix
		end

		local d = opts.Default
		local a, b

		if range then
			d = type(d) == "table" and d or { lo, hi }
			a, b = snap(d[1] or d.Min), snap(d[2] or d.Max)
			if a > b then
				a, b = b, a
			end
		else
			a, b = lo, snap(d == nil and lo or d)
		end

		local valueW = range and 86 or 58
		local el, track, fill, h1, h2, valueLbl, valueBox
		local tw = 190

		local function pos(v)
			return 17 + (v - lo) / (hi - lo) * (tw - 34)
		end

		local function render(t)
			local x1, x2 = range and pos(a) or 0, pos(b)
			tween(fill, t, {
				Position = UDim2.fromOffset(x1, 0),
				Size = UDim2.fromOffset(math.max(14, x2 - x1), 14),
			})
			tween(h2, t, { Position = UDim2.fromOffset(x2, 7) })
			if range then
				tween(h1, t, { Position = UDim2.fromOffset(x1, 7) })
			end
			local s = range and (fmt(a) .. " - " .. fmt(b)) or fmt(b)

			if valueBox then
				if not valueBox:IsFocused() then
					valueBox.Text = fmt(b)
				end
			else
				valueLbl.Text = s
			end
		end

		el = X.element(sec, "Slider", opts, {
			ctlW = 200 + valueW + 8,
			ctlH = 30,
			stretch = true,
			onCtl = function(w)
				local n = w - valueW - 8

				if n ~= tw and track then
					tw = n
					track.Size = UDim2.fromOffset(tw, 14)
					render(0)
				end
			end,
		})

		tw = 200
		track = X.frame(el.ctl, 0, 8, tw, 14, hex("#2F2F33"), 7)

		if alpha then
			for i = 0, 40 do
				local c = X.frame(track, i * 7, i % 2 == 0 and 0 or 7, 7, 7, hex("#3E3E44"))
				c.BackgroundTransparency = .35
			end
			track.ClipsDescendants = true
		end

		fill = X.frame(track, 0, 0, 20, 14, WHITE, 7)
		fill.ZIndex = 14
		local fg = gradient(fill, 0, {
			ColorSequenceKeypoint.new(0, hex("#D5DAE3")),
			ColorSequenceKeypoint.new(1, hex("#D5DAE4")),
		})
		fg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, alpha and 1 or .85), NumberSequenceKeypoint.new(1, 0) })

		local holder = make(
			"Frame",
			{
				Position = UDim2.fromOffset(0, 8),
				Size = UDim2.fromScale(1, 0),
				BackgroundTransparency = 1,
				ZIndex = 15,
			},
			el.ctl
		)

		local function handle()
			local h = X.frame(holder, 0, 7, 35, 20, LIGHT, 11)
			h.AnchorPoint = Vector2.new(.5, .5)
			h.ZIndex = 16
			local s = stroke(h, LIGHT, 1)
			s.Transparency = 1
			return h, s
		end

		local s1, s2
		if range then
			h1, s1 = handle()
		end
		h2, s2 = handle()

		if input then
			local f = X.field(el.ctl, 0, 2, valueW, 26)
			f.AnchorPoint = Vector2.new(1, 0)
			f.Position = UDim2.new(1, 0, 0, 2)
			valueBox = X.textbox(f, "", 12)
			valueBox.TextXAlignment = CENTER
			valueBox.Position = UDim2.fromOffset(4, 0)
			valueBox.Size = UDim2.new(1, -8, 1, 0)
		else
			valueLbl = X.label(el.ctl, "", 0, 0, valueW, 30, 12, LIGHT, RIGHT)
			valueLbl.AnchorPoint = Vector2.new(1, 0)
			valueLbl.Position = UDim2.new(1, 0, 0, 0)
		end

		local function fire()
			if range then
				call(el, a, b)
			else
				call(el, b)
			end
		end

		local function set(v, silent, t)
			local oa, ob = a, b

			if range then
				if type(v) == "table" then
					a, b = snap(v[1] or v.Min), snap(v[2] or v.Max)
					if a > b then
						a, b = b, a
					end
				end
			else
				b = snap(v)
			end

			render(t or .35)
			if (oa ~= a or ob ~= b) and not silent then
				fire()
			end
		end

		local hit = make(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.new(1, -valueW - 4, 1, 0),
				BackgroundTransparency = 1,
				ZIndex = 17,
			},
			el.ctl
		)

		hit.InputBegan:Connect(function(i)
			if not isPress(i) or el.locked then
				return
			end
			local which = 2

			local function toValue(p)
				local left = track.AbsolutePosition.X
				local k = track.AbsoluteSize.X / tw
				return lo + (((p.X - left) / k) - 17) / (tw - 34) * (hi - lo)
			end

			if range then
				local v = toValue(i.Position)
				if math.abs(v - a) < math.abs(v - b) or (a == b and v < a) then
					which = 1
				end
			end

			local h, s = which == 1 and h1 or h2, which == 1 and s1 or s2
			tween(h, .3, { Size = UDim2.fromOffset(41, 22), BackgroundTransparency = .7 }, expo)
			tween(s, .3, { Transparency = .3 }, expo)

			X.beginDrag(
				i,
				el.pane,
				function(p)
					if el.dead then
						return
					end
					local v = toValue(p)

					if range then
						if which == 1 then
							set({ math.min(v, b), b }, false, .12)
						else
							set({ a, math.max(v, a) }, false, .12)
						end
					else
						set(v, false, .12)
					end
				end,
				function()
					if el.dead then
						return
					end
					tween(h, .3, { Size = UDim2.fromOffset(35, 20), BackgroundTransparency = 0 }, expo)
					tween(s, .3, { Transparency = 1 }, expo)
				end
			)
		end)

		if valueBox then
			valueBox.FocusLost:Connect(function()
				local n = tonumber((string.gsub(valueBox.Text, "[^%d%.%-]", "")))
				if n then
					set(n)
				end
				valueBox.Text = fmt(b)
			end)
		end

		render(0)

		return X.finish(el, {
			set = set,
			get = function()
				if range then
					return { a, b }
				end
				return b
			end,
		})
	end

	C.Dropdown = function(sec, opts)
		local kinds = mode(opts, "Normal")
		local multi = opts.Multi == true or kinds == "multi"
		local playerMode = kinds == "player"
		local searchable = opts.Searchable == true or kinds == "searchable" or playerMode
		local options, selected, open, query = {}, {}, false, ""
		local el, display, chev, list, search, rows

		local function titleOf(o)
			if type(o) == "table" then
				return tostring(o.Title or o.Value)
			end
			return tostring(o)
		end

		local function valueOf(o)
			if type(o) == "table" then
				if o.Value ~= nil then
					return o.Value
				end
				return o.Title
			end

			return o
		end

		local function isOn(v)
			return table.find(selected, v) ~= nil
		end

		local function summary()
			if #selected == 0 then
				return opts.Placeholder or "Select"
			end
			local n = {}

			for _, o in ipairs(options) do
				if isOn(valueOf(o)) then
					n[#n + 1] = titleOf(o)
				end
			end

			if #n == 0 then
				for _, v in ipairs(selected) do
					n[#n + 1] = tostring(v)
				end
			end

			return table.concat(n, ", ")
		end

		local function get()
			if multi then
				return { table.unpack(selected) }
			end
			return selected[1]
		end

		local function shownRows()
			if not open then
				return 0
			end
			local n = 0

			for _, o in ipairs(options) do
				if query == "" or string.find(string.lower(titleOf(o)), query, 1, true) then
					n = n + 1
				end
			end

			return n
		end

		local setOpen, rebuild

		local function listH()
			return math.min(math.max(shownRows(), 1), 5) * 32 + 4
		end

		el = X.element(sec, "Dropdown", opts, {
			ctlW = 170,
			ctlH = 30,
			stretch = true,
			tap = function()
				setOpen(not open)
			end,
			below = function(w)
				if not open then
					return 0
				end
				local h = listH()
				list.Size = UDim2.fromOffset(w, h)
				if search then
					search.Size = UDim2.fromOffset(w, 30)
				end
				return h + (search and 36 or 0)
			end,
		})

		el.keepBelow = true
		local f = X.field(el.ctl, 0, 0, 10, 30)
		f.Size = UDim2.fromScale(1, 1)
		display = text(f, "", UDim2.fromOffset(10, 0), UDim2.new(1, -34, 1, 0), 12, LIGHT)
		display.ZIndex = 14
		display.TextTruncate = Enum.TextTruncate.AtEnd
		chev = X.icon(f, "chevron-down", 0, 0, 14, GRAY)
		chev.AnchorPoint = Vector2.new(.5, .5)
		chev.Position = UDim2.new(1, -14, .5, 0)

		if searchable then
			search = X.field(el.below, 0, 0, 100, 30)
			X.icon(search, "search", 9, 8, 14, DIM)
			local tb = X.textbox(search, "Search...", 12)
			tb.Position = UDim2.fromOffset(30, 0)
			tb.Size = UDim2.new(1, -38, 1, 0)

			tb:GetPropertyChangedSignal("Text"):Connect(function()
				query = string.lower(tb.Text)
				if open then
					rebuild()
					el.relayout(true)
				end
			end)

			el.searchBox = tb
		end

		list = make(
			"ScrollingFrame",
			{
				Position = UDim2.fromOffset(0, searchable and 36 or 0),
				Size = UDim2.fromOffset(100, 0),
				BackgroundColor3 = FIELD,
				BorderSizePixel = 0,
				ScrollBarThickness = 3,
				ScrollBarImageColor3 = hex("#3A3A42"),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				CanvasSize = UDim2.new(),
				ZIndex = 13,
			},
			el.below
		)

		round(list, 8)

		local function paintRow(r, t)
			local on = isOn(r.value)
			tween(r.btn, t, { BackgroundTransparency = on and 0 or 1 })
			tween(r.tx, t, { TextColor3 = on and LIGHT or GRAY })
			tween(r.check, t, { ImageTransparency = on and 0 or 1 })
		end

		local function choose(v, silent)
			if multi then
				local i = table.find(selected, v)

				if i then
					table.remove(selected, i)
				else
					selected[#selected + 1] = v
				end
			else
				selected = { v }
			end

			display.Text = summary()
			for _, r in ipairs(rows or {}) do
				paintRow(r, .2)
			end

			if not silent then
				if playerMode and not multi then
					call(el, v, Players:FindFirstChild(tostring(v)))
				else
					call(el, get())
				end
			end

			if not multi and open and not silent then
				task.delay(.12, function()
					if not el.dead then
						setOpen(false)
					end
				end)
			end
		end

		rebuild = function()
			clear(list)
			rows = {}
			local n = 0

			for _, o in ipairs(options) do
				local t, v = titleOf(o), valueOf(o)

				if query == "" or string.find(string.lower(t), query, 1, true) then
					local b = make(
						"TextButton",
						{
							Text = "",
							AutoButtonColor = false,
							Position = UDim2.fromOffset(3, 3 + n * 32),
							Size = UDim2.new(1, -9, 0, 30),
							BackgroundColor3 = hex("#26262C"),
							BackgroundTransparency = 1,
							BorderSizePixel = 0,
							ZIndex = 14,
						},
						list
					)

					round(b, 6)
					local ic = type(o) == "table" and o.Icon

					local tx = text(
						b,
						t,
						UDim2.fromOffset(ic and 32 or 10, 0),
						UDim2.new(1, ic and -58 or -36, 1, 0),
						12,
						GRAY
					)

					tx.ZIndex = 15
					tx.TextTruncate = Enum.TextTruncate.AtEnd
					if ic then
						X.icon(b, ic, 10, 8, 14, GRAY)
					end
					local ck = X.icon(b, "check", 0, 0, 14, SILVER)
					ck.AnchorPoint = Vector2.new(.5, .5)
					ck.Position = UDim2.new(1, -15, .5, 0)
					local r = { btn = b, tx = tx, check = ck, value = v, title = t }
					rows[#rows + 1] = r
					paintRow(r, 0)
					b.Activated:Connect(function()
						choose(v)
					end)
					n = n + 1
				end
			end

			if n == 0 then
				text(list, "No results", UDim2.fromOffset(10, 3), UDim2.new(1, -20, 0, 30), 12, DIM).ZIndex = 14
			end
			list.CanvasSize = UDim2.fromOffset(0, n * 32 + 4)
		end

		setOpen = function(v)
			if open == v or el.dead then
				return
			end
			open = v

			if v then
				query = ""
				if el.searchBox then
					el.searchBox.Text = ""
				end
				rebuild()
			end

			tween(chev, .28, { Rotation = v and 180 or 0 })
			el.relayout(true)

			if not v then
				task.delay(.3, function()
					if not open and not el.dead then
						clear(list)
						rows = {}
					end
				end)
			end
		end

		local function refresh(new)
			options = type(new) == "table" and new or {}

			if playerMode or opts.DropMissing then
				for i = #selected, 1, -1 do
					local found = false

					for _, o in ipairs(options) do
						if valueOf(o) == selected[i] then
							found = true
							break
						end
					end

					if not found then
						table.remove(selected, i)
					end
				end
			end

			display.Text = summary()
			if open then
				rebuild()
				el.relayout(true)
			end
		end

		if playerMode then
			local function players(skip)
				local t = {}

				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= skip and (opts.IncludeSelf or p ~= player) then
						t[#t + 1] = { Title = p.DisplayName .. " (@" .. p.Name .. ")", Value = p.Name }
					end
				end

				table.sort(t, function(m, n)
					return string.lower(m.Title) < string.lower(n.Title)
				end)
				return t
			end

			refresh(players())
			el.conn(Players.PlayerAdded, function()
				refresh(players())
			end)

			el.conn(Players.PlayerRemoving, function(p)
				local had = isOn(p.Name)
				refresh(players(p))
				if had then
					call(el, get())
				end
			end)
		else
			refresh(opts.Options)
		end

		local function apply(v)
			selected = {}

			if v ~= nil then
				if multi and type(v) == "table" then
					for _, x in ipairs(v) do
						if not table.find(selected, x) then
							selected[#selected + 1] = x
						end
					end
				else
					selected = { v }
				end
			end

			display.Text = summary()
			for _, r in ipairs(rows or {}) do
				paintRow(r, .2)
			end
		end

		apply(opts.Default)

		local api = X.finish(el, {
			get = get,
			set = function(v, silent)
				apply(v)

				if not silent then
					if playerMode and not multi then
						call(el, v, Players:FindFirstChild(tostring(v)))
					else
						call(el, get())
					end
				end
			end,
			lock = function()
				setOpen(false)
			end,
		})

		api.Refresh = function(self, new)
			if not el.dead then
				refresh(new)
			end
			return self
		end

		api.Open = function(self)
			setOpen(true)
			return self
		end
		api.Close = function(self)
			setOpen(false)
			return self
		end
		api.GetOptions = function()
			return options
		end

		el.searchItems = function()
			local t = {}
			for _, o in ipairs(options) do
				t[#t + 1] = titleOf(o)
			end
			return t
		end

		el.revealItem = function(t)
			setOpen(true)

			for i, r in ipairs(rows) do
				if r.title == t then
					local k = scale.Scale
					tween(list, .35, { CanvasPosition = Vector2.new(0, math.max(0, (i - 2) * 32 * k)) })
					tween(r.btn, .2, { BackgroundTransparency = 0 })

					task.delay(1.4, function()
						if r.btn.Parent then
							paintRow(r, .4)
						end
					end)
				end
			end
		end

		return api
	end

	C.Input = function(sec, opts)
		local kind = mode(opts, "Text")
		local stepper = kind == "stepper"
		local submit = kind == "submit" or kind == "withsubmit"
		local numeric = stepper or opts.Numeric
		local lo, hi, step = tonumber(opts.Min) or -math.huge, tonumber(opts.Max) or math.huge, tonumber(opts.Step) or 1
		local value = stepper and math.clamp(tonumber(opts.Default) or (lo > -math.huge and lo or 0), lo, hi)
			or tostring(opts.Default or "")
		local el, tb

		el = X.element(sec, "Input", opts, {
			ctlW = stepper and 142 or submit and 250 or 180,
			ctlH = 32,
			stretch = not stepper,
		})

		local function str(v)
			if stepper then
				return (string.gsub(string.format("%.4f", v), "%.?0+$", ""))
			end
			return v
		end

		local function norm(v)
			if numeric then
				local n = tonumber(v)
				if stepper then
					return n and math.clamp(n, lo, hi) or value
				end
				return n and tostring(math.clamp(n, lo, hi)) or (v == "" and "" or value)
			end

			v = tostring(v or "")
			if opts.MaxLength then
				v = string.sub(v, 1, opts.MaxLength)
			end
			return v
		end

		local function set(v, silent)
			local old = value
			value = norm(v)
			tb.Text = str(value)
			if not silent and (old ~= value or submit) then
				call(el, value)
			end
		end

		if stepper then
			local f = X.field(el.ctl, 38, 0, 66, 32)
			tb = X.textbox(f, "", 13)
			tb.TextXAlignment = CENTER
			tb.Position = UDim2.fromOffset(4, 0)
			tb.Size = UDim2.new(1, -8, 1, 0)

			for i, s in ipairs({ -1, 1 }) do
				local m = X.mini(el.ctl, "", s < 0 and "minus" or "plus", nil, function()
					set(value + s * step)
				end)
				m.btn.Size = UDim2.fromOffset(32, 32)
				m.btn.Position = UDim2.fromOffset(i == 1 and 0 or 110, 0)
			end
		else
			local f = X.field(el.ctl, 0, 0, 10, 32)
			f.Size = UDim2.new(1, submit and -80 or 0, 1, 0)
			tb = X.textbox(f, opts.Placeholder or "Type here...", 12)

			if submit then
				local m = X.mini(el.ctl, opts.ButtonText or "Submit", nil, "silver", function()
					set(tb.Text)
					if opts.ClearOnSubmit then
						value = ""
						tb.Text = ""
					end
				end)

				m.btn.AnchorPoint = Vector2.new(1, 0)
				m.btn.Position = UDim2.fromScale(1, 0)
				m.btn.Size = UDim2.fromOffset(72, 32)
			end
		end

		tb.Text = str(value)

		tb.FocusLost:Connect(function(enter)
			if el.dead then
				return
			end
			if submit and not enter then
				return
			end
			set(tb.Text)
			if submit and opts.ClearOnSubmit then
				value = ""
				tb.Text = ""
			end
		end)

		if opts.Live and not submit then
			tb:GetPropertyChangedSignal("Text"):Connect(function()
				if tb:IsFocused() and tb.Text ~= str(value) then
					value = norm(tb.Text)
					call(el, value)
				end
			end)
		end

		return X.finish(el, {
			set = set,
			get = function()
				return submit and tb.Text or value
			end,
		})
	end

	local STATUS = {
		active = { GREEN, hex("#0E2E1B") },
		on = { GREEN, hex("#0E2E1B") },
		off = { GRAY, hex("#1E1E22") },
		premium = { INK, SILVER },
		error = { hex("#FF6B70"), hex("#2A1216") },
	}

	C.Label = function(sec, opts)
		local kind = mode(opts, "Normal")
		local badge = kind == "badge" or kind == "status" or opts.Status ~= nil
		local stats = kind == "stats"
		local pill, ptx, ps, value, el
		value = opts.Status or (badge and "Active") or nil
		local pw = stats and 72 or 70

		el = X.element(sec, "Label", opts, {
			ctlW = (badge or stats) and function()
				return pw
			end or 0,
			ctlH = 24,
			rowH = 40,
		})

		if badge or stats then
			pill = X.frame(el.ctl, 0, 0, 10, 24, hex("#1E1E22"), 12)
			pill.Size = UDim2.fromScale(1, 1)
			ps = stroke(pill, hex("#3A3A3E"), 1)
			ptx = text(pill, "", UDim2.new(), UDim2.fromScale(1, 1), 11, LIGHT, CENTER)
			ptx.ZIndex = 15
		end

		local function setStatus(v)
			value = tostring(v)
			local s = STATUS[string.lower(value)] or STATUS.off
			ptx.Text = value
			pw = math.max(54, math.ceil(X.textSize(value, 11, 300).X) + 24)
			tween(pill, .25, { BackgroundColor3 = s[2] })
			tween(ptx, .25, { TextColor3 = s[1] })
			tween(ps, .25, { Color = s[1] })
			ps.Transparency = .5
			el.relayout(false)
		end

		if badge then
			setStatus(value)
		end

		if stats then
			local which = string.lower(tostring(opts.Stat or "FPS"))
			local fn = function()
				value = which == "ping" and X.stats.ping or X.stats.fps
				ptx.Text = which == "ping" and value .. " ms" or value .. " FPS"
			end
			fn()
			X.statListeners[#X.statListeners + 1] = fn

			el.cleanups[#el.cleanups + 1] = function()
				local i = table.find(X.statListeners, fn)
				if i then
					table.remove(X.statListeners, i)
				end
			end
		end

		return X.finish(el, {
			get = function()
				if badge or stats then
					return value
				end
				return el.Title
			end,
			set = function(v)
				if badge then
					setStatus(v)
				elseif not stats then
					el.Title = tostring(v)
					el.refresh()
					el.relayout(true)
				end
			end,
		})
	end

	C.Paragraph = function(sec, opts)
		local btns, img, ratio = {}, nil, opts.ImageHeight or 110
		local el

		el = X.element(sec, "Paragraph", opts, {
			below = function(w)
				local y = 0
				if img then
					img.Size = UDim2.fromOffset(w, ratio)
					y = ratio
				end

				if #btns > 0 then
					if y > 0 then
						y = y + 8
					end
					local bw = math.floor((w - (#btns - 1) * 8) / #btns)
					for i, b in ipairs(btns) do
						b.btn.Position = UDim2.fromOffset((i - 1) * (bw + 8), y)
						b.btn.Size = UDim2.fromOffset(bw, 32)
					end
					y = y + 32
				end

				return y
			end,
		})

		if opts.Image then
			img = make(
				"ImageLabel",
				{
					BackgroundColor3 = FIELD,
					BorderSizePixel = 0,
					ScaleType = Enum.ScaleType.Crop,
					ZIndex = 13,
				},
				el.below
			)

			round(img, 8)
			X.loadImage(img, opts.Image)
		end

		for i, b in ipairs(opts.Buttons or {}) do
			btns[i] = X.mini(
				el.below,
				tostring(b.Title or "Button"),
				b.Icon,
				string.lower(tostring(b.Style or "")),
				function()
					X.call(b.Title, b.Callback)
				end
			)
		end

		return X.finish(el, {
			get = function()
				return { Title = el.Title, Desc = el.Desc }
			end,
			set = function(v)
				if type(v) ~= "table" then
					v = { Desc = v }
				end
				if v.Title ~= nil then
					el.Title = tostring(v.Title)
				end
				if v.Desc ~= nil then
					el.Desc = tostring(v.Desc)
				end
				if v.Image and img then
					X.loadImage(img, v.Image)
				end
				el.refresh()
				el.relayout(true)
			end,
		})
	end

	C.Divider = function(sec, opts)
		local value = opts.Title and tostring(opts.Title) or ""
		local l1, l2, tx
		opts = { Visible = opts.Visible, Title = nil }

		local el = X.element(sec, "Divider", opts, {
			flat = true,
			noHeader = true,
			full = true,
			below = function(w)
				local tw = value ~= "" and X.textSize(value, 11, 300).X + 20 or 0
				local lw = (w - tw) / 2
				l1.Size = UDim2.fromOffset(lw, 1)
				l2.Position = UDim2.fromOffset(lw + tw, 8)
				l2.Size = UDim2.fromOffset(lw, 1)
				tx.Position = UDim2.fromOffset(lw, 0)
				tx.Size = UDim2.fromOffset(tw, 16)
				return 16
			end,
		})

		l1 = X.frame(el.below, 0, 8, 1, 1, hex("#3A3A3E"))
		l2 = X.frame(el.below, 0, 8, 1, 1, hex("#3A3A3E"))
		tx = text(el.below, value, UDim2.new(), UDim2.new(), 11, DIM, CENTER)
		tx.ZIndex = 14

		local api = X.finish(el, {
			get = function()
				return value
			end,
			set = function(v)
				value = tostring(v or "")
				tx.Text = value
				el.relayout(false)
			end,
		})

		api.SetTitle = function(self, v)
			return self:Set(v)
		end
		return api
	end

	C.Keybind = function(sec, opts)
		local hold = string.lower(tostring(opts.Mode or "Toggle")) == "hold"
		local key = X.parseKey(opts.Default)
		local state = false
		local el, chip, dot

		local function setState(v)
			if state == v then
				return
			end
			state = v
			tween(dot, .2, { BackgroundColor3 = v and GREEN or hex("#3A3A42") })
			call(el, v, key and key.Name or "None")
		end

		el = X.element(sec, "Keybind", opts, {
			ctlW = 100,
			ctlH = 30,
			press = true,
			tap = function()
				if not hold then
					setState(not state)
				end
			end,
		})

		dot = X.frame(el.ctl, 0, 11, 8, 8, hex("#3A3A42"), 4)

		chip = X.keyChip(el, el.ctl, key, function(k)
			key = k
			if opts.Changed then
				X.call(el.Title, opts.Changed, k and k.Name or "None")
			end
		end)

		chip.btn.Size = UDim2.fromOffset(82, 30)
		chip.btn.Position = UDim2.fromOffset(18, 0)

		X.bind(el, {
			key = function()
				return key
			end,
			down = function()
				if hold then
					setState(true)
				else
					setState(not state)
				end
			end,
			up = function()
				if hold then
					setState(false)
				end
			end,
		})

		el.card.InputBegan:Connect(function(i)
			if hold and isPress(i) and not el.locked then
				setState(true)

				X.onRelease(function()
					if not el.dead then
						setState(false)
					end
				end)
			end
		end)

		local api = X.finish(el, {
			get = function()
				return key and key.Name or "None"
			end,
			set = function(v)
				key = X.parseKey(v)
				chip.setKey(key)
			end,
			lock = function()
				setState(false)
			end,
		})

		api.GetState = function()
			return state
		end
		api.SetState = function(self, v)
			setState(v and true or false)
			return self
		end
		return api
	end

	C.ColorPicker = function(sec, opts)
		local alphaOn = opts.Transparency ~= nil and opts.Transparency ~= false
		local alpha = type(opts.Transparency) == "number" and opts.Transparency or 0
		local color = typeof(opts.Default) == "Color3" and opts.Default
			or type(opts.Default) == "string" and hex(opts.Default) or Color3.new(1, 1, 1)
		local h, s, v = color:ToHSV()
		local open, rainbow = false, false
		local el, sv, svDot, hue, hueDot, al, alDot, alGrad, hexBox, sw, chev
		local H = 110

		local function fire()
			if alphaOn then
				call(el, color, alpha)
			else
				call(el, color)
			end
		end

		local function toHex()
			return string.format(
				"#%02X%02X%02X",
				math.floor(color.R * 255 + .5),
				math.floor(color.G * 255 + .5),
				math.floor(color.B * 255 + .5)
			)
		end

		local function render(t)
			color = Color3.fromHSV(h, s, v)
			sw.BackgroundColor3 = color
			sw.BackgroundTransparency = alpha
			sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
			local W = sv.Size.X.Offset
			tween(svDot, t, { Position = UDim2.fromOffset(s * W, (1 - v) * H) })
			tween(hueDot, t, { Position = UDim2.fromOffset(h * W, 7) })
			if al then
				al.BackgroundColor3 = color
				tween(alDot, t, { Position = UDim2.fromOffset(alpha * W, 7) })
			end
			if not hexBox:IsFocused() then
				hexBox.Text = toHex()
			end
		end

		local rowY = alphaOn and H + 60 or H + 34
		local rb, setRainbow

		el = X.element(sec, "ColorPicker", opts, {
			ctlW = 72,
			ctlH = 26,
			tap = function()
				open = not open
				tween(chev, .28, { Rotation = open and 180 or 0 })
				el.relayout(true)
			end,
			below = function(w)
				if not open then
					return 0
				end
				sv.Size = UDim2.fromOffset(w, H)
				hue.Size = UDim2.fromOffset(w, 14)
				if al then
					al.Size = UDim2.fromOffset(w, 14)
				end
				rb.Position = UDim2.fromOffset(w - 150, rowY)
				render(0)
				return rowY + 32
			end,
		})

		el.keepBelow = true
		local ck = X.frame(el.ctl, 0, 0, 46, 26, hex("#3E3E44"), 7)
		for i = 0, 3 do
			X.frame(ck, 3 + i * 10, (i % 2) * 10 + 3, 10, 10, hex("#8A8A92")).BackgroundTransparency = .4
		end

		sw = raw(
			"Frame",
			{
				Size = UDim2.fromOffset(46, 26),
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				ZIndex = 15,
			},
			el.ctl
		)

		round(sw, 7)
		stroke(sw, hex("#4A4A52"), 1)
		chev = X.icon(el.ctl, "chevron-down", 56, 6, 14, GRAY)

		sv = raw(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.fromOffset(100, H),
				BorderSizePixel = 0,
				ZIndex = 14,
			},
			el.below
		)

		round(sv, 8)

		local function shade(rot, c)
			local f = raw(
				"Frame",
				{
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = c,
					BorderSizePixel = 0,
					ZIndex = 15,
				},
				sv
			)

			round(f, 8)

			make(
				"UIGradient",
				{
					Rotation = rot,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, rot == 0 and 0 or 1),
						NumberSequenceKeypoint.new(1, rot == 0 and 1 or 0),
					}),
				},
				f
			)

			return f
		end

		shade(0, WHITE)
		shade(90, Color3.new(0, 0, 0)).ZIndex = 16

		local function dot(to, size)
			local d = raw(
				"Frame",
				{
					AnchorPoint = Vector2.new(.5, .5),
					Size = UDim2.fromOffset(size, size),
					BackgroundColor3 = WHITE,
					BorderSizePixel = 0,
					ZIndex = 18,
				},
				to
			)

			round(d, size / 2)

			local st = raw(
				"UIStroke",
				{
					Color = Color3.new(0, 0, 0),
					Thickness = 1.5,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				},
				d
			)

			st.Transparency = .3
			return d
		end

		svDot = dot(sv, 14)

		hue = raw(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				Position = UDim2.fromOffset(0, H + 10),
				Size = UDim2.fromOffset(100, 14),
				BackgroundColor3 = WHITE,
				BorderSizePixel = 0,
				ZIndex = 14,
			},
			el.below
		)

		round(hue, 7)
		local keys = {}
		for i = 0, 6 do
			keys[#keys + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i == 6 and 1 or i / 6, 1, 1))
		end
		raw("UIGradient", { Color = ColorSequence.new(keys) }, hue)
		hueDot = dot(hue, 18)

		if alphaOn then
			al = raw(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					Position = UDim2.fromOffset(0, H + 34),
					Size = UDim2.fromOffset(100, 14),
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					ZIndex = 14,
				},
				el.below
			)

			round(al, 7)
			stroke(al, hex("#3A3A3E"), 1)

			make(
				"UIGradient",
				{
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
				},
				al
			)

			alDot = dot(al, 18)
		end

		local hf = X.field(el.below, 0, rowY, 110, 30)
		hexBox = X.textbox(hf, "#FFFFFF", 12)

		rb = make(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.fromOffset(150, 30),
				BackgroundTransparency = 1,
				ZIndex = 14,
			},
			el.below
		)

		X.label(rb, "Rainbow", 0, 0, 90, 30, 12, GRAY, RIGHT)
		local rbRender = buildSwitch(rb, 100, 5)
		rbRender(false, 0)

		local function pick(b, fn)
			b.InputBegan:Connect(function(i)
				if not isPress(i) or el.locked then
					return
				end

				X.beginDrag(i, el.pane, function(p)
					if el.dead then
						return
					end
					local a, z = b.AbsolutePosition, b.AbsoluteSize
					fn(
						math.clamp((p.X - a.X) / math.max(1, z.X), 0, 1),
						math.clamp((p.Y - a.Y) / math.max(1, z.Y), 0, 1)
					)
					render(.08)
					fire()
				end)
			end)
		end

		pick(sv, function(x, y)
			s = x
			v = 1 - y
		end)
		pick(hue, function(x)
			setRainbow(false)
			h = math.min(x, .9999)
		end)

		if al then
			pick(al, function(x)
				alpha = x
			end)
		end

		setRainbow = function(on)
			if rainbow == on then
				return
			end
			rainbow = on
			rbRender(on, .6)
			if not on then
				return
			end
			if s < .05 then
				s = 1
			end
			if v < .05 then
				v = 1
			end

			task.spawn(function()
				while rainbow and el.alive() do
					h = (h + .008) % 1
					render(0)
					fire()
					task.wait(.05)
				end
			end)
		end

		rb.Activated:Connect(function()
			setRainbow(not rainbow)
		end)

		hexBox.FocusLost:Connect(function()
			local t = string.match(hexBox.Text, "^#?(%x%x%x%x%x%x)$")

			if t then
				h, s, v = hex("#" .. t):ToHSV()
				render(.2)
				fire()
			else
				hexBox.Text = toHex()
			end
		end)

		render(0)
		if opts.Rainbow then
			setRainbow(true)
		end

		local api = X.finish(el, {
			get = function()
				if alphaOn then
					return color, alpha
				end
				return color
			end,
			set = function(c, silent)
				if type(c) == "string" then
					c = hex(c)
				end
				if type(c) == "table" then
					alpha = tonumber(c.Transparency) or alpha
					c = c.Color
				end
				if typeof(c) == "Color3" then
					h, s, v = c:ToHSV()
				end
				render(.2)
				if not silent then
					fire()
				end
			end,
			save = function()
				return { hex = toHex(), alpha = alpha, rainbow = rainbow }
			end,
			load = function(d)
				if type(d) ~= "table" or not d.hex then
					return
				end
				alpha = tonumber(d.alpha) or alpha
				h, s, v = hex(d.hex):ToHSV()
				render(0)
				fire()
				setRainbow(d.rainbow == true)
			end,
			destroy = function()
				rainbow = false
			end,
		})

		api.SetRainbow = function(self, on)
			setRainbow(on and true or false)
			return self
		end
		return api
	end

	C.ProgressBar = function(sec, opts)
		local loading = mode(opts, "Percent") == "loading"
		local value = math.clamp(tonumber(opts.Default) or 0, 0, 100)
		local bar, fill, tx, el, W = nil, nil, nil, nil, 100

		el = X.element(sec, "ProgressBar", opts, {
			ctlW = loading and 0 or 46,
			ctlH = 20,
			below = function(w)
				W = w
				bar.Size = UDim2.fromOffset(w, 8)
				if not loading then
					stopTweens(fill)
					fill.Size = UDim2.fromOffset(w * value / 100, 8)
				end
				return 8
			end,
		})

		bar = X.frame(el.below, 0, 0, 100, 8, hex("#2F2F33"), 4)
		bar.ClipsDescendants = true
		fill = X.frame(bar, 0, 0, 0, 8, SILVER, 4)
		fill.ZIndex = 14

		if loading then
			task.spawn(function()
				while el.alive() do
					if el.visible and X.current() == el.pane.tab.name and main.Visible then
						local w = W * .35
						stopTweens(fill)
						fill.Size = UDim2.fromOffset(w, 8)
						fill.Position = UDim2.fromOffset(-w, 0)

						tween(
							fill,
							1.1,
							{ Position = UDim2.fromOffset(W, 0) },
							Enum.EasingStyle.Sine,
							Enum.EasingDirection.InOut
						)
					end

					task.wait(1.15)
				end
			end)
		else
			tx = X.label(el.ctl, value .. "%", 0, 0, 46, 20, 12, LIGHT, RIGHT)
		end

		return X.finish(el, {
			get = function()
				return loading and -1 or value
			end,
			set = function(v, silent)
				if loading then
					return
				end
				value = math.clamp(tonumber(v) or 0, 0, 100)
				tx.Text = math.floor(value + .5) .. "%"
				tween(fill, .35, { Size = UDim2.fromOffset(W * value / 100, 8) })
				if not silent then
					call(el, value)
				end
			end,
		})
	end

	C.Image = function(sec, opts)
		local kind = mode(opts, "Square")
		local img, src = nil, opts.Image
		local size = opts.Size or (kind == "avatar" and 72 or kind == "icon" and 28 or 120)

		local el = X.element(sec, "Image", opts, {
			noHeader = true,
			below = function(w)
				if kind == "banner" then
					local h = opts.Height or 110
					img.Size = UDim2.fromOffset(w, h)
					img.Position = UDim2.new()
					return h
				end

				local z = math.min(size, w)
				img.Size = UDim2.fromOffset(z, z)
				img.Position = UDim2.fromOffset((w - z) / 2, 0)
				return z
			end,
		})

		img = make(
			"ImageLabel",
			{
				BackgroundColor3 = FIELD,
				BackgroundTransparency = kind == "icon" and 1 or 0,
				BorderSizePixel = 0,
				ScaleType = kind == "icon" and Enum.ScaleType.Fit or Enum.ScaleType.Crop,
				ZIndex = 13,
			},
			el.below
		)

		round(img, kind == "avatar" and 200 or 8)

		if kind == "icon" then
			setColor(img, "ImageColor3", LIGHT)
			X.setIcon(img, src)
		else
			if kind == "avatar" and src == nil then
				src = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150"
			end
			X.loadImage(img, src)
		end

		return X.finish(el, {
			get = function()
				return src
			end,
			set = function(v)
				src = v

				if kind == "icon" then
					X.setIcon(img, v)
				else
					X.loadImage(img, v)
				end
			end,
		})
	end

	C.Profile = function(sec, opts)
		local p = opts.Player or player
		local stats = mode(opts, "Normal") == "stats" or opts.Stats == true
		local vals = {}
		local cells = {}
		local av, un, dn, el, btn

		local function info()
			return {
				{ "User ID", p.UserId },
				{ "Account Age", (p.AccountAge or 0) .. " days" },
				{ "Username", "@" .. p.Name },
				{ "Status", X.plan or PLAN },
			}
		end

		opts.Title = nil
		opts.Desc = nil

		el = X.element(sec, "Profile", opts, {
			noHeader = true,
			below = function(w)
				dn.Size = UDim2.fromOffset(w - 58 - (btn and 78 or 0), 18)
				un.Size = UDim2.fromOffset(w - 58 - (btn and 78 or 0), 16)
				if btn then
					btn.btn.Position = UDim2.fromOffset(w - 72, 8)
				end
				if not stats then
					return 46
				end
				local cw = math.floor((w - GAP) / 2)
				for i, c in ipairs(cells) do
					c.Size = UDim2.fromOffset(cw, 44)
					c.Position = UDim2.fromOffset((i - 1) % 2 * (cw + GAP), 56 + math.floor((i - 1) / 2) * 52)
				end
				return 56 + 96
			end,
		})

		av = make(
			"ImageLabel",
			{
				Size = UDim2.fromOffset(46, 46),
				BackgroundColor3 = FIELD,
				BorderSizePixel = 0,
				ZIndex = 13,
			},
			el.below
		)

		round(av, 23)
		stroke(av, hex("#4A4A52"), 1)
		dn = X.label(el.below, "", 58, 5, 100, 18, 14, LIGHT)
		un = X.label(el.below, "", 58, 24, 100, 16, 11, GRAY)

		if opts.Copy then
			btn = X.mini(el.below, "Copy", "copy", nil, function(m)
				flash(
					m,
					copyText(string.lower(tostring(opts.CopyValue or "")) == "username" and p.Name
						or p.UserId),
					"Copy",
					"copy"
				)
			end)

			btn.btn.Size = UDim2.fromOffset(72, 30)
		end

		if stats then
			for i, row in ipairs(info()) do
				local c = X.field(el.below, 0, 0, 10, 44)
				cells[i] = c
				X.label(c, row[1], 10, 6, 140, 14, 10, DIM)
				vals[i] = X.label(c, "", 10, 21, 140, 16, 12, LIGHT)
				vals[i].Size = UDim2.new(1, -20, 0, 16)
			end
		end

		local function refresh()
			X.loadImage(av, "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=150&h=150")
			dn.Text = p.DisplayName
			un.Text = "@" .. p.Name

			if stats then
				for i, row in ipairs(info()) do
					vals[i].Text = tostring(row[2])
				end
			end
		end

		refresh()

		X.planListeners[#X.planListeners + 1] = function()
			if not el.dead then
				refresh()
			end
		end

		return X.finish(el, {
			get = function()
				return {
					UserId = p.UserId,
					Name = p.Name,
					DisplayName = p.DisplayName,
					AccountAge = p.AccountAge,
				}
			end,
			set = function(v)
				if typeof(v) == "Instance" then
					p = v
					refresh()
				end
			end,
		})
	end

	C.CodeBlock = function(sec, opts)
		local code = tostring(opts.Code or "")
		local canCopy = opts.Copy ~= false
		local canRun = opts.Execute == true
		local field, sc, lbl, el

		local function size()
			local lines, longest = 1, 0
			for l in string.gmatch(code .. "\n", "([^\n]*)\n") do
				longest = math.max(longest, #l)
			end
			for _ in string.gmatch(code, "\n") do
				lines = lines + 1
			end
			return longest * 7.4 + 24, lines * 15 + 16
		end

		el = X.element(sec, "CodeBlock", opts, {
			ctlW = (canCopy and 78 or 0) + (canRun and 94 or 0),
			ctlH = 30,
			full = true,
			title = "Code",
			below = function(w)
				local _, h = size()
				h = math.clamp(h, 46, opts.Height or 150)
				field.Size = UDim2.fromOffset(w, h)
				return h
			end,
		})

		field = X.field(el.below, 0, 0, 100, 50)

		sc = make(
			"ScrollingFrame",
			{
				Position = UDim2.fromOffset(1, 1),
				Size = UDim2.new(1, -2, 1, -2),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 3,
				ScrollBarImageColor3 = hex("#3A3A42"),
				CanvasSize = UDim2.new(),
				ZIndex = 14,
			},
			field
		)

		lbl = text(sc, "", UDim2.fromOffset(10, 8), UDim2.new(), 12, hex("#C8C8D0"))
		lbl.ZIndex = 15
		lbl.TextYAlignment = Enum.TextYAlignment.Top
		pcall(function()
			lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
		end)

		local function show_()
			local w, h = size()
			lbl.Text = code
			lbl.Size = UDim2.fromOffset(w, h)
			sc.CanvasSize = UDim2.fromOffset(w, h)
		end

		show_()

		if canCopy then
			local m

			m = X.mini(el.ctl, "Copy", "copy", nil, function()
				local ok = copyText(code)
				flash(m, ok, "Copy", "copy")
				if ok and opts.OnCopy then
					X.call(el.Title, opts.OnCopy, code)
				end
			end)

			m.btn.Size = UDim2.fromOffset(78, 30)
		end

		if canRun then
			local m

			m = X.mini(el.ctl, "Execute", "play", "silver", function()
				local ok, err = X.execute(code, el.Title)
				m.set(ok and "Done" or "Error", ok and "check" or "x")

				task.delay(1.2, function()
					if m.btn.Parent then
						m.set("Execute", "play")
					end
				end)

				call(el, ok, err)
			end)

			m.btn.Size = UDim2.fromOffset(86, 30)
			m.btn.Position = UDim2.fromOffset(canCopy and 86 or 0, 0)
		end

		return X.finish(el, {
			get = function()
				return code
			end,
			set = function(v)
				code = tostring(v)
				show_()
				el.relayout(true)
			end,
		})
	end

	function X.execute(code, name)
		local fn, err = loadstring(code)
		if not fn then
			warn("[XYRO] " .. tostring(name) .. ": " .. tostring(err))
			return false, err
		end

		task.spawn(function()
			local ok, e = pcall(fn)
			if not ok then
				warn("[XYRO] " .. tostring(name) .. ": " .. tostring(e))
			end
		end)

		return true
	end

	local function optList(o)
		local t = {}

		for i, v in ipairs(o or {}) do
			t[i] = type(v) == "table" and {
				title = tostring(v.Title or v.Value),
				value = v.Value == nil and v.Title or v.Value,
				icon = v.Icon,
			} or { title = tostring(v), value = v }
		end

		return t
	end

	C.Radio = function(sec, opts)
		local list = optList(opts.Options)
		local value = opts.Default
		if value == nil and list[1] then
			value = list[1].value
		end
		local rows = {}
		local el

		el = X.element(sec, "Radio", opts, {
			below = function(w)
				for i, r in ipairs(rows) do
					r.btn.Size = UDim2.fromOffset(w, 34)
					r.btn.Position = UDim2.fromOffset(0, (i - 1) * 38)
				end
				return math.max(0, #rows * 38 - 4)
			end,
		})

		local function render(t)
			for _, r in ipairs(rows) do
				local on = r.value == value
				tween(r.stroke, t, { Color = on and SILVER or hex("#2A2A2E") })
				tween(r.tx, t, { TextColor3 = on and LIGHT or GRAY })
				tween(r.ring, t, { Color = on and SILVER or hex("#55555F") })
				tween(r.dot, t, { Size = UDim2.fromOffset(on and 8 or 0, on and 8 or 0) }, back)
				if r.icon then
					tween(r.icon, t, { ImageColor3 = on and LIGHT or GRAY })
				end
			end
		end

		local function set(v, silent)
			local ok = false

			for _, r in ipairs(rows) do
				if r.value == v then
					ok = true
				end
			end

			if not ok or v == value then
				return
			end
			value = v
			render(.25)
			if not silent then
				call(el, v)
			end
		end

		for i, o in ipairs(list) do
			local b = make(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					BackgroundColor3 = FIELD,
					BorderSizePixel = 0,
					ZIndex = 13,
				},
				el.below
			)

			round(b, 8)
			local r = { btn = b, value = o.value, stroke = stroke(b, hex("#2A2A2E"), 1) }
			local ring = X.frame(b, 10, 9, 16, 16, FIELD, 8)
			ring.ZIndex = 14
			r.ring = stroke(ring, hex("#55555F"), 1.5)
			r.dot = X.frame(ring, 8, 8, 0, 0, SILVER, 4)
			r.dot.AnchorPoint = Vector2.new(.5, .5)
			r.dot.ZIndex = 15
			if o.icon then
				r.icon = X.icon(b, o.icon, 36, 9, 16, GRAY)
			end

			r.tx = text(
				b,
				o.title,
				UDim2.fromOffset(o.icon and 60 or 36, 0),
				UDim2.new(1, -70, 1, 0),
				12,
				GRAY
			)

			r.tx.ZIndex = 14
			b.Activated:Connect(function()
				set(o.value)
			end)
			rows[i] = r
		end

		render(0)

		return X.finish(el, {
			get = function()
				return value
			end,
			set = set,
		})
	end

	C.Segmented = function(sec, opts)
		local list = optList(opts.Options)
		local value = opts.Default
		if value == nil and list[1] then
			value = list[1].value
		end
		local segs = {}
		local el, bar, ind, W = nil, nil, nil, 0

		local function index()
			for i, s in ipairs(segs) do
				if s.value == value then
					return i
				end
			end

			return 1
		end

		local function render(t)
			local sw = (W - 6) / math.max(1, #segs)
			tween(ind, t, {
				Position = UDim2.fromOffset(3 + (index() - 1) * sw, 3),
				Size = UDim2.fromOffset(sw, 28),
			})

			for _, s in ipairs(segs) do
				local on = s.value == value
				tween(s.tx, t, { TextColor3 = on and INK or GRAY })
				if s.icon then
					tween(s.icon, t, { ImageColor3 = on and INK or GRAY })
				end
			end
		end

		el = X.element(sec, "Segmented", opts, {
			noHeader = true,
			below = function(w)
				W = w
				bar.Size = UDim2.fromOffset(w, 34)
				local sw = (w - 6) / math.max(1, #segs)
				for i, s in ipairs(segs) do
					s.btn.Position = UDim2.fromOffset(3 + (i - 1) * sw, 3)
					s.btn.Size = UDim2.fromOffset(sw, 28)
				end
				render(0)
				return 34
			end,
		})

		bar = X.field(el.below, 0, 0, 100, 34)
		ind = X.frame(bar, 3, 3, 50, 28, SILVER, 6)
		ind.ZIndex = 14

		local function set(v, silent)
			local ok = false

			for _, s in ipairs(segs) do
				if s.value == v then
					ok = true
				end
			end

			if not ok or v == value then
				return
			end
			value = v
			render(.3)
			if not silent then
				call(el, v)
			end
		end

		for i, o in ipairs(list) do
			local b = make(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					BackgroundTransparency = 1,
					ZIndex = 15,
				},
				bar
			)

			local s = { btn = b, value = o.value }

			s.tx = text(
				b,
				o.title,
				UDim2.fromOffset(o.icon and 10 or 0, 0),
				UDim2.fromScale(1, 1),
				12,
				GRAY,
				CENTER
			)

			s.tx.ZIndex = 16
			s.tx.TextTruncate = Enum.TextTruncate.AtEnd

			if o.icon then
				s.icon = X.icon(b, o.icon, 0, 0, 14, GRAY)
				s.icon.AnchorPoint = Vector2.new(.5, .5)
				s.icon.Position = UDim2.new(.5, -X.textSize(o.title, 12, 300).X / 2 - 2, .5, 0)
				s.icon.ZIndex = 16
			end

			b.Activated:Connect(function()
				set(o.value)
			end)
			segs[i] = s
		end

		return X.finish(el, {
			get = function()
				return value
			end,
			set = set,
		})
	end

	local function scroller(el, h)
		local f = X.field(el.below, 0, 0, 100, h)

		local s = make(
			"ScrollingFrame",
			{
				Position = UDim2.fromOffset(1, 1),
				Size = UDim2.new(1, -2, 1, -2),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 3,
				ScrollBarImageColor3 = hex("#3A3A42"),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				CanvasSize = UDim2.new(),
				ZIndex = 14,
			},
			f
		)

		return f, s
	end

	C.List = function(sec, opts)
		local playerMode = mode(opts, "Normal") == "player"
		local items = {}
		local f, s, el, build
		local rh = playerMode and 38 or 32

		el = X.element(sec, "List", opts, {
			full = opts.FullWidth,
			below = function(w)
				local h = math.clamp(math.max(1, #items) * rh + 6, rh + 6, opts.Height or 160)
				f.Size = UDim2.fromOffset(w, h)
				return h
			end,
		})

		f, s = scroller(el, 60)

		build = function()
			clear(s)

			for i, it in ipairs(items) do
				local row = make(
					"TextButton",
					{
						Text = "",
						AutoButtonColor = false,
						Position = UDim2.fromOffset(3, 3 + (i - 1) * rh),
						Size = UDim2.new(1, -9, 0, rh - 2),
						BackgroundColor3 = hex("#26262C"),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ZIndex = 15,
					},
					s
				)

				round(row, 6)
				local t, sub, x = it, nil, 10

				if type(it) == "table" then
					t, sub = it.Title, it.Desc
					if it.Icon then
						X.icon(row, it.Icon, 10, rh / 2 - 8, 14, GRAY).ZIndex = 16
						x = 32
					end
				end

				if playerMode then
					local av = make(
						"ImageLabel",
						{
							Position = UDim2.fromOffset(6, 5),
							Size = UDim2.fromOffset(26, 26),
							BackgroundColor3 = CARD,
							BorderSizePixel = 0,
							ZIndex = 16,
							Image = "rbxthumb://type=AvatarHeadShot&id=" .. it.Player.UserId .. "&w=48&h=48",
						},
						row
					)

					round(av, 13)
					x = 42
				end

				text(
					row,
					tostring(t),
					UDim2.fromOffset(x, 0),
					UDim2.new(sub and .6 or 1, -x - 6, 1, 0),
					12,
					LIGHT
				).ZIndex = 16

				if sub then
					local r = text(
						row,
						tostring(sub),
						UDim2.new(.6, 0, 0, 0),
						UDim2.new(.4, -10, 1, 0),
						11,
						DIM,
						RIGHT
					)

					r.ZIndex = 16
					r.TextTruncate = Enum.TextTruncate.AtEnd
				end

				row.MouseEnter:Connect(function()
					tween(row, .12, { BackgroundTransparency = .3 })
				end)
				row.MouseLeave:Connect(function()
					tween(row, .2, { BackgroundTransparency = 1 })
				end)

				row.Activated:Connect(function()
					if playerMode then
						call(el, it.Player.Name, it.Player)
					else
						call(el, it, i)
					end
				end)
			end

			if #items == 0 then
				text(s, "Empty", UDim2.fromOffset(10, 3), UDim2.new(1, -20, 0, rh - 2), 12, DIM).ZIndex = 15
			end
			s.CanvasSize = UDim2.fromOffset(0, #items * rh + 6)
		end

		local function setItems(t)
			items = t
			build()
			el.relayout(false)
		end

		local api = X.finish(el, {
			get = function()
				return items
			end,
			set = function(v)
				if not playerMode and type(v) == "table" then
					setItems(v)
				end
			end,
		})

		api.Add = function(self, it)
			if not playerMode and not el.dead then
				items[#items + 1] = it
				setItems(items)
			end
			return self
		end

		api.Remove = function(self, i)
			if not playerMode and items[i] and not el.dead then
				table.remove(items, i)
				setItems(items)
			end
			return self
		end

		if playerMode then
			local function sync(skip)
				local t = {}

				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= skip then
						t[#t + 1] = { Title = p.DisplayName, Desc = "@" .. p.Name, Player = p }
					end
				end

				setItems(t)
			end

			sync()
			el.conn(Players.PlayerAdded, function()
				sync()
			end)
			el.conn(Players.PlayerRemoving, function(p)
				sync(p)
			end)
		else
			setItems({ table.unpack(opts.Items or {}) })
		end

		return api
	end

	C.Table = function(sec, opts)
		local cols, rows = opts.Columns or {}, { table.unpack(opts.Rows or {}) }
		local f, s, el, head

		el = X.element(sec, "Table", opts, {
			full = true,
			below = function(w)
				local h = math.clamp(#rows * 30 + 36, 66, opts.Height or 170)
				f.Size = UDim2.fromOffset(w, h)
				return h
			end,
		})

		f, s = scroller(el, 60)
		s.Position = UDim2.fromOffset(1, 31)
		s.Size = UDim2.new(1, -2, 1, -32)

		head = make(
			"Frame",
			{
				Size = UDim2.new(1, 0, 0, 30),
				BackgroundColor3 = hex("#1E1E22"),
				BorderSizePixel = 0,
				ZIndex = 14,
			},
			f
		)

		round(head, 8)
		local n = math.max(1, #cols)

		local function cell(to, str, i, c, z)
			local t = text(
				to,
				tostring(str == nil and "" or str),
				UDim2.new((i - 1) / n, 10, 0, 0),
				UDim2.new(1 / n, -14, 1, 0),
				11,
				c
			)

			t.ZIndex = z
			t.TextTruncate = Enum.TextTruncate.AtEnd
		end

		for i, c in ipairs(cols) do
			cell(head, c, i, GRAY, 15)
		end

		local function build()
			clear(s)

			for r, row in ipairs(rows) do
				local b = make(
					"TextButton",
					{
						Text = "",
						AutoButtonColor = false,
						Position = UDim2.fromOffset(0, (r - 1) * 30),
						Size = UDim2.new(1, 0, 0, 30),
						BackgroundColor3 = hex("#1A1A1E"),
						BackgroundTransparency = r % 2 == 0 and .2 or 1,
						BorderSizePixel = 0,
						ZIndex = 14,
					},
					s
				)

				for i = 1, n do
					cell(b, row[i], i, LIGHT, 15)
				end
				b.Activated:Connect(function()
					call(el, row, r)
				end)
			end

			s.CanvasSize = UDim2.fromOffset(0, #rows * 30 + 4)
		end

		local function setRows(t)
			rows = t
			build()
			el.relayout(false)
		end

		build()

		local api = X.finish(el, {
			get = function()
				return rows
			end,
			set = function(v)
				if type(v) == "table" then
					setRows(v)
				end
			end,
		})

		api.AddRow = function(self, r)
			if not el.dead then
				rows[#rows + 1] = r
				setRows(rows)
			end
			return self
		end

		api.RemoveRow = function(self, i)
			if rows[i] and not el.dead then
				table.remove(rows, i)
				setRows(rows)
			end
			return self
		end

		return api
	end

	C.Log = function(sec, opts)
		local maxN, lines, labels = opts.MaxLines or 100, {}, {}
		local f, s, el

		local COL = {
			info = GRAY,
			success = GREEN,
			warning = hex("#E8C46A"),
			error = hex("#FF6B70"),
		}

		el = X.element(sec, "Log", opts, {
			full = true,
			ctlW = 74,
			title = "Console",
			below = function(w)
				local h = opts.Height or 140
				f.Size = UDim2.fromOffset(w, h)
				return h
			end,
		})

		f, s = scroller(el, 60)

		local function place()
			for i, l in ipairs(labels) do
				l.Position = UDim2.fromOffset(10, 6 + (i - 1) * 17)
			end
			s.CanvasSize = UDim2.fromOffset(0, #labels * 17 + 12)
			local k = scale.Scale
			tween(s, .2, {
				CanvasPosition = Vector2.new(0, math.max(0, (#labels * 17 + 12) * k - s.AbsoluteSize.Y)),
			})
		end

		local function add(msg, kind)
			kind = string.lower(tostring(kind or "info"))
			local str = "[" .. os.date("%H:%M:%S") .. "] " .. tostring(msg)
			lines[#lines + 1] = str
			local l = text(s, str, UDim2.new(), UDim2.new(1, -20, 0, 17), 11, COL[kind] or GRAY)
			l.ZIndex = 15
			l.TextTruncate = Enum.TextTruncate.AtEnd
			labels[#labels + 1] = l

			if #lines > maxN then
				table.remove(lines, 1)
				local o = table.remove(labels, 1)
				forget(o)
				o:Destroy()
			end

			place()
		end

		local function wipe()
			lines = {}
			labels = {}
			clear(s)
			place()
		end

		local m = X.mini(el.ctl, "Clear", "trash-2", nil, wipe)
		m.btn.Size = UDim2.fromOffset(74, 30)

		local api = X.finish(el, {
			get = function()
				return lines
			end,
			set = function(v)
				wipe()

				if type(v) == "table" then
					for _, l in ipairs(v) do
						add(l)
					end
				elseif v ~= nil then
					add(v)
				end
			end,
		})

		api.Add = function(self, msg, kind)
			if not el.dead then
				add(msg, kind)
			end
			return self
		end

		api.Clear = function(self)
			if not el.dead then
				wipe()
			end
			return self
		end

		return api
	end

	C.Viewport = function(sec, opts)
		local vp, cam, world, model, el
		local yaw, pitch, dist, center = 0, .15, 8, Vector3.new()
		local spin = opts.AutoRotate ~= false
		local dragging = false

		el = X.element(sec, "Viewport", opts, {
			below = function(w)
				local h = opts.Height or 160
				vp.Size = UDim2.fromOffset(w, h)
				return h
			end,
		})

		vp = make(
			"ViewportFrame",
			{
				BackgroundColor3 = FIELD,
				BorderSizePixel = 0,
				Ambient = Color3.fromRGB(190, 190, 200),
				LightColor = Color3.fromRGB(255, 255, 255),
				LightDirection = Vector3.new(-1, -1.5, -1),
				ZIndex = 13,
			},
			el.below
		)

		round(vp, 8)
		cam = make("Camera", { FieldOfView = 45 }, vp)
		vp.CurrentCamera = cam
		world = make("WorldModel", {}, vp)

		local function aim()
			local dir = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
			cam.CFrame = CFrame.new(center + dir * dist, center)
		end

		local function setModel(src)
			if type(src) == "function" then
				local ok, r = pcall(src)
				src = ok and r or nil
			end
			if model then
				model:Destroy()
				model = nil
			end
			if typeof(src) ~= "Instance" then
				return
			end
			local old = src.Archivable
			src.Archivable = true
			local ok, c = pcall(function()
				return src:Clone()
			end)
			src.Archivable = old
			if not ok or not c then
				return
			end

			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("LuaSourceContainer") or d:IsA("Sound") then
					d:Destroy()
				end
			end

			c.Parent = world
			model = c

			if c:IsA("Model") then
				local cf, size = c:GetBoundingBox()
				center = cf.Position
				dist = math.max(size.X, size.Y, size.Z) * 1.55 + 1
			elseif c:IsA("BasePart") then
				center = c.Position
				dist = c.Size.Magnitude * 1.5 + 1
			end

			aim()
		end

		local ok = pcall(setModel, opts.Model)
		if not ok then
			warn("[XYRO] Viewport: model failed to load")
		end

		el.conn(game:GetService("RunService").RenderStepped, function(dt)
			if spin and model and not dragging and el.visible and main.Visible
				and X.current() == el.pane.tab.name then
				yaw = yaw + (dt or .016) * .7
				aim()
			end
		end)

		local hit = make(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 14,
			},
			vp
		)

		hit.InputBegan:Connect(function(i)
			if not isPress(i) or el.locked then
				return
			end
			local last = i.Position
			dragging = true

			X.beginDrag(
				i,
				el.pane,
				function(p)
					yaw = yaw - (p.X - last.X) * .012
					pitch = math.clamp(pitch + (p.Y - last.Y) * .01, -1.2, 1.2)
					last = p
					aim()
				end,
				function()
					dragging = false
				end
			)
		end)

		local api = X.finish(el, {
			get = function()
				return model
			end,
			set = function(v)
				pcall(setModel, v)
			end,
		})

		api.SetAutoRotate = function(self, v)
			spin = v and true or false
			return self
		end
		return api
	end

	C.Chart = function(sec, opts)
		local bars = mode(opts, "Line") == "bar"
		local data = { table.unpack(opts.Data or {}) }
		local maxN = opts.MaxPoints or 24
		local H = opts.Height or 120
		local f, el, hiL, loL, nowL, W = nil, nil, nil, nil, nil, 200
		local segs, dot = {}, nil
		while #data > maxN do
			table.remove(data, 1)
		end

		local function render(t)
			local lo, hi = opts.Min, opts.Max

			if lo == nil or hi == nil then
				local a, b = math.huge, -math.huge
				for _, v in ipairs(data) do
					a = math.min(a, v)
					b = math.max(b, v)
				end
				if a > b then
					a, b = 0, 1
				end
				if bars then
					a = math.min(a, 0)
				end
				lo = lo or a
				hi = hi or b
			end

			if hi == lo then
				hi = lo + 1
			end
			hiL.Text = tostring(math.floor(hi * 10 + .5) / 10)
			loL.Text = tostring(math.floor(lo * 10 + .5) / 10)
			nowL.Text = data[#data] ~= nil
				and tostring(math.floor(data[#data] * 10 + .5) / 10) .. (opts.Suffix or "") or "-"
			local x0, w, h = 38, W - 50, H - 24
			local n = #data

			local function pt(i)
				return x0 + (n > 1 and (i - 1) / (n - 1) * w or 0), 12 + (1 - math.clamp((data[i] - lo) / (hi - lo), 0, 1)) * h
			end

			local count = bars and n or math.max(0, n - 1)

			for i = 1, math.max(count, #segs) do
				local s = segs[i]

				if i <= count then
					local fresh = not s

					if fresh then
						s = X.frame(f, x0, H - 12, bars and 4 or 1, 2, SILVER, bars and 3 or 1)
						s.AnchorPoint = Vector2.new(.5, bars and 1 or .5)
						s.ZIndex = 15
						segs[i] = s
					end

					s.Visible = true

					if bars then
						local bw = math.max(3, w / n * .62)
						local _, y = pt(i)
						tween(s, fresh and 0 or t, {
							Position = UDim2.fromOffset(x0 + (i - .5) * w / n, H - 12),
							Size = UDim2.fromOffset(bw, math.max(2, H - 12 - y)),
						})
					else
						local x1, y1 = pt(i)
						local x2, y2 = pt(i + 1)
						local dx, dy = x2 - x1, y2 - y1

						tween(s, fresh and 0 or t, {
							Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
							Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1, 2.5),
							Rotation = math.deg(math.atan2(dy, dx)),
						})
					end
				elseif s then
					s.Visible = false
				end
			end

			dot.Visible = not bars and n > 0
			if n > 0 and not bars then
				local x, y = pt(n)
				tween(dot, t, { Position = UDim2.fromOffset(x, y) })
			end
		end

		el = X.element(sec, "Chart", opts, {
			full = true,
			ctlW = 80,
			ctlH = 20,
			title = "Chart",
			below = function(w)
				W = w
				f.Size = UDim2.fromOffset(w, H)
				render(0)
				return H
			end,
		})

		f = X.field(el.below, 0, 0, 100, H)
		f.ClipsDescendants = true
		nowL = X.label(el.ctl, "", 0, 0, 80, 20, 13, LIGHT, RIGHT)
		for i = 0, 2 do
			local g = X.frame(f, 38, 12 + (H - 24) * i / 2, 1, 1, hex("#26262C"))
			g.Size = UDim2.new(1, -50, 0, 1)
		end
		hiL = X.label(f, "", 4, 5, 30, 14, 9, DIM, RIGHT)
		loL = X.label(f, "", 4, H - 19, 30, 14, 9, DIM, RIGHT)
		dot = X.frame(f, 0, 0, 7, 7, LIGHT, 4)
		dot.AnchorPoint = Vector2.new(.5, .5)
		dot.ZIndex = 16

		local api = X.finish(el, {
			get = function()
				return { table.unpack(data) }
			end,
			set = function(v)
				if type(v) == "table" then
					data = { table.unpack(v) }
					while #data > maxN do
						table.remove(data, 1)
					end
					render(.35)
				end
			end,
		})

		api.Push = function(self, v)
			v = tonumber(v)

			if v and not el.dead then
				data[#data + 1] = v
				if #data > maxN then
					table.remove(data, 1)
				end
				render(.3)
			end

			return self
		end

		return api
	end
end)()

;(function()
	local Http = game:GetService("HttpService")
	local SILVER, INK, FIELD = X.SILVER, X.INK, X.FIELD
	local CENTER = Enum.TextXAlignment.Center
	local back = Enum.EasingStyle.Back
	local RED, YELLOW = hex("#E5484D"), hex("#E8C46A")

	local notes = {}

	local KIND = {
		info = { "info", SILVER },
		success = { "check", GREEN },
		warning = { "triangle-alert", YELLOW },
		error = { "x", RED },
	}

	local function noteScale()
		return math.max(base, .8)
	end

	local function stack()
		local y = 52
		local s = noteScale()
		for _, n in ipairs(notes) do
			tween(n.frame, .35, { Position = UDim2.new(1, -12, 0, y) })
			y = y + n.h * s + 8
		end
	end

	window.Notify = function(self, o)
		o = type(o) == "table" and o or { Title = tostring(o) }
		local k = KIND[string.lower(tostring(o.Type or "Info"))] or KIND.info
		local s = noteScale()
		local desc = o.Desc and tostring(o.Desc) or ""
		local dh = desc ~= "" and math.ceil(X.textSize(desc, 11, 200).Y) + 2 or 0
		local btns = o.Buttons or {}
		local h = math.max(48, dh + 40) + (#btns > 0 and 40 or 0)
		while #notes >= 4 do
			notes[1].close()
		end

		local f = make(
			"CanvasGroup",
			{
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 290, 0, 52),
				Size = UDim2.fromOffset(264, h),
				BackgroundColor3 = hex("#101013"),
				BorderSizePixel = 0,
				ZIndex = 400,
			},
			gui
		)

		round(f, 12)
		stroke(f, hex("#4A4A52"), 1)
		make("UIScale", { Scale = s }, f)
		local bg = box(f, 12, 12, 24, 24, hex("#1E1E22"), 8)
		bg.ZIndex = 401
		local ic = lucideIcon(bg, k[1], 5, 5, 14, k[2])
		ic.ZIndex = 402

		text(
			f,
			tostring(o.Title or "Notification"),
			UDim2.fromOffset(46, dh > 0 and 10 or 15),
			UDim2.fromOffset(188, 18),
			13
		).ZIndex = 402

		if dh > 0 then
			local d = text(f, desc, UDim2.fromOffset(46, 29), UDim2.fromOffset(204, dh), 11, GRAY)
			d.ZIndex = 402
			d.TextWrapped = true
			d.TextYAlignment = Enum.TextYAlignment.Top
		end

		local bar = box(f, 0, 0, 264, 2, k[2])
		bar.Position = UDim2.new(0, 0, 1, -2)
		bar.ZIndex = 403
		local n = { frame = f, h = h }
		local dead = false

		function n.close()
			if dead then
				return
			end
			dead = true
			local i = table.find(notes, n)
			if i then
				table.remove(notes, i)
			end

			tween(
				f,
				.3,
				{
					Position = UDim2.new(1, 290, 0, f.Position.Y.Offset),
					GroupTransparency = 1,
				},
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.In
			)

			task.delay(.32, function()
				for _, d in ipairs(f:GetDescendants()) do
					forget(d)
				end
				forget(f)
				f:Destroy()
			end)

			stack()
		end

		local hit = make(
			"TextButton",
			{
				Text = "",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 403,
			},
			f
		)

		hit.Activated:Connect(function()
			if o.Callback then
				X.call(o.Title, o.Callback)
			end
			n.close()
		end)

		if #btns > 0 then
			local bw = math.floor((264 - 24 - (#btns - 1) * 8) / #btns)

			for i, b in ipairs(btns) do
				local m = X.mini(
					f,
					tostring(b.Title or "OK"),
					b.Icon,
					i == 1 and "silver" or nil,
					function()
						X.call(b.Title, b.Callback)
						n.close()
					end
				)

				m.btn.Position = UDim2.fromOffset(12 + (i - 1) * (bw + 8), h - 42)
				m.btn.Size = UDim2.fromOffset(bw, 30)
				m.btn.ZIndex = 404
				m.text.ZIndex = 405
				m.icon.ZIndex = 405
			end
		end

		notes[#notes + 1] = n
		f.Position = UDim2.new(1, 290, 0, 52)
		stack()
		local time_ = o.Duration == nil and 4 or o.Duration

		if type(time_) == "number" and time_ > 0 then
			tween(bar, time_, { Size = UDim2.fromOffset(0, 2) }, Enum.EasingStyle.Linear)
			task.delay(time_, n.close)
		else
			bar.Visible = false
		end

		return {
			Close = function()
				n.close()
			end,
		}
	end

	window.CreateDialog = function(self, o)
		o = type(o) == "table" and o or {}
		local kind = X.mode(o, "Confirm")
		local cb = o.Callback

		local function answer(...)
			X.call(o.Title, cb, ...)
		end

		local opts

		if kind == "ok" then
			opts = {
				{
					text = o.OkText or "OK",
					style = "silver",
					callback = function()
						answer(true)
					end,
				},
			}
		elseif kind == "input" then
			opts = {
				{
					text = o.CancelText or "Cancel",
					callback = function()
						if o.OnCancel then
							X.call(o.Title, o.OnCancel)
						end
					end,
				},
				{
					text = o.OkText or "Submit",
					style = "silver",
					callback = function(v)
						answer(v)
					end,
				},
			}
		else
			opts = {
				{
					text = o.NoText or "No",
					callback = function()
						answer(false)
					end,
				},
				{
					text = o.YesText or "Yes",
					style = o.Danger and "danger" or "silver",
					callback = function()
						answer(true)
					end,
				},
			}
		end

		if not shown then
			X.show(true)
		end

		popup({
			title = o.Title or "Dialog",
			content = o.Desc or "",
			options = opts,
			silver = not o.Danger,
			icon = o.Icon or (kind == "input" and "pencil" or kind == "ok" and "info" or o.Danger and "triangle-alert"
				or "circle-help"),
			input = kind == "input" and { placeholder = o.Placeholder, default = o.Default } or nil,
		})
	end

	local function makeDraggable(f, tap)
		f.InputBegan:Connect(function(i)
			if not isPress(i) then
				return
			end
			local start, p0 = i.Position, nil
			local moved = false
			local a, g = f.AbsolutePosition, gui.AbsolutePosition
			local z = f.AbsoluteSize
			p0 = Vector2.new(a.X - g.X + z.X * f.AnchorPoint.X, a.Y - g.Y + z.Y * f.AnchorPoint.Y)

			X.beginDrag(
				i,
				nil,
				function(p)
					local dx, dy = p.X - start.X, p.Y - start.Y
					if not moved and math.abs(dx) + math.abs(dy) < 8 then
						return
					end
					moved = true
					stopTweens(f)
					local v = gui.AbsoluteSize
					local ax, ay = z.X * f.AnchorPoint.X, z.Y * f.AnchorPoint.Y
					f.Position = UDim2.fromOffset(
						math.clamp(p0.X + dx, ax, math.max(ax, v.X - z.X + ax)),
						math.clamp(p0.Y + dy, ay, math.max(ay, v.Y - z.Y + ay))
					)
				end,
				function()
					if not moved and tap then
						tap()
					end
				end
			)
		end)
	end

	window.CreateWatermark = function(self, o)
		o = type(o) == "table" and o or { Title = o }
		local title = tostring(o.Title or "XYRO")
		local alive = true

		local f = make(
			"TextButton",
			{
				Text = "",
				AutoButtonColor = false,
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 12, 1, -12),
				Size = UDim2.fromOffset(120, 26),
				BackgroundColor3 = hex("#0C0C0E"),
				BorderSizePixel = 0,
				ZIndex = 200,
			},
			gui
		)

		round(f, 8)
		stroke(f, hex("#4A4A52"), 1)
		local ic = lucideIcon(f, o.Icon or "zap", 9, 7, 12, SILVER)
		ic.ZIndex = 201
		local tx = text(f, "", UDim2.fromOffset(27, 0), UDim2.new(1, -34, 1, 0), 11, LIGHT)
		tx.ZIndex = 201

		local function update()
			local s = title
			if o.ShowStats then
				s = s .. "  |  " .. X.stats.fps .. " FPS  |  " .. X.stats.ping .. " ms"
			end
			if tx.Text ~= s then
				tx.Text = s
				f.Size = UDim2.fromOffset(math.ceil(X.textSize(s, 11, 600).X) + 40, 26)
			end
		end

		update()
		X.statListeners[#X.statListeners + 1] = update
		makeDraggable(f)
		local api = { Type = "Watermark" }

		function api:Set(v)
			title = tostring(v)
			if alive then
				update()
			end
			return self
		end

		api.SetTitle = api.Set

		function api:Get()
			return title
		end

		function api:SetVisible(v)
			if alive then
				f.Visible = v and true or false
			end
			return self
		end

		function api:Destroy()
			if not alive then
				return
			end
			alive = false
			local i = table.find(X.statListeners, update)
			if i then
				table.remove(X.statListeners, i)
			end
			f:Destroy()
		end

		return api
	end

	local island

	window.SetFloatingButton = function(self, kind, o)
		kind = string.lower(string.gsub(tostring(kind or "Logo"), "%s", ""))
		o = o or {}
		openBtn.Visible = kind == "logo" or kind == "both"

		if kind == "logo" or kind == "none" then
			if island then
				island.frame.Visible = false
			end
			return
		end

		if not island then
			local f = make(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					AnchorPoint = Vector2.new(.5, 0),
					Position = UDim2.new(.5, 0, 0, 8),
					Size = UDim2.fromOffset(132, 34),
					BackgroundColor3 = hex("#060607"),
					BorderSizePixel = 0,
					ClipsDescendants = true,
					ZIndex = 210,
				},
				gui
			)

			round(f, 17)
			stroke(f, hex("#3A3A3E"), 1)

			local img = make(
				"ImageLabel",
				{
					Position = UDim2.fromOffset(7, 7),
					Size = UDim2.fromOffset(20, 20),
					BackgroundTransparency = 1,
					Image = LOGO,
					ScaleType = Enum.ScaleType.Crop,
					ZIndex = 211,
				},
				f
			)

			round(img, 10)
			local t1 = text(f, "XYRO", UDim2.fromOffset(34, 0), UDim2.new(1, -54, 0, 34), 12, LIGHT)
			t1.ZIndex = 211
			t1.TextTruncate = Enum.TextTruncate.AtEnd
			local t2 = text(f, "", UDim2.fromOffset(34, 26), UDim2.new(1, -50, 0, 16), 11, GRAY)
			t2.ZIndex = 211
			t2.TextTruncate = Enum.TextTruncate.AtEnd
			t2.TextTransparency = 1
			local dot = box(f, 0, 0, 7, 7, GREEN, 4)
			dot.Position = UDim2.new(1, -18, 0, 14)
			dot.ZIndex = 211
			island = { frame = f, t1 = t1, t2 = t2, dot = dot, id = 0, title = "XYRO" }

			makeDraggable(f, function()
				setSearch(false)
				tween(f, .12, { Size = UDim2.fromOffset(122, 32) })

				task.delay(.12, function()
					if f.Parent then
						tween(f, .35, { Size = UDim2.fromOffset(132, 34) }, back)
					end
				end)

				X.show(not shown)
			end)
		end

		island.title = o.Title or island.title
		island.t1.Text = island.title
		island.frame.Visible = true
	end

	window.IslandMessage = function(self, o)
		if not island or not island.frame.Visible then
			return
		end
		o = type(o) == "table" and o or { Title = o }
		island.id = island.id + 1
		local id = island.id
		island.t1.Text = tostring(o.Title or island.title)
		island.t2.Text = tostring(o.Desc or "")
		tween(island.frame, .45, { Size = UDim2.fromOffset(230, o.Desc and 50 or 34) }, back)
		tween(island.t2, .3, { TextTransparency = 0 })

		task.delay(o.Duration or 3, function()
			if id ~= island.id or not island.frame.Parent then
				return
			end
			tween(island.t2, .15, { TextTransparency = 1 })
			tween(island.frame, .4, { Size = UDim2.fromOffset(132, 34) })
			island.t1.Text = island.title
		end)
	end

	local normalSize, normalPos

	local function fullSize()
		local v = gui.AbsoluteSize
		return UDim2.fromOffset(math.ceil(v.X / base), math.ceil(v.Y / base))
	end

	X.fitFull = function()
		if maximized then
			stopTweens(main)
			main.Size = fullSize()
			mainPos = UDim2.fromScale(.5, .5)
			main.Position = mainPos
		end
	end

	window.SetFullscreen = function(self, on)
		on = on and true or false
		if on == maximized then
			return
		end

		if on then
			normalSize, normalPos = main.Size, mainPos
			maximized = true
			mainPos = UDim2.fromScale(.5, .5)
			tween(main, .4, { Size = fullSize(), Position = mainPos })
		else
			maximized = false
			mainPos = normalPos
			tween(main, .4, { Size = normalSize, Position = normalPos })
		end
	end

	window.IsFullscreen = function()
		return maximized
	end
	window.SetSidebar = function(self, m)
		m = string.lower(tostring(m))
		X.setSidebar(m == "topbar" and "topbar" or m == "mini" and "mini" or "left")
	end
	window.Open = function()
		X.show(true)
	end
	window.Close = function()
		setSearch(false)
		X.show(false)
	end
	window.IsOpen = function()
		return shown
	end

	window.SetBackground = function(self, image, transparency)
		local bg = main:FindFirstChild("Background")

		if not bg then
			bg = make(
				"ImageLabel",
				{
					Name = "Background",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ImageTransparency = .3,
					ScaleType = Enum.ScaleType.Crop,
					ZIndex = 1,
				},
				main
			)

			round(bg, 14)
		end

		X.customBg = true

		if image == nil or image == "" then
			bg.Image = ""
			headerBg.BackgroundTransparency = 0
		else
			X.loadImage(bg, image)
			headerBg.BackgroundTransparency = .5
		end

		if transparency then
			bg.ImageTransparency = transparency
		end
	end

	window.SetPlan = function(self, plan)
		X.plan = string.upper(tostring(plan))
		titleLabel.Text = "XYRO | " .. X.plan
		titleLabel.TextSize = X.textSize(titleLabel.Text, 14, 400).X > 98 and 11 or 14
		userText.Text = X.plan
		for _, fn in ipairs(X.planListeners) do
			fn()
		end
	end

	window.GetPlan = function()
		return X.plan or PLAN
	end

	window.GoTo = function(self, api)
		for _, f in ipairs(features) do
			if f.el and f.el.api == api then
				X.goTo(f.el)
				return
			end
		end
	end

	window.OnDestroy = function(self, fn)
		X.onDestroy = X.onDestroy or {}
		X.onDestroy[#X.onDestroy + 1] = fn
	end

	window.Destroy = function()
		if not gui.Parent then
			return
		end
		setSearch(false)
		if shown then
			show(false)
		end
		task.delay(.38, function()
			gui:Destroy()
		end)
	end

	window.SetTheme = function(self, name)
		local t = Themes[name]
		if not t then
			warn("[XYRO] Theme not found: " .. tostring(name))
			return false
		end
		applyTheme(name)
		return true
	end

	window.GetTheme = function()
		return themeName
	end

	window.GetThemes = function()
		local t = {}
		for k in pairs(Themes) do
			t[#t + 1] = k
		end
		table.sort(t)
		return t
	end

	window.AddTheme = function(self, name, t)
		Themes[name] = {
			Background = type(t.Background) == "string" and hex(t.Background) or t.Background,
			Text = type(t.Text) == "string" and hex(t.Text) or t.Text,
			Accent = type(t.Accent) == "string" and hex(t.Accent) or t.Accent,
			Light = t.Light,
			Glass = t.Glass,
		}
	end

	local DIR = "XYRO/configs"

	local function fsReady()
		return writefile and readfile and isfile and true or false
	end

	local function folders()
		if makefolder and isfolder then
			if not isfolder("XYRO") then
				makefolder("XYRO")
			end
			if not isfolder(DIR) then
				makefolder(DIR)
			end
		end
	end

	local function clean(n)
		n = string.gsub(tostring(n or ""), "[^%w%-_ ]", "")
		n = string.gsub(n, "^%s+", "")
		n = string.gsub(n, "%s+$", "")
		return n
	end

	X.fsReady, X.folders, X.json = fsReady, folders, Http

	function X.readJson(path)
		if not fsReady() then
			return nil
		end

		local ok, d = pcall(function()
			if not isfile(path) then
				return nil
			end
			return Http:JSONDecode(readfile(path))
		end)

		return ok and type(d) == "table" and d or nil
	end

	function X.writeJson(path, d)
		if not fsReady() then
			return false
		end
		return (pcall(function()
			folders()
			writefile(path, Http:JSONEncode(d))
		end))
	end

	window.SaveConfig = function(self, name)
		name = clean(name)
		if name == "" then
			return false, "Name is empty"
		end
		if not fsReady() then
			return false, "Executor has no file support"
		end
		local d = { theme = themeName, flags = {} }

		for flag, el in pairs(X.flags) do
			if el.impl.save then
				d.flags[flag] = el.impl.save()
			elseif el.impl.get and el.impl.set then
				local ok, v = pcall(el.impl.get)
				if ok and (type(v) == "number" or type(v) == "string" or type(v) == "boolean"
					or type(v) == "table") then
					d.flags[flag] = v
				end
			end
		end

		if X.writeJson(DIR .. "/" .. name .. ".json", d) then
			return true
		end
		return false, "Could not write file"
	end

	window.LoadConfig = function(self, name)
		name = clean(name)
		local d = X.readJson(DIR .. "/" .. name .. ".json")
		if not d then
			return false, "Config not found"
		end
		if d.theme and Themes[d.theme] and d.theme ~= themeName then
			applyTheme(d.theme)
		end

		for flag, v in pairs(d.flags or {}) do
			local el = X.flags[flag]

			if el and not el.dead then
				local ok, err = pcall(function()
					if el.impl.load then
						el.impl.load(v)
					elseif el.impl.set then
						el.impl.set(v)
					end
				end)

				if not ok then
					warn("[XYRO] Config " .. flag .. ": " .. tostring(err))
				end
			end
		end

		return true
	end

	window.DeleteConfig = function(self, name)
		name = clean(name)
		local p = DIR .. "/" .. name .. ".json"
		if not (fsReady() and delfile and isfile(p)) then
			return false, "Config not found"
		end
		delfile(p)
		if self:GetAutoLoad() == name then
			self:SetAutoLoad(nil)
		end
		return true
	end

	window.ListConfigs = function()
		local t = {}

		if listfiles and isfolder and isfolder(DIR) then
			for _, p in ipairs(listfiles(DIR)) do
				local n = string.match(p, "([^/\\]+)%.json$")
				if n then
					t[#t + 1] = n
				end
			end
		end

		table.sort(t)
		return t
	end

	window.SetAutoLoad = function(self, name)
		return X.writeJson("XYRO/autoload.json", { name = name and clean(name) or "" })
	end
	window.GetAutoLoad = function()
		local d = X.readJson("XYRO/autoload.json")
		return d and d.name ~= "" and d.name or nil
	end

	window.LoadAutoConfig = function(self)
		local n = self:GetAutoLoad()
		if n then
			return self:LoadConfig(n)
		end
		return false, "No auto load"
	end

	window.KeySystem = function(self, o)
		o = o or {}
		local co = coroutine.running()

		local function check(k)
			k = string.gsub(string.gsub(tostring(k or ""), "^%s+", ""), "%s+$", "")
			if k == "" then
				return false
			end

			if o.Validate then
				local ok, r, tier = pcall(o.Validate, k)
				if ok and r then
					return true, tier or "Free", k
				end
				return false
			end

			if o.Keys and o.Keys[k] then
				return true, o.Keys[k], k
			end
			return false
		end

		local function pass(tier)
			self:SetPlan(tier)
			if o.Callback then
				X.call("KeySystem", o.Callback, tier)
			end
			return tier
		end

		for _, id in ipairs(o.OwnerIds or {}) do
			if id == player.UserId then
				return pass("Owner")
			end
		end

		for _, id in ipairs(o.PremiumIds or {}) do
			if id == player.UserId then
				return pass("Premium")
			end
		end

		local saved = o.SaveKey ~= false and X.readJson("XYRO/key.json")

		if saved then
			local ok, tier = check(saved.key)
			if ok then
				return pass(tier)
			end
		end

		main.Visible = false
		shown = false
		openBtn.Visible = false
		local islandWas = island and island.frame.Visible
		if islandWas then
			island.frame.Visible = false
		end
		local s = math.max(base, .78)

		local card = make(
			"CanvasGroup",
			{
				AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.new(.5, 0, .5, 24),
				Size = UDim2.fromOffset(340, o.KeyLink and 252 or 212),
				BackgroundColor3 = hex("#0E0E10"),
				BorderSizePixel = 0,
				GroupTransparency = 1,
				ZIndex = 250,
			},
			gui
		)

		round(card, 14)
		stroke(card, hex("#4A4A52"), 1)
		make("UIScale", { Scale = s }, card)

		local logo2 = make(
			"ImageLabel",
			{
				AnchorPoint = Vector2.new(.5, 0),
				Position = UDim2.new(.5, 0, 0, 18),
				Size = UDim2.fromOffset(44, 44),
				BackgroundTransparency = 1,
				Image = LOGO,
				ScaleType = Enum.ScaleType.Crop,
				ZIndex = 251,
			},
			card
		)

		round(logo2, 12)

		text(
			card,
			o.Title or "XYRO Key System",
			UDim2.fromOffset(20, 68),
			UDim2.fromOffset(300, 22),
			16,
			LIGHT,
			CENTER
		).ZIndex = 251

		local status = text(
			card,
			o.Desc or "Enter your key to continue",
			UDim2.fromOffset(20, 91),
			UDim2.fromOffset(300, 18),
			11,
			GRAY,
			CENTER
		)

		status.ZIndex = 251
		local f = box(card, 20, 118, 300, 36, FIELD, 9)
		f.ZIndex = 251
		local fs = stroke(f, hex("#3A3A3E"), 1)
		local tb = X.textbox(f, "Paste key here", 12)
		tb.ZIndex = 252
		local done, submitting = false, false

		local function say(str, c)
			status.Text = str
			tween(status, .2, { TextColor3 = c })
		end

		local function finish(tier)
			done = true
			tween(card, .3, { GroupTransparency = 1, Position = UDim2.new(.5, 0, .5, -20) })

			task.delay(.32, function()
				card:Destroy()
				openBtn.Visible = not islandWas
				if islandWas then
					island.frame.Visible = true
				end
				X.show(true)
				pass(tier)
				if co then
					task.spawn(co, tier)
				end
			end)
		end

		local function submit()
			if done or submitting then
				return
			end
			submitting = true
			say("Checking...", GRAY)

			task.spawn(function()
				local ok, tier, k = check(tb.Text)
				submitting = false
				if done then
					return
				end

				if ok then
					say("Key accepted: " .. tostring(tier), GREEN)
					tween(fs, .2, { Color = GREEN })
					if o.SaveKey ~= false then
						X.writeJson("XYRO/key.json", { key = k })
					end
					task.wait(.45)
					finish(tier)
				else
					say("Wrong key, try again", hex("#FF6B70"))
					tween(fs, .2, { Color = RED })
					for _, x in ipairs({ 27, 13, 24, 17, 20 }) do
						tween(f, .06, { Position = UDim2.fromOffset(x, 118) })
						task.wait(.065)
					end
				end
			end)
		end

		local function zfix(m)
			m.btn.ZIndex = 252
			m.text.ZIndex = 253
			m.icon.ZIndex = 253
		end

		local m = X.mini(card, "Submit", nil, "silver", submit)
		m.btn.Position = UDim2.fromOffset(20, 164)
		m.btn.Size = UDim2.fromOffset(300, 34)
		zfix(m)

		if o.KeyLink then
			local g

			g = X.mini(card, "Get Key", "link", nil, function()
				if X.copyText(o.KeyLink) then
					say("Link copied. Open it in your browser", GRAY)
				else
					say(o.KeyLink, GRAY)
				end
			end)

			g.btn.Position = UDim2.fromOffset(20, 204)
			g.btn.Size = UDim2.fromOffset(300, 34)
			zfix(g)
		end

		tb.FocusLost:Connect(function(enter)
			if enter then
				submit()
			end
		end)

		setBlur(true)
		tween(card, .4, { GroupTransparency = 0, Position = UDim2.fromScale(.5, .5) })
		return coroutine.yield()
	end
end)()

;(function()
	local Http = game:GetService("HttpService")
	local GAP = 8
	local SILVER, FIELD, INK = X.SILVER, X.FIELD, X.INK
	local API = "https://scriptblox.com"

	local function abs(u)
		if type(u) ~= "string" or u == "" then
			return nil
		end
		if string.sub(u, 1, 1) == "/" then
			return API .. u
		end
		return u
	end

	local function day(s)
		return type(s) == "string" and string.match(s, "^%d+%-%d+%-%d+") or nil
	end

	local function scriptBlox(query, page, filter)
		local url = API .. "/api/script/" .. (query ~= "" and "search?q=" .. Http:UrlEncode(query) .. "&" or "fetch?") .. "max=20&page=" .. page
			.. (filter == "Universal" and "&universal=1" or filter == "Game Script" and "&universal=0"
				or "")
		local d = Http:JSONDecode(game:HttpGet(url))
		if not d.result then
			error(d.message or "No result")
		end
		local t = {}

		for _, s in ipairs(d.result.scripts or {}) do
			local g = s.game or {}

			t[#t + 1] = {
				Id = "sb_" .. tostring(s._id),
				Slug = s.slug,
				Title = s.title,
				Game = g.name or "Unknown",
				Image = abs(s.image) or abs(g.imageUrl),
				Universal = s.isUniversal == true,
				Updated = day(s.updatedAt) or day(s.createdAt),
				Script = s.script,
				HasKey = s.key == true,
				Desc = (s.verified and "Verified. " or "")
					.. (s.key and "Key required. " or "") .. tostring(s.views or 0) .. " views",
				Online = true,
			}
		end

		return t, (d.result.totalPages or 1) > page
	end

	local function scriptBloxDetail(it)
		if not it.Slug or it.Full then
			return
		end
		local d = Http:JSONDecode(game:HttpGet(API .. "/api/script/" .. it.Slug))
		local s = d.script
		if type(s) ~= "table" then
			return
		end
		it.Full = true
		if type(s.features) == "string" and s.features ~= "" then
			it.Desc = s.features
		end
		it.Author = s.owner and s.owner.username or it.Author
		it.Script = s.script or it.Script
	end

	window.CreateScriptHub = function(self, opts)
		opts = opts or {}
		local name = tostring(opts.Title or "Script Hub")
		local page = addPage(name, opts.Icon or "library", opts.Category)
		local provider = opts.Provider
		local detail
		if provider == "ScriptBlox" then
			provider = scriptBlox
			detail = scriptBloxDetail
		end
		local own = {}

		local function normal(it, i)
			it.Id = it.Id or "own_" .. tostring(it.Title) .. (it.PlaceId or "")
			it.Game = it.Game or (it.Universal and "Universal" or "Unknown")
			return it
		end

		for i, it in ipairs(opts.Scripts or {}) do
			own[i] = normal(it, i)
		end
		local state = X.readJson("XYRO/hub.json") or {}
		state.fav = type(state.fav) == "table" and state.fav or {}
		state.recent = type(state.recent) == "table" and state.recent or {}

		local function persist()
			X.writeJson("XYRO/hub.json", state)
		end

		local function slim(it)
			return {
				Id = it.Id,
				Slug = it.Slug,
				Title = it.Title,
				Game = it.Game,
				PlaceId = it.PlaceId,
				Image = it.Image,
				Desc = it.Desc,
				Version = it.Version,
				Author = it.Author,
				Updated = it.Updated,
				Universal = it.Universal,
				Script = it.Script,
				Url = it.Url,
				Online = it.Online,
			}
		end

		local function favIndex(id)
			for i, f in ipairs(state.fav) do
				if f.Id == id then
					return i
				end
			end
		end

		local filter, query, pageNo, more, loading, token = "All", "", 1, false, false, 0
		local online, cards = {}, {}

		local sf = X.field(page, 2, 2, 100, 34)
		sf.Size = UDim2.new(1, -4, 0, 34)
		X.icon(sf, "search", 11, 10, 14, DIM)
		local tb = X.textbox(sf, "Search scripts or games...", 12)
		tb.Position = UDim2.fromOffset(34, 0)
		tb.Size = UDim2.new(1, -44, 1, 0)

		local chipBar = make(
			"ScrollingFrame",
			{
				Position = UDim2.fromOffset(2, 42),
				Size = UDim2.new(1, -4, 0, 30),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 0,
				ScrollingDirection = Enum.ScrollingDirection.X,
				CanvasSize = UDim2.new(),
				ZIndex = 12,
			},
			page
		)

		local grid = make(
			"ScrollingFrame",
			{
				Position = UDim2.fromOffset(0, 78),
				Size = UDim2.new(1, 0, 1, -78),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 3,
				ScrollBarImageColor3 = hex("#3A3A42"),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				CanvasSize = UDim2.new(),
				ZIndex = 11,
			},
			page
		)

		local empty = text(
			grid,
			"",
			UDim2.fromOffset(0, 40),
			UDim2.new(1, -10, 0, 40),
			12,
			DIM,
			Enum.TextXAlignment.Center
		)

		empty.ZIndex = 12
		empty.TextWrapped = true
		local moreBtn
		local chips = {}
		local render, fetch, showDetail, refreshStars, panel, detailPaint

		local function code(it)
			if (it.Script == nil or it.Script == "") and it.Url then
				it.Script = game:HttpGet(it.Url)
			end
			if it.Script == nil or it.Script == "" then
				error("Script is empty")
			end
			return it.Script
		end

		local function recent(it)
			for i = #state.recent, 1, -1 do
				if state.recent[i].Id == it.Id then
					table.remove(state.recent, i)
				end
			end

			table.insert(state.recent, 1, slim(it))
			while #state.recent > 20 do
				table.remove(state.recent)
			end
			persist()
			if filter == "Recent" then
				render()
			end
		end

		local function run(it)
			local function go()
				task.spawn(function()
					local ok, src = pcall(code, it)
					if not ok then
						window:Notify({ Title = "Failed to load", Desc = tostring(src), Type = "Error" })
						return
					end
					local good, err = X.execute(src, it.Title)

					if good then
						recent(it)
						window:Notify({ Title = "Executed", Desc = it.Title, Type = "Success" })
					else
						window:Notify({ Title = "Script error", Desc = tostring(err), Type = "Error" })
					end
				end)
			end

			if it.Online and opts.Confirm ~= false then
				window:CreateDialog({
					Title = "Run this script?",
					Desc = "\""
						.. tostring(it.Title)
							.. "\" was made by someone else and XYRO has not checked it.",
					YesText = "Execute",
					NoText = "Cancel",
					Callback = function(yes)
						if yes then
							go()
						end
					end,
				})
			else
				go()
			end
		end

		local function copy(it, m)
			task.spawn(function()
				local ok, src = pcall(code, it)
				X.flash(m, ok and X.copyText(src), "", "copy")
			end)
		end

		local function toggleFav(it)
			local i = favIndex(it.Id)

			if i then
				table.remove(state.fav, i)
			else
				table.insert(state.fav, 1, slim(it))
			end

			persist()
			refreshStars()
			if filter == "Favorite" then
				render()
			end
		end

		local function current()
			local t = {}

			local function has(it)
				return query == "" or string.find(
					string.lower(tostring(it.Title) .. " " .. tostring(it.Game)),
					string.lower(query),
					1,
					true
				)
			end

			if filter == "Favorite" or filter == "Recent" then
				for _, it in ipairs(filter == "Recent" and state.recent or state.fav) do
					if has(it) then
						t[#t + 1] = it
					end
				end

				return t
			end

			local function fits(it)
				return filter == "All" or (filter == "Universal") == (it.Universal == true)
			end

			for _, it in ipairs(own) do
				if has(it) and fits(it) then
					t[#t + 1] = it
				end
			end

			for _, it in ipairs(online) do
				if fits(it) then
					t[#t + 1] = it
				end
			end

			return t
		end

		local CARD_H = 192

		local function place()
			local w = X.pageWidth() + 8
			local cw = math.floor((w - GAP) / 2)
			for i, c in ipairs(cards) do
				c.frame.Position = UDim2.fromOffset(2 + (i - 1) % 2 * (cw + GAP), 2 + math.floor((i - 1) / 2) * (CARD_H + GAP))
				c.frame.Size = UDim2.fromOffset(cw, CARD_H)
			end
			local h = math.ceil(#cards / 2) * (CARD_H + GAP)

			if moreBtn then
				moreBtn.btn.Visible = more and #cards > 0
				moreBtn.btn.Position = UDim2.fromOffset(2, h + 2)
				moreBtn.btn.Size = UDim2.fromOffset(w, 34)
				if moreBtn.btn.Visible then
					h = h + 42
				end
			end

			grid.CanvasSize = UDim2.fromOffset(0, h + 6)
		end

		local function star(to, it, size)
			local m
			m = X.mini(to, "", "star", nil, function()
				toggleFav(it)
			end)

			local function paint()
				setColor(m.icon, "ImageColor3", favIndex(it.Id) and hex("#E8C46A") or GRAY)
			end

			paint()
			m.btn.Size = UDim2.fromOffset(size, size)
			return m, paint
		end

		local function card(it)
			local f = make(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					BackgroundColor3 = CARD,
					BorderSizePixel = 0,
					ZIndex = 12,
				},
				grid
			)

			round(f, 10)
			glassy(f)
			local st = stroke(f, hex("#3A3A3E"), 1)

			local img = make(
				"ImageLabel",
				{
					Position = UDim2.fromOffset(6, 6),
					Size = UDim2.new(1, -12, 0, 80),
					BackgroundColor3 = FIELD,
					BorderSizePixel = 0,
					ScaleType = Enum.ScaleType.Crop,
					ZIndex = 13,
				},
				f
			)

			round(img, 7)
			local ph = X.icon(img, "image", 0, 0, 20, hex("#3A3A42"))
			ph.AnchorPoint = Vector2.new(.5, .5)
			ph.Position = UDim2.fromScale(.5, .5)
			X.loadImage(img, it.Image, function()
				ph.Visible = false
			end)

			local function l(str, y, h, size, c)
				local t = X.label(f, tostring(str or ""), 10, y, 10, h, size, c)
				t.Size = UDim2.new(1, -20, 0, h)
				return t
			end

			l(it.Title, 91, 17, 12, LIGHT)
			l(it.Game, 108, 14, 10, SILVER)
			local d = l(it.Desc, 124, 26, 10, GRAY)
			d.TextWrapped = true
			d.TextYAlignment = Enum.TextYAlignment.Top
			local e = X.mini(f, "Execute", "play", "silver", function()
				run(it)
			end)
			e.btn.Position = UDim2.fromOffset(6, 156)
			e.btn.Size = UDim2.new(1, -84, 0, 30)
			local c
			c = X.mini(f, "", "copy", nil, function()
				copy(it, c)
			end)
			c.btn.Position = UDim2.new(1, -72, 0, 156)
			c.btn.Size = UDim2.fromOffset(31, 30)
			local s, paint = star(f, it, 30)
			s.btn.Position = UDim2.new(1, -37, 0, 156)
			f.MouseEnter:Connect(function()
				tween(st, .2, { Color = hex("#9E9EA6") })
			end)
			f.MouseLeave:Connect(function()
				tween(st, .25, { Color = hex("#3A3A3E") })
			end)
			f.Activated:Connect(function()
				showDetail(it)
			end)
			return { frame = f, paint = paint }
		end

		refreshStars = function()
			for _, c in ipairs(cards) do
				c.paint()
			end
			if panel and detailPaint then
				detailPaint()
			end
		end

		render = function(append)
			local list = current()

			if not append then
				X.clear(grid, "TextButton")
				moreBtn = nil
				cards = {}
				grid.CanvasPosition = Vector2.new()
			end

			for i = #cards + 1, #list do
				cards[i] = card(list[i])
			end

			if not moreBtn then
				moreBtn = X.mini(grid, "Load more", nil, nil, function()
					if not loading then
						fetch(true)
					end
				end)
			end

			empty.Visible = #cards == 0
			empty.Text = loading and "Loading..." or X.hubError
				or filter == "Favorite" and "No favorites yet. Tap the star on a script." or filter == "Recent" and "No recently used scripts." or "No scripts found."
			place()
		end

		fetch = function(append)
			if not provider or filter == "Favorite" or filter == "Recent" then
				render()
				return
			end
			token = token + 1
			local id = token
			loading = true
			X.hubError = nil

			if append then
				pageNo = pageNo + 1
				moreBtn.set("Loading...")
			else
				pageNo = 1
				online = {}
				more = false
				render()
			end

			task.spawn(function()
				local ok, list, has = pcall(provider, query, pageNo, filter)
				if id ~= token or not page.Parent then
					return
				end
				loading = false

				if ok then
					local seen = {}
					for _, it in ipairs(online) do
						seen[it.Id] = true
					end

					for _, it in ipairs(list or {}) do
						it = normal(it)
						if not seen[it.Id] then
							seen[it.Id] = true
							online[#online + 1] = it
						end
					end

					more = has == true
					if append then
						moreBtn.set("Load more")
					end
					render(append)
				else
					X.hubError = "Could not load scripts online."
					more = false
					warn("[XYRO] Script Hub: " .. tostring(list))
					render(append)
				end
			end)
		end

		local x = 0

		for _, n in ipairs({ "All", "Universal", "Game Script", "Favorite", "Recent" }) do
			local w = math.ceil(X.textSize(n, 11, 200).X) + 24

			local b = make(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					Position = UDim2.fromOffset(x + 1, 1),
					Size = UDim2.fromOffset(w, 28),
					BackgroundColor3 = FIELD,
					BorderSizePixel = 0,
					ZIndex = 13,
				},
				chipBar
			)

			round(b, 14)
			local tx = text(b, n, UDim2.new(), UDim2.fromScale(1, 1), 11, GRAY, Enum.TextXAlignment.Center)
			tx.ZIndex = 14
			chips[n] = { b = b, tx = tx }
			x = x + w + 6

			b.Activated:Connect(function()
				if filter == n then
					return
				end
				filter = n

				for k, c in pairs(chips) do
					local on = k == n
					tween(c.b, .2, { BackgroundColor3 = on and SILVER or FIELD })
					tween(c.tx, .2, { TextColor3 = on and INK or GRAY })
				end

				fetch(false)
			end)
		end

		chipBar.CanvasSize = UDim2.fromOffset(x, 0)
		setColor(chips.All.b, "BackgroundColor3", SILVER)
		setColor(chips.All.tx, "TextColor3", INK)
		local typing = 0

		tb:GetPropertyChangedSignal("Text"):Connect(function()
			typing = typing + 1
			local id = typing

			task.delay(.5, function()
				if id == typing and page.Parent and tb.Text ~= query then
					query = tb.Text
					fetch(false)
				end
			end)
		end)

		local function closeDetail()
			if not panel then
				return
			end
			local p = panel
			panel = nil

			tween(
				p,
				.25,
				{ Position = UDim2.fromScale(1.05, 0) },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.In
			)

			task.delay(.27, function()
				for _, d in ipairs(p:GetDescendants()) do
					forget(d)
				end
				forget(p)
				p:Destroy()
			end)
		end

		showDetail = function(it)
			closeDetail()

			local p = make(
				"Frame",
				{
					Position = UDim2.fromScale(1.05, 0),
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = hex("#0D0D0F"),
					BorderSizePixel = 0,
					ClipsDescendants = true,
					Active = true,
					ZIndex = 30,
				},
				page
			)

			round(p, 10)
			panel = p

			local block = make(
				"TextButton",
				{
					Text = "",
					AutoButtonColor = false,
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 30,
				},
				p
			)

			block.Activated:Connect(function() end)

			local s = make(
				"ScrollingFrame",
				{
					Position = UDim2.fromOffset(0, 40),
					Size = UDim2.new(1, 0, 1, -82),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 3,
					ScrollBarImageColor3 = hex("#3A3A42"),
					ScrollingDirection = Enum.ScrollingDirection.Y,
					CanvasSize = UDim2.new(),
					ZIndex = 31,
				},
				p
			)

			local function up(m)
				m.btn.ZIndex = 33
				m.text.ZIndex = 34
				m.icon.ZIndex = 34
				return m
			end

			up(X.mini(p, "Back", "arrow-left", nil, closeDetail)).btn.Position = UDim2.fromOffset(4, 4)

			local img = make(
				"ImageLabel",
				{
					Position = UDim2.fromOffset(4, 2),
					Size = UDim2.new(1, -14, 0, 110),
					BackgroundColor3 = FIELD,
					BorderSizePixel = 0,
					ScaleType = Enum.ScaleType.Crop,
					ZIndex = 31,
				},
				s
			)

			round(img, 8)
			X.loadImage(img, it.Image)
			local t1 = text(s, tostring(it.Title), UDim2.fromOffset(6, 118), UDim2.new(1, -18, 0, 20), 15, LIGHT)
			t1.ZIndex = 31
			t1.TextTruncate = Enum.TextTruncate.AtEnd
			text(s, tostring(it.Game), UDim2.fromOffset(6, 138), UDim2.new(1, -18, 0, 16), 11, SILVER).ZIndex = 31
			local info = {}

			for i = 1, 3 do
				local c = X.field(s, 0, 160, 10, 42)
				c.ZIndex = 31
				c.Position = UDim2.new((i - 1) / 3, 4, 0, 160)
				c.Size = UDim2.new(1 / 3, -10, 0, 42)
				local k = X.label(c, ({ "Version", "Author", "Last updated" })[i], 10, 5, 100, 14, 10, DIM)
				k.ZIndex = 32
				info[i] = X.label(c, "", 10, 20, 10, 16, 12, LIGHT)
				info[i].Size = UDim2.new(1, -16, 0, 16)
				info[i].ZIndex = 32
			end

			local d = text(s, "", UDim2.fromOffset(6, 212), UDim2.new(1, -18, 0, 20), 11, GRAY)
			d.ZIndex = 31
			d.TextWrapped = true
			d.TextYAlignment = Enum.TextYAlignment.Top

			local function fill()
				info[1].Text = tostring(it.Version or "-")
				info[2].Text = tostring(it.Author or "-")
				info[3].Text = tostring(it.Updated or "-")
				local str = tostring(it.Desc or "No description.")
				if #str > 3000 then
					str = string.sub(str, 1, 3000) .. "..."
				end
				d.Text = str
				local h = X.textSize(str, 11, X.pageWidth() - 14).Y + 6
				d.Size = UDim2.new(1, -18, 0, h)
				s.CanvasSize = UDim2.fromOffset(0, 218 + h)
			end

			fill()
			local e = up(X.mini(p, "Execute", "play", "silver", function()
				run(it)
			end))
			e.btn.Position = UDim2.new(0, 4, 1, -36)
			e.btn.Size = UDim2.new(1, -92, 0, 32)
			local c
			c = up(X.mini(p, "", "copy", nil, function()
				copy(it, c)
			end))
			c.btn.Position = UDim2.new(1, -82, 1, -36)
			c.btn.Size = UDim2.fromOffset(36, 32)
			local m, paint = star(p, it, 32)
			up(m)
			m.btn.Position = UDim2.new(1, -40, 1, -36)
			m.btn.Size = UDim2.fromOffset(36, 32)
			detailPaint = paint
			tween(p, .35, { Position = UDim2.new() })

			if detail and it.Online then
				task.spawn(function()
					if pcall(detail, it) and p.Parent then
						fill()
					end
				end)
			end
		end

		local prev = X.hubResize

		X.hubResize = function()
			if prev then
				prev()
			end
			place()
		end

		fetch(false)
		local api = { Type = "ScriptHub" }

		function api:SetScripts(list)
			own = {}
			for i, it in ipairs(list) do
				own[i] = normal(it, i)
			end
			render()
			return self
		end

		function api:Add(it)
			own[#own + 1] = normal(it)
			render()
			return self
		end

		function api:Refresh()
			fetch(false)
			return self
		end

		function api:GetFavorites()
			return state.fav
		end

		function api:GetRecent()
			return state.recent
		end

		function api:Open()
			X.openPage(name)
			return self
		end

		return api
	end
end)()

onOpenPage = X.onOpen
searchPath = X.path

searchGo = function(el, item)
	X.goTo(el, item and function()
		if el.revealItem then
			el.revealItem(item)
		end
	end)
end

statHook = function(fps, ping)
	X.stats.fps = fps
	X.stats.ping = ping
	for _, fn in ipairs({ table.unpack(X.statListeners) }) do
		fn()
	end
end

window.Refit = X.fitFull
window.destroyList = function()
	return X.onDestroy
end

do
	for _, o in ipairs(main:GetChildren()) do
		if o:IsA("GuiObject") then
			local p, sz = o.Position, o.Size
			if p.Y.Scale == 0 and p.Y.Offset >= 300 then
				o.Position = UDim2.new(p.X.Scale, p.X.Offset, 1, p.Y.Offset - 392)
			end
			if sz.X.Scale == 0 and sz.X.Offset >= 600 then
				o.Size = UDim2.new(1, sz.X.Offset - 660, sz.Y.Scale, sz.Y.Offset)
				sz = o.Size
			end
			if sz.Y.Scale == 0 and sz.Y.Offset >= 300 then
				o.Size = UDim2.new(sz.X.Scale, sz.X.Offset, 1, sz.Y.Offset - 392)
			end
		end
	end

	sideScroll.Size = UDim2.new(0, SIDE, 1, -100)
	main:GetPropertyChangedSignal("Size"):Connect(function()
		shadow.Size = main.Size + UDim2.fromOffset(48, 48)
	end)

	local clip = make(
		"Frame",
		{
			Position = UDim2.new(1, -12, 1, -12),
			Size = UDim2.fromOffset(22, 22),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 70,
		},
		main
	)

	local arc = make(
		"Frame",
		{
			Position = UDim2.fromOffset(-18, -18),
			Size = UDim2.fromOffset(36, 36),
			BackgroundTransparency = 1,
		},
		clip
	)

	round(arc, 18)
	local line = stroke(arc, hex("#FFFFFE"), 3)
	line.Transparency = .4

	local hit = make(
		"TextButton",
		{
			Text = "",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0),
			Size = UDim2.fromOffset(40, 40),
			BackgroundTransparency = 1,
			ZIndex = 71,
		},
		main
	)

	local active, start, size, pos

	hit.InputBegan:Connect(function(i)
		if not active and not maximized and isPress(i) then
			stopTweens(main)
			mainPos = main.Position
			active, start, size, pos = i, i.Position, main.Size, main.Position
			line.Transparency = 0
		end
	end)

	connect(UIS.InputChanged, function(i)
		if not active then
			return
		end
		if i ~= active and not (active.UserInputType == Enum.UserInputType.MouseButton1
			and i.UserInputType == Enum.UserInputType.MouseMovement) then
			return
		end
		local sc, d = scale.Scale, i.Position - start
		local w = math.clamp(size.X.Offset + d.X / sc, 500, 900)
		local h = math.clamp(size.Y.Offset + d.Y / sc, 300, 560)
		main.Size = UDim2.fromOffset(w, h)
		main.Position = pos + UDim2.fromOffset((w - size.X.Offset) * sc / 2, (h - size.Y.Offset) * sc / 2)
		mainPos = main.Position
	end)

	connect(UIS.InputEnded, function(i)
		if i == active then
			active = nil
			line.Transparency = .4
		end
	end)
end

return window
