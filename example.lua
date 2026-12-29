local Isnow = loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/main/src/Isnow.lua"))()

local Window = Isnow:CreateWindow({ Title = "Main" })
Window:Tag({ Title = "Premium", Icon = "star" })

local Info = Window:Tab({ Title = "Info", Icon = "book" })
Info:Section("Welcome")
Info:Button({ Title = "Say hello", Callback = function() print("Hello from Isnow") end })

local Visuals = Window:Tab({ Title = "Visuals", Icon = "eye" })
Visuals:Toggle({ Title = "Show effects", Default = true, Flag = "Effects", Callback = print })
Visuals:Dropdown({ Title = "Quality", Values = { "Low", "Medium", "High" }, Default = "High", Callback = print })

local Player = Window:Tab({ Title = "Player", Icon = "user" })
Player:Tag({ Title = "New" })
Player:Slider({ Title = "Volume", Min = 0, Max = 100, Default = 50, Callback = print })
Player:Input({ Title = "Nickname", Callback = print })

local Misc = Window:Tab({ Title = "Misc", Icon = "settings" })
Misc:Keybind({ Title = "Action key", Default = Enum.KeyCode.F, Callback = function() print("pressed") end })
