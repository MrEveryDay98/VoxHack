# The Steam helper

`voxhack_steam.exe` is a small program of its own (MIT licence, no NetHack,
Luanti or VoxHack code in it) that passes text lines on to Steam: a program
starts it, writes lines to its standard input and reads its answers. It is
the only thing that loads Valve's `steam_api64.dll`, which lies beside it.
VoxHack runs the same without it: the free build hasn't got it.

| Line in | What it does |
|---|---|
| `achieve <id>` | unlock that achievement (by its API name) |
| `presence <key> <value>` | rich presence; no value clears the key |
| `presence` | clears all of it |
| `quit` (or the input closing) | store what's left, and end |

| Line out | Meaning |
|---|---|
| `ready <app id>` | Steam answered |
| `failed <why>` | no Steam (not running, app unknown...): it ends |
| `set <id>` / `have <id>` / `unknown <id>` | unlocked now / already was / not set up in Steamworks |
| `stored <result>` | Steam's answer to storing (1: done); tried again later if not |

Unlocks that come together are stored together, at most every 10 seconds:
Valve limits how often a game may store.

Built by `tools/deploy.sh` into `build/steam`; put in the Steam build by
`tools/make_steam.py`; tested by `tools/test_steam_helper.py`.
