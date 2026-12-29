--!nocheck
-- Isnow UI Library
-- Icons: Solar by 480 Design (CC BY 4.0)

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Library = {
	Flags = {},
	-- Put "rbxassetid://..." values here to use your own uploaded icons.
	Icons = {},
	-- Executors with getcustomasset download any icon not listed above from here.
	AssetBase = "https://raw.githubusercontent.com/IsnowDev7/Isnow/main/assets/icons/",
}

local Theme = {
	Background = Color3.fromRGB(14, 14, 14),
	Panel = Color3.fromRGB(26, 26, 26),
	Element = Color3.fromRGB(38, 38, 38),
	Hover = Color3.fromRGB(48, 48, 48),
	Selected = Color3.fromRGB(35, 35, 35),
	Text = Color3.fromRGB(242, 242, 242),
	SubText = Color3.fromRGB(154, 154, 154),
	Accent = Color3.fromRGB(255, 204, 0),
	OnAccent = Color3.fromRGB(20, 20, 20),
	Danger = Color3.fromRGB(255, 56, 60),
}
Library.Theme = Theme

local FONT, BOLD = Enum.Font.Gotham, Enum.Font.GothamMedium

local function create(class, props, children)
	local object = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for key, value in pairs(props) do
		object[key] = value
	end
	for _, child in ipairs(children or {}) do
		child.Parent = object
	end
	object.Parent = parent
	return object
end

local function corner(radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function padding(x, y)
	return create("UIPadding", {
		PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y),
	})
end

