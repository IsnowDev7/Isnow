local Window = loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/ec323ce5e3c6c994f5bd0c4a240173becb13c25a/XyroUI/XyroUI.lua"))()

local function toast(title, desc, kind)
	Window:Notify({
		Title = title,
		Desc = desc and tostring(desc) or nil,
		Type = kind or "Info",
		Duration = 3,
	})
end

local tier = Window:KeySystem({
	Title = "XYRO Key System",
	Desc = "Demo key: XYRO-FREE",
	Keys = { ["XYRO-FREE"] = "Free", ["XYRO-PREMIUM"] = "Premium", ["XYRO-OWNER"] = "Owner" },
	KeyLink = "https://discord.gg/pj23hdhga",
	OwnerIds = {},
	PremiumIds = {},
	SaveKey = true,
})

local Watermark = Window:CreateWatermark({ Title = "XYRO | " .. tier, ShowStats = true })

local Main = Window:CreateTab({ Title = "Main", Icon = "house", Category = "Menu" })
local Inputs = Window:CreateTab({ Title = "Inputs", Icon = "sliders-horizontal", Category = "Menu" })
local Display = Window:CreateTab({ Title = "Display", Icon = "layout-grid", Category = "Menu" })
local Data = Window:CreateTab({ Title = "Data", Icon = "chart-line", Category = "Menu" })

Window:CreateScriptHub({
	Title = "Script Hub",
	Icon = "library",
	Category = "Hub",
	Provider = "ScriptBlox",
	Scripts = {
		{
			Title = "Hello XYRO",
			Game = "Universal",
			Universal = true,
			Desc = "My own script example",
			Version = "1.0",
			Author = "XYRO",
			Updated = "2026-12-30",
			Script = 'print("Hello from XYRO")',
		},
	},
})

local Settings = Window:CreateTab({ Title = "Settings", Icon = "settings", Category = "Hub" })

local Buttons = Main:CreateSection({ Title = "Buttons", Icon = "mouse-pointer-click" })

Buttons:CreateButton({
	Title = "Normal Button",
	Desc = "Runs only when you tap it",
	Callback = function()
		toast("Button", "Clicked", "Success")
	end,
})

Buttons:CreateButton({
	Title = "Button With Icon",
	Icon = "sparkles",
	Tooltip = "This is a tooltip",
	Callback = function()
		toast("Icon button", "Clicked")
	end,
})

Buttons:CreateButton({
	Title = "Copy Server ID",
	Icon = "server",
	Type = "Copy",
	CopyText = function()
		return game.JobId
	end,
	Callback = function(text)
		print("Copied:", text)
	end,
})

Buttons:CreateButton({
	Title = "Danger Button",
	Desc = "For delete or reset",
	Icon = "trash-2",
	Type = "Danger",
	Callback = function()
		toast("Danger", "Clicked", "Error")
	end,
})

local Toggles = Main:CreateSection({ Title = "Toggles", Icon = "toggle-right" })
local normalFov

local function wideView(on)
	local cam = workspace.CurrentCamera

	if on then
		normalFov = normalFov or cam.FieldOfView
		cam.FieldOfView = 100
	elseif normalFov then
		cam.FieldOfView = normalFov
		normalFov = nil
	end
end

Window:OnDestroy(function()
	wideView(false)
end)

local WideView = Toggles:CreateToggle({
	Title = "Wide View",
	Desc = "Switch style",
	Icon = "eye",
	Default = false,
	Flag = "WideView",
	Callback = wideView,
})

Toggles:CreateToggle({
	Title = "Checkbox",
	Type = "Checkbox",
	Default = true,
	Flag = "Checkbox",
	Callback = function(on)
		print("Checkbox:", on)
	end,
})

Toggles:CreateToggle({
	Title = "Toggle With Keybind",
	Desc = "Press G, or tap the key box to change it",
	Keybind = "G",
	Flag = "KeyToggle",
	Callback = function(on)
		toast("Toggle", on and "On" or "Off")
	end,
})

