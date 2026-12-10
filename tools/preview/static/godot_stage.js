// =========================================================================
// TAB 2: REAL GODOT 4 WEB STAGE (NO LEGACY CANVAS2D SIMULATION)
// Manages mobile device profiles (D1/D2/D4), K70E bezel/aspect preview,
// Pixel Perfect (Integer), 1:1 CSS px, Safe Area overlay, stage metrics,
// lazy iframe loading (/godot-web/index.html?dev_sandbox=1), and APK/IPA info.
// =========================================================================

const godotStage = {
  viewportWidth: 1920,
  viewportHeight: 1080,
  stageLeftX: -240,
  stageRightX: 6360,
  groundY: 840,
  ppu: 64,
  mapName: 'Núi Teinan (Rocky Plateau)',
  bezelImageSize: [2096, 1166],
  bezelHoleRect: [88, 53, 1920, 1080],
  showPhoneBezel: true,
  native1to1: false,
  pixelPerfect: false,
  pinArenaStage: true,
  showGridOverlay: false,
  deviceProfiles: [],
  selectedProfileId: 'fhd_16_9',
  godotWebReady: false,
  godotWebVersion: '',
};

let _godotBootstrapPollTimer = null;

function applyArenaStageConfig(stage) {
  if (!stage) return;
  const vp = stage.viewport || {};
  const gp = stage.gameplay || {};
  const ext = stage.map?.extended_map || {};
  const wb = ext.world_bounds || {};
  godotStage.viewportWidth = Number(vp.width) || 1920;
  godotStage.viewportHeight = Number(vp.height) || 1080;
  godotStage.ppu = Number(vp.ppu) || 64;
  godotStage.groundY = Number(gp.ground_y) || 840;
  godotStage.stageLeftX = Number.isFinite(Number(wb.left_x)) ? Number(wb.left_x) : -240;
  godotStage.stageRightX = Number.isFinite(Number(wb.right_x)) ? Number(wb.right_x) : 6360;
  godotStage.mapName = String(stage.display_name || stage.map?.name || 'Núi Teinan (Rocky Plateau)');
  if (stage.map?.web_path) state.mapWebPath = stage.map.web_path;
  if (stage.phone_frame) {
    if (Array.isArray(stage.phone_frame.image_size_px) && stage.phone_frame.image_size_px.length === 2) {
      godotStage.bezelImageSize = stage.phone_frame.image_size_px;
    }
    if (Array.isArray(stage.phone_frame.screen_hole_px) && stage.phone_frame.screen_hole_px.length === 4) {
      godotStage.bezelHoleRect = stage.phone_frame.screen_hole_px;
    }
  }
}

function getSelectedDeviceProfile() {
  const list = godotStage.deviceProfiles || [];
  return list.find(p => p.id === godotStage.selectedProfileId) || null;
}

function computeDeviceLayoutMetrics(prof, pixelPerfectReq) {
  const w = Number(prof?.width_px) || 1920;
  const h = Number(prof?.height_px) || 1080;
  const dpr = Number(prof?.dpr) || 1.0;
  const below1080p = h < 1080;
  const integerApplied = Boolean(pixelPerfectReq) && !below1080p;
  let scaleF = h / 1080;
  if ((w / h) < (1920 / 1080)) scaleF = w / 1920;
  const effScale = integerApplied ? Math.max(1, Math.floor(scaleF)) : scaleF;
  const visW = Math.max(1920, Math.round(w / Math.max(0.01, effScale)));
  const visH = Math.max(1080, Math.round(h / Math.max(0.01, effScale)));
  return { w, h, dpr, below1080p, integerApplied, effScale, visW, visH };
}

