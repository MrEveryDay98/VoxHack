// voicetool: a line said exactly as the game says it, for the VoxHack Editor.
//
// Built by tools/deploy.sh (build/voice/voicetool.exe) from the engine's own
// src/client/sound/voice_speech.cpp (Tinmouth: external/luanti/lib/tinmouth),
// so a preview sounds like the game.
//
//   voicetool [--voice FIELDS] [--dict FILE] (--wav OUT.wav | --phonemes)
//                                                          < text (UTF-8)
//
// FIELDS: the voice as in the game's "nhv_tin:FIELDS|text" (voice_speech.h).
// --wav writes 16-bit mono at 22050 Hz; --phonemes prints the phonemes the
// text is read as. Exit status 1 if there was nothing to say.

#include "voice_speech.h"
#include <fstream>
#include <iostream>
#include <iterator>
#include <sstream>
#include <string>

static void put32(std::ofstream &f, unsigned v) { f.write((const char *)&v, 4); }
static void put16(std::ofstream &f, unsigned short v) { f.write((const char *)&v, 2); }

int main(int argc, char **argv)
{
	std::string voice, dict_path, wav;
	bool phonemes = false;
	for (int i = 1; i < argc; i++) {
		std::string a = argv[i];
		if (a == "--voice" && i + 1 < argc) voice = argv[++i];
		else if (a == "--dict" && i + 1 < argc) dict_path = argv[++i];
		else if (a == "--wav" && i + 1 < argc) wav = argv[++i];
		else if (a == "--phonemes") phonemes = true;
		else {
			std::cerr << "voicetool: unknown option " << a << std::endl;
			return 2;
		}
	}
	std::string text((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
	std::ostringstream ds;
	if (!dict_path.empty()) {
		std::ifstream f(dict_path, std::ios::binary);
		ds << f.rdbuf();
	}
	nhvvoice::Dictionary dict(ds.str());
	if (phonemes) {
		std::string p = nhvvoice::toPhonemes(text, &dict);
		std::cout << p << "\n";
		return p.empty() ? 1 : 0;
	}
	std::vector<short> pcm = nhvvoice::speak(text, nhvvoice::parseSettings(voice), &dict);
	if (pcm.empty())
		return 1;
	std::ofstream f(wav, std::ios::binary);
	unsigned bytes = (unsigned)(pcm.size() * 2);
	f.write("RIFF", 4); put32(f, 36 + bytes); f.write("WAVEfmt ", 8);
	put32(f, 16); put16(f, 1); put16(f, 1); put32(f, nhvvoice::RATE); put32(f, nhvvoice::RATE * 2);
	put16(f, 2); put16(f, 16);
	f.write("data", 4); put32(f, bytes);
	f.write((const char *)pcm.data(), bytes);
	return f ? 0 : 1;
}
