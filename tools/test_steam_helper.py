"""Test the Steam helper (steam/helper: build/steam/voxhack_steam.exe)
against a stand-in for Valve's steam_api64.dll, built here with clang, which
notes every call. Nothing of Steam's is touched. A few seconds:

    py -3 -I tools/test_steam_helper.py [--keep <folder>]   (keeps the stand-in there)
"""
import os
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
HELPER = os.path.join(ROOT, 'build', 'steam', 'voxhack_steam.exe')
CLANG = r'C:\msys64\clang64\bin\clang++.exe'

# STANDIN_LOG: where calls are noted; STANDIN_FAIL: init | store (its first answer)
STANDIN = r'''
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <set>
#include <string>
#define API extern "C" __declspec(dllexport)
struct Msg { int32_t user; int cb; uint8_t *p; int n; };
struct Stored { uint64_t game; int result; };
static std::set<std::string> done = {"had"};
static int waiting = 0, obj; static bool failed = false; static Stored st;
static void note(const std::string &s) { FILE *f = fopen(getenv("STANDIN_LOG"), "a"); fprintf(f, "%s\n", s.c_str()); fclose(f); }
static bool fail(const char *w) { const char *e = getenv("STANDIN_FAIL"); return e && !strcmp(e, w); }
API int SteamAPI_InitFlat(char *e) { note("init"); if (fail("init")) { strcpy(e, "Steam not running"); return 2; } return 0; }
API void SteamAPI_Shutdown() { note("shutdown"); }
API int32_t SteamAPI_GetHSteamPipe() { return 7; }
API void SteamAPI_ManualDispatch_Init() {}
API void SteamAPI_ManualDispatch_RunFrame(int32_t) {}
API bool SteamAPI_ManualDispatch_GetNextCallback(int32_t, Msg *m) {
	if (!waiting) return false;
	waiting--; st.result = 1;
	if (fail("store") && !failed) { failed = true; st.result = 2; }
	*m = {1, 1102, (uint8_t *)&st, (int)sizeof(st)}; return true; }
API void SteamAPI_ManualDispatch_FreeLastCallback(int32_t) {}
API void *SteamAPI_SteamUserStats_v013() { return &obj; }
API void *SteamAPI_SteamFriends_v018() { return &obj; }
API void *SteamAPI_SteamUtils_v011() { return &obj; }
API uint32_t SteamAPI_ISteamUtils_GetAppID(void *) { return 12345; }
API bool SteamAPI_ISteamUserStats_GetAchievement(void *, const char *n, bool *a) { *a = done.count(n); return strncmp(n, "no_", 3) != 0; }
API bool SteamAPI_ISteamUserStats_SetAchievement(void *, const char *n) { done.insert(n); note(std::string("set ") + n); return true; }
API bool SteamAPI_ISteamUserStats_StoreStats(void *) { note("store"); waiting++; return true; }
API bool SteamAPI_ISteamFriends_SetRichPresence(void *, const char *k, const char *v) { note(std::string("presence ") + k + "=" + (v ? v : "(none)")); return true; }
API void SteamAPI_ISteamFriends_ClearRichPresence(void *) { note("presence cleared"); }
'''


def build(folder):
    src = os.path.join(folder, 'standin.cpp')
    with open(src, 'w') as f:
        f.write(STANDIN)
    env = dict(os.environ, PATH=os.path.dirname(CLANG) + os.pathsep + os.environ['PATH'])
    subprocess.run([CLANG, '-shared', '-static', '-O1', '-o', os.path.join(folder, 'steam_api64.dll'), src],
                   check=True, env=env)
    shutil.copy2(HELPER, folder)


class Run:
    def __init__(self, folder, name, fail=''):
        self.log = os.path.join(folder, name + '.log')
        env = dict(os.environ, STANDIN_LOG=self.log, STANDIN_FAIL=fail)
        self.p = subprocess.Popen([os.path.join(folder, 'voxhack_steam.exe')], stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, env=env)

    def send(self, *lines):
        self.p.stdin.write(''.join(x + '\n' for x in lines).encode())
        self.p.stdin.flush()

    def end(self):
        t = time.time()
        out, _ = self.p.communicate(timeout=10)
        calls = open(self.log).read().splitlines() if os.path.exists(self.log) else []
        return out.decode().split('\n')[:-1], calls, time.time() - t


def main():
    if not os.path.isfile(HELPER):
        sys.exit('no %s: run tools/deploy.sh' % HELPER)
    keep = sys.argv[sys.argv.index('--keep') + 1] if '--keep' in sys.argv else None
    folder = keep or tempfile.mkdtemp(prefix='voxhack_steam_')
    os.makedirs(folder, exist_ok=True)
    bad = []

    def check(what, ok, got=''):
        print(('ok      ' if ok else 'FAILED  ') + what + ('' if ok else ': %r' % (got,)))
        if not ok:
            bad.append(what)
    try:
        build(folder)
        many = ['id%d' % i for i in range(100)]
        a = Run(folder, 'all')
        a.send(*['achieve ' + i for i in many], 'achieve had', 'achieve no_such', 'presence status Al the Rogue, Dlvl 4',
               'presence status', 'nonsense', '')
        b = Run(folder, 'gone')  # (its input just closes, an unlock not stored yet)
        b.send('achieve late')
        c = Run(folder, 'refused', 'init')
        d = Run(folder, 'store_fails', 'store')
        d.send('achieve x')
        e = Run(folder, 'spread')  # (two unlocks 1 s apart: the second waits for the gap)
        e.send('achieve one')
        time.sleep(1.2)
        e.send('achieve two')
        time.sleep(0.8)
        between = open(e.log).read().split().count('store')
        a.send('quit')
        out, calls, took = a.end()
        check('ready, with the app id', out[0] == 'ready 12345', out[:1])
        check('100 unlocks in order', [x for x in calls if x.startswith('set ')] == ['set ' + i for i in many], calls)
        check('stored once for all 100', calls.count('store') == 1 and 'stored 1' in out, calls.count('store'))
        check('one already had, one unknown', 'have had' in out and 'unknown no_such' in out and 'set had' not in calls, out[-4:])
        check('presence set with its spaces, then cleared',
              'presence status=Al the Rogue, Dlvl 4' in calls and 'presence status=(none)' in calls, calls[-6:])
        check('ends on quit, Steam shut down', a.p.returncode == 0 and calls[-1] == 'shutdown' and took < 3, (a.p.returncode, took))
        out, calls, took = b.end()
        check('input closed: stores, then ends', calls.count('store') == 1 and calls[-1] == 'shutdown' and took < 3, (calls, took))
        out, calls, took = c.end()
        check('no Steam: says so and ends', out == ['failed 2 Steam not running'] and c.p.returncode == 1, out)
        out, calls, took = d.end()
        check('a refused store is tried again', calls.count('store') == 2 and out[-2:] == ['stored 2', 'stored 1'], (out, calls))
        out, calls, took = e.end()
        check('stores spaced out, none lost', between == 1 and calls.count('store') == 2, (between, calls))
        os.rename(os.path.join(folder, 'steam_api64.dll'), os.path.join(folder, 'away.dll'))
        out, calls, took = Run(folder, 'nodll').end()
        check('no DLL: says so and ends', out == ['failed no steam_api64.dll'], out)
        os.rename(os.path.join(folder, 'away.dll'), os.path.join(folder, 'steam_api64.dll'))
    finally:
        if not keep:
            shutil.rmtree(folder, ignore_errors=True)
    print('%d failed' % len(bad) if bad else 'all passed')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
