// =========================================================================
// GLOBAL STATE, ASSET LOADER, BOOTSTRAP & EVENT WIRING (MODULAR PREVIEW APP)
// =========================================================================

const RULER_PAD = 28;
const state = {
  api: null,
  terrain: null,
  mapWebPath: null,
  wasmExports: null,
  bundlesById: {},
  itemsById: {},
  images: {},
  imagePromises: {},
  failedAssets: {},
  rosterFilter: 'all',
  rosterSearch: '',
  activeChar: null,
  archMode: 'combined_1layer',
  stepperEngine: 'rust_wasm',   // 'rust_wasm' | 'godot_spec'
  activeClipName: 'idle',
  auraEnabled: false,
  fxTicks: 0,
  playing: true,
  autoReplayOneshot: true,
  speedMult: 1.0,
  stepIdx: 0,
  stepElapsedMs: 0,
  zoom: 2,
  bgMode: 'dark',
  showMapGrid: true,
  showBBox: true,
  dragStart: null,
  selectedRect: null,
  selectedPolygon: null,
  selectionMode: 'rect',
  selectionPointerId: null,
  activeTag: 'CHINH_NET',
  pinnedSpecs: [],
  activeTab: 'tab-human',
  itemZoom: 3,
  itemBgMode: 'dark',
  itemSparkleEnabled: true,
  itemSparklePlaying: true,
  itemSparkleElapsedMs: 0,
};

const offscreenCanvas = document.createElement('canvas');
offscreenCanvas.width = 320;
offscreenCanvas.height = 256;
const offCtx = offscreenCanvas.getContext('2d', { willReadFrequently: true });

function getCanvasSize(ch = state.activeChar) {
  const sz = ch && ch.map_sync_metrics && ch.map_sync_metrics.canvas_size_px;
  return (Array.isArray(sz) && sz.length === 2) ? [sz[0], sz[1]] : [320, 256];
}

function ensureOffscreenSize(cw, ch) {
  if (offscreenCanvas.width !== cw || offscreenCanvas.height !== ch) {
    offscreenCanvas.width = cw;
    offscreenCanvas.height = ch;
  }
}

function showRuntimeError(context, err) {
  console.error(context, err);
  const el = document.getElementById('runtimeErrorBanner');
  if (el) {
    el.style.display = 'block';
    el.textContent = `[Lỗi Runtime tại ${context}]: ${err && err.message ? err.message : String(err)}`;
  }
}

let _assetRedrawTimer = null;
function scheduleUiAssetRedraw(immediate = false) {
  const flush = () => {
    _assetRedrawTimer = null;
    if (!state.api) return;
    if (state.api?.roster?.characters?.length) renderRosterList();
    if (state.activeChar) buildFilmstrip(getActiveTimelineFrames());
    if (state.activeTab === 'tab-human') {
      renderInspector();
      renderDragonBallItemInspector();
    }
  };
  if (immediate || typeof setTimeout !== 'function') {
    flush();
    return;
  }
  if (_assetRedrawTimer !== null) return;
  _assetRedrawTimer = setTimeout(flush, 60);
}

function loadImage(url, attempt = 0) {
  if (!url) return Promise.reject(new Error('URL ảnh rỗng'));
  if (state.images[url]) return Promise.resolve(state.images[url]);
  if (attempt === 0 && state.imagePromises[url]) return state.imagePromises[url];
  const p = new Promise((resolve, reject) => {
    const img = new Image();
    let settled = false;
    const timer = typeof setTimeout === 'function'
      ? setTimeout(() => {
          if (settled) return;
          settled = true;
          delete state.imagePromises[url];
          if (attempt < 2) {
            setTimeout(() => loadImage(url, attempt + 1).then(resolve, reject), 450 * (attempt + 1));
          } else {
            reject(new Error(`Quá thời gian tải ảnh ${url}`));
          }
        }, 45000)
      : null;
    const done = ok => {
      if (settled) return;
      settled = true;
      if (timer !== null && typeof clearTimeout === 'function') clearTimeout(timer);
      delete state.imagePromises[url];
      const w = img.naturalWidth || img.width || 0;
      if (ok && w > 0) {
        state.images[url] = img;
        delete state.failedAssets[url];
        scheduleUiAssetRedraw();
        resolve(img);
      } else if (attempt < 2 && typeof setTimeout === 'function') {
        setTimeout(() => loadImage(url, attempt + 1).then(resolve, reject), 450 * (attempt + 1));
      } else {
        state.failedAssets[url] = true;
        reject(new Error(`Không tải được ảnh ${url}`));
      }
    };
    img.onload = () => done(true);
    img.onerror = () => done(false);
    img.src = url;
  }).catch(err => {
    if (attempt >= 2) showRuntimeError('loadImage', err);
    throw err;
  });
  state.imagePromises[url] = p;
  return p;
}

