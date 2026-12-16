// Sky builder (the Sky tab): Quake-style clouds - two scrolling layers,
// generated (layered noise) or pictures, on one flat plane overhead - over
// a plain colour or the day and night sky; and which level gets which sky.
// Saved to mods/nhv_sky/skies.json; the game picks changes up while it
// runs. The preview draws the clouds as the game's shader does
// (client/shaders/nhv_sky_shader); drag it to look around.
"use strict";

const Sky = (() => {
  const LAYER_DEFAULT = {
    kind: "generated", texture: "", speed: [0.01, 0.005], scale: 1, opacity: 1, tint: "#FFFFFF",
    see_through_black: false, coverage: 0.5, softness: 0.15, detail: 4, shade: "#666673",
  };
  const SKY_DEFAULT = {
    id: "sky", name: "New sky",
    layers: [Object.assign({}, LAYER_DEFAULT),
      Object.assign({}, LAYER_DEFAULT, { speed: [0.02, 0.01], scale: 2, opacity: 0.8, coverage: 0.3, softness: 0.1 })],
    horizon: { color: "#000000", fade: 0.6 }, pixels: 64, fog_color: "#000000",
    daynight: false, sun: true, moon: true, stars: true, stars_always: false, cloud_brightness: 1,
    lightning: { on: false, rate: 4, sound: true },
    vortex: { on: false, twist: 1.5, spin: 6, size: 0.6 },
    daylight: { mode: "off", day: 1, night: 0 },
  };
  const LAYER_NAMES = ["Back layer", "Front layer"];

  let data = { version: 1, skies: [], levels: {} };
  let textures = [];
  let levelNames = [];
  let sel = 0;
  let dirty = false;

  const clone = (o) => JSON.parse(JSON.stringify(o));
  const touch = () => { dirty = true; $("#skySave").disabled = false; $("#skyDirty").hidden = false; };

  // (older skies.json entries: fill in what's missing)
  function fill(s) {
    for (const [k, v] of Object.entries(SKY_DEFAULT)) if (s[k] === undefined) s[k] = clone(v);
    s.layers = (s.layers || []).slice(0, 2);
    while (s.layers.length < 2) s.layers.push(clone(LAYER_DEFAULT));
    s.layers.forEach((l) => { for (const [k, v] of Object.entries(LAYER_DEFAULT)) if (l[k] === undefined) l[k] = clone(v); });
    return s;
  }

  async function load() {
    const res = await api("/api/sky");
    data = res.data;
    data.skies.forEach(fill);
    textures = res.textures || [];
    levelNames = res.levels || [];
    render();
  }

  async function save() {
    try {
      const res = await api("/api/sky", { method: "PUT", json: data });
      data.skies = res.skies;
      data.levels = res.levels;
      data.retro16 = res.retro16;
      dirty = false;
      $("#skySave").disabled = true;
      $("#skyDirty").hidden = true;
      toast("Saved. The game picks it up within a second.");
      render();
    } catch (e) { toast("Not saved: " + e.message); }
  }

  // ------------------------------------------------------------ preview (WebGL)
  const VERT = `attribute vec2 pos; void main() { gl_Position = vec4(pos, 0.0, 1.0); }`;
  // (the clouds as client/shaders/nhv_sky_shader draws them; behind them a
  // plain colour, or a rough day/night sky for the preview)
  const FRAG = `precision highp float;
uniform sampler2D t0; uniform sampler2D t1;
uniform vec4 l0; uniform vec4 l1; uniform vec4 tint0; uniform vec4 tint1;
uniform vec4 oct[6]; // (generated clouds: each octave's scroll, 0..1024 cells - as the game's)
uniform vec4 gen0; uniform vec4 gen1; uniform vec4 shade0; uniform vec4 shade1;
uniform vec4 hz; uniform vec4 misc; uniform vec3 bg; uniform vec3 bgTop; uniform vec4 glow;
uniform vec2 res; uniform float yaw; uniform float pitch; uniform float stars;
uniform vec4 vortex; // twist (radians, in the middle), turned by now, size - as the game's
// retro mode, as the game's second stage shader (second_stage/opengl_fragment
// .glsl) has it: x 0 off, 1 VGA's 256 colours, 2 NetHack's 16; y the
// 16-colour sky's time-of-day colours on; z how far into the next ones
uniform vec4 retro;
uniform vec3 rHorA; uniform vec3 rSkyA; uniform vec3 rHorB; uniform vec3 rSkyB;
uniform vec3 vga[242]; uniform vec3 tiles[15]; uniform vec3 ega[15];
vec2 swirl(vec2 p) {
  if (vortex.x == 0.0 && vortex.y == 0.0) return p;
  float k = exp(-length(p) / max(vortex.z, 0.01));
  float a = vortex.y + vortex.x * k;
  return vec2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y);
}
float hash(vec2 p) { p = mod(p, 1024.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p), u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p, float octaves, bool front) {
  float v = 0.0, amp = 0.5, total = 0.0;
  for (int k = 0; k < 6; k++) {
    if (float(k) >= octaves) break;
    v += noise(p + (front ? oct[k].zw : oct[k].xy)) * amp; total += amp; p *= 2.03; amp *= 0.5;
  }
  return v / max(total, 0.001);
}
vec4 layer(sampler2D tex, vec2 p, vec4 L, vec4 tint, vec4 gen, vec4 shade, bool front) {
  vec2 uv = p * L.z + L.xy;
  if (misc.x > 0.0) uv = (floor(uv * misc.x) + 0.5) / misc.x;
  if (gen.x > 0.5) {
    float n = fbm(uv * 4.0, gen.w, front), edge = 1.0 - gen.y;
    float a = smoothstep(edge, edge + max(gen.z, 0.01), n);
    vec3 col = mix(shade.rgb, tint.rgb, smoothstep(edge, edge + max(gen.z, 0.01) * 2.0 + 0.15, n));
    return vec4(col, a * L.w);
  }
  vec4 c = texture2D(tex, uv);
  float a = c.a * L.w;
  if (tint.a > 0.5) a *= step(0.02, max(c.r, max(c.g, c.b)));
  return vec4(c.rgb * tint.rgb, a);
}
vec4 scene() {
  vec2 uv = (gl_FragCoord.xy / res) * 2.0 - 1.0;
  uv.x *= res.x / res.y;
  vec3 d = normalize(vec3(uv * 0.75, 1.0));
  float cp = cos(pitch), sp = sin(pitch);
  d = vec3(d.x, d.y * cp + d.z * sp, -d.y * sp + d.z * cp);
  float cy = cos(yaw), sy = sin(yaw);
  d = vec3(d.x * cy + d.z * sy, d.y, -d.x * sy + d.z * cy);
  vec3 sky = mix(bg, bgTop, smoothstep(0.0, 0.6, d.y));
  if (stars > 0.0 && d.y > 0.0) {
    vec2 sp2 = floor(d.xz / (d.y + 0.3) * 180.0);
    if (hash(sp2) > 0.997) sky += vec3(stars);
  }
  if (d.y < -0.02) return vec4(mix(bg, vec3(0.06), 0.85), 0.0); // (the ground: a = 0)
  if (d.y <= 0.0) return vec4(sky, 1.0);
  vec2 p = swirl(d.xz / d.y * 0.25);
  vec4 back = layer(t0, p, l0, tint0, gen0, shade0, false);
  vec4 front = layer(t1, p, l1, tint1, gen1, shade1, true);
  float a = back.a + front.a * (1.0 - back.a);
  vec3 col = (back.rgb * back.a * (1.0 - front.a) + front.rgb * front.a) / max(a, 0.001);
  float low = 1.0 - smoothstep(0.05, 0.45, d.y);
  col = mix(col, hz.rgb, low * hz.a);
  a *= smoothstep(0.04, 0.28, d.y);
  col *= mix(vec3(1.0), glow.rgb * 1.5, glow.a);
  return vec4(mix(sky, col * misc.y, a), 1.0);
}
float bayer(vec2 p) {
  int x = int(mod(p.x, 4.0)), y = int(mod(p.y, 4.0)), i = y * 4 + x;
  float v = 0.0;
  for (int k = 0; k < 16; k++) {
    if (k == i) v = k == 0 ? 0. : k == 1 ? 8. : k == 2 ? 2. : k == 3 ? 10. : k == 4 ? 12. : k == 5 ? 4. : k == 6 ? 14. : k == 7 ? 6.
      : k == 8 ? 3. : k == 9 ? 11. : k == 10 ? 1. : k == 11 ? 9. : k == 12 ? 15. : k == 13 ? 7. : k == 14 ? 13. : 5.;
  }
  return (v + 0.5) / 16.0;
}
// (as the game's NHV_HUE: the nearest of 15 by hue, however bright; its brightness)
vec4 hue15(vec3 c, bool egas) {
  float m = max(c.r, max(c.g, c.b));
  vec3 n = c / max(m, 0.0001), best = vec3(1.0);
  float bd = 1e9, bm = 1.0;
  for (int k = 0; k < 15; k++) {
    vec3 p = egas ? ega[k] : tiles[k];
    float pm = max(p.r, max(p.g, p.b));
    vec3 dd = n - p / pm;
    float e = dot(dd, dd) + 0.05 * (m - pm) * (m - pm);
    if (e < bd) { bd = e; best = p; bm = pm; }
  }
  return vec4(best, bm);
}
vec3 sky16(vec3 c, float threshold) {
  float m = max(c.r, max(c.g, c.b));
  if (m < 0.02) return vec3(0.0);
  vec4 b = hue15(c, true);
  return threshold < clamp(m / b.w, 0.0, 1.0) ? b.rgb : vec3(0.0);
}
vec3 tiles16(vec3 c) {
  float m = max(c.r, max(c.g, c.b));
  vec4 b = hue15(c, false);
  float t = m / b.w;
  if (t >= 0.4) return b.rgb;
  if (t >= 0.15 && mod(floor(gl_FragCoord.x) + floor(gl_FragCoord.y), 2.0) < 0.5) return b.rgb;
  return vec3(0.0);
}
vec3 tiles256(vec3 c, float threshold) {
  float m = max(c.r, max(c.g, c.b));
  if (m < 0.01) return vec3(0.0);
  vec4 b = hue15(c, false);
  return b.rgb * clamp(floor(clamp(m / b.w, 0.0, 1.0) * 15.0 + threshold), 0.0, 15.0) / 15.0;
}
vec3 vga256(vec3 c) {
  const vec3 w = vec3(0.30, 0.59, 0.11);
  vec3 best = vec3(0.0);
  float bd = 1e9;
  for (int k = 0; k < 242; k++) {
    vec3 dd = c - vga[k];
    float e = dot(w, dd * dd);
    if (e < bd) { bd = e; best = vga[k]; }
  }
  return best;
}
void main() {
  vec4 s = scene();
  if (retro.x < 0.5) { gl_FragColor = vec4(s.rgb, 1.0); return; }
  float t = bayer(gl_FragCoord.xy); // (dithering at its usual amount)
  vec3 c = s.rgb;
  if (s.a < 0.5) {
    c = retro.x > 1.5 ? tiles16(c) : tiles256(c, t); // (the ground: the world's colours)
  } else if (retro.x > 1.5 && retro.y > 0.5) {
    // (the colours for the time of day, where the sky's its own colour
    // between its horizon and top - each pixel one or the other by how
    // high it is, the next ones dithered in)
    vec3 h = rHorA, dd = rSkyA - h;
    float q = dot(dd, dd) > 0.0001 ? clamp(dot(c - h, dd) / dot(dd, dd), 0.0, 1.0) : 1.0;
    if (length(c - (h + dd * q)) < 0.035) {
      bool top = t < q;
      bool next = bayer(gl_FragCoord.yx + vec2(1.0, 2.0)) < retro.z;
      c = next ? (top ? rSkyB : rHorB) : (top ? rSkyA : rHorA);
    } else {
      c = sky16(c, t);
    }
  } else if (retro.x > 1.5) {
    c = sky16(c, t);
  } else {
    c = vga256(clamp(c + (t - 0.5) * 0.12, 0.0, 1.0));
  }
  gl_FragColor = vec4(c, 1.0);
}`;

  // (retro mode's colours, as the game's shader has them: VGA's 256 - less
  // the 14 the same twice - NetHack's tiles' 15 and black, and EGA's 15 for
  // the sky in 16-colour mode)
  const VGA = [
    0, 0, 0, 0.569, 0.278, 0, 0.424, 0.569, 0.714, 0.8, 0.31, 0, 0.843, 0.843, 0.843, 1, 0, 0,
    1, 0.424, 0, 1, 1, 1, 0, 0, 1, 1, 0.714, 0.569, 0.282, 0.424, 0.424, 0, 0.714, 1,
    0, 0.569, 0, 1, 1, 0, 1, 0, 1, 0.424, 1, 0, 0.079, 0.079, 0.079, 0.127, 0.127, 0.127,
    0.175, 0.175, 0.175, 0.222, 0.222, 0.222, 0.27, 0.27, 0.27, 0.317, 0.317, 0.317, 0.381, 0.381, 0.381, 0.444, 0.444, 0.444,
    0.508, 0.508, 0.508, 0.571, 0.571, 0.571, 0.635, 0.635, 0.635, 0.714, 0.714, 0.714, 0.794, 0.794, 0.794, 0.889, 0.889, 0.889,
    0.254, 0, 1, 0.492, 0, 1, 0.746, 0, 1, 1, 0, 0.746, 1, 0, 0.492, 1, 0, 0.254,
    1, 0.254, 0, 1, 0.492, 0, 1, 0.746, 0, 0.746, 1, 0, 0.492, 1, 0, 0.254, 1, 0,
    0, 1, 0, 0, 1, 0.254, 0, 1, 0.492, 0, 1, 0.746, 0, 1, 1, 0, 0.746, 1,
    0, 0.492, 1, 0, 0.254, 1, 0.492, 0.492, 1, 0.619, 0.492, 1, 0.746, 0.492, 1, 0.873, 0.492, 1,
    1, 0.492, 1, 1, 0.492, 0.873, 1, 0.492, 0.746, 1, 0.492, 0.619, 1, 0.492, 0.492, 1, 0.619, 0.492,
    1, 0.746, 0.492, 1, 0.873, 0.492, 1, 1, 0.492, 0.873, 1, 0.492, 0.746, 1, 0.492, 0.619, 1, 0.492,
    0.492, 1, 0.492, 0.492, 1, 0.619, 0.492, 1, 0.746, 0.492, 1, 0.873, 0.492, 1, 1, 0.492, 0.873, 1,
    0.492, 0.746, 1, 0.492, 0.619, 1, 0.714, 0.714, 1, 0.778, 0.714, 1, 0.857, 0.714, 1, 0.921, 0.714, 1,
    1, 0.714, 1, 1, 0.714, 0.921, 1, 0.714, 0.857, 1, 0.714, 0.778, 1, 0.714, 0.714, 1, 0.778, 0.714,
    1, 0.857, 0.714, 1, 0.921, 0.714, 1, 1, 0.714, 0.921, 1, 0.714, 0.857, 1, 0.714, 0.778, 1, 0.714,
    0.714, 1, 0.714, 0.714, 1, 0.778, 0.714, 1, 0.857, 0.714, 1, 0.921, 0.714, 1, 1, 0.714, 0.921, 1,
    0.714, 0.857, 1, 0.714, 0.778, 1, 0, 0, 0.444, 0.111, 0, 0.444, 0.222, 0, 0.444, 0.333, 0, 0.444,
    0.444, 0, 0.444, 0.444, 0, 0.333, 0.444, 0, 0.222, 0.444, 0, 0.111, 0.444, 0, 0, 0.444, 0.111, 0,
    0.444, 0.222, 0, 0.444, 0.333, 0, 0.444, 0.444, 0, 0.333, 0.444, 0, 0.222, 0.444, 0, 0.111, 0.444, 0,
    0, 0.444, 0, 0, 0.444, 0.111, 0, 0.444, 0.222, 0, 0.444, 0.333, 0, 0.444, 0.444, 0, 0.333, 0.444,
    0, 0.222, 0.444, 0, 0.111, 0.444, 0.222, 0.222, 0.444, 0.27, 0.222, 0.444, 0.333, 0.222, 0.444, 0.381, 0.222, 0.444,
    0.444, 0.222, 0.444, 0.444, 0.222, 0.381, 0.444, 0.222, 0.333, 0.444, 0.222, 0.27, 0.444, 0.222, 0.222, 0.444, 0.27, 0.222,
    0.444, 0.333, 0.222, 0.444, 0.381, 0.222, 0.444, 0.444, 0.222, 0.381, 0.444, 0.222, 0.333, 0.444, 0.222, 0.27, 0.444, 0.222,
    0.222, 0.444, 0.222, 0.222, 0.444, 0.27, 0.222, 0.444, 0.333, 0.222, 0.444, 0.381, 0.222, 0.444, 0.444, 0.222, 0.381, 0.444,
    0.222, 0.333, 0.444, 0.222, 0.27, 0.444, 0.317, 0.317, 0.444, 0.349, 0.317, 0.444, 0.381, 0.317, 0.444, 0.413, 0.317, 0.444,
    0.444, 0.317, 0.444, 0.444, 0.317, 0.413, 0.444, 0.317, 0.381, 0.444, 0.317, 0.349, 0.444, 0.317, 0.317, 0.444, 0.349, 0.317,
    0.444, 0.381, 0.317, 0.444, 0.413, 0.317, 0.444, 0.444, 0.317, 0.413, 0.444, 0.317, 0.381, 0.444, 0.317, 0.349, 0.444, 0.317,
    0.317, 0.444, 0.317, 0.317, 0.444, 0.349, 0.317, 0.444, 0.381, 0.317, 0.444, 0.413, 0.317, 0.444, 0.444, 0.317, 0.413, 0.444,
    0.317, 0.381, 0.444, 0.317, 0.349, 0.444, 0, 0, 0.254, 0.063, 0, 0.254, 0.127, 0, 0.254, 0.19, 0, 0.254,
    0.254, 0, 0.254, 0.254, 0, 0.19, 0.254, 0, 0.127, 0.254, 0, 0.063, 0.254, 0, 0, 0.254, 0.063, 0,
    0.254, 0.127, 0, 0.254, 0.19, 0, 0.254, 0.254, 0, 0.19, 0.254, 0, 0.127, 0.254, 0, 0.063, 0.254, 0,
    0, 0.254, 0, 0, 0.254, 0.063, 0, 0.254, 0.127, 0, 0.254, 0.19, 0, 0.254, 0.254, 0, 0.19, 0.254,
    0, 0.127, 0.254, 0, 0.063, 0.254, 0.127, 0.127, 0.254, 0.159, 0.127, 0.254, 0.19, 0.127, 0.254, 0.222, 0.127, 0.254,
    0.254, 0.127, 0.254, 0.254, 0.127, 0.222, 0.254, 0.127, 0.19, 0.254, 0.127, 0.159, 0.254, 0.127, 0.127, 0.254, 0.159, 0.127,
    0.254, 0.19, 0.127, 0.254, 0.222, 0.127, 0.254, 0.254, 0.127, 0.222, 0.254, 0.127, 0.19, 0.254, 0.127, 0.159, 0.254, 0.127,
    0.127, 0.254, 0.127, 0.127, 0.254, 0.159, 0.127, 0.254, 0.19, 0.127, 0.254, 0.222, 0.127, 0.254, 0.254, 0.127, 0.222, 0.254,
    0.127, 0.19, 0.254, 0.127, 0.159, 0.254, 0.175, 0.175, 0.254, 0.19, 0.175, 0.254, 0.206, 0.175, 0.254, 0.238, 0.175, 0.254,
    0.254, 0.175, 0.254, 0.254, 0.175, 0.238, 0.254, 0.175, 0.206, 0.254, 0.175, 0.19, 0.254, 0.175, 0.175, 0.254, 0.19, 0.175,
    0.254, 0.206, 0.175, 0.254, 0.238, 0.175, 0.254, 0.254, 0.175, 0.238, 0.254, 0.175, 0.206, 0.254, 0.175, 0.19, 0.254, 0.175,
    0.175, 0.254, 0.175, 0.175, 0.254, 0.19, 0.175, 0.254, 0.206, 0.175, 0.254, 0.238, 0.175, 0.254, 0.254, 0.175, 0.238, 0.254,
    0.175, 0.206, 0.254, 0.175, 0.19, 0.254,
  ];
  const TILES15 = [
    0.569, 0.278, 0, 0.424, 0.569, 0.714, 0.8, 0.31, 0, 0.843, 0.843, 0.843, 1, 0, 0,
    1, 0.424, 0, 1, 1, 1, 0, 0, 1, 1, 0.714, 0.569, 0.282, 0.424, 0.424,
    0, 0.714, 1, 0, 0.569, 0, 1, 1, 0, 1, 0, 1, 0.424, 1, 0,
  ];
  const EGA15 = [
    0, 0, 0.667, 0, 0.667, 0, 0, 0.667, 0.667, 0.667, 0, 0, 0.667, 0, 0.667,
    0.667, 0.333, 0, 0.667, 0.667, 0.667, 0.333, 0.333, 0.333, 0.333, 0.333, 1, 0.333, 1, 0.333,
    0.333, 1, 1, 1, 0.333, 0.333, 1, 0.333, 1, 1, 1, 0.333, 1, 1, 1,
  ];
  // retro mode's screen in the preview: this many pixels high
  const RETRO_H = 180;

  const view = { yaw: 0, pitch: 0.45, drag: null, canvas: null, gl: null, prog: null, tex: {}, raf: 0, tod: 0.5, retro: 0 };

  function rgb(hex) {
    const m = /^#([0-9a-f]{6})$/i.exec(hex || "");
    const v = m ? parseInt(m[1], 16) : 0xffffff;
    return [(v >> 16 & 255) / 255, (v >> 8 & 255) / 255, (v & 255) / 255];
  }
  const mix3 = (a, b, k) => a.map((x, i) => x + (b[i] - x) * k);

  function glTexture(name, smooth) {
    const gl = view.gl;
    const key = name + (smooth ? "|s" : "|n");
    if (view.tex[key]) return view.tex[key];
    const t = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, t);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 0, 0]));
    view.tex[key] = t;
    if (name) {
      const im = new Image();
      im.onload = () => {
        gl.bindTexture(gl.TEXTURE_2D, t);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im);
        const f = smooth ? gl.LINEAR : gl.NEAREST;
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, f);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, f);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.REPEAT);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.REPEAT);
      };
      im.src = "/skytex/" + encodeURIComponent(name) + "?v=" + Date.now();
    }
    return t;
  }

  function setupGL(canvas) {
    const gl = canvas.getContext("webgl2") || canvas.getContext("webgl");
    if (!gl) return false;
    const sh = (type, src) => {
      const s = gl.createShader(type);
      gl.shaderSource(s, src);
      gl.compileShader(s);
      if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
      return s;
    };
    const prog = gl.createProgram();
    gl.attachShader(prog, sh(gl.VERTEX_SHADER, VERT));
    gl.attachShader(prog, sh(gl.FRAGMENT_SHADER, FRAG));
    gl.linkProgram(prog);
    gl.useProgram(prog);
    const buf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buf);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, -1, 1, 1, -1, 1, 1]), gl.STATIC_DRAW);
    const loc = gl.getAttribLocation(prog, "pos");
    gl.enableVertexAttribArray(loc);
    gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);
    Object.assign(view, { gl, prog, canvas, tex: {} });
    gl.uniform3fv(gl.getUniformLocation(prog, "vga"), VGA);
    gl.uniform3fv(gl.getUniformLocation(prog, "tiles"), TILES15);
    gl.uniform3fv(gl.getUniformLocation(prog, "ega"), EGA15);
    return true;
  }

  // (roughly Luanti's day and night sky, for the preview: 0 midnight .. 0.5 noon)
  function dayNight(tod) {
    const day = Math.max(0, Math.min(1, (Math.cos((tod - 0.5) * 2 * Math.PI) + 0.25) / 1.25));
    return {
      bg: mix3([0.02, 0.02, 0.06], [0.75, 0.86, 1.0], day),
      top: mix3([0.0, 0.0, 0.03], [0.38, 0.62, 0.98], day),
      light: Math.max(0.12, day), stars: Math.max(0, 1 - day * 2),
    };
  }

  function frame() {
    view.raf = 0;
    const s = data.skies[sel];
    const gl = view.gl;
    if (!s || !gl || !view.canvas.isConnected) return;
    const u = (n) => gl.getUniformLocation(view.prog, n);
    const t = performance.now() / 1000;
    const oct = new Float32Array(24);
    s.layers.forEach((l, i) => {
      const gen = l.kind === "generated";
      gl.activeTexture(gl.TEXTURE0 + i);
      gl.bindTexture(gl.TEXTURE_2D, glTexture(gen ? "" : l.texture, !s.pixels));
      gl.uniform1i(u("t" + i), i);
      // (the scroll: a picture repeats at 1; generated clouds' octaves each
      // wrap by themselves, so it never jumps - as the game's, sky.cpp)
      const off = [0, 1].map((a) => {
        const v = t * l.speed[a];
        if (!gen) return v - Math.floor(v);
        const whole = s.pixels > 0 ? Math.floor(v * s.pixels) / s.pixels : v;
        for (let k = 0, o = whole * 4; k < 6; k++, o = o * 2.03 + (a ? 9.7 : 17.1))
          oct[k * 4 + i * 2 + a] = o - Math.floor(o / 1024) * 1024;
        return v - whole;
      });
      gl.uniform4f(u("l" + i), off[0], off[1], l.scale, gen || l.texture ? l.opacity : 0);
      const c = rgb(l.tint), sh = rgb(l.shade);
      gl.uniform4f(u("tint" + i), c[0], c[1], c[2], l.see_through_black ? 1 : 0);
      gl.uniform4f(u("gen" + i), gen ? 1 : 0, l.coverage, l.softness, l.detail);
      gl.uniform4f(u("shade" + i), sh[0], sh[1], sh[2], 1);
    });
    gl.uniform4fv(u("oct"), oct);
    const hc = rgb(s.horizon.color);
    gl.uniform4f(u("hz"), hc[0], hc[1], hc[2], s.horizon.fade);
    let bg = rgb(s.fog_color), top = bg, light = 1, stars = 0, glow = [1, 1, 1, 0];
    // (16-colour retro mode, a day and night sky: the colours for the time
    // of day - the sky drawn in the ones it's in, as the game draws it)
    const r = data.retro16;
    const r16 = view.retro === 2 && s.daynight && r && r.on && r.times && retroAt(r.times, view.tod * 1440);
    if (s.daynight) {
      const dn = dayNight(view.tod);
      bg = dn.bg; top = dn.top; light = dn.light; stars = s.stars ? dn.stars : 0;
      // (dawn and dusk: most as the sun's on the horizon - as the game)
      const dw = s.dawn;
      if (dw && dw.on) {
        const off = Math.min(Math.abs(view.tod - 0.2), Math.abs(view.tod - 0.8));
        let k = Math.max(0, Math.min(1, 1 - off / 0.05));
        k = k * k * (3 - 2 * k) * dw.strength;
        bg = mix3(bg, rgb(dw.horizon), k);
        top = mix3(top, rgb(dw.sky), k);
        const c = rgb(dw.clouds);
        glow = [c[0], c[1], c[2], k];
        light = Math.max(light, 0.9 * k); // (lit up by the low sun)
      }
    }
    if (s.stars_always) stars = 1;
    light *= s.cloud_brightness || 1;
    if (r16) { bg = rgb(r16.from.horizon); top = rgb(r16.from.sky); }
    gl.uniform4f(u("retro"), view.retro, r16 ? 1 : 0, r16 ? r16.f : 0, 0);
    if (r16) {
      gl.uniform3fv(u("rHorA"), rgb(r16.from.horizon));
      gl.uniform3fv(u("rSkyA"), rgb(r16.from.sky));
      gl.uniform3fv(u("rHorB"), rgb(r16.to.horizon));
      gl.uniform3fv(u("rSkyB"), rgb(r16.to.sky));
    }
    // (retro mode: drawn small, shown big - its pixels)
    const W = view.retro ? Math.round(RETRO_H * 16 / 9) : 640, H = view.retro ? RETRO_H : 360;
    if (view.canvas.width !== W) { view.canvas.width = W; view.canvas.height = H; }
    gl.uniform3f(u("bg"), bg[0], bg[1], bg[2]);
    gl.uniform3f(u("bgTop"), top[0], top[1], top[2]);
    gl.uniform4f(u("glow"), glow[0], glow[1], glow[2], glow[3]);
    gl.uniform1f(u("stars"), stars);
    gl.uniform4f(u("misc"), s.pixels || 0, light, 0, 0);
    const vx = s.vortex && s.vortex.on ? s.vortex : null;
    gl.uniform4f(u("vortex"), vx ? vx.twist * 2 * Math.PI : 0,
      vx ? (t * vx.spin * Math.PI / 180) % (2 * Math.PI) : 0, vx ? vx.size : 1, 0);
    gl.uniform2f(u("res"), view.canvas.width, view.canvas.height);
    if (!view.drag) view.yaw += 0.0015; // (turns slowly by itself)
    gl.uniform1f(u("yaw"), view.yaw);
    gl.uniform1f(u("pitch"), view.pitch);
    gl.viewport(0, 0, view.canvas.width, view.canvas.height);
    gl.drawArrays(gl.TRIANGLES, 0, 6);
    drawLightning(s);
    view.raf = requestAnimationFrame(frame);
  }

  // The sky's lightning, over the preview: now and then (its rate) a jagged,
  // forking bolt across it, and the sky lit up for a moment
  const bolts = [];
  let lastBoltT = performance.now();
  function boltPath(x0, y0, x1, y1, rough, depth, out) {
    let pts = [[x0, y0], [x1, y1]];
    let amp = Math.hypot(x1 - x0, y1 - y0) * rough;
    for (let k = 0; k < 6; k++) {
      const next = [pts[0]];
      for (let i = 0; i < pts.length - 1; i++) {
        const [ax, ay] = pts[i], [bx, by] = pts[i + 1];
        next.push([(ax + bx) / 2 + (Math.random() - 0.5) * amp, (ay + by) / 2 + (Math.random() - 0.5) * amp], pts[i + 1]);
      }
      pts = next;
      amp *= 0.55;
    }
    out.push({ pts, w: depth === 2 ? 2.5 : 1.3 });
    if (depth > 0) {
      for (let i = 8; i < pts.length - 8; i += 16) {
        if (Math.random() < 0.45) {
          const [fx, fy] = pts[i];
          boltPath(fx, fy, fx + (x1 - fx) * 0.4 + (Math.random() - 0.5) * 60, fy + 20 + Math.random() * 50, rough * 1.3, depth - 1, out);
        }
      }
    }
  }
  function drawLightning(s) {
    const ov = view.overlay;
    if (!ov) return;
    const g = ov.getContext("2d");
    g.clearRect(0, 0, ov.width, ov.height);
    const l = s.lightning || {};
    const now = performance.now();
    const dt = (now - lastBoltT) / 1000;
    lastBoltT = now;
    if (l.on && Math.random() < dt * (l.rate || 4) / 60) {
      const W = ov.width, H = ov.height;
      const x = W * (0.15 + Math.random() * 0.7), y = H * (0.1 + Math.random() * 0.35), half = W * (0.12 + Math.random() * 0.15);
      const d = Math.random() < 0.5 ? -1 : 1;
      const lines = [];
      boltPath(x - half * d, y - Math.random() * 20, x + half * d, y + 15 + Math.random() * 40, 0.16, 2, lines);
      bolts.push({ t0: now, lines, flickers: 2 + Math.floor(Math.random() * 3) });
    }
    for (let i = bolts.length - 1; i >= 0; i--) {
      const b = bolts[i], age = (now - b.t0) / 1000;
      if (age > b.flickers * 0.13 + 0.25) { bolts.splice(i, 1); continue; }
      // (the sky lit up, fading)
      g.fillStyle = `rgba(221,230,255,${Math.max(0, 0.28 - age * 0.6)})`;
      g.fillRect(0, 0, ov.width, ov.height);
      if (age > b.flickers * 0.13 || Math.floor(age / 0.065) % 2) continue; // (flickering)
      for (const ln of b.lines) {
        g.beginPath();
        ln.pts.forEach(([px, py], k) => (k ? g.lineTo(px, py) : g.moveTo(px, py)));
        g.strokeStyle = "rgba(159,196,255,0.6)"; g.lineWidth = ln.w * 3; g.stroke();
        g.strokeStyle = "#FFFFFF"; g.lineWidth = ln.w; g.stroke();
      }
    }
  }

  function preview(s) {
    const canvas = el("canvas", { width: 640, height: 360, class: "sky-canvas",
      title: "Drag to look around", "aria-label": "Sky preview" });
    canvas.addEventListener("pointerdown", (e) => { view.drag = { x: e.clientX, y: e.clientY }; canvas.setPointerCapture(e.pointerId); });
    canvas.addEventListener("pointermove", (e) => {
      if (!view.drag) return;
      view.yaw -= (e.clientX - view.drag.x) * 0.006;
      view.pitch = Math.max(-0.3, Math.min(1.5, view.pitch + (e.clientY - view.drag.y) * 0.006));
      view.drag = { x: e.clientX, y: e.clientY };
    });
    canvas.addEventListener("pointerup", () => { view.drag = null; });
    let ok = false;
    try { ok = setupGL(canvas); } catch (e) { toast("Sky preview: " + e.message); }
    if (!ok) return el("p", { class: "muted" }, "(No preview: this browser has no WebGL.)");
    if (!view.raf) view.raf = requestAnimationFrame(frame);
    // (the lightning is drawn over it: drawLightning)
    view.overlay = el("canvas", { width: 640, height: 360, class: "sky-canvas sky-overlay", "aria-hidden": "true" });
    const hours = (v) => { const m = Math.round(v * 1440); return String(Math.floor(m / 60) % 24).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0"); };
    const out = el("span", { class: "muted" }, hours(view.tod));
    const tod = s.daynight ? el("label", { class: "inline" }, "Preview at",
      el("input", { type: "range", min: 0, max: 1, step: 0.005, value: view.tod, "aria-label": "Preview time of day",
        oninput: (e) => { view.tod = +e.target.value; out.textContent = hours(view.tod); } }), out) : null;
    // (retro mode, as Options > Graphics > Retro mode's colours have it)
    const retro = el("label", { class: "inline" }, "Retro mode",
      el("select", { "aria-label": "Preview in retro mode", onchange: (e) => { view.retro = +e.target.value; } },
        ...[["Off", 0], ["256 colours (VGA)", 1], ["16 colours", 2]].map(([name, v]) =>
          el("option", { value: v, selected: view.retro === v || null }, name))));
    return el("div", {}, el("div", { class: "sky-stack" }, canvas, view.overlay), el("div", { class: "inline" }, tod, retro));
  }

  // ------------------------------------------------------------ editing
  // dawn and dusk (a day and night sky): the sky's colours then, the glow
  // toward the sun, the clouds' colour and how strongly they take it
  function dawnEditor(s) {
    if (!s.dawn) s.dawn = { on: false, sky: "#E8907A", horizon: "#FFB070", sun: "#FF6A2A", clouds: "#FF9A60", strength: 0.6 };
    const dw = s.dawn;
    return el("fieldset", { class: "sky-dawn" }, el("legend", {}, "Dawn and dusk"),
      check(dw, "on", "Colour them (otherwise Luanti's own)", render),
      dw.on ? el("div", {},
        field("Sky", color(dw, "sky"), "Overhead, as the sun rises and sets."),
        field("Horizon", color(dw, "horizon")),
        field("Glow toward the sun", color(dw, "sun"), "The horizon on the sun's side."),
        field("Clouds", color(dw, "clouds"), "Lit by the low sun."),
        field("How strongly the clouds take it", slider(dw, "strength", 0, 1, 0.05, (v) => Math.round(v * 100) + "%"))) : null,
      el("small", { class: "muted" }, "Set \"Preview at\" to about 04:50 or 19:10 to see it."));
  }

  function field(label, input, hint) {
    return el("label", { class: "blk-field" }, label, input, hint ? el("small", { class: "muted" }, hint) : null);
  }

  function slider(obj, key, min, max, step, fmt, idx) {
    const get = () => (idx === undefined ? obj[key] : obj[key][idx]);
    const out = el("span", { class: "muted" }, fmt(get()));
    const input = el("input", { type: "range", min, max, step, value: get(), oninput: (e) => {
      const v = +e.target.value;
      if (idx === undefined) obj[key] = v; else obj[key][idx] = v;
      out.textContent = fmt(v); touch();
    } });
    return el("span", { class: "inline" }, input, out);
  }

  function color(obj, key) {
    return el("input", { type: "color", value: obj[key], oninput: (e) => { obj[key] = e.target.value.toUpperCase(); touch(); } });
  }

  function check(obj, key, label, after) {
    return el("label", { class: "check" }, el("input", { type: "checkbox", checked: obj[key] || null,
      onchange: (e) => { obj[key] = e.target.checked; touch(); if (after) after(); } }), " " + label);
  }

  function texturePicker(l) {
    const select = el("select", { onchange: (e) => { l.texture = e.target.value; touch(); } },
      el("option", { value: "" }, "(none)"),
      ...textures.map((f) => el("option", { value: f, selected: f === l.texture || null }, f)));
    const upload = el("input", { type: "file", accept: "image/png", onchange: async (ev) => {
      const file = ev.target.files[0];
      if (!file) return;
      try {
        const res = await api("/api/sky/texture?name=" + encodeURIComponent(file.name), { method: "POST", body: file });
        if (!textures.includes(res.file)) textures.push(res.file);
        textures.sort();
        // (a re-uploaded picture: drop the preview's old copy)
        Object.keys(view.tex).filter((k) => k.startsWith(res.file + "|")).forEach((k) => delete view.tex[k]);
        l.texture = res.file; touch(); render();
      } catch (e) { toast("Upload failed: " + e.message); }
    } });
    return el("div", { class: "inline" }, select, el("span", { class: "muted" }, "or upload a PNG:"), upload);
  }

  function layerEditor(l, i) {
    const pct = (v) => Math.round(v * 100) + "%";
    const spd = (v) => (+v).toFixed(3) + "/s";
    const gen = l.kind === "generated";
    const kind = el("select", { onchange: (e) => { l.kind = e.target.value; touch(); render(); } },
      el("option", { value: "generated", selected: gen || null }, "Generated clouds"),
      el("option", { value: "texture", selected: !gen || null }, "A picture"));
    const own = gen ? [
      field("Coverage", slider(l, "coverage", 0, 1, 0.01, pct), "How much of the sky the clouds cover."),
      field("Softness", slider(l, "softness", 0, 1, 0.01, pct), "Hard-edged puffs, or soft wisps."),
      field("Detail", slider(l, "detail", 1, 6, 1, (v) => v + (v == 1 ? " level" : " levels")), "Layers of noise: more is finer (and costs a little more)."),
      field("Colour", color(l, "tint")),
      field("Shadow colour", color(l, "shade"), "The thin edges and undersides."),
    ] : [
      field("Picture", texturePicker(l), "Tiles seamlessly."),
      field("Tint", color(l, "tint")),
      check(l, "see_through_black", "Black is see-through (Quake's front clouds)"),
    ];
    return el("div", { class: "sky-layer" },
      el("h4", {}, LAYER_NAMES[i]),
      field("Kind", kind),
      ...own,
      field("Drift east–west", slider(l, "speed", -0.2, 0.2, 0.001, spd, 0)),
      field("Drift north–south", slider(l, "speed", -0.2, 0.2, 0.001, spd, 1)),
      field("Size", slider(l, "scale", 0.2, 8, 0.1, (v) => (+v).toFixed(1) + "x"), "Bigger: smaller, more repeated clouds."),
      field("Opacity", slider(l, "opacity", 0, 1, 0.01, pct)));
  }

  // A vortex: the clouds twisted round the point overhead, turning
  function vortexEditor(s) {
    s.vortex = Object.assign({ on: false, twist: 1.5, spin: 6, size: 0.6 }, s.vortex || {});
    const v = s.vortex;
    return el("div", {},
      el("h4", {}, "Vortex"),
      check(v, "on", "The clouds swirl round the middle of the sky", render),
      v.on ? field("Twist", slider(v, "twist", -5, 5, 0.1, (x) => (+x).toFixed(1) + " turns"),
        "How far the clouds wind round in the middle (the other way below 0).") : null,
      v.on ? field("Spin", slider(v, "spin", -90, 90, 1, (x) => (+x) + "° a second"),
        "How fast the whole sky turns round it (below 0: the other way).") : null,
      v.on ? field("Size", slider(v, "size", 0.05, 3, 0.05, (x) => (+x).toFixed(2)),
        "How far out the twist reaches.") : null);
  }

  // Lightning shooting across the sky now and then
  function lightningEditor(s) {
    s.lightning = Object.assign({ on: false, rate: 4, sound: true }, s.lightning || {});
    const l = s.lightning;
    return el("div", {},
      el("h4", {}, "Lightning"),
      check(l, "on", "Lightning shoots across the sky now and then", render),
      l.on ? field("How often", slider(l, "rate", 0.5, 60, 0.5, (v) => (+v) + " a minute"),
        "On average: the bolts come at random.") : null,
      l.on ? check(l, "sound", "Thunder (the sound hook sky_thunder, a moment after each bolt)") : null);
  }

  // daylight: the squares open to the sky lit by it (sky.lua's daylight)
  function daylightEditor(s) {
    const d = s.daylight;
    const pct = (v) => Math.round(v * 100) + "%";
    const pick = el("select", { onchange: (e) => { d.mode = e.target.value; touch(); render(); } },
      ...[["off", "Off (VoxHack's lights only)"], ["time", "By the time of day"], ["fixed", "Always the same"]].map(([v, name]) =>
        el("option", { value: v, selected: d.mode === v || null }, name)));
    return el("div", {},
      el("h4", {}, "Daylight"),
      field("Squares open to this sky", pick,
        "Lit by the sky as by the sun, under no ceiling or roof. Roofed squares stay as they are; NetHack's lit squares stay lit at night. Dark squares open to it show by day, though what's on them still only shows once NetHack lets you see it."),
      d.mode === "time" ? field("By day", slider(d, "day", 0, 1, 0.05, pct), "Its brightest, at midday (the real clock, as the day and night sky).") : null,
      d.mode === "time" ? field("By night", slider(d, "night", 0, 1, 0.05, pct), "Its darkest: moonlight, or none.") : null,
      d.mode === "fixed" ? field("Brightness", slider(d, "day", 0, 1, 0.05, pct), "The whole time.") : null);
  }

  function skyEditor(s) {
    const px = (v) => (+v ? v + " px" : "smooth");
    return el("div", { class: "blk-editor" },
      el("div", { class: "sky-top" },
        el("div", { class: "blk-props" },
          field("Name", el("input", { type: "text", value: s.name, oninput: (e) => { s.name = e.target.value; touch(); } })),
          field("Id", el("input", { type: "text", value: s.id, onchange: (e) => {
            const old = s.id;
            s.id = e.target.value.toLowerCase().replace(/[^a-z0-9_]+/g, "_");
            for (const k of Object.keys(data.levels)) if (data.levels[k] === old) data.levels[k] = s.id;
            touch(); render();
          } }), "Levels refer to the sky by this."),
          field("Pixel size", slider(s, "pixels", 0, 256, 8, px), "Sharp pixels across one repeat of the clouds (0: smooth)."),
          field("Horizon colour", color(s.horizon, "color")),
          field("Horizon fade", slider(s.horizon, "fade", 0, 1, 0.01, (v) => Math.round(v * 100) + "%"), "How strongly the clouds fade into that colour low down."),
          check(s, "daynight", "Day and night (follows the real clock)", render),
          s.daynight ? el("div", { class: "inline" }, check(s, "sun", "Sun"), check(s, "moon", "Moon"), check(s, "stars", "Stars")) : null,
          s.daynight ? dawnEditor(s) : null,
          check(s, "stars_always", "Stars all the time (by day too)", render),
          field("Cloud brightness", slider(s, "cloud_brightness", 0.2, 3, 0.05, (v) => Math.round(v * 100) + "%"),
            "100% is as the clouds are drawn; more makes them glow brighter."),
          s.daynight ? null : field("Sky colour", color(s, "fog_color"),
            "Behind the clouds; distant walls also fade into it on levels open to the sky all over."),
          daylightEditor(s),
          vortexEditor(s),
          lightningEditor(s)),
        el("div", { class: "blk-preview" }, preview(s), el("small", { class: "muted" }, "Drag to look around."))),
      el("div", { class: "sky-layers" }, ...s.layers.map(layerEditor)));
  }

  // Which sky where: the default (every level without its own), then every
  // special level, grouped by where it is - a family row ("Medusa's Island
  // (any of them)") sets all its variants, a variant row only that one.
  const openGroups = new Set();
  function levelsEditor() {
    const ids = data.skies.map((s) => s.id);
    if (!ids.length) return null;
    if (!ids.includes(data.levels.default)) data.levels.default = ids[0];
    const skyName = (id) => (data.skies.find((s) => s.id === id) || {}).name || id;
    const known = new Set(["default"]);
    const names = {};
    levelNames.forEach((g) => g.levels.forEach((l) => { known.add(l.id); names[l.id] = l.name; }));
    const pick = (k, blank) => el("select", { onchange: (e) => {
      if (e.target.value) data.levels[k] = e.target.value; else delete data.levels[k];
      touch(); render();
    } },
    blank ? el("option", { value: "", selected: !data.levels[k] || null }, blank) : null,
    ...ids.map((id) => el("option", { value: id, selected: data.levels[k] === id || null }, skyName(id))));
    const row = (l) => {
      const blank = l.of && data.levels[l.of] ? `Same as the rest (${skyName(data.levels[l.of])})`
        : `Default (${skyName(data.levels.default)})`;
      return el("div", { class: "inline sky-level" + (l.of ? " sub" : "") + (data.levels[l.id] ? " set" : "") },
        el("span", { class: "sky-level-name" }, l.family ? el("b", {}, l.name) : l.name, " ", el("small", { class: "muted" }, l.id)),
        pick(l.id, blank));
    };
    const groups = levelNames.map((g) => {
      const n = g.levels.filter((l) => data.levels[l.id]).length;
      const d = el("details", { open: openGroups.has(g.group) || null,
        ontoggle: (e) => { if (e.target.open) openGroups.add(g.group); else openGroups.delete(g.group); } },
      el("summary", {}, g.group, n ? el("small", { class: "muted" }, ` - ${n} with their own sky`) : null),
      ...g.levels.map(row));
      return d;
    });
    // (names set before this list existed, that aren't in it)
    const others = Object.keys(data.levels).filter((k) => !known.has(k)).sort().map((k) =>
      el("div", { class: "inline sky-level set" },
        el("span", { class: "sky-level-name" }, k),
        pick(k, null),
        el("button", { class: "small", onclick: () => { delete data.levels[k]; touch(); render(); } }, "Remove")));
    return el("div", { class: "blk-editor sky-levels" },
      el("h4", {}, "Which sky where"),
      el("div", { class: "inline sky-level" },
        el("span", { class: "sky-level-name" }, el("b", {}, "Default sky")),
        pick("default", null),
        el("small", { class: "muted" }, "Every level that isn't given its own below.")),
      el("p", { class: "muted" }, "A sky only shows where the level is open to it: Medusa's island, Juiblex's swamp, the Big Rooms that can have trees, and any cell whose ceiling you've opened. Ordinary dungeon levels (not special ones) use the default."),
      ...groups,
      others.length ? el("div", {}, el("h4", {}, "Other names"), ...others) : null);
  }

  // 16-colour retro mode's sky: its colours by the time of day (NetHack's
  // tiles' 16, the ones the rest of that mode is drawn in), each dithering in
  // over a while from its time - for every day and night sky (sky.lua's
  // retro16_colours)
  const PALETTE16 = ["#000000", "#914700", "#CC4F00", "#FF0000", "#FF6C00", "#FFB691", "#FFFF00", "#6CFF00",
    "#009100", "#486C6C", "#6C91B6", "#00B6FF", "#0000FF", "#FF00FF", "#D7D7D7", "#FFFFFF"];
  const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  const bayer = (x, y) => (BAYER[(y % 4) * 4 + (x % 4)] + 0.5) / 16;
  const minutes = (at) => { const m = /^(\d\d?):(\d\d)$/.exec(at || ""); return m ? +m[1] * 60 + +m[2] : null; };

  // the colours at minute `now` of the day: {from, to, f} as the game works
  // them out
  function retroAt(times, now) {
    const ts = times.map((t) => ({ at: minutes(t.at), t })).filter((e) => e.at !== null).sort((a, b) => a.at - b.at);
    if (!ts.length) return null;
    let i = ts.length - 1;
    ts.forEach((e, k) => { if (e.at <= now) i = k; });
    const cur = ts[i], prev = ts[(i - 1 + ts.length) % ts.length];
    const since = ((now - cur.at) % 1440 + 1440) % 1440;
    const fade = Math.max(0, +cur.t.fade || 0);
    return since < fade ? { from: prev.t, to: cur.t, f: since / fade } : { from: cur.t, to: cur.t, f: 0 };
  }

  // The full-colour sky's day, on Luanti's sun (daynightratio.h and the
  // sky's night / dawn / day brightness steps, at the game's light curve):
  // night till 04:45, dawn's colours 04:55-05:10, full day 06:05-18:05
  // (dimming either side), dusk's 18:50-19:10, night from 19:20
  const SUN_PHASES = [["night", 0], ["dim", 285], ["dawn", 295], ["day", 310], ["dim", 1085],
    ["dusk", 1130], ["dim", 1150], ["night", 1160]];
  const PHASE_COLOUR = { night: "#000000", dim: "#486C6C", dawn: "#FF6C00", dusk: "#FF6C00", day: "#00B6FF" };
  // (the times that match it, for four - dawn, day, dusk, night: the
  // starting ones)
  const SUN_TIMES = [["04:15", 30], ["05:10", 30], ["18:40", 30], ["19:15", 15]];
  function sunStrip(W) {
    const cv = el("canvas", { width: W, height: 6, class: "sky-retro-sun",
      title: "The full-colour sky's day: night, dawn, day, dusk" });
    const g = cv.getContext("2d");
    for (let x = 0; x < W; x++) {
      const m = (x / W) * 1440;
      let ph = "night";
      for (const [p, at] of SUN_PHASES) if (m >= at) ph = p;
      g.fillStyle = PHASE_COLOUR[ph];
      g.fillRect(x, 0, 1, 6);
    }
    return cv;
  }

  // the day as a strip: each column a few minutes, the top half the sky's
  // top colour, the bottom its horizon - dithered as the game does
  function retroStrip(r) {
    const W = 576, H = 48;
    const cv = el("canvas", { width: W, height: H, class: "sky-retro-strip" });
    const g = cv.getContext("2d");
    for (let x = 0; x < W; x++) {
      const at = retroAt(r.times, (x / W) * 1440);
      for (let y = 0; y < H; y++) {
        let col = "#000000";
        if (at) {
          const next = bayer(y, x) < at.f;  // (as the shader: the pattern turned)
          const c = next ? at.to : at.from;
          col = y < H / 2 ? c.sky : c.horizon;
        }
        g.fillStyle = col;
        g.fillRect(x, y, 1, 1);
      }
    }
    return cv;
  }

  function egaPick(obj, key) {
    return el("div", { class: "sky-ega" }, ...PALETTE16.map((c) => el("button", {
      class: "sky-ega-swatch" + (obj[key] === c ? " on" : ""), style: `background:${c}`, title: c,
      onclick: () => { obj[key] = c; touch(); render(); },
    })));
  }

  function retroEditor() {
    if (!data.retro16 || typeof data.retro16 !== "object") data.retro16 = { on: false, times: [] };
    const r = data.retro16;
    r.times = r.times || [];
    const rows = r.times.map((t, i) => el("div", { class: "sky-retro-row" },
      field("From", el("input", { type: "time", value: t.at, onchange: (e) => { t.at = e.target.value || t.at; touch(); render(); } })),
      field("Top of the sky", egaPick(t, "sky")),
      field("Horizon", egaPick(t, "horizon")),
      field("Dithers in over", slider(t, "fade", 0, 240, 5, (v) => (+v ? (+v) + " min" : "at once"))),
      el("button", { class: "small", onclick: () => { r.times.splice(i, 1); touch(); render(); } }, "Remove")));
    return el("div", { class: "blk-editor sky-retro" },
      el("h4", {}, "16-colour retro sky"),
      el("p", { class: "muted" }, "In retro mode's 16 colours (NetHack's own, as everything else is then), a day and night sky shows these colours instead of its own (which drift through every shade and come out as different ones of the 16 as the day goes). From each time the sky dithers into that time's colours, then keeps them till the next. Top and horizon dither into each other down the sky too. It follows the real clock, like the day and night sky."),
      check(r, "on", "Use these colours in 16-colour mode", render),
      r.on ? el("div", {},
        retroStrip(r),
        sunStrip(576),
        el("div", { class: "sky-retro-hours muted" }, ...[0, 3, 6, 9, 12, 15, 18, 21, 24].map((h) => el("span", {}, `${h}:00`))),
        el("small", { class: "muted" }, "Under it, the full-colour sky's day (Luanti's sun): night, dawn, day, dusk."),
        ...rows,
        el("button", { class: "add", onclick: () => {
          const last = r.times[r.times.length - 1];
          r.times.push({ at: "12:00", sky: last ? last.sky : "#00B6FF", horizon: last ? last.horizon : "#6C91B6", fade: 60 });
          r.times.sort((a, b) => (minutes(a.at) || 0) - (minutes(b.at) || 0));
          touch(); render();
        } }, "+ Add a time"),
        r.times.length === 4 ? el("button", { class: "small", title: "Dawn's by 04:45, day from 05:10, dusk's by 19:10, night by 19:30 - keeping their colours",
          onclick: () => {
            r.times.sort((a, b) => (minutes(a.at) || 0) - (minutes(b.at) || 0));
            r.times.forEach((t, i) => { t.at = SUN_TIMES[i][0]; t.fade = SUN_TIMES[i][1]; });
            touch(); render();
          } }, "Match the full-colour sky's times (dawn, day, dusk, night)") : null) : null);
  }

  function render() {
    const root = $("#skyBody");
    if (!root) return;
    if (sel >= data.skies.length) sel = Math.max(0, data.skies.length - 1);
    const list = el("div", { class: "blk-list" },
      ...data.skies.map((s, i) => el("button", { class: "folder blk-item", "aria-pressed": String(i === sel),
        onclick: () => { sel = i; render(); } },
      el("span", { style: `display:inline-block;width:12px;height:12px;border-radius:50%;background:${s.horizon.color}` }),
      el("span", {}, s.name || s.id))),
      el("button", { class: "add", onclick: () => {
        let n = 1;
        while (data.skies.some((x) => x.id === "sky" + n)) n++;
        const s = clone(SKY_DEFAULT);
        s.id = "sky" + n;
        data.skies.push(s); sel = data.skies.length - 1; touch(); render();
      } }, "+ New sky"));
    const s = data.skies[sel];
    const actions = s ? el("div", { class: "inline" },
      el("button", { class: "small", onclick: () => {
        const copy = clone(s);
        copy.id = s.id + "_copy"; copy.name = (s.name || s.id) + " copy";
        data.skies.splice(sel + 1, 0, copy); sel++; touch(); render();
      } }, "Duplicate"),
      el("button", { class: "small", onclick: () => {
        if (!confirm(`Delete the sky "${s.name || s.id}"?`)) return;
        for (const k of Object.keys(data.levels)) if (data.levels[k] === s.id) delete data.levels[k];
        data.skies.splice(sel, 1); touch(); render();
      } }, "Delete")) : null;
    if (view.raf) { cancelAnimationFrame(view.raf); view.raf = 0; }
    root.replaceChildren(el("div", { class: "blk-layout" }, list,
      s ? el("div", {}, actions, skyEditor(s))
        : el("p", { class: "muted" }, "No skies yet: make one with “+ New sky”.")),
    levelsEditor(), retroEditor());
  }

  return { load, save, render, isDirty: () => dirty };
})();
