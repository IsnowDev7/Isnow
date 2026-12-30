local Isnow = loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/ui-library/src/Hub.lua"))({
	-- SpotifyClientId = "...", -- only needed once, the hub remembers it
	Music = "IsnowDev7/Isnow/ui-library/music", -- owner/repo/branch/folder
})

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer

local Tab = Isnow:Tab({
	Title = "My Hub",
	Icon = "magic-stick-3-bold", -- any name from icones.js.org/collection/solar
	Description = "My own scripts and toggles.",
})

Tab:ImageCard({
	Title = "Just a baseplate",
	Text = "Your own banner goes here",
	Image = "https://raw.githubusercontent.com/IsnowDev7/Isnow/ui-library/assets/banner.png", -- or rbxassetid://...
	Button = "Say hi",
	Callback = function()
		Isnow:Notify("Hi, " .. LocalPlayer.DisplayName, 2)
	end,
})

local Stats = game:GetService("Stats")
Tab:Graph({
	Title = "Ping",
	Suffix = " ms",
	Get = function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end,
})

Tab:Choice({
	Title = "Walk speed",
	Values = {
		{ Title = "Normal", Text = "16", Icon = "user-rounded-bold" },
		{ Title = "Fast", Text = "32", Icon = "bolt-bold" },
		{ Title = "Super", Text = "80", Icon = "star-bold" },
	},
	Default = "Normal",
	Callback = function(choice)
		local speeds = { Normal = 16, Fast = 32, Super = 80 }
		local character = LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then humanoid.WalkSpeed = speeds[choice] end
	end,
})

Tab:Section("World")

local before = { Brightness = Lighting.Brightness, GlobalShadows = Lighting.GlobalShadows }
Tab:Toggle({
	Title = "Full bright",
	Default = false,
	Flag = "FullBright",
	Callback = function(on)
		Lighting.Brightness = on and 3 or before.Brightness
		if on then Lighting.GlobalShadows = false else Lighting.GlobalShadows = before.GlobalShadows end
	end,
})

Tab:Dropdown({
	Title = "Time of day",
	Values = { "Morning", "Noon", "Sunset", "Night" },
	Default = "Noon",
	Callback = function(choice)
		local hours = { Morning = 7, Noon = 12, Sunset = 18, Night = 0 }
		Lighting.ClockTime = hours[choice]
	end,
})

Tab:Slider({
	Title = "Gravity",
	Min = 0, Max = 300, Default = 196,
	Callback = function(value)
		workspace.Gravity = value
	end,
})

Tab:Section("Me")

Tab:Hold({
	Title = "Reset character",
	Seconds = 1.5,
	Callback = function()
		local character = LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then humanoid.Health = 0 end
	end,
})

Tab:Button({
	Title = "How many players",
	Callback = function()
		Isnow:Notify(#Players:GetPlayers() .. " players here", 2.5)
	end,
})

Tab:Section("Island")

Tab:Button({
	Title = "Hide everything",
	Callback = function()
		Isnow:Toggle() -- same as tapping the island
	end,
})
