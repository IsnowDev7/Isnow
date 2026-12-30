--!nocheck
-- Isnow Hub: a dock that finds and runs scripts from ScriptBlox.
-- Icons: Solar by 480 Design (CC BY 4.0)
-- Optional: loadstring(source)({ AssetBase = "https://.../assets/icons/" })

local options = ...
if type(options) ~= "table" then options = {} end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local MarketplaceService = game:GetService("MarketplaceService")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer
local env = type(getgenv) == "function" and getgenv() or _G
if env.IsnowHub then pcall(env.IsnowHub.Unload) end

local SITE = "https://scriptblox.com"
local ASSET_BASE = options.AssetBase or "https://raw.githubusercontent.com/IsnowDev7/Isnow/main/assets/icons/"
-- ScriptBlox serves many thumbnails as .webp; this proxy hands them back as PNG.
local IMAGE_PROXY = "https://wsrv.nl/?w=480&h=270&fit=cover&output=png&url="
local FOLDER = "IsnowHub"

local WIDTH, DOCK_HEIGHT, GAP, MARGIN, PAD = 456, 58, 8, 12, 16
local CARD_RADIUS = 28

local REGULAR = Enum.Font.BuilderSans
local MEDIUM = Enum.Font.BuilderSansMedium
local BOLD = Enum.Font.BuilderSansBold

local function gray(value) return Color3.fromRGB(value, value, value) end
local TEXT, SOFT, MUTED = gray(244), gray(168), gray(132)

local running = true
local connections = {} -- service signals only; instance signals end with the instance
local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(connections, connection)
	return connection
end

local function later(seconds, callback)
	task.delay(seconds, function()
		if running then callback() end
	end)
end

---------------------------------------------------------------- storage

local hasFiles = type(writefile) == "function" and type(readfile) == "function"
	and type(isfile) == "function" and type(isfolder) == "function" and type(makefolder) == "function"
local hasAssets = hasFiles and type(getcustomasset) == "function"

local settings = { HidePatched = true, KeylessOnly = false, Blur = false, ToggleKey = "RightShift", Recent = {} }

if hasFiles then
	pcall(function()
		if not isfolder(FOLDER) then makefolder(FOLDER) end
		if not isfolder(FOLDER .. "/cache") then makefolder(FOLDER .. "/cache") end
		if isfile(FOLDER .. "/settings.json") then
			local saved = HttpService:JSONDecode(readfile(FOLDER .. "/settings.json"))
			for key, default in pairs(settings) do
				if type(saved[key]) == type(default) then settings[key] = saved[key] end
			end
		end
	end)
end

local function saveSettings()
	if not hasFiles then return end
	pcall(function() writefile(FOLDER .. "/settings.json", HttpService:JSONEncode(settings)) end)
end

---------------------------------------------------------------- springs

-- Every animation is a damped spring, solved exactly each frame. Retargeting one
-- mid-flight keeps its velocity, so interrupted motion never snaps.
local springs = {}

local function drive(owner, key, goal, set, opts)
	opts = opts or {}
	local owned = springs[owner]
	if not owned then
		owned = {}
		springs[owner] = owned
	end
	local spring = owned[key]
	if not spring then
		spring = { position = {}, velocity = {} }
		for i = 1, #goal do
			spring.position[i] = opts.from[i]
			spring.velocity[i] = 0
		end
		owned[key] = spring
	end
	spring.goal, spring.set, spring.done = goal, set, opts.done
	spring.omega = 2 * math.pi / (opts.response or 0.38)
	spring.damping = opts.damping or 1
	spring.epsilon = opts.epsilon or 0.02
end

local function stepSprings(dt)
	local finished = {}
	for owner, owned in pairs(springs) do
		for key, spring in pairs(owned) do
			local w, z, moving = spring.omega, spring.damping, false
			for i = 1, #spring.goal do
				local x, v = spring.position[i] - spring.goal[i], spring.velocity[i]
				if z >= 1 then
					local c, e = v + w * x, math.exp(-w * dt)
					x, v = (x + c * dt) * e, (v - w * c * dt) * e
				else
					local wd, e = w * math.sqrt(1 - z * z), math.exp(-z * w * dt)
					local cos, sin = math.cos(wd * dt), math.sin(wd * dt)
					x, v = e * (x * cos + (v + z * w * x) / wd * sin),
						e * (v * cos - (z * w * v + w * w * x) / wd * sin)
				end
				if math.abs(x) > spring.epsilon or math.abs(v) > spring.epsilon * 12 then moving = true end
				spring.position[i], spring.velocity[i] = spring.goal[i] + x, v
			end
			if not moving then
				for i = 1, #spring.goal do spring.position[i] = spring.goal[i] end
				table.insert(finished, { owner = owner, key = key, spring = spring })
			end
			spring.set(spring.position)
		end
	end
	for _, item in ipairs(finished) do
		local owned = springs[item.owner]
		if owned and owned[item.key] == item.spring then
			owned[item.key] = nil
			if next(owned) == nil then springs[item.owner] = nil end
			if item.spring.done then item.spring.done() end
		end
	end
end

local codecs = {
	number = {
		read = function(v) return { v } end,
		write = function(p) return p[1] end,
		epsilon = 0.002,
	},
	UDim2 = {
		read = function(v) return { v.X.Scale * 1000, v.X.Offset, v.Y.Scale * 1000, v.Y.Offset } end,
		write = function(p) return UDim2.new(p[1] / 1000, p[2], p[3] / 1000, p[4]) end,
		epsilon = 0.05,
	},
	Color3 = {
		read = function(v) return { v.R, v.G, v.B } end,
		write = function(p) return Color3.new(p[1], p[2], p[3]) end,
		epsilon = 0.002,
	},
}

local function move(object, property, goal, response, damping, done)
	local codec = codecs[typeof(goal)]
	drive(object, property, codec.read(goal), function(p) object[property] = codec.write(p) end, {
		from = codec.read(object[property]), response = response, damping = damping,
		epsilon = codec.epsilon, done = done,
	})
end

---------------------------------------------------------------- layers

