# Changelog

Downloads: [GitHub releases](https://github.com/MrEveryDay98/VoxHack/releases) · [itch.io](https://mreveryday.itch.io/voxhack)

## v0.22.2 (alpha) - 2026-12-27

- **VoxHack's icon is the floating eye** now, on its window, the taskbar, the program and the Play shortcut. If you made a shortcut before, run Create Play Shortcut.bat again.
- **The Astral Plane's Dies Irae is a new recording**: St Matthew's Choir, live in 2006, shared by them for anyone to use.
- **New thunder** for lightning, Mjollnir and storms, made from two freely shared recordings, with the timing the old sounds had.
- The Steam version is on its way: the game can pass your achievements on to Steam there. This version has nothing of Steam's in it.

## v0.22.1 (alpha) - 2026-12-25

- **New menus, to try early:** `/nhvui on` shows NetHack's questions, item menus, the wiki and the death screen's question in the menus VoxHack is moving to, in a bevelled look (Retro) or a flat dark one (Modern). They open faster on long lists and never get bigger than the screen. A small status panel comes with them. Off unless you turn them on; `/nhvui off` goes back.
- Fixed: a sky's clouds jumped to a different shape now and then (about every 83 minutes on the fastest skies). They scroll on for ever now.
- Fixed: clicking a menu just as another one took its place could answer the new one.

## v0.22.0 (alpha) - 2026-12-14

- **Clicking beside a question no longer cancels it.** NetHack's yes/no questions and their choices stay open until you pick an answer.
- **"Count..." asks how many**, on questions that offer it (eating or picking up one of a stack, and the like), and NetHack takes that number.
- **The Controls list shows only VoxHack's keys, under VoxHack's names:** Attack, Act, Fire, Kick, Zap, Spell, Eat, Search, Pick up, NetHack command line, Overhead map, Message log and the rest, grouped. VoxHack's own keys (search, pay, look at, pick up, invoke, wiki, ASCII, retro and sprites) can be rebound there. Luanti's keys that do nothing in VoxHack (fly, noclip, the minimap, hotbar slots 6 to 32, drop, view range...) are gone from the list.
- **Check for updates** can be turned off in Options.
- Shadows in Options reads Off / On like the other rows.
- VoxHack's settings no longer show up in Luanti's own Settings dialog; they're all in Options.
- The update check no longer redraws New character or Demos over what you were doing; only the title menu itself.
- Touch controls are off on Windows instead of switching on with a touch screen.
- **No networking:** the game's two halves talk through memory instead of a network connection to your own computer. No sockets, no ports, nothing a firewall can ask about.

## v0.21.0 (alpha) - 2026-11-04

- **Shift+Z zooms the corner map in:** the squares around you in tiles, pixel perfect, as the full map draws them, sliding smoothly as you walk. It fits the corner map's box or the side bar's, in retro mode too. Press it again for the pixel map; your choice is kept.
- **Unseen monsters have bodies.** One you can't see (invisible, in the dark, behind you, or while you're blind) blocks you as one you can see does, and so does one seen only as a black shape in the dark. Pets, monsters hiding under things or on the ceiling, and a monster that has swallowed you don't.
- **Pets fight by the reach of their bodies**, not by squares, and what they hit hits back. Their breath, spit, gazes and missiles go in any line at the body they aim at.
- **Monsters with a grudge go for each other** when one's in the other's way (a purple worm and a shrieker, a zombie and the living).
- **Fixed: firing and throwing took no time**, so monsters stood still while you kept shooting and only moved when you walked.
- **Side bars have their own size and font outside retro mode:** laid out as on retro mode's small screen and scaled with the window, set by Side bar width. Your HUD, menu, text and map sizes are left alone, and now survive switching retro mode on and off.
- **Fountains' water moves**, flipping from side to side.
- **Polymorphed, your bare fists take the colours** of what you've become. Your breath now goes where you aim.
- The weapon or hand you hold faces you more; its swing and stab move as before.
- Space stops a counted search (Ctrl+X), as X does.
- Speech stays over the speaker's head if they're near enough, and goes to the dialogue box only after they've been out of view for 1.5 seconds.
- Long worms' bodies are no bigger than their heads.
- **The play log** (`/playlog on`, `/playlog off`) writes what you do and what the game does to the world's `playlogs` folder, for tracking down what went wrong in a game.
- **Intro editor:** fixed a crash on startup and another at the end of a preview. F7 now toggles retro mode. A new Light block gives off bright light; only the light shows in the opening, not its box.
- Removed the "Shadows drawn on sprites" option: sprites always keep their drawn shadows for now.
- Fixed: the compass's letters sat off centre at some HUD sizes and the compass could grow too big; pause menu tips overlapped the buttons at bigger text sizes; only the top item of a pile was redrawn when sprites changed. Side bar width moved up with the other sizes in Options > Graphics.

## v0.20.1 (alpha) - 2026-11-03

