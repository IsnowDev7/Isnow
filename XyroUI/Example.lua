-- XYRO UI example. Paste this into Delta and press Execute.
local Window=loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/xyro-ui/XyroUI/XyroUI.lua"))()

-- ===== EXAMPLE: BUTTON =====
local Main=Window:CreateTab({Title="Main",Icon="house",Category="Menu"})
local Section=Main:CreateSection({Title="Button"})

-- 1. Normal
local clicks=0
local Normal
Normal=Section:CreateButton({
	Title="Normal Button",
	Desc="Click me, the title will count",
	Callback=function()
		clicks=clicks+1
		Normal:SetTitle("Clicked "..clicks.."x")
	end,
})

-- 2. With Icon (any lucide icon name, or "rbxassetid://ID")
Section:CreateButton({
	Title="Button With Icon",
	Desc="Opens a popup",
	Icon="sparkles",
	Callback=function()
		Window:Popup({title="It works",content="This popup was opened by the button.",options={{text="OK"}}})
	end,
})

-- 3. Copy (CopyText can be text or a function; Callback receives the copied text)
Section:CreateButton({
	Title="Copy Server ID",
	Desc="Copies the ID of this server",
	Icon="server",
	Style="Copy",
	CopyText=function() return game.JobId end,
	Callback=function(copied) print("Copied:",copied) end,
})

-- 4. Danger
Section:CreateButton({
	Title="Reset Counter",
	Desc="Sets the first button back to normal",
	Icon="trash-2",
	Style="Danger",
	Callback=function()
		clicks=0
		Normal:Set({Title="Normal Button",Desc="Click me, the title will count"})
	end,
})

-- 5. Functions that every element has
local Api=Main:CreateSection({Title="Element functions"})
Api:CreateButton({Title="Lock / Unlock",Desc="Lock() and Unlock()",Icon="lock",Callback=function()
	if Normal:Get().Locked then Normal:Unlock() else Normal:Lock() end
end})
Api:CreateButton({Title="Show / Hide",Desc="SetVisible(true / false)",Icon="eye",Callback=function()
	Normal:SetVisible(not Normal:Get().Visible)
end})
Api:CreateButton({Title="Destroy",Desc="Destroy() removes the first button for good",Icon="x",Style="Danger",Callback=function()
	Normal:Destroy()
end})
