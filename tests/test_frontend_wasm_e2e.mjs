import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');
const PREVIEW_DIR = path.join(REPO_ROOT, 'tools/preview');
const HTML_PATH = path.join(PREVIEW_DIR, 'index.html');
const WASM_PATH = path.join(PREVIEW_DIR, 'rust_combat_sim.wasm');

const html = fs.readFileSync(HTML_PATH, 'utf8');
const scriptSrcs = [...html.matchAll(/<script\s+src="\/static\/([^"]+)"\s*><\/script>/g)].map(m => m[1]);
assert.ok(scriptSrcs.length >= 3, 'index.html must load modular /static/*.js scripts');
assert.ok(html.includes('href="/static/preview.css"'), 'index.html must load /static/preview.css');

const jsParts = scriptSrcs.map(name => {
  const full = path.join(PREVIEW_DIR, 'static', name);
  assert.ok(fs.existsSync(full), `Missing static script: ${full}`);
  return `// === ${name} ===\n` + fs.readFileSync(full, 'utf8');
});
const jsCode = jsParts.join('\n\n');
const allText = html + '\n' + jsCode;

// 1. Constitutional & Legacy Removal Guards (AGENTS.md D6, D8, Điều 5.4)
assert.equal(allText.toLowerCase().includes('trunks'), false, 'Frontend must NOT contain deleted Trunks placeholders');
assert.equal(jsCode.includes('songoku_ssj'), false, 'Frontend JS must NOT reference deleted songoku_ssj bundle IDs');
assert.equal(allText.includes('layered_3d_depth'), false, 'Frontend must NOT contain deprecated layered_3d_depth (Hướng 2)');
assert.equal(allText.includes('GDExtension'), false, 'Frontend must NOT claim GDExtension (AGENTS.md D8)');
assert.equal(allText.includes('tab-stress'), false, 'Frontend must NOT retain removed tab-stress panel');
assert.equal(allText.includes('stressCanvas'), false, 'Frontend must NOT retain removed stressCanvas renderer');
assert.equal(jsCode.includes('/api/benchmarks'), false, 'Frontend JS must NOT fetch /api/benchmarks');

// 1b. Verify legacy Canvas2D Sân Tập is completely removed (Tab 2 = Real Godot Web only!)
for (const forbidden of [
  'arenaCanvas',
  'bagSlotCanvas',
  'stepAndRenderArena',
  'evaluateUtilityAI',
  'chkGodotWebRuntime',
  'chkLegacyBg',
  'chkSampleMap',
  'arenaActionButtons',
  'arenaAiControls',
  'arenaItemControls',
]) {
  assert.equal(allText.includes(forbidden), false, `Legacy Canvas2D Sân Tập artifact '${forbidden}' must be removed`);
}

// 2. Verify every wasmExports.<fn> call exists in compiled rust_combat_sim.wasm
const wasmBytes = fs.readFileSync(WASM_PATH);
const wasmMod = await WebAssembly.instantiate(wasmBytes, {});
const realWasmExports = Object.keys(wasmMod.instance.exports);

const calledWasmFns = [...jsCode.matchAll(/wasmExports\.([a-zA-Z0-9_]+)/g)]
  .map(m => m[1])
  .filter(name => name !== 'memory');
assert.ok(calledWasmFns.length >= 2, 'Tab 1 Human Test must call compiled Rust WASM 60Hz stepper functions');
for (const fnName of new Set(calledWasmFns)) {
  assert.ok(
    realWasmExports.includes(fnName),
    `JS calls state.wasmExports.${fnName}, missing from rust_combat_sim.wasm exports: [${realWasmExports.join(', ')}]`
  );
}

// 3. Load real /api/bundles payload directly from Python server module
const apiJsonStr = execFileSync(
  'python3',
  [
    '-c',
    `import json, sys; sys.path.insert(0, 'tools/preview'); import server; b=server.discover_bundles(); print(json.dumps({'bundles': b, 'roster': server.load_finalized_roster(b), 'setups': server.build_setups(b), 'arena_stage': server.load_arena_stage(), 'terrain': server.load_map_terrain(), 'device_profiles': server.load_device_profiles(), 'godot_web_ready': (server.REPO_ROOT / 'build' / 'web' / 'index.html').is_file(), 'godot_web_bootstrap': server.get_godot_web_bootstrap_status(), 'android_apk': server.get_android_apk_info(), 'ios_ipa': server.get_ios_ipa_info(), 'items': server.load_items(), 'parity': server.verify_engine_localhost_parity(), 'review': server.load_review_content(), 'character_balance': server.load_character_balance()}))`,
  ],
  { cwd: REPO_ROOT, encoding: 'utf8' }
);
const apiPayload = JSON.parse(apiJsonStr);
const balancePayload = apiPayload.character_balance;