local Fold = Main:CreateSection({
	Title = "Collapsible Section (tap to open)",
	Collapsible = true,
	Opened = false,
})

Fold:CreateLabel({ Title = "I was hidden inside" })

Fold:CreateToggle({
	Title = "Auto Steal",
	Desc = "Search for this name to test the search",
	Callback = function(on)
		print("Auto Steal:", on)
	end,
})

local Two = Main:CreateSection({ Title = "Two Columns", Columns = 2 })

Two:CreateToggle({
	Title = "Left",
	Callback = function(on)
		print("Left:", on)
	end,
})

Two:CreateToggle({
	Title = "Right",
	Callback = function(on)
		print("Right:", on)
	end,
})

Two:CreateButton({
	Title = "Left Button",
	Callback = function()
		print("Left button")
	end,
})

Two:CreateButton({
	Title = "Right Button",
	Callback = function()
		print("Right button")
	end,
})

local Other = Main:CreateSection({ Title = "Context Menu and Dialogs" })

Other:CreateButton({
	Title = "Hold me / right click me",
	Icon = "menu",
	ContextMenu = {
		{
			Title = "Copy name",
			Icon = "copy",
			Callback = function()
				if setclipboard then
					setclipboard("XYRO")
				end
				toast("Menu", "Name copied", "Success")
			end,
		},
		{
			Title = "Say hello",
			Icon = "message-circle",
			Callback = function()
				toast("Menu", "Hello")
			end,
		},
		{
			Title = "Delete",
			Icon = "trash-2",
			Style = "Danger",
			Callback = function()
				toast("Menu", "Delete tapped", "Error")
			end,
		},
	},
	Callback = function()
		toast("Tip", "Hold the button to open the menu")
	end,
})

Other:CreateDivider({ Title = "Dialogs" })

Other:CreateButton({
	Title = "Yes / No Dialog",
	Callback = function()
		Window:CreateDialog({
			Title = "Are you sure?",
			Desc = "Pick one answer.",
			Type = "Confirm",
			Callback = function(yes)
				toast("Dialog", yes and "Yes" or "No")
			end,
		})
	end,
})

Other:CreateButton({
	Title = "OK Dialog",
	Callback = function()
		Window:CreateDialog({
			Title = "Finished",
			Desc = "This dialog has only one button.",
			Type = "OK",
		})
	end,
})

Other:CreateButton({
	Title = "Input Dialog",
	Callback = function()
		Window:CreateDialog({
			Title = "Your name",
			Desc = "Type something below.",
			Type = "Input",
			Placeholder = "Name",
			Callback = function(text)
				toast("You typed", text)
			end,
		})
	end,
})

local Notes = Main:CreateSection({ Title = "Notifications", Columns = 2 })

for _, kind in ipairs({ "Info", "Success", "Warning", "Error" }) do
	Notes:CreateButton({
		Title = kind,
		Callback = function()
			Window:Notify({
				Title = kind,
				Desc = "This is a " .. string.lower(kind) .. " message",
				Type = kind,
				Duration = 4,
			})
		end,
	})
end

Notes:CreateButton({
	Title = "With Button",
	FullWidth = true,
	Callback = function()
		Window:Notify({
			Title = "Update available",
			Desc = "Do you want to see it?",
			Duration = 8,
			Buttons = {
				{
					Title = "Yes",
					Callback = function()
						toast("Notification", "Yes")
					end,
				},
				{ Title = "Later" },
			},
		})
	end,
})

local Sliders = Inputs:CreateSection({ Title = "Sliders", Icon = "sliders-horizontal" })

Sliders:CreateSlider({
	Title = "Normal Slider",
	Min = 0,
	Max = 100,
	Default = 40,
	Step = 1,
	Suffix = "%",
	Flag = "Slider",
	Callback = function(value)
		print("Slider:", value)
	end,
})