function applyAndroidApkInfo(apkInfo) {
  const available = Boolean(apkInfo && apkInfo.available);
  const url = (apkInfo && apkInfo.download_url) || '/api/download-android-debug.apk';
  const filename = (apkInfo && apkInfo.filename) || 'dr7-studio-debug.apk';
  const sizeLabel = available && apkInfo.size_mb ? `${apkInfo.size_mb} MB` : '';
  const shaShort = available && apkInfo.sha256 ? String(apkInfo.sha256).slice(0, 12) : '';
  const builtAt = available && apkInfo.built_at_utc ? ` | Build: ${apkInfo.built_at_utc}` : '';
  const targets = [
    { id: 'btnDownloadAndroidApkHeader', readyText: `📱 Tải APK Android (${sizeLabel || '.apk'})`, missingText: '📱 Chưa có APK' },
    { id: 'btnDownloadAndroidApkArena', readyText: `📱 Tải APK K70E (${sizeLabel || '.apk'})`, missingText: '📱 Chưa có APK' },
  ];
  for (const spec of targets) {
    const el = document.getElementById(spec.id);
    if (!el) continue;
    el.href = url;
    el.download = filename;
    el.textContent = available ? spec.readyText : spec.missingText;
    el.title = available
      ? `Tải ${filename} (${sizeLabel}, SHA ${shaShort}${builtAt}) để cài trên Redmi K70E`
      : 'Chưa build APK — chạy ./loop.sh apk-debug';
    el.style.opacity = available ? '' : '0.55';
    el.style.pointerEvents = available ? '' : 'none';
    el.setAttribute('aria-disabled', available ? 'false' : 'true');
  }
}

function applyIosIpaInfo(ipaInfo) {
  const available = Boolean(ipaInfo && ipaInfo.available);
  const url = (ipaInfo && ipaInfo.download_url) || '/api/download-ios-unsigned.ipa';
  const filename = (ipaInfo && ipaInfo.filename) || 'dr7-studio-unsigned.ipa';
  const sizeLabel = available && ipaInfo.size_mb ? `${ipaInfo.size_mb} MB` : '';
  const shaShort = available && ipaInfo.sha256 ? String(ipaInfo.sha256).slice(0, 12) : '';
  const builtAt = available && ipaInfo.built_at_utc ? ` | Build: ${ipaInfo.built_at_utc}` : '';
  const targets = [
    { id: 'btnDownloadIosIpaHeader', readyText: `🍎 Tải IPA iOS (${sizeLabel || '.ipa'})`, missingText: '🍎 Chưa có IPA' },
    { id: 'btnDownloadIosIpaArena', readyText: `🍎 Tải IPA iOS (${sizeLabel || '.ipa'})`, missingText: '🍎 Chưa có IPA' },
  ];
  for (const spec of targets) {
    const el = document.getElementById(spec.id);
    if (!el) continue;
    el.href = url;
    el.download = filename;
    el.textContent = available ? spec.readyText : spec.missingText;
    el.title = available
      ? `Tải ${filename} (${sizeLabel}, SHA ${shaShort}${builtAt}) cài lên iPhone bằng Sideloadly / AltStore / SideStore`
      : 'Chưa có iOS IPA local — chạy workflow Build iOS IPA hoặc ./loop.sh build-all';
    el.style.opacity = available ? '' : '0.55';
    el.style.pointerEvents = available ? '' : 'none';
    el.setAttribute('aria-disabled', available ? 'false' : 'true');
  }
}

function updateGodotBootstrapHint(bootstrapStatus) {
  const controlHint = document.getElementById('arenaControlHint');
  const missingMsg = document.getElementById('godotMissingMessage');
  if (!bootstrapStatus) return;
  if (bootstrapStatus.state === 'bootstrapping') {
    const stepMsg = bootstrapStatus.step === 'installing_godot_and_templates'
      ? 'tải Godot 4.7.2 & Export Templates'
      : (bootstrapStatus.step === 'exporting_godot_web' ? 'xuất bản Godot Web thật' : 'khởi tạo Godot Web thật');
    const txt = `⏳ Server đang tự động ${stepMsg}... Khung Godot Web thật sẽ tự mở ngay khi hoàn tất.`;
    if (controlHint) controlHint.textContent = txt;
    if (missingMsg) missingMsg.textContent = txt;
  } else if (bootstrapStatus.state === 'error' && bootstrapStatus.error) {
    const txt = `⚠️ Tự động build Godot Web gặp lỗi: ${bootstrapStatus.error}`;
    if (controlHint) controlHint.textContent = txt;
    if (missingMsg) missingMsg.textContent = txt;
  }
}

