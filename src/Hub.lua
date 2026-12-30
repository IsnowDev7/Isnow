--!nocheck
-- Isnow Hub: a dock that finds and runs scripts from ScriptBlox.
-- Icons: Solar by 480 Design (CC BY 4.0)
-- Optional: loadstring(source)({ SpotifyClientId = "...", Music = "owner/repo/branch/folder", AssetBase = "https://.../assets/icons/" })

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
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local env = type(getgenv) == "function" and getgenv() or _G
if env.IsnowHub then pcall(env.IsnowHub.Unload) end

local SITE = "https://scriptblox.com"
local REPO = "https://raw.githubusercontent.com/IsnowDev7/Isnow/"
local ASSET_BASES = options.AssetBase and { options.AssetBase }
	or { REPO .. "main/assets/icons/", REPO .. "ui-library/assets/icons/" }
-- ScriptBlox serves many thumbnails as .webp; this proxy hands them back as PNG.
local IMAGE_PROXY = "https://wsrv.nl/?w=480&h=270&fit=cover&output=png&url="
local FOLDER = "IsnowHub"

local WIDTH, DOCK_HEIGHT, GAP, MARGIN, PAD = 456, 58, 8, 12, 16
local CARD_RADIUS = 28

local REGULAR = Enum.Font.BuilderSansMedium
local MEDIUM = Enum.Font.BuilderSansBold
local BOLD = Enum.Font.BuilderSansBold

local function gray(value) return Color3.fromRGB(value, value, value) end
local TEXT, SOFT, MUTED = gray(250), gray(178), gray(136)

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

local settings = { HidePatched = true, KeylessOnly = false, Blur = false, ToggleKey = "RightShift", MusicSource = "spotify", Volume = 1,
	Config = "", Configs = {}, AutoLoad = false, AntiAfk = false, FpsBooster = false, AutoReconnect = false, Rejoins = {},
	AutoExecute = false, AutoExecuteUrl = "", Recent = {}, Saved = {} }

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

---------------------------------------------------------------- configs

-- A config holds the switches below and every value in your own tabs.
local Config = { fields = {}, keys = { "HidePatched", "KeylessOnly", "Blur", "Volume", "AntiAfk", "FpsBooster", "AutoReconnect" } }

function Config.path(name) return FOLDER .. "/configs/" .. name .. ".json" end

function Config.read(name)
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(Config.path(name))) end)
	if not ok or type(data) ~= "table" or type(data.settings) ~= "table" or type(data.tabs) ~= "table" then return nil end
	for _, key in ipairs(Config.keys) do
		if type(data.settings[key]) == type(settings[key]) then settings[key] = data.settings[key] end
	end
	return data
end

function Config.write(name)
	local data = { settings = {}, tabs = {} }
	for _, key in ipairs(Config.keys) do data.settings[key] = settings[key] end
	for key, element in pairs(Config.fields) do data.tabs[key] = element.Value end
	local ok = hasFiles and pcall(function()
		if not isfolder(FOLDER .. "/configs") then makefolder(FOLDER .. "/configs") end
		writefile(Config.path(name), HttpService:JSONEncode(data))
	end)
	if not ok then return false end
	if not table.find(settings.Configs, name) then table.insert(settings.Configs, name) end
	settings.Config = name
	saveSettings()
	return true
end

function Config.delete(name)
	local index = table.find(settings.Configs, name)
	if index then table.remove(settings.Configs, index) end
	if settings.Config == name then settings.Config = "" end
	pcall(function() delfile(Config.path(name)) end)
	saveSettings()
end

-- tabs are added after the hub has loaded, so their values wait here for them
if settings.AutoLoad and settings.Config ~= "" then Config.pending = Config.read(settings.Config) end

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

local RIM = 0.5 -- strength of every outline
local function faint(transparency) return 1 - (1 - transparency) * RIM end

local function fadeBase(object, property, value, response)
	if property == "Transparency" then value = faint(value) end
	drive(object, property, { value }, function(p) setBase(object, property, math.clamp(p[1], 0, 1)) end,
		{ from = { layerOf[object].items[object][property] or 1 }, response = response or 0.2, epsilon = 0.004 })
end

local function create(class, props)
	local object = Instance.new(class)
	local parent, layer = props.Parent, props.Layer
	if FADES[class] and class ~= "UIStroke" then object.BorderSizePixel = 0 end
	-- touch screens draw Roblox's own scroll bar even at thickness 0
	if class == "ScrollingFrame" then object.ScrollBarImageTransparency = 1 end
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
		Parent = parent, Color = gray(255), Transparency = faint(transparency), Thickness = 1,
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
		Parent = parent, BackgroundTransparency = 1, Text = text, TextSize = size,
		TextColor3 = color, Position = at(x, y), Size = at(w, h),
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	props[typeof(font) == "Font" and "FontFace" or "Font"] = font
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
	"house-bold", "user-rounded-bold", "code-square-bold", "settings-bold",
	"magnifier-linear", "arrow-right-linear", "heart-linear", "heart-bold",
	"music-notes-bold", "bolt-bold", "play-bold", "pause-bold", "rewind-back-bold", "rewind-forward-bold",
	"shuffle-linear", "repeat-linear", "playlist-bold", "volume-loud-bold", "volume-small-bold", "volume-off", "power-heavy", "danger-triangle-bold", "trash-bin-trash-bold",
	"alt-arrow-right-linear", "alt-arrow-left-linear",
}

local function loadIcon(name)
	icons[name] = assetFrom(FOLDER .. "/" .. name, function()
		for _, address in ipairs(ASSET_BASES) do
			local data = httpGet(address .. name .. ".png")
			if data and imageKind(data) then return data end
		end
		-- any other Solar icon, by its name on icones.js.org
		return httpGet("https://wsrv.nl/?w=96&h=96&output=png&url=" .. HttpService:UrlEncode(
			"https://api.iconify.design/solar/" .. name .. ".svg?color=white&width=96&height=96"))
	end) or ""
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
		local waiting = iconUsers[name]
		iconUsers[name] = waiting or {}
		table.insert(iconUsers[name], image)
		if not waiting and not table.find(ICON_NAMES, name) then task.spawn(loadIcon, name) end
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
local function shell(layer, radius, zIndex, top, middle, bottom, rimTop)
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
	create("UIGradient", {
		Parent = body, Rotation = 90, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, gray(top)), ColorSequenceKeypoint.new(0.62, gray(middle)),
			ColorSequenceKeypoint.new(1, gray(bottom)),
		}),
	})
	local rim = stroke(body, 0.78)
	ramp(rim, rimTop, 255)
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
local cardShell = shell(cardLayer, CARD_RADIUS, 1, 8, 9, 24, 90)
local dockShell = shell(dockLayer, DOCK_HEIGHT / 2, 3, 27, 12, 6, 255)
local dockBody, cardBody = dockShell.body, cardShell.body
cardBody.Visible = false

local stage = create("Frame", { Parent = cardBody, BackgroundTransparency = 1, Size = at(WIDTH, 1200) })

local hidden, booted = false, false
local island = { bottom = 0 } -- filled in further down

local lift = 0
local function maxCard()
	local viewport = workspace.CurrentCamera.ViewportSize
	local top = lift > 0 and 0 or island.bottom
	return math.floor((viewport.Y - MARGIN - lift - top) / rootScale.Scale - DOCK_HEIGHT - GAP - 14)
end

local function reflow()
	local viewport = workspace.CurrentCamera.ViewportSize
	rootScale.Scale = math.min((viewport.X - 24) / WIDTH, math.clamp(viewport.Y / 540, 1, 2))
	lift = 0
	if UserInputService.OnScreenKeyboardVisible then
		lift = math.max(0, viewport.Y - UserInputService.OnScreenKeyboardPosition.Y)
	end
	move(root, "Position", UDim2.new(0.5, 0, 1, -MARGIN - lift), 0.3)
	if island.reflow then island.reflow() end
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