-- A layer fades a whole group of objects without a CanvasGroup, which would
-- render text blurry on low graphics levels.
local FADES = {
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency" },
	TextBox = { "BackgroundTransparency", "TextTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
}

local layerOf = setmetatable({}, { __mode = "k" })
local Layer = {}
Layer.__index = Layer

local function newLayer(parent, alpha)
	local layer = setmetatable({ alpha = alpha or 1, parent = parent, children = {}, items = {} }, Layer)
	if parent then parent.children[layer] = true end
	return layer
end

function Layer:shown()
	local alpha, parent = self.alpha, self.parent
	while parent do
		alpha, parent = alpha * parent.alpha, parent.parent
	end
	return alpha
end

function Layer:apply(alpha)
	for object, bases in pairs(self.items) do
		for property, base in pairs(bases) do
			object[property] = 1 - (1 - base) * alpha
		end
	end
	for child in pairs(self.children) do child:apply(alpha * child.alpha) end
end

function Layer:set(alpha)
	self.alpha = alpha
	self:apply(self:shown())
end

function Layer:fade(alpha, response, done)
	drive(self, "alpha", { alpha }, function(p) self:set(math.clamp(p[1], 0, 1)) end,
		{ from = { self.alpha }, response = response or 0.28, epsilon = 0.004, done = done })
end

function Layer:drop()
	if self.parent then self.parent.children[self] = nil end
	springs[self] = nil
end

local function setBase(object, property, value)
	local layer = layerOf[object]
	layer.items[object][property] = value
	object[property] = 1 - (1 - value) * layer:shown()
end

local function fadeBase(object, property, value, response)
	drive(object, property, { value }, function(p) setBase(object, property, math.clamp(p[1], 0, 1)) end,
		{ from = { layerOf[object].items[object][property] or 1 }, response = response or 0.2, epsilon = 0.004 })
end

local function create(class, props)
	local object = Instance.new(class)
	local parent, layer = props.Parent, props.Layer
	if FADES[class] and class ~= "UIStroke" then object.BorderSizePixel = 0 end
	for key, value in pairs(props) do
		if key ~= "Parent" and key ~= "Layer" then object[key] = value end
	end
	layer = layer or (parent and layerOf[parent])
	if layer and FADES[class] then
		local bases, shown = {}, layer:shown()
		for _, property in ipairs(FADES[class]) do
			local base = object[property]
			if base < 1 then
				bases[property] = base
				object[property] = 1 - (1 - base) * shown
			end
		end
		layerOf[object] = layer
		layer.items[object] = bases
	end
	object.Parent = parent
	return object
end

---------------------------------------------------------------- drawing

local function at(x, y) return UDim2.fromOffset(x, y) end

local function round(parent, radius)
	return create("UICorner", { Parent = parent, CornerRadius = UDim.new(0, radius) })
end

local function ramp(parent, top, bottom, rotation)
	return create("UIGradient", {
		Parent = parent, Rotation = rotation or 90, Color = ColorSequence.new(gray(top), gray(bottom)),
	})
end

local function stroke(parent, transparency)
	return create("UIStroke", {
		Parent = parent, Color = gray(255), Transparency = transparency, Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function box(parent, x, y, w, h, radius, shade, transparency)
	local frame = create("Frame", {
		Parent = parent, Position = at(x, y), Size = at(w, h),
		BackgroundColor3 = gray(shade or 0), BackgroundTransparency = shade and (transparency or 0) or 1,
	})
	if radius then round(frame, radius) end
	return frame
end

local function write(parent, text, size, font, color, x, y, w, h, extra)
	local props = {
		Parent = parent, BackgroundTransparency = 1, Text = text, TextSize = size, Font = font,
		TextColor3 = color, Position = at(x, y), Size = at(w, h),
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for key, value in pairs(extra or {}) do props[key] = value end
	return create("TextLabel", props)
end

local widths = {}
local function measure(text, size, font)
	local key = size .. tostring(font) .. text
	if not widths[key] then
		widths[key] = math.ceil(TextService:GetTextSize(text, size, font, Vector2.new(4000, 100)).X) + 1
	end
	return widths[key]
end

local function tap(target, callback, guard)
	target.Activated:Connect(function()
		if running and not (guard and not guard.live) then callback() end
	end)
end

-- hover brightens, press shrinks
local function feel(target, rest, hover, amount)
	local scale = create("UIScale", { Parent = target, Scale = 1 })
	target.MouseEnter:Connect(function() hover() end)
	target.MouseLeave:Connect(function()
		rest()
		move(scale, "Scale", 1, 0.25)
	end)
	target.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			move(scale, "Scale", amount or 0.95, 0.16)
		end
	end)
	target.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			move(scale, "Scale", 1, 0.35, 0.6)
		end
	end)
end

local function hit(parent, x, y, w, h, radius, shade, transparency)
	local target = create("TextButton", {
		Parent = parent, AutoButtonColor = false, Text = "", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at(x + w / 2, y + h / 2), Size = at(w, h),
		BackgroundColor3 = gray(shade), BackgroundTransparency = transparency or 0,
	})
	round(target, radius)
	return target
end

---------------------------------------------------------------- downloads

local function httpGet(url)
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if ok and type(body) == "string" and #body > 0 then return body end
	return nil
end

local function imageKind(data)
	if string.sub(data, 1, 4) == "\137PNG" then return ".png" end
	if string.sub(data, 1, 2) == "\255\216" then return ".jpg" end
	return nil
end

local function assetFrom(path, download)
	if not hasAssets then return nil end
	local ok, asset = pcall(function()
		for _, extension in ipairs({ ".png", ".jpg" }) do
			if isfile(path .. extension) then return getcustomasset(path .. extension) end
		end
		local data = download()
		local kind = data and imageKind(data)
		if not kind then return nil end
		writefile(path .. kind, data)
		return getcustomasset(path .. kind)
	end)
	return ok and asset or nil
end

local icons = {}
local iconUsers = {}
local ICON_NAMES = {
	"home-smile-angle-bold", "user-rounded-bold", "code-square-bold", "settings-bold",
	"magnifier-linear", "arrow-right-linear",
}

local function loadIcon(name)
	icons[name] = assetFrom(FOLDER .. "/" .. name, function() return httpGet(ASSET_BASE .. name .. ".png") end) or ""
	for _, image in ipairs(iconUsers[name] or {}) do image.Image = icons[name] end
	iconUsers[name] = nil
end

local function icon(parent, name, size, color, x, y, extra)
	local props = {
		Parent = parent, BackgroundTransparency = 1, Position = at(x, y), Size = at(size, size),
		ImageColor3 = color, Image = icons[name] or "",
	}
	for key, value in pairs(extra or {}) do props[key] = value end
	local image = create("ImageLabel", props)
	if not icons[name] then
		iconUsers[name] = iconUsers[name] or {}
		table.insert(iconUsers[name], image)
	end
	return image
end

local thumbnails = {}
local thumbQueue, thumbWorkers = {}, 0

local function thumbnailUrl(image)
	if type(image) ~= "string" or image == "" or string.find(image, "no-script", 1, true) then return nil end
	if string.sub(image, 1, 1) == "/" then return SITE .. image end
	if string.sub(image, 1, 8) == "https://" then return image end
	return nil
end

local function downloadThumbnail(url)
	local data
	if not string.find(url, "%.webp$") then
		data = httpGet(url)
		if data and imageKind(data) then return data end
	end
	return httpGet(IMAGE_PROXY .. HttpService:UrlEncode(url))
end

local function workThumbnails()
	thumbWorkers = thumbWorkers + 1
	while running and #thumbQueue > 0 do
		local url = table.remove(thumbQueue, 1)
		local entry = thumbnails[url]
		local name = string.sub(string.gsub(url, "[^%w]", "_"), -100)
		entry.asset = assetFrom(FOLDER .. "/cache/" .. name, function() return downloadThumbnail(url) end)
		entry.ready = true
		for _, callback in ipairs(entry.waiting) do callback(entry.asset) end
		entry.waiting = {}
	end
	thumbWorkers = thumbWorkers - 1
end

local function withThumbnail(image, callback)
	local url = thumbnailUrl(image)
	if not url then return end
	local entry = thumbnails[url]
	if entry and entry.ready then
		callback(entry.asset, true)
		return
	end
	if not entry then
		entry = { waiting = {} }
		thumbnails[url] = entry
		table.insert(thumbQueue, url)
	end
	table.insert(entry.waiting, callback)
	if thumbWorkers < 4 and #thumbQueue > 0 then task.spawn(workThumbnails) end
end

local function thumbnail(parent, x, y, w, h, radius, image)
	local frame = box(parent, x, y, w, h, radius, 34)
	local glyph = icon(frame, "code-square-bold", math.min(22, math.floor(h * 0.45)), gray(96), 0, 0, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	local picture = create("ImageLabel", {
		Parent = frame, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Crop, ImageTransparency = 1,
	})
	round(picture, radius)
	withThumbnail(image, function(asset, instant)
		if not asset or not frame.Parent then return end
		picture.Image = asset
		if instant then
			setBase(picture, "ImageTransparency", 0)
			setBase(glyph, "ImageTransparency", 1)
		else
			fadeBase(picture, "ImageTransparency", 0, 0.45)
			fadeBase(glyph, "ImageTransparency", 1, 0.3)
		end
	end)
	return frame
end

---------------------------------------------------------------- ScriptBlox

local responses = {}

-- Yields. Returns the decoded body, or nil and a reason.
local function api(path, params)
	local query = {}
	for _, pair in ipairs(params or {}) do
		table.insert(query, pair[1] .. "=" .. HttpService:UrlEncode(tostring(pair[2])))
	end
	local url = SITE .. "/api/script/" .. path .. (#query > 0 and "?" .. table.concat(query, "&") or "")
	if responses[url] then return responses[url] end
	local body = httpGet(url)
	if not body then return nil, "ScriptBlox didn't answer." end
	local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
	if not ok or type(data) ~= "table" then return nil, "ScriptBlox sent something unreadable." end
	if data.message and not data.result and not data.script then return nil, tostring(data.message) end
	responses[url] = data
	return data
end

local function filtered(params)
	if settings.HidePatched then table.insert(params, { "patched", 0 }) end
	if settings.KeylessOnly then table.insert(params, { "key", 0 }) end
	return params
end

local function clean(text)
	text = string.gsub(tostring(text or ""), "%s+", " ")
	text = string.gsub(text, "&(%w+);", { lt = "<", gt = ">", quot = "\"", apos = "'", nbsp = " " })
	text = string.gsub(text, "&#0*39;", "'")
	text = string.gsub(text, "&amp;", "&")
	return (string.gsub(string.gsub(text, "^ ", ""), " $", ""))
end

local function normalize(raw)
	local gameInfo = type(raw.game) == "table" and raw.game or {}
	local place = clean(gameInfo.name)
	local bare = clean(string.gsub(place, "%b[]", "")) -- "[UPDATE 3] Game" -> "Game"
	if bare ~= "" then place = bare end
	local specific = not raw.isHub and not raw.isUniversal and place ~= "" and place or nil
	-- a hub's title lists the games it covers; its own name is in scriptName
	if raw.isHub then place = clean(raw.scriptName and raw.title or "Script hub")
	elseif not specific then place = "Universal" end
	local author = type(raw.owner) == "table" and raw.owner.username
		or type(raw.credits) == "table" and raw.credits[1] or nil
	return {
		slug = raw.slug or raw._id,
		title = clean(raw.isHub and raw.scriptName or raw.title or "Untitled"),
		place = place, game = specific,
		image = raw.image or gameInfo.imageUrl,
		views = tonumber(raw.views) or 0,
		likes = tonumber(raw.likeCount), dislikes = tonumber(raw.dislikeCount),
		verified = raw.verified == true, key = raw.key == true,
		paid = raw.scriptType == "paid", patched = raw.isPatched == true,
		updated = raw.updatedAt or raw.lastUpdate, created = raw.createdAt,
		author = author and clean(author) or nil,
		features = raw.features and clean(raw.features) or nil,
		code = raw.script,
	}
end

local function listOf(data)
	local result = type(data.result) == "table" and data.result or {}
	local scripts = {}
	for _, raw in ipairs(result.scripts or {}) do table.insert(scripts, normalize(raw)) end
	return scripts, tonumber(result.nextPage)
end

local function short(value)
	for _, unit in ipairs({ { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }) do
		if value >= unit[1] then
			local scaled = value / unit[1]
			local text = string.format(scaled >= 100 and "%.0f" or "%.1f", scaled)
			return (string.gsub(text, "%.0$", "")) .. unit[2]
		end
	end
	return string.format("%d", math.floor(value))
end

local function viewsText(script)
	return short(script.views) .. (script.views == 1 and " view" or " views")
end

local function ageText(script)
	local stamp, verb = script.updated, "updated "
	if type(stamp) ~= "string" then stamp, verb = script.created, "added " end
	if type(stamp) ~= "string" then return nil end
	local ok, seconds = pcall(function()
		return DateTime.now().UnixTimestamp - DateTime.fromIsoDate(stamp).UnixTimestamp
	end)
	if not ok then return nil end
	for _, unit in ipairs({ { 31536000, "y" }, { 2592000, "mo" }, { 604800, "w" }, { 86400, "d" }, { 3600, "h" } }) do
		if seconds >= unit[1] then return verb .. string.format("%d", math.floor(seconds / unit[1])) .. unit[2] .. " ago" end
	end
	return verb .. "just now"
end

local function joined(...)
	local parts = {}
	for i = 1, select("#", ...) do
		local part = select(i, ...)
		if part and part ~= "" then table.insert(parts, part) end
	end
	return table.concat(parts, " · ")
end

---------------------------------------------------------------- shell

local function guiParent()
	if type(gethui) == "function" then
		local ok, hidden = pcall(gethui)
		if ok and hidden then return hidden end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local gui = create("ScreenGui", {
	Name = "IsnowHub", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 120,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = guiParent(),
})
local base = newLayer(nil, 1)
local root = create("Frame", {
	Parent = gui, Layer = base, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -MARGIN), Size = at(WIDTH, DOCK_HEIGHT),
})
local rootScale = create("UIScale", { Parent = root, Scale = 1 })

-- shadow + rounded body with a lit rim, shared by the dock and the card
local function shell(layer, radius, zIndex, top, bottom)
	local shadow = {}
	for i = 1, 8 do
		shadow[i] = create("Frame", {
			Parent = root, Layer = layer, ZIndex = zIndex,
			BackgroundColor3 = gray(0), BackgroundTransparency = 0.975,
		})
		round(shadow[i], radius + i * 2)
	end
	local body = create("Frame", {
		Parent = root, Layer = layer, ZIndex = zIndex + 1, ClipsDescendants = true, Active = true,
		BackgroundColor3 = gray(255),
	})
	round(body, radius)
	ramp(body, top, bottom)
	local rim = stroke(body, 0.82)
	ramp(rim, 110, 255)
	return {
		body = body,
		place = function(x, y, w, h)
			body.Position, body.Size = at(x, y), at(w, h)
			for i, frame in ipairs(shadow) do
				local spread = i * 2
				frame.Position, frame.Size = at(x - spread, y - spread + 4), at(w + spread * 2, h + spread * 2)
			end
		end,
	}
end

local dockLayer = newLayer(base, 0)
local cardLayer = newLayer(base, 0)
local cardShell = shell(cardLayer, CARD_RADIUS, 1, 10, 22)
local dockShell = shell(dockLayer, DOCK_HEIGHT / 2, 3, 27, 8)
local dockBody, cardBody = dockShell.body, cardShell.body
cardBody.Visible = false

local stage = create("Frame", { Parent = cardBody, BackgroundTransparency = 1, Size = at(WIDTH, 1200) })

local lift = 0
local function maxCard()
	local viewport = workspace.CurrentCamera.ViewportSize
	return math.floor((viewport.Y - MARGIN - lift) / rootScale.Scale - DOCK_HEIGHT - GAP - 14)
end

local function reflow()
	local viewport = workspace.CurrentCamera.ViewportSize
	rootScale.Scale = math.min((viewport.X - 24) / WIDTH, math.clamp(viewport.Y / 540, 1, 2))
	lift = 0
	if UserInputService.OnScreenKeyboardVisible then
		lift = math.max(0, viewport.Y - UserInputService.OnScreenKeyboardPosition.Y)
	end
	move(root, "Position", UDim2.new(0.5, 0, 1, -MARGIN - lift), 0.3)
end

---------------------------------------------------------------- moving parts

local spinners, shimmers = {}, {}

local function spinner(parent, size, x, y)
	local layer = newLayer(layerOf[parent], 0)
	local ring = create("Frame", {
		Parent = parent, Layer = layer, BackgroundTransparency = 1, Position = at(x, y), Size = at(size, size),
	})
	round(ring, size / 2)
	local line = create("UIStroke", { Parent = ring, Color = gray(210), Thickness = 1.5, Transparency = 0 })
	local sweep = create("UIGradient", {
		Parent = line, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.25),
			NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
		}),
	})
	spinners[sweep] = ring
	return layer
end

local function skeleton(parent, x, y, w, h, radius)
	local bone = box(parent, x, y, w, h, radius, 60)
	local sweep = create("UIGradient", {
		Parent = bone, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, gray(130)), ColorSequenceKeypoint.new(0.5, gray(240)),
			ColorSequenceKeypoint.new(1, gray(130)),
		}),
	})
	shimmers[sweep] = bone
	return bone