- **Throwing and firing aim along your crosshair**, as zaps do, not at the middle of the square you point at. What you throw is drawn flying along that line to the monster it hits, or to where it comes down.
- **Thonged clubs (aklyses) are dodgeable** when monsters throw them, like other missiles. A white tether runs from the thrower's hand to the club, out and back; one that snaps stays where it fell. Your own aklys trails its tether too, and flies back to your hand on it.
- **Monsters eating sound like you eating**, higher for small monsters and lower for big ones (muffled when you can't see them). A corpse being eaten bleeds, whether a monster or you is eating it.
- Side bars inventory: no "a" or "an" before item names ("+1 quarterstaff", "scroll of light").

## v0.20.0 (alpha) - 2026-11-03

- **Fixed: up staircases you couldn't climb.** A staircase could be turned with its first step against a wall, or block a passage, leaving no way back up (in the Gnomish Mines especially). Stairs are now turned so the first step faces open floor and a passage stays passable, and you can also right-click a staircase from any square next to it to step on and climb it.
- **Aiming in 3D, not on the grid.** Beams (force bolt, striking, slow, polymorph, teleport, knock...) go exactly where you aim and hit the monsters they pass through, as rays already did. So do things you throw, fire or kick. Monsters' beams aim at your body too, and monsters fighting each other fire along any clear line, at each other's bodies. Digging still goes by NetHack's 8 directions.
- **Beams are drawn all at once**: a bright core in a glow of the spell's colour, sparks, and bursts on what they hit.
- **Monsters lead their shots**: their missiles and rays aim where you'll be if you keep moving, not where you were. Change course to dodge.
- **What you only hear, you hear muffled.** "You hear..." sounds play muffled from where they happened; many that were silent now play a fitting sound, and a horn, a bugle and a guard's whistle play notes on their instruments.
- **Blind, the world goes grey** (the HUD keeps its colours).
- **Side bars inventory:** items no longer say blessed, uncursed or cursed; their colour does (light blue blessed, white uncursed, red cursed, grey not known yet).
- **Daylight, sky by sky:** squares open to a sky can be lit by it, by the time of day or always the same (VoxHack Editor, Sky tab).
- **Retro mode: Game view** (Options > Graphics) draws the world at 1/2, 1/3 or 1/4 of the retro screen for chunkier pixels, the HUD and menus staying sharp.
- The 16-colour retro sky's default times match the full-colour sky's dawn, day, dusk and night; the Sky tab shows the full-colour sky's day under its strip and can move your times to match. Its preview can show retro mode.
- Messages that named the game say VoxHack ("welcome to VoxHack!").
- Engravings lie flat on the floor even with sprites extruded.
- New animal and item sounds: cats, dogs, hissing, roars, picking things up and dropping them.
- Fixed: sensed monsters behind walls stood edge-on instead of facing you; a new hero with a previous one's name started with that hero's quick slots; retro mode's dithering rippled across the screen while dizzy or stunned; a monster's breath at your pet flew at you instead.

## v0.19.0 (alpha) - 2026-11-02

- **Pets act like NetHack's pets again**, while still moving freely. They get hungry and eat, pick things up and drop them, and are reluctant to step onto cursed things (so they hint at curses as in NetHack). They go after the food or item NetHack says they want.
- **Pets wander about near you**: to a spot a few squares away, sit there a while, then somewhere else. They come after you when you get away, and only go after hostiles they can actually reach (not ones through a wall).
- **Monsters move smoothly**: no small skip forward as they set off, no slide back as they stop, and no flicker back into the last square as they step into the next.
- **F8** turns sprites flat or extruded (as Options > Graphics > Sprites does). **F7** turns retro mode on and off, in the game and in the prefab editor.
- **16-colour retro sky**: in 16-colour retro mode the sky uses NetHack's 16 colours, set by time of day and dithering from one to the next, instead of drifting through every shade. The colours can be changed in the VoxHack Editor's Sky tab.
- **Special level ceilings**: a ceiling over each special level's hand-built parts, and over the rest of the level, can each be switched on or off per level in the VoxHack Editor.
- **VoxHack Editor: a Special levels page** with a map of every special level: its hand-built parts, what NetHack makes around them, stairs, the regions stairs, branches and arrivals go in, and its flips.
- Fixed: the prefab editor's special level templates were mostly stored flipped (some a row or column off as well). They match NetHack's levels now, and areas already built on them were converted.
- The prefab editor is never in retro mode; your retro setting is put back afterwards.
- Website and README: screenshots, and a rewritten introduction.

## v0.18.0 (alpha) - 2026-11-01

- **Glowing hands and blades.** After reading a scroll of confuse monster, what's in your hands glows red, pulsing slowly, brighter the more hits are left. Sting and Orcrist glow light blue across the blade while they warn of orcs (Grimtooth red, for elves), pulsing faster the nearer the nearest one is. In retro mode the glow is a dithered overlay of its colour.
- **The camera flashes at the monster under your crosshair**, not only along the 8 directions (as wands and throws already did). It still blinds only the first monster in its way.
- A priest knows an item's blessed or cursed status the first time they see it.
- No more stray Luanti messages: Z (the big map) no longer says zoom is disabled, and V (the minimap) says nothing. Outside wizard mode the fly, fast and noclip keys do nothing at all, and + and - no longer change the view distance.

## v0.17.0 (alpha) - 2026-11-01

- **Worms have bodies.** A long worm's tail is one body, snaking from its head through the squares it covers, drawn with the tail's sprite, thinning toward the tip. Purple worms (and the baby worms) get a short body behind them, only for looks: NetHack has them on one square.
  - **Any segment you can reach can be hit:** the blow lands on the part of the worm nearest it (cutting a long worm in two as usual). When a worm is hurt its whole body flashes, and it bleeds where you hit it.
  - Long worms bite like every other monster: only when their head reaches you.
  - The big map shows every segment where it really is.
- **Swallowed by a worm, you're inside its body:** its head is ahead of you, the segments round you swell to your size, and you see only as far as a blind hero would. Seen from behind, you aren't drawn; in first person NetHack's engulf frame is still there.
- **Extra moves:** when you're fast enough for NetHack to give you a free blow, the turn counter flashes light blue and the blow's sound echoes.
- Monsters' swings and misses whoosh like yours, a little higher.
- **Pets give off hearts** now and then. The heart is an effect you can change in the VoxHack Editor (Effects tab), and a sound can go on it too.
- The corner map shows pets pink and peaceful monsters amber.
- **Travel passes the turns as you walk**, so monsters move meanwhile, and whatever interrupts travel in NetHack stops you there. A movement key of your own stops it too.
- An unseen monster's marker sits where it really was, and is hit there.
- Being swallowed: NetHack's engulf frame covers only the view, not the HUD.
- The artifact name in its cutscene sits under the messages instead of over them.
- The ring slots are labelled RING-L and RING-R.
- Credits: every music track is listed with its source, author and licence.
- Fixed: a big pet (a mumak) getting stuck in an open doorway, or not coming through one; the HUD flashing for a frame as the title screen came up; a crash when you stopped being swallowed; seams in the engulf frame.

## v0.16.0 (alpha) - 2026-11-01

- **Side bars HUD layout** (Options > Graphics > HUD layout), for an old dungeon-crawler look: the HUD sits in brick bars either side of the view instead of over it.
  - **Left:** your portrait, your name and title, HP and Pw, your stats, what you wear, your two weapons (marked when you fight with both) and your quiver with its ammo count, and your ailments.
  - **Right:** the map and level, a small dialogue box, your inventory grouped by kind (scroll it with the mouse wheel), what's on the ground, and the key hints - every key's hint is always there, greyed out while it would do nothing.
  - **Monsters next to you** crowd round your portrait, on the side they're on as you face, dithering in and out. When you die your portrait becomes your gravestone - or you in stone, if you were turned to stone.
  - The command line, the held weapon and the messages all stay inside the view.
- **HUD skin:** every box and slot is drawn from two pictures you can redraw yourself, ui_frame.png and ui_slot.png.
- **Quick slots:** Shift + 1-5 uses an item you put there (from its menu: Quick slot, with what it should do), Ctrl + 1-5 casts a spell you put there (the spell menu's Quick...), at what you aim at or at yourself. Hold Shift or Ctrl to see them on the hotbar, with a line saying what the keys and mouse do.
- **R** opens the full command list (as F3 does).
- **Travel (_) walks you there** instead of putting you there at once: twice your walking speed, seen from behind, curving round corners and clear of walls and doors. The camera turns to face the way you go until you turn it yourself.
- Monsters can no longer walk through an open door's own blocks.
- The weapon in your hand is 40% bigger, lit by the light around you (the light you carry included), and dark while you're blind.
- The big map covers the whole HUD, with a white border.
- **Retro mode:** fades to black and white are dithered.
- **The sprite sheet has a cell for every NetHack tile again**, males and females apart, so you can draw them differently. Your edited sprites are all kept.
- **Fixed: the game could crash shortly after switching retro mode on or off** (with dynamic shadows on).
- Fixed: grazing iron bars could jump you to another square; the HUD flashed over the title screen for a frame as it loaded, and showed for a moment before a game faded in.

## v0.15.0 (alpha) - 2026-10-31

- **Raytraced light** (Options > Graphics, off by default). A lit room's light goes out through its doorways in straight lines, fading with distance, with hard shadows from corners. Lamps and the light you carry cast shadows too.
- **Square light** (Options > Graphics): light and shadow change block by block, in steps. Works with raytraced light, without it, and in retro mode.
- **Widescreen retro mode** (Options > Graphics > Retro mode > Shape): the retro screen keeps its height and widens to your window's shape, so there are no black bars.
- **Boulders in the dark** behave like monsters: one in plain view that you can't see (it's dark) is drawn black where it really is, and one you remember that has since moved disappears once you can see its spot.
- Monsters and boulders now fade to black (or dither to black in retro mode) when they go into the dark, and fade back.
- **NetHack's own effect pictures**: explosions show their 3x3 tiles over the blast, and something resisting magic shows the shield sparkle. Being swallowed puts NetHack's engulf frame round the edges of the screen.
- Iron bars are drawn as bars that join up with the bars beside them, with no gaps you could walk through at their corners.
- Ordinary Gehennom levels have no ceiling half the time. Under an open sky, walls of water or lava and iron bars keep a thin ceiling, and walls of water and lava pour downwards.
- One swamp level now stands in an endless ocean instead of a walled box.
- Black blocks under water instead of rock.
- You fall into water, lava, holes and pits only once your whole body is over them, not when standing at the edge, and climbing out of water or lava carries you smoothly onto the bank.
- The VoxHack Editor: skies can have a spinning vortex of clouds (Sky tab).
- Fixed: monsters could get stuck inside each other; the sea round some levels, and the level's edge beside it, were lit when they should be dark.

## v0.14.3 (alpha) - 2026-10-31

- **VoxHack has its own icon**, on its window, the taskbar, the program and the Play shortcut. If you made a shortcut with Create Play Shortcut.bat before, run it again to get the new icon.

## v0.14.2 (alpha) - 2026-10-31

- **Much smaller demos** - a long game's about a third of the size. Most of a demo was the game sending what hadn't changed:
  - Monsters, items and features are turned to face you by the engine itself (small items spun by it), instead of every one being sent again each step as it turned.
  - The camera's recorded at most 60 times a second, and played back gliding smoothly between.
  - The HUD isn't sent again when nothing in it changed (the status line, hotbar, meters and map were, after every turn).
  - The big map keeps its squares while it's closed, so opening it sends only what changed instead of the whole map.
- All of this also cuts what the game sends every frame while you play.
- The soldier's sprite is redrawn.

## v0.14.1 (alpha) - 2026-10-31

- **Fixed: a boulder you pushed onto a rolling boulder trap could hit you as it rolled away.** A rolling boulder now only hits you in the square it's rolling through, coming towards you - not from the square beside its path, and never rolling away.
- **Rolling boulders are on the map** while they roll, where you can see them: the corner map, the big map, and as icons where they are (Map icons > Where they are).

## v0.14.0 (alpha) - 2026-10-31

- **Choose your voices.** Options > Voices: SAM, **Animalese** (every letter a little sound of its own, as in Animal Crossing - its letters are from animalese.js by Josh Simmons, CC BY 4.0), **Beeps and boops** (an 8-bit beep a character, each a few notes higher or lower than the speaker's own), or Off. Every speaker keeps their own pitch, pace and effects. Prologue and intro voices can be muted on their own.
- **Dialogue is said where it's said.** A line someone speaks shows above their head while you can see them, and otherwise in a box of its own on the right, with their name once you've seen them (Options > Spoken lines, Speech above heads). Dialogue is always in the message log too.
- **Typed as it's said.** In Animalese and beeps the words come up a letter at a time, in step with the voice, pausing at commas and full stops - dialogue, the prologue and the intro alike. Options > Typing speed.
- **Demos on the title.** The Demos button lists what's been recorded, newest first, each with its class's picture, name, depth, level and date. Click one to watch it, then you're back at the title. Record demos in future runs is a checkbox there. A saved game continued later carries on in the same demo. Demos from versions this one can't play are red and offer to be deleted.
- **Monsters coming out of the dark are seen coming.** A monster in plain view that NetHack says you can't see (beyond the light) is drawn where it is, all black, instead of appearing in the doorway. Not on the map; never one that's invisible, mimicking or hiding.
- **Rolling boulders can be dodged.** A boulder trap's boulder rolls along the ground in game time and only hits you if it reaches you: step aside, or jump over it.
- **Long actions hold you still.** Reading a spellbook, eating a big meal or putting on armour fast-forwards while it plays out, as being helpless does, instead of leaving you on a long cooldown.
- **A changelog** on the title, next to the version.
- The VoxHack Editor: a highest pitch for Animalese and beeps; in the intro editor, a new line in a camera point's words is a new page, shown for 2 seconds before the next.
- Fixed: a female shopkeeper's voice broke up; a voice right beside you could sound muffled through a wall's corner; after the prologue, far halls faded to its mist instead of black; leaving a demo and playing it again just went back to the title; the demo's pause menu offered Change Password.

## v0.13.0 (alpha) - 2026-10-30

- **A prologue.** Before the title, NetHack's opening story is told by the narrator as the camera travels through a forest: past a lone house, through a town where the watch keep the road, to the ruins at the entrance to the Mazes of Menace (and their gift shop), from dawn to night, with its own music. Press Enter to skip it. NetHack Options > Prologue at startup turns it off, and the title's new Prologue button plays it again.
- **Retro mode** (Options): the game as an 800x600 screen, scaled up by whole pixels to fill yours. Colours come from the tiles' own palette (16 colours, or 256 in steps of brightness), with banded, dithered light. It has its own HUD, menus, text and map sizes, a small compass, and messages in a small 8x8 font (IBM EGA 8x8, CC BY-SA 4.0). The corner map is pixel-perfect.
- **Shadows** (Options > Shadows): monsters, objects and the prologue's trees cast their own silhouette on the floor's texture pixels, solid and as thick as the sprite, turning as they turn.
- **Light on surfaces** (Options): smooth, per texture pixel, or per texture pixel dithered, in any mode, with the number of light steps, the dithering pattern and the light's resolution (texture pixels, or half) to choose.
- **Lit rooms are lit evenly.** No darker corners on floors and walls, lit floors fully bright, and no ambient occlusion. The light you carry follows you exactly, not block by block.
- **The big map is pixel-perfect:** each square is the tile's 16 pixels times a whole number, with no gaps. On small screens it's wider than the screen and follows you as you go; the mouse wheel scrolls it while you stand still.
- **One Options screen,** with Game and NetHack tabs (changes on the NetHack tab are kept when you switch tabs). The pause menu's Options opens it.
- **Skies:** a sun and moon of their own, and dawn and dusk coloured as each sky says.
- **Character creation to the intro:** your character, pet and pedestal stay as they are while the camera glides round to frame them, held by hand (a slow bob and sway).
- Equipment slots have short captions (NECK, HEAD, EYES ... WPN, ALT, QUIVER).
- No outline round what you point at, outside wizard mode.
- Fixed: extruded sprites were mirrored (their backs were turned to you), flat ones were flipped after switching sprite style, and your own sprite kept its old style after switching.

## v0.12.0 (alpha) - 2026-10-29

- **Your story is told as you begin.** Start a new character and the legacy of the Amulet is narrated, a paragraph at a time, over your character and pet on their pedestal, with your own god and title ("It is written in the Book of Amaterasu Omikami..."), the title music playing. Then the screen goes white, then black, and you're on the first level. Press Enter to skip it.
- **Hi-fi voices.** In the VoxHack Editor's Voice casting, a SAM voice's Sound can now be Hi-fi: SAM's own words and timing, voiced in full quality instead of 8-bit, with real intonation (phrases settling, rising before commas and at questions, falling at statements, stressed syllables peaking). Brightness, Breath, Pitch movement and Hiss sliders tune each voice.
- **Moods.** Any line can be said Angry, Sad, Afraid, Calm or as a Whisper (Voice casting, per line).
- **The Samurai's Japanese** (gods, titles, items, the quest) is pronounced as Japanese.
- Character creation: no "Ask" choices (Random instead); the replace-your-saved-game question matches the new look.
- Fixed: dying while helpless (smitten while praying) put the death scene in first person.

## v0.11.1 (alpha) - 2026-10-29

- **A new loading screen:** just "LOADING..." in white retro italics on black, its letters hopping in a wave.
- **The title fades in from black.** Moving the mouse while the game opens no longer turns the view behind the title, no weapon flashes up as it opens, and Esc no longer closes the title (no flicker).
- **Character creation:** each choice is picked with < and > arrows (Role < Knight >). The pedestal is a 3 x 3 of the dungeon's wall blocks with its floor on top.
- **Menus click** when you choose something. The mouse wheel no longer changes a dropdown you happen to be pointing at.
- Fixed: switching your pet to none and back could turn it into a giant ant; the figures could face the wrong way for a moment as the screen opened; clicking New game before the title had finished fading in showed the title's buttons over the character screen.

## v0.11.0 (alpha) - 2026-10-29

- **A new title screen and character creation.** Both stand under the Astral Plane's sky, with title music. Making a character, you see them close up on a pedestal, with your pet beside them (the role's own, a kitten or a little dog, or none). They change as you choose: role and gender pick the picture, and Random goes round them all.
- **Demos.** Options > Record demos records each game you play, from when it starts, into the game's demos folder. Drop a demo onto "Play Demo.bat" in that folder to watch it, or run it on its own for the newest. Space pauses, W and S speed it up and slow it down, Esc leaves. A demo shows everything you saw: the level, the monsters, the sounds and music, the HUD, messages, menus and your inventory. It's played back as it was recorded, with no game running. Demos are compressed (a few hundred KB to a few MB), and they play in any VoxHack that speaks the same network protocol.

## v0.10.4 (alpha) - 2026-10-28

- Fixed: the tunnels round the Oracle's Delphi had no ceiling. A special level filled in with rooms and corridors round its map (the Oracle's, Minetown) is no longer opened to the sky with it; levels set in rock, ice or the sea are as before.

