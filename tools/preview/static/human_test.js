// =========================================================================
// TAB 1: HUMAN TEST, MULTI-CHARACTER ROSTER, 60HZ RUST WASM STEPPER,
// PIXEL-PERFECT COMPOSITE INSPECTOR, [DR7-EDIT-SPEC] & ITEM INSPECTOR
// =========================================================================

function getBodyDims(ch = state.activeChar) {
  const b = ch && ch.map_sync_metrics && ch.map_sync_metrics.body_only_bbox_px;
  if (b && Number(b.w) > 0 && Number(b.h) > 0) return [Number(b.w), Number(b.h)];
  const h = Number(ch?.map_sync_metrics?.visible_height_px) || 120;
  return [Math.round(h * 0.8), h];
}

function isStationaryBundle(b = getCharBundle()) {
  return b?.render_contract?.locomotion?.kind === 'stationary';
}

function getCharacterCombatRole(ch) {
  if (!ch) return 'monster';
  if (ch.role) return String(ch.role);
  const b = getCharBundle(ch);
  if (b?.render_contract?.locomotion?.kind === 'stationary') return 'npc_summon';
  if (ch.faction === 'z_fighters' || ch.faction === 'hero') return 'hero';
  return 'monster';
}

function isNpcRole(ch) {
  const role = getCharacterCombatRole(ch);
  return role === 'npc' || role === 'npc_summon' || role === 'summon';
}

function renderEmptyStateUI() {
  state.activeChar = null;
  state.stepIdx = 0;
  state.stepElapsedMs = 0;
  state.selectedRect = null;
  state.selectedPolygon = null;
  state.playing = false;

  const [cw, chPx] = getCanvasSize(null);
  ensureOffscreenSize(cw, chPx);
  const z1 = document.getElementById('optZoom1');
  const z2 = document.getElementById('optZoom2');
  const z3 = document.getElementById('optZoom3');
  if (z1) z1.textContent = `1× (${cw}×${chPx})`;
  if (z2) z2.textContent = `2× (${cw * 2}×${chPx * 2} — Khuyên dùng)`;
  if (z3) z3.textContent = `3× (${cw * 3}×${chPx * 3} — Soi chi tiết pixel)`;

  renderRosterList();
  renderCharMetricsAndWarnings();
  syncClipChoices();
  updatePlayButtonUI();
  updateAgentSpecText();
}

function selectCharacter(charId) {
  const ch = (state.api?.roster?.characters || []).find(c => c.character_id === charId);
  if (!ch) return;
  state.activeChar = ch;
  state.archMode = 'combined_1layer';
  const activeBundle = getCharBundle(ch);
  ensureBundleImagesLoaded(activeBundle);
  const independent = activeBundle?.render_contract;
  const hasAura = Boolean(independent?.aura?.loop_clip && activeBundle?.animations[independent.aura.loop_clip]);
  if (independent) {
    state.activeClipName = 'idle';
    state.auraEnabled = false;
    state.fxTicks = 0;
  }
  const chkAura = document.getElementById('chkIndependentAura');
  if (chkAura) {
    chkAura.disabled = !hasAura;
    chkAura.checked = Boolean(hasAura && state.auraEnabled);
  }
  const attNote = document.getElementById('attachmentRuntimeNote');
  if (attNote) {
    attNote.textContent = isStationaryBundle(activeBundle)
      ? 'Đứng yên • hoạt ảnh idle'
      : (independent ? 'Thân và FX độc lập • chung một atlas • có thêm quad khi bật FX.' : '');
  }

  const [cw, chPx] = getCanvasSize(ch);
  ensureOffscreenSize(cw, chPx);
  const z1 = document.getElementById('optZoom1');
  const z2 = document.getElementById('optZoom2');
  const z3 = document.getElementById('optZoom3');
  if (z1) z1.textContent = `1× (${cw}×${chPx})`;
  if (z2) z2.textContent = `2× (${cw * 2}×${chPx * 2} — Khuyên dùng)`;
  if (z3) z3.textContent = `3× (${cw * 3}×${chPx * 3} — Soi chi tiết pixel)`;

  state.stepIdx = 0;
  state.stepElapsedMs = 0;
  state.selectedRect = null;
  state.selectedPolygon = null;
  state.playing = true;

  renderRosterList();
  renderCharMetricsAndWarnings();
  syncClipChoices();
  updatePlayButtonUI();
  updateAgentSpecText();
}

function renderRosterList() {
  const allChars = state.api.roster.characters || [];
  const reviewCount = Math.max(0, allChars.length - (state.releaseRosterCount ?? allChars.length));
  document.getElementById('rosterCountBadge').textContent = `${state.releaseRosterCount ?? allChars.length} Hoàn thiện${reviewCount ? ` · ${reviewCount} Quái test` : ''}`;

  const listEl = document.getElementById('rosterList');
  listEl.innerHTML = '';
  if (allChars.length === 0) {
    listEl.innerHTML = `<div style="padding:10px; color:var(--muted); font-size:11.5px; text-align:center;">Roster hiện đang trống (0 nhân vật).<br/>Gửi sheet/Atlas cho Agent để thiết lập nhân vật mới.</div>`;
    return;
  }

  const q = state.rosterSearch.trim().toLowerCase();
  const filtered = allChars.filter(ch => {
    if (state.rosterFilter === 'z_fighters' && ch.faction !== 'z_fighters') return false;
    if (state.rosterFilter === 'boss_mob' && ch.faction === 'z_fighters') return false;
    if (!q) return true;
    const hay = `${ch.character_id} ${ch.display_name} ${ch.role_label || ''} ${(ch.tags || []).join(' ')}`.toLowerCase();
    return hay.includes(q);
  });

  if (filtered.length === 0) {
    listEl.innerHTML = `<div style="padding:10px; color:var(--muted); font-size:11.5px; text-align:center;">Không có nhân vật nào khớp bộ lọc.</div>`;
    return;
  }

  filtered.forEach(ch => {
    const isAct = state.activeChar && state.activeChar.character_id === ch.character_id;
    const card = document.createElement('div');
    card.className = 'roster-card' + (isAct ? ' active' : '');

    const av = document.createElement('canvas');
    av.width = 48; av.height = 48;
    av.className = 'roster-avatar';
    drawCharacterAvatar(av, ch);

    const clipBadge = `${(ch.present_clips || []).length} clips`;
    const [cw, chPx] = getCanvasSize(ch);
    const cRole = getCharacterCombatRole(ch);
    const rolePill = cRole === 'monster'
      ? `<span class="mini-pill" style="background:rgba(239,68,68,.2);color:#fca5a5;">Quái • AI</span>`
      : (cRole === 'boss'
        ? `<span class="mini-pill" style="background:rgba(245,158,11,.22);color:#fcd34d;">Boss • AI</span>`
        : (cRole === 'hero'
          ? `<span class="mini-pill" style="background:rgba(34,197,94,.2);color:#86efac;">Tướng chính</span>`
          : `<span class="mini-pill">1-Lớp Chuẩn</span>`));

    const info = document.createElement('div');
    info.className = 'roster-info';
    info.innerHTML = `
      <div class="roster-title">${ch.display_name}</div>
      <div class="roster-sub"><code>${ch.character_id}</code> • ${ch.role_label || 'Fighter'}</div>
      <div class="roster-pills">
        ${rolePill}
        <span class="mini-pill">${cw}×${chPx}</span>
        <span class="mini-pill">${clipBadge}</span>
        ${ch.status === 'human_test_pending' ? '<span class="mini-pill">Human Test</span>' : ''}
      </div>
    `;
    card.appendChild(av);
    card.appendChild(info);
    card.onclick = () => selectCharacter(ch.character_id);
    listEl.appendChild(card);
  });
}