Sliders:CreateSlider({
	Title = "Range Slider",
	Type = "Range",
	Min = 0,
	Max = 500,
	Default = { 100, 350 },
	Step = 10,
	Flag = "Range",
	Callback = function(min, max)
		print("Range:", min, max)
	end,
})

Sliders:CreateSlider({
	Title = "Slider With Input",
	Type = "Input",
	Min = 0,
	Max = 10,
	Default = 2.5,
	Step = 0.1,
	Flag = "SliderInput",
	Callback = function(value)
		print("Input slider:", value)
	end,
})

Sliders:CreateSlider({
	Title = "Transparency",
	Type = "Transparency",
	Default = 0.5,
	Flag = "Alpha",
	Callback = function(value)
		print("Transparency 0-1:", value)
	end,
})

local Drops = Inputs:CreateSection({ Title = "Dropdowns", Icon = "list" })

local Weapon = Drops:CreateDropdown({
	Title = "Weapon",
	Options = { "Sword", "Bow", "Staff" },
	Default = "Sword",
	Flag = "Weapon",
	Callback = function(value)
		print("Weapon:", value)
	end,
})

Drops:CreateDropdown({
	Title = "Multi Select",
	Multi = true,
	Options = { "Common", "Rare", "Epic", "Legendary" },
	Default = { "Rare" },
	Flag = "Rarity",
	Callback = function(list)
		print("Selected:", table.concat(list, ", "))
	end,
})

Drops:CreateDropdown({
	Title = "Searchable",
	Searchable = true,
	Options = { "Apple", "Banana", "Cherry", "Dragonfruit", "Grape", "Lemon", "Mango" },
	Callback = function(value)
		print("Fruit:", value)
	end,
})

Drops:CreateDropdown({
	Title = "Player",
	Desc = "Updates when players join or leave",
	Type = "Player",
	Placeholder = "Pick a player",
	Callback = function(name, plr)
		print("Player:", name, plr)
	end,
})

Drops:CreateButton({
	Title = "Change Weapon List",
	Callback = function()
		Weapon:Refresh({ "Sword", "Bow", "Staff", "Dagger", "Hammer" })
		toast("Dropdown", "2 weapons added", "Success")
	end,
})

local Texts = Inputs:CreateSection({ Title = "Text Inputs", Icon = "keyboard" })

Texts:CreateInput({
	Title = "Text Input",
	Placeholder = "Type here",
	Flag = "Text",
	Callback = function(text)
		print("Text:", text)
	end,
})

Texts:CreateInput({
	Title = "With Submit",
	Type = "Submit",
	ButtonText = "Send",
	ClearOnSubmit = true,
	Callback = function(text)
		toast("Submitted", text)
	end,
})

Texts:CreateInput({
	Title = "Stepper",
	Type = "Stepper",
	Min = 0,
	Max = 20,
	Step = 1,
	Default = 5,
	Flag = "Stepper",
	Callback = function(value)
		print("Stepper:", value)
	end,
})

local Keys = Inputs:CreateSection({ Title = "Keybinds", Icon = "command" })

Keys:CreateKeybind({
	Title = "Toggle Mode",
	Desc = "Press once for on, again for off",
	Default = "F",
	Mode = "Toggle",
	Flag = "KeyA",
	Callback = function(on, key)
		toast("Keybind " .. key, on and "On" or "Off")
	end,
})

Keys:CreateKeybind({
	Title = "Hold Mode",
	Desc = "Works only while held",
	Default = "MouseButton2",
	Mode = "Hold",
	Flag = "KeyB",
	Callback = function(on, key)
		print("Hold:", on, key)
	end,
})

local Colors = Inputs:CreateSection({ Title = "Color Pickers", Icon = "palette" })

Colors:CreateColorPicker({
	Title = "Normal",
	Default = Color3.fromRGB(213, 218, 227),
	Flag = "ColorA",
	Callback = function(color)
		print("Color:", color)
	end,
})