// 4. Mock DOM + Canvas2D + WASM VM helper
function makeMockCtx2d(canvas) {
  let drawCalls = 0;
  return {
    canvas,
    imageSmoothingEnabled: false,
    fillStyle: '',
    strokeStyle: '',
    lineWidth: 1,
    font: '',
    filter: 'none',
    get _drawCalls() { return drawCalls; },
    clearRect() {},
    fillRect() { drawCalls++; },
    strokeRect() { drawCalls++; },
    beginPath() {},
    rect() {},
    clip() {},
    closePath() {},
    moveTo() {},
    lineTo() {},
    stroke() { drawCalls++; },
    fill() { drawCalls++; },
    save() {},
    restore() {},
    translate() {},
    scale() {},
    rotate() {},
    setLineDash() {},
    fillText() { drawCalls++; },
    drawImage(img) {
      drawCalls++;
      if (canvas && img && img._mockRgba) canvas._mockRgba = img._mockRgba;
    },
    createLinearGradient() { return { addColorStop() {} }; },
    getImageData(_x, _y, w, h) {
      if (canvas && canvas._mockRgba) return { data: canvas._mockRgba };
      return { data: new Uint8ClampedArray(Math.max(1, w) * Math.max(1, h) * 4) };
    },
    putImageData() {},
  };
}

class MockElement {
  constructor(id = '', tagName = 'DIV') {
    this.id = id;
    this.tagName = tagName;
    this.className = '';
    this._html = '';
    this.textContent = '';
    this.value = '0';
    this.checked = true;
    this.style = { display: '' };
    this.dataset = {};
    this.children = [];
    this.width = 668;
    this.height = 540;
    this._ctx2d = makeMockCtx2d(this);
    this._listeners = {};
    this._attrs = {};
    this.classList = {
      _set: new Set(),
      add: (...c) => c.forEach(x => this.classList._set.add(x)),
      remove: (...c) => c.forEach(x => this.classList._set.delete(x)),
      toggle: (c, force) => {
        const on = force !== undefined ? Boolean(force) : !this.classList._set.has(c);
        if (on) this.classList._set.add(c); else this.classList._set.delete(c);
      },
      contains: c => this.classList._set.has(c),
    };
  }
  get innerHTML() { return this._html; }
  set innerHTML(v) { this._html = String(v); this.children = []; }
  appendChild(ch) { this.children.push(ch); return ch; }
  querySelectorAll() { return []; }
  getContext(kind) { return kind === '2d' ? this._ctx2d : null; }
  getBoundingClientRect() { return { left: 0, top: 0, width: this.width, height: this.height }; }
  setAttribute(k, v) { this._attrs[String(k)] = String(v); }
  getAttribute(k) { return this._attrs[String(k)] ?? null; }
  addEventListener(ev, fn) { (this._listeners[ev] ||= []).push(fn); }
  click() { if (this.onclick) this.onclick({ preventDefault() {}, target: this }); }
}