function drawCharacterAvatar(canvas, ch) {
  const ctx = canvas.getContext('2d');
  ctx.imageSmoothingEnabled = false;
  ctx.fillStyle = '#101626';
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  const b = getCharBundle(ch);
  if (!b) return;
  const idleAnim = b.animations['idle'] || Object.values(b.animations)[0];
  const f = idleAnim && idleAnim.frames[0];
  if (!f) return;
  const img = state.images[f.atlas_url];
  if (!img) return;
  const bb = (ch.map_sync_metrics && ch.map_sync_metrics.body_only_bbox_px) || { x: 80, y: 150, w: 48, h: 64 };
  const boxSide = Math.max(bb.w, Math.min(bb.h, 54)) + 8;
  const cx = bb.x + bb.w * 0.5;
  const sx = f.x + Math.max(0, Math.round(cx - boxSide * 0.5));
  const sy = f.y + Math.max(0, bb.y - 4);
  const sw = Math.min(f.w, boxSide);
  const sh = Math.min(f.h, boxSide);
  ctx.drawImage(img, sx, sy, sw, sh, 2, 2, 44, 44);
}

function renderParityHeader() {
  const p = state.api.parity;
  const badge = document.getElementById('parityBadge');
  if (p && p.ok) {
    badge.className = 'badge badge-ok';
    badge.textContent = p.checked_bundles === 0
      ? '✅ ĐỒNG BỘ 1:1 ENGINE ⇄ LOCALHOST (0 gói — Roster trống, sẵn sàng nhận Atlas mới)'
      : `✅ ĐỒNG BỘ 1:1 ENGINE ⇄ LOCALHOST (${p.checked_bundles} gói SHA-256 khớp tuyệt đối)`;
  } else {
    badge.className = 'badge badge-warn';
    badge.textContent = `⚠️ Cảnh báo đồng bộ: ${(p && p.errors.join('; ')) || 'Lỗi'}`;
  }

  const tbl = document.getElementById('parityTable');
  if (!state.api.bundles || state.api.bundles.length === 0) {
    tbl.innerHTML = '<tr><td><code>Roster rỗng (0 gói)</code></td><td>Đang chờ Atlas mới</td></tr>';
    return;
  }
  tbl.innerHTML = state.api.bundles.map(b => {
    const atlasHash = Object.values(b.sha256_atlases || {})[0] || '—';
    return `<tr><td><code>${b.id}</code> (1-Layer Atlas)</td><td>SHA:${atlasHash.slice(0, 12)}…</td></tr>`;
  }).join('');
}

function renderCharMetricsAndWarnings() {
  const ch = state.activeChar;
  const warnEl = document.getElementById('completenessWarning');
  const motionEl = document.getElementById('motionQualityBox');
  const mq = state.api.motion_quality?.characters?.[ch?.character_id];
  motionEl.style.display = mq ? 'block' : 'none';
  if (mq) motionEl.textContent = mq.release_approved ? 'Hoạt ảnh đã được Owner nghiệm thu.' :
    (mq.ok_for_human_test ? 'Bộ keyframe đã tự rà soát; đang chờ Owner Human Test. Kiểm tra kỹ thuật không thay thế nghiệm thu chuyển động.' : 'Motion FAIL / chưa đủ review: '+mq.errors.join(' • '));
  const okEl = document.getElementById('completenessOkBox');
  if (!ch) {
    warnEl.style.display = 'none';
    if (okEl) {
      okEl.style.display = 'block';
      okEl.innerHTML = `ℹ️ <b>Roster đang trống (0 nhân vật)</b>: Chờ Owner gửi file Atlas gốc để bóc tách 1 lớp chuẩn Hiến pháp.`;
    }
    document.getElementById('metricsTable').innerHTML = `
      <tr><td>Trạng thái Roster</td><td>0 nhân vật (Đang chờ Atlas)</td></tr>
      <tr><td>Khung Canvas chuẩn mẫu</td><td>Bội số 16 (VD: 256×256, 320×256)</td></tr>
      <tr><td>Kiến trúc bắt buộc</td><td>Combined 1-Layer (Nearest 1:1)</td></tr>
    `;
    return;
  }
  if (ch.missing_provisional_clips && ch.missing_provisional_clips.length > 0) {
    warnEl.style.display = 'block';
    if (okEl) okEl.style.display = 'none';
    warnEl.innerHTML = `
      <b>⚠️ Cảnh báo bộ hoạt ảnh chưa đầy đủ (Điều 7 AGENTS.md):</b><br/>
      • Đã có (<b>${ch.present_clips.length}</b>): <code>${ch.present_clips.join(', ')}</code><br/>
      • Chưa có (<b>${ch.missing_provisional_clips.length}</b>): <code>${ch.missing_provisional_clips.join(', ')}</code>
      ${ch.not_applicable_clips ? '<br/>• Owner đã loại khỏi bộ nhân vật này: <code>' + ch.missing_provisional_clips.filter(k => k in ch.not_applicable_clips).join(', ') + '</code>' : ''}
    `;
  } else {
    warnEl.style.display = 'none';
    if (okEl) {
      okEl.style.display = 'block';
      okEl.innerHTML = `✅ <b>Đủ 100% bộ hoạt ảnh chiến đấu cốt lõi (${ch.present_clips.length} clips)</b>: Sẵn sàng điều khiển thực chiến trên cả Godot 4 &amp; Rust Core.`;
    }
  }

  const m = ch.map_sync_metrics;
  const s = ch.pixel_sharpness_metrics;
  const fxBox = m.full_fx_bbox_px || m.full_aura_shock_bbox_px || m.body_only_bbox_px;
  const world = m.world_size_at_64ppu_m;
  const tiles = m.tile_32px_span;
  document.getElementById('metricsTable').innerHTML = `
    <tr><td>Khung Canvas nhân vật</td><td>${m.canvas_size_px[0]} × ${m.canvas_size_px[1]} px</td></tr>
    <tr><td>Tâm chân mặt đất (<code>anchor_px</code>)</td><td>(${m.foot_anchor_px[0]}, ${m.foot_anchor_px[1]}) px</td></tr>
    <tr><td>Kích thước Thân thuần (<code>Body BBox</code>)</td><td>${m.body_only_bbox_px.w} × ${m.body_only_bbox_px.h} px</td></tr>
    <tr><td>Kích thước Toàn thân / Vũ khí / FX</td><td>${fxBox.w} × ${fxBox.h} px</td></tr>
    ${world ? `
    <tr><td>Quy đổi Map @ <code>64 PPU</code> (Thân)</td><td>${world.body_w_m}m × ${world.body_h_m}m</td></tr>
    <tr><td>Quy đổi Map @ <code>64 PPU</code> (Full FX)</td><td>${world.aura_w_m}m × ${world.aura_h_m}m</td></tr>` : ''}
    ${tiles ? `<tr><td>Số ô Tile Map <code>32×32 px</code> (Thân)</td><td>${tiles.body_tiles_w} × ${tiles.body_tiles_h} ô</td></tr>` : ''}
    ${s ? `
    <tr><td>Tỷ lệ Texel &amp; Lọc mẫu</td><td>${s.texel_scale_ratio}</td></tr>
    <tr><td>Độ sắc nét biên (<code>Sobel Acutance</code>)</td><td>${s.edge_acutance_sobel}</td></tr>
    <tr><td>Độ cứng biên Pixel (<code>Alpha &ge; 245</code>)</td><td>${s.alpha_hardness_pct}%</td></tr>
    <tr><td>Hốc màu nền kẹt (<code>enclosed_pockets</code>)</td><td>${s.enclosed_key_pockets} px (Sạch 100%)</td></tr>
    <tr><td>Nhiễu nền đặc / viền ngoài</td><td>${s.opaque_key_px} px / ${s.outer_ring_spill_fraction ?? 'chưa đo'}</td></tr>` : ''}
  `;
}

