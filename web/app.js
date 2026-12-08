"use strict";

/* ===================================================================
   Sound engine — FROZEN. Same files, same play(), same defaults as the
   original playground. Do not change behaviour here (see DESIGN.md).
   =================================================================== */

class SoundEngine10FF {
  constructor() {
    this.ctx = null;
    this.buffers = new Map();
    this.volume = 0.3;
    this.loaded = false;
  }

  ensureCtx() {
    if (!this.ctx) {
      this.ctx = new (window.AudioContext || window.webkitAudioContext)();
    }
    if (this.ctx.state === "suspended") {
      this.ctx.resume();
    }
  }

  async preload() {
    if (this.loaded) return;
    this.ensureCtx();
    const keys = [..."abcdefghijklmnopqrstuvwxyz", "space", "backspace"];
    const jobs = [
      ...keys.map((k) => this.loadOne(k, `/sounds/keys/${k}.mp3`)),
      this.loadOne("correct", "/sounds/correct-alt.mp3"),
      this.loadOne("error", "/sounds/error.mp3"),
    ];
    await Promise.allSettled(jobs);
    this.loaded = true;
  }

  async loadOne(name, url) {
    const res = await fetch(url);
    if (!res.ok) return;
    const arr = await res.arrayBuffer();
    const buf = await this.ctx.decodeAudioData(arr);
    this.buffers.set(name, buf);
  }

  play(name, playbackRate = 1.0) {
    this.ensureCtx();
    const buf = this.buffers.get(name) || this.buffers.get("space");
    if (!buf) return;
    const src = this.ctx.createBufferSource();
    const gain = this.ctx.createGain();
    src.buffer = buf;
    src.playbackRate.value = playbackRate;
    gain.gain.value = this.volume;
    src.connect(gain);
    gain.connect(this.ctx.destination);
    src.start(0);
  }
}

/* ===================================================================
   Sound profiles — the same packs as the Mac app. Only reads the
   existing files in /sounds/packs; nothing about them is changed.
   Selection mirrors the app: a random sample, never the same twice.
   =================================================================== */

const PACKS = [
  { id: "10ff", title: "10FastFingers", feel: "Default", files: 0 },
  { id: "nk-creams", title: "NK Creams", feel: "Thocky", files: 6 },
  { id: "akko-lavenders", title: "Akko Lavenders", feel: "Tactil", files: 10 },
  { id: "tealios-v2", title: "Tealios V2", feel: "Linear", files: 10 },
  { id: "cherrymx-blue-pbt", title: "Cherry MX Blue", feel: "Clicky", files: 10 },
  { id: "typewriter", title: "Typewriter", feel: "Retro", files: 6 },
];

const packUrls = (pack) =>
  pack.id === "10ff"
    ? ["/sounds/keys/a.mp3"]
    : Array.from({ length: pack.files }, (_, i) => `/sounds/packs/${pack.id}/${i + 1}.wav`);

class PackPlayer {
  constructor(engine) {
    this.engine = engine;
    this.samples = new Map(); // packId -> AudioBuffer[]
    this.pending = new Map(); // packId -> Promise
    this.lastIndex = -1;
  }

  load(pack) {
    if (pack.id === "10ff") return this.engine.preload();
    if (this.samples.has(pack.id)) return Promise.resolve();
    if (this.pending.has(pack.id)) return this.pending.get(pack.id);
    this.engine.ensureCtx();
    const job = Promise.allSettled(
      packUrls(pack).map(async (url) => {
        const res = await fetch(url);
        if (!res.ok) throw new Error(`${url}: ${res.status}`);
        return this.engine.ctx.decodeAudioData(await res.arrayBuffer());
      })
    ).then((results) => {
      const ok = results.filter((r) => r.status === "fulfilled").map((r) => r.value);
      results
        .filter((r) => r.status === "rejected")
        .forEach((r) => console.warn("KeyClick: sample lipsă", r.reason));
      if (ok.length) this.samples.set(pack.id, ok);
      this.pending.delete(pack.id);
    });
    this.pending.set(pack.id, job);
    return job;
  }

  /** Plays one sample of a non-default pack. Returns false if not loaded yet. */
  play(packId) {
    const list = this.samples.get(packId);
    if (!list || !list.length) return false;
    let idx = Math.floor(Math.random() * list.length);
    if (list.length > 1 && idx === this.lastIndex) idx = (idx + 1) % list.length;
    this.lastIndex = idx;
    const ctx = this.engine.ctx;
    const src = ctx.createBufferSource();
    const gain = ctx.createGain();
    src.buffer = list[idx];
    gain.gain.value = this.engine.volume;
    src.connect(gain);
    gain.connect(ctx.destination);
    src.start(0);
    return true;
  }
}

