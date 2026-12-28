"""The game's achievements, ready to set up in Steamworks (App Admin > Stats
& Achievements > Achievements): dist/steam/achievements/ -

    ACHIEVEMENTS.md      one row each: the API name (the game's own id: what
                         it unlocks on Steam - steam.lua), display name,
                         description, whether to hide it (suggested for the
                         late game's spoilers), and its two icons
    import/              for the achievements editor's Bulk Import/Export tab
                         (partner.steamgames.com/doc/features/achievements/ach_guide):
        voxhack-achievements-definitions.csv    API names, spoilers
        voxhack-achievements-localization.csv   names, descriptions
        <id>_ACHIEVED.png    its icon, 256x256: the achievement's sprite
        <id>_UNACHIEVED.png  the same in grey, darker (not yet unlocked)

The list comes from achievements.lua itself (tools/dump_achievements.lua,
run with luajit), the sprites from the sprite sheet (nhv_tiles.png, by
the names in tilenames.lua) - as the game's Achievements screen shows them.

Only those in steam/achievements.txt: a new game may have 100 on Steam at
first, and VoxHack has more. make_steam.py runs this; on its own:

    py -3 -I tools/make_steam_achievements.py
"""
import csv
import json
import os
import re
import shutil
import subprocess

from PIL import Image, ImageOps

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MODS = os.path.join(ROOT, 'game', 'nethackvoxel', 'mods')
OUT = os.path.join(ROOT, 'dist', 'steam', 'achievements')
CHOSEN = os.path.join(ROOT, 'steam', 'achievements.txt')
# (Steam's limit until the game reaches its threshold: raise it then)
LIMIT = 100
LUAJIT = r'C:\msys64\clang64\bin\luajit.exe'
SIZE, SPRITE = 256, 192
BACK = (20, 20, 24)
# (the late game: hidden on Steam until unlocked, so its names don't spoil it)
HIDDEN = {'invocation', 'amulet', 'endgame', 'astral', 'death', 'famine', 'pestilence'}


def achievements():
    out = subprocess.run([LUAJIT, os.path.join(ROOT, 'tools', 'dump_achievements.lua'),
                          os.path.join(MODS, 'nhv', 'achievements.lua')],
                         capture_output=True, text=True, encoding='utf-8', check=True).stdout
    rows = []
    for line in out.splitlines():
        if line.strip():
            i, name, desc, icon, group = (line.split('\t') + [''] * 5)[:5]
            rows.append({'id': i, 'name': name, 'desc': desc, 'icon': icon, 'group': group})
    return rows


def chosen(rows):
    ids = []
    for line in open(CHOSEN, encoding='utf-8'):
        i = line.split('#')[0].strip()
        if i:
            ids.append(i)
    known = {a['id'] for a in rows}
    wrong = [i for i in ids if i not in known] + sorted({i for i in ids if ids.count(i) > 1})
    if wrong:
        raise SystemExit('steam/achievements.txt: unknown or twice: ' + ', '.join(wrong))
    if len(ids) > LIMIT:
        raise SystemExit('steam/achievements.txt: %d achievements, Steam takes %d' % (len(ids), LIMIT))
    return [a for a in rows if a['id'] in ids]


def sheet():
    text = open(os.path.join(MODS, 'nhv_tiles', 'tilenames.lua'), encoding='utf-8').read()
    cols = int(re.search(r'\n  cols = (\d+),', text).group(1))
    body = re.search(r'\n  sheet_names = \{\n(.*?)\n  \},', text, re.S).group(1)
    names = {}
    for i, n in re.findall(r'\[(\d+)\] = ("(?:[^"\\]|\\.)*"),', body):
        names.setdefault(json.loads(n), int(i))
    img = Image.open(os.path.join(MODS, 'nhv_tiles', 'textures', 'nhv_tiles.png')).convert('RGBA')
    return names, cols, img


def icon(img, cols, s):
    x, y = (s % cols) * 16, (s // cols) * 16
    sprite = img.crop((x, y, x + 16, y + 16)).resize((SPRITE, SPRITE), Image.NEAREST)
    out = Image.new('RGBA', (SIZE, SIZE), BACK + (255,))
    out.alpha_composite(sprite, ((SIZE - SPRITE) // 2, (SIZE - SPRITE) // 2))
    return out.convert('RGB')


def main():
    rows = chosen(achievements())
    names, cols, img = sheet()
    if os.path.exists(OUT):
        shutil.rmtree(OUT) # (all of it made here)
    bulk = os.path.join(OUT, 'import')
    os.makedirs(bulk)
    missing = []
    for a in rows:
        s = names.get(a['icon'], names.get(a['icon'] + ' (male)'))
        if s is None:
            missing.append(a['id'])
            s = 0
        unlocked = icon(img, cols, s)
        unlocked.save(os.path.join(bulk, a['id'] + '_ACHIEVED.png'))
        locked = ImageOps.grayscale(unlocked).point(lambda v: int(v * 0.55)).convert('RGB')
        locked.save(os.path.join(bulk, a['id'] + '_UNACHIEVED.png'))
        a['hidden'] = 'yes' if a['id'] in HIDDEN else ''
    with open(os.path.join(bulk, 'voxhack-achievements-definitions.csv'), 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f)
        w.writerow(['api_name', 'setid', 'permission', 'spoiler', 'archived',
                    'progress_stat_name', 'progress_stat_min', 'progress_stat_max'])
        for a in rows:
            w.writerow([a['id'], '', 'Client', 'true' if a['hidden'] else 'false', 'false', '', '', ''])
    with open(os.path.join(bulk, 'voxhack-achievements-localization.csv'), 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f)
        w.writerow(['api_name', 'field', 'english'])
        for a in rows:
            w.writerow([a['id'], 'name', a['name']])
            w.writerow([a['id'], 'description', a['desc']])
    with open(os.path.join(OUT, 'ACHIEVEMENTS.md'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('# VoxHack\'s achievements, for Steamworks\n\n')
        f.write('Edit Steamworks Settings > Stats & Achievements > Achievements, the banner to the new editor, '
                'Bulk Import/Export: upload everything in `import` (2 CSV files, 2 icons each). '
                'Then publish the changes (Publish tab). '
                'By hand: the **API name must be exactly the id below** (the game unlocks it by that name). '
                '"Hidden" (Visibility: Spoiler) is a suggestion: those name late-game things a new player hasn\'t seen.\n\n')
        f.write('%d achievements.\n' % len(rows))
        group = None
        for a in rows:
            if a['group'] != group:
                group = a['group']
                f.write('\n## %s\n\n| API name | Display name | Description | Hidden |\n|---|---|---|---|\n' % group)
            f.write('| `%s` | %s | %s | %s |\n' % (a['id'], a['name'], a['desc'], a['hidden']))
    print('%s: %d achievements' % (OUT, len(rows)) + (' (no sprite found: %s)' % ', '.join(missing) if missing else ''))


if __name__ == '__main__':
    main()