// =========================================================================
// TAB 1: 1-LAYER COMBINED CLIP SYNC, WASM / GODOT STEPPER & INSPECTOR
// =========================================================================
function getActiveTimelineFrames() {
  const b = getCharBundle();
  if (!b) return { animName: 'idle', loop: true, speed_hz: 60.0, frames: [] };
  const anim = b.animations[state.activeClipName] || Object.values(b.animations)[0];
  return {
    animName: anim.name,
    loop: anim.loop,
    speed_hz: anim.speed_hz,
    frames: anim.frames,
    events_ms: anim.events_ms || [],
  };
}

function syncWasmTimelineDurations(frames) {
  if (!state.wasmExports || !state.wasmExports.wasm_clip_set_len) return;
  state.wasmExports.wasm_clip_set_len(frames.length);
  frames.forEach((f, idx) => {
    state.wasmExports.wasm_clip_set_dur(idx, f.duration_ms || 83.33);
  });
}

function updatePlayButtonUI() {
  const btn = document.getElementById('btnPlayPause');
  if (!btn) return;
  if (state.playing) {
    btn.textContent = '⏸ Tạm dừng';
  } else {
    const tl = getActiveTimelineFrames();
    const atEnd = !tl.loop && state.stepIdx >= tl.frames.length - 1 && tl.frames.length > 1;
    btn.textContent = atEnd ? '▶ Phát lại từ đầu' : '▶ Phát tiếp';
  }
}

function syncClipChoices() {
  const b = getCharBundle();
  const cntBadge = document.getElementById('clipCountBadge');
  const listEl = document.getElementById('clipList');
  const slider = document.getElementById('frameSlider');
  if (!b || !state.activeChar) {
    if (cntBadge) cntBadge.textContent = '0 clips';
    listEl.innerHTML = '<span style="color:var(--muted); font-size:11.5px;">Chưa có clip hoạt ảnh nào.</span>';
    document.getElementById('clipMetaInfo').textContent = 'Chưa có nhân vật đang chọn.';
    slider.max = 0;
    slider.value = 0;
    document.getElementById('filmstrip').innerHTML = '';
    return;
  }
  const clipChoices = b.render_contract
    ? [...b.render_contract.body_clips, ...(b.render_contract.effect_clips || []).filter(c => !b.render_contract.body_clips.includes(c))]
    : Object.keys(b.animations);
  const priority = [
    'power_up', 'aura_loop', 'idle', 'walk', 'run', 'jump', 'guard',
    'attack_light', 'attack_heavy', 'spin_kick', 'sword_combo', 'burning_sword',
    'ki_blast', 'galick_gun', 'final_flash', 'vanish_blitz', 'ultimate_spirit_sword',
    'hit', 'ko', 'win',
  ];
  clipChoices.sort((x, y) => {
    const ix = priority.indexOf(x), iy = priority.indexOf(y);
    return (ix === -1 ? 99 : ix) - (iy === -1 ? 99 : iy);
  });

  if (!clipChoices.includes(state.activeClipName)) {
    state.activeClipName = clipChoices[0] || 'idle';
  }

  if (cntBadge) cntBadge.textContent = b.render_contract ? `${b.render_contract.body_clips.length} thân · ${b.render_contract.effect_clips.length} FX` : `${clipChoices.length} clips`;

  listEl.innerHTML = clipChoices.map(cname => `
    <button class="clip-chip ${cname === state.activeClipName ? 'active' : ''}" data-clip="${cname}">${cname}</button>
  `).join('');
  listEl.querySelectorAll('.clip-chip').forEach(btn => {
    btn.onclick = () => {
      state.activeClipName = btn.dataset.clip;
      const clipAuraMap = b.render_contract?.aura?.clip_auras || {};
      const hasAura = Boolean((b.render_contract?.aura?.loop_clip && b.animations[b.render_contract.aura.loop_clip]) || (clipAuraMap[state.activeClipName] && b.animations[clipAuraMap[state.activeClipName]]));
      if(hasAura && ['power_up','aura_loop','fly_aura','ko'].includes(state.activeClipName)) {state.auraEnabled=state.activeClipName!=='ko';document.getElementById('chkIndependentAura').checked=state.auraEnabled;}
      state.stepIdx = 0;
      state.stepElapsedMs = 0;
      state.playing = true;
      syncClipChoices();
      updatePlayButtonUI();
      updateAgentSpecText();
    };
  });

  const tl = getActiveTimelineFrames();
  syncWasmTimelineDurations(tl.frames);

  slider.max = Math.max(0, tl.frames.length - 1);
  if (state.stepIdx >= tl.frames.length) state.stepIdx = 0;
  slider.value = state.stepIdx;

  const prefab = state.activeChar.modes.combined_1layer && state.activeChar.modes.combined_1layer.godot_prefab;
  const staticHint = tl.frames.length === 1 ? ' • <span style="color:var(--gold);">(Tư thế tĩnh 1 frame)</span>' : '';
  document.getElementById('clipMetaInfo').innerHTML =
    `Prefab: <code>${prefab || '—'}</code> • Speed: <code>${tl.speed_hz} Hz</code> • Loop gốc: <code>${tl.loop}</code> (${tl.frames.length} frame)${staticHint}`;

  buildFilmstrip(tl);
}

function buildFilmstrip(tl) {
  const strip = document.getElementById('filmstrip');
  strip.innerHTML = '';
  const [cw, ch] = getCanvasSize();
  const thumbW = 60;
  const thumbH = Math.max(36, Math.round(thumbW * (ch / cw)));
  tl.frames.forEach((f, idx) => {
    const div = document.createElement('div');
    div.className = 'thumb' + (idx === state.stepIdx ? ' active' : '');
    const c = document.createElement('canvas');
    c.width = thumbW;
    c.height = thumbH;
    const cx = c.getContext('2d');
    cx.imageSmoothingEnabled = false;
    drawCompositeStep(cx, state.activeClipName, idx, thumbW / cw, thumbH / ch);
    const lbl = document.createElement('div');
    lbl.textContent = `#${idx} (${Math.round(f.duration_ms)}ms)`;
    div.appendChild(c);
    div.appendChild(lbl);
    div.onclick = () => {
      state.playing = false;
      state.stepIdx = idx;
      state.stepElapsedMs = 0;
      document.getElementById('frameSlider').value = idx;
      updatePlayButtonUI();
      highlightFilmstrip();
      updateAgentSpecText();
    };
    strip.appendChild(div);
  });
}

function highlightFilmstrip() {
  document.querySelectorAll('#filmstrip .thumb').forEach((el, i) => {
    el.classList.toggle('active', i === state.stepIdx);
  });
}