end

local clockTime = 0
connect(RunService.RenderStepped, function(dt)
	dt = math.min(dt, 0.1)
	clockTime = clockTime + dt
	stepSprings(dt)
	for sweep, ring in pairs(spinners) do
		if ring.Parent then sweep.Rotation = (clockTime * 420) % 360 else spinners[sweep] = nil end
	end
	local offset = Vector2.new((clockTime * 1.5) % 2.6 - 1.3, 0)
	for sweep, bone in pairs(shimmers) do
		if bone.Parent then sweep.Offset = offset else shimmers[sweep] = nil end
	end
end)

-- slides a group up into place while it fades in
local function reveal(parent, delay, distance)
	local layer = newLayer(layerOf[parent], 0)
	local group = create("Frame", {
		Parent = parent, Layer = layer, BackgroundTransparency = 1,
		Position = at(0, distance or 12), Size = at(WIDTH, 1),
	})
	later(delay, function()
		if not group.Parent then return end
		layer:fade(1, 0.34)
		move(group, "Position", at(0, 0), 0.42)
	end)
	return group
end

---------------------------------------------------------------- dock

local itemsLayer = newLayer(dockLayer, 1)
local items = create("Frame", {
	Parent = dockBody, Layer = itemsLayer, BackgroundTransparency = 1, Size = at(WIDTH, DOCK_HEIGHT), Visible = false,
})
local messageLayer = newLayer(dockLayer, 0)
local message = write(dockBody, "", 14, MEDIUM, TEXT, 21, 0, WIDTH - 70, DOCK_HEIGHT, { Layer = messageLayer })
local dockSpinner = spinner(dockBody, 15, WIDTH - 38, (DOCK_HEIGHT - 15) / 2)

local clockLayer = newLayer(itemsLayer, 0)
local clock = create("TextButton", {
	Parent = items, Layer = clockLayer, BackgroundTransparency = 1, AutoButtonColor = false,
	Font = MEDIUM, TextSize = 14, TextColor3 = TEXT, Text = os.date("%H:%M"),
	Position = at(8, 0), Size = at(62, DOCK_HEIGHT),
})