function ensureBundleImagesLoaded(bundle) {
  if (!bundle || !bundle.animations) return;
  if (state.activeTab === 'tab-arena') return;
  for (const anim of Object.values(bundle.animations)) {
    for (const f of (anim.frames || [])) {
      if (f?.atlas_url && !state.images[f.atlas_url]) {
        loadImage(f.atlas_url).catch(() => null);
      }
    }
  }
}

function getCharBundle(ch = state.activeChar) {
  if (!ch || !ch.modes || !ch.modes.combined_1layer) return null;
  const cId = ch.modes.combined_1layer.bundle_id;
  return cId ? state.bundlesById[cId] : null;
}

function startDeferredPreviewAssets() {
  if (state._previewAssetsStarted) return;
  state._previewAssetsStarted = true;
  const prio = Array.isArray(state._deferredPriorityUrls) ? state._deferredPriorityUrls : [];
  const bg = Array.isArray(state._deferredBgUrls) ? state._deferredBgUrls : [];
  (async () => {
    if (prio.length) {
      await Promise.allSettled(prio.map(u => loadImage(u).catch(() => null)));
      scheduleUiAssetRedraw(true);
    }
    for (let i = 0; i < bg.length; i += 2) {
      await Promise.allSettled(bg.slice(i, i + 2).map(u => loadImage(u).catch(() => null)));
    }
    scheduleUiAssetRedraw(true);
  })();
}

function activateTab(targetTabId) {
  document.querySelectorAll('.tab-btn').forEach(b => {
    b.classList.toggle('active', b.dataset.tab === targetTabId);
  });
  document.querySelectorAll('.tab-view').forEach(v => {
    v.classList.toggle('active', v.id === targetTabId);
  });
  state.activeTab = targetTabId;
  if (targetTabId === 'tab-human') {
    startDeferredPreviewAssets();
    renderInspector();
    renderDragonBallItemInspector();
  } else if (targetTabId === 'tab-arena') {
    updateArenaFrameLayout(true);
  } else if (targetTabId === 'tab-balance' && typeof globalThis.onActivateBalanceTab === 'function') {
    globalThis.onActivateBalanceTab();
  }
}