function createPreviewVm(locationSearch = '', payloadOverride = null) {
  const elements = new Map();
  const getEl = (id) => {
    if (!elements.has(id)) elements.set(id, new MockElement(id));
    return elements.get(id);
  };
  const tabHumanBtn = new MockElement('', 'BUTTON'); tabHumanBtn.dataset.tab = 'tab-human';
  const tabArenaBtn = new MockElement('', 'BUTTON'); tabArenaBtn.dataset.tab = 'tab-arena';
  const tabBalanceBtn = new MockElement('', 'BUTTON'); tabBalanceBtn.dataset.tab = 'tab-balance';
  const payload = payloadOverride || apiPayload;

  const sandbox = {
    console,
    WebAssembly,
    Float32Array,
    Uint8ClampedArray,
    Math,
    Number,
    String,
    Boolean,
    Object,
    Array,
    Set,
    Promise,
    Error,
    URLSearchParams,
    Date,
    performance: { now: () => 1000 },
    setTimeout: () => 1,
    clearTimeout: () => {},
    setInterval: () => 1,
    clearInterval: () => {},
    requestAnimationFrame: () => 1,
    navigator: { clipboard: { writeText: async () => {} } },
    location: { search: locationSearch, href: 'http://localhost:8080/' + locationSearch },
    Image: class {
      constructor() { this.naturalWidth = 3890; this.naturalHeight = 3382; }
      set src(_u) { if (this.onload) this.onload(); }
    },
    fetch: async (url) => {
      if (url === '/api/bundles') return { ok: true, json: async () => structuredClone(payload) };
      if (url === '/api/character-balance') return { ok: true, json: async () => structuredClone(balancePayload) };
      if (url === '/api/godot-web-status') {
        return { ok: true, json: async () => ({ godot_web_ready: payload.godot_web_ready, pck_version: payload.godot_web_bootstrap?.pck_version || 'testpck' }) };
      }
      if (url === '/rust_combat_sim.wasm') {
        return { ok: true, arrayBuffer: async () => wasmBytes.buffer.slice(wasmBytes.byteOffset, wasmBytes.byteOffset + wasmBytes.byteLength) };
      }
      throw new Error(`Unexpected fetch: ${url}`);
    },
    window: { addEventListener() {} },
    document: {
      createElement: (tag) => new MockElement('', tag.toUpperCase()),
      getElementById: (id) => getEl(id),
      querySelector: (sel) => getEl(sel),
      querySelectorAll: (sel) => {
        if (sel === '.tab-btn') return [tabHumanBtn, tabArenaBtn, tabBalanceBtn];
        if (sel === '.tab-view') return [getEl('tab-human'), getEl('tab-arena'), getEl('tab-balance')];
        return [];
      },
    },
  };
  vm.createContext(sandbox);
  vm.runInContext(jsCode, sandbox);
  return { sandbox, getEl, tabHumanBtn, tabArenaBtn, tabBalanceBtn };
}

// =========================================================================
// RUN 1: DEFAULT TAB 1 HUMAN TEST + TAB 2 REAL GODOT WEB E2E
// =========================================================================
const run1 = createPreviewVm('');
await new Promise(r => setTimeout(r, 60));
const T = run1.sandbox.__TEST__;
const getEl = run1.getEl;

assert.equal(getEl('runtimeErrorBanner').textContent, '', 'initApp must produce ZERO runtime errors');
assert.equal(T.state.activeTab, 'tab-human', 'Default active tab must be Tab 1 Human Test');
assert.ok(!getEl('godotWebFrame').src, 'Godot Web iframe must lazy-load ONLY when Tab 2 is activated');
assert.equal(T.state.releaseRosterCount, 13, 'Finalized roster must include all 13 approved characters');
assert.ok(T.state.wasmExports, 'Rust WASM 60Hz stepper must instantiate cleanly');

// Verify all 13 finalized characters in Tab 1 Human Test (0 errors, Rust WASM stepping, composite layers)
const urlBefore = run1.sandbox.location.href;
for (const ch of apiPayload.roster.characters) {
  T.selectCharacter(ch.character_id);
  assert.equal(T.state.activeChar.character_id, ch.character_id);
  assert.equal(run1.sandbox.location.href, urlBefore, 'Selecting a character in Tab 1 must NOT modify URL');
  const bundle = T.state.bundlesById[ch.modes.combined_1layer.bundle_id];
  const contract = bundle.render_contract;
  assert.ok(bundle && Object.keys(bundle.animations).length >= 1, `${ch.character_id} must expose animations`);

  // Step inspector animation via Rust WASM 60Hz stepper
  const firstClip = Object.keys(bundle.animations)[0];
  T.state.activeClipName = firstClip;
  T.state.stepIdx = 0;
  T.state.stepElapsedMs = 0;
  T.state.playing = true;
  for (let i = 0; i < 20; i++) T.stepInspectorAnimation(1000 / 60);
  T.renderInspector();
  assert.equal(getEl('runtimeErrorBanner').textContent, '', `${ch.character_id} must render cleanly in Tab 1`);

  if (contract?.aura?.loop_clip && bundle.animations[contract.aura.loop_clip]) {
    const layers = T.getLayerFramesForStep(contract.locomotion?.clip || 'idle', 0, { auraEnabled: true, fxTicks: 0 });
    assert.deepEqual(Array.from(layers, x => x.layer), ['Aura', 'Body']);
  }
  if (contract?.target_slashes) {
    const q = contract.target_slashes;
    const anim = bundle.animations[q.body_clip];
    const total = anim.frames.reduce((s, f) => s + f.duration_ticks, 0);
    let visible = 0;
    for (let tick = 0; tick < total; tick++) {
      let idx = 0, left = tick;
      while (idx < anim.frames.length - 1 && left >= anim.frames[idx].duration_ticks) left -= anim.frames[idx++].duration_ticks;
      const layers = T.getLayerFramesForStep(q.body_clip, idx, { elapsedMs: left * 1000 / 60, auraEnabled: false });
      const strike = q.strikes.find(x => tick >= x.at_tick && tick < x.at_tick + x.duration_ticks);
      assert.deepEqual(Array.from(layers, x => x.layer), strike ? ['Body', 'TargetSlash'] : ['Body']);
      if (strike) visible++;
    }
    assert.equal(visible, 18);
  }
  if (contract?.chilopoda) {
    const b = bundle;
    const layersAt = (clip, tick) => {
      const a = b.animations[clip];
      let idx = 0, left = tick;
      while (idx < a.frames.length - 1 && left >= a.frames[idx].duration_ticks) left -= a.frames[idx++].duration_ticks;
      return T.getLayerFramesForStep(clip, idx, { elapsedMs: left * 1000 / 60, fxTicks: 0 });
    };
    let hidden = 0;
    for (let tick = 0; tick < 90; tick++) {
      const body = layersAt('attack_light', tick).find(l => l.layer === 'Body');
      if (tick >= 24 && tick < 54) { hidden++; assert.equal(body, undefined); }
      else assert.ok(body);
    }
    assert.equal(hidden, 30);
    assert.equal(layersAt('power_up', 16).filter(l => l.layer === 'FireballFX').length, 1);
  }
}

