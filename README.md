# Isnow

## Isnow Hub

A dock that lives at the bottom of the screen and opens into everything else. It needs an executor with
`game:HttpGet`, `loadstring` and `getcustomasset`.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/main/src/Hub.lua"))()
```

- **Scripts:** browse [ScriptBlox](https://scriptblox.com) by this game, popular or saved, or search as
  you type. Each script shows its image and views, then likes, author and description before you run it.
- **Pins:** tap the heart on a script and it sits in the dock, one tap away.
- **Player:** walk speed, jump power and field of view sliders, and a player list with Watch and Go to.
- **Home:** frame rate, ping, players and the scripts you ran last.
- **Settings:** hide patched scripts, keyless only, background blur, shortcut, storage and unload.
- **Island:** the pill at the top. Tap it to hide the window and the dock, tap again to bring them back.
  Hold it for the music player: your own files, or Spotify. The power button beside it unloads the hub, after asking.

### Your music

Put MP3, OGG, WAV or FLAC files in the [`music`](music) folder of this repo, or in `IsnowHub/music` on your
device. The island lists both. Songs from GitHub are downloaded once, when you first play them. Name a file
`Artist - Title.mp3` to show both.
Extras like `(Official Lyric Video)` are hidden and copies of the same song are listed once. To use another public folder, pass
`Music = "owner/repo/branch/folder"` next to `SpotifyClientId`.

### Spotify

The island shows and controls what plays in your Spotify app. It needs Spotify Premium and an executor with
`request`. Make an app at [developer.spotify.com/dashboard](https://developer.spotify.com/dashboard) with the
redirect URI `http://127.0.0.1:8888/callback` and pass its Client ID once:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/main/src/Hub.lua"))({
	SpotifyClientId = "your client id",
})
```

Hold the island, copy the login link, agree in your browser, then paste the address of the page you land on.
That page doesn't load, and that's expected. The login is kept in `IsnowHub/spotify.json`, so don't share that
file. `getgenv().IsnowHub:SpotifySignOut()` signs out. The Client Secret is never used.

### Your own tabs

Add up to three tabs of your own with `Isnow:Tab({ Title, Icon, Description })`, then `Tab:Section`, `Button`,
`Toggle`, `Slider`, `Dropdown` and `Input`. `Icon` takes any Solar icon name. See `example.lua`.

`RightShift`, the clock and the island all hide or show the hub. `getgenv().IsnowHub.Unload()` removes it and puts your
speed, jump and camera back. Settings, icons and thumbnails are saved in the `IsnowHub` folder of your
executor's workspace. Thumbnails that are not PNG or JPEG are converted through the public proxy
[wsrv.nl](https://wsrv.nl). To load icons from somewhere else, pass
`loadstring(source)({ AssetBase = "https://.../icons/" })`.

## Window library

A single-file Roblox UI library: black window with a soft glow, background blur, sidebar tabs with
Solar icons, tags, close dialog, drag, resize and touch support.

### Use

```lua
local Isnow = loadstring(game:HttpGet("https://raw.githubusercontent.com/IsnowDev7/Isnow/main/src/Isnow.lua"))()
local Window = Isnow:CreateWindow({ Title = "Main" })
local Tab = Window:Tab({ Title = "Player", Icon = "user" })
Tab:Toggle({ Title = "Enabled", Default = false, Flag = "Enabled", Callback = print })
```

See `example-window.lua` for every element.

### API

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

For the window library: `book`, `eye`, `user`, `settings`, `star`, `warning`, `close`, `minimize`.
Executors with `getcustomasset` download them automatically. In Roblox Studio, upload the PNGs in
`assets/icons` and set `Isnow.Icons.user = "rbxassetid://..."` before creating the window.

Icons from the [Solar set](https://icones.js.org/collection/solar) by 480 Design, licensed
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Some outlines are simplified.
