// =========================================================================
// TAB 3: CHARACTER BALANCE & STATS MANAGER (LOCALHOST-ONLY — ZERO IN-GAME UI)
// Dynamically syncs 100% of current & future characters via /api/character-balance
// (assets/config/character_balance.json + assets/roster.json), lets Owner inspect
// and tune every stat, and exports [DR7-BALANCE-SPEC] JSON for AI Agent updates.
// =========================================================================

const balanceState = {
  loaded: false,
  loading: false,
  sourceSha256: '',
  baselineGlobal: {},
  draftGlobal: {},
  baselineChars: {},
  draftChars: {},
  characterOrder: [],
  activeCharId: null,
  roleFilter: 'all',
  searchText: '',
  exportMode: 'diff_only', // 'diff_only' | 'full_selected'
  ownerNote: '',
};

const BALANCE_ROLE_LABELS = {
  hero: 'Tướng Chính',
  hero_legacy: 'Tướng (Legacy)',
  boss: 'Boss Thế Giới',
  monster: 'Quái Vật',
  npc_summon: 'NPC / Triệu Hồi',
};

const BALANCE_FIELD_LABELS = {
  // Base stats
  max_hp: 'HP cơ bản (Máu tối đa)',
  max_mana: 'Mana cơ bản (Năng lượng tối đa)',
  initial_mana: 'Mana khởi điểm',
  max_armor: 'Giáp cơ bản (Armor)',
  max_stamina: 'Thể lực tối đa (Stamina)',
  stamina_regen_per_s: 'Hồi Thể lực / giây',
  max_ki: 'KI bay tối đa',
  ki_fly_drain_per_s: 'Tiêu hao KI khi bay / giây',
  ki_regen_per_s: 'Hồi KI mặt đất / giây',
  ki_min_takeoff: 'KI tối thiểu cất cánh',
  // Movement
  default_scale: 'Tỷ lệ hiển thị mặc định (Scale)',
  walk_speed_px_s: 'Tốc độ đi bộ (px/s)',
  screen_speed_px_s: 'Tốc độ màn hình (px/s)',
  combat_fwd_speed_px_s: 'Tốc lao tới chiến đấu (px/s)',
  combat_back_speed_px_s: 'Tốc lùi chiến đấu (px/s)',
  combat_brake_speed_px_s: 'Tốc hãm phanh chiến đấu (px/s)',
  flight_speed_px_s: 'Tốc độ bay (px/s)',
  jump_height_px: 'Độ cao nhảy (px)',
  jump_gravity_px_s2: 'Trọng lực nhảy (px/s²)',
  combo_link_cooldown_s: 'Độ trễ nối combo (giây)',
  teleport_static_cost: 'Thể lực Dịch chuyển tại chỗ',
  teleport_dash_cost: 'Thể lực Dịch chuyển lướt',
  teleport_dash_dist_px: 'Cự ly Dịch chuyển lướt (px)',
  flight_default_y: 'Độ cao bay mặc định (Y px)',
  // Skill stats
  min_dmg: 'Sát thương tối thiểu',
  max_dmg: 'Sát thương tối đa',
  default_dmg: 'Sát thương chuẩn',
  base_dmg: 'Sát thương cơ bản',
  weakened_dmg: 'Sát thương khi Suy yếu',
  per_player_bonus_dmg: 'Cộng thêm mỗi đồng minh',
  max_bonus_players: 'Số đồng minh cộng tối đa',
  cooldown_s: 'Thời gian hồi chiêu (giây)',
  mana_cost: 'Tiêu hao Mana',
  mana_gain: 'Hồi Mana khi trúng',
  range_px: 'Tầm chiêu (px)',
  range_fwd_px: 'Tầm đánh trước mặt (px)',
  range_v_px: 'Tầm đánh theo chiều dọc (px)',
  aoe_radius_px: 'Bán kính nổ AoE (px)',
  projectile_speed_px_s: 'Tốc độ đạn/tia (px/s)',
  charge_duration_s: 'Thời gian tụ lực (giây)',
  duration_s: 'Thời gian hiệu lực (giây)',
  debuff_duration_s: 'Thời gian hiệu ứng bất lợi (giây)',
  stun_s: 'Thời gian làm choáng (giây)',
  lunge_speed_px_s: 'Tốc độ lao tới (px/s)',
  bolt_count: 'Số tia/đạn phóng ra',
  base_shots: 'Số tia cơ bản',
  weakened_shots: 'Số tia khi Suy yếu',
  shot_interval_s: 'Khoảng cách giữa các tia (giây)',
  // Global
  player_respawn_s: 'Thời gian hồi sinh Tướng (giây)',
  monster_respawn_s: 'Thời gian hồi sinh Quái (giây)',
  boss_drum_initial_delay_s: 'Chờ Boss Drum lần đầu (giây)',
  boss_drum_respawn_delay_s: 'Hồi sinh Boss Drum sau khi chết (giây)',
  mini_stun_duration_s: 'Thời gian choáng nhẹ (giây)',
  stamina_per_hit: 'Trừ Thể lực quái mỗi đòn',
  player_armor_dmg_per_hit: 'Trừ Giáp Tướng mỗi đòn',
  player_armor_break_stun_s: 'Choáng vỡ giáp Tướng (giây)',
  monster_provoked_duration_s: 'Thời gian quái nổi giận (giây)',
  item_pickup_range_px: 'Tầm nhặt vật phẩm (px)',
  hero_melee_strike_edge_px: 'Mép cận chiến Tướng (px)',
  drum_skill_speed_px_s: 'Tốc đạn Cầu Điện Drum (px/s)',
  monster_skill_speed_px_s: 'Tốc đạn kỹ năng Quái (px/s)',
};