/* ===================================================================
   Words
   =================================================================== */

const WORD_POOL = [
  "timp", "om", "an", "drum", "carte", "zi", "noapte", "casă", "loc", "mână",
  "ochi", "lume", "viață", "parte", "lucru", "apă", "foc", "vânt", "cer", "mare",
  "oraș", "stradă", "gând", "cuvânt", "voce", "sunet", "ritm", "tastatură", "viteză",
  "simplu", "curat", "rapid", "exact", "mereu", "acum", "aici", "acolo", "bine", "nou",
  "vechi", "lung", "scurt", "înalt", "mic", "puternic", "calm", "clar", "sigur", "liber",
  "munte", "râu", "pădure", "câmp", "lună", "soare", "stea", "nor", "ploaie", "zăpadă",
  "prieten", "familie", "copil", "sat", "țară", "școală", "masă", "ușă", "fereastră", "lumină",
  "umbră", "culoare", "pas", "salt", "zbor", "joc", "idee", "plan", "sus", "jos",
  "cafea", "pâine", "măr", "ceai", "miere", "piatră", "hârtie", "creion", "ecran", "tastă",
  "clic", "cod", "fișier", "atent", "rece", "cald", "dulce", "ușor", "frumos", "bun",
];

function generateWords(count) {
  const list = [];
  for (let i = 0; i < count; i++) {
    list.push(WORD_POOL[Math.floor(Math.random() * WORD_POOL.length)]);
  }
  return list;
}

/* ===================================================================
   Settings
   =================================================================== */

const SETTINGS_KEY = "keyclick.settings";
const COMBO_MAX = 15;
const WORD_BATCH = 80;
const MAX_EXTRA = 12; // overflow letters shown past the end of a word
const WAVE_BARS = 44;

const defaultSettings = { theme: null, pack: "10ff", mode: "mid", click: true, volume: 0.3 };

function loadSettings() {
  try {
    const raw = localStorage.getItem(SETTINGS_KEY);
    const saved = raw ? JSON.parse(raw) : {};
    const merged = { ...defaultSettings, ...saved };
    // Saved values are untrusted: fall back to defaults when they don't fit.
    if (!PACKS.some((p) => p.id === merged.pack)) merged.pack = defaultSettings.pack;
    if (merged.mode !== "mid" && merged.mode !== "low") merged.mode = defaultSettings.mode;
    if (typeof merged.click !== "boolean") merged.click = defaultSettings.click;
    const vol = Number(merged.volume);
    merged.volume = Number.isFinite(vol) ? Math.min(1, Math.max(0, vol)) : defaultSettings.volume;
    if (merged.theme !== "dark" && merged.theme !== "light") merged.theme = null;
    return merged;
  } catch (err) {
    console.warn("KeyClick: nu am putut citi setările salvate", err);
    return { ...defaultSettings };
  }
}

let settings = loadSettings();
function updateSettings(patch) {
  settings = { ...settings, ...patch };
  try {
    localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings));
  } catch (err) {
    console.warn("KeyClick: nu am putut salva setările", err);
  }
}

/* ===================================================================
   DOM + state
   =================================================================== */

const $ = (id) => document.getElementById(id);
const wordsEl = $("words");
const caretEl = $("caret");
const typingEl = $("typing");
const inputEl = $("typing-input");
const comboEl = $("stat-combo");
const comboMeter = $("combo-meter");
const clickCheck = $("click-sound");
const volSlider = $("volume");
const volLabel = $("vol-label");
const ledEl = document.querySelector(".led");

const engine = new SoundEngine10FF();
engine.volume = settings.volume;
const packPlayer = new PackPlayer(engine);

let mode = settings.mode;
let words = [];
let wordNodes = [];
let currentIndex = 0;
let typed = "";
let combo = 0;
let scrollShift = 0;

/* ---------- Sound routing ---------- */

// Default profile: exact original mapping. Other profiles: one pack sample
// for every key that would have made a sound.
function playKey(name) {
  if (settings.pack !== "10ff" && packPlayer.play(settings.pack)) return;
  engine.play(name);
}

function playKeySound(e) {
  if (e.repeat) return;
  const key = e.key.length === 1 ? e.key.toLowerCase() : e.key;
  if (key === "Backspace") {
    playKey("backspace");
  } else if (key === " " || key === "Enter") {
    playKey("space");
  } else if (key >= "a" && key <= "z") {
    playKey(key);
  } else if (e.key.length === 1) {
    playKey("space");
  }
}

