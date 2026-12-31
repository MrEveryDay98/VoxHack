"""Make VoxHack's Steam build: dist/steam/content (what a Steam install holds)
and dist/steam/scripts (the SteamPipe scripts that upload it).

The content is the release (make_release.py) laid out for Steam:

    engine/                     Luanti, NetHack and the game
        nhv_defaults.conf       the game's default settings (not minetest.conf:
                                that's the player's, and a Steam update or
                                "Verify integrity" would put a shipped one back)
    Launchers/                  Reset NetHack Save, Level Atlas
    licenses/, CREDITS.txt, README.txt
    source/                     the complete source (make_source_archive.py):
                                a commercial release must come with it - NetHack's
                                licence, paragraph 3a

Steam starts engine\\bin\\luanti.exe itself (steam/README.md: the launch
option), so there's no shortcut maker and no Play launcher. Also made:
dist/steam/upload.bat.

With "steamworks": true in steam/steam.json, the Steamworks API's
steam_api64.dll is shipped (from the SDK: "sdk" there) with VoxHack's Steam
helper, a separate program, in engine/bin/steam: the game writes it text
lines and it unlocks Steam achievements and shows rich presence
(steam/helper; the zip and itch builds have neither). Then
dist/steam/achievements is made too (make_steam_achievements.py: the list and
icons to set up in Steamworks). Never the DLL next to the game itself: Valve
says its SDK and copyleft code such as NetHack's don't go together
(steam/README.md, section 0).

The app and depot ids are in steam/steam.json (from the Steamworks partner
site). Uploading needs your Steam partner login, so you run it yourself -
upload.bat asks for it, then runs the SDK's steamcmd:

    steamcmd +login <your Steam login> +run_app_build "<...>\\dist\\steam\\scripts\\app_build.vdf" +quit

Usage: python -I tools/make_steam.py [--desc "what's in this build"]
"""
import json
import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_release as rel  # noqa: E402
import make_steam_achievements  # noqa: E402
import make_source_archive  # noqa: E402

ROOT = rel.ROOT
OUT = os.path.join(ROOT, "dist", "steam")
CONTENT = os.path.join(OUT, "content")
SCRIPTS = os.path.join(OUT, "scripts")
HELPER = os.path.join(ROOT, "build", "steam", "voxhack_steam.exe")

# (upload.bat: your Steam login asked, the SDK's steamcmd run)
UPLOAD = """@echo off
rem Upload dist\\steam to Steam (SteamPipe): made by tools/make_steam.py
set /p LOGIN=Your Steam partner login:
"{steamcmd}" +login %LOGIN% +run_app_build "{vdf}" +quit
echo.
echo If it says "Successfully finished": in Steamworks, SteamPipe ^> Builds, set the new build live.
echo If it says ERROR, nothing was uploaded.
pause
"""

# (in a Steam install: Steam starts the game, and keeps shortcuts itself)
NOT_ON_STEAM = ["Create Play Shortcut.bat", os.path.join("Launchers", "Play VoxHack.bat"),
	os.path.join("Launchers", "make_shortcut.ps1"), os.path.join("engine", "minetest.conf")]

# (the prefab, monster and opening editors: the game runs without them -
# init.lua's HAS_EDITORS. Their code stays in source/, which is everything)
EDITORS = [os.path.join("engine", "games", "voxhack", "mods", "nhv", f) for f in (
	"editor.lua", "editor_draw.lua", "editor_tools.lua", "intro_editor.lua", "monsteredit.lua", "palette.lua")]

# (Steam updates the game itself: no "a newer version is on GitHub")
STEAM_CONF = rel.CONF + "nhv_update_check = false\n"

README = """VoxHack
=======

NetHack 3.7 in first person, built on the Luanti engine.

Play it from Steam. Esc > Help in the game lists every key.

Your game is kept in this folder:
  engine\\worlds\\nethack    your character, its save, the high scores
  engine\\minetest.conf      your settings (made when you change one)
Uninstalling the game deletes this folder: copy engine\\worlds\\nethack
somewhere first to keep your character.

Starting over
-------------
Launchers\\Reset NetHack Save.bat deletes your saved character (with the game
closed), so the next game starts a new one. High scores are kept.

The level atlas
---------------
Launchers\\VoxHack Level Atlas.bat asks for a seed (any whole number) and
builds every level of that game side by side, terrain only - to look at how
the dungeon's pieces fit together. K: fly, H: noclip; /atlas lists the
levels, /atlas <number> goes to one, /atlas ceilings takes the ceilings off.

Source code and licences
------------------------
VoxHack is based on NetHack and is not an official NetHack release. It is
free software: you may copy, change and share it under the NetHack General
Public License (licenses folder). Its complete source, with the modified
NetHack and Luanti, is in the source folder. The project's home, where it can
also be downloaded free, is https://github.com/MrEveryDay98/VoxHack
CREDITS.txt lists what the game is made of and under which licence; the
licenses folder has the licence texts.
"""