function animationTickLength(anim) {
  return anim.frames.reduce((s, f) => s + f.duration_ticks * 60 / anim.speed_hz, 0);
}
function animationFrameTick(anim, index) {
  return anim.frames.slice(0,index).reduce((s,f)=>s+f.duration_ticks*60/anim.speed_hz,0);
}
function sampleFxFrame(anim, tick) {
  const total=animationTickLength(anim);
  let t=anim.loop ? ((tick%total)+total)%total : Math.min(tick,total-0.000001);
  for(let i=0;i<anim.frames.length;i++) {
    const d=anim.frames[i].duration_ticks*60/anim.speed_hz;
    if(t<d) return anim.frames[i];
    t-=d;
  }
  return anim.frames[anim.frames.length-1];
}
function fireballFlightTiming(c, target) {
  const f = c.fireball;
  const origin = f.mouth_anchors_by_frame[f.release_frame];
  const targetHit = [target[0], target[1] - c.target_hit_height_px];
  const dx = targetHit[0] - origin[0], dy = targetHit[1] - origin[1];
  const dist = Math.hypot(dx, dy);
  const rawTicks = Math.max(0, (dist - f.target_radius_px) / f.speed_px_per_tick);
  const minTicks = Number(f.min_flight_ticks ?? 14);
  const maxTicks = Number(f.max_flight_ticks ?? 25.5);
  const flightTicks = Math.max(minTicks, Math.min(maxTicks, Math.max(minTicks, rawTicks)));
  return { origin, targetHit, dx, dy, dist, flightTicks, hitTick: f.release_tick + flightTicks };
}
function chilopodaActionState(contract, clip, tick, targetGround) {
  const c=contract.chilopoda,a=c.anchor_px,target=targetGround||c.target_ground_canvas_px;
  const result={bodyVisible:true,bodyDx:0,bodyDy:0,groundY:c.ground_y,dust:[],fireball:null};
  const q=c.burrow_turn&&clip===c.burrow_turn.body_clip?c.burrow_turn:c.burrow;
  if(clip===q.body_clip) {
    let pose=0,left=tick;while(pose<q.frame_ticks.length-1&&left>=q.frame_ticks[pose])left-=q.frame_ticks[pose++];
    const visibleDepth=Math.max(0,c.ground_y-q.top_y_by_frame[pose]-1);
    const smooth=v=>{const t=Math.max(0,Math.min(1,v));return t*t*(3-2*t)};
    if(tick>=q.dive_start_tick&&tick<q.hidden_start_tick)result.bodyDy=visibleDepth*smooth((tick-q.dive_start_tick)/(q.hidden_start_tick-q.dive_start_tick));
    result.bodyVisible=!(tick>=q.hidden_start_tick&&tick<q.emerge_start_tick);
    if(tick>=q.emerge_start_tick){result.bodyDx=q.relocate===false?0:target[0]-q.bite_offset_x_px-a[0];result.bodyDy=visibleDepth*(1-smooth((tick-q.emerge_start_tick)/(q.emerge_end_tick-q.emerge_start_tick)))}
    const entryPoint=q.relocate===false?[a[0],c.ground_y]:[a[0]+q.bite_offset_x_px,c.ground_y],exitPoint=q.relocate===false?entryPoint:target;
    for(const [start,point]of [[q.entry_fx_start_tick,entryPoint],[q.exit_fx_start_tick,exitPoint]])if(tick>=start&&tick<start+q.dust_lifetime_ticks)result.dust.push({tick:tick-start,point});
  }
  const f=c.fireball;
  if(f&&clip===f.body_clip&&tick>=f.release_tick) {
    const ft=fireballFlightTiming(c,target),elapsed=tick-f.release_tick;
    if(elapsed<ft.flightTicks) {
      const t=Math.max(0,Math.min(1,elapsed/Math.max(1,ft.flightTicks)));
      const flightFrames=f.flight_frames||[3,4,5,6,7,8,9];
      const frameIdx=flightFrames[Math.min(flightFrames.length-1,Math.floor(t*flightFrames.length))];
      result.fireball={point:[ft.origin[0]+ft.dx*t,ft.origin[1]+ft.dy*t],angle:Math.atan2(ft.dy,ft.dx),frameIdx,hitTick:ft.hitTick};
    }
  }
  return result;
}
function chilopodaLayers(b,clipName,index,tick,options={}) {
  const contract=b.render_contract,c=contract.chilopoda,a=c.anchor_px,fxPivot=contract.fx_pivot_px;
  const target=options.targetGroundCanvasPx||c.target_ground_canvas_px;
  const q=chilopodaActionState(contract,clipName,tick,target),shift=options.sceneOriginShift||[0,0],layers=[];
  const point=p=>[p[0]-shift[0],p[1]-shift[1]];
  const body=b.animations[clipName];
  const burrowed=[c.burrow.body_clip,c.burrow_turn?.body_clip].includes(clipName);
  const turnMirror=c.burrow_turn&&clipName===c.burrow_turn.body_clip&&!options.turnFacingHandled?Boolean(options.initialFacingLeft)!==(tick>=c.burrow_turn.hidden_start_tick):false;
  if(q.bodyVisible)layers.push({layer:'Body',bundle:b.id,frame:body.frames[index],point:point([a[0]+q.bodyDx,a[1]+q.bodyDy]),pivot:a,angle:0,mirror:turnMirror,clipBelowY:burrowed?c.ground_y:null});
  for(const dust of q.dust)layers.push({layer:'BurrowDust',bundle:b.id,frame:sampleFxFrame(b.animations[c.burrow.dust_clip],dust.tick),point:point(dust.point),pivot:fxPivot,angle:0,layerScale:options.dustScale||1});
  const f=c.fireball,fbFrames=f?b.animations[f.projectile_clip]?.frames:null;
  if(f&&fbFrames&&clipName===f.body_clip) {
    if(tick<f.release_tick) {
      const chargeFrames=f.charge_frames||[0,1,2];
      const cIdx=chargeFrames[Math.min(index,chargeFrames.length-1)];
      const mPos=f.mouth_anchors_by_frame[Math.min(index,f.mouth_anchors_by_frame.length-1)];
      layers.push({layer:'FireballFX',bundle:b.id,frame:fbFrames[cIdx],point:point(mPos),pivot:fxPivot,angle:0});
    } else if(q.fireball) {
      layers.push({layer:'FireballFX',bundle:b.id,frame:fbFrames[q.fireball.frameIdx],point:point(q.fireball.point),pivot:fxPivot,angle:q.fireball.angle});
    }
  }
  return layers;
}
function getLayerFramesForStep(clipName, stepIdx, options={}) {
  const b = options.bundle || getCharBundle();
  if(!b) return [];
  const contract=b.render_contract;
  if(!contract) {
    const anim=b.animations[clipName]||Object.values(b.animations)[0];
    if(!anim||!anim.frames.length) return [];
    return [{layer:'Combined1Layer(z=0)',bundle:b.id,frame:anim.frames[Math.min(stepIdx,anim.frames.length-1)]}];
  }
  if(contract.effect_clips?.includes(clipName)&&!contract.body_clips.includes(clipName)&&clipName!=='aura_loop') {
    const fxAnim=b.animations[clipName];
    if(!fxAnim||!fxAnim.frames.length)return [];
    return [{layer:'Projectile',bundle:b.id,frame:fxAnim.frames[Math.min(stepIdx,fxAnim.frames.length-1)]}];
  }
  const auraView=clipName==='aura_loop';
  const bodyName=contract.body_clips.includes(clipName)?clipName:'idle';
  const anim=b.animations[bodyName];
  const index=auraView?0:Math.min(stepIdx,anim.frames.length-1);
  const tick=animationFrameTick(anim,index)+(options.elapsedMs||0)*0.06;
  if(contract.chilopoda)return chilopodaLayers(b,bodyName,index,tick,options);
  const fxTick=options.fxTicks===undefined?state.fxTicks:options.fxTicks;
  const layers=[];
  const clipAuraName = contract.aura?.clip_auras?.[bodyName];
  const peaceOnlyClips = contract.aura?.peace_only_clips;
  const defaultLoopClip = (!peaceOnlyClips || peaceOnlyClips.includes(bodyName) || auraView) ? contract.aura?.loop_clip : null;
  const activeLoopClip = (clipAuraName && b.animations[clipAuraName]) ? clipAuraName : defaultLoopClip;
  const hasAuraLoop=Boolean(activeLoopClip&&b.animations[activeLoopClip]);
  const auraOn=hasAuraLoop&&(auraView||(options.auraEnabled===undefined?state.auraEnabled:options.auraEnabled));
  if(auraOn&&bodyName!=='ko') {
    const charge=b.animations[contract.aura.charge_clip];
    const effect=charge&&bodyName==='power_up'&&tick<animationTickLength(charge)?charge:b.animations[activeLoopClip];
    const frame=(auraView||Boolean(clipAuraName))?effect.frames[index%effect.frames.length]:sampleFxFrame(effect,effect===charge?tick:fxTick);
    layers.push({layer:'Aura',bundle:b.id,frame});
  }
  layers.push({layer:'Body',bundle:b.id,frame:anim.frames[index]});
  const charge=contract.charge;
  if(charge && bodyName===charge.body_clip && index<charge.release_frame) {
    const point=charge.origin_canvas_px_by_frame[index];
    layers.push({layer:'Charge',bundle:b.id,frame:sampleFxFrame(b.animations[charge.effect_clip],tick),point,pivot:contract.fx_pivot_px,angle:0});
  }
  const slashes=contract.target_slashes;
  if(slashes && bodyName===slashes.body_clip) {
    const point=options.targetCanvasPx||slashes.default_target_canvas_px;
    for(const strike of slashes.strikes) {
      const elapsed=tick-strike.at_tick;
      if(elapsed>=0 && elapsed<strike.duration_ticks) {
        layers.push({layer:'TargetSlash',bundle:b.id,frame:sampleFxFrame(b.animations[strike.clip],elapsed),point,pivot:contract.fx_pivot_px,angle:0});
      }
    }
  }
  const p=contract.projectile;
  if(!p)return layers;
  if(p.kind==='linear_energy') {
    if(bodyName===p.body_clip) {
      const baseTick=tick;
      const elapsed=baseTick-animationFrameTick(anim,p.release_frame);
      if(elapsed>=0&&elapsed<p.lifetime_ticks)layers.push({layer:'Projectile',bundle:b.id,frame:sampleFxFrame(b.animations[p.projectile_clip],elapsed),point:p.origin_canvas_px.map((v,j)=>v+elapsed*p.velocity_px_per_tick[j]),pivot:contract.fx_pivot_px,angle:0});
    }
    return layers;
  }
  if(!p.hammer_clip||!p.far_canvas_px)return layers;
  if(bodyName===p.body_clip) {
    const release=animationFrameTick(anim,p.release_frame),ret=animationFrameTick(anim,p.return_frame),caught=animationFrameTick(anim,p.catch_frame),farTick=animationFrameTick(anim,p.far_frame);
    if(tick>=release&&tick<caught) {
      const returning=tick>=ret;
      const mix=(a,c,k)=>a.map((v,j)=>v+(c[j]-v)*Math.max(0,Math.min(1,k)));
      const point=returning?mix(p.far_canvas_px,p.catch_canvas_px,(tick-ret)/(caught-ret)):mix(p.start_canvas_px,p.far_canvas_px,(tick-release)/(farTick-release));
      const angle=returning?2*Math.PI*((ret-release)-(tick-ret))/p.rotation_period_ticks:2*Math.PI*(tick-release)/p.rotation_period_ticks;
      const phase=returning?3-Math.floor((tick-ret)/p.spin_step_ticks)%4:Math.floor((tick-release)/p.spin_step_ticks)%4;
      layers.push({layer:'SpinTrail',bundle:b.id,frame:b.animations[p.spin_clip].frames[phase],point,pivot:contract.fx_pivot_px,angle:0});
      layers.push({layer:'Hammer',bundle:b.id,frame:b.animations[p.hammer_clip].frames[0],point,pivot:contract.fx_pivot_px,angle});
    }
  }
  return layers;
}
function drawCompositeStep(ctx,clipName,stepIdx,scaleX=1,scaleY=scaleX,options={}) {
  const layers=getLayerFramesForStep(clipName,stepIdx,options);
  const [cw,ch]=getCanvasSize(options.character || state.activeChar);ctx.imageSmoothingEnabled=false;
  for(const item of layers) {
    const f=item.frame,img=state.images[f.atlas_url];if(!img)continue;
    if(item.clipBelowY!=null){ctx.save();ctx.beginPath();ctx.rect(0,0,cw*scaleX,item.clipBelowY*scaleY);ctx.clip()}
    if(item.point) {
      ctx.save();ctx.translate(item.point[0]*scaleX,item.point[1]*scaleY);ctx.rotate(item.angle);
      if(item.mirror)ctx.scale(-1,1);
      if(item.layerScale&&item.layerScale!==1)ctx.scale(item.layerScale,item.layerScale);
      ctx.drawImage(img,f.x,f.y,f.w,f.h,-item.pivot[0]*scaleX,-item.pivot[1]*scaleY,cw*scaleX,ch*scaleY);ctx.restore();
    } else ctx.drawImage(img,f.x,f.y,f.w,f.h,0,0,cw*scaleX,ch*scaleY);
    if(item.clipBelowY!=null)ctx.restore();
  }
  return layers;
}
const sourceProbe=document.createElement('canvas');sourceProbe.width=1;sourceProbe.height=1;
const sourceProbeCtx=sourceProbe.getContext('2d',{willReadFrequently:true});
function atlasPointForLayer(item,x,y) {
  if(!item.point)return {x:Math.floor(x),y:Math.floor(y)};
  const dx=x+0.5-item.point[0],dy=y+0.5-item.point[1],c=Math.cos(item.angle),s=Math.sin(item.angle);
  return {x:Math.floor((item.mirror?-1:1)*(c*dx+s*dy)+item.pivot[0]),y:Math.floor(-s*dx+c*dy+item.pivot[1])};
}
function sourceLayerAt(layers,x,y) {
  for(const item of [...layers].reverse()) {
    if(item.clipBelowY!=null&&y>=item.clipBelowY)continue;
    const uv=atlasPointForLayer(item,x,y),f=item.frame,img=state.images[f.atlas_url];
    if(!img||uv.x<0||uv.y<0||uv.x>=f.w||uv.y>=f.h)continue;
    sourceProbeCtx.clearRect(0,0,1,1);sourceProbeCtx.drawImage(img,f.x+uv.x,f.y+uv.y,1,1,0,0,1,1);
    if(sourceProbeCtx.getImageData(0,0,1,1).data[3]>0)return {item,x:f.x+uv.x,y:f.y+uv.y};
  }
  return null;
}

