# VoxHack on Steam: the kit

What's ready, what only you can do, and in which order. The store page text
is in [STORE_PAGE.md](STORE_PAGE.md). Valve's rules below were read on
2026-12-27 from partner.steamgames.com/doc.

**The plan:** US$4.99 on Steam; the same game stays free on GitHub.

## 0. Decide first (blockers)

- **Not Early Access.** Valve: "The Early Access price of your game should be
  no higher than that offered on any other service or website." Free on
  GitHub and itch.io, a paid Early Access release would break that. The rule
  is in the Early Access rules only (none like it is in the pricing pages),
  so VoxHack goes out as a normal release, and the store page says plainly
  that it's still being worked on. (Read the Steam Distribution Agreement for
  a price clause when you sign it: it isn't public.) A released game can't go
  back to Early Access.
- **No link in the store text.** Valve allows no links to other websites in
  the descriptions or pictures, not even an address written out. The project's
  site goes in the **website field** (Store Page Editor > Basic Info):
  https://mreveryday98.github.io/VoxHack/ - it has the free download and links
  GitHub. The game's own README.txt links GitHub too.
- **Steam achievements through a separate program.** Valve: copyleft licences (it names the
  GPL) are "problematic" with its Steamworks SDK, and an application with
  third-party open-source code that's incompatible with it must not be
  distributed on Steam. NetHack's licence is copyleft. So the game has no
  Steam code: a small program of its own ([helper](helper/README.md), MIT
  licence) loads Valve's `steam_api64.dll`, and the game only writes it text
  lines. That lowers the risk, it doesn't end it (NetHack's licence says
  nothing about programs shipped together). `"steamworks": false` in
  [steam.json](steam.json) leaves both out; everything else on Steam works
  without them.
- **100 achievements at most** on Steam until the game sells enough; VoxHack
  has 159. [achievements.txt](achievements.txt) is the chosen 100: edit it
  before setting them up. The others stay in the game, and once Steam allows
  more, players get those they've already earned.
- **SAM, the voice.** Its code has no licence (CREDITS.md). The risk was
  accepted for the free release; selling it is a bigger one, and on Steam you
  warrant that you have the rights to everything in the game.
- **Two recordings with no known licence** (CREDITS.md): the Dies Irae on the
  Astral Plane and the three thunder sounds. Replace them before selling.
- **The name "NetHack".** The licence covers the code, not the name. The
  store page says "based on NetHack" and "not an official NetHack release".
  (Telling the NetHack DevTeam would be a courtesy, not something the licence
  asks: decided against, 2026-12-27.)
- **Keep proof of your music and sound licences** (the royalty-free and
  CC0 sources in CREDITS.md). Valve can ask for it.

Selling it is allowed: NetHack's licence lets you charge for handing over a
copy, but whoever buys it may share it on freely, and the complete source has
to come with it (it does: `source/` in the build).

## 1. Steamworks account (you; once)

1. Sign up at https://partner.steamgames.com/ (Steam Direct).
2. Fill in the company or personal info, the **tax interview** and **bank
   details**, and verify your identity.
3. Pay the **Steam Direct fee** (US$100 per game; paid back once the game
   makes US$1,000).
4. New developers wait **21 days** after paying before they can release.
   Use the time for the store page and builds.

The app gets an **App ID**; under App Admin > SteamPipe > Depots, add a
**depot** (Windows, 64-bit, all languages). Put both ids in
[steam.json](steam.json).

## 2. Settings in App Admin (you)

**Installation > General: launch option**

| Field | Value |
|---|---|
| Executable | `engine\bin\luanti.exe` |
| Arguments | `--go --world worlds\nethack --name player --password ""` |
| Working directory | `engine` |
| Operating system | Windows, 64-bit only |
| Launch type | Launch (default) |