Colors:CreateColorPicker({
	Title = "With Transparency",
	Default = "#2DFF8C",
	Transparency = 0.3,
	Flag = "ColorB",
	Callback = function(color, transparency)
		print("Color:", color, transparency)
	end,
})

Colors:CreateColorPicker({
	Title = "Rainbow",
	Default = "#FF6B70",
	Rainbow = false,
	Desc = "Open it and turn on Rainbow",
	Callback = function(color) end,
})

local Picks = Inputs:CreateSection({ Title = "Radio and Segmented" })

Picks:CreateRadio({
	Title = "Radio Group",
	Options = {
		{ Title = "Low", Icon = "battery-low" },
		{ Title = "Medium", Icon = "battery-medium" },
		{ Title = "High", Icon = "battery-full" },
	},
	Default = "Medium",
	Flag = "Quality",
	Callback = function(value)
		print("Radio:", value)
	end,
})

Picks:CreateSegmented({
	Title = "Segmented Control",
	Options = { "Easy", "Normal", "Hard" },
	Default = "Normal",
	Flag = "Mode",
	Callback = function(value)
		print("Segment:", value)
	end,
})

local Info = Display:CreateSubTab({ Title = "Info", Icon = "info" })
local Media = Display:CreateSubTab({ Title = "Media", Icon = "image" })

local Labels = Info:CreateSection({ Title = "Labels", Columns = 2 })
Labels:CreateLabel({ Title = "Normal label" })
Labels:CreateLabel({ Title = "With icon", Icon = "bell" })
local Status = Labels:CreateLabel({ Title = "Status", Type = "Badge", Status = "Active" })
Labels:CreateLabel({ Title = "Plan", Type = "Badge", Status = "Premium" })
Labels:CreateLabel({ Title = "FPS", Type = "Stats", Stat = "FPS" })
Labels:CreateLabel({ Title = "Ping", Type = "Stats", Stat = "Ping" })

Labels:CreateButton({
	Title = "Change Status",
	FullWidth = true,
	Callback = function()
		Status:Set(Status:Get() == "Active" and "Off" or "Active")
	end,
})

local Paras = Info:CreateSection({ Title = "Paragraphs" })
Paras:CreateParagraph({
	Title = "Normal Paragraph",
	Desc = "A title with a longer description. The box grows by itself when the text needs more lines.",
})

Paras:CreateParagraph({
	Title = "With Image",
	Desc = "The picture is under the text.",
	Image = "rbxthumb://type=GameThumbnail&id=" .. game.GameId .. "&w=768&h=432",
})

Paras:CreateParagraph({
	Title = "With Button",
	Desc = "Up to three buttons fit well.",
	Buttons = {
		{
			Title = "Discord",
			Icon = "link",
			Style = "Silver",
			Callback = function()
				if setclipboard then
					setclipboard("https://discord.gg/pj23hdhga")
				end
				toast("Discord", "Link copied", "Success")
			end,
		},
		{
			Title = "Close",
			Callback = function()
				print("Close")
			end,
		},
	},
})

local Profiles = Info:CreateSection({ Title = "Profile Cards" })
Profiles:CreateProfile({})
Profiles:CreateProfile({ Type = "Stats", Copy = true, CopyValue = "UserId" })

local Images = Media:CreateSection({ Title = "Images", Columns = 2 })

Images:CreateImage({
	Title = "Banner",
	Type = "Banner",
	FullWidth = true,
	Image = "rbxthumb://type=GameThumbnail&id=" .. game.GameId .. "&w=768&h=432",
})

Images:CreateImage({
	Title = "Square",
	Type = "Square",
	Size = 90,
	Image = "rbxthumb://type=GameIcon&id=" .. game.GameId .. "&w=150&h=150",
})

Images:CreateImage({ Title = "Avatar", Type = "Avatar", Size = 90 })
Images:CreateImage({ Title = "Icon", Type = "Icon", Image = "star" })

