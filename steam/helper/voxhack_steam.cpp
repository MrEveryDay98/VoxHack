// SPDX-License-Identifier: MIT
// Copyright (c) 2026 MrEveryDay98
//
// voxhack_steam: passes text lines from its standard input on to Steam
// (README.md: the lines). A program of its own, with nothing of the game's in
// it; the Steamworks API (steam_api64.dll, beside it) is loaded at runtime.

#include <windows.h>
#include <cstdint>
#include <string>

// the Steamworks flat API's functions this uses (SDK 1.65: steam_api.h,
// steam_api_flat.h)
struct CallbackMsg { int32_t user; int callback; uint8_t *param; int size; };
struct StatsStored { uint64_t game; int result; };
static const int STATS_STORED = 1102; // UserStatsStored_t

static int (__cdecl *InitFlat)(char *err);
static void (__cdecl *Shutdown)();
static int32_t (__cdecl *GetPipe)();
static void (__cdecl *DispatchInit)();
static void (__cdecl *RunFrame)(int32_t pipe);
static bool (__cdecl *NextCallback)(int32_t pipe, CallbackMsg *msg);
static void (__cdecl *FreeCallback)(int32_t pipe);
static void *(__cdecl *UserStats)();
static void *(__cdecl *Friends)();
static void *(__cdecl *Utils)();
static uint32_t (__cdecl *GetAppID)(void *utils);
static bool (__cdecl *GetAchievement)(void *stats, const char *name, bool *achieved);
static bool (__cdecl *SetAchievement)(void *stats, const char *name);
static bool (__cdecl *StoreStats)(void *stats);
static bool (__cdecl *SetPresence)(void *friends, const char *key, const char *value);
static void (__cdecl *ClearPresence)(void *friends);

static const ULONGLONG TOGETHER = 300; // ms: unlocks this close are stored together
static const ULONGLONG STORE_GAP = 10000; // at least this between two stores
static const ULONGLONG RETRY_GAP = 60000; // and after one that failed

static HANDLE s_in, s_out;
static void *s_stats, *s_friends;
static bool s_dirty, s_storing;
static ULONGLONG s_changed, s_next_store;

static void say(const std::string &line)
{
	std::string s = line + "\n";
	DWORD n;
	WriteFile(s_out, s.data(), (DWORD)s.size(), &n, nullptr);
}

template <typename T>
static bool get(HMODULE dll, T &f, const char *name)
{
	f = reinterpret_cast<T>(reinterpret_cast<void *>(GetProcAddress(dll, name)));
	return f != nullptr;
}

static bool load(std::string &why)
{
	wchar_t path[MAX_PATH];
	DWORD n = GetModuleFileNameW(nullptr, path, MAX_PATH);
	std::wstring file(path, n);
	file = file.substr(0, file.find_last_of(L"\\/") + 1) + L"steam_api64.dll";
	// (only the one beside this program)
	HMODULE dll = n && n < MAX_PATH ? LoadLibraryW(file.c_str()) : nullptr;
	if (!dll) {
		why = "no steam_api64.dll";
		return false;
	}
	if (!(get(dll, InitFlat, "SteamAPI_InitFlat") && get(dll, Shutdown, "SteamAPI_Shutdown")
			&& get(dll, GetPipe, "SteamAPI_GetHSteamPipe")
			&& get(dll, DispatchInit, "SteamAPI_ManualDispatch_Init")
			&& get(dll, RunFrame, "SteamAPI_ManualDispatch_RunFrame")
			&& get(dll, NextCallback, "SteamAPI_ManualDispatch_GetNextCallback")
			&& get(dll, FreeCallback, "SteamAPI_ManualDispatch_FreeLastCallback")
			&& get(dll, UserStats, "SteamAPI_SteamUserStats_v013")
			&& get(dll, Friends, "SteamAPI_SteamFriends_v018")
			&& get(dll, Utils, "SteamAPI_SteamUtils_v011")
			&& get(dll, GetAppID, "SteamAPI_ISteamUtils_GetAppID")
			&& get(dll, GetAchievement, "SteamAPI_ISteamUserStats_GetAchievement")
			&& get(dll, SetAchievement, "SteamAPI_ISteamUserStats_SetAchievement")
			&& get(dll, StoreStats, "SteamAPI_ISteamUserStats_StoreStats")
			&& get(dll, SetPresence, "SteamAPI_ISteamFriends_SetRichPresence")
			&& get(dll, ClearPresence, "SteamAPI_ISteamFriends_ClearRichPresence"))) {
		why = "steam_api64.dll is missing functions (another SDK version?)";
		return false;
	}
	char err[1024] = {0};
	int r = InitFlat(err);
	if (r != 0) {
		why = std::to_string(r) + " " + err;
		return false;
	}
	DispatchInit();
	s_stats = UserStats();
	s_friends = Friends();
	if (!s_stats || !s_friends) {
		why = "Steam's interfaces are missing";
		Shutdown();
		return false;
	}
	return true;
}