# (steamcmd takes these files as they are: backslashes single, and no empty
# InstallScript - it stops at one)
APP_BUILD = '''"AppBuild"
{{
	"AppID" "{app}"
	"Desc" "{desc}"
	"ContentRoot" "{content}"
	"BuildOutput" "{output}"
	"Depots"
	{{
		"{depot}" "depot_build.vdf"
	}}
}}
'''

DEPOT_BUILD = '''"DepotBuild"
{{
	"DepotID" "{depot}"
	"FileMapping"
	{{
		"LocalPath" "*"
		"DepotPath" "."
		"Recursive" "1"
	}}
	// (the player's own files: never shipped, never removed by an update)
	"FileExclusion" "engine\\minetest.conf"
	"FileExclusion" "engine\\debug.txt"
}}
'''


def check_engine():
	# (an engine from before nhv_defaults.conf would start with Luanti's own
	# settings: windowed, 72 degrees field of view, blurry textures)
	with open(os.path.join(rel.LUANTI, "bin", "luanti.exe"), "rb") as f:
		if b"nhv_defaults.conf" not in f.read():
			sys.exit("luanti.exe doesn't read nhv_defaults.conf yet: rebuild it (tools/deploy.sh)")


def main():
	rel.check_built()
	check_engine()
	desc = "VoxHack " + rel.commit()
	if "--desc" in sys.argv:
		desc = sys.argv[sys.argv.index("--desc") + 1]
	with open(os.path.join(ROOT, "steam", "steam.json")) as f:
		ids = json.load(f)

	if os.path.exists(OUT):
		shutil.rmtree(OUT)
	os.makedirs(CONTENT)
	rel.stage(CONTENT)
	for p in NOT_ON_STEAM:
		p = os.path.join(CONTENT, p)
		if os.path.exists(p):
			os.remove(p)
	for p in EDITORS:
		os.remove(os.path.join(CONTENT, p)) # (one renamed: stop here, don't ship it)
	rel.write(os.path.join(CONTENT, "engine", "nhv_defaults.conf"), STEAM_CONF, crlf=False)
	rel.write(os.path.join(CONTENT, "README.txt"), README)
	# (Steamworks: the helper program and Valve's API, in a folder of their
	# own - achievements, rich presence)
	sdk = ids.get("sdk", "")
	steamworks = ids.get("steamworks") is True
	stray = os.path.join(CONTENT, "engine", "bin", "steam_api64.dll")
	if os.path.exists(stray):
		os.remove(stray) # (one left in the engine's bin from a test)
	if steamworks:
		src = os.path.join(sdk, "redistributable_bin", "win64", "steam_api64.dll")
		if not os.path.isfile(src):
			sys.exit("no steam_api64.dll at %s: set steam/steam.json's sdk to the Steamworks SDK's sdk folder" % src)
		code = os.path.join(ROOT, "steam", "helper", "voxhack_steam.cpp")
		if not os.path.isfile(HELPER) or os.path.getmtime(HELPER) < os.path.getmtime(code):
			sys.exit("no up-to-date %s: run tools/deploy.sh" % HELPER)
		folder = os.path.join(CONTENT, "engine", "bin", "steam")
		os.makedirs(folder)
		for f in (src, HELPER, os.path.join(ROOT, "steam", "helper", "LICENSE.txt")):
			shutil.copy2(f, folder)
	# (the complete source with it: NetHack's licence wants it there in a
	# commercial release, not only a link to it)
	make_source_archive.main(os.path.join(CONTENT, "source", "VoxHack-source.zip"))

	os.makedirs(SCRIPTS)
	rel.write(os.path.join(SCRIPTS, "app_build.vdf"), APP_BUILD.format(
		app=ids["app_id"], depot=ids["depot_id"], desc=desc.replace('"', "'"),
		content=CONTENT, output=os.path.join(OUT, "output")))
	rel.write(os.path.join(SCRIPTS, "depot_build.vdf"), DEPOT_BUILD.format(depot=ids["depot_id"]))
	steamcmd = os.path.join(sdk, "tools", "ContentBuilder", "builder", "steamcmd.exe")
	rel.write(os.path.join(OUT, "upload.bat"), UPLOAD.format(
		steamcmd=steamcmd, vdf=os.path.join(SCRIPTS, "app_build.vdf")))
	if steamworks:
		shutil.copy2(os.path.join(ROOT, "steam", "rich_presence.vdf"), os.path.join(OUT, "rich_presence.vdf"))
		make_steam_achievements.main()
	print("Steamworks (achievements, rich presence): %s" % ("in" if steamworks else "left out (steam/steam.json)"))

	size = sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(CONTENT) for f in fs)
	print("%s (%.1f MB)" % (CONTENT, size / 1e6))
	if str(ids["app_id"]).startswith("0"):
		print("note: steam/steam.json still has placeholder ids - put your app and depot ids in it")
	print("upload: run %s" % os.path.join(OUT, "upload.bat"))


if __name__ == "__main__":
	main()