Images:CreateButton({
	Title = "Hide Background Image",
	Callback = function()
		Window:SetBackground(nil)
	end,
})

local Models = Media:CreateSection({ Title = "3D Viewport" })

Models:CreateViewport({
	Title = "Your Character",
	Desc = "Drag to rotate",
	Height = 170,
	AutoRotate = true,
	Model = function()
		return game:GetService("Players").LocalPlayer.Character
	end,
})

local Bars = Data:CreateSection({ Title = "Progress", Columns = 2 })

local Percent = Bars:CreateProgressBar({
	Title = "Percent",
	Default = 35,
	Callback = function(value)
		print("Progress:", value)
	end,
})

Bars:CreateProgressBar({ Title = "Loading", Type = "Loading" })

Bars:CreateButton({
	Title = "Add 10%",
	FullWidth = true,
	Callback = function()
		Percent:Set((Percent:Get() + 10) % 110)
	end,
})

local Charts = Data:CreateSection({ Title = "Charts" })

local Line = Charts:CreateChart({
	Title = "Line Chart",
	Data = { 12, 18, 15, 24, 21, 30, 26, 34 },
	MaxPoints = 20,
})

Charts:CreateChart({ Title = "Bar Chart", Type = "Bar", Data = { 4, 7, 3, 9, 6, 8, 5 } })

Charts:CreateButton({
	Title = "Add Random Point",
	Callback = function()
		Line:Push(math.random(5, 40))
	end,
})

local Lists = Data:CreateSection({ Title = "Lists and Tables" })

Lists:CreateList({
	Title = "Normal List",
	Items = {
		{ Title = "First item", Desc = "1x", Icon = "package" },
		{ Title = "Second item", Desc = "4x", Icon = "package" },
		"Plain text item",
	},
	Callback = function(item, index)
		print("Item:", index)
	end,
})

Lists:CreateList({
	Title = "Player List",
	Type = "Player",
	Callback = function(name)
		toast("Player", name)
	end,
})

Lists:CreateTable({
	Title = "Table",
	Columns = { "Name", "Level", "Coins" },
	Rows = { { "Sword", 12, "1,200" }, { "Bow", 8, "640" }, { "Staff", 20, "3,900" } },
	Callback = function(row)
		print("Row:", row[1])
	end,
})

local Console = Lists:CreateLog({ Title = "Log Console", MaxLines = 100 })
Console:Add("UI loaded", "Success")
Console:Add("Plan: " .. tier)

Lists:CreateButton({
	Title = "Add Log",
	Callback = function()
		Console:Add("Button tapped", "Warning")
	end,
})

local Codes = Data:CreateSection({ Title = "Code Block" })

Codes:CreateCodeBlock({
	Title = "Example Code",
	Code = 'local name = "XYRO"\nprint("Hello from " .. name)',
	Copy = true,
	Execute = true,
	Callback = function(ok)
		Console:Add(ok and "Code executed" or "Code error", ok and "Success" or "Error")
	end,
})

local Look = Settings:CreateSection({ Title = "Appearance", Icon = "palette" })

Look:CreateSegmented({
	Title = "Theme",
	Options = { "Dark", "Light", "Glass" },
	Default = "Dark",
	Callback = function(name)
		Window:SetTheme(name)
	end,
})

Look:CreateSegmented({
	Title = "Sidebar",
	Options = { "Left", "Topbar", "Mini" },
	Default = "Left",
	Flag = "Sidebar",
	Callback = function(mode)
		Window:SetSidebar(mode)
	end,
})

Look:CreateSegmented({
	Title = "Floating Button",
	Options = { "Logo", "Dynamic Island" },
	Default = "Logo",
	Flag = "Floating",
	Callback = function(kind)
		Window:SetFloatingButton(kind == "Logo" and "Logo" or "Island", { Title = "XYRO" })

		if kind ~= "Logo" then
			task.delay(.3, function()
				Window:IslandMessage({ Title = "Dynamic Island", Desc = "Tap me to open or close the menu" })
			end)
		end
	end,
})