function scheduleGodotBootstrapPoll() {
  if (_godotBootstrapPollTimer || typeof fetch !== 'function' || typeof setInterval !== 'function') return;
  _godotBootstrapPollTimer = setInterval(async () => {
    try {
      const st = await fetch('/api/godot-web-status').then(r => r.ok ? r.json() : null);
      if (!st) return;
      updateGodotBootstrapHint(st);
      if (st.godot_web_ready) {
        clearInterval(_godotBootstrapPollTimer);
        _godotBootstrapPollTimer = null;
        godotStage.godotWebReady = true;
        godotStage.godotWebVersion = String(st.pck_version || '');
        updateArenaFrameLayout(true);
      } else if (st.state === 'error') {
        clearInterval(_godotBootstrapPollTimer);
        _godotBootstrapPollTimer = null;
      }
    } catch (_) {
      // Ignore transient poll errors while server builds Web export
    }
  }, 2000);
}

function applyDeviceProfilesConfig(profilesDoc, godotWebReady = false, bootstrapStatus = null) {
  godotStage.godotWebReady = Boolean(godotWebReady);
  godotStage.godotWebVersion = String(bootstrapStatus?.pck_version || '');
  godotStage.deviceProfiles = Array.isArray(profilesDoc?.profiles) ? profilesDoc.profiles : [];
  const sel = document.getElementById('selDeviceProfile');
  if (sel) {
    sel.innerHTML = '';
    const baseOpt = document.createElement('option');
    baseOpt.value = 'fhd_16_9';
    baseOpt.textContent = '🖥️ 1920×1080 (16:9 Chuẩn Base)';
    sel.appendChild(baseOpt);
    for (const p of godotStage.deviceProfiles) {
      if (p.id === 'fhd_16_9') continue;
      const opt = document.createElement('option');
      opt.value = p.id;
      opt.textContent = `📱 ${p.name} (${p.width_px}×${p.height_px})`;
      sel.appendChild(opt);
    }
    sel.value = godotStage.selectedProfileId || 'fhd_16_9';
  }
  if (!godotStage.godotWebReady && bootstrapStatus && bootstrapStatus.state === 'bootstrapping') {
    updateGodotBootstrapHint(bootstrapStatus);
    scheduleGodotBootstrapPoll();
  }
}

function renderArenaStageMetrics(prof, dm) {
  const badge = document.getElementById('arenaStageBadge');
  const scaleTag = dm.integerApplied ? 'Integer (Pixel Perfect)' : (dm.below1080p ? 'Fractional (<1080p guard)' : 'Fractional (Expand)');
  if (badge) {
    badge.textContent = `Godot 4 Web • ${dm.visW}×${dm.visH} (Device ${dm.w}×${dm.h}) • ${scaleTag} • PPU ${godotStage.ppu}`;
  }
  const metricsEl = document.getElementById('arenaStageMetrics');
  if (!metricsEl) return;
  const worldSpan = Math.round(godotStage.stageRightX - godotStage.stageLeftX);
  const safeStr = (prof && Array.isArray(prof.safe_area_px) && prof.safe_area_px.length === 4)
    ? `x=${prof.safe_area_px[0]}, y=${prof.safe_area_px[1]}, ${prof.safe_area_px[2]}×${prof.safe_area_px[3]}`
    : `Full ${dm.w}×${dm.h} (Không tai thỏ)`;
  const pckTag = godotStage.godotWebReady
    ? `✅ Sẵn sàng (PCK ${godotStage.godotWebVersion ? godotStage.godotWebVersion.slice(0, 10) : 'live'})`
    : '⏳ Chưa build — chạy ./loop.sh web-export';
  metricsEl.innerHTML = `
    <div class="metric-pill"><span class="k">Kích thước Viewport Logic (D1 Expand)</span><span class="v">${dm.visW} × ${dm.visH} px (scale ${dm.effScale.toFixed(3)}×)</span></div>
    <div class="metric-pill"><span class="k">Profile Thiết Bị Đang Mô Phỏng</span><span class="v">${prof ? prof.name : 'Base 16:9'} (${dm.w}×${dm.h} • DPR ${dm.dpr})</span></div>
    <div class="metric-pill"><span class="k">Chế Độ Scale &amp; Vùng An Toàn (D2/D4)</span><span class="v">${scaleTag} • ${safeStr}</span></div>
    <div class="metric-pill"><span class="k">Kích Thước Thế Giới Sân Tập Mẫu</span><span class="v">${godotStage.mapName}: [${godotStage.stageLeftX}..${godotStage.stageRightX}] (${worldSpan}px) • Sàn Y=${godotStage.groundY}</span></div>
    <div class="metric-pill"><span class="k">Trạng Thái Godot 4 Web Thật</span><span class="v">${pckTag}</span></div>
  `;
}