async function initApp() {
  try {
    const earlyQuery = typeof URLSearchParams === 'function'
      ? new URLSearchParams(globalThis.location?.search || '') : null;
    const earlyTab = earlyQuery?.get('tab');

    // Fast-path ?tab=arena: start real Godot Web iframe immediately via tiny /api/godot-web-status (<2ms)
    if (earlyTab === 'arena' && typeof document !== 'undefined') {
      fetch('/api/godot-web-status').then(r => r && r.ok ? r.json() : null).then(st => {
        if (!st || !st.godot_web_ready) return;
        activateTab('tab-arena');
        godotStage.godotWebReady = true;
        godotStage.godotWebVersion = String(st.pck_version || '');
        updateArenaFrameLayout(true);
      }).catch(() => null);
    }

    const [bRes, wasmBytes] = await Promise.all([
      fetch('/api/bundles').then(r => r.json()),
      fetch('/rust_combat_sim.wasm').then(r => r.ok ? r.arrayBuffer() : null).catch(() => null),
    ]);
    state.api = bRes;
    state.releaseRosterCount = bRes.roster.characters.length;
    if (bRes.review?.roster?.characters?.length && bRes.review?.bundles?.length) {
      bRes.roster.characters.push(...bRes.review.roster.characters);
      bRes.bundles.push(...bRes.review.bundles);
    }
    state.terrain = bRes.terrain || null;
    applyArenaStageConfig(bRes.arena_stage);
    applyDeviceProfilesConfig(bRes.device_profiles, bRes.godot_web_ready, bRes.godot_web_bootstrap);
    applyAndroidApkInfo(bRes.android_apk);
    applyIosIpaInfo(bRes.ios_ipa);

    if (wasmBytes) {
      const mod = await WebAssembly.instantiate(wasmBytes, {});
      state.wasmExports = mod.instance.exports;
    }

    const reviewQuery = typeof URLSearchParams === 'function'
      ? new URLSearchParams(globalThis.location?.search || '') : null;
    const reqTab = reviewQuery?.get('tab');
    const priorityUrlSet = new Set();
    const bgUrlSet = new Set();
    if (state.mapWebPath) bgUrlSet.add(state.mapWebPath);

    state.itemsById = {};
    if (bRes.items?.by_id) {
      for (const [itemId, itemSet] of Object.entries(bRes.items.by_id)) {
        state.itemsById[itemId] = itemSet;
        if (itemSet.atlas_url) priorityUrlSet.add(itemSet.atlas_url);
      }
    }
    for (const b of bRes.bundles) {
      state.bundlesById[b.id] = b;
      for (const anim of Object.values(b.animations)) {
        for (const f of anim.frames) {
          if (f.atlas_url) bgUrlSet.add(f.atlas_url);
        }
      }
    }

    const firstChar = bRes.roster.characters.find(c => c.character_id === reviewQuery?.get('character'))
      || bRes.roster.characters[0] || null;
    const firstBundle = firstChar ? getCharBundle(firstChar) : null;
    if (firstBundle) {
      for (const anim of Object.values(firstBundle.animations || {})) {
        for (const f of (anim.frames || [])) {
          if (f?.atlas_url) priorityUrlSet.add(f.atlas_url);
        }
      }
    }
    for (const u of priorityUrlSet) bgUrlSet.delete(u);

    setupEventListeners();
    renderParityHeader();
    updateArenaFrameLayout(false);

    if (reqTab === 'arena') activateTab('tab-arena');
    else if (reqTab === 'human') activateTab('tab-human');
    else if (reqTab === 'balance') activateTab('tab-balance');

    const deferForGodotArena = (state.activeTab === 'tab-arena' && godotStage.godotWebReady);
    state._deferredPriorityUrls = Array.from(priorityUrlSet);
    state._deferredBgUrls = Array.from(bgUrlSet);
    state._previewAssetsStarted = false;

    if (!deferForGodotArena) {
      state._previewAssetsStarted = true;
      const priorityPromises = state._deferredPriorityUrls.map(u => loadImage(u).catch(() => null));
      if (priorityPromises.length) {
        let capTimer = null;
        await Promise.race([
          Promise.allSettled(priorityPromises).finally(() => {
            if (capTimer !== null && typeof clearTimeout === 'function') clearTimeout(capTimer);
          }),
          new Promise(res => {
            capTimer = typeof setTimeout === 'function' ? setTimeout(res, 3500) : null;
            if (capTimer === null) res();
          }),
        ]);
      }
    }

    if (firstChar) {
      selectCharacter(firstChar.character_id);
      const reviewClip = reviewQuery?.get('clip');
      const reviewAnimation = getCharBundle(firstChar)?.animations[reviewClip];
      if (reviewAnimation) {
        state.activeClipName = reviewClip;
        const requestedFrame = Number(reviewQuery.get('frame') || 0);
        state.stepIdx = Number.isFinite(requestedFrame)
          ? Math.max(0, Math.min(reviewAnimation.frames.length - 1, Math.floor(requestedFrame))) : 0;
        state.stepElapsedMs = 0;
        state.playing = reviewQuery.get('paused') !== '1';
        syncClipChoices();
        updatePlayButtonUI();
      }
    } else {
      renderEmptyStateUI();
    }

    renderInspector();
    renderDragonBallItemInspector();
    requestAnimationFrame(mainLoop);

    if (!deferForGodotArena) {
      const remaining = state._deferredBgUrls;
      (async () => {
        for (let i = 0; i < remaining.length; i += 2) {
          await Promise.allSettled(remaining.slice(i, i + 2).map(u => loadImage(u).catch(() => null)));
        }
        scheduleUiAssetRedraw(true);
      })();
    }
  } catch (err) {
    showRuntimeError('initApp', err);
  }
}