local avatarLayer = newLayer(itemsLayer, 0)
local avatar = create("ImageLabel", {
	Parent = items, Layer = avatarLayer, BackgroundColor3 = gray(34), Position = at(WIDTH - 46, 13), Size = at(32, 32),
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150",
})
round(avatar, 16)

local function setDock(p) dockShell.place(p[1], p[2], p[3], DOCK_HEIGHT) end
local dockRect = { 0, 90, WIDTH }
setDock(dockRect)
local function moveDock(x, y, w, response, damping)
	drive(dockShell, "rect", { x, y, w }, function(p)
		dockRect = { p[1], p[2], p[3] }
		setDock(p)
	end, { from = dockRect, response = response, damping = damping, epsilon = 0.05 })
end

local tabs = {
	{ icon = "home-smile-angle-bold", name = "Home", blurb = "Where you are, and what you ran last." },
	{ icon = "user-rounded-bold", name = "Player", blurb = "Your account in this server." },
	{ icon = "code-square-bold", name = "Scripts", blurb = "Search ScriptBlox and run what you find." },
	{ icon = "settings-bold", name = "Settings", blurb = "Search filters, shortcut and storage." },
}
local activeTab

local function layoutTabs(response)
	local x = 78
	for i, tab in ipairs(tabs) do
		local w = i == activeTab and 63 or 39
		tab.center = x + w / 2
		if response then
			move(tab.button, "Position", at(tab.center, DOCK_HEIGHT / 2), response, 0.86)
			move(tab.button, "Size", at(w, 32), response, 0.86)
		else
			tab.button.Position, tab.button.Size = at(tab.center, DOCK_HEIGHT / 2), at(w, 32)
		end
		x = x + w + 5
	end
end

local function paintTab(i, hovered)
	local tab, on = tabs[i], i == activeTab
	move(tab.button, "BackgroundColor3", gray(on and 86 or hovered and 52 or 36), 0.22)
	move(tab.image, "ImageColor3", gray((on or hovered) and 255 or 160), 0.22)
	fadeBase(tab.rim, "Transparency", on and 0.62 or 0.88, 0.22)
end

