# VoxHack menu revamp: plan

*Drafted 2026-12-14 from three read-only investigations: a current-state audit, a decoupling architecture study, and a UI framework survey. Nothing was changed while making this plan.*

**Brief (the user's decisions)**
- **Scope:** every menu: title, options, pause, inventory, NetHack's prompts and menus, side bars, HUD, death screen, help, wiki, editors.
- **Driver:** look and feel.
- **Lua keeps all menu logic;** only drawing and layout move.
- **Nothing is lost:** every current feature stays, including retro mode, the pixel fonts, text size, mouse, keyboard and demos.

---

## 1. The short version

1. **Recommendation: replace formspecs with RmlUi.** RmlUi is an MIT-licensed, actively maintained UI library that lays out and styles menus with an HTML/CSS-like system. It would be built into the engine and drawn through the engine's own renderer, so retro mode, the pixel fonts and texture strings keep working unchanged.
2. **Lua stays in charge.** Server-side Lua builds each screen as a tree of nodes and sends it over a new message type, the same in-memory connection that already carries formspecs and HUD. After that it sends only small patches, and clicks and keys come back as events.
   - Because the UI travels as messages, **demos record it automatically**, exactly as they record formspecs today.
3. **The engine handles everything that needs no game knowledge on its own:** hover, focus, scrolling, typing, checkbox toggling, NetHack menu letters, controller navigation and fade-ins. Menus feel instant, and fades stop being 12 re-sends of a whole screen.
4. **We get off stock Luanti screen by screen.**
   - The stock pause menu, Settings dialog, Sound Volume dialog and key-change dialog all become VoxHack screens.
   - The unused main menu, client-side modding and password dialogs get deleted.
   - Formspecs stay in the engine as a fallback, and for old demos and the editors, until we choose to retire them.
5. **The game stays shippable at every step.** A per-screen switch (and a global kill switch) chooses old or new drawing, so each screen can be compared and rolled back.
6. **Start with a 2-3 week proof of concept** on four hard screens:
   - a NetHack item menu;
   - a side-bar panel;
   - the death screen;
   - a wiki page.
   It has to prove pixel-perfect text in retro mode, keyboard and controller input, and demo playback before we commit.

Rough size of the whole job for one developer: **4-7 months** across 10 phases. Phases 0-4 (prompts, simple screens, options and pause) are the first 2-3 months and give most of the visible gain.

---

## 2. What exists today

### How menus work now
- All game Lua runs on the server side of the one process.
- Every menu is a **formspec string** sent with `core.show_formspec` (about 39 call sites, 25 field handlers). The inventory is the exception: it is sent with `set_inventory_formspec` and opened by the engine's I key.
- Every HUD piece is a `hud_add` element (about 74 adds, 160 changes).
- The engine's own screens are the pause menu (C++), Luanti's Settings (a separate Lua state), Sound Volume, the URL dialog and the chat console (used as the NetHack command line).

### Screen inventory (abridged; the full table is in the audit notes in section 9)

| Group | Screens |
|---|---|
| Front end | Title (+ 1.2 s fade = 12 re-sends), New character, Replace save, Options (Game tab, NetHack tab), Controls guide, Help, Achievements + toast, Changelog, Demos (+ 2 confirms), opening and intro skip prompts |
| Stock Luanti | Pause menu (C++ with VoxHack buttons), Settings (stock look, ignores the theme), Sound Volume, Open URL, chat console |
| NetHack prompts (`nhv:req`) | yes/no and choices, yes/no with text, fading yes/no (death, ascension), object prompt, menus (pick one/any), spell menu, wand menu, text input, map position picker, text windows |
| Items | Inventory + equipment, item actions, equip chooser, drop count, quick item slot, quick spell slot, containers, search count |
| Endings | Death scene (HUD), game over screen, ascension and artifact cutscenes |
| Tools | Command finder (F3), NetHackWiki viewer (F2), action wheels (HUD) |
| HUD | Status, messages, meters, maps, "here" list, inscription, compass, veils, hotbar, side bars, speech box |
| Editors | Prefab palette, monster editor, intro editor's figure, camera, sign, time and fog forms (the VoxHack Editor is a separate web app and out of scope) |

### Settings
- **Game tab:** about 35 rows, all in `minetest.conf` and applied instantly.
- **NetHack tab:** about 25 options stored as `nhv_nh_*`; the any-time ones are applied live through `#nhvopt`.
- **Scattered elsewhere:**
  - `nhv_update_check` can only be changed in stock Settings.
  - VoxHack's own keys (`keymap_nhv_*`) **can't be rebound anywhere**.
  - Volume is only in the stock dialog.

### What's wrong with the look and feel (the main findings)

**NetHack prompts can't be answered from the keyboard.**
- There are no y/n keys and no menu letters, and the "type a key" field isn't focused.
- **Clicking outside a prompt cancels it** (stock Luanti closes a formspec on an outside click).
- This is the biggest departure from how NetHack feels.

**Three families of screen frame.**
- themed panels;
- see-through title screens with floating buttons;
- hand-styled screens (monster editor, position picker, fading questions).

**Stock widgets inside themed panels.**
- Dropdowns, checkboxes, text fields, scrollbars, tabs and the command table aren't styled.
- `nhv_ui_field.png` exists but is never used.

**Stock Luanti screens look like another program.**
- Settings, Sound Volume, the URL dialog and the console.
- The pause menu has both "Options" (VoxHack) and "Settings" (Luanti).

**Colours bypass the theme.**
- About 15 hard-coded colours (Help, commands, wiki, item headers, pause tips in C++), so retro's palette is applied unevenly.

**Fonts.**
- Bold and italic in hypertext fall back to Luanti's default font everywhere except the changelog.
- `<mono>` text shrinks to the 8 px font in retro mode.

**NetHack's columns are lost.**
- Menus are centred button labels, and text windows use a proportional font in the Modern interface, so the spell list, `#enhance`, attributes and dumplogs lose their alignment.

**Rebuild-on-every-change.**
- The command finder re-sends itself every keystroke.
- The inventory is re-sent every turn, which also bloats demos.
- Fades, containers, the drop count, the wheel and the speech box all rebuild.
- `theme.apply` rebuilds the whole HUD on every window resize when the side bars are on.

**Layout is hard-coded.**
- Every screen has fixed sizes, and widths are estimated from character counts.
- `theme.widen` regex-rewrites finished formspec strings to apply the text size.
- Invisible off-screen scrollbars exist only to make scroll containers work.
- The position picker sends about 1,660 buttons.

**Inconsistent wording.**
- Done / Save / Back / Close / OK / Cancel vary per screen; some choosers have no Cancel at all.
- The two Options tabs save differently, and switching tab silently saves.
- "Interface: Retro" and "Retro mode" are two different things with confusingly similar names.

### Bugs found along the way (fixable now, independent of the revamp)
1. **The update check can yank you back to the title** from New character or Demos when its reply arrives late (`update.lua:66`; `title.open` stays true on those screens).
2. **A stray click outside a NetHack prompt cancels it** (`modalMenu.cpp:109`, enabled for every formspec).
3. **VoxHack's keys can't be rebound** (`keymap_nhv_*` are not in any settingtypes file).
4. **`touch_controls` defaults to `auto` on Windows**, so a touchscreen laptop could flip into touch mode and lose mouse look. Set it to `false` in the game's `minetest.conf`.
5. **Settings callbacks run on the wrong thread.** When Lua writes `hud_scaling` or `gui_scaling`, the engine's change callbacks run on the server thread (`settings.cpp:888`). This hasn't caused visible trouble yet, but it must be fixed before any key-rebinding screen. *Fixed in phase 1.*
6. **The Shadows dropdown is reversed** compared with the other on/off rows (`graphics.lua:34`).
7. **"Count" in yes/no choices sends a raw `#`** (`ui.lua:24`).
8. **An orphan comment in `settingtypes.txt`.**

---

## 3. Architecture: getting off Luanti's UI

### Where the new layer lives (chosen: a new UI message over the in-memory connection)

| Option | Verdict |
|---|---|
| **(a) Lua sends a UI description over a new message type; the engine hosts and draws it** | **Chosen.** Demos record it for free. It stays in order with HUD, world and sound messages. Server Lua keeps all state. |
| (b) Client-side Lua (CSM or a new client Lua state) | Rejected. Menu logic depends on `nh.req`, `nh.snap` and `core.nh_*`, which live in server Lua. Client Lua would also run during demo playback, when there's no server. |
| (c) Direct C++ calls from server Lua into the client UI | Rejected. Server Lua and the GUI run on different threads, so calls would have to be queued to the main thread anyway (which the in-memory connection already does). It would also lose ordering and need its own demo records. |

### The plumbing
- **New messages:**
  - `TOCLIENT_NHV_UI` carries open / patch / close / theme / hotkeys operations, as a batch per message.
  - `TOSERVER_NHV_UI_EVENT` carries click / submit / change / key / close_request / hotkey events.
  - Version 1 is JSON, because jsoncpp is already linked and demos stay inspectable. A binary format can replace it later behind a format byte.
- **Server Lua API (tiny):** `core.nhv_ui_send(ops)` and `core.register_on_nhv_ui_event(fn)`.
- **Client host:** `src/client/nhv_ui/`.
  - **The packet path:** `Client::handleCommand_NhvUi` → a client event → `UiHost`.
  - **How it plugs into the existing menu stack:** while a capturing screen is open, `UiHostMenu` registers in `g_menumgr` (the engine's modal menu stack). Cursor release, input routing, freezing the player, pausing, the `/nhvmenu` signal and "HUD above menus" then all keep working unchanged.
- **Drawing:** in `DrawHUD::run` (`render/plain.cpp`), through Irrlicht's `IVideoDriver` only. Order: HUD pass, then UI layers, then the "above menus" HUD pass, then the system layer (pause).
  - Drawing through the driver is what keeps retro mode working: retro renders the whole frame, GUI included, into a small virtual screen and scales it up. A library that wrote to OpenGL directly would break that.
- **Two engine fixes the new layer needs:**
  1. **Keep receiving messages while paused.** `game.cpp:2500` skips `client->step` while paused, so a Lua pause menu could never update. *Done in phase 1.*
  2. **Deferred settings writes.** A setting's change callbacks run on the main thread. This is required for key rebinding and fixes bug 5. *Done in phase 1, for every setting Lua writes, so no separate `core.nhv_set_client_setting` is needed: a callback triggered from another thread runs on the main thread at the next frame.*

### The wire format: a node tree, styled by stylesheets shipped with the game

The framework survey suggested Lua could send RmlUi's markup (RML) as text. The architecture study suggested a node tree. **The plan uses the node tree:**

- **Lua builds plain tables.** For example:
  `{type="list", id="items", select="multi", children={...}}`
  The engine turns them into RmlUi elements.
- **Updates are patches by `id`.** A keyed diff in Lua turns "rebuild the whole screen" into small patches, so builder functions keep their current shape and port almost one-for-one.
- **Text is never markup.** Item names, monster names and wiki text can't break or inject into a layout. Only the wiki's `richtext` node carries sanitised RML.
- **Looks live in RCSS stylesheets in the game folder**, for example `ui/retro.rcss` and `ui/modern.rcss`. Switching interface or text size swaps the sheet or changes CSS variables. This replaces `theme.widen`, the formspec prepend, and the hard-coded colours.

**Node types** (they cover every formspec element the mods use today):

| Kind | Types |
|---|---|
| Containers | panel, row, column, grid, stack, scroll |
| Text and images | label, richtext, image (any texture string), tile (a NetHack tile index) |
| Controls | button, toggle, choice, slider, textinput, list, tabs |
| Display | bar, spacer |
| Special | keycapture (rebinding), cellpick (map position overlay) |

**Screen options:**
- `layer`: hud / panel / modal / system.
- `capture`: whether the screen takes the mouse and keyboard.
- `pause_engine`: pause menu only.
- `dismiss = "local" | "ask"`: NetHack prompts use "ask", so an outside click no longer cancels them.
- `close_keys`: replaces the hard-coded F2/F3 closes in the engine.
- `fade_in` / `fade_out`: a client-side animation instead of re-sends.
- `keys`: a key → button map (y/n/q).
- `pass_keys`: forward unhandled keys to Lua.

**Stale events:**
- Every patch bumps a revision number, and events carry the revision they were made against.
- The Lua screen manager drops events from old revisions or closed screens, so NetHack can't be answered twice.

### The Lua side: `screens.lua`

```lua
S.define("nh_menu", {
  layer = "modal", dismiss = "ask",
  build = function(st) return S.column{class = "dialog", ...} end,
  on = {
    ok     = function(h, ev) nh.answer_menu(ev.values.selected); h:close() end,
    cancel = function(h) nh.answer_menu(""); h:close() end,
  },
  on_close_request = function(h) h.on.cancel(h) end,
})
local h = S.open("nh_menu", {req = req})
h:update(function(st) st.title = "..." end)  -- re-runs build, sends only the diff
h:set("row_c", {checked = true})             -- direct patch for hot paths
```

The modal stack lives in Lua (`S.top()`, `S.is_open()`, `S.any_modal()`), and it replaces `ui.open`, `ui.persistent` and the `/nhvmenu` signal. Esc with nothing open becomes an `escape` event, and Lua opens the pause screen.

### NetHack prompts on the new layer

| Request | Screen | Handled in the engine (instant) | Answer (unchanged) |
|---|---|---|---|
| `yn` | Button row, default focused | The choice letters; Esc → q/ESC | `nh.answer_key` |
| `menu` (one or any) | `list` with letters, item tiles, headers, **monospace columns** | Letters toggle or pick; `,` all; `-` none; `<` `>` page; digits form a count; Enter submits | `nh.answer_menu` |
| `key` (object prompt) | `list` of letters with tiles, plus "show all" | Letters; other keys go to Lua | `nh.answer_key` |
| `line` | Text input | Enter / Esc | `nh.answer_text` |
| `pos` | `cellpick` over the big map | Arrows/hjkl/pad move the cursor; the mouse highlights a cell | The existing `@x,y` answer |
| Text windows | `scroll` + monospace text | Scroll and page | Close → continue |
| Direction, `--More--`, extcmd, turn, beam, auto-answers | Unchanged (answered automatically in Lua) | — | — |

All of `ui.lua`'s rules carry over unchanged:
- close before answering;
- a pump may fire the next request on the same call stack;
- `cutscene.take` / `death.take` may hold a request and show it later;
- the watchdog reshow;
- persistent containers;
- text-window queueing.

### Keyboard, controller and mouse (all in the engine host)
- **Focus:** Tab order plus spatial navigation: arrows or d-pad move to the nearest control in that direction. Accept is Enter or A; back is Esc or B; tabs are LB/RB; scrolling is PgUp/PgDn or the right stick.
  - The focus ring shows after keyboard or pad use and hides after mouse use.
  - Joystick events already reach the engine through SDL but nothing reads them yet, so the controller mapping is new work.
- **Mouse:** hover, click, a proper right-click event (replacing the engine hack), and wheel scrolling.
- **Text input:** starts and stops SDL text input, for IME.

---

## 4. Framework choice

| Candidate | Verdict | Why |
|---|---|---|
| **RmlUi 6.3** | **Primary** | Licence and upkeep: MIT; very active (6.3 in Aug 2026, commits this week); ships in commercial games (Zelda64Recomp, Unvanquished). It is retained-mode, so it fits a server-built tree. Styling: CSS-like (9-slice and tiled frames, sprite sheets, variables, gradients, shadows, transitions, keyframes). It has built-in Tab and spatial navigation for controllers. Fonts: its font interface is replaceable, so it can use the engine's own fonts. Builds with MinGW. |
| Yoga (flexbox) + our own widgets on Irrlicht | **Fallback** | Same wire format and Lua API, but every widget, focus rule, scroll and animation is ours to write: months, not weeks. Use it only if the RmlUi proof of concept fails on pixel-perfect text. |
| Extend formspec ("formspec++") | Interim only | Zero new dependencies, but absolute layout, no animation, and a 5,700-line monolith make the look-and-feel goal expensive. It's where not-yet-migrated screens stay. |
| Dear ImGui, Nuklear, Clay | Rejected | Immediate mode means each screen would be rebuilt every frame on the client, so menu code would move out of Lua or we'd write our own retained tree anyway. ImGui and Nuklear are also weak at art direction. |
| NoesisGUI, Coherent Gameface, Ultralight | Rejected | Licence costs that grow with sales, or tier limits. MSVC or vendor-built binaries don't link with our clang64 build. JavaScript/XAML logic models, and no Lua. |
| Luanti's own "new UI API" (PR #14263) | Rejected | Closed unmerged in Jan 2026; no upstream path. |

### How RmlUi plugs into the engine
- **`RmlRenderIrr`** (RmlUi's render interface):
  - draws geometry with `draw2DVertexPrimitiveList`;
  - translations are **rounded to whole pixels**;
  - UI textures use nearest-neighbour filtering;
  - textures load through Luanti's texture source, so texture strings like `nhv_ui_button.png^[opacity:200` and the `[combine` veils keep working.
  - **It needs one new driver call:** `IVideoDriver::setScissor` (Irrlicht has no persistent clip rectangle).
  - **Alpha:** RmlUi uses premultiplied alpha and Luanti uses straight alpha; we convert at the boundary. **Done in the PoC:** vertex colours are converted to straight alpha, drawn with a straight-alpha blend material. Triangles are re-wound clockwise (Irrlicht's 2D drawing culls back faces).
- **`RmlFontIrr`** (the font interface) wraps the engine's own font system (`CGUITTFont`). The pixel fonts stay sharp (monochrome, whole-pixel sizes), the side-bar font (`FM_NhvBar`) stays, CJK uses the existing fallback font, and the text-size setting still applies. It needs a small accessor that returns glyph quads instead of drawing them.
- **`RmlSystemIrr`:** time from the engine clock (demo time during playback, so animations match); logging; clipboard.
- **`UiHostMenu : GUIModalMenu`** hosts a modal document and translates Irrlicht key and mouse events for RmlUi.
  - HUD and side-bar documents are non-interactive and drawn in the HUD step.
  - The engine updates the RmlUi context once a frame, before drawing.
- **Build:** RmlUi 6.3 is vendored in the engine at `external/luanti/lib/rmlui` (with its own `CMakeLists.txt`), Core only (no Lua bindings, no SVG/Lottie), statically linked, using the FreeType the engine already uses. It is credited in `CREDITS.md` (MIT), and releases ship `RmlUi-LICENSE.txt`.

---

## 5. What gets removed from the engine

| Item | Fate |
|---|---|
| Stock pause menu (`showPauseMenu`, its C++ handler, the tips) | Replaced by a Lua pause screen. A tiny built-in "Leave the demo" screen stays for playback, when there's no server. |
| Luanti Settings dialog (`PauseMenuScripting`, `builtin/pause_menu`, `builtin/common/settings`, about 2,650 lines) | Absorbed into VoxHack Options: Sound, Video, Controls (rebindable, including VoxHack's own keys) and Update check. Then deleted. |
| Key-change button (`GUIButtonKey`), Sound Volume (`GUIVolumeChange`) | Deleted after Options has its own. The mute and volume hotkeys stay. |
| Password dialog, legacy death screen | Deleted (unreachable in VoxHack). |
| Main menu (`GUIEngine`, `builtin/mainmenu`, fstk, about 8,500 lines) | Deleted (always skipped by `--go`). Keep the error message box. |
| Client-side modding, SSCSM (its controller still runs every client step) | Deleted. This saves a thread and per-step work. |
| Touch controls | Forced off now; code stripped later. |
| Chat console | The T-key NetHack command line becomes a VoxHack screen (text input plus the command finder). The console stays for `/` and F10 developer use. |
| VoxHack hacks inside formspec (F2/F3 closes, right-click-as-click), `theme.widen`, the formspec prepend | Removed once their screens have moved. |
| Formspec system itself | **Kept** for the editors only (decision 5). Old demos are dropped (decision 3): `DEMO_OLDEST` is raised when the menus switch over. |
| HUD element drawing | Kept. The maps may stay on HUD elements permanently. |

---

## 6. Migration plan

**How old and new coexist:**
- Every screen goes through `screens.lua`, with `backend = "formspec" | "nhvui"` per screen and a global kill switch (`nhv_ui_backend = auto | formspec`).
- Both backends register in the engine's menu stack, and formspec fields are translated into the same events. Screen logic is written once.

| # | Phase | Contents | Effort* |
|---|---|---|---|
| 0 | **Screen manager on formspec + bug fixes** | `screens.lua`; route all 39 show sites and 25 handlers through it; stale-event guard; `dismiss="ask"` for prompts (stops outside clicks cancelling); fix bugs 1, 3 (temporary declarations so the stock dialog can rebind), 4, 6 and 7; move Check for updates into Options and drop VoxHack's 7 entries from the stock Settings dialog (section 7). No visual change. | 3-5 days |
| PoC | **RmlUi proof of concept** | Vendor RmlUi; render, font and system interfaces; scissor call; `UiHostMenu`; the new messages; four test screens (NetHack item menu, one side-bar panel, the death screen with a fade, one wiki page). Pass criteria in section 8. | 2-3 weeks |
| 1 | **Engine plumbing, properly** | The modal stack in `screens.lua` (replacing `ui.open`, `ui.persistent`, `/nhvmenu`) and revision numbers; full widget set; receive while paused; deferred settings setter; draw-only demo playback (also fixes recorded menus blocking the demo controls); RCSS theme sheets for retro and modern; first art pass on frames, buttons, fields, checkboxes, scrollbars and tabs | 2-4 weeks |
| 2 | **NetHack prompts** | yn, object prompt, menus, line, text windows, spell and wand menus, item actions, drop count. The biggest feel gain: letters, monospace columns, pad navigation | 1-2 weeks |
| 3 | **Simple screens** | Help, command finder (instant filtering, no re-sends), changelog, achievements, guide, skip prompts | ~1 week |
| 4 | **Options and pause** | The Options screen as laid out in section 7: Game, NetHack, Interface, Graphics, Retro, Sound, Controls (rebinding). Lua pause screen. Delete the stock pause menu, Settings, volume and key-change dialogs | 2-3 weeks |
| 5 | **Big game screens** | Inventory and equipment, containers, quick slots, game over, title + new character + replace (with real fades over the showroom), demos list, map position picker | 3-5 weeks |
| 6 | **Wiki** | HTML → sanitised RML: real headings, tables, images, links | 1-2 weeks |
| 7 | **Command line** | Replace the T console with a VoxHack screen | ~1 week |
| 8 | **Strip** | Main menu, client-side modding, SSCSM, password, legacy death screen, `/nhvmenu`, formspec hacks, `theme.widen` | ~1 week |
| 9 | **HUD, side bars, hotbar** (optional) | Move them onto the new layer as `hud` documents: real layout, so Lua stops computing pixel positions and rebuilding on resize. Maps stay as they are. | 3-5 weeks |
| 10 | **Editors** (optional) | Developer-only; can stay on formspec | 1-2 weeks if wanted |

\*Rough effort for one developer who knows the codebase.

**Order rationale:** the prompts come first because they're the most frequent, the simplest widgets and the biggest change in feel. The HUD comes last because it already works and is the largest surface.

### Phase 1 progress (2026-12-14)

**Done:**
- **Receive while paused** and **settings callbacks on the main thread** (section 3's two engine fixes).
- **Demo playback draws recorded menus without taking input.** They're kept out of the engine's menu stack, in a slot of their own, so Space, W, S and Esc keep controlling the demo and the pause menu doesn't replace them.
- **The widget set:** text fields (with IME; Enter submits; `live` ones send every change), sliders, choices, tabs (switched in the engine; LB/RB on a controller), key captures, grids, tiles, and toggles with their box. Every event carries the values of the screen's text fields, sliders, choices and key captures, as a formspec's fields do. `/nhvui widgets` shows them all.
- **Screen options:** `pause`, `dismiss = "local"`, `close_keys` (a key setting's name follows its binding) and `pass_keys`.
- **The stack:** `screens.top`, `screens.any_modal` and `screens.chat_open` replace `nhv.ui.menu_open` and `chat_open` everywhere. Lua knows about its own screens the moment it shows them; the engine's own menus and the chat prompt still report through `/nhvmenu` and `/nhvchat`. A screen the engine has closed without telling Lua (the pause menu replacing a formspec) is forgotten after a second.
- **The PoC's two near misses:** a long list builds its first 32 rows when it opens and the rest 32 a frame, and anything wholly out of sight isn't drawn. A 100-item menu now takes about 2 ms to open plus 2.5 ms for its first frame (was 4-9 ms), and 0.20-0.26 ms a frame while open (was about 0.31 ms).

**Moved:**
- `richtext` goes to phase 6 (the wiki) and `cellpick` to phase 5 (the map position picker), where they're first used.
- `ui.open` and `ui.persistent` are NetHack's request state and the containers' state, not screen state. They're replaced when those screens move (phases 2 and 5).
- `/nhvmenu` stays until the engine's own menus are gone (phase 8).

**Looks (decision 6):** both done. Layout is shared (`ui/layout.rcss`); each menu style has a sheet of looks only (`ui/retro.rcss` for Pixel, `ui/modern.rcss` for Smooth). Changing the style, text size or menu size restyles open screens at once.

**Left:** your hands-on test of the controls.

---

## 7. Options layout

Today, settings are changed in six places: VoxHack's Options (Game and NetHack tabs), Luanti's stock Settings, the Sound Volume dialog, the New character screen, the Demos screen, and hotkeys. This section gives every setting **one home**, fixes the order, and settles the duplicates. Pause → Options and Title → Options open the same screen.

### Rules
1. **One home per setting.** A second place is allowed only as a **shortcut**: the same setting, the same values, the same label, and it shows the current state. Examples: F4 / F7 / F8 / Shift+Z, and the Record checkbox on the Demos screen. A second editor with different ranges or rules (Luanti's Settings dialog) is not a shortcut, and it goes.
2. **Every option is on the Options screen**, except the character choices, whose home is the New character screen. Options rows show their hotkey: "ASCII mode (F4)".
3. **Order:** tabs go from what you change most often to what you change least. Within a tab, each group leads with what you notice most. Rows that depend on another row sit directly under it.
4. **Never hide, explain instead.** A row that doesn't apply right now is greyed out, with the reason beside it, for example "Set by Retro mode" or "Only with side bars". Today the side-bar width row disappears, and the retro-locked rows show a bare "fixed".
5. **One saving model.** Every change applies at once on every tab, NetHack's included. Text fields apply on Enter or when you leave them. Rows that only take effect later say so ("next game", "next start"). Each tab gets **Reset to defaults**, and the only button is **Done**.

### The tabs

**1. Game**

| Row | Setting | Now |
|---|---|---|
| Time | `nhv_time_mode` | Game tab, alone above Sound |
| Prologue at startup | `nhv_nh_prologue` | NetHack tab (VoxHack-only) |
| Record demos *(next start)* | `nhv_demo_record` | Game tab, in Graphics; shortcut on the Demos screen |
| Check for updates | `nhv_update_check` | **stock Settings only** |
| Controls & guide… (button) | opens the guide | Options button |

**2. NetHack** (all apply live through `#nhvopt`)

| Group | Rows |
|---|---|
| Picking up | Autopickup · Autopickup kinds · Ask before carrying |
| Safety | Confirm attacking peacefuls · Don't attack your pet by accident · Confirm before praying |
| Actions | Locked doors / boxes · Autoquiver · Dig by walking into rock |
| Messages | Verbose messages · Favourite fruit |
| New characters | Offer the tutorial *(next game)* |

The character choices (name, role, race, gender, alignment, pet, and the dog's, cat's and horse's names) **leave this tab**. The New character screen already edits all of them (its one pet-name field fills the dog's, cat's and horse's names, which is all a single game uses), and it's the only place where the role/race/alignment rules are enforced. Today the NetHack tab lets you pick combinations that the New character screen would refuse.

**3. Interface**

| Group | Rows |
|---|---|
| Style | Menu style: Pixel / Smooth (today "Interface: Retro / Modern") · HUD layout: Overlay / Side bars · Side bar width *(only with side bars)* |
| Sizes | Text size · Menu size · HUD size *(all three: set by Retro mode while it's on)* |
| Map | Map size *(set by Retro mode)* · Map icons · Near map (Shift+Z) *(today a key only)* |
| Speech | Spoken lines: own box / with the messages · Speech above heads · Typing speed |

**4. Graphics**

| Group | Rows |
|---|---|
| Look | Sprites: flat / extruded (F8) · ASCII mode (F4) · Hallucination waves and colours *(today on the NetHack tab)* · Signs over shop doors *(today on the NetHack tab)* |
| Light | Raytraced light · Square light · Light on surfaces → Light steps · Light resolution · Light dithering *(the last three only when Light on surfaces is on)* |
| Shadows | Shadows → Shadow opacity |
| Detail | Render resolution *(set by Retro mode)* · Distant textures |
| Display *(from stock Settings)* | Fullscreen · VSync · FPS limit · Field of view |

**5. Retro** (its own tab because it changes everything else; F7 toggles it anywhere)

| Rows |
|---|
| Retro mode (F7) → Resolution · Shape · Scaling · Colours · Dithering · Light · Game view |

A line at the top lists what Retro mode takes over: menu, HUD, text and map size, and render resolution.

**6. Sound**

| Rows |
|---|
| Volume (main) · Music · Effects · Voices *(the three part volumes are new)* · Mute (M) *(main volume and mute come from the stock Sound Volume dialog)* · Voice kind (today "Voices": Tinmouth / animalese / beeps / off) · Prologue and intro voices |

The part volumes multiply the main volume. They're applied in `sound.lua`, on top of the mix levels set in the VoxHack Editor (`sound.cfg.master`: effects, music, voices), so the player's sliders never change the designed mix. A change also adjusts sounds that are already playing. *(Decided 2026-12-14.)*

**7. Controls**

| Group | Rows |
|---|---|
| Mouse | Mouse sensitivity · Invert mouse *(from stock Settings)* |
| Keys | Every binding, grouped by Moving (Luanti's), Acting (search X, pay P, look MMB, pick up F, invoke Q, enhance G, inventory I), Screens (wiki F2, commands F3/R) and Toggles (ASCII F4, retro F7, sprites F8). **VoxHack's keys become rebindable.** A controller column is added once controller support lands. Reset per key and for all. |

### Duplicates, and what happens to each

| Duplicate | Resolution |
|---|---|
| 7 VoxHack settings in stock Settings (flat sprites, shadows, shadow opacity, interface style, map size, map icons, text size) | Removed from `settingtypes.txt` in phase 0. Today the stock dialog allows values VoxHack doesn't offer (map size 0–8, any text size) and skips `theme.apply` and the retro size swap. |
| `nhv_update_check` only in stock Settings | Moves to Game in phase 0, before anything else is removed. |
| Engine settings in both places (HUD size, menu size, render resolution, distant textures) | VoxHack's rows stay. The stock dialog goes in phase 4. Until then, changing them there in retro mode is a known rough edge. |
| Volume: Sound Volume dialog + stock Settings | Sound tab. Both dialogs go in phase 4. The M key stays as a shortcut. |
| Record demos: Options + Demos screen | Home: Game tab. The Demos checkbox stays as a shortcut. |
| Character choices: NetHack tab + New character screen | Home: New character screen; removed from the tab. |
| Pause menu "Options" + "Settings" | One "Options" button. "Settings" goes in phase 4. |
| "Interface: Retro/Modern" vs "Retro mode" | Renamed "Menu style: Pixel / Smooth". The settings key stays `nhv_interface`, so saved settings carry over. |
| F4 / F7 / F8 / Shift+Z + rows | Kept as shortcuts. The rows show the key. Shift+Z's Near map gains a row. |

**Nothing is lost.** Every setting reachable today keeps a place:
- **Options rows:** all ~35 Game-tab rows, the ~13 any-time NetHack options and the 3 VoxHack-only ones; volume, mute, key bindings, mouse and display from the stock dialogs; Check for updates.
- **The New character screen:** the character choices.
- **Hidden:** developer settings (`nhv_debug`, `nhv_ray_*`, `nhv_extra_options` and the like) stay out of Options, as now.

---

## 8. Proof of concept: pass criteria

- **Retro mode** at 640×480, 800×600 and widescreen: screenshots show 1:1 pixels and glyphs with no grey pixels at text scale 1×, 2× and 3×. The skin matches today's bevelled look.
- **Modern** at 1080p and 1440p: crisp at gui scale 1, 2 and 3. The text-size setting reflows the layout.
- **Input:**
  - keyboard only: arrows, Tab, Enter, Esc and NetHack letters;
  - mouse: hover, click and wheel;
  - controller: d-pad navigation.
- **Demos:** record opening, using and closing the item menu, then play it back; it appears identically.
- **CJK:** a Japanese item name renders through the fallback font.
- **Performance:**
  - HUD plus an open menu costs ≤ 0.3 ms CPU a frame;
  - a 100-item menu opens in < 5 ms;
  - the binary size increase is measured.

**If the font bridge or alpha/scissor work fails these, switch to the Yoga fallback.** The messages and the Lua API carry over unchanged.

### Results (measured 2026-12-14)

The PoC was built in five steps (engine commits 9e19025 to 535dad7). With `/nhvui on`, NetHack's yes/no questions and menus, the death scene's question (fading in), the wiki and a HUD status panel run on the new layer. They are answered by the formspecs' own handlers. The measurements used an O3 build with `nhv_ui_profile`.

| Criterion | Result |
|---|---|
| Retro mode | **Pass**, after a fix in step 5. Tested at 640×480 (a 480×360 screen with whole-number scaling in a 1280×720 window), 800×600 and 800×600 wide, at text scale 1×, 2× and 3×: 1:1 pixels, no grey pixels, the bevelled skin. Screens now never exceed the screen: the list or page shrinks, button rows wrap, and as a last resort the panel scrolls (text 3× on a 480×360 screen holds about 7 lines). |
| Modern | **Not measured.** The PoC is Pixel only, by decision. |
| Input | **Mouse clicks and NetHack letters: pass** (tested by the user, including NetHack's two drop menus in a row, after a fix). Tab, the arrows and the controller's d-pad, A and B were added in step 5 and still need the user's test, as do hover and the wheel. |
| Demos | **Pass.** A recorded game with two drop menus plays back with the same screens, built the same (same element counts), opened and closed at the same moments. Playback shows them without taking input. |
| CJK | **Pass.** A Japanese item name in a menu row renders through the fallback font. |
| Frame cost (≤ 0.3 ms) | **Pass for real menus:** the status panel alone takes 0.02 ms; the panel plus a real drop menu (about 100 elements) 0.09-0.11 ms. **Borderline at 100 items:** the panel plus a 100-item menu (723 elements) takes 0.23-0.46 ms, usually about 0.31 ms. |
| 100-item menu opens (< 5 ms) | **Missed:** 3.1-7.8 ms to build and lay out, plus 1.0-3.6 ms for its first frame, so about 4-9 ms in all. That still fits in one 60 fps frame. A real 14-row drop menu takes 0.6-1.4 ms plus 0.2 ms. |
| Binary size | `luanti.exe` grew from 9.86 MB (v0.22.0) to 12.01 MB (+2.15 MB); compressed, from 3.86 MB to 4.71 MB (+0.85 MB). |

**Also found:**
- The pixel font has no Greek ά.
- Bold and italic draw as regular.
- At 640×480 with text 1×, the side bars ask for a frame texture 0 pixels wide (`[fill:0x3`, logged as an error). This is the old HUD, not the new layer.

**Fixes for the two near misses, if wanted in phase 1:**
- Build long lists' rows as they scroll into view.
- Skip drawing the rows outside a scroll area.

---

## 9. Risks

1. **Pixel-perfect text** depends on the custom font bridge; fractional sizes or animated transforms would blur. *Fix:* whole-pixel sizes as a house rule, rounding in the renderer, monochrome glyphs.
2. **RmlUi has one main maintainer.** *Fix:* it's MIT, so vendor and pin a version; the codebase has been stable for years.
3. **Pause semantics.** While paused, globalsteps and `core.after` stop, so the pause screen must be purely event-driven, with animation done in the engine.
4. **Inventory key latency** goes from instant to about 17-35 ms (a server round trip). If it feels slow, Lua pre-sends the inventory tree and the engine opens it locally, as the I key does today.
5. **Demo compatibility.**
   - New messages don't force a demo format bump.
   - Old demos keep playing while formspec stays.
   - New demos on old builds play without menus.
6. **RCSS isn't browser CSS** (no grid, missing selectors). Keep a short house style guide.
7. **Two menu systems during migration.** Test Esc ordering and `core.close_formspec("")` callers (title, cutscene) against the new screens.
8. **Art.** The new skin needs new frame, button, field, checkbox, scrollbar and tab art, for both interfaces.

---

## 10. Decisions for the user

1. **Direction:** **Decided:** RmlUi, node-tree messages, Lua logic, starting with the 2-3 week proof of concept.
2. **Phase 0 bug fixes:** **Decided:** do them now. **Done 2026-12-14:** the update check, outside clicks cancelling prompts (`nhv_click_outside[false]`), Count (asks how many and answers `#<n>`; `nhv_win.c` sets `yn_number`), touch controls off, Shadows order, rebindable VoxHack keys (in Luanti's Settings > Controls until phase 4), Check for updates in Options, and the mod's `settingtypes.txt` removed. **`screens.lua` done 2026-12-14:** every game screen's show and close (18 files) and all 19 of their field handlers go through it (`screens.show`, `screens.close`, `screens.on`, `screens.current`, `screens.is_open`; `dismiss = "ask"` for NetHack's questions). It knows the screen on screen by wrapping `core.show_formspec` itself, so a show from anywhere counts, and drops a click from a screen that has since been replaced (its closing still gets through). The editors keep their own handlers. Moved to phase 1, with the new layer: the modal stack replacing `ui.open`, `ui.persistent` and the `/nhvmenu` signal (about 15 files read them to pause the game), and per-screen revision numbers (formspecs have no hidden fields to carry them).
3. **Old demos:** **Decided:** drop them. Raise `DEMO_OLDEST` when the menus switch over. Formspec still stays in the engine, but only for the editors (decision 5).
4. **HUD and side bars:** **Decided:** move them, last (phase 9).
5. **Editors:** **Decided:** stay on formspec.
6. **Art direction:** **Pixel decided:** it keeps the bevelled retro look, and Claude draws the art. *Done 2026-12-14:* checkboxes, tabs and a dropdown arrow drawn in the skin's EGA greys and bevels; key captures, slider and scrollbar tracks reuse the text field's sunken frame, handles the button, a dropdown's list the hotbar slot's box. **Smooth (Modern) decided:** flat and dark - see-through panels with soft corners, the smooth font, Pixel's blue and yellow highlights. *Done 2026-12-14*, with no art: colours and corners only.
7. **Naming:** **Decided:** rename to "Menu style: Pixel / Smooth" (key stays `nhv_interface`).
8. **Options saving:** ~~open~~ **Decided:** every change applies at once, NetHack tab included, with a per-tab "Reset to defaults" in place of Save / Back.
9. **Character choices:** ~~open~~ **Decided:** they leave the NetHack tab and live only on the New character screen.
10. **Separate volumes:** ~~open~~ **Decided:** add Music, Effects and Voices volumes under the main volume.

---

### Sources
- **Audit:** every screen, setting and file:line reference above comes from reading `game/voxhack/mods/nhv/*.lua` and `external/luanti/src` (client, gui, render, network, script).
- **Framework facts:**
  - RmlUi: https://github.com/mikke89/RmlUi and its releases and documentation (render interface, navigation properties);
  - Dear ImGui: https://github.com/ocornut/imgui;
  - Nuklear: https://github.com/Immediate-Mode-UI/Nuklear;
  - Clay: https://github.com/nicbarker/clay;
  - Yoga: https://github.com/facebook/yoga;
  - NoesisGUI licensing: https://www.noesisengine.com/licensing.php;
  - Ultralight pricing: https://ultralig.ht/pricing;
  - Luanti PR #14263: https://github.com/luanti-org/luanti/pull/14263.
  - Activity checked 2026-12-14.