// Verify Floating Camera metrics & Agent coordinate spec [DR7-EDIT-SPEC]
T.selectCharacter('floating_camera');
assert.deepEqual(Array.from(T.getBodyDims(T.state.activeChar)), [70, 74]);
T.state.selectedRect = { x: 10, y: 20, w: 30, h: 40 };
T.updateAgentSpecText();
assert.ok(getEl('txtAgentSpec').value.includes('[DR7-EDIT-SPEC]'), 'Tab 1 must format [DR7-EDIT-SPEC] coordinate report');

// Verify Tab 1 Dragon Ball Item Inspector & static Bag Slot icon (0 sparkle FX in bag)
const dbItem = T.state.itemsById.dragon_balls;
assert.ok(dbItem, 'dragon_balls item catalog must load');
assert.ok(T.sampleItemSparkleFrame(dbItem, 0).total >= 6, 'Dragon ball diagonal sheen must have >=6 frames');
T.renderDragonBallItemInspector();
assert.ok(getEl('itemInspectCanvas')._ctx2d._drawCalls > 10, 'Item Inspector must draw all 7 Dragon Balls');
assert.ok(getEl('bagSlotTab1Canvas')._ctx2d._drawCalls >= 7, 'Tab 1 Bag slot must draw 7 static 1x icons');

// =========================================================================
// RUN 2: TAB 2 REAL GODOT WEB STAGE + DEVICE PROFILES D1/D2/D4 + APK/IPA
// =========================================================================
run1.tabArenaBtn.click();
assert.equal(T.state.activeTab, 'tab-arena');
if (apiPayload.godot_web_ready) {
  assert.ok(getEl('godotWebFrame').src.includes('/godot-web/index.html?dev_sandbox=1'), 'Activating Tab 2 must lazy-load Godot Web iframe');
  assert.equal(getEl('godotWebFrame').style.display, 'block');
}
assert.ok(getEl('arenaStageMetrics').innerHTML.includes('Viewport Logic'), 'Tab 2 must render Stage & Viewport Metrics');

// Verify Redmi K70E (2712x1220) fractional & integer scaling + 720p (<1080p guard)
const k70e = { id: 'redmi_k70e', name: 'Redmi K70E', width_px: 2712, height_px: 1220, dpr: 3.0, safe_area_px: [120, 0, 2472, 1220] };
const mFrac = T.computeDeviceLayoutMetrics(k70e, false);
assert.equal(mFrac.visW, 2401, 'K70E fractional expand must be 2401x1080');
assert.equal(mFrac.visH, 1080);
assert.equal(mFrac.integerApplied, false);

const mInt = T.computeDeviceLayoutMetrics(k70e, true);
assert.equal(mInt.visW, 2712, 'K70E Pixel Perfect integer must be 2712x1220');
assert.equal(mInt.visH, 1220);
assert.equal(mInt.integerApplied, true);