**Steam Cloud (Auto-Cloud)**, so saves survive a reinstall or a new PC.
Without it, uninstalling deletes the save (it's inside the install folder):

| Root | Subdirectory | Pattern | Recursive |
|---|---|---|---|
| `GameInstall` | `engine/worlds/nethack` | `*` | yes |
| `GameInstall` | `engine` | `minetest.conf` | no |
| `WinAppDataRoaming` | `NetHackVoxel` | `achievements.json` | no |

Byte quota: 200 MB, number of files: 2000.

**Depot: no redistributables needed** (every DLL ships with the game).

## 2b. Achievements and rich presence (only with `"steamworks": true`)

- **Stats & Achievements > Achievements:** add each one in
  `dist/steam/achievements/ACHIEVEMENTS.md`. The **API name must be exactly
  its id** (the game unlocks it by that name); the icons are `<id>.jpg` and
  `<id>_locked.jpg` beside it. "Hidden" marks a suggestion only. Publish.
  Achievements players already had in the itch build are sent to Steam the
  first time the Steam build starts.
- **Stats & Achievements > Rich Presence:** upload
  `dist/steam/rich_presence.vdf` (English). Friends then see "Alex the
  Aspirant, Dlvl 4 (Gnomish Mines)", or "At the title screen".
- Testing before the app exists: put a `steam_appid.txt` containing `480`
  (Valve's test app, Spacewar) in `dist/steam/content/engine` and start
  `bin\luanti.exe` with `engine` as the working folder and Steam running. You show as
  playing Spacewar meanwhile; its achievements aren't ours, so each
  is answered "unknown" - debug.txt says "[nhv] Steam: started, app 480".
  `py -3 -I tools/test_steam_helper.py` tests the helper against a stand-in
  for Steam.

## 3. The build (me, then you upload)

```bash
py -3 -I tools/make_steam.py --desc "v0.22.1"
```

This makes `dist/steam/content` (the game as a Steam install holds it) and
`dist/steam/scripts` (the SteamPipe scripts, with the ids from steam.json).
It differs from the zip release:
- no shortcut maker and no Play launcher (Steam starts the game);
- the game's default settings are in `engine\nhv_defaults.conf`, not
  `minetest.conf`: that file is the player's own settings, and Steam would
  put a shipped one back on every "Verify integrity of game files". (This
  needs the engine built after 2026-10-21; the script checks.)
- the title doesn't check GitHub for a newer version: Steam updates the game.

It also makes `dist/steam/upload.bat`, which asks for your Steam login and
uploads with the SDK's own steamcmd (it asks for your Steam Guard code the
first time). Uploading with the SDK's tool puts none of the SDK in the game.

With `"steamworks": true` (as it is) it also ships the Steam helper and the
SDK's `steam_api64.dll` in `engine/bin/steam`, for Steam achievements and rich
presence, and makes
`dist/steam/achievements/` (the chosen 100, each with its two 256x256 icons) and
`dist/steam/rich_presence.vdf`, to set up in Steamworks (section 2b).

The build also holds the game's complete source, `source/VoxHack-source.zip`
(this repository and its NetHack and Luanti submodules, as committed): sold,
NetHack's licence requires the source to come with the game, not just a
link to it. Commit everything before building, or the zip won't match. The
NetHack and Luanti files changed for VoxHack say so there, with the dates, as
both licences ask (`VOXHACK-CHANGES.txt` lists them).

Upload: run `dist\steam\upload.bat`.

Then in Steamworks > SteamPipe > Builds, set the new build live on the
`default` branch (or a `beta` branch first, to try it through Steam).

## 4. Store page (you paste; text in STORE_PAGE.md)

- Store page: descriptions, tags, system requirements, content survey, and
  the **AI section** (what players see or hear that AI made; a draft answer is
  in STORE_PAGE.md - check it, the statement is yours).
- **Price:** US$4.99, with Steam's suggested prices for other currencies.
- Art, in `dist/steam-art` (only the game's art and name on capsules: no
  quotes, awards or prices):

| Asset | Size | File | State |
|---|---|---|---|
| Header capsule | 920 x 430 | `header_capsule_920x430.png` | ready |
| Small capsule | 462 x 174 | `small_capsule_462x174.png` | ready |
| Main capsule | 1232 x 706 | `main_capsule_1232x706.png` | ready |
| Vertical capsule | 748 x 896 | `vertical_capsule_748x896.png` | ready |
| Library capsule | 600 x 900 | `library_capsule_600x900.png` | ready |
| Library header | 920 x 430 | `library_header_920x430.png` | ready |
| Library hero (no text) | 3840 x 1240 | `library_hero_3840x1240.png` | ready |
| Library logo (transparent) | 1280 x 720 | `library_logo_1280x720.png` | ready |
| App icon | 184 x 184 JPG | `community_icon_184x184.jpg` | ready |
| Shortcut icon | 256 x 256 PNG | `shortcut_icon_256x256.png` | ready |
| Screenshots (at least 5) | 1920 x 1080 | `screenshots/` | the right size, but **retake them**: old versions, and test characters show in some |
| Trailer | 1080p mp4 | - | **to make** |

- Submit the store page for review at least 7 business days before you want it
  up (a review takes 1 to 5 days), then mark it **Coming Soon**: it must be
  public for at least **2 weeks** before release.
- Submit the build for review too, then release.

## 5. Each update after that

1. `py -3 -I tools/make_steam.py --desc "vX.Y.Z"`
2. `dist\steam\upload.bat`;
3. set the build live in Steamworks;
4. post the CHANGELOG section as a Steam news/update post (the itch devlog
   text works too).
