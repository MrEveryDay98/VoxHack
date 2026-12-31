"""Live voices for the VoxHack Editor.

Speakers ticked "Speak live" in Voice casting are voiced by Tinmouth, the
speech synthesizer built into the game's engine (external/luanti/lib/
tinmouth): it reads each line's real text as it happens, so nothing is
recorded here. The editor sets each speaker's voice, edits the pronunciation
dictionary (mods/nhv_sounds/pronunciation.txt) and previews with
build/voice/voicetool.exe (made by tools/deploy.sh from the engine's own
voice code, so a preview sounds as the game will).

voice_cast.json:
  crush:    0-10, how rough every voice is
  speakers: {name: {"tin": {live, voice, pitch (Hz), speed, mouth, throat,
             intonation, breath, wobble (percent), bright, hiss (-100-100),
             volume, variation, female (percent higher), size,
             effects: [{type, <param>: value, off}]}}}
  lines:    {id: {cast (voiced as another speaker), voice (one of the named
             voices), mood (moods.json), say (what's said instead of the
             game's text; may hold {PHONEMES})}}
"""
import json
import os
import struct
import subprocess
import wave

NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
SAMPLE_TEXT = "Hello, adventurer! Welcome to the Dungeons of Doom. Mind the floating eye."
DEFAULT_CAST = {"version": 4, "crush": 4, "speakers": {}, "lines": {}}

# the voices to start from (sound.lua has the same list)
PRESETS = {
    "Tinmouth": {"pitch": 110, "speed": 100, "mouth": 100, "throat": 100, "intonation": 100, "breath": 30, "wobble": 100},
    "Robot": {"pitch": 100, "speed": 100, "mouth": 100, "throat": 100, "intonation": 0, "breath": 0, "wobble": 0},
    "Tiny": {"pitch": 230, "speed": 115, "mouth": 125, "throat": 120, "intonation": 140, "breath": 40, "wobble": 120},
    "Giant": {"pitch": 62, "speed": 80, "mouth": 80, "throat": 85, "intonation": 70, "breath": 50, "wobble": 80},
    "Alien": {"pitch": 170, "speed": 130, "mouth": 140, "throat": 72, "intonation": 200, "breath": 10, "wobble": 200},
}
KEYS = ("pitch", "speed", "mouth", "throat", "intonation", "breath", "wobble")


def _p(key, label, lo, hi, step, default, unit=""):
    return {"key": key, "label": label, "min": lo, "max": hi, "step": step, "default": default, "unit": unit}


# Effects on the voice, applied in order by the engine (voice_speech.cpp
# has the same names, parameters, ranges and defaults).
EFFECTS = {
    "echo": {"name": "Echo", "tip": "Distinct repeats: a cave, a well, a voice from far off.",
             "params": [_p("delay", "Delay", 20, 1500, 10, 250, " ms"), _p("decay", "Decay", 0.05, 0.95, 0.05, 0.4),
                        _p("repeats", "Repeats", 1, 8, 1, 3)]},
    "reverb": {"name": "Reverb", "tip": "A room around the voice, from a closet to a great hall.",
               "params": [_p("room", "Room size", 0, 100, 1, 60, "%"), _p("mix", "Wet", 0, 100, 1, 35, "%")]},
    "chorus": {"name": "Chorus", "tip": "Several voices at once, slightly apart.",
               "params": [_p("depth", "Depth", 0.5, 15, 0.5, 3, " ms"), _p("rate", "Rate", 0.05, 8, 0.05, 0.8, " Hz"),
                          _p("mix", "Wet", 0, 100, 1, 50, "%")]},
    "vibrato": {"name": "Vibrato", "tip": "The pitch wobbles: old, unsteady, unearthly.",
                "params": [_p("depth", "Depth", 0.2, 10, 0.1, 2, " ms"), _p("rate", "Rate", 0.5, 20, 0.5, 5, " Hz")]},
    "tremolo": {"name": "Tremolo", "tip": "The volume wobbles.",
                "params": [_p("rate", "Rate", 0.5, 30, 0.5, 6, " Hz"), _p("depth", "Depth", 0, 100, 1, 50, "%")]},
    "distortion": {"name": "Distortion", "tip": "Overdriven and gritty.",
                   "params": [_p("drive", "Drive", 0, 40, 1, 12, " dB")]},
    "bitcrush": {"name": "Bitcrusher", "tip": "Even more lo-fi: fewer bits, a lower sample rate.",
                 "params": [_p("bits", "Bits", 1, 16, 1, 6), _p("downsample", "Downsample", 1, 16, 1, 2, "x")]},
    "robot": {"name": "Robot", "tip": "Ring modulation: the voice times a tone, a buzzing machine.",
              "params": [_p("freq", "Tone", 10, 2000, 5, 60, " Hz"), _p("mix", "Wet", 0, 100, 1, 70, "%")]},
    "lowpass": {"name": "Low-pass", "tip": "Muffled: behind a door, underwater.",
                "params": [_p("freq", "Cutoff", 100, 10000, 50, 3000, " Hz")]},
    "highpass": {"name": "High-pass", "tip": "Thin and small: a radio, a tiny creature.",
                 "params": [_p("freq", "Cutoff", 20, 5000, 10, 300, " Hz")]},
    "gain": {"name": "Volume", "tip": "Louder or quieter by a fixed amount.",
             "params": [_p("db", "Gain", -30, 30, 0.5, 0, " dB")]},
}

