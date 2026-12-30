local Isnow = loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/ui-library/src/Hub.lua"))()

local Tab = Isnow:Tab({
	Title = "My Hub",
	Icon = "magic-stick-3-bold", -- any name from icones.js.org/collection/solar
	Description = "My own scripts and toggles.",
})

Tab:Section("World")

Tab:Toggle({
	Title = "Full bright",
	Default = false,
	Flag = "FullBright",
	Callback = function(on)
		game.Lighting.Brightness = on and 5 or 2
	end,
})

Tab:Slider({
	Title = "Gravity",
	Min = 0, Max = 300, Default = 196,
	Callback = function(value)
		workspace.Gravity = value
	end,
})

Tab:Dropdown({
	Title = "Time of day",
	Values = { "Morning", "Noon", "Sunset", "Night" },
	Default = "Noon",
	Callback = function(choice)
		local hours = { Morning = 7, Noon = 12, Sunset = 18, Night = 0 }
		game.Lighting.ClockTime = hours[choice]
	end,
})

Tab:Section("Other")

Tab:Input({
	Title = "Nickname",
	Placeholder = "Type a name",
	Callback = function(text)
		Isnow:Notify("Hi, " .. text)
	end,
})

Tab:Button({
	Title = "Say hello",
	Callback = function()
		Isnow:Notify("Hello from my hub!")
	end,
})