static void callbacks()
{
	int32_t pipe = GetPipe();
	RunFrame(pipe);
	CallbackMsg msg;
	while (NextCallback(pipe, &msg)) {
		if (msg.callback == STATS_STORED && msg.size >= (int)sizeof(int) + 8) {
			int result = reinterpret_cast<StatsStored *>(msg.param)->result;
			s_storing = false;
			say("stored " + std::to_string(result));
			if (result != 1) {
				s_dirty = true;
				s_next_store = GetTickCount64() + RETRY_GAP;
			}
		}
		FreeCallback(pipe);
	}
}

static void store()
{
	s_dirty = false;
	s_storing = StoreStats(s_stats);
	s_next_store = GetTickCount64() + (s_storing ? STORE_GAP : RETRY_GAP);
	if (!s_storing) {
		s_dirty = true;
		say("stored 0");
	}
}

// one line; false: quit
static bool handle(const std::string &line)
{
	size_t a = line.find(' ');
	std::string word = line.substr(0, a);
	std::string rest = a == std::string::npos ? "" : line.substr(a + 1);
	if (word == "quit")
		return false;
	if (word == "achieve" && !rest.empty()) {
		bool achieved = false;
		if (!GetAchievement(s_stats, rest.c_str(), &achieved)) {
			say("unknown " + rest);
		} else if (achieved) {
			say("have " + rest);
		} else if (SetAchievement(s_stats, rest.c_str())) {
			say("set " + rest);
			s_dirty = true;
			s_changed = GetTickCount64();
		} else {
			say("unknown " + rest);
		}
	} else if (word == "presence") {
		if (rest.empty()) {
			ClearPresence(s_friends);
		} else {
			size_t b = rest.find(' ');
			std::string value = b == std::string::npos ? "" : rest.substr(b + 1);
			SetPresence(s_friends, rest.substr(0, b).c_str(), value.empty() ? nullptr : value.c_str());
		}
	}
	return true;
}

int WINAPI WinMain(HINSTANCE, HINSTANCE, LPSTR, int)
{
	s_in = GetStdHandle(STD_INPUT_HANDLE);
	s_out = GetStdHandle(STD_OUTPUT_HANDLE);
	if (!s_in || s_in == INVALID_HANDLE_VALUE || GetFileType(s_in) != FILE_TYPE_PIPE)
		return 2; // (started by hand: nobody to listen to)
	std::string why;
	if (!load(why)) {
		say("failed " + why);
		return 1;
	}
	say("ready " + std::to_string(GetAppID(Utils())));

	std::string text;
	bool on = true;
	while (on) {
		DWORD waiting = 0;
		if (!PeekNamedPipe(s_in, nullptr, 0, nullptr, &waiting, nullptr))
			break; // (the game has gone)
		if (waiting) {
			char buf[4096];
			DWORD n = 0;
			if (!ReadFile(s_in, buf, sizeof(buf), &n, nullptr) || !n)
				break;
			text.append(buf, n);
			size_t e;
			while (on && (e = text.find('\n')) != std::string::npos) {
				std::string line = text.substr(0, e);
				text.erase(0, e + 1);
				if (!line.empty() && line.back() == '\r')
					line.pop_back();
				on = handle(line);
			}
			continue;
		}
		callbacks();
		ULONGLONG now = GetTickCount64();
		if (s_dirty && !s_storing && now >= s_changed + TOGETHER && now >= s_next_store)
			store();
		Sleep(50);
	}
	// (what's left stored, its answer waited for a moment: Steam keeps it and
	// sends it later if this one doesn't get through)
	if (s_dirty)
		store();
	for (ULONGLONG end = GetTickCount64() + 1500; s_storing && GetTickCount64() < end; Sleep(25))
		callbacks();
	ClearPresence(s_friends);
	Shutdown();
	return 0;
}