Look:CreateToggle({
	Title = "Fullscreen",
	Callback = function(on)
		Window:SetFullscreen(on)
	end,
})

Look:CreateToggle({
	Title = "Watermark",
	Default = true,
	Flag = "Watermark",
	Callback = function(on)
		Watermark:SetVisible(on)
	end,
})

local Config = Settings:CreateSection({ Title = "Config", Icon = "save" })
local ConfigName = Config:CreateInput({ Title = "Config Name", Placeholder = "My config" })

local ConfigList = Config:CreateDropdown({
	Title = "Saved Configs",
	Options = Window:ListConfigs(),
	Placeholder = "None",
})

local Auto = Config:CreateLabel({
	Title = "Auto Load",
	Type = "Badge",
	Status = Window:GetAutoLoad() or "Off",
})

local function result(ok, err, text)
	if ok then
		toast(text, nil, "Success")
	else
		toast("Config", err, "Error")
	end
end

local Row = Settings:CreateSection({ Columns = 2 })

Row:CreateButton({
	Title = "Save",
	Icon = "save",
	Callback = function()
		local name = ConfigName:Get()
		local ok, err = Window:SaveConfig(name)
		ConfigList:Refresh(Window:ListConfigs())
		if ok then
			ConfigList:Set(name)
		end
		result(ok, err, "Config saved")
	end,
})

Row:CreateButton({
	Title = "Load",
	Icon = "folder-open",
	Callback = function()
		local ok, err = Window:LoadConfig(ConfigList:Get())
		result(ok, err, "Config loaded")
	end,
})

Row:CreateButton({
	Title = "Auto Load",
	Icon = "refresh-cw",
	Callback = function()
		local name = ConfigList:Get()

		if Window:GetAutoLoad() then
			Window:SetAutoLoad(nil)
		elseif name then
			Window:SetAutoLoad(name)
		else
			toast("Config", "Pick a config first", "Warning")
		end

		Auto:Set(Window:GetAutoLoad() or "Off")
	end,
})

Row:CreateButton({
	Title = "Delete",
	Icon = "trash-2",
	Type = "Danger",
	Callback = function()
		local ok, err = Window:DeleteConfig(ConfigList:Get())
		ConfigList:Refresh(Window:ListConfigs())
		ConfigList:Set(nil)
		Auto:Set(Window:GetAutoLoad() or "Off")
		result(ok, err, "Config deleted")
	end,
})

local Api = Settings:CreateSection({ Title = "Element Functions", Columns = 2 })

Api:CreateButton({
	Title = "Lock / Unlock",
	Desc = "Wide View toggle",
	Callback = function()
		if WideView:IsLocked() then
			WideView:Unlock()
		else
			WideView:Lock()
		end

		Window:GoTo(WideView)
	end,
})

Api:CreateButton({
	Title = "Show / Hide",
	Desc = "Wide View toggle",
	Callback = function()
		WideView:SetVisible(not WideView:IsVisible())
		toast("Wide View", WideView:IsVisible() and "Shown" or "Hidden")
	end,
})

Settings:CreateSection({ Title = "Danger Zone" }):CreateButton({
	Title = "Destroy UI",
	Desc = "Removes everything and disconnects all events",
	Icon = "power",
	Type = "Danger",
	Callback = function()
		Window:CreateDialog({
			Title = "Destroy XYRO?",
			Desc = "You will need to execute the script again.",
			Danger = true,
			YesText = "Destroy",
			NoText = "Cancel",
			Callback = function(yes)
				if yes then
					Window:Destroy()
				end
			end,
		})
	end,
})

Main:Open()
Window:LoadAutoConfig()
toast("XYRO loaded", "Plan: " .. tier, "Success")