function _deepCloneJson(obj) {
  return JSON.parse(JSON.stringify(obj || {}));
}

function _numDiffers(a, b) {
  if (typeof a === 'number' && typeof b === 'number') {
    return Math.abs(a - b) > 1e-6;
  }
  return a !== b;
}

function _formatFieldVal(v) {
  if (typeof v === 'number') {
    return Number.isInteger(v) ? String(v) : Number(v.toFixed(4)).toString();
  }
  return String(v);
}

function _stepForField(key) {
  if (key.endsWith('_s') || key.includes('scale') || key.includes('ratio')) return '0.05';
  return '1';
}

function getCharacterBalanceChanges(filterCharId = null) {
  const diffs = [];
  for (const cid of balanceState.characterOrder) {
    if (filterCharId && cid !== filterCharId) continue;
    const baseC = balanceState.baselineChars[cid];
    const draftC = balanceState.draftChars[cid];
    if (!baseC || !draftC) continue;
    for (const sec of ['base_stats', 'movement']) {
      const bSec = baseC[sec] || {};
      const dSec = draftC[sec] || {};
      for (const k of Object.keys(dSec)) {
        if (typeof dSec[k] !== 'number' && typeof dSec[k] !== 'boolean') continue;
        if (_numDiffers(bSec[k], dSec[k])) {
          diffs.push({
            character_id: cid,
            display_name: draftC.display_name || cid,
            section: sec,
            skill_id: null,
            field: k,
            label: BALANCE_FIELD_LABELS[k] || k,
            current: bSec[k],
            proposed: dSec[k],
          });
        }
      }
    }
    const bSkills = baseC.skills || {};
    const dSkills = draftC.skills || {};
    for (const sid of Object.keys(dSkills)) {
      const bSk = bSkills[sid] || {};
      const dSk = dSkills[sid] || {};
      for (const k of Object.keys(dSk)) {
        if (k === 'label') continue;
        if (typeof dSk[k] !== 'number' && typeof dSk[k] !== 'boolean') continue;
        if (_numDiffers(bSk[k], dSk[k])) {
          diffs.push({
            character_id: cid,
            display_name: draftC.display_name || cid,
            section: 'skills',
            skill_id: sid,
            skill_label: dSk.label || sid,
            field: k,
            label: BALANCE_FIELD_LABELS[k] || k,
            current: bSk[k],
            proposed: dSk[k],
          });
        }
      }
    }
  }
  if (!filterCharId) {
    for (const k of Object.keys(balanceState.draftGlobal || {})) {
      if (typeof balanceState.draftGlobal[k] !== 'number') continue;
      if (_numDiffers(balanceState.baselineGlobal[k], balanceState.draftGlobal[k])) {
        diffs.push({
          character_id: '_global',
          display_name: 'Thông số Toàn cục',
          section: 'global',
          skill_id: null,
          field: k,
          label: BALANCE_FIELD_LABELS[k] || k,
          current: balanceState.baselineGlobal[k],
          proposed: balanceState.draftGlobal[k],
        });
      }
    }
  }
  return diffs;
}