function stepInspectorAnimation(dtMs) {
  if (!state.playing || !state.activeChar) return;
  const tl = getActiveTimelineFrames();
  if (!tl.frames.length) return;

  const scaledDt = dtMs * state.speedMult;
  state.fxTicks += scaledDt * 0.06;
  const prevIdx = state.stepIdx;
  let finishedOneshot = false;

  if (state.stepperEngine === 'rust_wasm' && state.wasmExports && state.wasmExports.wasm_clip_step) {
    const syncKey = `${state.activeChar.character_id}:${state.activeClipName}:${tl.frames.length}`;
    if (state._lastWasmClipKey !== syncKey) {
      syncWasmTimelineDurations(tl.frames);
      state._lastWasmClipKey = syncKey;
    }
    const outPtr = state.wasmExports.wasm_clip_step(
      state.stepIdx,
      state.stepElapsedMs,
      scaledDt,
      tl.loop ? 1 : 0,
      state.autoReplayOneshot ? 1 : 0
    );
    const res = new Float32Array(state.wasmExports.memory.buffer, outPtr, 3);
    state.stepIdx = Math.round(res[0]);
    state.stepElapsedMs = res[1];
    finishedOneshot = res[2] > 0.5;
  } else {
    const curF = tl.frames[state.stepIdx] || tl.frames[0];
    const dur = Math.max(16.0, curF.duration_ms || 83.33);
    state.stepElapsedMs += scaledDt;
    if (state.stepElapsedMs >= dur) {
      state.stepElapsedMs -= dur;
      if (state.stepIdx + 1 < tl.frames.length) {
        state.stepIdx++;
      } else if (tl.loop || state.autoReplayOneshot) {
        state.stepIdx = 0;
      } else {
        state.stepIdx = tl.frames.length - 1;
        state.stepElapsedMs = 0;
        finishedOneshot = true;
      }
    }
  }

  if (finishedOneshot) {
    state.playing = false;
    updatePlayButtonUI();
  }
  if (state.stepIdx !== prevIdx) {
    document.getElementById('frameSlider').value = state.stepIdx;
    highlightFilmstrip();
    updateAgentSpecText();
  }
}