/* ---------- Pack cards ---------- */

function waveformBars(buffer) {
  const data = buffer.getChannelData(0);
  const step = Math.max(1, Math.floor(data.length / WAVE_BARS));
  const peaks = [];
  for (let b = 0; b < WAVE_BARS; b++) {
    let peak = 0;
    for (let i = b * step; i < Math.min(data.length, (b + 1) * step); i++) {
      const v = Math.abs(data[i]);
      if (v > peak) peak = v;
    }
    peaks.push(peak);
  }
  const max = Math.max(...peaks, 0.0001);
  return peaks.map((p) => Math.sqrt(p / max));
}

function renderWave(svg, bars) {
  const w = 100 / bars.length;
  svg.innerHTML = bars
    .map((h, i) => {
      const bh = Math.max(4, h * 100);
      return `<rect x="${(i * w + w * 0.18).toFixed(2)}" y="${((100 - bh) / 2).toFixed(2)}" width="${(w * 0.64).toFixed(2)}" height="${bh.toFixed(2)}" rx="1"/>`;
    })
    .join("");
}

// Waveforms are drawn from the real sample, decoded offline (no audio
// context needed before the first click).
async function drawSignature(pack, svg) {
  try {
    const res = await fetch(packUrls(pack)[0]);
    if (!res.ok) throw new Error(String(res.status));
    const offline = new OfflineAudioContext(1, 1, 44100);
    const buffer = await offline.decodeAudioData(await res.arrayBuffer());
    renderWave(svg, waveformBars(buffer));
    svg.closest(".pack").classList.add("has-wave");
  } catch (err) {
    console.warn(`KeyClick: nu am putut desena profilul ${pack.id}`, err);
  }
}

function buildPacks() {
  const host = $("packs");
  PACKS.forEach((pack, i) => {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "pack";
    btn.dataset.pack = pack.id;
    btn.setAttribute("role", "radio");
    btn.innerHTML = `
      <span class="pack-top">
        <span class="pack-index num">${String(i + 1).padStart(2, "0")}</span>
        <span class="pack-led" aria-hidden="true"></span>
      </span>
      <svg class="pack-wave" viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"></svg>
      <span class="pack-title"></span>
      <span class="pack-feel engrave"></span>`;
    btn.querySelector(".pack-title").textContent = pack.title;
    btn.querySelector(".pack-feel").textContent = pack.feel;
    btn.addEventListener("click", () => selectPack(pack, true));
    host.appendChild(btn);
    drawSignature(pack, btn.querySelector(".pack-wave"));
  });
  paintPacks();
}

function paintPacks() {
  document.querySelectorAll(".pack").forEach((el) => {
    const on = el.dataset.pack === settings.pack;
    el.classList.toggle("selected", on);
    el.setAttribute("aria-checked", String(on));
    el.tabIndex = on ? 0 : -1;
  });
}

async function selectPack(pack, preview) {
  updateSettings({ pack: pack.id });
  paintPacks();
  const card = document.querySelector(`.pack[data-pack="${pack.id}"]`);
  card.classList.add("loading");
  await packPlayer.load(pack);
  card.classList.remove("loading");
  if (preview) {
    playKey("a");
    flashCard(card);
  }
}

function flashCard(card) {
  card.classList.remove("ping");
  requestAnimationFrame(() => card.classList.add("ping"));
}

// Arrow keys move between profiles, like a native radio group.
$("packs").addEventListener("keydown", (e) => {
  const dir = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
  if (!dir) return;
  e.preventDefault();
  const i = PACKS.findIndex((p) => p.id === settings.pack);
  const next = PACKS[(i + dir + PACKS.length) % PACKS.length];
  selectPack(next, true).then(() => document.querySelector(`.pack[data-pack="${next.id}"]`).focus());
});

/* ---------- Words ---------- */

function makeWordNode(word) {
  const span = document.createElement("span");
  span.className = "word";
  for (const ch of word) {
    const l = document.createElement("span");
    l.className = "l";
    l.textContent = ch;
    span.appendChild(l);
  }
  return span;
}

function appendWords(list) {
  const frag = document.createDocumentFragment();
  for (const w of list) {
    const node = makeWordNode(w);
    wordNodes.push(node);
    frag.appendChild(node);
  }
  words = words.concat(list);
  wordsEl.appendChild(frag);
}