function releaseGodotFrameWebGL(godotFrame) {
  if (!godotFrame) return;
  try {
    const cw = godotFrame.contentWindow;
    if (cw && typeof cw.__dr7ReleaseWebGL === 'function') {
      cw.__dr7ReleaseWebGL();
    }
  } catch (_) {
    // Ignore cross-origin or unloaded iframe errors
  }
}

function updateArenaFrameLayout(forceLoadGodotFrame = false) {
  const frame = document.getElementById('arenaPhoneFrame');
  const slot = document.getElementById('arenaScreenSlot');
  const bezelImg = document.getElementById('arenaPhoneBezelImg');
  const safeOverlay = document.getElementById('safeAreaOverlay');
  const godotFrame = document.getElementById('godotWebFrame');
  const missingBox = document.getElementById('godotMissingBox');
  const chkBezel = document.getElementById('chkPhoneBezel');
  const chkNative = document.getElementById('chkNative1to1');
  const chkPx = document.getElementById('chkPixelPerfect');
  const chkPin = document.getElementById('chkPinArenaStage');
  const pinnedBox = document.getElementById('arenaPinnedStage');

  if (chkBezel) chkBezel.checked = godotStage.showPhoneBezel;
  if (chkNative) chkNative.checked = godotStage.native1to1;
  if (chkPx) chkPx.checked = godotStage.pixelPerfect;
  if (chkPin) chkPin.checked = godotStage.pinArenaStage;
  if (pinnedBox && pinnedBox.classList) pinnedBox.classList.toggle('unpinned', !godotStage.pinArenaStage);

  const prof = getSelectedDeviceProfile();
  const dm = computeDeviceLayoutMetrics(prof, godotStage.pixelPerfect);
  godotStage.viewportWidth = dm.visW;
  godotStage.viewportHeight = dm.visH;

  const verQ = godotStage.godotWebVersion ? '&v=' + encodeURIComponent(godotStage.godotWebVersion) : '';
  const targetGodotSrc = `/godot-web/index.html?dev_sandbox=1${verQ}`;
  const directLink = document.getElementById('btnOpenGodotDirect');
  if (directLink) directLink.href = targetGodotSrc;

  const controlHint = document.getElementById('arenaControlHint');
  if (godotStage.godotWebReady) {
    if (controlHint) {
      controlHint.textContent = '🎮 Đang chạy Godot 4.7 Web thật (GDScript + GL Compatibility). Điều khiển tướng, skill, đổi map và test thực chiến trực tiếp trong khung trên.';
    }
    if (missingBox) missingBox.style.display = 'none';
    if (godotFrame) {
      godotFrame.style.display = 'block';
      const shouldLoadFrame = forceLoadGodotFrame || state.activeTab === 'tab-arena';
      if (shouldLoadFrame && (!godotFrame.src || !godotFrame.src.includes('/godot-web/index.html') || godotFrame._loadedPckVersion !== String(godotStage.godotWebVersion || ''))) {
        if (godotFrame.src) releaseGodotFrameWebGL(godotFrame);
        godotFrame._loadedPckVersion = String(godotStage.godotWebVersion || '');
        godotFrame.src = targetGodotSrc;
      }
    }
  } else {
    if (godotFrame) godotFrame.style.display = 'none';
    if (missingBox) missingBox.style.display = 'flex';
  }

  if (frame && slot) {
    const [bw, bh] = godotStage.bezelImageSize;
    const [hx, hy, hw, hh] = godotStage.bezelHoleRect;
    const isBase16by9 = !prof || (dm.w === 1920 && dm.h === 1080);
    if (godotStage.showPhoneBezel && isBase16by9) {
      if (bezelImg) bezelImg.style.display = 'block';
      frame.style.aspectRatio = `${bw} / ${bh}`;
      frame.style.border = '';
      frame.style.padding = '';
      frame.style.background = '';
      if (godotStage.native1to1) {
        frame.style.width = `${bw}px`;
        frame.style.minWidth = `${bw}px`;
        frame.style.maxWidth = 'none';
      } else {
        frame.style.width = '100%';
        frame.style.minWidth = '';
        frame.style.maxWidth = godotStage.pinArenaStage ? `min(1080px, calc(60vh * ${(bw / bh).toFixed(4)}))` : '1220px';
      }
      slot.style.left = `${(hx / bw * 100).toFixed(6)}%`;
      slot.style.top = `${(hy / bh * 100).toFixed(6)}%`;
      slot.style.width = `${(hw / bw * 100).toFixed(6)}%`;
      slot.style.height = `${(hh / bh * 100).toFixed(6)}%`;
      slot.style.borderRadius = '2.2%';
    } else {
      if (bezelImg) bezelImg.style.display = 'none';
      frame.style.aspectRatio = `${dm.w} / ${dm.h}`;
      frame.style.border = godotStage.showPhoneBezel ? '10px solid #1e293b' : '';
      frame.style.borderRadius = godotStage.showPhoneBezel ? '22px' : '8px';
      frame.style.background = '#05080f';
      if (godotStage.native1to1) {
        const targetW = isBase16by9 ? 1920 : dm.w;
        frame.style.width = `${targetW}px`;
        frame.style.minWidth = `${targetW}px`;
        frame.style.maxWidth = 'none';
      } else {
        frame.style.width = '100%';
        frame.style.minWidth = '';
        frame.style.maxWidth = godotStage.pinArenaStage ? `min(1080px, calc(60vh * ${(dm.w / dm.h).toFixed(4)}))` : '1200px';
      }
      slot.style.left = '0%';
      slot.style.top = '0%';
      slot.style.width = '100%';
      slot.style.height = '100%';
      slot.style.borderRadius = godotStage.showPhoneBezel ? '12px' : '8px';
    }
  }

  if (safeOverlay) {
    if (godotStage.showGridOverlay && prof && Array.isArray(prof.safe_area_px) && prof.safe_area_px.length === 4) {
      const [sx, sy, sw, sh] = prof.safe_area_px;
      safeOverlay.style.display = 'block';
      safeOverlay.style.left = `${(sx / dm.w * 100).toFixed(3)}%`;
      safeOverlay.style.top = `${(sy / dm.h * 100).toFixed(3)}%`;
      safeOverlay.style.right = `${((dm.w - (sx + sw)) / dm.w * 100).toFixed(3)}%`;
      safeOverlay.style.bottom = `${((dm.h - (sy + sh)) / dm.h * 100).toFixed(3)}%`;
    } else {
      safeOverlay.style.display = 'none';
    }
  }

  renderArenaStageMetrics(prof, dm);
}

function reloadGodotWebFrame() {
  const godotFrame = document.getElementById('godotWebFrame');
  if (!godotFrame || !godotStage.godotWebReady) return;
  releaseGodotFrameWebGL(godotFrame);
  const verQ = godotStage.godotWebVersion ? '&v=' + encodeURIComponent(godotStage.godotWebVersion) : '';
  const ts = Date.now();
  godotFrame.src = `/godot-web/index.html?dev_sandbox=1${verQ}&reload=${ts}`;
}