const p720 = { id: 'hd_720p', name: '720p Guard', width_px: 1280, height_px: 720, dpr: 2.0 };
const m720 = T.computeDeviceLayoutMetrics(p720, true);
assert.equal(m720.below1080p, true);
assert.equal(m720.integerApplied, false, '<1080p devices must guard against integer scale down-clipping');

// Verify APK & IPA info rendering
T.applyAndroidApkInfo({ available: true, filename: 'dr7-studio-debug.apk', size_mb: 48.2, sha256: 'abcdef1234567890' });
assert.ok(getEl('btnDownloadAndroidApkHeader').textContent.includes('48.2 MB'));
assert.equal(getEl('btnDownloadAndroidApkHeader').getAttribute('aria-disabled'), 'false');
T.applyIosIpaInfo({ available: false });
assert.equal(getEl('btnDownloadIosIpaHeader').getAttribute('aria-disabled'), 'true');

// =========================================================================
// RUN 3: ?tab=arena FAST-PATH BOOT
// =========================================================================
const runArenaBoot = createPreviewVm('?tab=arena', { ...apiPayload, godot_web_ready: true });
await new Promise(r => setTimeout(r, 60));
assert.equal(runArenaBoot.sandbox.__TEST__.state.activeTab, 'tab-arena', 'URL ?tab=arena must auto-activate Tab 2 on boot');
assert.ok(runArenaBoot.getEl('godotWebFrame').src.includes('/godot-web/index.html?dev_sandbox=1'));
assert.equal(runArenaBoot.getEl('runtimeErrorBanner').textContent, '');

// =========================================================================
// RUN 4: TAB 3 DEDICATED CHARACTER BALANCE MANAGER (LOCALHOST ONLY)
// =========================================================================
run1.tabBalanceBtn.click();
await new Promise(r => setTimeout(r, 40));
assert.equal(T.state.activeTab, 'tab-balance', 'Clicking Tab 3 button must activate tab-balance');
assert.equal(T.balanceState.loaded, true, 'Tab 3 must load /api/character-balance cleanly');
assert.ok(T.balanceState.characterOrder.length >= 14, 'Tab 3 must list all 13 roster chars + boss_drum');
assert.ok(T.balanceState.draftChars.songoku && T.balanceState.draftChars.tapion && T.balanceState.draftChars.boss_drum);

T.selectBalanceCharacter('songoku');
assert.equal(T.balanceState.activeCharId, 'songoku');
assert.equal(T.getCharacterBalanceChanges().length, 0);

// Edit HP, flight speed, and Kamehameha damage -> verify [DR7-BALANCE-SPEC] JSON export
T.setBalanceStatValue('songoku', 'base_stats', 'max_hp', 1850);
T.setBalanceStatValue('songoku', 'movement', 'flight_speed_px_s', 460);
T.setBalanceStatValue('songoku', 'skills', 'default_dmg', 420, 'kamehameha');
const diffs = T.getCharacterBalanceChanges();
assert.equal(diffs.length, 3, 'Must track exact 3 edited stat changes');
const specRaw = T.buildBalanceAgentSpecJson();
assert.ok(specRaw.startsWith('[DR7-BALANCE-SPEC]\n') && specRaw.endsWith('\n[/DR7-BALANCE-SPEC]'));
const specParsed = JSON.parse(specRaw.replace(/^\[DR7-BALANCE-SPEC\]\n/, '').replace(/\n\[\/DR7-BALANCE-SPEC\]$/, ''));
assert.equal(specParsed.spec_type, 'DR7-BALANCE-SPEC');
assert.equal(specParsed.total_changes, 3);
assert.equal(specParsed.proposed_characters.songoku.base_stats.max_hp, 1850);
assert.equal(specParsed.proposed_characters.songoku.skills.kamehameha.default_dmg, 420);
assert.ok(specParsed.source_balance_sha256.length >= 32);

T.resetBalanceCharacter('songoku');
assert.equal(T.getCharacterBalanceChanges().length, 0, 'Resetting character must restore baseline stats');
assert.equal(getEl('runtimeErrorBanner').textContent, '', 'Tab 3 Balance Manager must produce ZERO runtime errors');

console.log('[OK] Modular Localhost Frontend E2E (Tab 1 Human Test + Rust WASM + Tab 2 Real Godot Web + Tab 3 Balance Manager) PASSED!');