# starting points for a speaker's effects
EFFECT_PRESETS = {
    "Cave": [{"type": "echo", "delay": 320, "decay": 0.45, "repeats": 4}, {"type": "reverb", "room": 55, "mix": 25}],
    "Great hall": [{"type": "reverb", "room": 90, "mix": 45}],
    "Distant voice": [{"type": "lowpass", "freq": 1800}, {"type": "echo", "delay": 500, "decay": 0.35, "repeats": 2},
                      {"type": "gain", "db": -4}],
    "Radio": [{"type": "highpass", "freq": 400}, {"type": "lowpass", "freq": 3000}, {"type": "distortion", "drive": 10}],
    "Ghost": [{"type": "vibrato", "depth": 3, "rate": 3}, {"type": "reverb", "room": 80, "mix": 55},
              {"type": "highpass", "freq": 250}],
    "Robot": [{"type": "robot", "freq": 55, "mix": 80}],
    "Divine": [{"type": "chorus", "depth": 4, "rate": 0.5, "mix": 50}, {"type": "reverb", "room": 95, "mix": 50}],
    "Demonic": [{"type": "distortion", "drive": 14}, {"type": "lowpass", "freq": 2500},
                {"type": "reverb", "room": 70, "mix": 30}],
}


def effect_chain(effects):
    """[{type, param: value...}] -> "echo:delay=250:decay=0.4/reverb:room=60"
    (switched-off effects and unknown ones left out; sound.lua does the same)"""
    out = []
    for fx in effects or []:
        if not isinstance(fx, dict) or fx.get("off") or fx.get("type") not in EFFECTS:
            continue
        parts = [fx["type"]]
        for p in EFFECTS[fx["type"]]["params"]:
            try:
                v = float(fx.get(p["key"], p["default"]))
            except (TypeError, ValueError):
                v = p["default"]
            parts.append("%s=%g" % (p["key"], v))
        out.append(":".join(parts))
    return "/".join(out)


def _clamp(v, lo, hi):
    return max(lo, min(hi, int(float(v) + 0.5)))


def monster_dice(m_id):
    """The same four numbers in [-1, 1] sound.lua gives a monster."""
    h = (m_id * 2654435761) % 4294967296
    out = []
    for _ in range(4):
        d = h % 1000
        h = h // 1000 + d * 7919
        out.append(d / 999 * 2 - 1)
    return out