local dragging
connect(UserInputService.InputChanged, function(input)
	if dragging and (input == dragging.input or input.UserInputType == Enum.UserInputType.MouseMovement) then
		dragging.move(input.Position)
	end
end)
connect(UserInputService.InputEnded, function(input)
	if dragging and (input == dragging.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
		if dragging.done then dragging.done() end
		dragging = nil
	end
end)

local frameTime = 1 / 60
local clockTime = 0
connect(RunService.RenderStepped, function(dt)
	frameTime = frameTime + (dt - frameTime) * 0.05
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
local message = write(dockBody, "", 16, MEDIUM, TEXT, 22, 0, WIDTH - 70, DOCK_HEIGHT, { Layer = messageLayer })
local dockSpinner = spinner(dockBody, 15, WIDTH - 38, (DOCK_HEIGHT - 15) / 2)

local clockLayer = newLayer(itemsLayer, 0)
local clock = create("TextButton", {
	Parent = items, Layer = clockLayer, BackgroundTransparency = 1, AutoButtonColor = false,
	Font = MEDIUM, TextSize = 18, TextColor3 = TEXT, Text = os.date("%H:%M"),
	Position = at(8, 0), Size = at(64, DOCK_HEIGHT),
})

local avatarLayer = newLayer(itemsLayer, 0)
local avatar = create("ImageLabel", {
	Parent = items, Layer = avatarLayer, BackgroundColor3 = gray(34), Position = at(WIDTH - 48, 12), Size = at(34, 34),
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150",
})
round(avatar, 17)

local function setDock(p)
	dockShell.place(p[1], p[2], math.max(1, p[3]), math.max(1, p[4]))
	items.Position = at(-p[1], (p[4] - DOCK_HEIGHT) / 2) -- the tabs stay put while the shell changes around them
end
local dockRect = { 0, 90, WIDTH, DOCK_HEIGHT }
setDock(dockRect)
local function moveDock(x, y, w, h, response, damping, done)
	drive(dockShell, "rect", { x, y, w, h }, function(p)
		dockRect = { p[1], p[2], p[3], p[4] }
		setDock(p)
	end, { from = dockRect, response = response, damping = damping, epsilon = 0.05, done = done })
end

local tabs = {
	{ icon = "house-bold", name = "Home", blurb = "Frame rate, ping and what you ran last." },
	{ icon = "user-rounded-bold", name = "Profile", blurb = "Configs, auto execute and helpers." },
	{ icon = "code-square-bold", name = "Scripts", blurb = "Search ScriptBlox and run what you find." },
	{ icon = "settings-bold", name = "Settings", blurb = "Search filters, shortcut and storage." },
}
local activeTab

local function layoutTabs(response)
	local x = 80
	for i, tab in ipairs(tabs) do
		local w = i == activeTab and 62 or 38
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
	move(tab.button, "BackgroundColor3", gray(on and 84 or hovered and 52 or 33), 0.22)
	move(tab.image, "ImageColor3", gray((on or hovered) and 255 or 172), 0.22)
	fadeBase(tab.rim, "Transparency", on and 0.35 or 0.88, 0.22)
end

local function buildTab(i)
	local tab = tabs[i]
	tab.layer = newLayer(itemsLayer, 0)
	tab.button = create("TextButton", {
		Parent = items, Layer = tab.layer, AutoButtonColor = false, Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = gray(36),
	})
	round(tab.button, 16)
	ramp(tab.button, 255, 112)
	tab.rim = stroke(tab.button, 0.88)
	ramp(tab.rim, 255, 60)
	tab.image = icon(tab.button, tab.icon, 20, gray(172), 0, 0, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	feel(tab.button, function() paintTab(i) end, function() paintTab(i, true) end, 0.92)
end
for i in ipairs(tabs) do buildTab(i) end
layoutTabs()

local messageToken = 0
local function say(text, seconds, busy)
	if hidden then return island.notice(text, seconds) end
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
	card.pinned = card.opening == true
	moveCard(0, -GAP - height, WIDTH, height, 0.42, function() card.opening = false end)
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

local function closeCard(x, y, w, h)
	if not card.open then return end
	card.open = false
	local tab = tabs[activeTab]
	activeTab = nil
	card.pinned = true
	layoutTabs(0.38)
	for i in ipairs(tabs) do paintTab(i) end
	setBlur(false)
	cardLayer:fade(0, x and 0.42 or 0.3)
	moveCard(x or tab.center - 80, y or -26, w or 160, h or 70, x and 0.44 or 0.36, function()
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

local function pageOf(tab)
	return (tab.build or PAGES[tab.name])()
end

local function introPage(i)
	local tab = tabs[i]
	local page = newPage(172)
	icon(page.root, tab.icon, 20, TEXT, 26, 58)
	write(page.root, tab.name, 18, BOLD, TEXT, 54, 56, 300, 24)
	write(page.root, tab.blurb, 14, REGULAR, SOFT, 26, 84, 320, 20)
	local go = hit(page.root, WIDTH - PAD - 64, 172 - PAD - 32, 64, 32, 16, 36)
	ramp(go, 255, 190)
	stroke(go, 0.88)
	local text = write(go, "Go", 14, MEDIUM, gray(214), 14, 0, 22, 31)
	local arrow = icon(go, "arrow-right-linear", 14, gray(214), 36, 9.5)
	feel(go, function()
		move(go, "BackgroundColor3", gray(36), 0.2)
		move(text, "TextColor3", gray(214), 0.2)
		move(arrow, "Position", at(36, 9.5), 0.3)
	end, function()
		move(go, "BackgroundColor3", gray(58), 0.2)
		move(text, "TextColor3", TEXT, 0.2)
		move(arrow, "Position", at(39, 9.5), 0.3, 0.6)
	end)
	tap(go, function()
		tab.entered = true
		showPage(pageOf(tab), 0, 26)
	end, page)
	return page
end

local function selectTab(i)
	if activeTab == i then return closeCard() end
	local previous = activeTab
	activeTab = i
	layoutTabs(0.4)
	for n in ipairs(tabs) do paintTab(n) end
	local page = tabs[i].entered and pageOf(tabs[i]) or introPage(i)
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
	card.open, card.opening, card.pinned, card.height = true, true, true, page.height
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
	moveCard(0, -GAP - page.height, WIDTH, page.height, 0.44, function() card.opening = false end)
	setBlur(true)
end

for i, tab in ipairs(tabs) do
	tap(tab.button, function() selectTab(i) end)
end

local portraitHit = create("TextButton", {
	Parent = items, BackgroundTransparency = 1, AutoButtonColor = false, Text = "",
	Position = avatar.Position, Size = avatar.Size,
})
tap(portraitHit, function()
	tabs[2].entered = true
	selectTab(2)
end)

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
	local titleWidth = math.min(room, measure(script.title, 14, MEDIUM))
	write(target, script.title, 14, MEDIUM, TEXT, 76, 6, titleWidth, 19)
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
	ramp(target, 255, 170)
	stroke(target, primary and 0.76 or 0.9)
	local label = write(target, text, 14, MEDIUM, primary and TEXT or gray(200), 0, 0, w, 33, {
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

---------------------------------------------------------------- saved

local pinsLayer = newLayer(itemsLayer, 0)
local pins = create("Frame", { Parent = items, Layer = pinsLayer, BackgroundTransparency = 1, Size = at(WIDTH, DOCK_HEIGHT) })
local pinned = {}

local function savedIndex(script)
	for i, saved in ipairs(settings.Saved) do
		if saved.slug == script.slug then return i end
	end
end

-- the newest saved scripts (three, fewer with extra tabs) sit in the dock, one tap from their page
local function drawPins()
	local wanted = {}
	local room = math.clamp(math.floor((WIDTH - 164 - 43 * #tabs) / 40), 0, 3)
	for i = 1, math.min(room, #settings.Saved) do wanted[settings.Saved[i].slug] = i end
	for slug, pin in pairs(pinned) do
		if not wanted[slug] then
			pinned[slug] = nil
			pin.layer:fade(0, 0.2, function()
				pin.layer:drop()
				pin.button:Destroy()
			end)
		end
	end
	for slug, i in pairs(wanted) do
		local x = WIDTH - 60 - i * 40 + 17
		if pinned[slug] then
			move(pinned[slug].button, "Position", at(x, DOCK_HEIGHT / 2), 0.4, 0.8)
		else
			local script = settings.Saved[i]
			local layer = newLayer(pinsLayer, 0)
			local target = create("TextButton", {
				Parent = pins, Layer = layer, AutoButtonColor = false, Text = "", BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = at(x, DOCK_HEIGHT / 2 + 14), Size = at(34, 34),
			})
			local thumb = thumbnail(target, 0, 0, 34, 34, 11, script.image)
			local rim = stroke(thumb, 0.84)
			feel(target, function() fadeBase(rim, "Transparency", 0.84) end, function() fadeBase(rim, "Transparency", 0.4) end, 0.9)
			tap(target, function()
				tabs[3].entered = true
				if activeTab ~= 3 then selectTab(3) end
				if currentPage and currentPage.slug == script.slug then return end
				openDetail(script, thumb)
			end)
			pinned[slug] = { button = target, layer = layer }
			layer:fade(1, 0.3)
			move(target, "Position", at(x, DOCK_HEIGHT / 2), 0.45, 0.65)
		end
	end
end

local function toggleSaved(script)
	local index = savedIndex(script)
	if index then
		table.remove(settings.Saved, index)
	else
		table.insert(settings.Saved, 1, script)
	end
	saveSettings()
	drawPins()
	return not index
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
	-- Home is rebuilt on the way back; the scripts page is kept as it was
	local back = currentPage.slug and currentPage.back or currentPage
	local page = newPage(220)
	page.back = back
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

	local saved = savedIndex(script) ~= nil
	local save, hollow, full
	save = textButton(rootFrame, saved and "Saved" or "Save", PAD, 170, 88, false, function()
		saved = toggleSaved(script)
		save.Text = saved and "Saved" or "Save"
		fadeBase(full, "ImageTransparency", saved and 0 or 1, 0.2)
		fadeBase(hollow, "ImageTransparency", saved and 1 or 0, 0.2)
		full.Size, full.Position = at(9, 9), at(19, 12.5)
		move(full, "Size", at(17, 17), 0.4, 0.45)
		move(full, "Position", at(15, 8.5), 0.4, 0.45)
	end, page)
	save.Position, save.TextXAlignment = at(38, 0), Enum.TextXAlignment.Left
	hollow = icon(save.Parent, "heart-linear", 17, TEXT, 15, 8.5, { ImageTransparency = saved and 1 or 0 })
	full = icon(save.Parent, "heart-bold", 17, TEXT, 15, 8.5, { ImageTransparency = saved and 0 or 1 })

	local cancel = create("TextButton", {
		Parent = rootFrame, BackgroundTransparency = 1, AutoButtonColor = false, Font = MEDIUM, TextSize = 14,
		TextColor3 = SOFT, Text = "Cancel", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at(WIDTH - PAD - 132 - 42, 186.5), Size = at(72, 34),
	})
	feel(cancel, function() move(cancel, "TextColor3", SOFT, 0.2) end, function() move(cancel, "TextColor3", TEXT, 0.2) end)
	tap(cancel, function()
		leave()
		showPage(back.keep and back or PAGES.Home(), 0, 0)
	end, page)
	local run = textButton(rootFrame, "Run script", WIDTH - PAD - 124, 170, 124, true, function()
		runScript(script)
	end, page)
	run.Position, run.TextXAlignment = at(18, 0), Enum.TextXAlignment.Left
	icon(run.Parent, "arrow-right-linear", 14, TEXT, 18 + measure("Run script", 14, MEDIUM) + 6, 10)

	page.slug = script.slug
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

	-- "This game" falls back to "Popular" when ScriptBlox has nothing for it
	local FEEDS = { "This game", "Popular", "Saved" }
	local feed

	local function fetchFeed(name)
		if name == "Saved" then return settings.Saved end
		local first = name == "Popular" and { "universal", 1 } or { "placeId", game.PlaceId }
		local data, problem = api("fetch", filtered({ first, { "sortBy", "views" }, { "max", 12 } }))
		return data and listOf(data) or {}, problem
	end

	browse = function(wanted)
		mode, token = "browse", token + 1
		local mine = token
		wanted = type(wanted) == "string" and wanted or feed
		busy(false)
		countLayer:fade(0, 0.15)
		local holder, bones, chips = nil, nil, {}
		local function paint(name)
			for _, chip in ipairs(chips) do
				local on = chip.name == name
				move(chip.button, "BackgroundColor3", gray(on and 236 or 26), 0.22)
				move(chip.label, "TextColor3", gray(on and 14 or 176), 0.22)
			end
		end
		setBody(250, function(frame, guard)
			local x = PAD
			for _, name in ipairs(FEEDS) do
				local w = measure(name, 13, MEDIUM) + 24
				local chip = hit(frame, x, 64, w, 27, 13.5, 26)
				local label = write(chip, name, 13, MEDIUM, gray(176), 0, 0, w, 26, {
					TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.None,
				})
				feel(chip, function() end, function() end, 0.94)
				tap(chip, function()
					if feed ~= name then browse(name) end
				end, guard)
				table.insert(chips, { name = name, button = chip, label = label })
				x = x + w + 6
			end
			bones = newLayer(layerOf[frame], 1)
			holder = create("Frame", { Parent = frame, Layer = bones, BackgroundTransparency = 1, Size = at(WIDTH, 250) })
			for i = 0, 3 do
				local left = PAD + i * 140
				box(holder, left, 106, 132, 126, 18, 20)
				skeleton(holder, left + 7, 113, 118, 66, 12)
				skeleton(holder, left + 11, 190, 92, 8, 4)
				skeleton(holder, left + 11, 208, 58, 7, 3.5)
			end
		end)
		if wanted then paint(wanted) end
		local frame, guard = body.root, body
		task.spawn(function()
			local name = wanted or (game.PlaceId > 0 and "This game" or "Popular")
			local scripts, problem = fetchFeed(name)
			if #scripts == 0 and not wanted and name == "This game" then
				name = "Popular"
				scripts, problem = fetchFeed(name)
			end
			if not running or mine ~= token then return end
			feed = name
			paint(name)
			bones:fade(0, 0.25, function()
				bones:drop()
				holder:Destroy()
			end)
			if #scripts == 0 then
				local group = reveal(frame, 0.05)
				write(group, problem or name == "Saved" and "Tap the heart on a script to keep it here."
					or "Nothing here with your current filters.", 14, REGULAR, SOFT, PAD, 150, WIDTH - PAD * 2, 20, {
					TextXAlignment = Enum.TextXAlignment.Center,
				})
				if problem then
					textButton(group, "Try again", WIDTH / 2 - 56, 180, 112, false, function() browse(name) end, guard)
				end
				return
			end
			local strip = create("ScrollingFrame", {
				Parent = frame, BackgroundTransparency = 1, Position = at(0, 102), Size = at(WIDTH, 134),
				CanvasSize = at(PAD * 2 + #scripts * 140 - 8, 0), ScrollBarThickness = 0,
				ScrollingDirection = Enum.ScrollingDirection.X,
			})
			for i, script in ipairs(scripts) do
				gridCard(reveal(strip, math.min(i - 1, 4) * 0.055, 16), script, PAD + (i - 1) * 140, guard)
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
				write(top, best.title, 15, BOLD, TEXT, 120, 11, WIDTH - PAD * 2 - 134, 19)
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
				local upper = curtain(192, 22, 9)
				setBase(upper, "BackgroundTransparency", 1)
				curtain(height - 60, 60, 23, true)
				-- only there while the list moves, inside the card's rounded edge
				local thumbBar = box(frame, WIDTH - 13, 198, 3, 30, 1.5, 120)
				setBase(thumbBar, "BackgroundTransparency", 1)
				local lastMove = 0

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
					local rail = view - 56 -- ends above the fade at the bottom
					local size = math.min(rail, math.max(24, rail * view / total))
					thumbBar.Size = at(3, size)
					thumbBar.Position = at(WIDTH - 13, 198 + (rail - size) * math.clamp(offset / math.max(1, total - view), 0, 1))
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
				list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
					track()
					lastMove = lastMove + 1
					local own = lastMove
					fadeBase(thumbBar, "BackgroundTransparency", 0.35, 0.15)
					later(0.7, function()
						if own == lastMove and thumbBar.Parent then fadeBase(thumbBar, "BackgroundTransparency", 1, 0.4) end
					end)
				end)
				track()
			end)
		end)
	end

	input:GetPropertyChangedSignal("Text"):Connect(function()
		local query = clean(input.Text)
		if query == typed then return end
		typed = query
		if query == "" then browse(feed) else suggest(query) end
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
		if typed == "" then browse(feed) else results(typed) end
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
local WARN = Color3.fromRGB(255, 186, 92)

PAGES.Home = function()
	local recent = settings.Recent
	local page = newPage(150 + math.max(#recent * 50, 36) + 8)
	local known = (game.GameId or 0) ~= 0 -- 0 in an unpublished place, which has no icon
	if known then
		local picture = create("ImageLabel", {
			Parent = page.root, BackgroundColor3 = gray(34), Position = at(PAD + 2, 13), Size = at(32, 32),
			Image = "rbxthumb://type=GameIcon&id=" .. string.format("%.0f", game.GameId) .. "&w=150&h=150",
		})
		round(picture, 10)
	end
	local heading = write(page.root, placeName or "This game", 18, BOLD, TEXT, PAD + (known and 44 or 5), 17, known and 250 or 285, 24)
	local session = write(page.root, "", 13, REGULAR, MUTED, WIDTH - PAD - 125, 18, 120, 22, {
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local w = (WIDTH - PAD * 2 - 16) / 3
	local rate = tile(page.root, PAD, 54, w, "Frame rate", "")
	local ping = tile(page.root, PAD + w + 8, 54, w, "Ping", "")
	local people = tile(page.root, PAD + (w + 8) * 2, 54, w, "Players", "")
	page.tick = function()
		local fps, delay = math.floor(1 / frameTime + 0.5), math.floor(LocalPlayer:GetNetworkPing() * 1000 + 0.5)
		rate.Text, ping.Text = string.format("%d fps", fps), string.format("%d ms", delay)
		move(rate, "TextColor3", fps < 30 and WARN or TEXT, 0.3)
		move(ping, "TextColor3", delay > 200 and WARN or TEXT, 0.3)
		people.Text = #Players:GetPlayers() .. " / " .. Players.MaxPlayers
		local seconds = os.time() - startedAt
		session.Text = string.format("%d:%02d here", math.floor(seconds / 60), seconds % 60)
	end
	page.tick()
	write(page.root, "Recently run", 12, REGULAR, MUTED, PAD + 5, 124, 200, 18)
	if #recent == 0 then
		write(page.root, "Scripts you run show up here.", 14, REGULAR, SOFT, PAD + 5, 148, 300, 20)
	end
	for i, script in ipairs(recent) do
		scriptRow(reveal(page.root, 0.05 + i * 0.05), script, 8, 146 + (i - 1) * 50, WIDTH - 16, page)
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

---------------------------------------------------------------- helpers

-- Anti AFK, FPS booster, auto reconnect and auto execute.
local function buildHelpers()
	local Helpers = {}

	-- Roblox kicks after 20 idle minutes; a click in reply to its idle signal resets that
	pcall(function()
		local mouse = game:GetService("VirtualUser")
		connect(LocalPlayer.Idled, function()
			if not settings.AntiAfk then return end
			mouse:CaptureController()
			mouse:ClickButton2(Vector2.new())
		end)
	end)

	-- FPS booster: every value it changes is remembered and put back
	local changed, boosting, run = {}, false, 0
	local arrivals
	local EMITTERS = { "ParticleEmitter", "Trail", "Smoke", "Fire", "Sparkles" }

	local function change(object, values)
		local old = changed[object] or {}
		changed[object] = old
		for property, value in pairs(values) do
			pcall(function()
				local current = object[property]
				object[property] = value
				if old[property] == nil then old[property] = current end
			end)
		end
	end

	local function lighten(object)
		if changed[object] then return end
		if object:IsA("Terrain") then
			change(object, { WaterWaveSize = 0, WaterWaveSpeed = 0, WaterReflectance = 0 })
		elseif object:IsA("BasePart") then
			change(object, { Material = Enum.Material.SmoothPlastic, Reflectance = 0, CastShadow = false })
		elseif object:IsA("Decal") then
			local model = object:FindFirstAncestorOfClass("Model")
			if not (model and model:FindFirstChildOfClass("Humanoid")) then change(object, { Transparency = 1 }) end
		elseif object:IsA("PostEffect") then
			if object.Name ~= "IsnowHubBlur" then change(object, { Enabled = false }) end
		else
			for _, class in ipairs(EMITTERS) do
				if object:IsA(class) then return change(object, { Enabled = false }) end
			end
		end
	end

	local function boost(on)
		if boosting == on then return end
		boosting, run = on, run + 1
		local own = run
		if arrivals then arrivals:Disconnect() end
		arrivals = nil
		task.spawn(function()
			if on then
				change(Lighting, { GlobalShadows = false })
				for _, object in ipairs(Lighting:GetDescendants()) do lighten(object) end
				arrivals = workspace.DescendantAdded:Connect(function(object)
					task.defer(function() if boosting and own == run then lighten(object) end end)
				end)
				for i, object in ipairs(workspace:GetDescendants()) do
					lighten(object)
					if i % 500 == 0 then
						task.wait()
						if own ~= run then return end
					end
				end
			else
				for object, values in pairs(changed) do
					for property, value in pairs(values) do pcall(function() object[property] = value end) end
				end
				changed = {}
			end
		end)
	end

	-- Auto reconnect: the same server first, then any server of this game
	local reconnecting = false
	local function reconnect()
		if reconnecting or not settings.AutoReconnect then return end
		local recent = {}
		for _, stamp in ipairs(settings.Rejoins) do
			if os.time() - stamp < 180 then table.insert(recent, stamp) end
		end
		-- being thrown out again and again means the game doesn't want us in
		if #recent >= 4 then return end
		reconnecting = true
		table.insert(recent, os.time())
		settings.Rejoins = recent
		saveSettings()
		task.spawn(function()
			task.wait(2)
			for attempt = 1, 6 do
				if not running or not settings.AutoReconnect then break end
				pcall(function()
					if attempt <= 2 and #Players:GetPlayers() > 1 then
						TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
					else
						TeleportService:Teleport(game.PlaceId, LocalPlayer)
					end
				end)
				task.wait(10)
			end
			reconnecting = false
		end)
	end

	task.spawn(function()
		local ok = pcall(function()
			local overlay = game:GetService("CoreGui"):WaitForChild("RobloxPromptGui", 10):WaitForChild("promptOverlay", 10)
			local function look(prompt)
				if prompt.Name ~= "ErrorPrompt" then return end
				task.wait(0.2)
				local title = ""
				pcall(function() title = prompt.TitleFrame.ErrorTitle.Text end)
				-- a failed teleport shows the same window, but the game goes on behind it
				if running and not string.find(title, "Teleport", 1, true) then reconnect() end
			end
			if not running then return end
			connect(overlay.ChildAdded, look)
			for _, prompt in ipairs(overlay:GetChildren()) do task.spawn(look, prompt) end
		end)
		if not ok and running then pcall(function() connect(GuiService.ErrorMessageChanged, reconnect) end) end
	end)

	-- Auto execute: queued as the teleport begins, so rejoins, server hops and
	-- the game's own teleports all count. The queued code checks the switch again.
	local queue = type(queue_on_teleport) == "function" and queue_on_teleport
		or type(queueonteleport) == "function" and queueonteleport
		or type(syn) == "table" and syn.queue_on_teleport
		or type(fluxus) == "table" and fluxus.queue_on_teleport or nil
	Helpers.canQueue = type(queue) == "function"
	local queued = false
	pcall(function()
		connect(LocalPlayer.OnTeleport, function(state)
			if queued or not Helpers.canQueue or not settings.AutoExecute or settings.AutoExecuteUrl == "" or state.Name == "Failed" then return end
			queued = pcall(queue, string.format([[
local url = %q
if not game:IsLoaded() then game.Loaded:Wait() end
task.wait(1)
pcall(function()
	local saved = game:GetService("HttpService"):JSONDecode(readfile(%q))
	url = saved.AutoExecute and saved.AutoExecuteUrl or ""
end)
if url ~= "" then loadstring(game:HttpGet(url))() end
]], settings.AutoExecuteUrl, FOLDER .. "/settings.json"))
		end)
	end)

	-- takes a link, or a whole loadstring line with one in it
	function Helpers.link(text) return string.match(text, "https?://[^%s\"'%)%]]+") end

	function Helpers.apply() boost(settings.FpsBooster) end
	function Helpers.stop() boost(false) end
	return Helpers
end
local Helpers = buildHelpers()
Helpers.apply()

local function slider(parent, y, title, low, high, step, get, set, guard, scroller)
	local w = WIDTH - PAD * 2
	local track = create("TextButton", {
		Parent = parent, AutoButtonColor = false, Text = "", BackgroundColor3 = gray(24),
		Position = at(PAD, y), Size = at(w, 42),
	})
	round(track, 15)
	local rim = stroke(track, 0.93)
	local fill = box(track, 0, 0, 30, 42, 15, 58)
	ramp(fill, 255, 180)
	write(track, title, 14, MEDIUM, TEXT, 15, 0, 200, 41)
	local readout = write(track, "", 14, MEDIUM, SOFT, w - 95, 0, 80, 41, { TextXAlignment = Enum.TextXAlignment.Right })
	local function show(value, response)
		readout.Text = (string.gsub(string.gsub(string.format("%.3f", value), "0+$", ""), "%.$", ""))
		move(fill, "Size", at(30 + (w - 30) * math.clamp((value - low) / (high - low), 0, 1), 42), response, 0.9)
	end
	show(get(), 0.5)
	local function follow(position)
		local alpha = math.clamp((position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		local value = math.clamp(low + math.floor((high - low) * alpha / step + 0.5) * step, low, high)
		set(value)
		show(value, 0.14)
	end
	track.InputBegan:Connect(function(input)
		if not guard.live then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if scroller then scroller.ScrollingEnabled = false end
			dragging = { input = input, move = follow, done = function() if scroller then scroller.ScrollingEnabled = true end end }
			follow(input.Position)
		end
	end)
	track.MouseEnter:Connect(function() fadeBase(rim, "Transparency", 0.8) end)
	track.MouseLeave:Connect(function() fadeBase(rim, "Transparency", 0.93) end)
	return function() show(get(), 0.4) end
end

---------------------------------------------------------------- rows

local function settingText(page, parent, y, title, hint)
	write(parent, title, 14, MEDIUM, TEXT, PAD + 5, y + 3, 300, 19)
	return write(parent, hint, 12, REGULAR, MUTED, PAD + 5, y + 20, 330, 16)
end

-- `changed` runs after the switch flips; `allow` can refuse it and say why
local function settingToggle(page, parent, y, key, title, hint, changed, allow)
	local below = settingText(page, parent, y, title, hint)
	local track = hit(parent, WIDTH - PAD - 42, y + 8, 38, 22, 11, 44)
	local knob = box(track, 3, 3, 16, 16, 8, 170)
	local function paint(response)
		local on = settings[key]
		move(track, "BackgroundColor3", gray(on and 236 or 44), response)
		move(knob, "Position", at(on and 19 or 3, 3), response * 1.3, 0.75)
		move(knob, "BackgroundColor3", gray(on and 16 or 170), response)
	end
	paint(0.01)
	tap(track, function()
		local problem = allow and not settings[key] and allow()
		if problem then
			below.Text = problem
			later(2.6, function() if below.Parent then below.Text = hint end end)
			return
		end
		settings[key] = not settings[key]
		saveSettings()
		paint(0.24)
		if changed then changed() end
	end, page)
	return paint
end

---------------------------------------------------------------- profile

local function buildProfile()
	local w = WIDTH - PAD * 2

	-- everything a config can change, brought up to date
	local function refresh(data)
		saveSettings()
		Helpers.apply()
		setBlur(card.open)
		if scriptsPage then scriptsPage.refresh() end
		if island.volume then island.volume() end
		for key, value in pairs(data.tabs) do
			local element = Config.fields[key]
			if element and type(value) == type(element.Value) then element:Set(value) end
		end
	end

	function Config.load(name)
		local data = Config.read(name)
		if not data then return false end
		settings.Config = name
		refresh(data)
		return true
	end

	local function field(page, parent, y, text, placeholder, width)
		local frame = box(parent, PAD, y, width, 38, 15, 24)
		local rim = stroke(frame, 0.93)
		local input = create("TextBox", {
			Parent = frame, BackgroundTransparency = 1, Position = at(15, 0), Size = at(width - 30, 37), Font = REGULAR, TextSize = 14,
			TextColor3 = TEXT, PlaceholderText = placeholder, PlaceholderColor3 = MUTED, Text = text, ClearTextOnFocus = false,
			ClipsDescendants = true, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		input.Focused:Connect(function() fadeBase(rim, "Transparency", 0.75) end)
		input.FocusLost:Connect(function() fadeBase(rim, "Transparency", 0.93) end)
		return input
	end

	local function configPage(note)
		local names = settings.Configs
		local height = math.min(118 + math.max(1, #names) * 48 + PAD - 6, 400, maxCard())
		local page = newPage(height)
		local back = hit(page.root, PAD, 13, 32, 32, 16, 30)
		icon(back, "alt-arrow-left-linear", 16, TEXT, 7, 8)
		feel(back, function() move(back, "BackgroundColor3", gray(30), 0.2) end, function() move(back, "BackgroundColor3", gray(50), 0.2) end)
		tap(back, function() showPage(PAGES.Profile(), -34, 0) end, page)
		write(page.root, "Configs", 18, BOLD, TEXT, PAD + 44, 17, 160, 24)
		local status = write(page.root, note or "", 13, REGULAR, SOFT, WIDTH - PAD - 205, 18, 200, 22, { TextXAlignment = Enum.TextXAlignment.Right })

		local current = settings.Config
		local input = field(page, page.root, 58, "", current ~= "" and "Save to " .. current .. ", or a new name" or "Name your config", w - 84)
		textButton(page.root, "Save", WIDTH - PAD - 76, 60, 76, true, function()
			local name = string.sub(clean(string.gsub(input.Text, "[^%w _%-]", "")), 1, 24)
			if name == "" then name = settings.Config end
			if name == "" then
				status.Text = "Type a name first"
			elseif Config.write(name) then
				showPage(configPage("Saved " .. name), 0, 0)
			else
				status.Text = "This executor can't save files"
			end
		end, page)

		local list = create("ScrollingFrame", {
			Parent = page.root, BackgroundTransparency = 1, Position = at(0, 108), Size = at(WIDTH, height - 116),
			CanvasSize = at(0, #names * 48 + 4), ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
		})
		if #names == 0 then
			write(list, "No configs yet. Save one to keep how everything is set.", 14, REGULAR, SOFT, PAD + 5, 8, w, 20)
		end
		for i, name in ipairs(names) do
			local on = name == current
			local parent = note and list or reveal(list, math.min(i, 8) * 0.03, 10)
			local target = hit(parent, PAD, 2 + (i - 1) * 48, w - 50, 42, 15, on and 46 or 24)
			feel(target, function() move(target, "BackgroundColor3", gray(on and 46 or 24), 0.2) end,
				function() move(target, "BackgroundColor3", gray(on and 56 or 34), 0.2) end, 0.985)
			write(target, name, 14, MEDIUM, TEXT, 15, 0, w - 170, 41)
			write(target, on and "In use" or "Load", 13, REGULAR, on and TEXT or SOFT, w - 145, 0, 80, 41, { TextXAlignment = Enum.TextXAlignment.Right })
			tap(target, function()
				local ok = Config.load(name)
				showPage(configPage(ok and "Loaded " .. name or "Couldn't read " .. name), 0, 0)
			end, page)
			local bin = hit(parent, WIDTH - PAD - 42, 2 + (i - 1) * 48, 42, 42, 15, 24)
			local lid = icon(bin, "trash-bin-trash-bold", 17, gray(150), 12.5, 12.5)
			feel(bin, function() move(bin, "BackgroundColor3", gray(24), 0.2) end, function() move(bin, "BackgroundColor3", gray(38), 0.2) end)
			local sure = false
			tap(bin, function()
				if sure then
					Config.delete(name)
					return showPage(configPage("Deleted " .. name), 0, 0)
				end
				sure = true
				status.Text = "Tap again to delete " .. name
				move(lid, "ImageColor3", WARN, 0.2)
				later(2.5, function()
					if not page.live then return end
					sure = false
					status.Text = ""
					move(lid, "ImageColor3", gray(150), 0.2)
				end)
			end, page)
		end
		return page
	end

	local offset = 0
	PAGES.Profile = function()
		local total = 72 + 310 + 6
		local height = math.min(total + PAD - 4, 400, maxCard())
		local page = newPage(height)
		local portrait = create("ImageLabel", {
			Parent = page.root, BackgroundColor3 = gray(34), Position = at(PAD + 2, PAD), Size = at(44, 44), Image = avatar.Image,
		})
		round(portrait, 22)
		write(page.root, LocalPlayer.DisplayName, 17, BOLD, TEXT, 74, 17, 250, 22)
		write(page.root, "@" .. LocalPlayer.Name, 13, REGULAR, MUTED, 74, 38, 250, 18)

		local list = create("ScrollingFrame", {
			Parent = page.root, BackgroundTransparency = 1, Position = at(0, 72), Size = at(WIDTH, height - 80),
			CanvasSize = at(0, total - 72 + 4), ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
		})
		list.CanvasPosition = Vector2.new(0, offset)
		list:GetPropertyChangedSignal("CanvasPosition"):Connect(function() offset = list.CanvasPosition.Y end)

		local open = hit(list, PAD, 2, w, 42, 15, 24)
		stroke(open, 0.93)
		write(open, "Config", 14, MEDIUM, TEXT, 15, 0, 150, 41)
		write(open, settings.Config ~= "" and settings.Config or "None", 14, REGULAR, SOFT, w - 236, 0, 200, 41, { TextXAlignment = Enum.TextXAlignment.Right })
		icon(open, "alt-arrow-right-linear", 14, MUTED, w - 28, 14)
		feel(open, function() move(open, "BackgroundColor3", gray(24), 0.2) end, function() move(open, "BackgroundColor3", gray(34), 0.2) end, 0.985)
		tap(open, function() showPage(configPage(), 34, 0) end, page)

		settingToggle(page, list, 50, "AutoLoad", "Auto load", "Load this config each time the hub starts.", nil, function()
			return settings.Config == "" and "Save or pick a config first."
		end)
		settingToggle(page, list, 94, "AntiAfk", "Anti AFK", "Keeps you from being kicked for standing still.")
		settingToggle(page, list, 138, "FpsBooster", "FPS booster", "Plain materials, no shadows or effects. Turning it off undoes it.", Helpers.apply)
		settingToggle(page, list, 182, "AutoReconnect", "Auto reconnect", "Rejoins by itself when you get disconnected.")
		local link
		settingToggle(page, list, 226, "AutoExecute", "Auto execute", "Runs the script below after a rejoin or server hop.", nil, function()
			if not Helpers.canQueue then return "This executor can't run scripts after a teleport." end
			if settings.AutoExecuteUrl == "" then
				settings.AutoExecuteUrl = REPO .. "ui-library/src/Hub.lua"
				link.Text = settings.AutoExecuteUrl
			end
		end)
		link = field(page, list, 272, settings.AutoExecuteUrl, "Paste a script link or loadstring", w)
		link.FocusLost:Connect(function()
			local found = Helpers.link(link.Text)
			if found then
				settings.AutoExecuteUrl = found
			elseif clean(link.Text) == "" then
				settings.AutoExecuteUrl, settings.AutoExecute = "", false
				saveSettings()
				return page.live and showPage(PAGES.Profile(), 0, 0)
			end
			link.Text = settings.AutoExecuteUrl
			saveSettings()
		end)
		return page
	end
end
buildProfile()

---------------------------------------------------------------- settings

local unload
local capturing

PAGES.Settings = function()
	local page = newPage(16 + 4 * 42 + 12 + 34 + PAD)
	local function refilter()
		if scriptsPage then scriptsPage.refresh() end
	end
	settingToggle(page, page.root, 12, "HidePatched", "Hide patched scripts", "Leave out scripts marked as broken.", refilter)
	settingToggle(page, page.root, 54, "KeylessOnly", "Keyless only", "Leave out scripts behind a key system.", refilter)
	settingToggle(page, page.root, 96, "Blur", "Blur the game", "Soften the background while a tab is open.", function() setBlur(true) end)

	local y = 138
	settingText(page, page.root, y, "Shortcut", "Hides or shows everything. Tapping the island works too.")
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
	textButton(page.root, "Unload hub", PAD + half + 8, top, half, false, function() island.askUnload() end, page)
	return page
end

---------------------------------------------------------------- hide, unload, start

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
		Helpers.stop()
		gui:Destroy()
	end
	later(0.12, function()
		if not hidden then moveDock(0, 90, WIDTH, DOCK_HEIGHT, 0.4) end
		dockLayer:fade(0, 0.35)
		island.leave()
	end)
	later(0.6, finish)
end

-- The window and the dock fly into the island, and come back out of it.
local reopen
local function setHidden(on)
	if hidden == on or not booted or closing then return end
	hidden = on
	if on then
		local x, y, w, h = island.target()
		reopen = activeTab
		closeCard(x, y, w, h)
		later(reopen and 0.07 or 0, function()
			if not hidden then return end
			moveDock(x, y, w, h, 0.46, 0.92, function() if hidden then dockBody.Visible = false end end)
			dockLayer:fade(0, 0.52)
		end)
		later(0.3, island.gulp)
	else
		dockBody.Visible = true
		island.gulp()
		moveDock(0, 0, WIDTH, DOCK_HEIGHT, 0.56, 0.8)
		dockLayer:fade(1, 0.24)
		later(0.24, function()
			if reopen and not hidden and not activeTab then selectTab(reopen) end
			reopen = nil
		end)
	end
end
function island.toggle() setHidden(not hidden) end

---------------------------------------------------------------- Spotify

-- Signs in with PKCE, so no client secret is involved. The sound plays in the
-- Spotify app; this only reads what is on and sends the controls.
local function buildSpotify()
	local REDIRECT = "http://127.0.0.1:8888/callback"
	local PATH = FOLDER .. "/spotify.json"
	local send = type(request) == "function" and request or type(http_request) == "function" and http_request
		or type(syn) == "table" and syn.request or type(http) == "table" and http.request or nil
	local Spotify = { available = send ~= nil }
	local data = {}

	if hasFiles then
		pcall(function()
			if isfile(PATH) then
				local saved = HttpService:JSONDecode(readfile(PATH))
				if type(saved) == "table" then data = saved end
			end
		end)
	end
	local function save()
		if hasFiles then pcall(function() writefile(PATH, HttpService:JSONEncode(data)) end) end
	end

	function Spotify.setClient(id)
		if data.client == id then return end
		data = { client = id }
		save()
	end
	if type(options.SpotifyClientId) == "string" then Spotify.setClient(options.SpotifyClientId) end
	function Spotify.hasClient() return data.client ~= nil end
	function Spotify.signedIn() return data.refresh ~= nil end

	local function sha256(text)
		local band, bxor, bnot, rrotate, rshift = bit32.band, bit32.bxor, bit32.bnot, bit32.rrotate, bit32.rshift
		local k, h, n = {}, {}, 2
		while #k < 64 do
			local prime = true
			for i = 2, math.floor(math.sqrt(n)) do
				if n % i == 0 then prime = false break end
			end
			if prime then
				if #h < 8 then table.insert(h, math.floor((n ^ (1 / 2) % 1) * 4294967296)) end
				table.insert(k, math.floor((n ^ (1 / 3) % 1) * 4294967296))
			end
			n = n + 1
		end
		local size = #text * 8
		text = text .. "\128" .. string.rep("\0", (55 - #text) % 64) .. "\0\0\0\0"
			.. string.char(band(rshift(size, 24), 255), band(rshift(size, 16), 255), band(rshift(size, 8), 255), band(size, 255))
		for start = 1, #text, 64 do
			local w = {}
			for i = 0, 15 do
				local a, b, c, d = string.byte(text, start + i * 4, start + i * 4 + 3)
				w[i + 1] = a * 16777216 + b * 65536 + c * 256 + d
			end
			for i = 17, 64 do
				local x, y = w[i - 15], w[i - 2]
				w[i] = (w[i - 16] + bxor(rrotate(x, 7), rrotate(x, 18), rshift(x, 3)) + w[i - 7]
					+ bxor(rrotate(y, 17), rrotate(y, 19), rshift(y, 10))) % 4294967296
			end
			local v = { h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8] }
			for i = 1, 64 do
				local a, e = v[1], v[5]
				local t1 = v[8] + bxor(rrotate(e, 6), rrotate(e, 11), rrotate(e, 25))
					+ bxor(band(e, v[6]), band(bnot(e), v[7])) + k[i] + w[i]
				local t2 = bxor(rrotate(a, 2), rrotate(a, 13), rrotate(a, 22))
					+ bxor(band(a, v[2]), band(a, v[3]), band(v[2], v[3]))
				v = { (t1 + t2) % 4294967296, a, v[2], v[3], (v[4] + t1) % 4294967296, e, v[6], v[7] }
			end
			for i = 1, 8 do h[i] = (h[i] + v[i]) % 4294967296 end
		end
		local bytes = {}
		for i = 1, 8 do
			for shift = 24, 0, -8 do table.insert(bytes, band(rshift(h[i], shift), 255)) end
		end
		return bytes
	end

	local function base64url(bytes)
		local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
		local out = {}
		for i = 1, #bytes, 3 do
			local value = bytes[i] * 65536 + (bytes[i + 1] or 0) * 256 + (bytes[i + 2] or 0)
			for n = 0, math.min(3, #bytes - i + 1) do
				local index = math.floor(value / 64 ^ (3 - n)) % 64 + 1
				table.insert(out, string.sub(alphabet, index, index))
			end
		end
		return table.concat(out)
	end

	local function form(fields)
		local parts = {}
		for _, pair in ipairs(fields) do table.insert(parts, pair[1] .. "=" .. HttpService:UrlEncode(pair[2])) end
		return table.concat(parts, "&")
	end

	local function fetch(options)
		local ok, response = pcall(send, options)
		if not ok or type(response) ~= "table" then return 0, {}, {} end
		local body
		if type(response.Body) == "string" and response.Body ~= "" then
			pcall(function() body = HttpService:JSONDecode(response.Body) end)
		end
		return tonumber(response.StatusCode) or 0, type(body) == "table" and body or {}, response.Headers or {}
	end

	function Spotify.loginLink()
		-- saved, because a phone may close the game while the browser is open
		data.verifier = string.gsub(HttpService:GenerateGUID(false) .. HttpService:GenerateGUID(false), "-", "")
		data.state = string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 16)
		save()
		return "https://accounts.spotify.com/authorize?" .. form({
			{ "client_id", data.client }, { "response_type", "code" }, { "redirect_uri", REDIRECT },
			{ "state", data.state }, { "scope", "user-read-playback-state user-modify-playback-state" },
			{ "code_challenge_method", "S256" }, { "code_challenge", base64url(sha256(data.verifier)) },
		})
	end

	local access, expires, refreshing = nil, 0, false

	local function exchange(fields)
		table.insert(fields, { "client_id", data.client })
		local status, body = fetch({
			Url = "https://accounts.spotify.com/api/token", Method = "POST",
			Headers = { ["Content-Type"] = "application/x-www-form-urlencoded" }, Body = form(fields),
		})
		if status == 200 and body.access_token then
			access, expires = body.access_token, os.clock() + (tonumber(body.expires_in) or 3600) - 60
			data.refresh = body.refresh_token or data.refresh
			data.verifier, data.state = nil, nil
			save()
			return true
		end
		return false, status, body
	end

	-- Yields. Takes the address the browser ended on.
	function Spotify.finish(link)
		if string.find(link, "[?&]error=") then return false, "Spotify login was cancelled." end
		local code = string.match(link, "[?&]code=([^&#%s]+)")
		if not code then return false, "That link has no login code in it." end
		if not data.verifier or string.match(link, "[?&]state=([^&#%s]+)") ~= data.state then
			return false, "That link is old. Copy a new login link."
		end
		local ok, status, body = exchange({
			{ "grant_type", "authorization_code" }, { "code", code }, { "redirect_uri", REDIRECT }, { "code_verifier", data.verifier },
		})
		if ok then return true end
		if status == 0 then return false, "Couldn't reach Spotify." end
		return false, tostring(body.error_description or body.error or "Spotify said no (" .. status .. ").")
	end

	function Spotify.signOut()
		access = nil
		data = { client = data.client }
		save()
	end

	local function token(renew)
		while refreshing do task.wait(0.1) end
		if access and not renew and os.clock() < expires then return access end
		if not data.refresh then return nil end
		refreshing = true
		local ok, status = exchange({ { "grant_type", "refresh_token" }, { "refresh_token", data.refresh } })
		refreshing = false
		if ok then return access end
		access = nil
		if status == 400 then Spotify.signOut() end
		return nil
	end

	-- Yields. Status 0 means Spotify couldn't be reached.
	function Spotify.call(method, path)
		local status, body, headers = 0, {}, {}
		for attempt = 1, 2 do
			local key = token(attempt == 2)
			if not key then return 0, {}, {} end
			status, body, headers = fetch({
				Url = "https://api.spotify.com/v1/me/player" .. path, Method = method,
				Headers = { Authorization = "Bearer " .. key, ["Content-Type"] = "application/json" },
				Body = method ~= "GET" and "{}" or nil,
			})
			if status ~= 401 then break end
		end
		return status, body, headers
	end

	return Spotify
end

---------------------------------------------------------------- your music

-- Audio files from a public GitHub folder and from IsnowHub/music, as one list.
-- A song from GitHub is downloaded once, the first time it is needed.
local function buildMusic()
	local PLACE = FOLDER .. "/music"
	local owner, repo, branch, folder = string.match(options.Music or "IsnowDev7/Isnow/ui-library/music", "^([^/]+)/([^/]+)/([^/]+)/?(.*)$")
	local AUDIO = { mp3 = true, ogg = true, wav = true, flac = true }
	local Music = { songs = {}, available = hasAssets }
	local online, asked = nil, -1000

	if hasAssets then
		pcall(function() if not isfolder(PLACE) then makefolder(PLACE) end end)
	end

	local function split(file)
		local name, extension = string.match(file, "^(.+)%.(%w+)$")
		return name, extension and string.lower(extension)
	end

	-- "Artist - Song (Official Lyric Video) (1)" -> "Artist", "Song"
	local function readName(name)
		name = string.gsub(name, "%s*%(%d%)$", "")
		name = string.gsub(name, "\226\128[\147\148]", "-")
		local function label(text)
			local low = string.lower(text)
			for _, word in ipairs({ "official", "lyric", "video", "audio", "visuali" }) do
				if string.find(low, word, 1, true) then return "" end
			end
			return nil
		end
		local short = string.gsub(string.gsub(name, "%b()", label), "%b[]", label)
		short = string.gsub(string.gsub(short, "%s+", " "), "^%s*(.-)%s*$", "%1")
		if short == "" then short = name end
		local artist, title = string.match(short, "^(.-) %- (.+)$")
		return title or short, artist or ""
	end

	-- names, sizes and addresses; the last good list is kept for when GitHub is out of reach
	local function lookOnline()
		if not owner or os.clock() - asked < 60 then return end
		asked = os.clock()
		local body = httpGet("https://api.github.com/repos/" .. owner .. "/" .. repo .. "/contents/"
			.. string.gsub(folder, " ", "%%20") .. "?ref=" .. branch)
		local ok, found = pcall(function() return HttpService:JSONDecode(body) end)
		if ok and type(found) == "table" and found[1] then
			online = {}
			for _, item in ipairs(found) do
				local _, extension = split(tostring(item.name))
				if item.type == "file" and item.download_url and AUDIO[extension] then
					table.insert(online, { name = item.name, size = item.size, url = item.download_url })
				end
			end
			pcall(function() writefile(FOLDER .. "/music.json", HttpService:JSONEncode(online)) end)
		elseif not online then
			pcall(function() online = HttpService:JSONDecode(readfile(FOLDER .. "/music.json")) end)
		end
	end

	-- Yields.
	function Music.refresh()
		if not hasAssets then return end
		lookOnline()
		local files = {}
		local function add(name, url, size, isLocal)
			name = string.gsub(name, '[\\/:*?"<>|]', "_")
			local file = files[name] or { name = name }
			file.url, file.size, file.ready = file.url or url, file.size or size, file.ready or isLocal
			files[name] = file
		end
		for _, item in ipairs(online or {}) do add(item.name, item.url, item.size) end
		if type(listfiles) == "function" then
			pcall(function()
				for _, path in ipairs(listfiles(PLACE)) do add(string.match(path, "([^/\\]+)$"), nil, nil, true) end
			end)
		end
		local songs, known = {}, {}
		for _, song in ipairs(Music.songs) do known[song.file.name] = song end
		local kept = {}
		for _, file in pairs(files) do
			local name, extension = split(file.name)
			if AUDIO[extension] then
				local song = known[file.name] or { id = "file:" .. file.name }
				song.file = file
				song.name, song.artist = readName(name)
				-- the same song twice: keep the one listed before, then the one on the device, then the shorter name
				local key = string.lower(song.artist .. "/" .. song.name)
				local other = kept[key]
				local function rank(one)
					return (known[one.file.name] and 0 or 2) + (one.file.ready and 0 or 1) + #one.file.name / 1000
				end
				if not other or rank(song) < rank(other) then kept[key] = song end
			end
		end
		for _, song in pairs(kept) do table.insert(songs, song) end
		local function order(song) return string.lower(song.artist == "" and song.name or song.artist .. " " .. song.name) end
		table.sort(songs, function(a, b) return order(a) < order(b) end)
		Music.songs = songs
	end

	-- Yields. Returns something a Sound can use, or nil and why.
	function Music.asset(file)
		local path = PLACE .. "/" .. file.name
		while file.busy do task.wait(0.1) end
		local ok, there = pcall(isfile, path)
		if not (ok and there) then
			if not file.url then return nil, "That file is gone" end
			file.busy = true
			local data = httpGet(file.url)
			local whole = data and (not file.size or #data == file.size)
			local saved = whole and pcall(writefile, path, data)
			file.busy = false
			if not data then return nil, "Couldn't download it from GitHub" end
			if not whole then return nil, "The download was cut off, try again" end
			if not saved then return nil, "Couldn't save it on this device" end
		end
		file.ready = true
		local made, asset = pcall(getcustomasset, path)
		if made then return asset end
		return nil, "This executor can't load that file"
	end

	return Music
end

---------------------------------------------------------------- island

-- Tap hides or shows the window and the dock. Hold opens the music player.
local function buildIsland()
	local Spotify, Music = buildSpotify(), buildMusic()
	local FONT = Font.new("rbxassetid://12187365364", Enum.FontWeight.Medium) -- Inter
	local HEIGHT, BIG = 38, 410
	local SIZES = { rest = { 150, HEIGHT, 19 }, music = { 190, HEIGHT, 19 }, player = { BIG, 196, 42 }, connect = { BIG, 188, 42 }, library = { BIG, 200, 34 }, confirm = { 340, 178, 38 } }
	local COVERS = { rest = { 8, 6, 26, 8 }, music = { 8, 6, 26, 9 }, player = { 24, 24, 66, 16 }, connect = { 8, 6, 26, 8 }, library = { 8, 6, 26, 8 }, confirm = { 8, 6, 26, 8 } }
	-- your own files have no cover, only a plain note
	local NOTES = { rest = { 14, 9.5, 19, 0 }, music = { 14, 9.5, 19, 0 }, player = { 26, 32, 30, 0 }, connect = { 14, 9.5, 19, 0 }, library = { 14, 9.5, 19, 0 }, confirm = { 14, 9.5, 19, 0 } }
	local RIGHT = { TextXAlignment = Enum.TextXAlignment.Right }
	local YELLOW = Color3.fromRGB(255, 204, 0)

	local mode, track, playing, busy = "rest", nil, false, false
	local source = settings.MusicSource == "files" and "files" or "spotify"
	local layer = newLayer(base, 0)
	local frame = create("Frame", {
		Parent = gui, Layer = layer, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -70), Size = at(WIDTH, HEIGHT), ZIndex = 5,
	})
	local scale = create("UIScale", { Parent = frame, Scale = 1 })

	local corners = {}
	local function blob(zIndex, anchor)
		local shape = create("Frame", {
			Parent = frame, ZIndex = zIndex, ClipsDescendants = true, Active = true, AnchorPoint = anchor,
			BackgroundColor3 = gray(255), Position = at(WIDTH / 2, 0), Size = at(HEIGHT, HEIGHT),
		})
		create("UIGradient", {
			Parent = shape, Rotation = 90, Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, gray(5)), ColorSequenceKeypoint.new(0.65, gray(10)), ColorSequenceKeypoint.new(1, gray(20)),
			}),
		})
		stroke(shape, 0.92)
		return shape, round(shape, 19)
	end
	local sub = blob(1, Vector2.new(0, 0))
	local body, bodyCorner = blob(2, Vector2.new(0.5, 0))
	table.insert(corners, bodyCorner)
	local press = create("UIScale", { Parent = body, Scale = 1 })

	-- small second pill, always beside the island: the unload button, or a notice
	local subLayer = newLayer(layer, 0)
	setBase(sub, "BackgroundTransparency", 0)
	icon(sub, "bolt-bold", 15, YELLOW, 14, 11.5, { Layer = subLayer })
	local subText = write(sub, "", 13, FONT, YELLOW, 35, 0, 200, HEIGHT - 1, { Layer = subLayer })
	local RED = Color3.fromRGB(232, 58, 58)
	local powerLayer = newLayer(layer, 1)
	local power = create("TextButton", {
		Parent = sub, Layer = powerLayer, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 2,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	local powerFill = create("Frame", { Parent = sub, Layer = powerLayer, BackgroundColor3 = RED, Size = UDim2.fromScale(1, 1) })
	round(powerFill, 19)
	setBase(powerFill, "BackgroundTransparency", 1)
	icon(power, "power-heavy", 20, gray(255), 19, 19, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2 })
	-- black until it is touched, then red for as long as the finger or mouse is on it
	local function heat(on) fadeBase(powerFill, "BackgroundTransparency", on and 0 or 1, on and 0.12 or 0.35) end

	-- the unload dialog darkens the game behind it; tapping there means no
	local dimLayer = newLayer(base, 0)
	local dim = create("TextButton", {
		Parent = gui, Layer = dimLayer, BackgroundColor3 = gray(0), BackgroundTransparency = 0.45, AutoButtonColor = false, Text = "",
		Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 4,
	})

	-- the cover, blurred, lights the player from behind
	local glowLayer = newLayer(layer, 0)
	local glow = create("ImageLabel", {
		Parent = body, Layer = glowLayer, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Crop, ImageTransparency = 1,
	})
	table.insert(corners, round(glow, 19))
	local shade = create("Frame", { Parent = body, Layer = glowLayer, BackgroundColor3 = gray(0), Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	table.insert(corners, round(shade, 19))
	create("UIGradient", {
		Parent = shade, Rotation = 24, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.55, 0.3), NumberSequenceKeypoint.new(1, 0.08),
		}),
	})

	local touch = create("TextButton", {
		Parent = body, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 3,
	})

	local groups = {}
	local function group(name, width)
		local own = newLayer(layer, name == "rest" and 1 or 0)
		local holder = create("Frame", {
			Parent = body, Layer = own, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
			Size = width and at(width, 200) or UDim2.fromScale(1, 1), Visible = name == "rest", ZIndex = 4,
		})
		groups[name] = { layer = own, frame = holder, scale = create("UIScale", { Parent = holder, Scale = 1 }), on = name == "rest" }
		return holder
	end
	local function show(item, on)
		if item.on == on then return end
		item.on = on
		if on then item.frame.Visible = true end
		item.layer:fade(on and 1 or 0, on and 0.34 or 0.15, function()
			if not item.on then item.frame.Visible = false end
		end)
		move(item.scale, "Scale", on and 1 or 0.88, on and 0.44 or 0.3, on and 0.8 or 1)
	end

	-- small: icon at the left, title at the right, nothing between them
	local function smallTitle(parent, text)
		local label = write(parent, text, 14, FONT, TEXT, 0, 0, 126, HEIGHT - 1, RIGHT)
		label.AnchorPoint, label.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, 0)
		return label
	end
	local rest = group("rest")
	icon(rest, "code-square-bold", 19, TEXT, 14, 9.5)
	smallTitle(rest, "Isnow")
	local musicTitle = smallTitle(group("music"), "")

	-- cover
	local coverLayer = newLayer(layer, 0)
	local cover = create("Frame", { Parent = body, Layer = coverLayer, BackgroundColor3 = gray(38), ZIndex = 6 })
	local coverCorner = round(cover, 8)
	local note = icon(cover, "music-notes-bold", 0, gray(150), 0, 0, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.46, 0.46),
	})
	local picture = create("ImageLabel", {
		Parent = cover, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ImageTransparency = 1,
	})
	local pictureCorner = round(picture, 8)
	local coverRect = COVERS.rest
	local function setCover(p)
		coverRect = { p[1], p[2], p[3], p[4] }
		cover.Position, cover.Size = at(p[1], p[2]), at(p[3], p[3])
		coverCorner.CornerRadius = UDim.new(0, p[4])
		pictureCorner.CornerRadius = coverCorner.CornerRadius
	end
	setCover(coverRect)

	-- player
	local player = group("player", BIG)
	local title = write(player, "", 20, FONT, TEXT, 132, 28, BIG - 158, 26, RIGHT)
	local artist = write(player, "", 14, FONT, gray(172), 132, 55, BIG - 158, 20, RIGHT)
	local bars = {}
	for i = 1, 5 do
		bars[i] = box(player, 0, 57, 2.8, 3, 1.4, 235)
		bars[i].AnchorPoint = Vector2.new(0, 0.5)
	end
	local elapsed = write(player, "0:00", 11, FONT, gray(160), 26, 107, 40, 14)
	local remaining = write(player, "-0:00", 11, FONT, gray(160), BIG - 66, 107, 40, 14, RIGHT)
	local rail = box(player, 70, 111, 270, 6, 3, 255, 0.8)
	local fill = box(rail, 0, 0, 0, 6, 3, 255)
	local seek = create("TextButton", { Parent = player, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Position = at(62, 100), Size = at(286, 28), ZIndex = 2 })

	local function control(x, name, size, callback)
		local target = hit(player, x - 23, 137, 46, 46, 23, 255, 1)
		local image = icon(target, name, size, TEXT, 0, 0, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		feel(target, function() fadeBase(target, "BackgroundTransparency", 1) end, function() fadeBase(target, "BackgroundTransparency", 0.92) end, 0.84)
		tap(target, callback)
		return target, image
	end

	-- connect
	local connectCard = group("connect", BIG)
	icon(connectCard, "music-notes-bold", 28, TEXT, 25, 26)
	write(connectCard, "Spotify", 20, FONT, TEXT, 132, 20, BIG - 158, 26, RIGHT)
	local status = write(connectCard, "", 13, FONT, gray(172), 70, 47, BIG - 96, 18, RIGHT)
	local copy = hit(connectCard, 24, 86, BIG - 48, 38, 19, 240)
	local copyText = write(copy, "Copy login link", 14, FONT, gray(14), 0, 0, BIG - 48, 37, { TextXAlignment = Enum.TextXAlignment.Center })
	feel(copy, function() move(copy, "BackgroundColor3", gray(240), 0.2) end, function() move(copy, "BackgroundColor3", gray(255), 0.2) end, 0.97)
	local fieldBox = box(connectCard, 24, 132, BIG - 48, 38, 19, 30)
	stroke(fieldBox, 0.92)
	local field = create("TextBox", {
		Parent = fieldBox, BackgroundTransparency = 1, Position = at(16, 0), Size = at(BIG - 80, 37), FontFace = FONT, TextSize = 13,
		TextColor3 = TEXT, PlaceholderColor3 = MUTED, PlaceholderText = "", Text = "", ClearTextOnFocus = false, ClipsDescendants = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	-- library
	local library = group("library", BIG)
	local count = write(library, "", 13, FONT, gray(172), BIG - 176, 18, 152, 30, RIGHT)
	local chips = {}
	local function chip(name, text, x, w, callback)
		local target = hit(library, x, 18, w, 30, 15, 34)
		local label = write(target, text, 13, FONT, TEXT, 0, 0, w, 29, { TextXAlignment = Enum.TextXAlignment.Center })
		feel(target, function() end, function() end, 0.94)
		tap(target, callback)
		chips[name] = function(on)
			move(target, "BackgroundColor3", gray(on and 240 or 34), 0.2)
			move(label, "TextColor3", gray(on and 14 or 220), 0.2)
		end
	end

	-- unload dialog
	local confirm = group("confirm", 340)
	icon(confirm, "danger-triangle-bold", 32, YELLOW, 24, 20)
	write(confirm, "Unload Isnow?", 20, FONT, TEXT, 60, 23, 220, 26, { TextXAlignment = Enum.TextXAlignment.Center })
	write(confirm, "This closes the hub and stops your music. Run the script again to bring it back.", 13, FONT, gray(172), 24, 63, 292, 40, {
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Center,
	})
	local function answer(text, x, shade, color, callback)
		local target = hit(confirm, x, 118, 142, 40, 20, 255)
		target.BackgroundColor3 = shade
		write(target, text, 14, FONT, color, 0, 0, 142, 39, { TextXAlignment = Enum.TextXAlignment.Center })
		feel(target, function() end, function() end, 0.94)
		tap(target, callback)
	end

	------------------------------------------------------------ shape

	local rect, place = { HEIGHT, HEIGHT, 19 }, { WIDTH / 2, WIDTH / 2, HEIGHT }
	local noticeText, noticeToken = nil, 0

	local function small() return track and "music" or "rest" end
	local function isBig() return SIZES[mode][2] > HEIGHT end

	local function arrange(response, damping)
		local size = SIZES[mode]
		local text = not isBig() and noticeText or nil
		local subWidth = HEIGHT
		if text then
			subText.Text = text
			subWidth = math.min(math.ceil(measure(text, 13, BOLD) * 1.12) + 50, WIDTH - 6 - size[1])
			subText.Size = at(subWidth - 47, HEIGHT - 1)
		end
		local alone = mode == "confirm" -- the dialog has its own buttons
		local center = WIDTH / 2 - (alone and 0 or (subWidth + 6) / 2)
		subLayer:fade(text and 1 or 0, text and 0.36 or 0.14)
		powerLayer:fade((text or alone) and 0 or 1, 0.24)
		power.Visible = not (text or alone)
		fadeBase(sub, "BackgroundTransparency", alone and 1 or 0, 0.2)
		drive(body, "rect", { size[1], size[2], size[3] }, function(p)
			rect = { p[1], p[2], p[3] }
			body.Size = at(p[1], p[2])
			for _, corner in ipairs(corners) do corner.CornerRadius = UDim.new(0, math.max(0, p[3])) end
		end, { from = rect, response = response or 0.46, damping = damping or 0.74, epsilon = 0.05 })
		drive(body, "place", { center, alone and center + size[1] / 2 - HEIGHT or center + size[1] / 2 + 6, subWidth }, function(p)
			place = { p[1], p[2], p[3] }
			body.Position = at(p[1], 0)
			sub.Position, sub.Size = at(p[2], 0), at(p[3], HEIGHT)
		end, { from = place, response = 0.44, damping = 0.78, epsilon = 0.05 })
		local goal = (track and track.file and NOTES or COVERS)[mode]
		drive(cover, "rect", { goal[1], goal[2], goal[3], goal[4] }, setCover, { from = coverRect, response = 0.44, damping = 0.8, epsilon = 0.05 })
	end

	local function setMode(name)
		if mode == name then return end
		local grew = SIZES[name][2] > SIZES[mode][2]
		mode = name
		for key, item in pairs(groups) do show(item, key == name) end
		coverLayer:fade((name == "music" or name == "player") and 1 or 0, 0.26)
		glowLayer:fade(name == "player" and 1 or 0, name == "player" and 0.6 or 0.2)
		if name ~= "connect" then field:ReleaseFocus() end
		local asks = name == "confirm"
		if asks then dim.Visible = true end
		dimLayer:fade(asks and 1 or 0, asks and 0.4 or 0.26, function() if mode ~= "confirm" then dim.Visible = false end end)
		arrange(grew and 0.5 or 0.4, grew and 0.72 or 0.8)
	end
	local function shrink() setMode(small()) end

	function island.askUnload()
		heat(false)
		setMode("confirm")
	end
	feel(power, function() heat(false) end, function() heat(true) end, 0.84)
	power.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then heat(true) end
	end)
	power.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then heat(false) end
	end)
	tap(power, function() island.askUnload() end)
	tap(dim, function() if mode == "confirm" then shrink() end end)
	answer("No", 24, gray(38), TEXT, function() shrink() end)
	answer("Yes, unload", 174, RED, gray(255), function() unload() end)

	function island.notice(text, seconds)
		noticeToken = noticeToken + 1
		local own = noticeToken
		noticeText = text
		arrange()
		later(seconds or 4, function()
			if own ~= noticeToken then return end
			noticeText = nil
			arrange()
		end)
	end

	function island.reflow()
		local viewport = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.min(rootScale.Scale, 1.4)
		-- when the pills would reach Roblox's own buttons, sit below them instead
		local crowded = (viewport.X - (SIZES.music[1] + 6 + HEIGHT) * scale.Scale) / 2 < 90
		local top = crowded and GuiService:GetGuiInset().Y + 4 or 8
		island.bottom = top + HEIGHT * scale.Scale
		if booted then move(frame, "Position", UDim2.new(0.5, 0, 0, top), 0.3) end
		return top
	end

	function island.enter()
		layer:fade(1, 0.2)
		move(frame, "Position", UDim2.new(0.5, 0, 0, island.reflow()), 0.5, 0.72)
		later(0.16, function() arrange(0.5, 0.7) end)
	end

	function island.leave()
		island.hush()
		dimLayer:fade(0, 0.3)
		mode = small()
		drive(body, "rect", { HEIGHT, HEIGHT, 19 }, function(p) body.Size = at(p[1], p[2]) end, { from = rect, response = 0.3, epsilon = 0.05 })
		move(frame, "Position", UDim2.new(0.5, 0, 0, -90), 0.45)
	end

	-- where the pill is, in the dock's coordinates: things that hide fly there
	function island.target()
		local pill, ratio = SIZES[small()], scale.Scale / rootScale.Scale
		local offset = (body.AbsolutePosition - root.AbsolutePosition) / rootScale.Scale
		local center = offset.X + body.AbsoluteSize.X / rootScale.Scale / 2
		local w = pill[1] * 0.8 * ratio
		return center - w / 2, offset.Y + 2, w, (HEIGHT - 4) * ratio
	end

	function island.gulp()
		local size = SIZES[mode]
		drive(body, "rect", { size[1] + 16, size[2] + 3, size[3] + 1 }, springs[body] and springs[body].rect and springs[body].rect.set or function(p)
			rect = { p[1], p[2], p[3] }
			body.Size = at(p[1], p[2])
		end, { from = rect, response = 0.2, epsilon = 0.05 })
		later(0.13, function() arrange(0.42, 0.55) end)
	end

	------------------------------------------------------------ music

	local position, stamp, length = 0, os.clock(), 0
	local acted = 0
	local shuffle, repeating = false, "off"
	local shuffleImage, repeatImage, pauseImage, playImage
	local scrubbing
	local volumeImage
	local sound = Instance.new("Sound")
	sound.Name, sound.Volume, sound.Parent = "IsnowHubMusic", settings.Volume, game:GetService("SoundService")

	function island.hush()
		move(sound, "Volume", 0, 0.3)
		later(0.45, function() sound:Destroy() end)
	end

	local function now()
		return math.clamp(position + (playing and os.clock() - stamp or 0), 0, length)
	end
	local function clockText(seconds)
		seconds = math.floor(seconds)
		return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
	end

	local function paintControls()
		fadeBase(pauseImage, "ImageTransparency", playing and 0 or 1, 0.16)
		fadeBase(playImage, "ImageTransparency", playing and 1 or 0, 0.16)
		move(shuffleImage, "ImageColor3", shuffle and gray(255) or gray(118), 0.2)
		move(repeatImage, "ImageColor3", repeating ~= "off" and gray(255) or gray(118), 0.2)
		local name = repeating == "track" and "repeat-one-linear" or "repeat-linear"
		if icons[name] then repeatImage.Image = icons[name] end
		local level = settings.Volume
		volumeImage.Image = icons[level == 0 and "volume-off" or level < 0.6 and "volume-small-bold" or "volume-loud-bold"] or ""
		move(volumeImage, "ImageColor3", source == "files" and gray(255) or gray(70), 0.2)
	end

	local lineToken = 0
	local function setArtist(text)
		lineToken = lineToken + 1
		artist.Text = text
	end
	local function resetArtist() setArtist(track and track.artist or source == "files" and "Pick a song from the list" or "Press play in Spotify") end
	local function explain(text)
		setArtist(text)
		local own = lineToken
		later(3, function() if own == lineToken then resetArtist() end end)
	end

	local function setTrack(item)
		if (item and item.id) == (track and track.id) then return end
		track = item
		title.Text = item and item.name or "Nothing playing"
		musicTitle.Text = item and item.name or musicTitle.Text
		resetArtist()
		fadeBase(picture, "ImageTransparency", 1, 0.2)
		fadeBase(note, "ImageTransparency", 0, 0.2)
		fadeBase(glow, "ImageTransparency", 1, 0.3)
		local plain = item ~= nil and item.file ~= nil
		fadeBase(cover, "BackgroundTransparency", plain and 1 or 0, 0.2)
		move(note, "Size", UDim2.fromScale(plain and 1 or 0.46, plain and 1 or 0.46), 0.3)
		move(note, "ImageColor3", plain and TEXT or gray(150), 0.2)
		for i, bar in ipairs(bars) do bar.Position = at((plain and 68 or 102) + (i - 1) * 4.4, plain and 47 or 57) end
		local function draw(asset)
			if not asset or track ~= item then return end
			picture.Image = asset
			fadeBase(picture, "ImageTransparency", 0, 0.35)
			fadeBase(note, "ImageTransparency", 1, 0.2)
		end
		if item and item.image then
			withThumbnail(item.image, draw)
			withThumbnail("https://wsrv.nl/?w=96&h=96&blur=14&output=png&url=" .. HttpService:UrlEncode(item.image), function(asset)
				if not asset or track ~= item then return end
				glow.Image = asset
				fadeBase(glow, "ImageTransparency", 0.25, 0.7)
			end)
		end
		if isBig() or mode == small() then arrange() else shrink() end
	end

	local function readItem(item)
		if type(item) ~= "table" or not item.name then return nil end
		local names = {}
		for _, one in ipairs(item.artists or {}) do table.insert(names, one.name) end
		local images = type(item.album) == "table" and item.album.images or item.images or {}
		local image = images[2] or images[1]
		return {
			id = item.id or item.uri or item.name, name = item.name, image = image and image.url,
			artist = #names > 0 and table.concat(names, ", ") or type(item.show) == "table" and item.show.name or "",
		}
	end

	-- Yields. Returns the status and how long to wait before the next look.
	local function poll()
		local began, asked = acted, os.clock()
		local code, state, headers = Spotify.call("GET", "")
		if began ~= acted or not running or source ~= "spotify" then return code, 1 end
		if code == 200 then
			local was = playing
			playing, shuffle, repeating = state.is_playing == true, state.shuffle_state == true, state.repeat_state or "off"
			local item = readItem(state.item)
			length = type(state.item) == "table" and (tonumber(state.item.duration_ms) or 0) / 1000 or 0
			position, stamp = (tonumber(state.progress_ms) or 0) / 1000, (asked + os.clock()) / 2
			setTrack(item)
			paintControls()
			if was ~= playing and not isBig() then arrange() end
		elseif code == 204 or not Spotify.signedIn() then
			playing, length = false, 0
			setTrack(nil)
			paintControls()
			if not isBig() then arrange() end
		elseif code == 429 then
			return code, tonumber(headers["Retry-After"] or headers["retry-after"]) or 30
		end
		local left = playing and length > 0 and length - now() + 0.6 or 5
		return code, math.clamp(left, 1, mode == "player" and 3 or 5)
	end

	local pollNow = false
	local function command(method, path, delay)
		acted = acted + 1
		local own = acted
		task.spawn(function()
			local code, answer = Spotify.call(method, path)
			if not running or own ~= acted or source ~= "spotify" then return end
			if code == 403 then
				local reason = type(answer.error) == "table" and answer.error.reason
				explain(reason == "PREMIUM_REQUIRED" and "Spotify Premium is needed for this" or "Spotify doesn't allow that right now")
			elseif code == 404 then
				explain("Open Spotify on your phone or PC first")
			elseif code == 429 then
				explain("Spotify asked us to slow down")
			elseif code == 0 or code >= 400 then
				explain("Couldn't reach Spotify")
			end
			task.wait(delay or 0.5)
			if own == acted then pollNow = true end
		end)
	end

	local function setSource(name)
		if source == name then return end
		if name == "files" and playing then command("PUT", "/pause") end
		if name == "spotify" then sound:Pause() end
		source, settings.MusicSource = name, name
		saveSettings()
		acted = acted + 1
		playing, position, length = false, 0, 0
		setTrack(nil)
		paintControls()
		if not isBig() then arrange() end
		if name == "spotify" then pollNow = true end
	end

	local drawSongs
	local loading, upcoming = 0, nil

	local function indexOf(song)
		for i, one in ipairs(Music.songs) do
			if one == song then return i end
		end
	end

	-- the song after this one; nil at the end of the list
	local function after(song, wrap)
		local songs = Music.songs
		if #songs == 0 then return nil end
		if shuffle and #songs > 1 then
			local pick
			repeat pick = songs[math.random(#songs)] until pick ~= song
			return pick
		end
		return songs[(indexOf(song) or 0) + 1] or (wrap and songs[1] or nil)
	end

	local function setPlaying(on)
		position, stamp = sound.TimePosition, os.clock()
		playing = on
		if on then sound:Resume() else sound:Pause() end
		paintControls()
		if drawSongs then drawSongs() end
		if not isBig() then arrange() end
	end

	local function playSong(song)
		if not song then return end
		setSource("files")
		loading = loading + 1
		local own = loading
		sound:Stop()
		playing, position, length = false, 0, 0
		setTrack(song)
		setArtist(song.file.ready and song.artist or "Downloading")
		paintControls()
		if drawSongs then drawSongs() end
		task.spawn(function()
			local asset, reason = Music.asset(song.file)
			if own ~= loading or not running or source ~= "files" then return end
			if asset then
				sound.SoundId = asset
				local waited = 0
				while not sound.IsLoaded and waited < 10 do waited = waited + task.wait(0.05) end
				if own ~= loading or not running or source ~= "files" then return end
				if not sound.IsLoaded then asset, reason = nil, "Roblox can't play this file" end
			end
			if not asset then
				setArtist(reason)
				if drawSongs then drawSongs() end
				return
			end
			resetArtist()
			sound.TimePosition = 0
			sound:Play()
			position, stamp, length, playing = 0, os.clock(), sound.TimeLength, true
			paintControls()
			if drawSongs then drawSongs() end
			if not isBig() then arrange() end
			-- have the next one ready, so songs follow each other without a wait
			upcoming = after(song, true)
			if upcoming and upcoming ~= song and not upcoming.file.ready then Music.asset(upcoming.file) end
		end)
	end

	local function skip(ended)
		local nextSong = upcoming and indexOf(upcoming) and upcoming or after(track, true)
		upcoming = nil
		if ended and repeating == "track" then
			playSong(track)
		elseif ended and repeating == "off" and not shuffle and indexOf(track) == #Music.songs then
			playing, position = false, 0
			paintControls()
			if drawSongs then drawSongs() end
			if not isBig() then arrange() end
		else
			playSong(nextSong)
		end
	end
	sound.Ended:Connect(function()
		if running and source == "files" and playing and track then skip(true) end
	end)

	local playTarget
	control(BIG / 2 - 66, "rewind-back-bold", 25, function()
		if source == "spotify" then return command("POST", "/previous") end
		local index = track and indexOf(track)
		if index and sound.TimePosition > 3 then
			sound.TimePosition, position, stamp = 0, 0, os.clock()
		else
			upcoming = nil
			playSong(index and Music.songs[index - 1] or Music.songs[#Music.songs])
		end
	end)
	playTarget, pauseImage = control(BIG / 2, "pause-bold", 29, function()
		if source == "files" then
			if not track or not sound.IsLoaded or sound.SoundId == "" then return playSong(track or Music.songs[1]) end
			if not playing and sound.TimePosition <= 0 then return playSong(track) end
			return setPlaying(not playing)
		end
		position, stamp = now(), os.clock()
		playing = not playing
		paintControls()
		command("PUT", playing and "/play" or "/pause")
	end)
	playImage = icon(playTarget, "play-bold", 30, TEXT, 0, 0, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.53, 0.5) })
	control(BIG / 2 + 66, "rewind-forward-bold", 25, function()
		if source == "spotify" then return command("POST", "/next") end
		skip(false)
	end)
	_, shuffleImage = control(BIG / 2 - 163, "shuffle-linear", 19, function()
		shuffle = not shuffle
		upcoming = nil
		paintControls()
		if source == "spotify" then command("PUT", "/shuffle?state=" .. tostring(shuffle)) end
	end)
	_, repeatImage = control(BIG / 2 - 118, "repeat-linear", 19, function()
		repeating = repeating == "off" and "context" or repeating == "context" and "track" or "off"
		paintControls()
		if source == "spotify" then command("PUT", "/repeat?state=" .. repeating) end
	end)
	_, volumeImage = control(BIG / 2 + 118, "volume-loud-bold", 20, function()
		if source == "spotify" then return explain("Use the volume of the device it plays on") end
		local level = settings.Volume
		level = level > 0.8 and 0.6 or level > 0.5 and 0.3 or level > 0 and 0 or 1
		settings.Volume = level
		saveSettings()
		move(sound, "Volume", level, 0.3)
		paintControls()
		explain(level == 0 and "Muted" or string.format("Volume %d%%", math.floor(level * 100 + 0.5)))
	end)
	control(BIG / 2 + 163, "playlist-bold", 20, function() island.openLibrary() end)
	task.spawn(loadIcon, "repeat-one-linear")
	setTrack(nil)
	title.Text = "Nothing playing"
	resetArtist()
	paintControls()

	seek.InputBegan:Connect(function(input)
		if length <= 0 or (input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch) then return end
		local function follow(point)
			scrubbing = math.clamp((point.X - rail.AbsolutePosition.X) / rail.AbsoluteSize.X, 0, 1)
		end
		move(rail, "Size", at(270, 9), 0.2)
		move(rail, "Position", at(70, 109.5), 0.2)
		follow(input.Position)
		dragging = { input = input, move = follow, done = function()
			position, stamp = scrubbing * length, os.clock()
			scrubbing = nil
			move(rail, "Size", at(270, 6), 0.3)
			move(rail, "Position", at(70, 111), 0.3)
			if source == "files" then
				sound.TimePosition = math.min(position, math.max(0, length - 0.2))
			else
				command("PUT", "/seek?position_ms=" .. string.format("%d", math.floor(position * 1000)))
			end
		end }
	end)

	connect(RunService.RenderStepped, function()
		if source == "files" and playing then
			position, stamp = sound.TimePosition, os.clock()
			if sound.TimeLength > 0 then length = sound.TimeLength end
		end
		if not groups.player.frame.Visible then return end
		local at_ = scrubbing and scrubbing * length or now()
		fill.Size = UDim2.new(length > 0 and at_ / length or 0, 0, 1, 0)
		local left, right = clockText(at_), "-" .. clockText(length - at_)
		if elapsed.Text ~= left then elapsed.Text = left end
		if remaining.Text ~= right then remaining.Text = right end
		for i, bar in ipairs(bars) do
			local height = playing and 4 + 12 * math.abs(math.sin(clockTime * (4 + i * 1.1) + i * 1.9)) or 3
			bar.Size = at(2.8, bar.Size.Y.Offset + (height - bar.Size.Y.Offset) * 0.3)
		end
	end)

	task.spawn(function()
		while running do
			local wait = 1
			if source == "spotify" and Spotify.available and Spotify.signedIn() then
				local _, seconds = poll()
				wait = seconds
			end
			local waited = 0
			while running and waited < wait and not pollNow do waited = waited + task.wait(0.2) end
			pollNow = false
		end
	end)

	------------------------------------------------------------ signing in

	local function drawConnect()
		local ready = Spotify.hasClient()
		SIZES.connect[2] = ready and 188 or 142
		copy.Visible = ready
		fieldBox.Position = at(24, ready and 132 or 86)
		field.PlaceholderText = ready and "Then paste the page link here" or "Paste your Client ID"
		status.Text = not Spotify.available and "This executor can't sign in (no request function)."
			or ready and "Copy, open it in your browser, press Agree" or "From developer.spotify.com/dashboard"
	end

	tap(copy, function()
		if not Spotify.available then return end
		local link = Spotify.loginLink()
		if type(setclipboard) == "function" and pcall(setclipboard, link) then
			copyText.Text = "Copied"
			status.Text = "Agree, then copy the page's link and come back"
			later(1.6, function() copyText.Text = "Copy login link" end)
		else
			field.Text = link
			status.Text = "Copy the link from the box below"
		end
	end)

	field:GetPropertyChangedSignal("Text"):Connect(function()
		local text = string.gsub(field.Text, "%s", "")
		if busy or text == "" or not Spotify.available then return end
		if not Spotify.hasClient() then
			if #text == 32 and string.find(text, "^%w+$") then
				Spotify.setClient(text)
				field.Text = ""
				drawConnect()
				arrange()
			end
			return
		end
		if not string.find(text, "[?&]code=") and not string.find(text, "[?&]error=") then return end
		busy = true
		status.Text = "Signing in"
		task.spawn(function()
			local ok, reason = Spotify.finish(text)
			local code
			if ok then
				code = Spotify.call("GET", "")
				if code == 403 then
					ok, reason = false, "Add this account under User Management first."
					Spotify.signOut()
				end
			end
			if not running then return end
			field.Text = ""
			busy = false
			if ok then
				setSource("spotify")
				pollNow = true
				if mode == "connect" then setMode("player") end
			else
				status.Text = reason
			end
		end)
	end)

	------------------------------------------------------------ library

	local list, listLayer
	local offset = 0
	drawSongs = function(animated)
		if mode ~= "library" then return end
		if list then
			listLayer:drop()
			list:Destroy()
		end
		local songs = Music.songs
		local room = (workspace.CurrentCamera.ViewportSize.Y - 24 - (MARGIN + DOCK_HEIGHT) * rootScale.Scale) / scale.Scale
		local height = math.min(64 + math.max(1, math.min(#songs, 5)) * 50 + 12, math.max(130, room))
		if #songs == 0 then height = 148 end
		if SIZES.library[2] ~= height then
			SIZES.library[2] = height
			arrange()
		end
		count.Text = #songs == 0 and "" or #songs == 1 and "1 song" or #songs .. " songs"
		listLayer = newLayer(groups.library.layer, 1)
		if #songs == 0 then
			list = write(library, not Music.available and "This executor can't play files."
				or Music.busy and "Looking for songs" or "No songs yet. Add MP3s to the music folder on GitHub, or to IsnowHub/music on this device.",
				14, FONT, gray(172), 26, 62, BIG - 52, 66, { Layer = listLayer, TextWrapped = true })
			return
		end
		list = create("ScrollingFrame", {
			Parent = library, Layer = listLayer, BackgroundTransparency = 1, Position = at(0, 60), Size = at(BIG, height - 68), ZIndex = 2,
			CanvasSize = at(0, #songs * 50 + 6), ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
		})
		list.CanvasPosition = Vector2.new(0, offset)
		list:GetPropertyChangedSignal("CanvasPosition"):Connect(function() offset = list.CanvasPosition.Y end)
		for i, song in ipairs(songs) do
			local on = song == track
			local parent = animated and reveal(list, math.min(i, 7) * 0.035, 14) or list
			local target = hit(parent, 14, 2 + (i - 1) * 50, BIG - 28, 46, 16, on and 46 or 24)
			feel(target, function() move(target, "BackgroundColor3", gray(on and 46 or 24), 0.2) end,
				function() move(target, "BackgroundColor3", gray(on and 54 or 36), 0.2) end, 0.97)
			local below = song.artist ~= ""
			write(target, song.name, 14, FONT, TEXT, 16, below and 6 or 0, BIG - 140, below and 18 or 45)
			if below then write(target, song.artist, 12, FONT, gray(160), 16, 24, BIG - 140, 15) end
			write(target, on and (playing and "Playing" or song.file.busy and "Downloading" or "Paused") or song.file.ready and "" or "Online",
				12, FONT, on and playing and YELLOW or gray(140), BIG - 118, 0, 76, 45, RIGHT)
			tap(target, function()
				if song == track and source == "files" and sound.IsLoaded then
					if not playing then setPlaying(true) end
				else
					upcoming = nil
					playSong(song)
				end
				setMode("player")
			end)
		end
	end

	function island.openLibrary()
		setMode("library")
		chips.files(true)
		chips.spotify(false)
		Music.busy = #Music.songs == 0
		drawSongs(true)
		task.spawn(function()
			local before = #Music.songs
			Music.refresh()
			Music.busy = false
			if running and mode == "library" then drawSongs(before == 0) end
		end)
	end

	chip("files", "My music", 16, 86, function() end)
	chip("spotify", "Spotify", 108, 74, function()
		if Spotify.signedIn() then
			setSource("spotify")
			setMode("player")
		else
			drawConnect()
			setMode("connect")
		end
	end)

	------------------------------------------------------------ touch

	local pressed, held
	local function isPress(input)
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	touch.InputBegan:Connect(function(input)
		if not isPress(input) then return end
		local own = {}
		pressed, held = own, false
		if not isBig() then move(press, "Scale", 0.95, 0.2) end
		later(0.36, function()
			if pressed ~= own or isBig() then return end
			held = true
			move(press, "Scale", 1, 0.4, 0.6)
			if source == "spotify" and Spotify.signedIn() or source == "files" and track then
				setMode("player")
				pollNow = source == "spotify"
			else
				island.openLibrary()
			end
		end)
	end)
	touch.InputEnded:Connect(function(input)
		if not isPress(input) then return end
		pressed = nil
		move(press, "Scale", 1, 0.35, 0.6)
	end)
	tap(touch, function()
		if held then
			held = false
		elseif mode == "confirm" then
			return
		elseif mode == "connect" or mode == "library" then
			shrink()
		elseif mode == "player" then
			shrink()
			if hidden then island.toggle() end
		else
			island.toggle()
		end
	end)
	connect(UserInputService.InputBegan, function(input)
		if (mode ~= "player" and mode ~= "library") or not isPress(input) then return end
		for _, shape in ipairs({ body, sub }) do
			local x, y = input.Position.X - shape.AbsolutePosition.X, input.Position.Y - shape.AbsolutePosition.Y
			if x >= 0 and y >= 0 and x <= shape.AbsoluteSize.X and y <= shape.AbsoluteSize.Y then return end
		end
		shrink()
	end)

	function island.volume()
		move(sound, "Volume", settings.Volume, 0.3)
		paintControls()
	end

	function island.signOut()
		Spotify.signOut()
		if source ~= "spotify" then return end
		playing = false
		setTrack(nil)
		paintControls()
		shrink()
		arrange()
	end
end
buildIsland()

---------------------------------------------------------------- your own tabs

local Hub = { Flags = {} }

local function addTab(config)
	if #tabs >= 7 then return error("Isnow Hub: the dock fits three extra tabs", 3) end
	local index = #tabs + 1
	local tab = { icon = config.Icon or "widget-bold", name = config.Title or "Tab", blurb = config.Description, entered = not config.Description }
	local elements, offset = {}, 0
	local w = WIDTH - PAD * 2

	tab.build = function()
		local total = 58
		for _, element in ipairs(elements) do total = total + element.height + 6 end
		local page = newPage(math.min(total + PAD - 6, 400, maxCard()))
		icon(page.root, tab.icon, 20, TEXT, PAD + 5, 19)
		write(page.root, tab.name, 18, BOLD, TEXT, PAD + 34, 17, 300, 24)
		local list = create("ScrollingFrame", {
			Parent = page.root, BackgroundTransparency = 1, Position = at(0, 54), Size = at(WIDTH, page.height - 62),
			CanvasSize = at(0, total - 54 + 4), ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
		})
		local y = 2
		for i, element in ipairs(elements) do
			element.draw(reveal(list, math.min(i, 8) * 0.03, 10), y, page, list)
			y = y + element.height + 6
		end
		list.CanvasPosition = Vector2.new(0, offset)
		list:GetPropertyChangedSignal("CanvasPosition"):Connect(function() offset = list.CanvasPosition.Y end)
		return page
	end

	-- keeps the value, the flag and the callback together
	local function add(c, height, draw)
		local element = { Value = c.Default, height = height }
		local drawn
		element.draw = function(...) drawn = draw(element, ...) end
		function element:Set(value, quiet)
			element.Value = value
			if c.Flag then Hub.Flags[c.Flag] = value end
			if drawn then drawn(value) end
			if c.Callback and not quiet then task.spawn(c.Callback, value) end
		end
		if c.Flag then Hub.Flags[c.Flag] = c.Default end
		table.insert(elements, element)
		if c.Default ~= nil then
			local key = c.Flag or tab.name .. "/" .. tostring(c.Title)
			Config.fields[key] = element
			local saved = Config.pending and Config.pending.tabs[key]
			if saved ~= nil and type(saved) == type(c.Default) then
				element.Value = saved
				if c.Flag then Hub.Flags[c.Flag] = saved end
				task.defer(function() if running then element:Set(saved) end end)
			end
		end
		return element
	end

	local function row(parent, y, title)
		local target = hit(parent, PAD, y, w, 42, 15, 24)
		local rim = stroke(target, 0.93)
		write(target, title or "", 14, MEDIUM, TEXT, 15, 0, w - 170, 41)
		feel(target, function()
			move(target, "BackgroundColor3", gray(24), 0.2)
			fadeBase(rim, "Transparency", 0.93)
		end, function()
			move(target, "BackgroundColor3", gray(34), 0.2)
			fadeBase(rim, "Transparency", 0.84)
		end, 0.985)
		return target
	end

	local function valueText(target, text, inset)
		return write(target, text, 14, REGULAR, SOFT, w - 150 - inset, 0, 150, 41, { TextXAlignment = Enum.TextXAlignment.Right })
	end

	local Tab = {}

	function Tab:Section(text)
		return add({}, 20, function(_, parent, y) write(parent, text, 12, REGULAR, MUTED, PAD + 5, y + 1, w, 18) end)
	end

	function Tab:Button(c)
		return add(c, 42, function(_, parent, y, page)
			local target = row(parent, y, c.Title)
			icon(target, "arrow-right-linear", 15, SOFT, w - 30, 13.5)
			tap(target, function() if c.Callback then task.spawn(c.Callback) end end, page)
		end)
	end

	function Tab:Toggle(c)
		c.Default = c.Default == true
		return add(c, 42, function(element, parent, y, page)
			local target = row(parent, y, c.Title)
			local track = box(target, w - 51, 10, 38, 22, 11, 48)
			local knob = box(track, 3, 3, 16, 16, 8, 170)
			local function paint(on, response)
				response = response or 0.24
				move(track, "BackgroundColor3", gray(on and 236 or 48), response)
				move(knob, "Position", at(on and 19 or 3, 3), response * 1.3, 0.75)
				move(knob, "BackgroundColor3", gray(on and 16 or 170), response)
			end
			paint(element.Value, 0.01)
			tap(target, function() element:Set(not element.Value) end, page)
			return paint
		end)
	end

	function Tab:Slider(c)
		local low, high = c.Min or 0, c.Max or 100
		c.Default = c.Default or low
		return add(c, 42, function(element, parent, y, page, list)
			return slider(parent, y, c.Title, low, high, c.Step or 1, function() return element.Value end,
				function(value) if value ~= element.Value then element:Set(value) end end, page, list)
		end)
	end

	function Tab:Input(c)
		c.Default = c.Default or ""
		return add(c, 42, function(element, parent, y)
			local target = row(parent, y, c.Title)
			local field = create("TextBox", {
				Parent = target, BackgroundTransparency = 1, Position = at(w - 215, 0), Size = at(200, 41), Font = REGULAR,
				TextSize = 14, TextColor3 = TEXT, PlaceholderText = c.Placeholder or "Type here", PlaceholderColor3 = MUTED,
				Text = element.Value, ClearTextOnFocus = false, ClipsDescendants = true, TextXAlignment = Enum.TextXAlignment.Right,
			})
			field.FocusLost:Connect(function() if field.Text ~= element.Value then element:Set(field.Text) end end)
			return function(value) field.Text = value end
		end)
	end

	-- fires only after being held down for the whole time
	function Tab:Hold(c)
		local seconds = c.Seconds or 1.5
		return add(c, 42, function(_, parent, y, page, list)
			local target = row(parent, y, nil)
			local fill = box(target, 0, 0, 30, 42, 15, 255)
			fill.BackgroundColor3 = c.Color or Color3.fromRGB(232, 58, 58)
			setBase(fill, "BackgroundTransparency", 1)
			write(target, c.Title or "Hold", 14, MEDIUM, TEXT, 15, 0, w - 120, 41, { ZIndex = 2 })
			local idle = string.format("Hold %.1f s", seconds)
			local readout = write(target, idle, 14, REGULAR, SOFT, w - 105, 0, 90, 41, { TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2 })
			local holding, start
			local function release(text)
				if not holding then return end
				holding = nil
				readout.Text = text or idle
				move(readout, "TextColor3", SOFT, 0.25)
				move(fill, "Size", at(text and w or 30, 42), 0.35)
				fadeBase(fill, "BackgroundTransparency", 1, text and 0.6 or 0.35)
				if text then later(1.2, function() if not holding and readout.Parent then readout.Text = idle end end) end
			end
			target.InputBegan:Connect(function(input)
				if not page.live or holding then return end
				if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
				local own = {}
				holding, start = own, os.clock()
				local from = list.CanvasPosition.Y
				dragging = { input = input, move = function() end, done = function() if holding == own then release() end end }
				fadeBase(fill, "BackgroundTransparency", 0, 0.12)
				move(readout, "TextColor3", TEXT, 0.15)
				task.spawn(function()
					while running and holding == own do
						local passed = os.clock() - start
						-- scrolling the list or leaving the page lets go
						if not page.live or math.abs(list.CanvasPosition.Y - from) > 4 then return release() end
						if passed >= seconds then
							release("Done")
							if c.Callback then task.spawn(c.Callback) end
							return
						end
						move(fill, "Size", at(30 + (w - 30) * passed / seconds, 42), 0.08, 1)
						readout.Text = string.format("%.1f s", seconds - passed)
						task.wait()
					end
				end)
			end)
		end)
	end

	-- Image: a web address, "rbxassetid://..." or "rbxthumb://..."
	function Tab:ImageCard(c)
		local tall = c.Height or 100
		return add(c, tall + 58, function(_, parent, y, page)
			local card = box(parent, PAD, y, w, tall + 58, 16, 24)
			local source = tostring(c.Image or "")
			if string.sub(source, 1, 3) == "rbx" then
				local picture = create("ImageLabel", {
					Parent = card, BackgroundColor3 = gray(34), Size = at(w, tall + 16), Image = source, ScaleType = Enum.ScaleType.Crop,
				})
				round(picture, 16)
			else
				thumbnail(card, 0, 0, w, tall + 16, 16, source)
			end
			-- squares off the picture's lower corners
			box(card, 0, tall, w, 16, nil, 24).ZIndex = 2
			stroke(card, 0.93)
			local pill = c.Button and math.ceil(measure(c.Button, 14, MEDIUM)) + 30 or 0
			local room = w - 30 - (pill > 0 and pill + 12 or 0)
			write(card, c.Title or "", 15, BOLD, TEXT, 15, tall + (c.Text and 9 or 18), room, 21, { ZIndex = 3 })
			if c.Text then write(card, c.Text, 13, REGULAR, SOFT, 15, tall + 30, room, 17, { ZIndex = 3 }) end
			if c.Button then
				local target = hit(card, w - 14 - pill, tall + 13, pill, 32, 16, 236)
				target.ZIndex = 3
				write(target, c.Button, 14, MEDIUM, gray(16), 0, 0, pill, 31, { TextXAlignment = Enum.TextXAlignment.Center })
				feel(target, function() move(target, "BackgroundColor3", gray(236), 0.2) end, function() move(target, "BackgroundColor3", gray(255), 0.2) end)
				tap(target, function() if c.Callback then task.spawn(c.Callback) end end, page)
			end
		end)
	end

	-- `Get` is read every `Interval` seconds; without it, feed the graph with :Push(value)
	function Tab:Graph(c)
		local points, interval = math.max(4, c.Points or 30), math.max(0.1, c.Interval or 0.3)
		local history, last, low, high = {}, os.clock(), nil, nil
		local redraw
		local function show(value)
			if c.Format then return tostring(c.Format(value)) end
			return string.format("%.0f", value) .. (c.Suffix or "")
		end
		local graph = add(c, 108, function(_, parent, y, page)
			local card = box(parent, PAD, y, w, 108, 16, 24)
			stroke(card, 0.93)
			write(card, c.Title or "", 14, MEDIUM, TEXT, 15, 11, w - 150, 20)
			local readout = write(card, "", 14, MEDIUM, TEXT, w - 135, 11, 120, 20, { TextXAlignment = Enum.TextXAlignment.Right })
			local width, tall = w - 30, 54
			local step = width / (points - 2)
			local window = box(card, 15, 42, width, tall)
			window.ClipsDescendants = true
			local strip = box(window, 0, 0, width + step, tall)
			local lines, columns = {}, {}
			-- thin upright slices instead of rotated lines: Roblox doesn't clip rotated frames in a scrolling list
			local shades = math.max(1, math.floor(step / 3.5 + 0.5))
			local slices = shades * 3
			for i = 1, (points - 1) * slices do
				lines[i] = create("Frame", { Parent = strip, BackgroundColor3 = TEXT, Visible = false, ZIndex = 2 })
			end
			for i = 1, (points - 1) * shades do
				columns[i] = create("Frame", { Parent = strip, BackgroundColor3 = TEXT, Visible = false })
				create("UIGradient", { Parent = columns[i], Rotation = 90, Transparency = NumberSequence.new(0.8, 1) })
			end
			redraw = function()
				if not page.live or #history == 0 then return end
				readout.Text = show(history[#history])
				local first = points - #history
				local function height(value) return 2 + (tall - 5) * (1 - math.clamp((value - low) / (high - low), 0, 1)) end
				for i = 1, points - 1 do
					local a, b = history[i - first], history[i + 1 - first]
					local ya, yb = a and height(a), b and height(b)
					local seen = ya ~= nil and yb ~= nil
					local function curve(t) return ya + (yb - ya) * (1 - math.cos(math.pi * t)) / 2 end
					for k = 1, slices do
						local line = lines[(i - 1) * slices + k]
						line.Visible = seen
						if seen then
							local from, to = curve((k - 1) / slices), curve(k / slices)
							local top, bottom = math.min(from, to) - 1, math.max(from, to) + 1
							line.Position, line.Size = at((i - 1) * step + (k - 1) * step / slices, top), at(step / slices, bottom - top)
						end
					end
					for k = 1, shades do
						local column = columns[(i - 1) * shades + k]
						column.Visible = seen
						if seen then
							local top = math.max(curve((k - 1) / shades), curve(k / shades))
							column.Position, column.Size = at((i - 1) * step + (k - 1) * step / shades, top), at(step / shades, math.max(0, tall - top))
						end
					end
				end
			end
			redraw()
			-- the newest point waits past the right edge and slides in
			task.spawn(function()
				while running and page.live and strip.Parent do
					strip.Position = at(-step * math.clamp((os.clock() - last) / interval, 0, 1), 0)
					task.wait()
				end
			end)
		end)

		function graph:Push(value)
			value = tonumber(value)
			if not value or value ~= value or math.abs(value) == math.huge then return end
			table.insert(history, value)
			if #history > points then table.remove(history, 1) end
			last = os.clock()
			local bottom, top = c.Min, c.Max
			if not bottom or not top then
				local least, most = history[1], history[1]
				for _, one in ipairs(history) do least, most = math.min(least, one), math.max(most, one) end
				-- a nearly flat line stays flat instead of filling the graph with noise
				local span = math.max(most - least, math.abs(most) * 0.3, 1)
				local middle = (least + most) / 2
				bottom, top = bottom or middle - span * 0.6, top or middle + span * 0.6
			end
			if top <= bottom then top = bottom + 1 end
			low = low and low + (bottom - low) * 0.35 or bottom
			high = high and high + (top - high) * 0.35 or top
			if redraw then redraw() end
		end

		if c.Get then
			task.spawn(function()
				while running do
					local ok, value = pcall(c.Get)
					if ok then graph:Push(value) end
					task.wait(interval)
				end
			end)
		end
		return graph
	end

	-- Values: names, or tables with Title, Text and Icon. The value is the picked title.
	function Tab:Choice(c)
		local values, hasIcon, hasText = {}, false, false
		for i, value in ipairs(c.Values or {}) do
			values[i] = type(value) == "table" and value or { Title = tostring(value) }
			hasIcon, hasText = hasIcon or values[i].Icon ~= nil, hasText or values[i].Text ~= nil
		end
		local tall = 42 + (hasIcon and 27 or 0) + (hasText and 16 or 0)
		if c.Default == nil then c.Default = values[1] and values[1].Title or "" end
		local across = #values == 4 and 2 or 3
		local rows, top = math.ceil(#values / across), c.Title and 26 or 0
		return add(c, top + math.max(0, rows * (tall + 8) - 8), function(element, parent, y, page)
			if c.Title then write(parent, c.Title, 14, MEDIUM, TEXT, PAD + 5, y, w, 20) end
			local columns = math.min(across, #values)
			local wide = (w - 8 * (columns - 1)) / math.max(1, columns)
			local cards = {}
			for i, value in ipairs(values) do
				local column, line = (i - 1) % across, math.floor((i - 1) / across)
				local target = hit(parent, PAD + column * (wide + 8), y + top + line * (tall + 8), wide, tall, 15, 24)
				stroke(target, 0.93)
				local below = 11
				local card = { target = target, title = value.Title }
				if hasIcon then
					if value.Icon then card.icon = icon(target, value.Icon, 19, TEXT, 13, 13) end
					below = 38
				end
				card.name = write(target, value.Title, 14, MEDIUM, TEXT, 13, below, wide - 22, 19)
				if value.Text then card.text = write(target, value.Text, 12, REGULAR, SOFT, 13, below + 18, wide - 22, 16) end
				feel(target, function() if element.Value ~= value.Title then move(target, "BackgroundColor3", gray(24), 0.2) end end,
					function() if element.Value ~= value.Title then move(target, "BackgroundColor3", gray(36), 0.2) end end)
				tap(target, function() if element.Value ~= value.Title then element:Set(value.Title) end end, page)
				cards[i] = card
			end
			local function paint(picked, response)
				response = type(response) == "number" and response or 0.26
				for _, card in ipairs(cards) do
					local on = card.title == picked
					move(card.target, "BackgroundColor3", gray(on and 236 or 24), response)
					move(card.name, "TextColor3", gray(on and 16 or 245), response)
					if card.text then move(card.text, "TextColor3", gray(on and 96 or 150), response) end
					if card.icon then move(card.icon, "ImageColor3", gray(on and 16 or 245), response) end
				end
			end
			paint(element.Value, 0.01)
			return paint
		end)
	end

	-- the choices open as their own page, so long lists stay easy to tap
	function Tab:Dropdown(c)
		local values = c.Values or {}
		if c.Default == nil then c.Default = values[1] end
		return add(c, 42, function(element, parent, y, page)
			local target = row(parent, y, c.Title)
			local current = valueText(target, tostring(element.Value or "None"), 36)
			icon(target, "alt-arrow-right-linear", 14, MUTED, w - 28, 14)
			tap(target, function()
				local height = math.min(58 + #values * 48 + PAD - 6, 400, maxCard())
				local picker = newPage(height)
				write(picker.root, c.Title, 18, BOLD, TEXT, PAD + 5, 17, 300, 24)
				local list = create("ScrollingFrame", {
					Parent = picker.root, BackgroundTransparency = 1, Position = at(0, 54), Size = at(WIDTH, height - 62),
					CanvasSize = at(0, #values * 48 + 4), ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
				})
				for i, value in ipairs(values) do
					local choice = row(reveal(list, math.min(i, 8) * 0.03, 10), 2 + (i - 1) * 48, tostring(value))
					if value == element.Value then icon(choice, "check-circle-bold", 18, TEXT, w - 33, 12) end
					tap(choice, function()
						element:Set(value)
						showPage(tab.build(), -34, 0)
					end, picker)
				end
				showPage(picker, 34, 0)
			end, page)
			return function(value) current.Text = tostring(value) end
		end)
	end

	table.insert(tabs, tab)
	buildTab(index)
	tap(tab.button, function() selectTab(index) end)
	layoutTabs(booted and 0.4 or nil)
	drawPins()
	if booted then
		tab.layer:fade(1, 0.3)
		paintTab(index)
	end
	return Tab
end

function Hub:Tab(config) return addTab(config or {}) end
function Hub:Notify(text, seconds) say(tostring(text), seconds or 2.4) end
function Hub:Toggle() island.toggle() end
function Hub:SpotifySignOut() island.signOut() end
function Hub:SaveConfig(name) return Config.write(tostring(name)) end
function Hub:LoadConfig(name) return Config.load(tostring(name)) end
function Hub:Unload() unload() end
env.IsnowHub = Hub

tap(clock, island.toggle)

connect(UserInputService.InputBegan, function(input, processed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if capturing then
		local callback = capturing
		capturing = nil
		callback(input.KeyCode.Name)
	elseif not processed and input.KeyCode.Name == settings.ToggleKey then
		island.toggle()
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
	moveDock(0, 0, WIDTH, DOCK_HEIGHT, 0.5, 0.8)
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
	booted = true
	island.enter()
	for i, tab in ipairs(tabs) do
		task.wait(0.09)
		tab.button.Position = at(tab.center, DOCK_HEIGHT / 2 + 9)
		move(tab.button, "Position", at(tab.center, DOCK_HEIGHT / 2), 0.4, 0.68)
		tab.layer:fade(1, 0.3)
		paintTab(i)
	end
	task.wait(0.1)
	pinsLayer:set(1)
	drawPins()
	avatarLayer:fade(1, 0.4)
end)

return Hub