function renderInspector() {
  const canvas = document.getElementById('inspectorCanvas');
  if (!canvas) return;
  const [cw, ch] = getCanvasSize();
  ensureOffscreenSize(cw, ch);
  const z = state.zoom;
  const viewW = cw * z;
  const viewH = ch * z;
  if (canvas.width !== viewW + RULER_PAD || canvas.height !== viewH + RULER_PAD) {
    canvas.width = viewW + RULER_PAD;
    canvas.height = viewH + RULER_PAD;
  }
  const ctx = canvas.getContext('2d');
  ctx.imageSmoothingEnabled = false;
  ctx.clearRect(0, 0, canvas.width, canvas.height);

  offCtx.clearRect(0, 0, cw, ch);
  const activeLayers = state.activeChar
    ? drawCompositeStep(offCtx, state.activeClipName, state.stepIdx, 1.0, 1.0, {elapsedMs:state.stepElapsedMs,fxTicks:state.fxTicks})
    : [];

  ctx.save();
  ctx.translate(RULER_PAD, RULER_PAD);
  if (state.bgMode === 'dark') {
    ctx.fillStyle = '#141824';
    ctx.fillRect(0, 0, viewW, viewH);
  } else if (state.bgMode === 'light') {
    ctx.fillStyle = '#e5e7eb';
    ctx.fillRect(0, 0, viewW, viewH);
  } else if (state.bgMode === 'namek') {
    const g = ctx.createLinearGradient(0, 0, 0, viewH);
    g.addColorStop(0, '#134e4a');
    g.addColorStop(0.82, '#115e59');
    g.addColorStop(0.83, '#3f6212');
    g.addColorStop(1, '#365314');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, viewW, viewH);
  } else {
    const sq = 8 * z;
    for (let y = 0; y < viewH; y += sq) {
      for (let x = 0; x < viewW; x += sq) {
        ctx.fillStyle = ((x / sq + y / sq) % 2 === 0) ? '#1f2937' : '#374151';
        ctx.fillRect(x, y, sq, sq);
      }
    }
  }

  if (state.showMapGrid) {
    for (let px = 0; px <= cw; px += 32) {
      const is64 = (px % 64 === 0);
      ctx.strokeStyle = is64 ? 'rgba(56, 189, 248, 0.25)' : 'rgba(148, 163, 184, 0.12)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(px * z + 0.5, 0); ctx.lineTo(px * z + 0.5, viewH);
      ctx.stroke();
    }
    for (let py = 0; py <= ch; py += 32) {
      const is64 = (py % 64 === 0);
      ctx.strokeStyle = is64 ? 'rgba(56, 189, 248, 0.25)' : 'rgba(148, 163, 184, 0.12)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(0, py * z + 0.5); ctx.lineTo(viewW, py * z + 0.5);
      ctx.stroke();
    }
  }

  if (!state.activeChar) {
    ctx.fillStyle = state.bgMode === 'light' ? '#334155' : '#94a3b8';
    ctx.font = 'bold 14px sans-serif';
    ctx.fillText('Roster đang trống (0 nhân vật)', Math.max(20, viewW * 0.5 - 110), viewH * 0.5 - 10);
    ctx.font = '12px sans-serif';
    ctx.fillText('Gửi file sheet/Atlas cho Agent để setup nhân vật mới', Math.max(20, viewW * 0.5 - 155), viewH * 0.5 + 14);
  } else {
    const m = state.activeChar.map_sync_metrics;
    ctx.drawImage(offscreenCanvas, 0, 0, viewW, viewH);

    if (state.showBBox) {
      const bb = m.body_only_bbox_px;
      const fb = m.full_fx_bbox_px || m.full_aura_shock_bbox_px || bb;
      ctx.setLineDash([4, 3]);
      if (bb) {
        ctx.strokeStyle = 'rgba(34, 197, 94, 0.65)';
        ctx.strokeRect(bb.x * z, bb.y * z, bb.w * z, bb.h * z);
      }
      if (fb) {
        ctx.strokeStyle = 'rgba(250, 204, 21, 0.45)';
        ctx.strokeRect(fb.x * z, fb.y * z, fb.w * z, fb.h * z);
      }
      ctx.setLineDash([]);

      const ax = m.foot_anchor_px[0] * z;
      const ay = m.foot_anchor_px[1] * z;
      ctx.strokeStyle = '#ef4444';
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.moveTo(ax - 8, ay); ctx.lineTo(ax + 8, ay);
      ctx.moveTo(ax, ay - 8); ctx.lineTo(ax, ay + 8);
      ctx.stroke();
    }
  }

  if (state.selectedRect) {
    const r = state.selectedRect;
    ctx.fillStyle = 'rgba(239, 68, 68, 0.18)';
    ctx.strokeStyle = '#fbbf24';
    ctx.lineWidth = 2;
    if (state.selectedPolygon) {
      ctx.beginPath();
      state.selectedPolygon.forEach((p, i) => {
        if (i === 0) ctx.moveTo(p.x * z, p.y * z);
        else ctx.lineTo(p.x * z, p.y * z);
      });
      ctx.closePath(); ctx.fill('evenodd'); ctx.stroke();
    } else {
      ctx.fillRect(r.x * z, r.y * z, r.w * z, r.h * z);
      ctx.strokeRect(r.x * z, r.y * z, r.w * z, r.h * z);
    }
    ctx.fillStyle = '#0b0e17';
    ctx.fillRect(r.x * z, Math.max(0, r.y * z - 18), 140, 17);
    ctx.fillStyle = '#facc15';
    ctx.font = 'bold 11px monospace';
    ctx.fillText(`${state.selectedPolygon ? "Lasso" : "Rect"}(${r.x},${r.y},${r.w},${r.h})`, r.x * z + 4, Math.max(12, r.y * z - 5));
  }
  ctx.restore();

  // Pixel coordinate rulers (X: 0..cw, Y: 0..ch)
  ctx.fillStyle = '#0f1525';
  ctx.fillRect(0, 0, canvas.width, RULER_PAD);
  ctx.fillRect(0, 0, RULER_PAD, canvas.height);
  ctx.strokeStyle = '#28324c';
  ctx.strokeRect(0, 0, canvas.width, RULER_PAD);
  ctx.strokeRect(0, 0, RULER_PAD, canvas.height);

  ctx.fillStyle = '#93a1c6';
  ctx.font = '10px monospace';
  for (let px = 0; px <= cw; px += 32) {
    const sx = RULER_PAD + px * z;
    ctx.beginPath();
    ctx.moveTo(sx, RULER_PAD - 6); ctx.lineTo(sx, RULER_PAD);
    ctx.strokeStyle = '#64748b';
    ctx.stroke();
    if (px < cw) ctx.fillText(String(px), sx + 2, 14);
  }
  for (let py = 0; py <= ch; py += 32) {
    const sy = RULER_PAD + py * z;
    ctx.beginPath();
    ctx.moveTo(RULER_PAD - 6, sy); ctx.lineTo(RULER_PAD, sy);
    ctx.strokeStyle = '#64748b';
    ctx.stroke();
    if (py < ch) {
      ctx.save();
      ctx.translate(12, sy + 3);
      ctx.rotate(-Math.PI / 2);
      ctx.fillText(String(py), -12, 0);
      ctx.restore();
    }
  }

  const topLayer = activeLayers.find(l=>l.layer==='Body') || activeLayers[activeLayers.length - 1];
  const tl = getActiveTimelineFrames();
  if (topLayer) {
    document.getElementById('scrubberLabel').textContent =
      `Step: ${state.stepIdx} / ${Math.max(0, tl.frames.length - 1)} (${topLayer.frame.sub_id} • ${topLayer.frame.duration_ms}ms • ${state.stepperEngine === 'rust_wasm' ? 'Rust WASM' : 'Godot Spec'})`;
    document.getElementById('scrubberRegion').textContent =
      `Atlas Rect2(${topLayer.frame.x}, ${topLayer.frame.y}, ${topLayer.frame.w}, ${topLayer.frame.h})`;
  } else {
    document.getElementById('scrubberLabel').textContent = 'Step: 0 / 0 (Chưa có nhân vật)';
    document.getElementById('scrubberRegion').textContent = 'Atlas Region: —';
  }
}