## v0.10.3 (alpha) - 2026-10-28

- Fixed: taking the stairs to a level that was slow to load could leave you where you'd been on the level you left, not on the stairs NetHack put you on (and NetHack's hero then walked there too). You're now held on the stairs while the level loads.

## v0.10.2 (alpha) - 2026-10-27

- **Ascending is a moment.** Offer the Amulet on your own god's high altar: time stops, the camera circles high above the altar, and a great beam of light comes down on you. The offering and the choir appear as subtitles, then your god speaks ("Mortal, thou hast done well!") in SAM's God voice. "You ascend to the status of Demigod..." stands large in the middle as you rise into the light and vanish in a flash. NetHack's last question fades in after.
- **The Planes, as in NetHack.** The Plane of Air is nothing but sky, under your feet too: you float over it, walking is a quarter as fast, and without flying or levitation you struggle in the thin air (a clumsy float, the view rolling). Its clouds are big soft puffs where NetHack has them, on the map too, and its thunderstorms strike with drawn, branching lightning. The Plane of Water is open water over a floor of sky, with its air bubbles as real spheres that drift smoothly and carry you along. You stay in control; the 3D world says whether you're inside one, a glowing outline on the floor shows where they are (one outline where they meet), and outside them everything is underwater. Falling out, you glide back to safety.
- **Medusa's island stands in an endless ocean, and the Plane of Fire in a sea of lava.** The rock round a special level's map is an invisible wall, not a cliff.
- **The Amulet of Yendor's warmth** has a line of its own at the bottom, coloured by how near the portal is (warm, very warm, hot!), fading away after a few seconds.
- **Zaps and spells fly straight where you look**, not to the middle of a square (a wand of digging still digs along NetHack's 8 directions).
- **Monsters move smoothly**, steered rather than jumping from place to place, and a monster that teleports leaves a swirl where it was and where it lands (even one you only sense).
- **Rodney speaks in his own voice** ("Destroy the thief, my pets!"). Voices overlap, cutting off only the same speaker, and are heard from where the speaker is. The Astral Plane's music plays in its temples too.
- **Doors:** an open door can be closed by looking through its doorway; with something standing in the doorway, Close or Open is still offered and NetHack says who's in the way.
- **The action wheel is back as it was** (no More...); F3 still finds any command.
- Fixed: on a crowded level (more than 512 monsters: a long stay on the Astral Plane) some monsters couldn't be hit. An engulfer swallowing you no longer lands on a monster sharing your square. Closing Options or Achievements only goes back to the title screen if they were opened from it.
- **Wizard mode:** /god toggles infinite health; noclipping, you see every monster in view of where you are.
- **For modders:**
  - **Prefab editor:** a Box tool and a Pencil that draw with the mouse in the air too, and middle mouse picks the block to draw with. Cells are 40 layers tall (towers are kept), there are no generated ceilings in hand-built areas, and built walls are used whatever kind of wall NetHack makes there.
  - **VoxHack Editor:** floating particle blocks (one big sprite, tinted, glowing, floating and spinning) in the Blocks tab, and skies can have lightning across them (how often, thunder or not). Effect layers can fade in and be see-through, and the Effects preview works again.
  - **New sound hooks:** ascension_offered, sky_thunder, storm_lightning.

## v0.10.1 (alpha) - 2026-10-27

- **Shadows are off by default** (Options > Shadows turns them on).
- **The narrator doesn't read ordinary messages** any more ("You hear faint splashing."): just the quests' narration and arriving on special levels.

## v0.10.0 (alpha) - 2026-10-27

- **Getting an artifact is a moment.** The first time an artifact comes into your hands, time stops, a beam of light comes down on you, the camera circles you in third person and you hold it up over your head, its name in gold at the top. Each artifact is an achievement of its own.
- **Dying is a moment too.** The camera goes out behind you and circles your corpse, "You die..." stands in red in the middle of the screen, and "Do you want your possessions identified?" fades in after a few seconds. It keeps circling behind your gravestone.
- **ASCII mode** (F4, or Options > Graphics): the world built of NetHack's own characters in the IBM EGA's font, at full brightness. Floors of `.`, corridors of `#`, doors `+`, walls of shaded blocks in their colour (solid in view, lighter when remembered), monsters, objects, your weapon and the big map all as characters. **The Rogue level is always drawn this way**, with Epyx Rogue's symbols and colours.
- **Every command on the wheel.** Every wheel ends in More...: Items, Gear, Magic, Move, Here, Info and Game, each opening its commands (rest on one to open it, or let go on it and click). An arrow from the middle shows what you're pointing at.
- **F3 finds any command:** type part of its name or what it does, Enter does it.
- **Lightning flashes white:** lightning bolts, wands of lightning, Mjollnir's strikes and cameras. Fire Brand, Frost Brand, Mjollnir and Magicbane have sound hooks for their hits.
- **Drop some** of a stack: how many is asked first.
- **Apply to yourself** for a stethoscope, mirror, camera or horn.
- **Long worms** can be hit anywhere along their tails, each segment drawn where it is.
- **Sprites face the camera**, not you: right in third person too.
- Sitting on a throne (or offering at an altar, drinking from a fountain...) works with things lying on it; containers' contents are sorted by kind; special levels open to the sky have no ceilings floating over their edges.
- **For modders:** the VoxHack Editor has an Extract sounds tab: open a long recording, mark clips on its waveform (or find them automatically) and save them as sounds, with an optional fade at each end. New hooks: artifact_obtained, artifact_fire/cold/lightning/missiles, lightning_flash, camera_flash.

## v0.9.0 (alpha) - 2026-10-26

- **Levels fade in only once they're drawn.** After stairs, a trap door or a level teleport the screen stays black until the level around you has arrived and been drawn, and it arrives much faster: usually a fraction of a second, with no holes when it fades in.
- **Zapped wands fire at once.** A ray you zap flies straight away even if you stand still (it used to hang until you moved), with a flash where it leaves your hand.
- **Q uses your monster ability** while you're polymorphed: breathe, spit, gaze, hide, spin a web, summon help... The left side of the screen says what it will do ("Q  Breathe"). Without one, Q still invokes what you wield.
- **Melee works while polymorphed.** Every claw and bite of your form now lands where it should; before, often only the first attack (or none) happened. The second hit of two-weapon fighting and martial arts no longer goes missing either.
- **The pause menu** has the Achievements and NetHack Options buttons (moved from the inventory and the Options screen), and its buttons fit their labels.
- **The big map shows which way you face:** an arrow beside you turns as you do. Options > Map icons > "Where they are" draws you and the monsters at your exact positions instead of on the grid.
- **The Astral Plane** is just its rooms, without the rock around them.
- Fixed: "Program in disorder!" after a vault guard led you out.
- Achievements: the conducts are listed under Ascensions.

## v0.8.0 (alpha) - 2026-10-25

- **Achievements.** 126 of them, Steam style: kept for you, not the character, from game to game and from one VoxHack version to the next. Reach Minetown, kill Medusa, wish, be crowned, ascend as each role, race and alignment, ascend with a conduct kept... An achievement pops up at the lower right as you earn it; the Achievements button on the title screen and in the inventory lists them all, the ones you haven't earned yet hidden as "???". Nothing counts in debug or explore mode; a game already under way gets credit for NetHack's own achievements it has.
- **Status conditions are coloured by how bad they are, and the bad ones shake:** deadly ones (Stone, Slime, Strangled, FoodPois, TermIll, Fainting...) red and shaking hard, dangerous ones (Stun, Held, Weak...) orange, the ones in your way (Blind, Conf, Hallu...) yellow, nuisances pale. NetHack's other troubles now show too: Stone, Slime, Strangled, FoodPois, TermIll, InLava, Held, Trapped, Legs, Slippery, Deaf.
- **The Minetown watch has a voice of its own** ("Hey, stop using that fountain!", "Halt, thief!  You're under arrest!").
- **For modders:** the VoxHack Editor has an "achievement_unlocked" sound hook and a "Minetown watch" speaker.

## v0.7.9 (alpha) - 2026-10-24

- **Real shadows.** Monsters, objects and you (in third person) cast a shadow on the floor: the sprite itself, blacked out and projected away from the light, from its bottom corners, turning and slanting as it turns. Options: Shadows (on/off) and Shadow opacity.
- **Sprites without their drawn shadows.** Options > Shadows drawn on sprites > Removed (after a restart) uses a copy of the tile set with the black shadows painted on the monsters and objects taken off.
- **Polearms stab.** Hitting from a distance with a polearm, lance or Snickersnee thrusts the weapon forward. Their reach is your arm's reach times a multiple that grows with your skill, measured in the 3D world, at any angle.
- **Snickersnee's free hit** (once a turn, taking no time) sounds different: slowed, ringing on. Once it's used, a click spends the turn with a swing instead of "The blade doesn't reach there!" over and over.
- **Q invokes** what you wield when it can be invoked (an artifact's power, a crystal ball): "Q  Invoke" shows on the left.
- **Invisibility.** Invisible, you aren't drawn in third person; if you can see invisible, you and the invisible monsters you see are a see-through, crawling fuzz (as Doom's spectres).
- **Poison gas clouds** are a lasting cloud of particles while they last.
- **Chests and boxes always show** in a pile of things, however deep in it.
- **Drop** (Alt wheel) lets you tick several things at once.
- Fixed: the "?" for a monster you can't see (blind, hitting it) went missing or on the wrong square.
- Fort Ludios is hand-built, under its own night sky; new cave dweller pictures.
- **For modders:** the VoxHack Editor's Effects tab has Loops triggers (effects that play without a break over every square of a gas cloud).

## v0.7.8 (alpha) - 2026-10-23

- **Break boulders with a pick-axe:** attack a boulder next to you with a pick-axe or mattock in hand ("The boulder falls apart").
- **Altars show their alignment** even with things lying on them, and change picture when you convert them.
- **The Mines' walls** are cave walls even when you arrive blind.
- **The Big Room under the open sky** (a hand-built area): no ceilings hanging in the air over random ice patches, stairs, melted ice or anything else that changes; the solid rock round an open-sky area stops at wall height instead of standing as a dark cliff.
- New pictures for the altars (each alignment its own), wolves and werewolves, the mumak, the tinning kit and the can of grease.
- Fixed: "You are hurt by fell into a pit!".

## v0.7.7 (alpha) - 2026-10-22

- **Cursed items show red, blessed ones light blue** once you know (the inventory, containers, item menus and the "which item?" lists).
- **The dungeon level is under the mini-map** ("Dlvl:4 (The Gnomish Mines)", with the branch outside the main dungeon), instead of in the line top left.

## v0.7.6 (alpha) - 2026-10-22

- **The Oracle speaks.** Her consultations are read aloud with SAM from where she sits: a minor one's rumor, and a major one's whole oracle.
- **Priests greet you aloud** ("Pilgrim, you enter a sacred place!"). Lines the game puts together as it goes are now spoken in their speaker's voice too.
- **Exploding lights flash the screen.** A yellow light's blast of light (or a black light's kaleidoscopic one) turns the screen white at once, fading away slowly.
- The mail daemon speaks live too; "Delphi" is pronounced properly; new coin sounds.

