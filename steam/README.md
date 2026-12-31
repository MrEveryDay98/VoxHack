# VoxHack on Steam: the kit

What's ready, what only you can do, and in which order. The store page text
is in [STORE_PAGE.md](STORE_PAGE.md). Valve's rules below were read on
2026-12-27 from partner.steamgames.com/doc.

**The plan** (2026-12-31): VoxHack 1.0, US$4.99 on Steam, a normal release; the same game
stays free on GitHub and itch.io.

## 0. Decide first (blockers)

- **Not Early Access.** Valve: an Early Access game may cost no more on Steam
  than on any other service or website, and VoxHack is free elsewhere. The
  rule is in the Early Access pages only (none like it was found in the
  pricing or release pages), so it goes out as 1.0, and the store page says
  plainly to expect bugs. (Read the Steam Distribution Agreement for a price
  clause: it isn't public.) Once released there's no going back to Early Access.
- **The app was set up free, in Early Access: change both** before the store
  page goes to review (section 4). Valve's pages don't say how an unreleased
  app goes from free to paid; if Steamworks offers no price to set, ask
  through the partner support form.
- **Selling NetHack.** Its licence lets you charge "for the physical act of
  transferring a copy"; the game stays licensed to everyone at no charge, so
  a buyer may share it on freely, and the complete source has to come with it
  (it does: `source/` in the build). The remaining risk is accepted
  (2026-12-31).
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
- **100 achievements at most** on Steam at first (until the game reaches Valve's
  threshold for "Profile Features"); VoxHack has 159. [achievements.txt](achievements.txt) is the chosen 100: edit it
  before setting them up. The others stay in the game, and once Steam allows
  more, players get those they've already earned.
- **The name "NetHack".** The licence covers the code, not the name. The
  store page says "based on NetHack" and "not an official NetHack release".
  (Telling the NetHack DevTeam would be a courtesy, not something the licence
  asks: decided against, 2026-12-27.)
- **Keep proof of your music and sound licences** (the royalty-free and
  CC0 sources in CREDITS.md). Valve can ask for it.

The build comes with its complete source (`source/`), so NetHack's licence is
met whether or not Steam counts as commercial.

## 1. Steamworks account (you; once)

1. Sign up at https://partner.steamgames.com/ (Steam Direct).
2. Fill in the company or personal info, the **tax interview** and **bank
   details**, and verify your identity.
3. Pay the **Steam Direct fee** (US$100 per game; paid back once the
   game makes US$1,000).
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
| Arguments | `--go --world engine\worlds\nethack --name player --password ""` |
| Working directory | (empty: with one, Steam may look for the executable from there) |
| Operating system | Windows, 64-bit only |
| Launch type | Launch (default) |

**Steam Cloud (Auto-Cloud)**, so the saved character follows the player to
another PC or a new install. No code: Steam copies these files before the game
starts and after it closes.

| Root | Subdirectory | Pattern | OS | Recursive |
|---|---|---|---|---|
| App Install Directory | `engine/worlds/nethack/nethack` | `*` | Cross-Platform | yes |
| WinAppDataRoaming | `VoxHack` | `achievements.json` | Cross-Platform | no |

Byte quota: 20 MB, number of files: 200 (a save, the scores, the bones and
the logs are under 1 MB). Save, then **Publish**.

- **Not `minetest.conf`**: it holds the window's size and the graphics, which
  Valve says to keep out of the Cloud. Continue finds the save without it.
- **Not the rest of `engine/worlds/nethack`**: the 3D world (`map.sqlite`, 7 MB)
  is built again from the save, `mod_storage.sqlite` goes with that world (so
  quick slots stay on each PC), and `world.mt` is the build's own.
- Checked without Steam (2026-12-27): a fresh install given only that folder
  offered the character, continued the game and saved it on closing. The
  syncing itself can only be tried with the app id: `steam://open/console`,
  `testappcloudpaths <app id>`, `set_spew_level 4 4`, then start the game from
  Steam; the second PC, or a reinstall, is the real test.
- **Two Steam accounts on one PC share the install folder**, and so its saves:
  Steam would put one player's save in the other's Cloud. A save folder for
  each account would need a change in the game.

**Depot: no redistributables needed** (every DLL ships with the game).

## 2b. Achievements and rich presence (only with `"steamworks": true`)

- **Stats & Achievements > Achievements:** click the banner to the new
  editor, then **Bulk Import/Export**, and drop in everything in
  `dist/steam/achievements/import` (two CSV files, and two icons for each
  achievement). Check the pending changes: 100 to add. **Save imported
  data**, then publish. The API names must stay exactly as they are (the
  game unlocks by them). Seven of the late game are set to Spoiler; the list
  is in `ACHIEVEMENTS.md` beside the folder. Tick **Steam Achievements** in
  the store page's Supported Features too.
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
- no editors (prefabs, monsters, the opening) and no `/scale`: their files are
  left out. The Level Atlas, which only shows levels, is in;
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
(this repository and its NetHack and Luanti submodules, as committed), so
NetHack's licence is met with no doubt about it: a commercial release must come
with the source, not just a link to it. Commit everything before building, or the zip won't match. The
NetHack and Luanti files changed for VoxHack say so there, with the dates, as
both licences ask (`VOXHACK-CHANGES.txt` lists them).

Upload: run `dist\steam\upload.bat`.

Then in Steamworks > SteamPipe > Builds, set the new build live on the
`default` branch (or a `beta` branch first, to try it through Steam).

## 4. Store page (you paste; text in STORE_PAGE.md)

- Store page: descriptions, tags, system requirements, content survey, and
  the **AI section** (what players see or hear that AI made; a draft answer is
  in STORE_PAGE.md - check it, the statement is yours).
- **Not free, not Early Access:** turn both off in the store page's settings, and
  take the genres and tags out.
- **Price:** US$4.99, with Steam's suggested prices for other currencies. Valve
  reviews a proposed price, usually in one or two business days.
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
| Trailer (of the game being played) | 1080p mp4 | - | **to make** |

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