function paintCurrentWord() {
  const node = wordNodes[currentIndex];
  const target = words[currentIndex];
  node.querySelectorAll(".extra").forEach((e) => e.remove());
  const letters = node.children;
  for (let i = 0; i < target.length; i++) {
    const l = letters[i];
    if (i >= typed.length) l.className = "l";
    else l.className = typed[i] === target[i] ? "l ok" : "l bad";
  }
  for (const ch of typed.slice(target.length, target.length + MAX_EXTRA)) {
    const x = document.createElement("span");
    x.className = "l extra";
    x.textContent = ch;
    node.appendChild(x);
  }
}

function placeCaret() {
  const node = wordNodes[currentIndex];
  if (!node) return;
  const letters = node.children;
  let x = node.offsetLeft;
  if (typed.length < letters.length) {
    x += letters[typed.length].offsetLeft;
  } else if (letters.length) {
    const last = letters[letters.length - 1];
    x += last.offsetLeft + last.offsetWidth;
  }
  const lineH = node.offsetHeight;
  const top = node.offsetTop;
  // Keep the active line on row 2 of 3 so the next line is always visible.
  const wanted = Math.max(0, top - lineH);
  if (wanted !== scrollShift) {
    scrollShift = wanted;
    wordsEl.style.transform = `translateY(${-scrollShift}px)`;
  }
  caretEl.style.transform = `translate(${x - 1}px, ${top}px)`;
}

function renderCombo() {
  const bars = comboMeter.children;
  for (let i = 0; i < bars.length; i++) bars[i].classList.toggle("on", i < combo);
  comboEl.textContent = combo;
}

function resetWords() {
  currentIndex = 0;
  typed = "";
  combo = 0;
  scrollShift = 0;
  words = [];
  wordNodes = [];
  wordsEl.style.transform = "";
  wordsEl.replaceChildren(caretEl);
  appendWords(generateWords(WORD_BATCH));
  wordNodes[0].classList.add("current");
  inputEl.value = "";
  typingEl.classList.remove("typing-active");
  renderCombo();
  inputEl.focus();
  requestAnimationFrame(placeCaret);
}

function commitWord(value) {
  const target = words[currentIndex];
  const node = wordNodes[currentIndex];
  node.querySelectorAll(".extra").forEach((e) => e.remove());
  node.classList.remove("current");

  if (value.trim() === target) {
    node.classList.add("done-ok");
    if (mode === "mid") {
      combo = Math.min(combo + 1, COMBO_MAX);
      const rate = Math.min(0.4 + 0.08 * combo, 1.6);
      engine.play("correct", rate);
    }
  } else {
    node.classList.add("done-err");
    if (mode === "mid" && combo > 0) {
      combo = 0;
      engine.play("error", 1.0);
      comboMeter.classList.add("broken");
      setTimeout(() => comboMeter.classList.remove("broken"), 320);
    }
  }

  currentIndex++;
  typed = "";
  if (currentIndex > words.length - 30) appendWords(generateWords(WORD_BATCH));
  wordNodes[currentIndex].classList.add("current");
}

function onInput() {
  typingEl.classList.add("typing-active");
  // Commit every finished word. Usually one space at a time, but a paste
  // or IME can deliver several words in a single input event.
  let val = inputEl.value;
  let cut = val.indexOf(" ");
  while (cut !== -1) {
    const segment = val.slice(0, cut);
    // A space on an empty word does nothing, like on 10fastfingers.
    if (segment.trim() !== "") commitWord(segment);
    val = val.slice(cut + 1);
    cut = val.indexOf(" ");
  }
  if (inputEl.value !== val) inputEl.value = val;
  typed = val;
  paintCurrentWord();
  placeCaret();
  renderCombo();
}

/* ---------- Keyboard visualiser (always after sound, in rAF) ---------- */

const keyEls = new Map();
let ledTimer = null;

function buildKeyboard() {
  const kb = $("keyboard");
  ["qwertyuiop", "asdfghjkl", "zxcvbnm"].forEach((row, r) => {
    const rowEl = document.createElement("div");
    rowEl.className = "kb-row";
    for (const ch of row) {
      const k = document.createElement("span");
      k.className = "key";
      k.textContent = ch;
      keyEls.set(ch, k);
      rowEl.appendChild(k);
    }
    if (r === 2) {
      const bs = document.createElement("span");
      bs.className = "key key-wide";
      bs.textContent = "⌫";
      keyEls.set("backspace", bs);
      rowEl.appendChild(bs);
    }
    kb.appendChild(rowEl);
  });
  const spaceRow = document.createElement("div");
  spaceRow.className = "kb-row";
  const space = document.createElement("span");
  space.className = "key key-space";
  keyEls.set("space", space);
  spaceRow.appendChild(space);
  kb.appendChild(spaceRow);
}