// Pixel-center even/odd rasterization, shared by statistics and copied masks.
// A run is [canvasY, startCanvasX, length]; bbox is descriptive only for lasso.
function selectionPixelRuns(rect, polygon = null) {
  if (!rect) return [];
  const runs = [];
  for (let y = rect.y; y < rect.y + rect.h; y++) {
    if (!polygon) { runs.push([y, rect.x, rect.w]); continue; }
    const crossings = [], py = y + 0.5;
    for (let i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      const a = polygon[i], b = polygon[j];
      if ((a.y > py) !== (b.y > py)) crossings.push((b.x - a.x) * (py - a.y) / (b.y - a.y) + a.x);
    }
    crossings.sort((a,b) => a-b);
    for (let i = 0; i + 1 < crossings.length; i += 2) {
      const start = Math.max(rect.x, Math.ceil(crossings[i] - 0.5));
      const end = Math.min(rect.x + rect.w, Math.ceil(crossings[i+1] - 0.5));
      if (end > start) runs.push([y, start, end - start]);
    }
  }
  return runs;
}

function updateAgentSpecText() {
  const ch = state.activeChar;
  if (!ch) {
    document.getElementById('txtAgentSpec').value =
      '[DR7-EDIT-SPEC]\n- Trạng thái: Roster đang trống (0 nhân vật).\n- Hướng dẫn: Gửi file sheet/Atlas cho Agent để setup nhân vật mới.';
    return;
  }
  const [cw, chPx] = getCanvasSize(ch);
  const tagLabels = {
    CHINH_NET: 'CHỈNH NÉT / TĂNG CHI TIẾT PIXEL',
    LOI_HOAT_ANH: 'SỬA LỖI HOẠT ẢNH / LỆCH NHỊP FRAME',
    LUOC_BO: 'LƯỢC BỎ CHI TIẾT THỪA',
    XOA_NEN: 'XÓA NỀN / KHỬ VIỀN MÀU BẨN',
    LOI_MAU_SAC: 'LỖI MÀU SẮC',
    MAT_CHI_TIET: 'MẤT CHI TIẾT',
  };
  const layers = getLayerFramesForStep(state.activeClipName, state.stepIdx, {elapsedMs:state.stepElapsedMs,fxTicks:state.fxTicks});
  const layerDesc = layers.map(l => `${l.layer}:${l.frame.sub_id}@Atlas(${l.frame.x},${l.frame.y},${l.frame.w},${l.frame.h})${l.point ? ':pivot='+l.pivot.join(',')+':canvas='+l.point.join(',')+':angle='+l.angle : ''}`).join(' + ');
  const r = state.selectedRect;
  let rectLine = `Toàn khung Canvas ${cw}x${chPx} (Kéo chuột trên ảnh để khoanh vùng hẹp hơn)`;
  let pxStats = '';
  if (r) {
    const ax = ch.map_sync_metrics.foot_anchor_px[0];
    const ay = ch.map_sync_metrics.foot_anchor_px[1];
    rectLine = `Canvas Rect(${r.x}, ${r.y}, ${r.w}, ${r.h}) | Offset từ tâm chân: (${r.x - ax}, ${r.y - ay})`;
    const imgData = offCtx.getImageData(r.x, r.y, Math.max(1, r.w), Math.max(1, r.h)).data;
    const runs = selectionPixelRuns(r, state.selectedPolygon);
    let selectedCount = 0, nonZero = 0, rSum = 0, gSum = 0, bSum = 0;
    for (const [y, x, length] of runs) {
      selectedCount += length;
      for (let px = x; px < x + length; px++) {
        const i = ((y - r.y) * r.w + px - r.x) * 4;
        if (imgData[i + 3] > 0) {
          nonZero++;
          rSum += imgData[i]; gSum += imgData[i + 1]; bSum += imgData[i + 2];
        }
      }
    }
    if (state.selectedPolygon) {
      rectLine = `Canvas Lasso (bbox Rect(${r.x}, ${r.y}, ${r.w}, ${r.h}) chỉ để định vị; chỉ sửa pixel trong mặt nạ) | Offset từ tâm chân: (${r.x - ax}, ${r.y - ay})`;
      rectLine += `\n- Polygon Canvas (khép kín, even-odd, tâm pixel): ${JSON.stringify(state.selectedPolygon.map(p => [p.x, p.y]))}`;
      rectLine += `\n- PixelRuns Canvas [y,x,length] (mặt nạ chính xác): ${JSON.stringify(runs)}`;
    }
    const avgRgb = nonZero > 0 ? `[${Math.round(rSum/nonZero)}, ${Math.round(gSum/nonZero)}, ${Math.round(bSum/nonZero)}]` : '[0,0,0]';
    pxStats = `\n- Đo đạc vùng chọn: ${nonZero}/${selectedCount} pixel có hình, RGB trung bình=${avgRgb}`;
  }
  const note = document.getElementById('inpOwnerNote').value.trim();
  const spec = [
    `[DR7-EDIT-SPEC]`,
    `- Nhân vật: ${ch.character_id} | Kiến trúc: combined_1layer (Godot 4 + Rust Core)`,
    `- Yêu cầu: ${tagLabels[state.activeTag]}`,
    `- Clip & Frame: clip="${state.activeClipName}", step=${state.stepIdx}`,
    `- Lớp & Tọa độ Atlas: ${layerDesc}`,
    `- Vùng tọa độ cần xử lý: ${rectLine}${pxStats}`,
    note ? `- Ghi chú của Owner: ${note}` : null,
  ].filter(Boolean).join('\n');
  document.getElementById('txtAgentSpec').value = spec;
}

// =========================================================================
// TAB 2: PLAYABLE 2D GAMEPLAY SANDBOX (FULL LOCOMOTION + DYNAMIC SKILLS)
// =========================================================================
const SKILL_SPECS = {
  attack_light: { dmg: 120, range: 220, label: '-120 LIGHT ATTACK!', shake: 0 },
  attack_nomal: { dmg: 120, range: 220, label: '-120 CLAW ATTACK!', shake: 0 },
  attack_heavy: { dmg: 220, range: 250, label: '-220 HEAVY SMASH!', shake: 0 },
  teleport:     { dmg: 0,   range: 260, label: '⚡ TỐC BIẾN!', shake: 0 },
  power_up:     { dmg: 250, range: 920, label: '-250 POWER SURGE!', shake: 0 },
  ki_blast:     { dmg: 280, range: 1000, label: '-280 KI BLAST!', shake: 0 },
};

