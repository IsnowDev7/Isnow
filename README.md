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
- **Profile:** configs with auto load, anti AFK, FPS booster, auto reconnect, and auto execute.
- **Home:** frame rate, ping, players and the scripts you ran last.
- **Settings:** hide patched scripts, keyless only, background blur, shortcut, storage and unload.
- **Island:** the pill at the top. Tap it to hide the window and the dock, tap again to bring them back.
  Hold it for the music player: your own files, or Spotify. The power button beside it unloads the hub, after asking.

### Profile

- **Config:** saves the switches and every value in your own tabs under a name. Values are matched by `Flag`, or by
  tab and title. **Auto load** brings the chosen one back when the hub starts. From code: `Isnow:SaveConfig(name)`
  and `Isnow:LoadConfig(name)`.
- **Auto reconnect:** tries the same server, then any other. It stops after four disconnects within three minutes.
- **Auto execute:** runs your link after a rejoin, a server hop or a teleport. It needs an executor with
  `queue_on_teleport`. Closing Roblox ends it; for that, use your executor's own auto execute folder.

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
`Toggle`, `Slider`, `Dropdown`, `Input` and these. `Icon` takes any Solar icon name. See `example.lua`.

| Call | Options |
|---|---|
| `Tab:Hold` | `Title`, `Seconds`, `Color`, `Callback`: runs only after being held the whole time |
| `Tab:ImageCard` | `Title`, `Text`, `Image` (web address, `rbxassetid://` or `rbxthumb://`), `Height`, `Button`, `Callback` |
| `Tab:Graph` | `Title`, `Get`, `Interval`, `Points`, `Suffix` or `Format`, `Min`, `Max`; or feed it with `:Push(value)` |
| `Tab:Choice` | `Title`, `Values` (names, or `{ Title, Text, Icon }`), `Default`, `Flag`, `Callback` |

`RightShift`, the clock and the island all hide or show the hub. `getgenv().IsnowHub.Unload()` removes it and undoes
the FPS booster. Settings, icons and thumbnails are saved in the `IsnowHub` folder of your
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