for i, tab in ipairs(tabs) do
	tab.layer = newLayer(itemsLayer, 0)
	tab.button = create("TextButton", {
		Parent = items, Layer = tab.layer, AutoButtonColor = false, Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = gray(36),
	})
	round(tab.button, 16)
	ramp(tab.button, 255, 170)
	tab.rim = stroke(tab.button, 0.88)
	ramp(tab.rim, 255, 120)
	tab.image = icon(tab.button, tab.icon, 18, gray(160), 0, 0, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	feel(tab.button, function() paintTab(i) end, function() paintTab(i, true) end, 0.92)
end
layoutTabs()

local messageToken = 0
local function say(text, seconds, busy)
	messageToken = messageToken + 1
	local token = messageToken
	itemsLayer:fade(0, 0.22, function() items.Visible = false end)
	later(0.16, function()
		if token ~= messageToken then return end
		message.Text = text
		messageLayer:fade(1, 0.26)
		dockSpinner:fade(busy and 1 or 0, 0.26)
	end)
	if not seconds then return end
	later(seconds, function()
		if token ~= messageToken then return end
		messageLayer:fade(0, 0.22)
		dockSpinner:fade(0, 0.22)
		later(0.18, function()
			if token ~= messageToken then return end
			items.Visible = true
			itemsLayer:fade(1, 0.28)
		end)
	end)
end

---------------------------------------------------------------- card

local card = { open = false, height = 160, pinned = true, rect = { 0, 0, WIDTH, 160 } }
local currentPage

local function setCard(p)
	card.rect = { p[1], p[2], p[3], p[4] }
	cardShell.place(p[1], p[2], math.max(1, p[3]), math.max(1, p[4]))
	-- while opening, the content stays put and the card grows around it
	stage.Position = at(-p[1], card.pinned and (-GAP - card.height - p[2]) or 0)
end

local function moveCard(x, y, w, h, response, done)
	drive(card, "rect", { x, y, w, h }, setCard, { from = card.rect, response = response, epsilon = 0.05, done = done })
end

local function resizeCard(height)
	card.height = height
	if not card.open then return end
	card.pinned = false
	moveCard(0, -GAP - height, WIDTH, height, 0.42)
end

local function newPage(height)
	local layer = newLayer(cardLayer, 0)
	return {
		live = true, height = height, layer = layer,
		root = create("Frame", { Parent = stage, Layer = layer, BackgroundTransparency = 1, Size = at(WIDTH, 1200) }),
	}
end

local function closePage(page)
	page.live = false
	page.layer:drop()
	page.root:Destroy()
	if page.hero then
		page.hero.layer:drop()
		page.hero.frame:Destroy()
	end
end

local function showPage(page, dx, dy)
	local old = currentPage
	if old == page then return end
	currentPage = page
	page.live = true
	page.root.Visible = true
	if old then
		old.live = false
		if old.hero then old.hero.layer:fade(0, 0.2) end
		move(old.root, "Position", at(-(dx or 0), -(dy or 0)), 0.32)
		old.layer:fade(0, 0.2, function()
			if old.keep then old.root.Visible = false else closePage(old) end
		end)
	end
	springs[page.root] = nil
	page.root.Position = at(dx or 0, dy or 0)
	move(page.root, "Position", at(0, 0), 0.42)
	page.layer:fade(1, 0.32)
	resizeCard(page.height)
end

local blur
local function setBlur(on)
	if not settings.Blur and not blur then return end
	if not blur then
		blur = Instance.new("BlurEffect")
		blur.Name, blur.Size, blur.Parent = "IsnowHubBlur", 0, Lighting
	end
	move(blur, "Size", on and settings.Blur and 14 or 0, 0.5)
end

local function closeCard()
	if not card.open then return end
	card.open = false
	local tab = tabs[activeTab]
	activeTab = nil
	card.pinned = true
	layoutTabs(0.38)
	for i in ipairs(tabs) do paintTab(i) end
	setBlur(false)
	cardLayer:fade(0, 0.3)
	moveCard(tab.center - 80, -26, 160, 70, 0.36, function()
		if card.open then return end
		cardBody.Visible = false
		if currentPage then
			currentPage.live = false
			if currentPage.keep then
				currentPage.layer:set(0)
				currentPage.root.Visible = false
			else
				closePage(currentPage)
			end
			currentPage = nil
		end
	end)
end

local PAGES = {}

local function introPage(i)
	local tab = tabs[i]
	local page = newPage(150)
	icon(page.root, tab.icon, 18, TEXT, 24, 45)
	write(page.root, tab.name, 17, BOLD, TEXT, 50, 42, 300, 24)
	write(page.root, tab.blurb, 13, REGULAR, SOFT, 24, 68, 300, 20)
	local go = hit(page.root, WIDTH - PAD - 66, 150 - PAD - 32, 66, 32, 16, 36)
	ramp(go, 255, 190)
	stroke(go, 0.88)
	local text = write(go, "Go", 13, MEDIUM, gray(214), 15, 0, 22, 32)
	local arrow = icon(go, "arrow-right-linear", 13, gray(214), 37, 9.5)
	feel(go, function()
		move(go, "BackgroundColor3", gray(36), 0.2)
		move(text, "TextColor3", gray(214), 0.2)
		move(arrow, "Position", at(37, 9.5), 0.3)
	end, function()
		move(go, "BackgroundColor3", gray(58), 0.2)
		move(text, "TextColor3", TEXT, 0.2)
		move(arrow, "Position", at(40, 9.5), 0.3, 0.6)
	end)
	tap(go, function()
		tab.entered = true
		showPage(PAGES[tab.name](), 0, 26)
	end, page)
	return page
end

local function selectTab(i)
	if activeTab == i then return closeCard() end
	local previous = activeTab
	activeTab = i
	layoutTabs(0.4)
	for n in ipairs(tabs) do paintTab(n) end
	local page = tabs[i].entered and PAGES[tabs[i].name]() or introPage(i)
	if card.open then
		showPage(page, i > previous and 34 or -34, 0)
		return
	end
	-- a page left over from a close that is still animating
	if currentPage then
		if currentPage ~= page then
			if currentPage.keep then
				currentPage.live = false
				currentPage.layer:set(0)
				currentPage.root.Visible = false
			else
				closePage(currentPage)
			end
		end
		currentPage = nil
	end
	card.open, card.pinned, card.height = true, true, page.height
	cardBody.Visible = true
	currentPage = page
	page.live = true
	page.root.Visible = true
	springs[page.root] = nil
	page.root.Position = at(0, 0)
	if cardLayer.alpha < 0.05 then
		springs[card] = nil
		setCard({ tabs[i].center - 80, -26, 160, 70 })
	end
	cardLayer:fade(1, 0.24)
	page.layer:fade(1, 0.44)
	moveCard(0, -GAP - page.height, WIDTH, page.height, 0.44)
	setBlur(true)
end

for i, tab in ipairs(tabs) do
	tap(tab.button, function() selectTab(i) end)
end

---------------------------------------------------------------- shared pieces

local TAGS = {
	Verified = { Color3.fromRGB(32, 42, 78), Color3.fromRGB(178, 194, 255) },
	Patched = { Color3.fromRGB(70, 30, 30), Color3.fromRGB(255, 180, 172) },
	Key = { gray(44), gray(208) },
	Paid = { gray(44), gray(208) },
}

local function tagsOf(script)
	local list, total = {}, 0
	for _, name in ipairs({ "Verified", "Key", "Paid", "Patched" }) do
		if script[string.lower(name)] then
			local w = measure(name, 11, MEDIUM) + 14
			table.insert(list, { name = name, width = w })
			total = total + w + 4
		end
	end
	return list, total
end

local function drawTags(parent, list, x, y)
	for _, tag in ipairs(list) do
		local pill = box(parent, x, y, tag.width, 17, 8.5, 0)
		pill.BackgroundColor3 = TAGS[tag.name][1]
		write(pill, tag.name, 11, MEDIUM, TAGS[tag.name][2], 7, 0, tag.width, 16, { TextTruncate = Enum.TextTruncate.None })
		x = x + tag.width + 4
	end
end

local openDetail

local function scriptRow(parent, script, x, y, w, guard)
	local target = hit(parent, x, y, w, 48, 14, 30, 1)
	local thumb = thumbnail(target, 9, 8, 57, 32, 8, script.image)
	local list, tagsWidth = tagsOf(script)
	local room = w - 76 - 12 - tagsWidth - 4
	local titleWidth = math.min(room, measure(script.title, 13, MEDIUM))
	write(target, script.title, 13, MEDIUM, TEXT, 76, 7, titleWidth, 18)
	drawTags(target, list, 76 + titleWidth + 6, 8)
	write(target, joined(viewsText(script), ageText(script), script.place), 12, REGULAR, MUTED, 76, 25, w - 88, 16)
	feel(target, function() fadeBase(target, "BackgroundTransparency", 1) end,
		function() fadeBase(target, "BackgroundTransparency", 0) end, 0.985)
	tap(target, function() openDetail(script, thumb) end, guard)
	return target
end

local function boneRow(parent, x, y)
	skeleton(parent, x + 9, y + 8, 57, 32, 8)
	skeleton(parent, x + 76, y + 12, 130, 9, 4.5)
	skeleton(parent, x + 76, y + 28, 190, 7, 3.5)
end

local function textButton(parent, text, x, y, w, primary, callback, guard)
	local target = hit(parent, x, y, w, 34, 17, primary and 48 or 30)
	ramp(target, 255, 190)
	stroke(target, primary and 0.8 or 0.9)
	local label = write(target, text, 13, MEDIUM, primary and TEXT or gray(200), 0, 0, w, 33, {
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	feel(target, function() move(target, "BackgroundColor3", gray(primary and 48 or 30), 0.2) end,
		function() move(target, "BackgroundColor3", gray(primary and 72 or 48), 0.2) end)
	tap(target, callback, guard)
	return label
end

local function tile(parent, x, y, w, caption, value)
	local frame = box(parent, x, y, w, 58, 16, 24)
	stroke(frame, 0.94)
	local label = write(frame, value, 16, MEDIUM, TEXT, 13, 9, w - 20, 22)
	write(frame, caption, 12, REGULAR, MUTED, 13, 31, w - 20, 16)
	return label
end

---------------------------------------------------------------- running

local function remember(script)
	for i = #settings.Recent, 1, -1 do
		if settings.Recent[i].slug == script.slug then table.remove(settings.Recent, i) end
	end
	table.insert(settings.Recent, 1, script)
	while #settings.Recent > 3 do table.remove(settings.Recent) end
	saveSettings()
end

local function runScript(script)
	closeCard()
	local code = script.code
	if type(code) ~= "string" or code == "" then return say("This one has no code to run.", 2.4) end
	if type(loadstring) ~= "function" then return say("This executor has no loadstring.", 2.4) end
	local chunk, problem = loadstring(code)
	if not chunk then
		warn("[Isnow Hub] " .. script.title .. ": " .. tostring(problem))
		return say("That script doesn't compile.", 2.4)
	end
	remember(script)
	say("Running " .. script.title, 1.8, true)
	task.spawn(function()
		local ok, reason = pcall(chunk)
		if not ok and running then
			warn("[Isnow Hub] " .. script.title .. ": " .. tostring(reason))
			say("It stopped with an error. See the console.", 2.6)
		end
	end)
end

---------------------------------------------------------------- detail

openDetail = function(script, source)
	local back = currentPage
	local page = newPage(220)
	local rootFrame = page.root

	-- the thumbnail you tapped flies to its place on the next page
	local heroLayer = newLayer(cardLayer, 1)
	local hero = create("Frame", { Parent = stage, Layer = heroLayer, BackgroundTransparency = 1, ZIndex = 3 })
	local picture = thumbnail(hero, 0, 0, 159, 90, 14, script.image)
	picture.Size = UDim2.fromScale(1, 1)
	local function sourceRect()
		local delta = (source.AbsolutePosition - stage.AbsolutePosition) / rootScale.Scale
		local size = source.AbsoluteSize / rootScale.Scale
		return at(delta.X, delta.Y), at(size.X, size.Y)
	end
	hero.Position, hero.Size = sourceRect()
	move(hero, "Position", at(PAD, PAD), 0.44, 0.9)
	move(hero, "Size", at(159, 90), 0.44, 0.9)

	local x, w = 191, WIDTH - 191 - PAD
	local twoLines = measure(script.title, 16, BOLD) > w
	write(rootFrame, script.title, 16, BOLD, TEXT, x, PAD, w, twoLines and 38 or 20, {
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
	})
	local y = PAD + (twoLines and 41 or 24)
	write(rootFrame, joined(script.place, script.author and "by " .. script.author), 12, REGULAR, SOFT, x, y, w, 16)
	local votes = (script.likes or 0) + (script.dislikes or 0)
	local liked = votes > 0 and string.format("%d%% liked", math.floor((script.likes or 0) / votes * 100 + 0.5)) or nil
	write(rootFrame, joined(viewsText(script), liked, ageText(script)), 12, REGULAR, MUTED, x, y + 17, w, 16)
	drawTags(rootFrame, (tagsOf(script)), x, y + 38)

	local about = write(rootFrame, script.features or "", 12, REGULAR, SOFT, PAD, 118, WIDTH - PAD * 2, 44, {
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
	})

	local function leave()
		page.hero = nil
		if source.Parent then
			local position, size = sourceRect()
			move(hero, "Position", position, 0.4)
			move(hero, "Size", size, 0.4)
		end
		heroLayer:fade(0, 0.42, function()
			heroLayer:drop()
			hero:Destroy()
		end)
	end

	textButton(rootFrame, "Cancel", WIDTH - PAD - 118 - 8 - 76, 170, 76, false, function()
		leave()
		showPage(back, 0, 0)
	end, page)
	textButton(rootFrame, "Run script", WIDTH - PAD - 118, 170, 118, true, function()
		runScript(script)
	end, page)

	page.hero = { layer = heroLayer, frame = hero }
	showPage(page, 0, 14)

	if script.features or not script.slug then return end
	local bones = newLayer(page.layer, 1)
	local holder = create("Frame", { Parent = rootFrame, Layer = bones, BackgroundTransparency = 1, Size = at(WIDTH, 220) })
	skeleton(holder, PAD, 122, 400, 8, 4)
	skeleton(holder, PAD, 138, 340, 8, 4)
	task.spawn(function()
		local data = api(HttpService:UrlEncode(script.slug))
		if not running or not rootFrame.Parent then return end
		if data and type(data.script) == "table" then
			local full = normalize(data.script)
			script.features = full.features
			if type(full.code) == "string" and full.code ~= "" then script.code = full.code end
		end
		bones:fade(0, 0.2, function()
			bones:drop()
			holder:Destroy()
		end)
		setBase(about, "TextTransparency", 1)
		about.Text = script.features and script.features ~= "" and script.features or "The author didn't add a description."
		fadeBase(about, "TextTransparency", 0, 0.4)
	end)
end

---------------------------------------------------------------- scripts page

local scriptsPage

local function buildScripts()
	local page = newPage(230)
	page.keep = true
	local body, mode, token = nil, nil, 0
	local typed = ""

	local bar = create("Frame", {
		Parent = page.root, BackgroundColor3 = gray(24), Position = at(PAD, PAD), Size = at(WIDTH - PAD * 2, 38),
	})
	round(bar, 19)
	local barRim = stroke(bar, 0.92)
	local glass = icon(bar, "magnifier-linear", 16, MUTED, 15, 11)
	local input = create("TextBox", {
		Parent = bar, BackgroundTransparency = 1, Position = at(40, 0), Size = at(WIDTH - PAD * 2 - 140, 38),
		Font = REGULAR, TextSize = 14, TextColor3 = TEXT, PlaceholderText = "Search scripts",
		PlaceholderColor3 = MUTED, Text = "", ClearTextOnFocus = false, ClipsDescendants = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local countLayer = newLayer(page.layer, 0)
	local count = write(bar, "", 12, REGULAR, MUTED, WIDTH - PAD * 2 - 106, 0, 90, 37, {
		Layer = countLayer, TextXAlignment = Enum.TextXAlignment.Right,
	})
	local wait = spinner(bar, 14, WIDTH - PAD * 2 - 32, 12)

	local function busy(on)
		wait:fade(on and 1 or 0, 0.2)
		if on then countLayer:fade(0, 0.15) end
	end

	local function setBody(height, build)
		local old = body
		local layer = newLayer(page.layer, 0)
		local frame = create("Frame", {
			Parent = page.root, Layer = layer, BackgroundTransparency = 1, Position = at(0, 14), Size = at(WIDTH, 1200),
		})
		body = { layer = layer, root = frame, live = true }
		if old then
			old.live = false
			old.layer:fade(0, 0.18, function()
				old.layer:drop()
				old.root:Destroy()
			end)
		end
		layer:fade(1, 0.3)
		move(frame, "Position", at(0, 0), 0.4)
		page.height = height
		if currentPage == page then resizeCard(height) end
		build(frame, body)
	end

	local browse, suggest, results

	local function notice(text, retry)
		mode = "notice"
		setBody(166, function(frame, guard)
			write(frame, text, 13, REGULAR, SOFT, PAD, 72, WIDTH - PAD * 2, 20, {
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			textButton(frame, retry and "Try again" or "Back to browsing", WIDTH / 2 - 66, 106, 132, false, function()
				if retry then
					retry()
				else
					input.Text = ""
				end
			end, guard)
		end)
	end

	local function gridCard(parent, script, x, guard)
		local target = hit(parent, x, 0, 132, 126, 18, 24)
		local rim = stroke(target, 0.94)
		local thumb = thumbnail(target, 7, 7, 118, 66, 12, script.image)
		write(target, script.title, 13, MEDIUM, TEXT, 11, 80, 112, 18)
		write(target, joined(script.key and "Key" or nil, viewsText(script)), 12, REGULAR, MUTED, 11, 98, 112, 16)
		feel(target, function()
			move(target, "BackgroundColor3", gray(24), 0.2)
			fadeBase(rim, "Transparency", 0.94)
		end, function()
			move(target, "BackgroundColor3", gray(36), 0.2)
			fadeBase(rim, "Transparency", 0.84)
		end, 0.96)
		tap(target, function() openDetail(script, thumb) end, guard)
	end

	browse = function()
		mode, token = "browse", token + 1
		local mine = token
		busy(false)
		countLayer:fade(0, 0.15)
		local label, holder, bones
		setBody(232, function(frame, guard)
			label = write(frame, "Popular", 12, REGULAR, MUTED, PAD + 5, 62, 300, 18)
			setBase(label, "TextTransparency", 1)
			bones = newLayer(layerOf[frame], 1)
			holder = create("Frame", { Parent = frame, Layer = bones, BackgroundTransparency = 1, Size = at(WIDTH, 232) })
			for i = 0, 2 do
				local x = PAD + i * 140
				box(holder, x, 88, 132, 126, 18, 20)
				skeleton(holder, x + 7, 95, 118, 66, 12)
				skeleton(holder, x + 11, 172, 92, 8, 4)
				skeleton(holder, x + 11, 190, 58, 7, 3.5)
			end
		end)
		local frame, guard = body.root, body
		task.spawn(function()
			local heading = "For this game"
			local data, problem
			if game.PlaceId > 0 then
				data = api("fetch", filtered({ { "placeId", game.PlaceId }, { "sortBy", "views" }, { "max", 9 } }))
			end
			local scripts = data and listOf(data) or {}
			if #scripts == 0 then
				heading = "Popular everywhere"
				data, problem = api("fetch", filtered({ { "universal", 1 }, { "sortBy", "views" }, { "max", 9 } }))
				scripts = data and listOf(data) or {}
			end
			if not running or mine ~= token then return end
			if #scripts == 0 then
				return notice(problem or "Nothing here with your current filters.", browse)
			end
			label.Text = heading
			fadeBase(label, "TextTransparency", 0, 0.3)
			bones:fade(0, 0.25, function()
				bones:drop()
				holder:Destroy()
			end)
			local strip = create("ScrollingFrame", {
				Parent = frame, BackgroundTransparency = 1, Position = at(0, 84), Size = at(WIDTH, 134),
				CanvasSize = at(PAD * 2 + #scripts * 140 - 8, 0), ScrollBarThickness = 0,
				ScrollingDirection = Enum.ScrollingDirection.X,
			})
			for i, script in ipairs(scripts) do
				gridCard(reveal(strip, math.min(i - 1, 4) * 0.06, 14), script, PAD + (i - 1) * 140, guard)
			end
		end)
	end

	local function escape(text)
		text = string.gsub(text, "&", "&amp;")
		text = string.gsub(text, "<", "&lt;")
		return (string.gsub(text, ">", "&gt;"))
	end

	local function highlight(text, query)
		local from, to = string.find(string.lower(text), string.lower(query), 1, true)
		if not from then return escape(text) end
		return escape(string.sub(text, 1, from - 1)) .. "<font color=\"#F4F4F4\">"
			.. escape(string.sub(text, from, to)) .. "</font>" .. escape(string.sub(text, to + 1))
	end

	local function suggestionsFor(query, scripts)
		local list, seen = { query }, { [string.lower(query)] = true }
		for _, field in ipairs({ "game", "title" }) do
			for _, script in ipairs(scripts) do
				local text = script[field] or ""
				local lower = string.lower(text)
				if #list < 4 and #text > 0 and #text < 48 and not seen[lower] and string.find(lower, string.lower(query), 1, true) then
					seen[lower] = true
					table.insert(list, text)
				end
			end
		end
		return list
	end

	-- the most viewed script that names the query goes first
	local function promote(scripts, query)
		local best, plain = nil, string.lower(query)
		for i, script in ipairs(scripts) do
			local names = string.lower(script.title .. "\n" .. script.place)
			if string.find(names, plain, 1, true) and (not best or script.views > scripts[best].views) then best = i end
		end
		if best then table.insert(scripts, 1, table.remove(scripts, best)) end
	end

	local rawLabel
	local function drawSuggest(query, scripts)
		local list = scripts and suggestionsFor(query, scripts) or { query }
		local fit = math.floor((maxCard() - 62 - 146) / 30)
		while #list > math.max(1, fit) do table.remove(list) end
		local split = 62 + #list * 30 + 8
		setBody(split + 30 + 2 * 50 + 12, function(frame, guard)
			for i, text in ipairs(list) do
				local parent = (scripts and i > 1) and reveal(frame, i * 0.035, 8) or frame
				local target = hit(parent, 8, 60 + (i - 1) * 30, WIDTH - 16, 29, 10, 28, 1)
				icon(target, "magnifier-linear", 13, gray(116), 24, 8)
				local label = write(target, highlight(text, query), 13, REGULAR, gray(150), 48, 0, WIDTH - 90, 28, { RichText = true })
				if i == 1 then rawLabel = label end
				feel(target, function() fadeBase(target, "BackgroundTransparency", 1) end,
					function() fadeBase(target, "BackgroundTransparency", 0) end, 0.985)
				tap(target, function() results(i == 1 and typed or text) end, guard)
			end
			box(frame, PAD + 5, split, WIDTH - PAD * 2 - 10, 1, nil, 34)
			write(frame, "Scripts", 12, REGULAR, MUTED, PAD + 5, split + 8, 200, 18)
			for i = 1, 2 do
				local y = split + 30 + (i - 1) * 50
				if not scripts then
					boneRow(frame, 8, y)
				elseif scripts[i] then
					scriptRow(reveal(frame, 0.06 + i * 0.05), scripts[i], 8, y, WIDTH - 16, guard)
				end
			end
			if scripts and #scripts == 0 then
				write(frame, "No matches yet. Keep typing.", 13, REGULAR, SOFT, PAD + 5, split + 34, 300, 20)
			end
		end)
	end

	suggest = function(query)
		token = token + 1
		local mine = token
		busy(true)
		if mode ~= "suggest" then
			mode = "suggest"
			drawSuggest(query)
		elseif rawLabel and rawLabel.Parent then
			rawLabel.Text = highlight(query, query)
		end
		later(0.35, function()
			if mine ~= token then return end
			local function search(text)
				return api("search", filtered({ { "q", text }, { "sortBy", "accuracy" }, { "max", 8 } }))
			end
			local data, problem = search(query)
			local scripts = data and listOf(data) or {}
			-- ScriptBlox matches whole words, so a half-typed last word finds nothing
			local whole = string.match(query, "^(.+)%s+%S+$")
			if data and #scripts == 0 and whole and mine == token then
				data, problem = search(whole)
				scripts = data and listOf(data) or {}
			end
			promote(scripts, whole or query)
			if not running or mine ~= token then return end
			busy(false)
			if not data then return notice(problem, function() suggest(query) end) end
			drawSuggest(query, scripts)
		end)
	end

	results = function(query)
		mode, token = "results", token + 1
		local mine = token
		query = clean(query)
		typed = query
		input.Text = query
		pcall(function() input:ReleaseFocus() end)
		busy(true)
		local height = math.min(400, maxCard())
		setBody(math.min(300, height), function(frame)
			box(frame, PAD, 84, WIDTH - PAD * 2, 77, 20, 20)
			skeleton(frame, PAD + 12, 96, 94, 53, 10)
			skeleton(frame, PAD + 120, 104, 220, 10, 5)
			skeleton(frame, PAD + 120, 124, 150, 8, 4)
			boneRow(frame, 8, 192)
			boneRow(frame, 8, 242)
		end)
		task.spawn(function()
			local function request(pageNumber)
				return api("search", filtered({ { "q", query }, { "sortBy", "accuracy" }, { "max", 20 }, { "page", pageNumber } }))
			end
			local data, problem = request(1)
			if not running or mine ~= token then return end
			busy(false)
			if not data then return notice(problem, function() results(query) end) end
			local scripts, nextPage = listOf(data)
			promote(scripts, query)
			if #scripts == 0 then return notice("Nothing on ScriptBlox for \"" .. query .. "\".") end
			count.Text = #scripts .. (nextPage and "+" or "") .. (#scripts == 1 and " result" or " results")
			countLayer:fade(1, 0.3)

			setBody(height, function(frame, guard)
				write(frame, "Best match", 12, REGULAR, MUTED, PAD + 5, 62, 200, 18)
				local best = scripts[1]
				local top = hit(reveal(frame, 0.02), PAD, 84, WIDTH - PAD * 2, 77, 20, 26)
				local topRim = stroke(top, 0.92)
				local thumb = thumbnail(top, 12, 12, 94, 53, 10, best.image)
				write(top, best.title, 14, BOLD, TEXT, 120, 11, WIDTH - PAD * 2 - 134, 19)
				write(top, joined(viewsText(best), ageText(best), best.place), 12, REGULAR, MUTED, 120, 30, WIDTH - PAD * 2 - 134, 16)
				drawTags(top, (tagsOf(best)), 120, 50)
				feel(top, function()
					move(top, "BackgroundColor3", gray(26), 0.2)
					fadeBase(topRim, "Transparency", 0.92)
				end, function()
					move(top, "BackgroundColor3", gray(38), 0.2)
					fadeBase(topRim, "Transparency", 0.82)
				end, 0.98)
				tap(top, function() openDetail(best, thumb) end, guard)
				if #scripts == 1 then return end

				write(frame, "More", 12, REGULAR, MUTED, PAD + 5, 170, 200, 18)
				local view = height - 192 - 8
				local list = create("ScrollingFrame", {
					Parent = frame, BackgroundTransparency = 1, Position = at(0, 192), Size = at(WIDTH, view),
					CanvasSize = at(0, 0), ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
				})
				local function curtain(y, h, shade, flip)
					local cover = box(frame, 0, y, WIDTH, h, flip and CARD_RADIUS or nil, shade)
					create("UIGradient", {
						Parent = cover, Rotation = 90,
						Transparency = flip and NumberSequence.new(1, 0) or NumberSequence.new(0, 1),
					})
					return cover
				end
				local upper = curtain(192, 22, 16)
				setBase(upper, "BackgroundTransparency", 1)
				curtain(height - 60, 60, 22, true)
				local thumbBar = box(frame, WIDTH - 5, 194, 2, 30, 1, 90)

				local shown = 0
				local function append(more)
					for i, script in ipairs(more) do
						local delay = i <= 7 and 0.05 + i * 0.04 or 0
						scriptRow(reveal(list, delay), script, 8, shown * 50, WIDTH - 16, guard)
						shown = shown + 1
					end
					list.CanvasSize = at(0, shown * 50 + 30)
				end
				local rest = {}
				for i = 2, #scripts do table.insert(rest, scripts[i]) end
				append(rest)

				local loading = false
				local function track()
					local offset = list.CanvasPosition.Y
					local total = list.CanvasSize.Y.Offset
					setBase(upper, "BackgroundTransparency", 1 - math.clamp(offset / 20, 0, 1))
					local rail = view - 20
					local size = math.min(rail, math.max(24, rail * view / total))
					thumbBar.Size = at(2, size)
					thumbBar.Position = at(WIDTH - 5, 194 + (rail - size) * math.clamp(offset / math.max(1, total - view), 0, 1))
					if nextPage and not loading and offset > total - view * 2 then
						loading = true
						task.spawn(function()
							local more = request(nextPage)
							if not running or not guard.live or not list.Parent then return end
							if more then
								local found
								found, nextPage = listOf(more)
								append(found)
								for _, script in ipairs(found) do table.insert(scripts, script) end
								count.Text = #scripts .. (nextPage and "+" or "") .. " results"
							else
								nextPage = nil
							end
							loading = false
						end)
					end
				end
				list:GetPropertyChangedSignal("CanvasPosition"):Connect(track)
				track()
			end)
		end)
	end

	input:GetPropertyChangedSignal("Text"):Connect(function()
		local query = clean(input.Text)
		if query == typed then return end
		typed = query
		if query == "" then browse() else suggest(query) end
	end)
	input.Focused:Connect(function()
		fadeBase(barRim, "Transparency", 0.8)
		move(glass, "ImageColor3", TEXT, 0.2)
	end)
	input.FocusLost:Connect(function(enter)
		fadeBase(barRim, "Transparency", 0.92)
		move(glass, "ImageColor3", MUTED, 0.2)
		if enter and typed ~= "" and page.live then results(typed) end
	end)

	page.refresh = function()
		if typed == "" then browse() else results(typed) end
	end
	browse()
	return page
end

PAGES.Scripts = function()
	if not scriptsPage then scriptsPage = buildScripts() end
	return scriptsPage
end

---------------------------------------------------------------- home

local startedAt = os.time()
local placeName

PAGES.Home = function()
	local recent = settings.Recent
	local page = newPage(148 + math.max(#recent * 50, 36) + 8)
	local heading = write(page.root, placeName or "This game", 17, BOLD, TEXT, PAD + 5, 18, WIDTH - PAD * 2 - 10, 22)
	local w = (WIDTH - PAD * 2 - 16) / 3
	local people = tile(page.root, PAD, 52, w, "Players", "")
	local ping = tile(page.root, PAD + w + 8, 52, w, "Ping", "")
	local session = tile(page.root, PAD + (w + 8) * 2, 52, w, "Session", "")
	page.tick = function()
		people.Text = #Players:GetPlayers() .. " / " .. Players.MaxPlayers
		ping.Text = string.format("%d ms", math.floor(LocalPlayer:GetNetworkPing() * 1000 + 0.5))
		local seconds = os.time() - startedAt
		session.Text = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
	end
	page.tick()
	write(page.root, "Recently run", 12, REGULAR, MUTED, PAD + 5, 122, 200, 18)
	if #recent == 0 then
		write(page.root, "Scripts you run show up here.", 13, REGULAR, SOFT, PAD + 5, 146, 300, 20)
	end
	for i, script in ipairs(recent) do
		scriptRow(reveal(page.root, 0.05 + i * 0.05), script, 8, 144 + (i - 1) * 50, WIDTH - 16, page)
	end
	if not placeName then
		task.spawn(function()
			local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
			if ok and type(info) == "table" and info.Name then
				placeName = info.Name
				if heading.Parent then heading.Text = placeName end
			end
		end)
	end
	return page
end

---------------------------------------------------------------- player

PAGES.Player = function()
	local page = newPage(202)
	local portrait = create("ImageLabel", {
		Parent = page.root, BackgroundColor3 = gray(34), Position = at(PAD + 2, PAD), Size = at(56, 56), Image = avatar.Image,
	})
	round(portrait, 28)
	write(page.root, LocalPlayer.DisplayName, 17, BOLD, TEXT, 88, 22, 240, 22)
	write(page.root, "@" .. LocalPlayer.Name, 13, REGULAR, MUTED, 88, 44, 240, 18)
	local w = (WIDTH - PAD * 2 - 16) / 3
	local age = LocalPlayer.AccountAge
	tile(page.root, PAD, 86, w, "Account age", age >= 365 and string.format("%.1f years", age / 365) or age .. (age == 1 and " day" or " days"))
	tile(page.root, PAD + w + 8, 86, w, "User ID", tostring(LocalPlayer.UserId))
	local health = tile(page.root, PAD + (w + 8) * 2, 86, w, "Health", "")
	page.tick = function()
		local character = LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		health.Text = humanoid and string.format("%d / %d", math.floor(humanoid.Health + 0.5), math.floor(humanoid.MaxHealth + 0.5)) or "None"
	end
	page.tick()
	local half = (WIDTH - PAD * 2 - 8) / 2
	local copy
	copy = textButton(page.root, "Copy user ID", PAD, 152, half, false, function()
		local done = type(setclipboard) == "function" and pcall(setclipboard, tostring(LocalPlayer.UserId))
		copy.Text = done and "Copied" or "No clipboard here"
		later(1.4, function() if copy.Parent then copy.Text = "Copy user ID" end end)
	end, page)
	textButton(page.root, "Rejoin server", PAD + half + 8, 152, half, false, function()
		closeCard()
		say("Rejoining", 4, true)
		pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
	end, page)
	return page
end

---------------------------------------------------------------- settings

local unload
local capturing

PAGES.Settings = function()
	local page = newPage(16 + 4 * 42 + 12 + 34 + PAD)
	local function row(i, title, hint)
		local y = 12 + (i - 1) * 42
		write(page.root, title, 14, MEDIUM, TEXT, PAD + 5, y + 3, 300, 19)
		write(page.root, hint, 12, REGULAR, MUTED, PAD + 5, y + 20, 320, 16)
		return y
	end
	local function toggle(i, key, title, hint, changed)
		local y = row(i, title, hint)
		local track = hit(page.root, WIDTH - PAD - 42, y + 8, 38, 22, 11, 44)
		local knob = box(track, 3, 3, 16, 16, 8, 170)
		local function paint(response)
			local on = settings[key]
			move(track, "BackgroundColor3", gray(on and 236 or 44), response)
			move(knob, "Position", at(on and 19 or 3, 3), response * 1.3, 0.75)
			move(knob, "BackgroundColor3", gray(on and 16 or 170), response)
		end
		paint(0.01)
		tap(track, function()
			settings[key] = not settings[key]
			saveSettings()
			paint(0.24)
			if changed then changed() end
		end, page)
	end
	local function refilter()
		if scriptsPage then scriptsPage.refresh() end
	end
	toggle(1, "HidePatched", "Hide patched scripts", "Leave out scripts marked as broken.", refilter)
	toggle(2, "KeylessOnly", "Keyless only", "Leave out scripts behind a key system.", refilter)
	toggle(3, "Blur", "Blur the game", "Soften the background while a tab is open.", function() setBlur(true) end)

	local y = row(4, "Shortcut", "Hides or shows the dock. Tapping the clock works too.")
	local key = hit(page.root, WIDTH - PAD - 96, y + 5, 92, 27, 13.5, 36)
	stroke(key, 0.9)
	local keyText = write(key, settings.ToggleKey, 12, MEDIUM, TEXT, 0, 0, 92, 26, { TextXAlignment = Enum.TextXAlignment.Center })
	feel(key, function() move(key, "BackgroundColor3", gray(36), 0.2) end, function() move(key, "BackgroundColor3", gray(54), 0.2) end)
	tap(key, function()
		keyText.Text = "Press a key"
		capturing = function(name)
			settings.ToggleKey = name
			saveSettings()
			if keyText.Parent then keyText.Text = name end
		end
	end, page)

	local half = (WIDTH - PAD * 2 - 8) / 2
	local top = 16 + 4 * 42 + 8
	local clear
	clear = textButton(page.root, "Clear saved images", PAD, top, half, false, function()
		local ok = hasFiles and type(delfolder) == "function" and pcall(function()
			delfolder(FOLDER .. "/cache")
			makefolder(FOLDER .. "/cache")
		end)
		thumbnails = ok and {} or thumbnails
		clear.Text = ok and "Cleared" or "Not supported here"
		later(1.4, function() if clear.Parent then clear.Text = "Clear saved images" end end)
	end, page)
	textButton(page.root, "Unload hub", PAD + half + 8, top, half, false, function() unload() end, page)
	return page
end

---------------------------------------------------------------- hide, unload, start

local collapsed = false
local function setCollapsed(on)
	if collapsed == on or not items.Visible then return end
	collapsed = on
	closeCard()
	for _, tab in ipairs(tabs) do tab.layer:fade(on and 0 or 1, on and 0.16 or 0.4) end
	avatarLayer:fade(on and 0 or 1, on and 0.16 or 0.4)
	local w = on and 78 or WIDTH
	moveDock((WIDTH - w) / 2, 0, w, 0.42, 0.88)
end

local closing = false
unload = function()
	if closing then return end
	closing = true
	env.IsnowHub = nil
	closeCard()
	local function finish()
		if not running then return end
		running = false
		for _, connection in ipairs(connections) do connection:Disconnect() end
		if blur then blur:Destroy() end
		gui:Destroy()
	end
	later(0.12, function()
		moveDock(dockRect[1], 90, dockRect[3], 0.4)
		dockLayer:fade(0, 0.35)
	end)
	later(0.6, finish)
end

env.IsnowHub = {
	Unload = function() unload() end,
	Toggle = function() setCollapsed(not collapsed) end,
}

tap(clock, function() setCollapsed(not collapsed) end)

connect(UserInputService.InputBegan, function(input, processed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if capturing then
		local callback = capturing
		capturing = nil
		callback(input.KeyCode.Name)
	elseif not processed and input.KeyCode.Name == settings.ToggleKey then
		setCollapsed(not collapsed)
	end
end)

connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), reflow)
connect(UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible"), reflow)
reflow()

task.spawn(function()
	while running do
		clock.Text = os.date("%H:%M")
		if currentPage and currentPage.live and currentPage.tick then currentPage.tick() end
		task.wait(1)
	end
end)

-- The greeting stays up while the icons download, then opens into the tabs.
task.spawn(function()
	local pending = #ICON_NAMES
	for _, name in ipairs(ICON_NAMES) do
		task.spawn(function()
			loadIcon(name)
			pending = pending - 1
		end)
	end

	message.Text = "Hey, " .. LocalPlayer.DisplayName .. "."
	dockLayer:fade(1, 0.4)
	moveDock(0, 0, WIDTH, 0.5, 0.8)
	task.wait(0.28)
	messageLayer:fade(1, 0.3)
	task.wait(0.5)
	if pending > 0 then dockSpinner:fade(1, 0.3) end
	local waited = 0.5
	while running and (waited < 1.5 or (pending > 0 and waited < 8)) do
		waited = waited + task.wait(0.1)
	end
	if not running then return end
	if not hasAssets then
		message.Text = "This executor can't load icons or images."
		task.wait(2.4)
	end

	messageLayer:fade(0, 0.24)
	dockSpinner:fade(0, 0.24)
	task.wait(0.24)
	items.Visible = true
	clockLayer:fade(1, 0.3)
	for i, tab in ipairs(tabs) do
		task.wait(0.09)
		tab.button.Position = at(tab.center, DOCK_HEIGHT / 2 + 9)
		move(tab.button, "Position", at(tab.center, DOCK_HEIGHT / 2), 0.4, 0.68)
		tab.layer:fade(1, 0.3)
		paintTab(i)
	end
	task.wait(0.12)
	avatarLayer:fade(1, 0.4)
end)

return env.IsnowHub
