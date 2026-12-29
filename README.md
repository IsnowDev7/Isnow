# Isnow UI Library

A single-file Roblox UI library: black window with a soft glow, background blur, sidebar tabs with
Solar icons, tags, close dialog, drag, resize and touch support.

## Use

```lua
local Isnow = loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/main/src/Isnow.lua"))()
local Window = Isnow:CreateWindow({ Title = "Main" })
local Tab = Window:Tab({ Title = "Player", Icon = "user" })
Tab:Toggle({ Title = "Enabled", Default = false, Flag = "Enabled", Callback = print })
```

See `example.lua` for every element.

## API

| Call | Options |
|---|---|
| `Isnow:CreateWindow` | `Title`, `Size`, `Blur`, `BlurSize`, `ToggleKey`, `OnClose` |
| `Window:Tab` / `Window:Tag` / `Tab:Tag` | `Title`, `Icon`, tags also `Color` |
| `Window:Dialog` | `Title`, `Content`, `Icon`, `Buttons` |
| `Tab:Section` | text |
| `Tab:Button` | `Title`, `Callback` |
| `Tab:Toggle` / `Input` / `Keybind` | `Title`, `Default`, `Flag`, `Callback` |
| `Tab:Slider` | also `Min`, `Max`, `Step` |
| `Tab:Dropdown` | also `Values` |

Values with a `Flag` are stored in `Isnow.Flags`. `RightShift` hides and shows the window.

## Icons

Included: `book`, `eye`, `user`, `settings`, `star`, `warning`, `close`, `minimize`.
Executors with `getcustomasset` download them automatically. In Roblox Studio, upload the PNGs in
`assets/icons` and set `Isnow.Icons.user = "rbxassetid://..."` before creating the window.

Icons from the [Solar set](https://icones.js.org/collection/solar) by 480 Design, licensed
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Some outlines are simplified.