let prevNow = performance.now();
function mainLoop(now) {
  requestAnimationFrame(mainLoop);
  const wallDtMs = Math.max(0, now - prevNow);
  const dtMs = Math.min(50, Math.max(1, wallDtMs));
  prevNow = now;
  try {
    if (state.activeTab === 'tab-human') {
      stepInspectorAnimation(dtMs);
      stepItemSparkle(dtMs);
      renderInspector();
      renderDragonBallItemInspector();
    }
  } catch (err) {
    showRuntimeError(state.activeTab, err);
  }
}

function setupEventListeners() {
  const chkAura = document.getElementById('chkIndependentAura');
  if (chkAura) chkAura.onchange = e => { state.auraEnabled = e.target.checked; renderInspector(); };

  document.querySelectorAll('.tab-btn').forEach(btn => {
    btn.onclick = () => activateTab(btn.dataset.tab);
  });

  const inpSearch = document.getElementById('inpSearchChar');
  if (inpSearch) inpSearch.oninput = e => { state.rosterSearch = e.target.value; renderRosterList(); };
  document.querySelectorAll('#rosterFilters .filter-pill').forEach(pill => {
    pill.onclick = () => {
      document.querySelectorAll('#rosterFilters .filter-pill').forEach(p => p.classList.remove('active'));
      pill.classList.add('active');
      state.rosterFilter = pill.dataset.filter;
      renderRosterList();
    };
  });

  const selStepper = document.getElementById('selStepperEngine');
  if (selStepper) {
    selStepper.onchange = e => {
      state.stepperEngine = e.target.value;
      const desc = document.getElementById('tab1RuntimeDesc');
      if (desc) {
        desc.innerHTML = state.stepperEngine === 'rust_wasm'
          ? 'Bộ nhịp 60Hz bằng <b>Rust WASM (<code>rust_combat_sim.wasm</code>)</b> + Vẽ khung đo Pixel bằng <b>Canvas2D</b> (đọc 1:1 <code>.tres</code> &amp; PNG).'
          : 'Bộ nhịp 60Hz bằng <b>Godot 4 <code>SpriteFrames.tres</code> Spec</b> + Vẽ khung đo Pixel bằng <b>Canvas2D</b> (đọc 1:1 <code>.tres</code> &amp; PNG).';
      }
    };
  }

  const selZoom = document.getElementById('selZoom');
  if (selZoom) selZoom.onchange = e => { state.zoom = Number(e.target.value); };
  const selBg = document.getElementById('selBg');
  if (selBg) selBg.onchange = e => { state.bgMode = e.target.value; };
  const chkMapGrid = document.getElementById('chkMapGrid');
  if (chkMapGrid) chkMapGrid.onchange = e => { state.showMapGrid = e.target.checked; };
  const chkBBox = document.getElementById('chkBBox');
  if (chkBBox) chkBBox.onchange = e => { state.showBBox = e.target.checked; };
  const btnClearRect = document.getElementById('btnClearRect');
  if (btnClearRect) btnClearRect.onclick = () => { state.selectedRect = null; state.selectedPolygon = null; state.dragStart = null; updateAgentSpecText(); };
  const selSelMode = document.getElementById('selSelectionMode');
  if (selSelMode) selSelMode.onchange = e => { state.selectionMode = e.target.value; state.selectedRect = null; state.selectedPolygon = null; state.dragStart = null; updateAgentSpecText(); };

  const btnPP = document.getElementById('btnPlayPause');
  if (btnPP) {
    btnPP.onclick = () => {
      const tl = getActiveTimelineFrames();
      if (!tl.frames.length) return;
      if (!state.playing) {
        if (state.stepIdx >= tl.frames.length - 1) state.stepIdx = 0;
        state.stepElapsedMs = 0;
        state.playing = true;
      } else {
        state.playing = false;
      }
      const sl = document.getElementById('frameSlider');
      if (sl) sl.value = state.stepIdx;
      highlightFilmstrip();
      updatePlayButtonUI();
      updateAgentSpecText();
    };
  }

  const chkAutoReplay = document.getElementById('chkAutoReplay');
  if (chkAutoReplay) chkAutoReplay.onchange = e => { state.autoReplayOneshot = e.target.checked; };

  const frameSlider = document.getElementById('frameSlider');
  if (frameSlider) {
    frameSlider.oninput = e => {
      state.playing = false;
      state.stepIdx = Number(e.target.value);
      state.stepElapsedMs = 0;
      updatePlayButtonUI();
      highlightFilmstrip();
      updateAgentSpecText();
    };
  }
  const btnPrev = document.getElementById('btnPrevFrame');
  if (btnPrev) {
    btnPrev.onclick = () => {
      state.playing = false;
      const len = Math.max(1, getActiveTimelineFrames().frames.length);
      state.stepIdx = (state.stepIdx - 1 + len) % len;
      state.stepElapsedMs = 0;
      if (frameSlider) frameSlider.value = state.stepIdx;
      updatePlayButtonUI(); highlightFilmstrip(); updateAgentSpecText();
    };
  }
  const btnNext = document.getElementById('btnNextFrame');
  if (btnNext) {
    btnNext.onclick = () => {
      state.playing = false;
      const len = Math.max(1, getActiveTimelineFrames().frames.length);
      state.stepIdx = (state.stepIdx + 1) % len;
      state.stepElapsedMs = 0;
      if (frameSlider) frameSlider.value = state.stepIdx;
      updatePlayButtonUI(); highlightFilmstrip(); updateAgentSpecText();
    };
  }
  const selSpeed = document.getElementById('selSpeed');
  if (selSpeed) selSpeed.onchange = e => { state.speedMult = Number(e.target.value); };

  const canvas = document.getElementById('inspectorCanvas');
  if (canvas) {
    const toCanvasCoords = (ev) => {
      const [cw, ch] = getCanvasSize();
      const rect = canvas.getBoundingClientRect();
      const sx = (ev.clientX - rect.left) * (canvas.width / rect.width) - RULER_PAD;
      const sy = (ev.clientY - rect.top) * (canvas.height / rect.height) - RULER_PAD;
      return {
        x: Math.max(0, Math.min(cw - 1, Math.floor(sx / state.zoom))),
        y: Math.max(0, Math.min(ch - 1, Math.floor(sy / state.zoom))),
      };
    };

    canvas.style.touchAction = 'none';
    canvas.addEventListener('pointerdown', ev => {
      if (!state.activeChar || state.dragStart || (ev.button !== undefined && ev.button !== 0)) return;
      ev.preventDefault();
      canvas.setPointerCapture?.(ev.pointerId);
      state.selectionPointerId = ev.pointerId;
      state.playing = false; updatePlayButtonUI();
      renderInspector();
      const p = toCanvasCoords(ev);
      state.selectedPolygon = state.selectionMode === 'lasso' ? [p] : null;
      state.dragStart = p;
      state.selectedRect = { x: p.x, y: p.y, w: 1, h: 1 };
      updateAgentSpecText();
    });
    const moveSelection = ev => {
      if (!state.activeChar) return;
      const p = toCanvasCoords(ev);
      const px = offCtx.getImageData(p.x, p.y, 1, 1).data;
      const layers = getLayerFramesForStep(state.activeClipName, state.stepIdx, { elapsedMs: state.stepElapsedMs, fxTicks: state.fxTicks });
      const hit = sourceLayerAt(layers, p.x, p.y);
      const topF = (layers.find(l => l.layer === 'Body') || layers[layers.length - 1])?.frame;
      const anc = state.activeChar.map_sync_metrics.foot_anchor_px;
      document.getElementById('cursorCoord').textContent = `Canvas: (${p.x}, ${p.y}) | Offset chân: (${p.x - anc[0]}, ${p.y - anc[1]})`;
      if (topF) {
        document.getElementById('cursorAtlas').textContent = hit ? `Atlas ${hit.item.layer}: (${hit.x}, ${hit.y})` : `Atlas thân: (${topF.x + p.x}, ${topF.y + p.y})`;
      }
      document.getElementById('cursorSwatch').style.background = `rgba(${px[0]},${px[1]},${px[2]},${(px[3] / 255).toFixed(2)})`;
      document.getElementById('cursorRgba').textContent = `RGBA: (${px[0]}, ${px[1]}, ${px[2]}, ${px[3]})`;

      if (state.dragStart && ev.pointerId === state.selectionPointerId) {
        if (state.selectedPolygon) {
          const last = state.selectedPolygon[state.selectedPolygon.length - 1];
          if (last.x !== p.x || last.y !== p.y) state.selectedPolygon.push(p);
          let x = p.x, y = p.y, right = p.x, bottom = p.y;
          for (const q of state.selectedPolygon) {
            x = Math.min(x, q.x); y = Math.min(y, q.y);
            right = Math.max(right, q.x); bottom = Math.max(bottom, q.y);
          }
          state.selectedRect = { x, y, w: right - x + 1, h: bottom - y + 1 };
        } else {
          const x0 = Math.min(state.dragStart.x, p.x);
          const y0 = Math.min(state.dragStart.y, p.y);
          const x1 = Math.max(state.dragStart.x, p.x);
          const y1 = Math.max(state.dragStart.y, p.y);
          state.selectedRect = { x: x0, y: y0, w: x1 - x0 + 1, h: y1 - y0 + 1 };
        }
        updateAgentSpecText();
      }
    };
    canvas.addEventListener('pointermove', moveSelection);
    const finishSelection = ev => {
      if (ev.pointerId !== state.selectionPointerId) return;
      if (ev.type !== 'pointercancel') moveSelection(ev);
      state.dragStart = null; state.selectionPointerId = null;
      if (state.selectedPolygon && !selectionPixelRuns(state.selectedRect, state.selectedPolygon).length) {
        state.selectedPolygon = null; state.selectedRect = null;
      }
      updateAgentSpecText();
    };
    canvas.addEventListener('pointerup', finishSelection);
    canvas.addEventListener('pointercancel', ev => {
      if (ev.pointerId !== state.selectionPointerId) return;
      state.selectedPolygon = null; state.selectedRect = null;
      finishSelection(ev);
    });
  }

  document.querySelectorAll('#tagButtons .tag-btn').forEach(btn => {
    btn.onclick = () => {
      document.querySelectorAll('#tagButtons .tag-btn').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      state.activeTag = btn.dataset.tag;
      updateAgentSpecText();
    };
  });
  const inpNote = document.getElementById('inpOwnerNote');
  if (inpNote) inpNote.oninput = updateAgentSpecText;
  const btnCopy = document.getElementById('btnCopySpec');
  if (btnCopy) {
    btnCopy.onclick = async () => {
      const txt = document.getElementById('txtAgentSpec').value;
      await navigator.clipboard.writeText(txt);
      btnCopy.textContent = '✅ Đã Copy! Dán thẳng cho Agent';
      setTimeout(() => { btnCopy.textContent = '📋 Copy Thông Số Gửi Agent'; }, 1800);
    };
  }
  const btnPin = document.getElementById('btnAddPin');
  if (btnPin) {
    btnPin.onclick = () => {
      state.pinnedSpecs.push(document.getElementById('txtAgentSpec').value);
      const pl = document.getElementById('pinnedList');
      pl.innerHTML = `Đã ghim <b>${state.pinnedSpecs.length}</b> điểm chỉnh sửa. <a href="#" id="copyAllPins" style="color:var(--gold);">Copy tất cả (${state.pinnedSpecs.length})</a>`;
      const copyAll = document.getElementById('copyAllPins');
      if (copyAll) {
        copyAll.onclick = async (e) => {
          e.preventDefault();
          await navigator.clipboard.writeText(state.pinnedSpecs.join('\n\n'));
          e.target.textContent = '✅ Đã copy toàn bộ!';
        };
      }
    };
  }

  // Tab 1 Dragon Ball Item Inspector controls
  const selItemZoom = document.getElementById('selItemZoom');
  if (selItemZoom) selItemZoom.onchange = e => { state.itemZoom = Number(e.target.value) || 3; renderDragonBallItemInspector(); };
  const selItemBg = document.getElementById('selItemBg');
  if (selItemBg) selItemBg.onchange = e => { state.itemBgMode = e.target.value || 'dark'; renderDragonBallItemInspector(); };
  const chkItemSparkle = document.getElementById('chkItemSparkle');
  if (chkItemSparkle) chkItemSparkle.onchange = e => { state.itemSparkleEnabled = e.target.checked; renderDragonBallItemInspector(); renderDragonBallBagSlots(); };
  const btnItemPP = document.getElementById('btnItemPlayPause');
  if (btnItemPP) {
    btnItemPP.onclick = () => {
      state.itemSparklePlaying = !state.itemSparklePlaying;
      btnItemPP.textContent = state.itemSparklePlaying ? '⏸ Quét sáng' : '▶ Phát quét';
    };
  }

  // Tab 2 Real Godot Web Stage controls
  const chkBezel = document.getElementById('chkPhoneBezel');
  if (chkBezel) chkBezel.onchange = e => { godotStage.showPhoneBezel = e.target.checked; updateArenaFrameLayout(); };
  const selDevProf = document.getElementById('selDeviceProfile');
  if (selDevProf) selDevProf.onchange = e => { godotStage.selectedProfileId = e.target.value || 'fhd_16_9'; updateArenaFrameLayout(); };
  const chkPxPerf = document.getElementById('chkPixelPerfect');
  if (chkPxPerf) chkPxPerf.onchange = e => { godotStage.pixelPerfect = Boolean(e.target.checked); updateArenaFrameLayout(); };
  const chkNative = document.getElementById('chkNative1to1');
  if (chkNative) chkNative.onchange = e => { godotStage.native1to1 = Boolean(e.target.checked); updateArenaFrameLayout(); };
  const chkPin = document.getElementById('chkPinArenaStage');
  if (chkPin) chkPin.onchange = e => { godotStage.pinArenaStage = Boolean(e.target.checked); updateArenaFrameLayout(); };
  const chkGrid = document.getElementById('chkArenaGrid');
  if (chkGrid) chkGrid.onchange = e => { godotStage.showGridOverlay = e.target.checked; updateArenaFrameLayout(); };
  const btnFs = document.getElementById('btnFullscreenArena');
  if (btnFs) {
    btnFs.onclick = () => {
      const target = document.getElementById('arenaPhoneFrame');
      if (target && target.requestFullscreen) target.requestFullscreen().catch(() => {});
    };
  }
  const btnReload = document.getElementById('btnReloadGodotWeb');
  if (btnReload) btnReload.onclick = () => reloadGodotWebFrame();

  if (typeof setupBalancePanelEvents === 'function') setupBalancePanelEvents();

  window.addEventListener('keydown', ev => {
    const tag = ev.target && ev.target.tagName ? ev.target.tagName : '';
    if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
    if (state.activeTab !== 'tab-human') return;
    if (ev.code === 'Space') {
      ev.preventDefault();
      document.getElementById('btnPlayPause')?.click();
    } else if (ev.code === 'KeyE') {
      const chk = document.getElementById('chkIndependentAura');
      if (chk && !chk.disabled) {
        state.auraEnabled = !state.auraEnabled;
        chk.checked = state.auraEnabled;
        renderInspector();
      }
    }
  });
}