## v0.7.5 (alpha) - 2026-10-22

- **Minetown has its own music** (and the Big Room). Special levels with a track of their own now play it, instead of their branch's music.
- **Hallways sound like hallways.** Corridors get a tight stone echo of their own, exactly on NetHack's corridor squares; rooms, doorways and the edges of rooms keep the room's sound.
- **A monster's arrow is no longer your doing.** A monster's missile that killed a watchman counted as you murdering him ("You murderer!", luck and alignment lost, the watch's anger), and a monster's potion breaking in a shop was billed to you. Now it's the monster's, as in NetHack.

## v0.7.4 (alpha) - 2026-10-22

- **Hallucinated boulders stay solid.** Hallucinating, a boulder drawn as some random object lost its hitbox and you could walk through it. It now keeps a boulder's full box (push it, squeeze past it, bump into it as ever), whatever it looks like; something merely pictured as a boulder isn't solid.

## v0.7.3 (alpha) - 2026-10-21

- **Jumping.** Hold Space (a tap still waits a turn): the squares you can jump to light up green on the floor - a Knight's L-shaped knight's moves, or any nearby square with jumping boots - and the one you look at glows brighter. Let go to jump there; you hop across. NetHack's own rules decide everything, and when you can't jump right now (burdened, levitating, held...) it says why.
- **Invisible monsters no longer hold you in place.** Stepping where an unseen monster stood was refused and your body put back, again and again: with invisible monsters around you couldn't get away. You now walk in among them, and NetHack tells you something's there.
- **Pushed boulders stay in step.** A boulder could be seen (and bump into) where NetHack no longer had it, a square behind where it really was, blocking your way.

## v0.7.2 (alpha) - 2026-10-21

- **Chatting is reliable.** Right-clicking a peaceful monster always chats with it, and holding right click always offers Chat. Before, a monster right in front of you could be two squares away on NetHack's map, or on your own square, and the right click acted on your own square instead; or it had just stepped aside, and you talked to empty air.
- **The pause menu's tips** sit just left of the menu at any screen size; they could overlap it.

## v0.7.1 (alpha) - 2026-10-21

- **F3: NetHack's commands.** A scrollable list of every command, with its #name, its key and what it does (NetHack's own descriptions). Type any of them in the command line (T). F3 again or Esc closes it. (F3 no longer toggles the fog.)
- **The pause menu's tips** (F2: NetHackWiki, F3: NetHack's commands) sit to the left of the menu.

