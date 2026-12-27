"""The complete source code of a build, in one zip: this repository at its
current commit, with its submodules (the modified NetHack and Luanti,
external/nethack and external/luanti) at theirs.

NetHack's licence (dat/license, paragraph 3) lets a non-commercial release
point to where its source can be had, but a commercial one must come with
the complete source. VoxHack is free on Steam too, but this leaves no doubt: make_steam.py puts this zip
in the Steam build (source/). Made with `git archive`, so it holds exactly
what's committed; uncommitted changes are warned about (they'd be in the
game but not in the source).

Both licences also want each file changed from the original to say so, with
the date (NetHack's paragraph 2a, the LGPL's 2b): the zip's copies of the
NetHack and Luanti files VoxHack changed get that notice as their first line,
from the git history (which the zip hasn't got), and VOXHACK-CHANGES.txt in
each lists them all.

    py -3 -I tools/make_source_archive.py <out.zip>
"""
import io
import os
import subprocess
import sys
import tarfile
import zipfile

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
SUBMODULES = ['external/nethack', 'external/luanti']
TOP = 'VoxHack-source'
AUTHOR = 'MrEveryDay98'
# (how a comment is written, by the end of the file's name; a changed file of
# any other kind is only listed)
COMMENTS = [(('.c', '.h', '.cpp', '.glsl', '.rc'), '/* %s */'), (('.lua',), '-- %s'),
            (('CMakeLists.txt', '.cmake'), '# %s')]

README = """VoxHack's source code
=====================

VoxHack-source.zip is the complete source of this build of VoxHack:

  (the top folder)   the game, its tools and the VoxHack core library
                     (github.com/MrEveryDay98/VoxHack, commit {main})
  external/nethack   NetHack 3.7, modified for VoxHack
                     (github.com/MrEveryDay98/NetHack, branch nhv, commit {nethack})
  external/luanti    the Luanti engine, modified for VoxHack
                     (github.com/MrEveryDay98/luanti, branch nhv, commit {luanti})

NetHack is free software under the NetHack General Public License
(external/nethack/dat/license); so is VoxHack, a work based on it. You may
copy, change and share it under that licence's terms. Luanti is under the
LGPL 2.1 or later (external/luanti/LICENSE.txt). CREDITS.md lists every
part and its licence.

Files changed from the originals say so in their first line, with the dates;
VOXHACK-CHANGES.txt in external/nethack and external/luanti lists them.

Building it: see README.md (Windows, MSYS2 clang64).
"""


def git(path, *args):
    return subprocess.run(['git', '-C', os.path.join(ROOT, path)] + list(args),
                          capture_output=True, check=True).stdout


def changes(path):
    """{file: (first, last date changed)}: the original's files VoxHack changed"""
    base = git(path, 'log', '-1', '--perl-regexp', '--author=^(?!MrEveryDay)', '--format=%H').decode().strip()
    if not base:
        sys.exit('no original commit found in ' + path)
    names = set(git(path, 'diff', '--name-only', '--diff-filter=M', base, 'HEAD').decode().splitlines())
    dates, day = {}, None
    for line in git(path, 'log', '--format=@%ad', '--date=short', '--name-only', base + '..HEAD').decode().splitlines():
        if line.startswith('@'):
            day = line[1:]
        elif line in names:
            first, last = dates.get(line, (day, day))
            dates[line] = (min(first, day), max(last, day))
    missing = names - set(dates)
    if missing:
        sys.exit('no date for changed files in %s: %s' % (path, ', '.join(sorted(missing))))
    return dates


def notice(dates):
    first, last = dates
    return 'Modified for VoxHack by %s, %s' % (AUTHOR, first if first == last else '%s to %s' % (first, last))


def marked(name, data, dates):
    for ends, form in COMMENTS:
        if name.endswith(ends):
            eol = b'\r\n' if b'\r\n' in data else b'\n'
            return (form % notice(dates)).encode() + eol + data
    return data


def add_tree(z, path, prefix, changed=None):
    # (git archive's tar, written into the zip under prefix)
    tar = tarfile.open(fileobj=io.BytesIO(git(path, 'archive', '--format=tar', 'HEAD')))
    n = 0
    for m in tar:
        if not m.isfile():
            continue
        info = zipfile.ZipInfo(prefix + m.name, date_time=(2026, 1, 1, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        info.external_attr = (m.mode & 0o777) << 16
        data = tar.extractfile(m).read()
        if changed and m.name in changed:
            data = marked(m.name, data, changed[m.name])
        z.writestr(info, data)
        n += 1
    if changed:
        z.writestr(prefix + 'VOXHACK-CHANGES.txt', 'The original files changed for VoxHack, and when:\r\n\r\n'
                   + ''.join('%s: %s\r\n' % (f, notice(d)) for f, d in sorted(changed.items())))
    return n


def commit(path):
    return git(path, 'rev-parse', '--short', 'HEAD').decode().strip()


def main(out):
    dirty = []
    for path in ['.'] + SUBMODULES:
        # (but the block catalogue, which the game writes itself as it runs)
        changed = [line for line in git(path, 'status', '--porcelain', '--untracked-files=no',
                                        '--ignore-submodules').decode().splitlines()
                   if not line.endswith('mod_data/nhv/blocks_catalog.json')]
        if changed:
            dirty.append(path)
    if dirty:
        print('warning: uncommitted changes in %s - the source zip holds only what is committed'
              % ', '.join(dirty))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    with zipfile.ZipFile(out, 'w', compresslevel=9) as z:
        n = add_tree(z, '.', TOP + '/')
        for sub in SUBMODULES:
            n += add_tree(z, sub, TOP + '/' + sub + '/', changes(sub))
    readme = README.format(main=commit('.'), nethack=commit(SUBMODULES[0]), luanti=commit(SUBMODULES[1]))
    with open(os.path.join(os.path.dirname(os.path.abspath(out)), 'README.txt'), 'w', encoding='utf-8',
              newline='\r\n') as f:
        f.write(readme)
    print('%s: %d files (%.1f MB)' % (out, n, os.path.getsize(out) / 1e6))


if __name__ == '__main__':
    main(sys.argv[1])