function buildBalanceAgentSpecJson() {
  const allChanges = getCharacterBalanceChanges(null);
  const changedCharIds = Array.from(new Set(allChanges.map(d => d.character_id).filter(id => id !== '_global')));
  const targetChars = {};
  if (balanceState.exportMode === 'full_selected' && balanceState.activeCharId && balanceState.draftChars[balanceState.activeCharId]) {
    targetChars[balanceState.activeCharId] = _deepCloneJson(balanceState.draftChars[balanceState.activeCharId]);
  } else {
    for (const cid of changedCharIds) {
      targetChars[cid] = _deepCloneJson(balanceState.draftChars[cid]);
    }
  }
  const hasGlobalChange = allChanges.some(d => d.character_id === '_global');
  const specObj = {
    spec_type: 'DR7-BALANCE-SPEC',
    schema_version: 1,
    generated_at_utc: new Date().toISOString(),
    source_balance_file: 'assets/config/character_balance.json',
    source_balance_sha256: balanceState.sourceSha256 || '',
    agent_instruction: 'Cập nhật chuẩn chỉ số theo JSON này vào assets/config/character_balance.json, đồng bộ cloudflare/alpha-staging/src/worker.js nếu có đổi sát thương/HP/cooldown và chạy ./loop.sh test exit 0.',
    owner_note: balanceState.ownerNote || '',
    total_changes: allChanges.length,
    changes: allChanges,
    proposed_global: hasGlobalChange ? _deepCloneJson(balanceState.draftGlobal) : undefined,
    proposed_characters: targetChars,
  };
  return `[DR7-BALANCE-SPEC]\n${JSON.stringify(specObj, null, 2)}\n[/DR7-BALANCE-SPEC]`;
}

function updateBalanceExportPanel() {
  const diffs = getCharacterBalanceChanges(null);
  const badge = document.getElementById('balanceChangeCountBadge');
  if (badge) {
    badge.textContent = diffs.length ? `${diffs.length} thay đổi` : 'Chưa sửa đổi';
    badge.className = diffs.length ? 'badge badge-warn' : 'badge badge-ok';
  }
  const diffList = document.getElementById('balanceDiffList');
  if (diffList) {
    if (!diffs.length) {
      diffList.innerHTML = '<div style="color:var(--muted); font-size:11.5px; padding:6px 0;">Chưa có chỉ số nào thay đổi so với codebase hiện tại. Hãy điều chỉnh ở cột giữa để tạo gói JSON gửi AI Agent.</div>';
    } else {
      diffList.innerHTML = diffs.map(d => {
        const pathLabel = d.skill_id ? `${d.display_name} · ${d.skill_label} · ${d.label}` : `${d.display_name} · ${d.label}`;
        return `<div class="balance-diff-row"><span>${pathLabel}</span><code>${_formatFieldVal(d.current)} → <b>${_formatFieldVal(d.proposed)}</b></code></div>`;
      }).join('');
    }
  }
  const txt = document.getElementById('txtBalanceExportJson');
  if (txt) txt.value = buildBalanceAgentSpecJson();
}