globalThis.__TEST__ = {
  state,
  godotStage,
  initApp,
  activateTab,
  loadImage,
  scheduleUiAssetRedraw,
  buildFilmstrip,
  renderRosterList,
  selectCharacter,
  getCanvasSize,
  getBodyDims,
  getLayerFramesForStep,
  stepInspectorAnimation,
  renderInspector,
  selectionPixelRuns,
  updateAgentSpecText,
  offCtx,
  sampleItemSparkleFrame,
  renderDragonBallItemInspector,
  renderDragonBallBagSlots,
  computeDeviceLayoutMetrics,
  applyAndroidApkInfo,
  applyIosIpaInfo,
  getSelectedDeviceProfile,
  updateArenaFrameLayout,
  reloadGodotWebFrame,
  balanceState: typeof balanceState !== 'undefined' ? balanceState : null,
  loadCharacterBalanceData: typeof loadCharacterBalanceData === 'function' ? loadCharacterBalanceData : null,
  selectBalanceCharacter: typeof selectBalanceCharacter === 'function' ? selectBalanceCharacter : null,
  setBalanceStatValue: typeof setBalanceStatValue === 'function' ? setBalanceStatValue : null,
  resetBalanceCharacter: typeof resetBalanceCharacter === 'function' ? resetBalanceCharacter : null,
  resetAllBalanceChanges: typeof resetAllBalanceChanges === 'function' ? resetAllBalanceChanges : null,
  buildBalanceAgentSpecJson: typeof buildBalanceAgentSpecJson === 'function' ? buildBalanceAgentSpecJson : null,
  getCharacterBalanceChanges: typeof getCharacterBalanceChanges === 'function' ? getCharacterBalanceChanges : null,
};

initApp();