## v0.7.0 (alpha) - 2026-10-20

- **Level changes fade.** Going up or down stairs, falling or teleporting to another level fades to black, holds still while the new level is built, and fades back in.
- **Falling through a hole or trap door takes half a second:** you drop into it before you land on the level below.
- **Searching for a number of turns (Ctrl+X) plays out like being helpless:** time runs fast forward, you're seen from behind and stand still, a turn at a time, and it stops whenever NetHack would stop it (a monster comes near, you get hurt...), or when you press X.
- **Objects lying on stairs and ladders never hide them:** stairs first seen with something on them were built as plain floor.
- **Wizard mode** (a world with a file named `nhv_debug` in it): K flies and H noclips. Flying, your body is a free camera and the hero stays where it stands; land to go back to it. Noclipping, the hero is invulnerable. `/brightness 0-100` lights the level.
- **For prefab builders:**
  - Area ids are shown without a "#1" on every one.
  - `/area revert` starts the area you're standing in over, undoing every change made to it (in this session and earlier ones).
  - The Wizard's Tower is built from its own areas (part 3); the astral plane has its own sky.

## v0.6.0 (alpha) - 2026-10-20

- **Spoken lines, live.** Shopkeepers, priests, your god, the Wizard of Yendor and some of the game's own texts are read aloud with SAM, the 1982 speech synthesizer, built into the game: it reads the real line as it happens, names and all ("Hello, Ron! Welcome to Asidonhopo's general store!"), from where the speaker stands. Each monster of a kind sounds a little different, female ones higher, big ones deeper. (NetHack options > Spoken lines turns them off.)
- **Sounds come from where they happen.** Monsters' noises, attacks, spells and deaths, doors, drawbridges, boulders, explosions, splashes and breaking potions come from their place, panning and fading with distance. Behind a wall or a closed door they're muffled. (Your own actions stay with you.)
- **Acoustics.** Every place has its own echo: the Mines ring like caves, temples like chapels, corridors are close and dry, big halls ring long, Gehennom sounds hellish, and underwater is muffled. Music stays clear.
- **Monsters killing monsters** (your pet's kills too) make the monster-killed sound.
- **Locked chests offer your lock pick** (or key, or credit card): "Unlock it with your lock pick?", as NetHack options > Locked doors / boxes says.
- **Hallucination's screen waves and colours can be turned off** (NetHack options > Hallucination screen waves and colours; monsters still look wavy). The NetHack options page scrolls.
- Fixes:
  - A click attacks once: a slightly long click could attack (and swing and sound) twice.
  - No "Other things that are here:" window after autopickup; the list down the left shows them.
  - Open holes and pits catch you anywhere in their square, not only at its middle.
- **For modders, in the sound editor:** voices are SAM's (Voice casting: per-speaker SAM voice, variation, effects like echo, reverb, chorus, robot...; a pronunciation dictionary; previews as the game says them), and a new Acoustics tab tunes each kind of place's reverb.

## v0.5.0 (alpha) - 2026-10-19

- **Kicks hit the monster before the items.** A monster in your kick's arc is kicked before any objects, including one sharing your own square.
- **Wavy sprites** (invisible, detected and hallucinated monsters, and those sensed by telepathy) no longer show stray pixels at their edges.
- **The Oracle's centre** is built as designed: doors in hand-built areas keep the blocks built above them, and when the door is on another side the wall built beside it fills its old spot.
- **Map blocks no longer go missing** in the prefab editor (each block is meshed on its own).
- **For prefab builders:**
  - **The level atlas:** `Launchers\VoxHack Level Atlas.bat` asks for a seed and builds every level of that game side by side (terrain only), to see how the prefabs fit together. Fly about with K and H; `/atlas` lists the levels, `/atlas <number>` goes to one, `/atlas ceilings` takes the ceilings off.
  - **`/copy` and `/paste`** in the prefab editor, with `rotate 90|180|270`, `flip x|z` and `noair`.
  - **A Sky block:** invisible, and nothing behind it is drawn; the sky shows there instead.
  - Area plates in the editor use the level's own walls (the Mines' in Minetown, Gehennom's in Orcus Town...), as the game builds them.

## v0.4.0 (alpha) - 2026-10-18

- **The tutorial is back, rewritten for VoxHack.** New characters are asked "Do you want a tutorial?" (Options > NetHack options > Offer the tutorial turns the question off). Its engravings now teach the 3D game's controls: WASD and the mouse, left click to fight, the right click and its wheels, F to pick up, X to search, the 1-5 keys, the inventory, Z for the map, F2 for the wiki.
- **Inscriptions show low in the middle of the screen**, in gold: what's engraved, written or burned where you stand stays there until you step off. ("Something is engraved here" still goes with the messages, and everything is in the log, T.)
- **Iron bars face the right way**, running along the wall or line of bars they're part of, and their see-through sides now turn with them (they were drawn edge-on across north-south passages).
- **Shop signs.** A wooden sign over each shop's door shows the shop's name ("Abitibi's / General Store") once you've seen the door; Minetown's shops have them too. Options > NetHack options > Signs over shop doors turns them off.
- **Levitation floats you.** You hover a little above the ground (over pits, water and the way down too, as NetHack says you can't reach the floor), rise with the steps of a staircase up, and make no footsteps or weapon sway while floating.
- **Picking a place on the map** (teleport control, a detection scroll...) uses the fullscreen map itself, exactly as Z shows it: click a square (it lights up under the pointer), Esc cancels.
- **The fullscreen map draws monsters, objects and features over their floor**, not on black squares: you, your pet, a dropped dagger, stairs, fountains and altars sit on the room or corridor floor under them.
- **Fighting blind works.** Left click hits a monster you can't see (blind, invisible, in the dark) when it's where you swing, as in NetHack ("You hit it.").
- **Telepathy while blind** (from eating a floating eye) shows the monsters it senses through the blindness, across the whole level.
- **Loading a game while blind** shows the blind view, not a black screen.
- **For prefab builders:** a world-building sprite sheet of block textures in the vanilla tile style (bricks, cobbles, planks, grass, roofs, carpet, a bookshelf...) and a World-building tab in the block editor to use them.

## v0.3.0 (alpha) - 2026-10-18

- **Pick up is now F** (it was R). When you're standing on items with nothing else there to use (no stairs, fountain, altar, box...), a right click tap picks them up too.
- **Help in the pause menu.** Esc > Help explains every default key: moving, fighting, the right click and all its wheels (Shift, Alt, Ctrl, E), the other keys, and the function keys.
- **A tip in the pause menu:** F2 opens NetHackWiki on whatever you're pointing at.

## v0.2.1 (alpha) - 2026-10-18

- **Sleeping gas traps put you to sleep again.** NetHack said "A cloud of gas puts you to sleep!" but woke you at once; now you sleep it off (third-person view, Z's and fast-forward while you're out). The same fix covers other things that leave you helpless as you walk, like a sleep ray or a floating eye.
- **Known traps stay visible under items and corpses.** A trap you've found keeps its picture on the floor when something is dropped on it.

## v0.2.0 (alpha) - 2026-10-18

- **NetHackWiki in the game (F2).** Press F2 while looking at a monster, an object or a feature to open its NetHackWiki page, right in the game: headings, colours, lists, links, pictures, infoboxes and tables, with Back/Forward, search and a Home page. F2 again closes it. Every item's menu has a **Wiki** button too, and `/wiki <page>` works from the command line. Pages are fetched live and kept for offline use. Lookups only ever use what you know: an unidentified potion opens the general *Potion* page.
- **Update check.** The title screen tells you when a newer VoxHack is out, with a link to download it (setting `nhv_update_check` turns it off).
- **HUD tidy-up.** Level, gold, AC and experience sit under the HP and Pw bars; the bottom status is one line (attributes, alignment, turns, conditions).
- **Pick-up prompt.** When something lies under you, the list of what's here shows **R  Pick up**, lower on the left, out of the way of messages.
- **Your money flashes gold** whenever gold is picked up or lost.
- **Controls:** F2 is the wiki (it no longer toggles the chat display).

## v0.1.0 (alpha) - 2026-10-18

The first public build: NetHack 3.7 in first person, in a voxel world.