def settings_for(tin, m_id=0, female=False, moods=None, crush=0):
    """A speaker's voice as the game works it out (sound.lua's
    voice_settings) for a monster (m_id) of that speaker - its variation,
    and higher if female - and the line's mood (tin["mood"], one of moods:
    moods.json), as the fields of the game's "nhv_tin:FIELDS|text"."""
    tin = tin or {}
    base = PRESETS.get(tin.get("voice") or "", PRESETS["Tinmouth"])

    def num(key, default):
        try:
            return float(tin.get(key, default))
        except (TypeError, ValueError):
            return float(default)
    st = {k: num(k, base[k]) for k in KEYS}
    if m_id:
        var = num("variation", 25) / 100
        d1, d2, d3, d4 = monster_dice(m_id)
        st["pitch"] *= 1 - d1 * var * 0.2
        st["speed"] *= 1 - d2 * var * 0.14
        st["throat"] *= 1 + d3 * var * 0.12
        st["mouth"] *= 1 + d4 * var * 0.12
    if female:
        st["pitch"] *= 1 + num("female", 25) / 100
    mood = (moods or {}).get(tin.get("mood") or "") or {}
    fields = [_clamp(st["pitch"], 40, 400), _clamp(st["speed"], 40, 250),
              _clamp(st["mouth"], 60, 150), _clamp(st["throat"], 60, 150),
              _clamp(st["intonation"], 0, 200), _clamp(st["breath"], 0, 100), _clamp(st["wobble"], 0, 200),
              _clamp(crush, 0, 10), int(num("bright", 0)), int(num("hiss", 0)),
              mood.get("emotion", ""), _clamp(mood.get("amount", 100), 0, 200), effect_chain(tin.get("effects"))]
    return ",".join(str(f) for f in fields)


class Voices:
    def __init__(self, root, mod):
        self.mod = mod
        self.cast_path = os.path.join(mod, "voice_cast.json")
        self.dict_path = os.path.join(mod, "pronunciation.txt")
        self.tool = os.path.join(root, "build", "voice", "voicetool.exe")
        self.work = os.path.join(root, "voice_work")
        self.sample_path = os.path.join(self.work, "voice_sample.wav")

    # -- files
    def load_cast(self):
        try:
            with open(self.cast_path, encoding="utf-8") as f:
                cast = json.load(f)
        except (OSError, ValueError):
            cast = json.loads(json.dumps(DEFAULT_CAST))
        for k, v in DEFAULT_CAST.items():
            cast.setdefault(k, json.loads(json.dumps(v)))
        return cast

    def load_dict(self):
        try:
            with open(self.dict_path, encoding="utf-8") as f:
                return f.read()
        except OSError:
            return ""

    def save_dict(self, text):
        tmp = self.dict_path + ".tmp"
        with open(tmp, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        os.replace(tmp, self.dict_path)

    # -- the voice
    def moods(self):
        """moods.json: a line's moods (as the game has them)"""
        try:
            with open(os.path.join(self.mod, "moods.json"), encoding="utf-8") as f:
                return {k: v for k, v in json.load(f).items() if isinstance(v, dict)}
        except (OSError, ValueError):
            return {}

    def installed(self):
        return os.path.exists(self.tool)

    def _run(self, fields, text, extra):
        if not self.installed():
            raise RuntimeError("The preview tool isn't built: run tools/deploy.sh (it makes build/voice/voicetool.exe)")
        return subprocess.run([self.tool, "--dict", self.dict_path, "--voice", fields] + extra,
                              input=text.encode("utf-8"), capture_output=True, creationflags=NO_WINDOW, timeout=60)

    def phonemes(self, text):
        r = self._run("", text or SAMPLE_TEXT, ["--phonemes"])
        return [p for p in r.stdout.decode("utf-8", "replace").splitlines() if p.strip()]

    def sample(self, tin, text, variety=False, female=False):
        """The text (or a sample line) said as the game would, into
        voice_work/voice_sample.wav; variety: three different monsters of
        this speaker, one after another."""
        os.makedirs(self.work, exist_ok=True)
        ids = [101, 2023, 30307] if variety else [0]
        crush = self.load_cast().get("crush", 0)
        frames = b""
        for i, m_id in enumerate(ids):
            part = self.sample_path + ".part"
            r = self._run(settings_for(tin, m_id, female, self.moods(), crush), text or SAMPLE_TEXT, ["--wav", part])
            if r.returncode or not os.path.exists(part):
                raise ValueError("The voice couldn't say that")
            with wave.open(part, "rb") as w:
                frames += w.readframes(w.getnframes())
            os.remove(part)
            if i < len(ids) - 1:
                frames += struct.pack("<h", 0) * int(22050 * 0.4)
        with wave.open(self.sample_path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(22050)
            w.writeframes(frames)
        return self.sample_path