const ARENA_HOTKEYS = [
  { code: 'KeyJ', key: 'J' },
  { code: 'KeyU', key: 'U' },
  { code: 'KeyI', key: 'I' },
  { code: 'KeyK', key: 'K' },
  { code: 'KeyL', key: 'L' },
  { code: 'KeyO', key: 'O' },
  { code: 'KeyP', key: 'P' },
];
let arenaHotkeyClips = {};


function sampleItemSparkleFrame(itemSet, elapsedMs) {
  const spAnim = itemSet?.animations?.sparkle_fx;
  if (!spAnim || !Array.isArray(spAnim.frames) || !spAnim.frames.length) return { frame: null, index: 0, total: 0 };
  let totalMs = 0;
  for (const fr of spAnim.frames) totalMs += Math.max(16.0, Number(fr.duration_ms) || 16.67);
  const t = totalMs > 0 ? ((elapsedMs % totalMs) + totalMs) % totalMs : 0;
  let acc = 0;
  for (let i = 0; i < spAnim.frames.length; i++) {
    const d = Math.max(16.0, Number(spAnim.frames[i].duration_ms) || 16.67);
    acc += d;
    if (t < acc || i === spAnim.frames.length - 1) {
      return { frame: spAnim.frames[i], index: i, total: spAnim.frames.length };
    }
  }
  return { frame: spAnim.frames[0], index: 0, total: spAnim.frames.length };
}

function stepItemSparkle(dtMs) {
  const itemSet = state.itemsById?.dragon_balls;
  if (!itemSet || !state.itemSparklePlaying) return;
  const spAnim = itemSet?.animations?.sparkle_fx;
  if (!spAnim || !Array.isArray(spAnim.frames) || !spAnim.frames.length) return;
  let totalMs = 0;
  for (const fr of spAnim.frames) totalMs += Math.max(16.0, Number(fr.duration_ms) || 16.67);
  if (totalMs > 0) state.itemSparkleElapsedMs = (state.itemSparkleElapsedMs + Math.max(0, dtMs)) % totalMs;
}

function drawBagSlotsToCanvas(canvasEl, itemSet) {
  if (!canvasEl || !itemSet) return;
  const bctx = canvasEl.getContext('2d');
  if (!bctx) return;
  const atlasImg = itemSet.atlas_url ? state.images[itemSet.atlas_url] : null;
  const slotW = 38, gap = 6, padX = 4, padY = 3;
  const needW = padX * 2 + 7 * slotW + 6 * gap;
  if (canvasEl.width !== needW || canvasEl.height !== 44) {
    canvasEl.width = needW;
    canvasEl.height = 44;
  }
  bctx.clearRect(0, 0, canvasEl.width, canvasEl.height);
  bctx.imageSmoothingEnabled = false;
  const collected = new Set();
  for (let i = 0; i < 7; i++) {
    const sx = padX + i * (slotW + gap);
    const sy = padY;
    const hasCollected = collected.has(i + 1);
    bctx.fillStyle = hasCollected ? '#172554' : '#080d18';
    bctx.fillRect(sx, sy, slotW, slotW);
    bctx.strokeStyle = hasCollected ? '#facc15' : '#334155';
    bctx.lineWidth = hasCollected ? 1.5 : 1;
    bctx.strokeRect(sx + 0.5, sy + 0.5, slotW - 1, slotW - 1);
    const anim = itemSet.animations?.[`ball_0${i + 1}`];
    const fr = anim?.frames?.[0];
    if (atlasImg && fr) {
      // Bag hides shine/sparkle FX completely (static clean 1x = 32x32 icon only)
      const dx = sx + 3;
      const dy = sy + 3;
      bctx.drawImage(atlasImg, fr.x, fr.y, fr.w, fr.h, dx, dy, fr.w, fr.h);
    }
  }
}

function renderDragonBallBagSlots() {
  const itemSet = state.itemsById?.dragon_balls;
  if (!itemSet) return;
  drawBagSlotsToCanvas(document.getElementById('bagSlotTab1Canvas'), itemSet);
}

function renderDragonBallItemInspector() {
  const itemSet = state.itemsById?.dragon_balls;
  const ic = document.getElementById('itemInspectCanvas');
  if (!itemSet || !ic) return;
  const ictx = ic.getContext('2d');
  if (!ictx) return;
  const z = Math.max(1, Math.min(4, Number(state.itemZoom) || 3));
  const fw = itemSet.frame_size?.[0] || 32;
  const fh = itemSet.frame_size?.[1] || 32;
  const cell = fw * z;
  const pad = 10;
  const cols = 7;
  const needW = pad + cols * (cell + pad);
  const needH = cell + pad * 2 + 18;
  if (ic.width !== needW || ic.height !== needH) {
    ic.width = needW;
    ic.height = needH;
  }
  ictx.clearRect(0, 0, ic.width, ic.height);
  ictx.fillStyle = '#090e1a';
  ictx.fillRect(0, 0, ic.width, ic.height);
  const spInfo = sampleItemSparkleFrame(itemSet, state.itemSparkleElapsedMs);
  const atlasImg = itemSet.atlas_url ? state.images[itemSet.atlas_url] : null;
  const rockyImg = state.mapWebPath ? state.images[state.mapWebPath] : null;

  for (let i = 0; i < 7; i++) {
    const bx = pad + i * (cell + pad);
    const by = pad;
    if (state.itemBgMode === 'light') {
      ictx.fillStyle = '#e5e7eb';
      ictx.fillRect(bx, by, cell, cell);
    } else if (state.itemBgMode === 'checker') {
      const sq = Math.max(4, 4 * z);
      for (let cy = 0; cy < cell; cy += sq) {
        for (let cx = 0; cx < cell; cx += sq) {
          ictx.fillStyle = (((cx / sq) + (cy / sq)) % 2 === 0) ? '#cbd5e1' : '#94a3b8';
          ictx.fillRect(bx + cx, by + cy, Math.min(sq, cell - cx), Math.min(sq, cell - cy));
        }
      }
    } else if (state.itemBgMode === 'rocky' && rockyImg) {
      ictx.drawImage(rockyImg, 420, 450, 96, 96, bx, by, cell, cell);
    } else {
      ictx.fillStyle = '#0b0e17';
      ictx.fillRect(bx, by, cell, cell);
    }
    const fr = itemSet.animations?.[`ball_0${i + 1}`]?.frames?.[0];
    if (atlasImg && fr) {
      ictx.imageSmoothingEnabled = false;
      ictx.drawImage(atlasImg, fr.x, fr.y, fr.w, fr.h, bx, by, cell, cell);
      if (state.itemSparkleEnabled && spInfo.frame) {
        ictx.drawImage(atlasImg, spInfo.frame.x, spInfo.frame.y, spInfo.frame.w, spInfo.frame.h, bx, by, cell, cell);
      }
    }
    ictx.strokeStyle = 'rgba(148,163,184,0.35)';
    ictx.strokeRect(bx + 0.5, by + 0.5, cell - 1, cell - 1);
    ictx.fillStyle = '#cbd5e1';
    ictx.font = 'bold 11px monospace';
    ictx.fillText(`${i + 1}★`, bx + 2, by + cell + 14);
  }
  const ro = document.getElementById('itemSparkleReadout');
  if (ro) ro.textContent = `sparkle_fx frame ${spInfo.index}/${Math.max(0, spInfo.total - 1)} (60Hz) • ${fw}×${fh}`;
  drawBagSlotsToCanvas(document.getElementById('bagSlotTab1Canvas'), itemSet);
}