function keyIdFor(e) {
  if (e.key === "Backspace") return "backspace";
  if (e.key === " " || e.key === "Enter") return "space";
  const k = e.key.length === 1 ? e.key.toLowerCase() : "";
  return keyEls.has(k) ? k : null;
}

function pressVisual(id) {
  requestAnimationFrame(() => {
    const el = id && keyEls.get(id);
    if (el) el.classList.add("down");
    ledEl.classList.add("blink");
    clearTimeout(ledTimer);
    ledTimer = setTimeout(() => ledEl.classList.remove("blink"), 90);
  });
}

function releaseVisual(id) {
  const el = id && keyEls.get(id);
  if (el) requestAnimationFrame(() => el.classList.remove("down"));
}

const releaseAllKeys = () => keyEls.forEach((el) => el.classList.remove("down"));

/* ===================================================================
   Events
   =================================================================== */

// Preload on first interaction (same as original), plus the saved profile.
["pointerdown", "keydown"].forEach((evt) => {
  window.addEventListener(
    evt,
    () => {
      engine.preload();
      const pack = PACKS.find((p) => p.id === settings.pack);
      if (pack) packPlayer.load(pack);
    },
    { once: true }
  );
});

// Mouse click sound (same as original; with a profile, one of its samples).
window.addEventListener("pointerdown", (e) => {
  if (!clickCheck.checked) return;
  if (e.target.tagName === "INPUT" && e.target.type === "range") return;
  if (e.target.closest(".pack")) return; // the card plays its own preview
  engine.preload().then(() => playKey("space"));
});

inputEl.addEventListener("keydown", playKeySound);

window.addEventListener("keydown", (e) => {
  if (e.key === "Escape") {
    e.preventDefault();
    resetWords();
    return;
  }
  if (!e.repeat) pressVisual(keyIdFor(e));

  // Typing anywhere jumps into the pad, keeping the first keystroke.
  const printable = e.key.length === 1 && !e.metaKey && !e.ctrlKey && !e.altKey;
  // Fields keep their own keys; on a button (e.g. a profile card just clicked)
  // only Space stays with the button, letters go to the pad.
  const target = e.target.closest ? e.target : null;
  const inField = target && target.closest("input, select, textarea, label");
  const spaceOnButton = e.key === " " && target && target.closest("button");
  if (printable && document.activeElement !== inputEl && !inField && !spaceOnButton) {
    playKeySound(e);
    inputEl.focus();
  }
});

window.addEventListener("keyup", (e) => releaseVisual(keyIdFor(e)));
window.addEventListener("blur", releaseAllKeys);

inputEl.addEventListener("input", onInput);
inputEl.addEventListener("focus", () => typingEl.classList.remove("unfocused"));
inputEl.addEventListener("blur", () => typingEl.classList.add("unfocused"));
window.addEventListener("resize", () => requestAnimationFrame(placeCaret));

document.querySelectorAll('input[name="mode"]').forEach((el) => {
  el.addEventListener("change", () => {
    mode = el.value;
    updateSettings({ mode });
    combo = 0;
    renderCombo();
  });
});

clickCheck.addEventListener("change", () => updateSettings({ click: clickCheck.checked }));

function paintVolume() {
  const pct = Math.round(engine.volume * 100);
  volLabel.textContent = pct + "%";
  volSlider.style.setProperty("--fill", pct + "%");
}

volSlider.addEventListener("input", () => {
  engine.volume = parseFloat(volSlider.value);
  paintVolume();
});
volSlider.addEventListener("change", () => {
  updateSettings({ volume: engine.volume });
  playKey("a"); // preview the new level
});

$("reset-btn").addEventListener("click", resetWords);

$("theme-btn").addEventListener("click", () => {
  const root = document.documentElement;
  const current = root.dataset.theme || (matchMedia("(prefers-color-scheme: light)").matches ? "light" : "dark");
  const next = current === "dark" ? "light" : "dark";
  root.dataset.theme = next;
  updateSettings({ theme: next });
});

/* ===================================================================
   Boot
   =================================================================== */

for (let i = 0; i < COMBO_MAX; i++) {
  const bar = document.createElement("i");
  bar.style.setProperty("--h", (i / (COMBO_MAX - 1)).toFixed(3));
  comboMeter.appendChild(bar);
}
buildPacks();
buildKeyboard();
document.querySelector(`input[name="mode"][value="${mode}"]`).checked = true;
clickCheck.checked = settings.click;
volSlider.value = String(settings.volume);
paintVolume();
resetWords();
if (document.activeElement !== inputEl) typingEl.classList.add("unfocused");