local function list(gap, direction)
	return create("UIListLayout", {
		Padding = UDim.new(0, gap),
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function tween(object, props, duration)
	TweenService:Create(object, TweenInfo.new(duration or 0.15), props):Play()
end

local function label(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or FONT
	props.TextSize = props.TextSize or 13
	props.TextColor3 = props.TextColor3 or Theme.Text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return create("TextLabel", props)
end

local function button(props)
	props.AutoButtonColor = false
	props.BorderSizePixel = 0
	props.Text = props.Text or ""
	props.Font = props.Font or FONT
	props.TextSize = props.TextSize or 13
	props.TextColor3 = props.TextColor3 or Theme.Text
	return create("TextButton", props)
end

local iconCache = {}
local function resolveIcon(name)
	if not name then return "" end
	if string.match(name, "^rbx") then return name end
	if Library.Icons[name] then return Library.Icons[name] end
	if iconCache[name] then return iconCache[name] end
	local ok, result = pcall(function()
		if not isfolder("IsnowUI") then makefolder("IsnowUI") end
		local path = "IsnowUI/" .. name .. ".png"
		if not isfile(path) then
			writefile(path, game:HttpGet(Library.AssetBase .. name .. ".png"))
		end
		return getcustomasset(path)
	end)
	if ok then
		iconCache[name] = result
		return result
	end
	return ""
end

local function icon(name, size, color, props)
	props = props or {}
	props.BackgroundTransparency = 1
	props.Size = UDim2.fromOffset(size, size)
	props.Image = resolveIcon(name)
	props.ImageColor3 = color
	return create("ImageLabel", props)
end

local function guiParent()
	local ok, hidden = pcall(function() return gethui() end)
	if ok and hidden then return hidden end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function makeTag(parent, options)
	local color = options.Color or Theme.Accent
	local tag = create("Frame", {
		Parent = parent, BackgroundColor3 = color, BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20),
		LayoutOrder = options.Order or 10,
	}, { corner(10), padding(8, 0), list(4, Enum.FillDirection.Horizontal) })
	tag:FindFirstChildOfClass("UIListLayout").VerticalAlignment = Enum.VerticalAlignment.Center
	if options.Icon then
		icon(options.Icon, 12, Theme.OnAccent, { Parent = tag, LayoutOrder = 1 })
	end
	local text = label({
		Parent = tag, LayoutOrder = 2, Text = options.Title or "Tag", Font = BOLD, TextSize = 11,
		TextColor3 = Theme.OnAccent, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
	})
	return {
		SetTitle = function(_, value) text.Text = value end,
		Destroy = function() tag:Destroy() end,
		Frame = tag,
	}
end

function Library:CreateWindow(options)
	options = options or {}
	local width = options.Size and options.Size.X.Offset or 560
	local height = options.Size and options.Size.Y.Offset or 370
	local minWidth, minHeight = 420, 260

	local parent = guiParent()
	local old = parent:FindFirstChild("IsnowUI")
	if old then old:Destroy() end

	local gui = create("ScreenGui", {
		Name = "IsnowUI", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 100, Parent = parent,
	})

	local connections = {}
	local function connect(signal, callback)
		local connection = signal:Connect(callback)
		table.insert(connections, connection)
		return connection
	end

	local oldBlur = Lighting:FindFirstChild("IsnowBlur")
	if oldBlur then oldBlur:Destroy() end
	local blur
	if options.Blur ~= false then
		blur = create("BlurEffect", { Name = "IsnowBlur", Size = options.BlurSize or 14, Parent = Lighting })
	end

	-- shrink to fit small screens
	local viewport = workspace.CurrentCamera.ViewportSize
	local scale = math.min(1, (viewport.X - 32) / width, (viewport.Y - 64) / height)

	local holder = create("Frame", {
		Parent = gui, BackgroundTransparency = 1, Size = UDim2.fromOffset(width, height),
		Position = UDim2.new(0.5, -width * scale / 2, 0.5, -height * scale / 2),
	}, { create("UIScale", { Scale = scale }) })

	-- soft black glow built from stacked frames, no image asset needed
	for i = 1, 10 do
		create("Frame", {
			Parent = holder, ZIndex = 0, BorderSizePixel = 0,
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.9,
			Position = UDim2.fromOffset(-i * 2, -i * 2), Size = UDim2.new(1, i * 4, 1, i * 4),
		}, { corner(14 + i * 2) })
	end

	local main = create("Frame", {
		Parent = holder, ZIndex = 1, Size = UDim2.fromScale(1, 1), Active = true,
		BackgroundColor3 = Theme.Background, BorderSizePixel = 0,
	}, { corner(14) })

	local titleBar = create("Frame", {
		Parent = main, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), Active = true,
	})
	local titleRow = create("Frame", {
		Parent = titleBar, BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -96, 1, 0),
	}, { list(8, Enum.FillDirection.Horizontal) })
	titleRow.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	label({
		Parent = titleRow, LayoutOrder = 1, Text = options.Title or "Main", Font = BOLD, TextSize = 15,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
	})

	local function titleButton(name, offset)
		local hit = button({
			Parent = titleBar, BackgroundTransparency = 1,
			Position = UDim2.new(1, offset, 0, 8), Size = UDim2.fromOffset(30, 30),
		})
		icon(name, 17, Theme.SubText, { Parent = hit, Position = UDim2.fromOffset(7, 7) })
		return hit
	end
	local minimizeButton = titleButton("minimize", -72)
	local closeButton = titleButton("close", -38)

	local sidebar = create("ScrollingFrame", {
		Parent = main, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0,
		Position = UDim2.fromOffset(8, 48), Size = UDim2.new(0, 144, 1, -58),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, { list(4) })

	local panel = create("Frame", {
		Parent = main, BackgroundColor3 = Theme.Panel, BorderSizePixel = 0,
		Position = UDim2.fromOffset(160, 46), Size = UDim2.new(1, -170, 1, -56),
	}, { corner(12) })

	local openButton = button({
		Parent = gui, Visible = false, BackgroundColor3 = Theme.Accent, TextColor3 = Theme.OnAccent,
		Text = "Open " .. (options.Title or "Main"), Font = BOLD,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 48),
		Size = UDim2.fromOffset(130, 34),
	})
	corner(17).Parent = openButton

	local Window = { Gui = gui, Tabs = {} }
	local selected

	local function setVisible(visible)
		holder.Visible = visible
		openButton.Visible = not visible
		if blur then blur.Enabled = visible end
	end
	Window.SetVisible = function(_, visible) setVisible(visible) end

	function Window:Destroy()
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		if blur then blur:Destroy() end
		gui:Destroy()
		if options.OnClose then task.spawn(options.OnClose) end
	end

	-- drag and resize (mouse and touch)
	local active -- { input, move, finish }
	local function startDrag(input, move, finish)
		if active then return end
		active = { input = input, move = move, finish = finish }
	end
	connect(UserInputService.InputChanged, function(input)
		if not active then return end
		if input == active.input or input.UserInputType == Enum.UserInputType.MouseMovement then
			active.move(input.Position)
		end
	end)
	connect(UserInputService.InputEnded, function(input)
		if not active then return end
		if input == active.input or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if active.finish then active.finish() end
			active = nil
		end
	end)

	connect(titleBar.InputBegan, function(input)
		if not isPress(input) then return end
		local from, origin = input.Position, holder.Position
		startDrag(input, function(position)
			local delta = position - from
			holder.Position = UDim2.new(origin.X.Scale, origin.X.Offset + delta.X,
				origin.Y.Scale, origin.Y.Offset + delta.Y)
		end)
	end)

	local grip = button({
		Parent = main, BackgroundTransparency = 1, Text = "◢", TextColor3 = Theme.SubText, TextSize = 10,
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(22, 22),
		ZIndex = 5,
	})
	connect(grip.InputBegan, function(input)
		if not isPress(input) then return end
		local from, origin = input.Position, holder.Size
		startDrag(input, function(position)
			local delta = (position - from) / scale
			holder.Size = UDim2.fromOffset(
				math.max(minWidth, origin.X.Offset + delta.X),
				math.max(minHeight, origin.Y.Offset + delta.Y))
		end)
	end)

	function Window:Dialog(config)
		if main:FindFirstChild("Dialog") then return end
		local overlay = button({
			Parent = main, Name = "Dialog", ZIndex = 10, Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35,
		})
		corner(14).Parent = overlay
		local card = create("Frame", {
			Parent = overlay, Active = true, BackgroundColor3 = Color3.fromRGB(15, 15, 15), BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y,
		}, { corner(30), padding(16, 16), list(10) })
		local header = create("Frame", {
			Parent = card, LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24),
		})
		icon(config.Icon or "warning", 22, Theme.Danger, { Parent = header, Position = UDim2.fromOffset(2, 1) })
		label({
			Parent = header, Text = config.Title or "Dialog", Font = BOLD, TextSize = 17,
			Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -34, 1, 0),
		})
		label({
			Parent = card, LayoutOrder = 2, Text = config.Content or "", TextColor3 = Theme.SubText,
			TextSize = 14, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 18),
		})
		local row = create("Frame", {
			Parent = card, LayoutOrder = 3, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38),
		}, { list(8, Enum.FillDirection.Horizontal) })
		local buttons = config.Buttons or { { Title = "OK" } }
		for i, info in ipairs(buttons) do
			local choice = button({
				Parent = row, LayoutOrder = i, Text = info.Title, TextSize = 15,
				BackgroundColor3 = info.Primary and Theme.Danger or Theme.Element,
				Size = UDim2.new(1 / #buttons, -8 * (#buttons - 1) / #buttons, 1, 0),
			})
			corner(19).Parent = choice
			connect(choice.Activated, function()
				overlay:Destroy()
				if info.Callback then task.spawn(info.Callback) end
			end)
		end
	end

	connect(closeButton.Activated, function()
		Window:Dialog({
			Title = "Close Window ?",
			Content = "This action cannot be canceled.",
			Buttons = {
				{ Title = "Yes", Primary = true, Callback = function() Window:Destroy() end },
				{ Title = "No" },
			},
		})
	end)
	connect(minimizeButton.Activated, function() setVisible(false) end)
	connect(openButton.Activated, function() setVisible(true) end)
	connect(UserInputService.InputBegan, function(input, processed)
		if not processed and input.KeyCode == (options.ToggleKey or Enum.KeyCode.RightShift) then
			setVisible(not holder.Visible)
		end
	end)

	function Window:Tag(config)
		return makeTag(titleRow, config)
	end

	function Window:Tab(config)
		local tabButton = button({
			Parent = sidebar, BackgroundColor3 = Theme.Selected, BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 34), LayoutOrder = #self.Tabs + 1,
		})
		corner(17).Parent = tabButton
		icon(config.Icon, 18, Theme.Accent, { Parent = tabButton, Position = UDim2.fromOffset(12, 8) })
		local name = label({
			Parent = tabButton, Text = config.Title or "Tab", TextColor3 = Theme.SubText,
			Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -42, 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})

		local page = create("ScrollingFrame", {
			Parent = panel, Visible = false, BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1), ScrollBarThickness = 2, CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		}, { padding(10, 10), list(6) })

		local Tab = {}
		local count = 0

		local function select()
			if selected then
				selected.page.Visible = false
				selected.name.TextColor3 = Theme.SubText
				tween(selected.button, { BackgroundTransparency = 1 })
			end
			selected = { page = page, name = name, button = tabButton }
			page.Visible = true
			name.TextColor3 = Theme.Text
			tween(tabButton, { BackgroundTransparency = 0 })
		end
		connect(tabButton.Activated, select)
		Tab.Select = select

		function Tab:Tag(tagConfig)
			local tag = makeTag(tabButton, tagConfig)
			tag.Frame.AnchorPoint = Vector2.new(1, 0.5)
			tag.Frame.Position = UDim2.new(1, -8, 0.5, 0)
			name.Size = UDim2.new(1, -90, 1, 0)
			return tag
		end

		local function row(h)
			count += 1
			local frame = button({
				Parent = page, LayoutOrder = count, BackgroundColor3 = Theme.Element,
				Size = UDim2.new(1, 0, 0, h or 36),
			})
			corner(9).Parent = frame
			return frame
		end

		local function title(frame, text, rightSpace)
			return label({
				Parent = frame, Text = text or "", Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -(rightSpace or 24), 0, 36), TextTruncate = Enum.TextTruncate.AtEnd,
			})
		end

		-- shared flag + callback plumbing
		local function finish(element, c, value)
			element.Value = value
			if c.Flag then Library.Flags[c.Flag] = value end
			if c.Callback then task.spawn(c.Callback, value) end
		end

		function Tab:Section(text)
			count += 1
			return label({
				Parent = page, LayoutOrder = count, Text = text, Font = BOLD, TextColor3 = Theme.SubText,
				TextSize = 12, Size = UDim2.new(1, 0, 0, 22),
			})
		end

		function Tab:Button(c)
			local frame = row()
			title(frame, c.Title)
			connect(frame.Activated, function()
				frame.BackgroundColor3 = Theme.Hover
				tween(frame, { BackgroundColor3 = Theme.Element }, 0.3)
				if c.Callback then task.spawn(c.Callback) end
			end)
			return frame
		end

		function Tab:Toggle(c)
			local frame = row()
			title(frame, c.Title, 70)
			local track = create("Frame", {
				Parent = frame, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(34, 18),
			}, { corner(9) })
			local knob = create("Frame", {
				Parent = track, BorderSizePixel = 0, Size = UDim2.fromOffset(14, 14),
			}, { corner(7) })
			local element = {}
			local function paint(value)
				tween(track, { BackgroundColor3 = value and Theme.Accent or Theme.Hover })
				tween(knob, {
					Position = UDim2.fromOffset(value and 18 or 2, 2),
					BackgroundColor3 = value and Theme.OnAccent or Theme.SubText,
				})
			end
			function element:Set(value)
				value = value and true or false
				paint(value)
				finish(element, c, value)
			end
			connect(frame.Activated, function() element:Set(not element.Value) end)
			element:Set(c.Default)
			return element
		end

		function Tab:Slider(c)
			local low, high, step = c.Min or 0, c.Max or 100, c.Step or 1
			local frame = row(48)
			title(frame, c.Title, 80).Size = UDim2.new(1, -80, 0, 28)
			local readout = label({
				Parent = frame, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -72, 0, 0), Size = UDim2.fromOffset(60, 28),
			})
			local bar = create("Frame", {
				Parent = frame, BackgroundColor3 = Theme.Hover, BorderSizePixel = 0,
				Position = UDim2.new(0, 12, 0, 33), Size = UDim2.new(1, -24, 0, 5),
			}, { corner(3) })
			local fill = create("Frame", {
				Parent = bar, BackgroundColor3 = Theme.Accent, BorderSizePixel = 0,
			}, { corner(3) })
			local element = {}
			function element:Set(value)
				value = math.clamp(low + math.floor((value - low) / step + 0.5) * step, low, high)
				value = math.floor(value * 1000 + 0.5) / 1000
				fill.Size = UDim2.fromScale(high > low and (value - low) / (high - low) or 0, 1)
				readout.Text = tostring(value)
				if value ~= element.Value then finish(element, c, value) end
			end
			connect(frame.InputBegan, function(input)
				if not isPress(input) then return end
				local function move(position)
					local alpha = math.clamp((position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
					element:Set(low + (high - low) * alpha)
				end
				page.ScrollingEnabled = false
				startDrag(input, move, function() page.ScrollingEnabled = true end)
				move(input.Position)
			end)
			element:Set(c.Default or low)
			return element
		end

		function Tab:Dropdown(c)
			local values = c.Values or {}
			local frame = row()
			frame.ClipsDescendants = true
			title(frame, c.Title, 150)
			local current = label({
				Parent = frame, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -142, 0, 0), Size = UDim2.fromOffset(130, 36),
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			local options_ = create("Frame", {
				Parent = frame, BackgroundTransparency = 1, Visible = false,
				Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 0, #values * 30),
			}, { list(2) })
			local element = {}
			local function setOpen(open)
				options_.Visible = open
				frame.Size = UDim2.new(1, 0, 0, open and (42 + #values * 30) or 36)
			end
			function element:Set(value)
				current.Text = value == nil and "None" or tostring(value)
				finish(element, c, value)
			end
			for i, value in ipairs(values) do
				local choice = button({
					Parent = options_, LayoutOrder = i, Text = tostring(value), BackgroundColor3 = Theme.Hover,
					Size = UDim2.new(1, 0, 0, 28),
				})
				corner(7).Parent = choice
				connect(choice.Activated, function()
					element:Set(value)
					setOpen(false)
				end)
			end
			connect(frame.Activated, function() setOpen(not options_.Visible) end)
			element:Set(c.Default or values[1])
			return element
		end

		function Tab:Input(c)
			local frame = row()
			title(frame, c.Title, 170)
			local box = create("TextBox", {
				Parent = frame, BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, ClearTextOnFocus = false,
				Font = FONT, TextSize = 12, TextColor3 = Theme.Text, PlaceholderText = c.Placeholder or "Type...",
				Text = "", ClipsDescendants = true,
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(140, 26),
			}, { corner(7), padding(8, 0) })
			local element = {}
			function element:Set(value)
				box.Text = tostring(value)
				finish(element, c, box.Text)
			end
			connect(box.FocusLost, function() element:Set(box.Text) end)
			if c.Default then element:Set(c.Default) end
			return element
		end

		function Tab:Keybind(c)
			local frame = row()
			title(frame, c.Title, 110)
			local key = label({
				Parent = frame, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -102, 0, 0), Size = UDim2.fromOffset(90, 36),
			})
			local element = { Value = c.Default }
			local listening = false
			local function paint()
				key.Text = element.Value and element.Value.Name or "None"
			end
			function element:Set(value)
				element.Value = value
				if c.Flag then Library.Flags[c.Flag] = value end
				paint()
			end
			connect(frame.Activated, function()
				listening = true
				key.Text = "..."
			end)
			connect(UserInputService.InputBegan, function(input, processed)
				if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
				if listening then
					listening = false
					element:Set(input.KeyCode)
				elseif not processed and input.KeyCode == element.Value and c.Callback then
					task.spawn(c.Callback, element.Value)
				end
			end)
			element:Set(c.Default)
			return element
		end

		table.insert(self.Tabs, Tab)
		if #self.Tabs == 1 then select() end
		return Tab
	end

	return Window
end

return Library
