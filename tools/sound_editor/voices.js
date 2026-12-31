// Voices: Tinmouth, the speech synthesizer built into the game, live.
// Voice casting sets each speaker's voice and the pronunciation dictionary;
// each line in "Voices & dialogue" shows how it will be said. Nothing is
// recorded: the game reads the real text as it happens. (Loaded before
// app.js; uses its helpers at run time.)
"use strict";

const Voices = (() => {
  const KEYS = [["pitch", "Pitch", 40, 320, " Hz", "The voice's own height: 62 a giant's, 110 a man's, 230 a tiny creature's"],
    ["speed", "Speed", 50, 200, "%", "Higher is faster"],
    ["mouth", "Mouth", 70, 140, "%", "Shapes the vowels: lower is bigger, higher is smaller"],
    ["throat", "Throat", 70, 140, "%", "Shapes the vowels: lower is bigger, higher is smaller"],
    ["intonation", "Intonation", 0, 200, "%", "How much the pitch rises and falls (0: flat, a robot)"],
    ["breath", "Breath", 0, 100, "%", "The breathy noise in the voice"],
    ["wobble", "Wobble", 0, 200, "%", "The small unsteadiness that makes it alive (0: none)"]];
  let cast = { speakers: {}, lines: {} };
  let voice = { installed: false, voices: {}, effects: {}, presets: {}, dictionary: "" };
  const openSettings = new Set(); // speakers whose settings are open (kept across redraws)
  let dirty = false;
  const redraws = new Map(); // line id -> redraw its dialogue row

  // the casting saves itself shortly after a change; so does the dictionary
  let saveTimer = null, dictTimer = null;
  const touch = () => {
    dirty = true;
    clearTimeout(saveTimer);
    saveTimer = setTimeout(() => save().catch((e) => toast("Couldn't save the voice casting: " + e.message)), 700);
  };
  const saveDict = () => {
    clearTimeout(dictTimer);
    dictTimer = null;
    return api("/api/voice/dictionary", { method: "PUT", json: { text: voice.dictionary } })
      .catch((e) => toast("Couldn't save the dictionary: " + e.message));
  };
  const touchDict = () => {
    clearTimeout(dictTimer);
    dictTimer = setTimeout(saveDict, 700);
  };

  // ---------------------------------------------------------- loading
  async function load() {
    [cast, voice] = await Promise.all([api("/api/cast"), api("/api/voice")]);
    cast.speakers = cast.speakers || {};
    cast.lines = cast.lines || {};
  }

  async function save() {
    if (!dirty) return;
    clearTimeout(saveTimer);
    dirty = false; // changes made while this is saving mark it again
    try {
      await api("/api/cast", { method: "PUT", json: cast });
    } catch (e) {
      dirty = true;
      throw e;
    }
  }

  // ---------------------------------------------------------- helpers
  const speakers = () => {
    const n = {};
    for (const d of catalog.dialogue) n[d.speaker] = (n[d.speaker] || 0) + 1;
    return Object.entries(n).sort((a, b) => b[1] - a[1]);
  };
  const lineCast = (d) => (cast.lines[d.id] && cast.lines[d.id].cast) || d.speaker;
  const tinOf = (name) => (cast.speakers[name] || {}).tin || {};
  function tinCfg(name) {
    const sc = cast.speakers[name] || (cast.speakers[name] = {});
    if (!sc.tin) sc.tin = Object.assign({ voice: "Tinmouth" }, voice.voices.Tinmouth || {});
    return sc.tin;
  }
  // is this line spoken live in the game?
  const isLive = (d) => !!tinOf(lineCast(d)).live;
  // a line's voice: its own named voice, else its speaker's
  function voiceFor(d) {
    const ss = tinOf(lineCast(d));
    const ln = cast.lines[d.id] || {};
    const own = ln.voice && voice.voices[ln.voice] ? Object.assign({}, ss, { voice: ln.voice }, voice.voices[ln.voice]) : ss;
    return ln.mood ? Object.assign({}, own, { mood: ln.mood }) : own;
  }
  // what is said for a line in the editor: its own spoken text, else the
  // catalog text (the game reads the real one, names and all)
  const lineText = (d) => (cast.lines[d.id] && cast.lines[d.id].say) || d.spoken;
  const isCustom = (ss) => { const v = voice.voices[ss.voice]; return !v || KEYS.some(([k]) => ss[k] !== undefined && +ss[k] !== v[k]); };
  const voiceLabel = (ss) => (ss.voice || "Tinmouth") + (isCustom(ss) ? " (custom)" : "");

  function setLine(id, key, value) {
    const ln = cast.lines[id] || (cast.lines[id] = {});
    if (value === undefined || value === null || value === "") delete ln[key]; else ln[key] = value;
    if (!Object.keys(ln).length) delete cast.lines[id];
    touch();
  }

  function redrawLine(id) {
    const f = redraws.get(id);
    if (f) f();
  }

  // ▶: said as the game will (variety: three monsters of the kind)
  async function hear(btn, ss, text, opts = {}) {
    const label = btn.textContent;
    btn.disabled = true;
    btn.textContent = "…";
    try {
      if (dictTimer) await saveDict(); // (previews read the dictionary file)
      const res = await api("/api/voice/sample", { method: "POST", json: Object.assign({ tin: ss, text: text || "" }, opts) });
      playUrl(res.url, "Voice");
    } catch (e) { toast(e.message); }
    btn.disabled = false;
    btn.textContent = label;
  }

  async function showPhonemes(box, text) {
    try {
      if (dictTimer) await saveDict();
      const res = await api("/api/voice/phonemes", { method: "POST", json: { text } });
      box.replaceChildren(el("div", { class: "muted" }, "Read as (copy a part into {…} to fix it):"),
        ...res.pieces.map((p) => el("code", { class: "phon" }, p)));
      box.hidden = false;
    } catch (e) { toast(e.message); }
  }

  // ---------------------------------------------------------- dialogue rows
  function rowControls(d, redraw) {
    redraws.set(d.id, redraw);
    const ln = cast.lines[d.id] || {};
    const live = isLive(d);
    const sc = tinOf(lineCast(d));
    const box = el("div", { class: "gen voice-row" + (live ? " live" : "") });
    const sel = el("select", { "aria-label": "Voice for this line", onchange: (e) => { setLine(d.id, "voice", e.target.value); redrawLine(d.id); } },
      el("option", { value: "" }, `${lineCast(d)}'s voice: ${voiceLabel(sc)}`),
      ...Object.keys(voice.voices).map((v) => el("option", { value: v, selected: v === ln.voice || null }, v)));
    const hearBtn = el("button", { class: "icon", "aria-label": "Hear this line", title: "Hear this line",
      disabled: !voice.installed || null, onclick: () => hear(hearBtn, voiceFor(d), lineText(d)) }, "▶");
    // how it's said (moods.json)
    const moodSel = el("select", { "aria-label": "Mood of this line", title: "How the line is said",
      onchange: (e) => { setLine(d.id, "mood", e.target.value); redrawLine(d.id); } },
      el("option", { value: "" }, "Normal"),
      ...Object.entries(voice.moods || {}).map(([k, label]) => el("option", { value: k, selected: k === ln.mood || null }, label)));
    box.append(el("div", { class: "genpick" }, el("label", {}, el("span", {}, "Voice"), el("div", { class: "with-play" }, sel, hearBtn))),
      el("div", { class: "genpick" }, el("label", {}, el("span", {}, "Mood"), moodSel)),
      el("div", { class: "jobnote" }, live ? "Spoken live in the game."
        : `Not spoken: tick “Speak live” for ${lineCast(d)} in Voice casting.`));
    return box;
  }

  // the line's spoken text: what's said instead of the game's own text
  function spokenEditor(d) {
    const ln = cast.lines[d.id] || {};
    const edited = !!ln.say;
    const det = el("details", { class: "spoken" });
    const summary = el("summary", {}, "Spoken text" + (edited ? " (own text)" : ""),
      d.varies && d.varies.length && !edited ? el("span", { class: "varies" }, "changes in play: " + d.varies.join(", ")) : null,
      ln.cast ? el("span", { class: "castas" }, "voiced as " + ln.cast) : null);
    const ta = el("textarea", { rows: Math.min(10, Math.max(2, Math.ceil(lineText(d).length / 80))),
      "aria-label": "What is said for this line", placeholder: d.spoken,
      oninput: (e) => { setLine(d.id, "say", e.target.value); } });
    ta.value = ln.say || "";
    const castSel = el("select", { "aria-label": "Voice this line as", onchange: (e) => {
      setLine(d.id, "cast", e.target.value === d.speaker ? "" : e.target.value);
      redrawLine(d.id);
    } }, ...speakers().map(([s]) => el("option", { value: s, selected: s === lineCast(d) || null }, s)));
    const phon = el("div", { class: "phonemes", hidden: true });
    const hearBtn = el("button", { class: "small", disabled: !voice.installed || null,
      onclick: () => hear(hearBtn, voiceFor(d), ta.value || d.spoken) }, "▶ Hear");
    det.append(summary,
      el("p", { class: "muted" }, edited ? "This is said instead of the game's text."
        : "Empty: the game's own text is said, with the real names filled in. Write here to have it say something else; {PHONEMES} in braces are read as written."),
      ta, el("div", { class: "spoken-tools" },
        el("label", {}, "Voice as ", castSel), hearBtn,
        el("button", { class: "small", disabled: !voice.installed || null, onclick: () => showPhonemes(phon, ta.value || d.spoken) }, "Show phonemes"),
        el("button", { class: "small", onclick: () => { setLine(d.id, "say", ""); ta.value = ""; } }, "Use the game's text")),
      phon);
    return det;
  }

  // ---------------------------------------------------------- casting tab
  function render() {
    const root = $("#castingBody");
    if (!root) return;
    root.replaceChildren(setupSection(), speakersSection(), dictionarySection());
  }

  function card(title, ok, ...kids) {
    return el("div", { class: "setup-card" + (ok ? " ok" : "") },
      el("h3", {}, el("span", { class: "dot", "aria-hidden": "true" }), title), ...kids);
  }

  function setupSection() {
    return el("section", { class: "cast-sec" }, el("h2", {}, "The voice"), el("div", { class: "setup" },
      card("Tinmouth", voice.installed,
        el("p", {}, "Tinmouth, a small speech synthesizer, is built into the game. A speaker ticked ",
          el("b", {}, "Speak live"), " has every line read as it happens, with the real text: your name, your god, the shopkeeper's name. Nothing is recorded."),
        el("p", { class: "muted" }, "Numbers and symbols are read as words; exclamations come out quicker and higher. Changes reach a running game within a couple of seconds. A line with a recording of its own (Upload) plays that unless its speaker speaks live."),
        slider("Bitcrush, every voice", cast.crush ?? 0, 0, 10, 1, "", (v) => { cast.crush = v; touch(); }, "How rough and lo-fi all the voices are (0: clean)"),
        voice.installed ? null : el("p", { class: "err" }, "Previews need build/voice/voicetool.exe: run tools/deploy.sh to build it."))));
  }

  function slider(label, value, min, max, step, unit, onInput, title) {
    const show = (v) => `${+(+v).toFixed(2)}${unit || ""}`;
    const out = el("span", {}, show(value));
    return el("label", { class: "sl", title: title || null }, el("span", {}, label), el("input", { type: "range", min, max, step, value,
      oninput: (e) => { out.textContent = show(e.target.value); onInput(+e.target.value); } }), out);
  }

  function check(label, on, onChange, title) {
    return el("label", { class: "check", title: title || null }, el("input", { type: "checkbox", checked: on || null,
      onchange: (e) => onChange(e.target.checked) }), " " + label);
  }

  function speakersSection() {
    const rows = [];
    for (const [name] of speakers()) {
      const ss = tinOf(name);
      const lines = catalog.dialogue.filter((d) => lineCast(d) === name);
      const set = (k, v) => { tinCfg(name)[k] = v; touch(); };
      const live = check("Speak live", ss.live, (on) => { set("live", on); render(); redraws.forEach((f) => f()); },
        "The game reads this speaker's lines aloud as they happen");
      const voiceSel = el("select", { "aria-label": "Voice for " + name, onchange: (e) => {
        Object.assign(tinCfg(name), { voice: e.target.value }, voice.voices[e.target.value] || {});
        touch(); render();
      } }, ...Object.keys(voice.voices).map((v) => el("option", { value: v, selected: v === (ss.voice || "Tinmouth") || null }, v + (v === ss.voice && isCustom(ss) ? " (custom)" : ""))));
      const hearBtn = el("button", { class: "icon", "aria-label": "Hear " + name, title: "Hear this voice",
        disabled: !voice.installed || null, onclick: () => hear(hearBtn, tinCfg(name)) }, "▶");
      const varietyBtn = el("button", { class: "small", title: "Three different monsters of this kind, one after another (Variation)",
        disabled: !voice.installed || null, onclick: () => hear(varietyBtn, tinCfg(name), "", { variety: true }) }, "▶ ×3");
      const femaleBtn = el("button", { class: "small", title: "As a female monster says it (Female voice)",
        disabled: !voice.installed || null, onclick: () => hear(femaleBtn, tinCfg(name), "", { female: true }) }, "▶ ♀");
      const base = voice.voices[ss.voice || "Tinmouth"] || voice.voices.Tinmouth || {};
      const settings = el("details", { class: "spk-set", open: openSettings.has(name) || null,
        ontoggle: (e) => { if (e.target.open) openSettings.add(name); else openSettings.delete(name); } },
      el("summary", {}, "Voice settings" + ((ss.effects || []).some((f) => !f.off) ? " · effects" : "")),
      el("div", { class: "spk-set-body" },
        ...KEYS.map(([k, l, lo, hi, unit, tip]) => slider(l, ss[k] ?? base[k] ?? 100, lo, hi, 1, unit, (v) => set(k, v), tip)),
        slider("Brightness", ss.bright ?? 0, -100, 100, 5, "", (v) => set("bright", v), "Lower: duller, warmer; higher: sharper"),
        slider("Hiss", ss.hiss ?? 0, -100, 100, 5, "", (v) => set("hiss", v), "How loud s, sh, f and ch are"),
        slider("Volume", ss.volume ?? 100, 0, 200, 5, "%", (v) => set("volume", v)),
        slider("Variation", ss.variation ?? 25, 0, 100, 5, "%", (v) => set("variation", v),
          "How much each monster of this kind differs from the others (pitch, speed, throat, mouth)"),
        slider("Female voice", ss.female ?? 25, 0, 100, 1, "%", (v) => set("female", v),
          "How much higher a female monster speaks"),
        check("Size changes the voice", ss.size !== false, (on) => set("size", on), "Big monsters deeper, small ones higher"),
        effectsEditor(name)));
      rows.push(el("div", { class: "spk voiced" + (ss.live ? " cast" : "") },
        el("div", { class: "spk-name" }, el("b", {}, name), el("div", { class: "muted" }, `${lines.length} line(s)`)),
        live, el("div", { class: "spk-voice" }, voiceSel, hearBtn, varietyBtn, femaleBtn), settings));
    }
    return el("section", { class: "cast-sec" }, el("h2", {}, "Speakers"),
      el("p", { class: "hint" }, "Tick the speakers to be voiced in the game and pick each one's voice, or shape your own in Voice settings. ▶ plays a sample, ▶ ×3 three monsters of the kind (Variation), ▶ ♀ a female one."),
      el("div", { class: "spk-list" }, ...rows));
  }

  // ------------------------------------------- effects
  // a speaker's effects, applied in order to the voice (in the game too)
  function newEffect(type) {
    const fx = { type };
    for (const p of voice.effects[type].params) fx[p.key] = p.default;
    return fx;
  }

  function effectsEditor(name) {
    const ss = tinOf(name);
    const list = ss.effects || [];
    const change = () => { touch(); render(); };
    const mine = () => tinCfg(name).effects || (tinCfg(name).effects = []);
    const types = Object.entries(voice.effects);
    const rows = list.map((fx, i) => {
      const def = voice.effects[fx.type];
      if (!def) return null;
      return el("div", { class: "fx" + (fx.off ? " off" : "") },
        el("div", { class: "fx-head" },
          el("input", { type: "checkbox", title: "On / off", "aria-label": def.name + " on", checked: !fx.off || null,
            onchange: (e) => { if (e.target.checked) delete mine()[i].off; else mine()[i].off = true; change(); } }),
          el("b", { title: def.tip }, def.name),
          el("button", { class: "icon", "aria-label": "Move up", disabled: i === 0 || null,
            onclick: () => { const l = mine(); [l[i - 1], l[i]] = [l[i], l[i - 1]]; change(); } }, "↑"),
          el("button", { class: "icon", "aria-label": "Move down", disabled: i === list.length - 1 || null,
            onclick: () => { const l = mine(); [l[i + 1], l[i]] = [l[i], l[i + 1]]; change(); } }, "↓"),
          el("button", { class: "icon", "aria-label": "Remove " + def.name, onclick: () => { mine().splice(i, 1); change(); } }, "✕")),
        el("div", { class: "fx-params" }, ...def.params.map((p) =>
          slider(p.label, fx[p.key] ?? p.default, p.min, p.max, p.step, p.unit, (v) => { mine()[i][p.key] = v; touch(); }))));
    });
    const add = el("select", { "aria-label": "Add an effect", onchange: (e) => {
      if (voice.effects[e.target.value]) { mine().push(newEffect(e.target.value)); change(); }
    } }, el("option", { value: "" }, "+ Add an effect…"), ...types.map(([id, d]) => el("option", { value: id, title: d.tip }, d.name)));
    const preset = el("select", { "aria-label": "Start from a preset", onchange: (e) => {
      const p = voice.presets[e.target.value];
      if (!p) return;
      tinCfg(name).effects = JSON.parse(JSON.stringify(p));
      change();
    } }, el("option", { value: "" }, "Start from…"), ...Object.keys(voice.presets).map((n) => el("option", { value: n }, n)));
    const hearBtn = el("button", { class: "small", disabled: !voice.installed || null,
      onclick: () => hear(hearBtn, tinCfg(name)) }, "▶ Hear with effects");
    return el("div", { class: "fx-list" },
      el("div", { class: "fx-title" }, el("b", {}, "Effects"), el("span", { class: "muted" }, "applied in order, live in the game")),
      ...(rows.filter(Boolean).length ? rows.filter(Boolean) : [el("p", { class: "muted" }, "None: the voice as it is.")]),
      el("div", { class: "inline" }, add, preset, hearBtn,
        list.length ? el("button", { class: "small", onclick: () => { tinCfg(name).effects = []; change(); } }, "Clear") : null));
  }

  // ------------------------------------------- pronunciation dictionary
  // pronunciation.txt: "word = replacement" lines; comments are kept as they are
  function parseDict(text) {
    const entries = [];
    text.split("\n").forEach((line, i) => {
      const m = /^\s*([^#=]+?)\s*=\s*([^#]*?)\s*$/.exec(line);
      if (m) entries.push({ line: i, word: m[1], say: m[2] });
    });
    return entries;
  }
  function setEntry(lineNo, word, say) {
    const lines = voice.dictionary.split("\n");
    const text = word ? `${word} = ${say}` : null;
    if (lineNo === null) {
      if (lines.length && lines[lines.length - 1] === "") lines.pop();
      lines.push(text, "");
    } else if (text === null) {
      lines.splice(lineNo, 1);
    } else {
      lines[lineNo] = text;
    }
    voice.dictionary = lines.join("\n");
    touchDict();
  }

  function dictionarySection() {
    const entries = parseDict(voice.dictionary);
    const ss = voice.voices.Tinmouth || {};
    const rows = entries.map((e) => {
      const word = el("input", { type: "text", value: e.word, "aria-label": "Word", onchange: (ev) => { setEntry(e.line, ev.target.value.trim(), say.value.trim()); render(); } });
      const say = el("input", { type: "text", value: e.say, class: "mono", "aria-label": "What is said", onchange: (ev) => { setEntry(e.line, word.value.trim(), ev.target.value.trim()); } });
      const b = el("button", { class: "icon", "aria-label": "Hear " + e.word, disabled: !voice.installed || null, onclick: () => hear(b, ss, word.value) }, "▶");
      return el("div", { class: "dict-row" }, word, el("span", { class: "muted" }, "→"), say, b,
        el("button", { class: "icon", "aria-label": "Remove " + e.word, onclick: () => { setEntry(e.line, "", ""); render(); } }, "✕"));
    });
    const newWord = el("input", { type: "text", placeholder: "Word (e.g. Asidonhopo)", "aria-label": "New word" });
    const newSay = el("input", { type: "text", class: "mono", placeholder: "ah see don hoe poe   or   {AA0 S IY1 D AA0 N HH OW2 P OW2}", "aria-label": "What is said" });
    const before = el("button", { class: "small", disabled: !voice.installed || null, title: "How the word is said now",
      onclick: () => newWord.value && hear(before, ss, newWord.value) }, "▶ As is");
    const tryIt = el("button", { class: "small", disabled: !voice.installed || null, title: "How the replacement is said",
      onclick: () => newSay.value && hear(tryIt, ss, newSay.value) }, "▶ Replacement");
    const phon = el("div", { class: "phonemes", hidden: true });
    const add = el("button", { class: "primary small", onclick: () => {
      const w = newWord.value.trim(), s = newSay.value.trim();
      if (!w || !s) return toast("Fill in the word and what to say instead");
      setEntry(null, w, s); render();
    } }, "Add");
    return el("section", { class: "cast-sec" }, el("h2", {}, "Pronunciation"),
      el("p", { class: "hint" }, "Words the voice gets wrong, and what it says instead, everywhere: a respelling (ah see don hoe poe) or ARPAbet phonemes in braces ({K R IY1 S AX0 S}; a vowel's 1 is the stress). Whole words, any case; plurals and other endings follow."),
      el("div", { class: "dict" }, ...(rows.length ? rows : [el("p", { class: "muted" }, "No words yet.")])),
      el("div", { class: "dict-row new" }, newWord, el("span", { class: "muted" }, "→"), newSay, before, tryIt,
        el("button", { class: "small", disabled: !voice.installed || null, onclick: () => newWord.value && showPhonemes(phon, newWord.value) }, "Phonemes"), add),
      phon);
  }

  return { load, save, render, rowControls, spokenEditor, isLive, isDirty: () => dirty };
})();