function renderBalanceCharList() {
  const listEl = document.getElementById('balanceCharList');
  const countBadge = document.getElementById('balanceTotalBadge');
  if (countBadge) countBadge.textContent = `${balanceState.characterOrder.length} Nhân vật`;
  if (!listEl) return;

  const q = (balanceState.searchText || '').trim().toLowerCase();
  const filtered = balanceState.characterOrder.filter(cid => {
    const ch = balanceState.draftChars[cid];
    if (!ch) return false;
    const role = String(ch.role || 'monster');
    if (balanceState.roleFilter === 'hero' && role !== 'hero' && role !== 'hero_legacy') return false;
    if (balanceState.roleFilter === 'boss' && role !== 'boss') return false;
    if (balanceState.roleFilter === 'monster' && role !== 'monster') return false;
    if (balanceState.roleFilter === 'npc' && role !== 'npc_summon') return false;
    if (q) {
      const hay = `${cid} ${ch.display_name || ''} ${role}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  listEl.innerHTML = '';
  if (!filtered.length) {
    listEl.innerHTML = '<div style="padding:10px; color:var(--muted); font-size:12px;">Không tìm thấy nhân vật phù hợp.</div>';
    return;
  }

  for (const cid of filtered) {
    const ch = balanceState.draftChars[cid];
    const charDiffs = getCharacterBalanceChanges(cid);
    const row = document.createElement('div');
    row.className = 'roster-item' + (cid === balanceState.activeCharId ? ' active' : '');
    const roleLabel = BALANCE_ROLE_LABELS[ch.role] || ch.role || 'monster';
    const hpVal = ch.base_stats?.max_hp ?? 0;
    const spdVal = ch.movement?.walk_speed_px_s ?? 0;
    const skillCount = Object.keys(ch.skills || {}).length;
    const modTag = charDiffs.length ? `<span class="badge badge-warn">+${charDiffs.length} sửa</span>` : '';
    const autoTag = ch.auto_synced_from_roster ? '<span class="badge badge-info">Auto-sync</span>' : '';
    row.innerHTML = `
      <div style="flex:1; min-width:0;">
        <div style="display:flex; justify-content:space-between; align-items:center; gap:6px;">
          <b style="color:#fff; font-size:12.5px;">${ch.display_name || cid}</b>
          <span style="display:inline-flex; gap:4px;">${modTag}${autoTag}</span>
        </div>
        <div style="font-size:11px; color:var(--muted); margin-top:2px;">
          <code>${cid}</code> • ${roleLabel} • HP ${hpVal} • Tốc ${spdVal} • ${skillCount} chiêu
        </div>
      </div>
    `;
    row.onclick = () => selectBalanceCharacter(cid);
    listEl.appendChild(row);
  }
}

function _buildStatFieldRow(label, fieldKey, curVal, baseVal, onChange) {
  const row = document.createElement('div');
  const changed = _numDiffers(baseVal, curVal);
  row.className = 'balance-field-row' + (changed ? ' modified' : '');

  const lblWrap = document.createElement('div');
  lblWrap.className = 'bf-label';
  lblWrap.innerHTML = `<span>${label}</span><code>${fieldKey}</code>`;

  const ctrlWrap = document.createElement('div');
  ctrlWrap.className = 'bf-ctrl';
  const curHint = document.createElement('span');
  curHint.className = 'bf-base';
  curHint.textContent = `Gốc: ${_formatFieldVal(baseVal)}`;

  if (typeof curVal === 'boolean') {
    const chk = document.createElement('input');
    chk.type = 'checkbox';
    chk.checked = Boolean(curVal);
    chk.onchange = e => onChange(Boolean(e.target.checked));
    ctrlWrap.appendChild(curHint);
    ctrlWrap.appendChild(chk);
  } else {
    const inp = document.createElement('input');
    inp.type = 'number';
    inp.step = _stepForField(fieldKey);
    inp.value = String(curVal);
    inp.className = 'bf-input';
    inp.dataset.field = fieldKey;
    inp.oninput = e => {
      const n = Number(e.target.value);
      if (Number.isFinite(n)) onChange(n);
    };
    ctrlWrap.appendChild(curHint);
    ctrlWrap.appendChild(inp);
  }

  row.appendChild(lblWrap);
  row.appendChild(ctrlWrap);
  return row;
}

function renderBalanceEditor() {
  const editor = document.getElementById('balanceEditorArea');
  if (!editor) return;
  const cid = balanceState.activeCharId;
  const draftC = cid ? balanceState.draftChars[cid] : null;
  const baseC = cid ? balanceState.baselineChars[cid] : null;
  if (!draftC || !baseC) {
    editor.innerHTML = '<div class="card">Chưa chọn nhân vật nào.</div>';
    return;
  }

  const hdr = document.getElementById('balanceActiveCharTitle');
  if (hdr) {
    hdr.textContent = `${draftC.display_name || cid} (${cid}) — ${BALANCE_ROLE_LABELS[draftC.role] || draftC.role}`;
  }

  editor.innerHTML = '';

  // 1. Base Stats Card
  const baseCard = document.createElement('div');
  baseCard.className = 'card';
  baseCard.innerHTML = '<h2><span>❤️ Chỉ Số Cơ Bản (HP · Mana · Giáp · Thể Lực · KI)</span></h2>';
  const baseGrid = document.createElement('div');
  baseGrid.className = 'balance-grid';
  for (const [k, v] of Object.entries(draftC.base_stats || {})) {
    if (typeof v !== 'number' && typeof v !== 'boolean') continue;
    baseGrid.appendChild(_buildStatFieldRow(
      BALANCE_FIELD_LABELS[k] || k,
      k,
      v,
      baseC.base_stats?.[k],
      newVal => {
        draftC.base_stats[k] = newVal;
        renderBalanceCharList();
        updateBalanceExportPanel();
      }
    ));
  }
  baseCard.appendChild(baseGrid);
  editor.appendChild(baseCard);

  // 2. Movement & Flight Card
  const movCard = document.createElement('div');
  movCard.className = 'card';
  movCard.innerHTML = '<h2><span>🏃 Di Chuyển, Tốc Bay, Nhảy &amp; Tỷ Lệ</span></h2>';
  const movGrid = document.createElement('div');
  movGrid.className = 'balance-grid';
  for (const [k, v] of Object.entries(draftC.movement || {})) {
    if (typeof v !== 'number' && typeof v !== 'boolean') continue;
    movGrid.appendChild(_buildStatFieldRow(
      BALANCE_FIELD_LABELS[k] || k,
      k,
      v,
      baseC.movement?.[k],
      newVal => {
        draftC.movement[k] = newVal;
        renderBalanceCharList();
        updateBalanceExportPanel();
      }
    ));
  }
  movCard.appendChild(movGrid);
  editor.appendChild(movCard);

  // 3. Skills Card
  const skillsCard = document.createElement('div');
  skillsCard.className = 'card';
  const skillEntries = Object.entries(draftC.skills || {});
  skillsCard.innerHTML = `<h2><span>⚔️ Bộ Kỹ Năng &amp; Đòn Đánh (${skillEntries.length} kỹ năng)</span></h2>`;
  if (!skillEntries.length) {
    const emptyNote = document.createElement('div');
    emptyNote.style.cssText = 'color:var(--muted); font-size:12px;';
    emptyNote.textContent = 'Nhân vật NPC / không có kỹ năng tấn công.';
    skillsCard.appendChild(emptyNote);
  } else {
    for (const [sid, skObj] of skillEntries) {
      const skBox = document.createElement('div');
      skBox.className = 'balance-skill-box';
      const skTitle = document.createElement('div');
      skTitle.className = 'balance-skill-title';
      skTitle.innerHTML = `<b>${skObj.label || sid}</b> <code>${sid}</code>`;
      skBox.appendChild(skTitle);

      const skGrid = document.createElement('div');
      skGrid.className = 'balance-grid';
      for (const [k, v] of Object.entries(skObj)) {
        if (k === 'label') continue;
        if (typeof v !== 'number' && typeof v !== 'boolean') continue;
        skGrid.appendChild(_buildStatFieldRow(
          BALANCE_FIELD_LABELS[k] || k,
          `${sid}.${k}`,
          v,
          baseC.skills?.[sid]?.[k],
          newVal => {
            draftC.skills[sid][k] = newVal;
            renderBalanceCharList();
            updateBalanceExportPanel();
          }
        ));
      }
      skBox.appendChild(skGrid);
      skillsCard.appendChild(skBox);
    }
  }
  editor.appendChild(skillsCard);

  // 4. Global Combat Timers Card
  const globCard = document.createElement('div');
  globCard.className = 'card';
  globCard.innerHTML = '<h2><span>🌐 Thông Số Toàn Cục Hệ Thống (Hồi Sinh · Boss · Vỡ Giáp)</span></h2>';
  const globGrid = document.createElement('div');
  globGrid.className = 'balance-grid';
  for (const [k, v] of Object.entries(balanceState.draftGlobal || {})) {
    if (typeof v !== 'number') continue;
    globGrid.appendChild(_buildStatFieldRow(
      BALANCE_FIELD_LABELS[k] || k,
      k,
      v,
      balanceState.baselineGlobal[k],
      newVal => {
        balanceState.draftGlobal[k] = newVal;
        updateBalanceExportPanel();
      }
    ));
  }
  globCard.appendChild(globGrid);
  editor.appendChild(globCard);
}

function selectBalanceCharacter(charId) {
  if (!balanceState.draftChars[charId]) return;
  balanceState.activeCharId = charId;
  renderBalanceCharList();
  renderBalanceEditor();
  updateBalanceExportPanel();
}

function setBalanceStatValue(charId, section, field, newVal, skillId = null) {
  if (charId === '_global' && section === 'global') {
    balanceState.draftGlobal[field] = newVal;
  } else {
    const ch = balanceState.draftChars[charId];
    if (!ch) return false;
    if (section === 'skills') {
      if (!skillId || !ch.skills?.[skillId]) return false;
      ch.skills[skillId][field] = newVal;
    } else if (ch[section]) {
      ch[section][field] = newVal;
    } else {
      return false;
    }
  }
  renderBalanceCharList();
  renderBalanceEditor();
  updateBalanceExportPanel();
  return true;
}

function resetBalanceCharacter(charId = balanceState.activeCharId) {
  if (!charId || !balanceState.baselineChars[charId]) return;
  balanceState.draftChars[charId] = _deepCloneJson(balanceState.baselineChars[charId]);
  renderBalanceCharList();
  renderBalanceEditor();
  updateBalanceExportPanel();
}

function resetAllBalanceChanges() {
  balanceState.draftGlobal = _deepCloneJson(balanceState.baselineGlobal);
  balanceState.draftChars = _deepCloneJson(balanceState.baselineChars);
  renderBalanceCharList();
  renderBalanceEditor();
  updateBalanceExportPanel();
}

function applyCharacterBalancePayload(doc) {
  if (!doc || typeof doc !== 'object') return;
  balanceState.loaded = true;
  balanceState.sourceSha256 = String(doc.balance_sha256 || '');
  balanceState.baselineGlobal = _deepCloneJson(doc.global || {});
  balanceState.draftGlobal = _deepCloneJson(doc.global || {});
  balanceState.baselineChars = _deepCloneJson(doc.characters || {});
  balanceState.draftChars = _deepCloneJson(doc.characters || {});
  balanceState.characterOrder = Array.isArray(doc.character_order) && doc.character_order.length
    ? doc.character_order.slice()
    : Object.keys(balanceState.draftChars);
  if (!balanceState.activeCharId || !balanceState.draftChars[balanceState.activeCharId]) {
    balanceState.activeCharId = balanceState.characterOrder[0] || null;
  }
  const shaEl = document.getElementById('balanceSourceSha');
  if (shaEl) {
    shaEl.textContent = balanceState.sourceSha256
      ? `SHA-256: ${balanceState.sourceSha256.slice(0, 14)} • Đồng bộ ${balanceState.characterOrder.length} nhân vật`
      : `Đồng bộ ${balanceState.characterOrder.length} nhân vật`;
  }
  renderBalanceCharList();
  renderBalanceEditor();
  updateBalanceExportPanel();
}

async function loadCharacterBalanceData(forceReload = false) {
  if (balanceState.loading) return;
  if (balanceState.loaded && !forceReload) {
    renderBalanceCharList();
    renderBalanceEditor();
    updateBalanceExportPanel();
    return;
  }
  balanceState.loading = true;
  try {
    const resp = await fetch('/api/character-balance');
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const doc = await resp.json();
    applyCharacterBalancePayload(doc);
  } catch (err) {
    showRuntimeError('loadCharacterBalanceData', err);
  } finally {
    balanceState.loading = false;
  }
}

function setupBalancePanelEvents() {
  const inpSearch = document.getElementById('inpBalanceSearch');
  if (inpSearch) inpSearch.oninput = e => { balanceState.searchText = e.target.value; renderBalanceCharList(); };

  document.querySelectorAll('#balanceRoleFilters .filter-pill').forEach(pill => {
    pill.onclick = () => {
      document.querySelectorAll('#balanceRoleFilters .filter-pill').forEach(p => p.classList.remove('active'));
      pill.classList.add('active');
      balanceState.roleFilter = pill.dataset.role || 'all';
      renderBalanceCharList();
    };
  });

  const selExportMode = document.getElementById('selBalanceExportMode');
  if (selExportMode) {
    selExportMode.onchange = e => {
      balanceState.exportMode = e.target.value || 'diff_only';
      updateBalanceExportPanel();
    };
  }

  const inpNote = document.getElementById('inpBalanceNote');
  if (inpNote) {
    inpNote.oninput = e => {
      balanceState.ownerNote = e.target.value;
      updateBalanceExportPanel();
    };
  }

  const btnCopy = document.getElementById('btnCopyBalanceJson');
  if (btnCopy) {
    btnCopy.onclick = async () => {
      const txt = buildBalanceAgentSpecJson();
      await navigator.clipboard.writeText(txt);
      btnCopy.textContent = '✅ Đã Copy [DR7-BALANCE-SPEC]! Gửi ngay cho Agent';
      setTimeout(() => { btnCopy.textContent = '📋 Copy JSON [DR7-BALANCE-SPEC] Gửi Agent'; }, 2000);
    };
  }

  const btnDownload = document.getElementById('btnDownloadBalanceJson');
  if (btnDownload) {
    btnDownload.onclick = () => {
      const rawSpec = buildBalanceAgentSpecJson().replace(/^\[DR7-BALANCE-SPEC\]\n/, '').replace(/\n\[\/DR7-BALANCE-SPEC\]$/, '');
      if (typeof Blob !== 'function' || typeof URL === 'undefined' || !URL.createObjectURL) return;
      const blob = new Blob([rawSpec], { type: 'application/json;charset=utf-8' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `dr7-balance-spec-${balanceState.activeCharId || 'all'}.json`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
    };
  }

  const btnResetChar = document.getElementById('btnResetCharBalance');
  if (btnResetChar) btnResetChar.onclick = () => resetBalanceCharacter();

  const btnResetAll = document.getElementById('btnResetAllBalance');
  if (btnResetAll) btnResetAll.onclick = () => resetAllBalanceChanges();

  const btnReload = document.getElementById('btnReloadBalance');
  if (btnReload) btnReload.onclick = () => loadCharacterBalanceData(true);
}

globalThis.onActivateBalanceTab = () => {
  loadCharacterBalanceData(false);
};
