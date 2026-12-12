import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { ZoneRoomDO } from "../cloudflare/alpha-staging/src/worker.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, "..");
const balance = JSON.parse(fs.readFileSync(path.join(repoRoot, "assets/config/character_balance.json"), "utf-8"));
const worldRegistry = JSON.parse(fs.readFileSync(path.join(repoRoot, "assets/maps/world_registry.json"), "utf-8"));
const workerSrc = fs.readFileSync(path.join(repoRoot, "cloudflare/alpha-staging/src/worker.js"), "utf-8");

// 1a. Verify worker.js WORLD_MAP_REGISTRY matches assets/maps/world_registry.json 1:1
const mapRegMatch = workerSrc.match(/const WORLD_MAP_REGISTRY = (\{[\s\S]*?\n\});/);
assert.ok(mapRegMatch, "WORLD_MAP_REGISTRY block must exist in worker.js");
const workerMaps = Function(`"use strict"; return (${mapRegMatch[1]});`)();
const regMaps = Object.fromEntries(worldRegistry.maps.map((m) => [m.map_id, m]));
assert.deepEqual(Object.keys(workerMaps).sort(), Object.keys(regMaps).sort(), "WORLD_MAP_REGISTRY keys drifted from world_registry.json");
for (const [mid, rm] of Object.entries(regMaps)) {
  const wm = workerMaps[mid];
  assert.equal(wm.minX, rm.walkable_bounds_x[0], `worker.js WORLD_MAP_REGISTRY.${mid}.minX drifted`);
  assert.equal(wm.maxX, rm.walkable_bounds_x[1], `worker.js WORLD_MAP_REGISTRY.${mid}.maxX drifted`);
  assert.equal(wm.defX, rm.default_spawn_x, `worker.js WORLD_MAP_REGISTRY.${mid}.defX drifted`);
  assert.equal(wm.defY, rm.default_spawn_y ?? rm.default_ground_y, `worker.js WORLD_MAP_REGISTRY.${mid}.defY drifted`);
  assert.equal(wm.minY, rm.min_flight_y, `worker.js WORLD_MAP_REGISTRY.${mid}.minY drifted`);
  assert.equal(wm.maxY, rm.max_ground_y, `worker.js WORLD_MAP_REGISTRY.${mid}.maxY drifted`);
  assert.equal(wm.monstersEnabled, rm.monsters_enabled, `worker.js WORLD_MAP_REGISTRY.${mid}.monstersEnabled drifted`);
  assert.equal(wm.zoned, rm.zoned, `worker.js WORLD_MAP_REGISTRY.${mid}.zoned drifted`);
  assert.equal(Boolean(wm.personalInstance), Boolean(rm.personal_instance), `worker.js WORLD_MAP_REGISTRY.${mid}.personalInstance drifted`);
  assert.equal(wm.zoneCount, rm.zone_count, `worker.js WORLD_MAP_REGISTRY.${mid}.zoneCount drifted`);
  assert.equal(wm.maxPlayersPerZone, rm.max_players_per_zone, `worker.js WORLD_MAP_REGISTRY.${mid}.maxPlayersPerZone drifted`);
  assert.equal(wm.idleZoneHibernation, rm.idle_zone_hibernation, `worker.js WORLD_MAP_REGISTRY.${mid}.idleZoneHibernation drifted`);
  assert.equal(Number(wm.accuracyDebuffPct || 0), Number(rm.accuracy_debuff_pct || 0), `worker.js WORLD_MAP_REGISTRY.${mid}.accuracyDebuffPct drifted`);
}

// 1b. Verify worker.js WORLD_MAP_TERRAIN_SOLIDS matches assets/maps/*/terrain.json 1:1
const solidsMatch = workerSrc.match(/const WORLD_MAP_TERRAIN_SOLIDS = (\{[\s\S]*?\n\});/);
assert.ok(solidsMatch, "WORLD_MAP_TERRAIN_SOLIDS block must exist in worker.js");
const workerSolids = Function(`"use strict"; return (${solidsMatch[1]});`)();
for (const mid of ["kirin_field", "teinan_back", "kaisa_town", "west_kaisa_town", "black_beach", "bungel_city", "power_substation", "west_junkyard"]) {
  const tr = JSON.parse(fs.readFileSync(path.join(repoRoot, `assets/maps/${mid}/terrain.json`), "utf-8"));
  const expected = [];
  for (const p of (tr.platforms || [])) {
    if (p.one_way !== false) continue;
    if (Array.isArray(p.solid_polygon) && p.solid_polygon.length >= 3) {
      expected.push(p.solid_polygon);
    } else {
      const x0 = Number(p.x) + Number(p.solid_inset_left_px || 0);
      const x1 = Number(p.x) + Number(p.w) - Number(p.solid_inset_right_px || 0);
      const yl = Number(p.y_left ?? p.y);
      const yr = Number(p.y_right ?? p.y);
      const th = Number(p.thickness_px ?? 60);
      expected.push([[x0, yl], [x1, yr], [x1, yr + th], [x0, yl + th]]);
    }
  }
  assert.deepEqual(workerSolids[mid], expected, `worker.js WORLD_MAP_TERRAIN_SOLIDS.${mid} drifted from terrain.json`);
}

// 1. Verify worker.js ACTION_SPECS & DEFAULT_MONSTERS match character_balance.json 1:1
const specsMatch = workerSrc.match(/const ACTION_SPECS = (\{[\s\S]*?\n\});/);
assert.ok(specsMatch, "ACTION_SPECS block must exist in worker.js");
const workerSpecs = Function(`"use strict"; return (${specsMatch[1]});`)();
const balSpecs = balance.action_specs;
assert.deepEqual(Object.keys(workerSpecs).sort(), Object.keys(balSpecs).sort(), "ACTION_SPECS keys drifted from character_balance.json");
for (const [act, bspec] of Object.entries(balSpecs)) {
  const wspec = workerSpecs[act];
  for (const k of ["min_dmg", "max_dmg", "default_dmg", "mana_delta", "mana_cost", "cooldown_s", "ranged", "pvp_range", "check_los"]) {
    assert.equal(wspec[k], bspec[k], `worker.js ACTION_SPECS.${act}.${k} drifted (${wspec[k]} != ${bspec[k]})`);
  }
  assert.deepEqual(wspec.allowed_characters, bspec.allowed_characters, `worker.js ACTION_SPECS.${act}.allowed_characters drifted`);
}

const monMatch = workerSrc.match(/const DEFAULT_MONSTERS = (\[[\s\S]*?\n\]);/);
assert.ok(monMatch, "DEFAULT_MONSTERS block must exist in worker.js");
const workerMons = Function(`"use strict"; return (${monMatch[1]});`)();
for (const m of workerMons) {
  const c = balance.characters[m.character_id];
  assert.ok(c, `Monster ${m.character_id} missing from character_balance.json`);
  assert.equal(m.hp, c.base_stats.max_hp, `worker.js DEFAULT_MONSTERS ${m.id} (${m.character_id}) HP drifted`);
}

// 2. Real behavioral unit tests on ZoneRoomDO (L2, L3, L4)
class MockSocket {
  constructor() { this.sent = []; }
  send(str) { this.sent.push(JSON.parse(str)); }
  close() {}
  lastOp(op) {
    for (let i = this.sent.length - 1; i >= 0; i--) {
      if (this.sent[i].op === op) return this.sent[i];
    }
    return null;
  }
}

const room = new ZoneRoomDO({ storage: {} }, {});
room._verifySupabaseJwt = async (tok) => {
  if (tok === "goku-tok") return { user_id: "u-goku", display_name: "Vinh", character_id: "songoku", spawn_x: 1160 };
  if (tok === "tapion-tok") return { user_id: "u-tapion", display_name: "Thái", character_id: "tapion", spawn_x: 1200 };
  return null;
};

const wsGoku = new MockSocket();
room.peers.set(wsGoku, { authenticated: false, user_id: "", display_name: "", character_id: "songoku", map_id: "rocky_plateau", zone_id: 0, zone_key: "" });
await room._handleMessage(wsGoku, JSON.stringify({ op: "auth", token: "goku-tok", map_id: "rocky_plateau", zone_id: 0 }));

const z0 = room.zones.get("rocky_plateau:0");
const pGoku = z0.players.get("u-goku");
assert.equal(pGoku.x, 1160);
assert.equal(pGoku.mana, 100);

// 2a. Internal fields must NOT leak in zone_snapshot
const snap0 = wsGoku.lastOp("zone_snapshot");
const snapGoku = snap0.entities.find((e) => e.id === "u-goku");
assert.equal(snapGoku.kame_cast_paid_ms, undefined, "kame_cast_paid_ms leaked in snapshot");
assert.equal(snapGoku.kame_hit_targets, undefined, "kame_hit_targets leaked in snapshot");
assert.equal(snapGoku.action_cd_ms, undefined, "action_cd_ms leaked in snapshot");

// 2b. Bug L4: NaN poisoning in intent and player_pve_state must not corrupt x/y/hp
await room._handleMessage(wsGoku, JSON.stringify({ op: "intent", x: "not_a_number", y: NaN, act: "walk" }));
assert.ok(Number.isFinite(pGoku.x) && Number.isFinite(pGoku.y), "NaN poisoned player coordinates!");
assert.equal(pGoku.x, 1160);
await room._handleMessage(wsGoku, JSON.stringify({ op: "player_pve_state", damage: "NaN", alive: true }));
assert.equal(pGoku.hp, 1500, "NaN poisoned player HP!");

// 2c. Bug L4: Speed clamp on intent prevents instant 5000px teleport
await room._handleMessage(wsGoku, JSON.stringify({ op: "intent", x: 6000, y: 840, act: "walk" }));
assert.ok(pGoku.x <= 1160 + 421, `Speed clamp failed: jumped to ${pGoku.x}`);

// 2d. Bug L2b: Monster range spoof via pkt.x must be rejected
const g4 = z0.monsters.get("g4");
await room._handleMessage(wsGoku, JSON.stringify({ op: "combat_action", action: "goku_light", target_kind: "monster", target_id: "g4", x: 4125, y: 945, damage: 15 }));
assert.equal(g4.hp, 1500, "Spoofed pkt.x melee attack must be rejected");

// 2e. Bug L3b: Wrong-character skill ownership (Goku casting Tapion's kentaima) must be rejected
const f1 = z0.monsters.get("f1");
await room._handleMessage(wsGoku, JSON.stringify({ op: "combat_action", action: "kentaima", target_kind: "monster", target_id: "f1", x: pGoku.x, y: pGoku.y, damage: 60 }));
assert.equal(f1.hp, 1000, "Goku must not cast Tapion's kentaima");

// 2f. Bug L3c: Kamehameha pierces 2 distinct targets once each, blocks duplicate hit on same target
pGoku.x = 3500;
await room._handleMessage(wsGoku, JSON.stringify({ op: "combat_action", action: "kamehameha_cast", target_kind: "self", target_id: "", x: 3500, y: 840 }));
assert.equal(pGoku.mana, 20);
await room._handleMessage(wsGoku, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "monster", target_id: "g4", x: 3500, y: 840, damage: 360 }));
await room._handleMessage(wsGoku, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "monster", target_id: "g4", x: 3500, y: 840, damage: 360 })); // duplicate -> blocked!
await room._handleMessage(wsGoku, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "monster", target_id: "f4", x: 3500, y: 840, damage: 360 })); // distinct pierce -> allowed!
assert.equal(g4.hp, 1140, "Kamehameha must hit g4 exactly once per cast window");
assert.equal(z0.monsters.get("f4").hp, 640, "Kamehameha must pierce distinct target f4");

// 2g. Bug L2a: Dead player cannot self-revive via player_pve_state
for (let i = 0; i < 6; i++) {
  await room._handleMessage(wsGoku, JSON.stringify({ op: "player_pve_state", damage: 250, alive: false }));
}
assert.equal(pGoku.alive, false);
await room._handleMessage(wsGoku, JSON.stringify({ op: "player_pve_state", damage: 0, hp: 1500, alive: true }));
assert.equal(pGoku.alive, false, "Dead player must NOT self-revive via player_pve_state!");

// 2h. Bug L4: teinan_riverbank & city_outskirts spawn y & bounds parity
const wsTap = new MockSocket();
room.peers.set(wsTap, { authenticated: false, user_id: "", display_name: "", character_id: "tapion", map_id: "teinan_riverbank", zone_id: 0, zone_key: "" });
await room._handleMessage(wsTap, JSON.stringify({ op: "auth", token: "tapion-tok", map_id: "teinan_riverbank", zone_id: 0 }));
const authOkTap = wsTap.lastOp("auth_ok");
assert.equal(authOkTap.spawn_y, 755, "teinan_riverbank spawn_y must match headless_zone_server.gd (755)");

await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "city_outskirts", zone_id: 0 }));
const zCity = room.zones.get("city_outskirts:0");
assert.ok(zCity, "city_outskirts:0 zone must exist");
assert.equal(zCity.monsters.size, 0, "city_outskirts demo must have 0 monsters");
const pTapCity = zCity.players.get("u-tapion");
assert.equal(pTapCity.x, -120, "city_outskirts default spawn_x must be -120");
assert.equal(pTapCity.y, 878, "city_outskirts default spawn_y must be 878");

// 2i. Peaceful Zone (capsule_city): auto-resets PK, blocks PK toggle & combat_action!
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapCity.pk_tan_sat, true, "city_outskirts allows PK toggle");
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "capsule_city", zone_id: 0 }));
const zCap = room.zones.get("capsule_city:0");
assert.ok(zCap, "capsule_city:0 zone must exist");
assert.equal(zCap.monsters.size, 0, "capsule_city must have 0 monsters");
const pTapCap = zCap.players.get("u-tapion");
assert.equal(pTapCap.x, 3312, "capsule_city default spawn_x must be 3312");
assert.equal(pTapCap.y, 889, "capsule_city default spawn_y must be 889");
assert.equal(pTapCap.pk_tan_sat, false, "Joining peaceful capsule_city MUST reset pk_tan_sat to false");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapCap.pk_tan_sat, false, "set_pk_mode(true) MUST be rejected in peaceful capsule_city");
await room._handleMessage(wsTap, JSON.stringify({ op: "intent", x: 3320, y: 889, pk_tan_sat: true, act: "walk" }));
assert.equal(pTapCap.pk_tan_sat, false, "intent pk_tan_sat=true MUST be rejected in peaceful capsule_city");

// 2j. Peaceful Zone (capsule_city_center): 0 monsters, spawn (-120, 889), blocks PK toggle!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "capsule_city_center", zone_id: 0 }));
const zCenter = room.zones.get("capsule_city_center:0");
assert.ok(zCenter, "capsule_city_center:0 zone must exist");
assert.equal(zCenter.monsters.size, 0, "capsule_city_center must have 0 monsters");
const pTapCenter = zCenter.players.get("u-tapion");
assert.equal(pTapCenter.x, -120, "capsule_city_center default spawn_x must be -120");
assert.equal(pTapCenter.y, 889, "capsule_city_center default spawn_y must be 889");
assert.equal(pTapCenter.pk_tan_sat, false, "capsule_city_center must keep pk_tan_sat=false");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapCenter.pk_tan_sat, false, "set_pk_mode(true) MUST be rejected in peaceful capsule_city_center");

// 2j2. Combat Map Demo (city_back_alley — Sau lưng thành phố, 1/2 width of West Center): 0 monsters, spawn (-120, 889), ALLOWS PK toggle!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "city_back_alley", zone_id: 0 }));
const zAlley = room.zones.get("city_back_alley:0");
assert.ok(zAlley, "city_back_alley:0 zone must exist");
assert.equal(zAlley.monsters.size, 0, "city_back_alley demo must have 0 monsters");
const pTapAlley = zAlley.players.get("u-tapion");
assert.equal(pTapAlley.x, -120, "city_back_alley default spawn_x must be -120");
assert.equal(pTapAlley.y, 889, "city_back_alley default spawn_y must be 889");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapAlley.pk_tan_sat, true, "city_back_alley is a combat map and MUST allow set_pk_mode(true)");

// 2j3. Combat Map Demo (west_junkyard — Bãi rác phía tây, 4800x2700 2-surface canal): 0 monsters, upper catwalk spawn (-80, 940), canal water floor y=2220 <= maxY=2400, ALLOWS PK toggle!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "west_junkyard", zone_id: 0 }));
const zJunk = room.zones.get("west_junkyard:0");
assert.ok(zJunk, "west_junkyard:0 zone must exist");
assert.equal(zJunk.monsters.size, 0, "west_junkyard demo must have 0 monsters");
const pTapJunk = zJunk.players.get("u-tapion");
assert.equal(pTapJunk.x, -80, "west_junkyard default spawn_x must be -80");
assert.equal(pTapJunk.y, 940, "west_junkyard default spawn_y must be 940 (upper steel catwalk)");
for (const wyStep of [1300, 1660, 2000, 2220]) {
  await room._handleMessage(wsTap, JSON.stringify({ op: "intent", x: -80, y: wyStep, act: "walk" }));
}
assert.equal(pTapJunk.y, 2220, "west_junkyard MUST accept canal bottom water wading y=2220 <= maxY=2400");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapJunk.pk_tan_sat, true, "west_junkyard is a combat map and MUST allow set_pk_mode(true)");

// 2j4. Combat Map Demo (lower_sewer — Hạ lưu cống ngầm, exact city_back_alley 3600x1350 size): 0 monsters, spawn (-100, 889), ALLOWS PK toggle!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "lower_sewer", zone_id: 0 }));
const zSewer = room.zones.get("lower_sewer:0");
assert.ok(zSewer, "lower_sewer:0 zone must exist");
assert.equal(zSewer.monsters.size, 0, "lower_sewer demo must have 0 monsters");
const pTapSewer = zSewer.players.get("u-tapion");
assert.equal(pTapSewer.x, -100, "lower_sewer default spawn_x must be -100");
assert.equal(pTapSewer.y, 889, "lower_sewer default spawn_y must be 889");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapSewer.pk_tan_sat, true, "lower_sewer is a combat map and MUST allow set_pk_mode(true)");

// 2j5. Combat Map Demo (power_substation — Trạm biến áp 5400x1900 with 500px-deep crater & Kaisa approach): 0 monsters, spawn (-100, 889), ALLOWS PK toggle & crater depth y=1389!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "power_substation", zone_id: 0 }));
const zSub = room.zones.get("power_substation:0");
assert.ok(zSub, "power_substation:0 zone must exist");
assert.equal(zSub.monsters.size, 0, "power_substation demo must have 0 monsters");
const pTapSub = zSub.players.get("u-tapion");
assert.equal(pTapSub.x, -100, "power_substation default spawn_x must be -100");
assert.equal(pTapSub.y, 889, "power_substation default spawn_y must be 889");
for (let wxStep = 160; wxStep <= 4060; wxStep += 260) {
  const tx = Math.min(4060, wxStep);
  const ty = tx >= 3560 ? Math.min(1389, 889 + Math.round((tx - 3560) * 1.0)) : 889;
  await room._handleMessage(wsTap, JSON.stringify({ op: "intent", x: tx, y: ty, act: "walk" }));
}
await room._handleMessage(wsTap, JSON.stringify({ op: "intent", x: 4060, y: 1389, act: "idle" }));
assert.equal(pTapSub.x, 4060, "power_substation MUST allow walking into 500px-radius crater center x=4060");
assert.equal(pTapSub.y, 1389, "power_substation MUST allow standing at 500px-deep crater floor y=1389 without anti-cheat clamp");
for (const [tx, ty] of [[4300, 1280], [4520, 1020], [4720, 889], [4960, 889], [5100, 889]]) {
  await room._handleMessage(wsTap, JSON.stringify({ op: "intent", x: tx, y: ty, act: "walk" }));
}
assert.equal(pTapSub.x, 5100, "power_substation MUST allow walking to Kaisa approach x=5100");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapSub.pk_tan_sat, true, "power_substation is a combat map and MUST allow set_pk_mode(true)");

// 2j6. Combat Map Demo (kaisa_town — Thị trấn Kaisa 4800x1350 Demo v2): 0 monsters, spawn (-100, 889), ALLOWS PK toggle & deep crater depth y=1072!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "kaisa_town", zone_id: 0 }));
const zKaisa = room.zones.get("kaisa_town:0");
assert.ok(zKaisa, "kaisa_town:0 zone must exist");
assert.equal(zKaisa.monsters.size, 0, "kaisa_town demo must have 0 monsters");
const pTapKaisa = zKaisa.players.get("u-tapion");
assert.equal(pTapKaisa.x, -100, "kaisa_town default spawn_x must be -100");
assert.equal(pTapKaisa.y, 889, "kaisa_town default spawn_y must be 889");
for (let kx = 160; kx <= 2180; kx += 260) {
  const tx = Math.min(2180, kx);
  const ty = tx >= 1800 ? Math.min(1072, 889 + Math.round((tx - 1800) * 0.48)) : 889;
  await room._handleMessage(wsTap, JSON.stringify({ op: "intent", x: tx, y: ty, act: "walk" }));
}
await room._handleMessage(wsTap, JSON.stringify({ op: "intent", x: 2180, y: 1072, act: "idle" }));
assert.equal(pTapKaisa.x, 2180, "kaisa_town MUST allow walking into deep central crater center x=2180");
assert.equal(pTapKaisa.y, 1072, "kaisa_town MUST allow standing inside deep crater floor y=1072 without anti-cheat clamp");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapKaisa.pk_tan_sat, true, "kaisa_town is a combat map and MUST allow set_pk_mode(true)");

// 2k. Peaceful Zone (budokai_lobby): 0 monsters, center spawn (1192, 968), blocks PK toggle!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "budokai_lobby", zone_id: 0 }));
const zLobby = room.zones.get("budokai_lobby:0");
assert.ok(zLobby, "budokai_lobby:0 zone must exist");
assert.equal(zLobby.monsters.size, 0, "budokai_lobby must have 0 monsters");
const pTapLobby = zLobby.players.get("u-tapion");
assert.equal(pTapLobby.x, 1192, "budokai_lobby default spawn_x must be 1192 (center entrance)");
assert.equal(pTapLobby.y, 968, "budokai_lobby default spawn_y must be 968 (Owner black line)");
assert.equal(pTapLobby.pk_tan_sat, false, "budokai_lobby must keep pk_tan_sat=false");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapLobby.pk_tan_sat, false, "set_pk_mode(true) MUST be rejected in peaceful budokai_lobby");

// 2l. Peaceful-by-default budokai_arena: blocks PK toggle until Tournament 10s countdown unlocks fighting!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "budokai_arena", zone_id: 0 }));
const zArena = room.zones.get("budokai_arena:0");
assert.ok(zArena, "budokai_arena:0 zone must exist");
assert.equal(zArena.monsters.size, 0, "budokai_arena must have 0 monsters");
const pTapArena = zArena.players.get("u-tapion");
assert.equal(pTapArena.x, 920, "budokai_arena default spawn_x must be 920");
assert.equal(pTapArena.y, 856, "budokai_arena default spawn_y must be 856 (Owner black line raised ring)");
await room._handleMessage(wsTap, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(pTapArena.pk_tan_sat, false, "budokai_arena MUST remain peaceful before tournament 10s countdown finishes");

// 2m. Full 2-player Budokai Tournament Online Flow: both check in at budokai_lobby -> auto match into budokai_arena
//     -> locked peaceful during 10s countdown -> unlock fighting after 10s -> KO auto-returns loser to budokai_lobby!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "budokai_lobby", zone_id: 0 }));
await room._handleMessage(wsGoku, JSON.stringify({ op: "join_zone", map_id: "budokai_lobby", zone_id: 0 }));
await room._handleMessage(wsTap, JSON.stringify({ op: "budokai_checkin" }));
await room._handleMessage(wsGoku, JSON.stringify({ op: "budokai_checkin" }));
assert.ok(room.budokaiMatch && room.budokaiMatch.phase === "arena_countdown_10s", "Both checked-in fighters must auto-enter budokai_arena countdown_10s");
const zArenaLive = room.zones.get("budokai_arena:0");
assert.equal(zArenaLive.budokai_fight_unlocked, false, "Combat MUST stay locked during 10s arena ready countdown");
assert.ok(zArenaLive.players.has("u-tapion") && zArenaLive.players.has("u-goku"), "Both fighters must be moved onto budokai_arena");
// Force countdown expiry -> unlock fighting!
room.budokaiMatch.unlock_at = Date.now() - 50;
room._stepBudokaiTournament();
assert.equal(room.budokaiMatch.phase, "fighting", "Arena must unlock to fighting after 10s countdown");
assert.equal(zArenaLive.budokai_fight_unlocked, true, "budokai_fight_unlocked must be true during fighting");
// Deal lethal blow from Goku to Tapion -> BOTH Tapion (KO) and Goku (Winner awaiting next round) auto-returned to budokai_lobby & arena re-locked Peaceful!
const pTapMatch = zArenaLive.players.get("u-tapion");
const pGokuMatch = zArenaLive.players.get("u-goku");
pTapMatch.x = 1000; pGokuMatch.x = 920; pTapMatch.hp = 50;
await room._handleMessage(wsGoku, JSON.stringify({ op: "combat_action", action: "goku_heavy", target_id: "u-tapion", target_kind: "player" }));
assert.equal(zArenaLive.budokai_fight_unlocked, false, "Arena MUST re-lock Peaceful immediately upon KO");
assert.equal(room.budokaiMatch, null, "budokaiMatch must conclude upon KO");
assert.ok(room.zones.get("budokai_lobby:0").players.has("u-tapion"), "Defeated fighter MUST be auto-returned to budokai_lobby");
assert.ok(room.zones.get("budokai_lobby:0").players.has("u-goku"), "Winning fighter MUST ALSO be auto-returned to budokai_lobby to await next match");
assert.equal(wsGoku.lastOp("budokai_return_lobby").keep_registered, true, "Winner return_lobby MUST keep_registered=true for next match");
assert.equal(wsTap.lastOp("budokai_return_lobby").keep_registered, false, "Defeated return_lobby MUST clear keep_registered=false");
assert.equal(room.zones.has("budokai_arena:0"), false, "Empty budokai_arena:0 MUST hibernate immediately after both fighters return to lobby");

// 2n. Zoning (20/zone cap, Idle Zone Hibernation, non-zoned cell_arena), Live Bracket & Budokai 10+10=20 Spectator Sharding!
// Empty intermediate zones visited earlier must already have hibernated (evicted from room.zones -> 0 idle CPU!)
assert.equal(room.zones.has("city_outskirts:0"), false, "Empty city_outskirts:0 MUST hibernate (evicted when empty)");
assert.equal(room.zones.has("capsule_city:0"), false, "Empty capsule_city:0 MUST hibernate (evicted when empty)");
assert.equal(room.zones.has("capsule_city_center:0"), false, "Empty capsule_city_center:0 MUST hibernate (evicted when empty)");
assert.equal(room.zones.has("city_back_alley:0"), false, "Empty city_back_alley:0 MUST hibernate (evicted when empty)");
assert.equal(room.zones.has("west_junkyard:0"), false, "Empty west_junkyard:0 MUST hibernate (evicted when empty)");
assert.equal(room.zones.has("lower_sewer:0"), false, "Empty lower_sewer:0 MUST hibernate (evicted when empty)");
assert.equal(room.zones.has("power_substation:0"), false, "Empty power_substation:0 MUST hibernate (evicted when empty)");
assert.equal(room.zones.has("kaisa_town:0"), false, "Empty kaisa_town:0 MUST hibernate (evicted when empty)");

// Live bracket must reflect Vinh's QF1 victory!
await room._handleMessage(wsTap, JSON.stringify({ op: "budokai_get_bracket" }));
const brkMsg = wsTap.lastOp("budokai_bracket");
assert.ok(brkMsg && brkMsg.bracket, "budokai_get_bracket must return live bracket");
assert.equal(brkMsg.bracket.quarterfinals[0].winner, "Vinh", "QF1 winner must update live to Vinh");
assert.equal(brkMsg.bracket.semifinals[0].p1, "Vinh", "SF1 p1 must advance live to Vinh");

// Non-zoned map (`cell_arena`): requesting zone 5 MUST pin to zone 0!
await room._handleMessage(wsTap, JSON.stringify({ op: "join_zone", map_id: "cell_arena", zone_id: 5 }));
const cellJoined = wsTap.lastOp("zone_joined");
assert.equal(cellJoined.map_id, "cell_arena");
assert.equal(cellJoined.zone_id, 0, "Non-zoned cell_arena MUST stay on zone 0");

// 20-player zone overflow + 10+10=20 Budokai Spectator Balcony Sharding!
const specRoom = new ZoneRoomDO({ storage: {} }, {});
specRoom._verifySupabaseJwt = async (tok) => ({
  user_id: `u-${tok}`,
  display_name: `Spec_${tok}`,
  character_id: "songoku",
  spawn_x: 1192,
});
const specSockets = [];
for (let i = 0; i < 21; i++) {
  const s = new MockSocket();
  specRoom.peers.set(s, { authenticated: false, user_id: "", display_name: "", character_id: "songoku", map_id: "budokai_lobby", zone_id: 0, zone_key: "" });
  await specRoom._handleMessage(s, JSON.stringify({ op: "auth", token: `s${i}`, map_id: "budokai_lobby", zone_id: 0 }));
  specSockets.push(s);
}
// 20th player sits in budokai_lobby:0, 21st player MUST overflow to budokai_lobby:1!
assert.equal(specSockets[19].lastOp("auth_ok").zone_id, 0, "20th player fits in zone 0 (cap=20)");
assert.equal(specSockets[20].lastOp("auth_ok").zone_id, 1, "21st player MUST auto-overflow to zone 1 (cap=20)");
assert.equal(specRoom.zones.get("budokai_lobby:0").players.size, 20);
assert.equal(specRoom.zones.get("budokai_lobby:1").players.size, 1);

// Move all 21 into Budokai Spectator Mode: 0..9 -> Zone 0 Left, 10..19 -> Zone 0 Right, 20 -> Zone 1 Left!
for (let i = 0; i < 21; i++) {
  await specRoom._handleMessage(specSockets[i], JSON.stringify({ op: "budokai_spectate" }));
}
assert.equal(specSockets[0].lastOp("budokai_spectate_ok").side, "left");
assert.equal(specSockets[0].lastOp("budokai_spectate_ok").zone_id, 0);
assert.equal(specSockets[9].lastOp("budokai_spectate_ok").side, "left");
assert.equal(specSockets[9].lastOp("budokai_spectate_ok").zone_id, 0);
assert.equal(specSockets[10].lastOp("budokai_spectate_ok").side, "right");
assert.equal(specSockets[10].lastOp("budokai_spectate_ok").zone_id, 0);
assert.equal(specSockets[19].lastOp("budokai_spectate_ok").side, "right");
assert.equal(specSockets[19].lastOp("budokai_spectate_ok").zone_id, 0);
assert.equal(specSockets[20].lastOp("budokai_spectate_ok").side, "left");
assert.equal(specSockets[20].lastOp("budokai_spectate_ok").zone_id, 1, "21st spectator MUST roll to Spectator Zone 1 (10+10=20/zone)");
// Lobby zones are now completely empty -> MUST hibernate immediately!
assert.equal(specRoom.zones.has("budokai_lobby:0"), false, "Empty budokai_lobby:0 MUST hibernate");
assert.equal(specRoom.zones.has("budokai_lobby:1"), false, "Empty budokai_lobby:1 MUST hibernate");
// Spectator intent walk clamping & peaceful lock: trying to jump/fly out of balcony [484..902], y=506 MUST clamp strictly inside!
await specRoom._handleMessage(specSockets[0], JSON.stringify({ op: "intent", x: 1200, y: 856, act: "fly" }));
const sp0 = specRoom.zones.get("budokai_arena:0").players.get("u-s0");
assert.equal(sp0.x, 902, "Left spectator MUST clamp x <= 902");
assert.equal(sp0.y, 506, "Spectator MUST remain pinned to balcony floor y=506 (no flying)");
assert.equal(sp0.act, "idle", "Spectator MUST only allow idle/walk (fly rejected)");

// 2o. Regression tests for v0.29.0 Audit Plan A fixes (C1, H1, H2, H3, H6, H8):
// H3: player_pve_state MUST NOT allow arbitrary self-KO (dmg=0.1, alive=false) or damage in peaceful / 0-monster / spectator zones
const guardRoom = new ZoneRoomDO({ storage: {} }, {});
guardRoom._verifySupabaseJwt = async (tok) => ({
  user_id: `u-${tok}`,
  display_name: tok,
  character_id: tok === "tap2" ? "tapion" : "songoku",
  spawn_x: 560,
});
const wsA = new MockSocket();
const wsB = new MockSocket();
guardRoom.peers.set(wsA, { authenticated: false, user_id: "", display_name: "", character_id: "songoku", map_id: "rocky_plateau", zone_id: 0, zone_key: "" });
guardRoom.peers.set(wsB, { authenticated: false, user_id: "", display_name: "", character_id: "tapion", map_id: "rocky_plateau", zone_id: 0, zone_key: "" });
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "auth", token: "goku2", map_id: "rocky_plateau", zone_id: 0 }));
await guardRoom._handleMessage(wsB, JSON.stringify({ op: "auth", token: "tap2", map_id: "rocky_plateau", zone_id: 0 }));
const pA0 = guardRoom.zones.get("rocky_plateau:0").players.get("u-goku2");
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "player_pve_state", damage: 0.1, alive: false }));
assert.equal(pA0.alive, true, "H3: small PvE dmg with alive=false MUST NOT self-KO from high HP");
assert.ok(pA0.hp > 1499, "H3: HP should only deduct 0.1");

// H6 + H8: Portal spawn_x/spawn_y on join_zone + minY=-140 on power_substation (beam_tower3_arm y=22 & sky flight)
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "join_zone", map_id: "power_substation", zone_id: 0, spawn_x: 4960, spawn_y: 889, facing_left: true }));
const pSubA = guardRoom.zones.get("power_substation:0").players.get("u-goku2");
assert.equal(pSubA.x, 4960, "H6: join_zone portal spawn_x=4960 must land directly without default_spawn rubber-band");
assert.equal(pSubA.y, 889, "H6: join_zone portal spawn_y=889 must land directly");
assert.equal(pSubA.facing_left, true, "H6: join_zone facing_left must be preserved");
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "player_pve_state", damage: 250, alive: false }));
assert.equal(pSubA.hp, pA0.hp, "H3: player_pve_state MUST be rejected on 0-monster maps");
pSubA.x = 2800; pSubA.y = 200;
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "intent", x: 2800, y: 22, act: "idle" }));
assert.equal(pSubA.y, 22, "H8: power_substation beam_tower3_arm y=22 MUST NOT clip to 40");
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "intent", x: 2800, y: -120, act: "fly" }));
assert.equal(pSubA.y, -120, "H8: power_substation sky flight y=-120 MUST NOT clip to 40");

// H1: Cloudflare Worker DO LOS MUST block ranged PvP skills through kaisa_town Building #1 solid_polygon!
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "join_zone", map_id: "kaisa_town", zone_id: 0, spawn_x: 700, spawn_y: 889 }));
await guardRoom._handleMessage(wsB, JSON.stringify({ op: "join_zone", map_id: "kaisa_town", zone_id: 0, spawn_x: 1560, spawn_y: 889 }));
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "combat_action", action: "kamehameha_cast", target_kind: "self", target_id: "" }));
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-tap2" }));
const pKaisaB = guardRoom.zones.get("kaisa_town:0").players.get("u-tap2");
assert.equal(pKaisaB.hp, 1500, "H1: Kamehameha through kaisa_bldg1_solid_box MUST be blocked by Worker DO LOS!");
// Move above roof clear LOS (y=300) -> MUST hit!
const pKaisaA = guardRoom.zones.get("kaisa_town:0").players.get("u-goku2");
pKaisaA.y = 300; pKaisaB.y = 300;
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-tap2" }));
assert.equal(pKaisaB.hp, 1140, "H1: Kamehameha in open air above Building #1 MUST hit cleanly!");

// C1: Budokai fighting-phase disconnect MUST award walkover win, clear budokaiMatch & hibernate budokai_arena:0!
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "join_zone", map_id: "budokai_lobby", zone_id: 0 }));
await guardRoom._handleMessage(wsB, JSON.stringify({ op: "join_zone", map_id: "budokai_lobby", zone_id: 0 }));
await guardRoom._handleMessage(wsA, JSON.stringify({ op: "budokai_checkin" }));
await guardRoom._handleMessage(wsB, JSON.stringify({ op: "budokai_checkin" }));
guardRoom.budokaiMatch.unlock_at = Date.now() - 50;
guardRoom._stepBudokaiTournament();
assert.equal(guardRoom.budokaiMatch.phase, "fighting");
guardRoom._removePeer(wsB); // Fighter B disconnects mid-fight!
assert.equal(guardRoom.budokaiMatch, null, "C1: Disconnect during fighting MUST clear budokaiMatch (no permanent soft-lock!)");
assert.equal(guardRoom.zones.has("budokai_arena:0"), false, "C1: Empty budokai_arena:0 MUST hibernate immediately after disconnect forfeit");
assert.ok(guardRoom.zones.get("budokai_lobby:0").players.has("u-goku2"), "C1: Remaining fighter MUST return to budokai_lobby with walkover win");
assert.equal(wsA.lastOp("budokai_return_lobby").won, true);

// H2: Hard 20-player cap on non-zoned cell_arena (21st player rejected with zone_full!)
const capRoom = new ZoneRoomDO({ storage: {} }, {});
capRoom._verifySupabaseJwt = async (tok) => ({ user_id: `u-${tok}`, display_name: tok, character_id: "songoku", spawn_x: 1200 });
for (let i = 0; i < 20; i++) {
  const s = new MockSocket();
  capRoom.peers.set(s, { authenticated: false, user_id: "", display_name: "", character_id: "songoku", map_id: "cell_arena", zone_id: 0, zone_key: "" });
  await capRoom._handleMessage(s, JSON.stringify({ op: "auth", token: `c${i}`, map_id: "cell_arena", zone_id: 0 }));
  assert.ok(s.lastOp("auth_ok"), `H2: Player ${i} must enter cell_arena`);
}
const s21 = new MockSocket();
capRoom.peers.set(s21, { authenticated: false, user_id: "", display_name: "", character_id: "songoku", map_id: "cell_arena", zone_id: 0, zone_key: "" });
await capRoom._handleMessage(s21, JSON.stringify({ op: "auth", token: "c20", map_id: "cell_arena", zone_id: 0 }));
assert.equal(s21.lastOp("auth_error")?.reason, "zone_full", "H2: 21st player on non-zoned cell_arena MUST be rejected with zone_full");

// 2p. Batch 2 regressions: H4 (multi-target same-frame AoE), H5 (barrier/recover_heal), M1 (dead cross-map revive), M2 (Budokai lethal combat_event before lobby move)
const b2Room = new ZoneRoomDO({ storage: {} }, {});
b2Room._verifySupabaseJwt = async (tok) => {
  if (tok === "g1") return { user_id: "u-g1", display_name: "Goku1", character_id: "songoku", spawn_x: 1200 };
  if (tok === "t1") return { user_id: "u-t1", display_name: "Tap1", character_id: "tapion", spawn_x: 1240 };
  if (tok === "t2") return { user_id: "u-t2", display_name: "Tap2", character_id: "tapion", spawn_x: 1260 };
  return null;
};
const b2G = new MockSocket(), b2T1 = new MockSocket(), b2T2 = new MockSocket();
for (const [sock, tok] of [[b2G, "g1"], [b2T1, "t1"], [b2T2, "t2"]]) {
  b2Room.peers.set(sock, { authenticated: false, user_id: "", display_name: "", character_id: "songoku", map_id: "cell_arena", zone_id: 0, zone_key: "" });
  await b2Room._handleMessage(sock, JSON.stringify({ op: "auth", token: tok, map_id: "cell_arena", zone_id: 0 }));
}
await b2Room._handleMessage(b2G, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
const b2Z = b2Room.zones.get("cell_arena:0");
const b2P1 = b2Z.players.get("u-t1");
const b2P2 = b2Z.players.get("u-t2");
// H4: Same-millisecond flurry_kick hits BOTH u-t1 AND u-t2, while immediate spam on u-t1 is blocked!
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "flurry_kick", target_kind: "player", target_id: "u-t1" }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "flurry_kick", target_kind: "player", target_id: "u-t2" }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "flurry_kick", target_kind: "player", target_id: "u-t1" }));
assert.equal(b2P1.hp, 1470, "H4: flurry_kick MUST hit target 1 once (1500->1470) and block <50ms spam on same target");
assert.equal(b2P2.hp, 1470, "H4: flurry_kick MUST also hit target 2 in the exact same millisecond (1500->1470)!");

// H5: defense_state barrier blocks PvP damage; turning barrier OFF restores damage; recover_heal heals within anti-cheat cap!
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "defense_state", barrier_active: true, invuln_active: false }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "goku_heavy", target_kind: "player", target_id: "u-t1" }));
assert.equal(b2P1.hp, 1470, "H5: Active server-authoritative barrier MUST block incoming PvP damage");
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "defense_state", barrier_active: false, invuln_active: false }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "goku_heavy", target_kind: "player", target_id: "u-t1" }));
assert.equal(b2P1.hp, 1420, "H5: Disabling barrier MUST immediately allow incoming PvP damage (1470->1420)");
b2P1.hp = 1000;
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "recover_heal", amount: 52.5 }));
assert.ok(Math.abs(b2P1.hp - 1052.5) < 0.01, "H5: Legitimate recover_heal tick (+52.5) MUST sync to server HP");
for (let k = 0; k < 10; k++) {
  await b2Room._handleMessage(b2T1, JSON.stringify({ op: "recover_heal", amount: 120 }));
}
assert.ok(b2P1.hp <= 1140, `H5: Rapid spam recover_heal burst MUST be rate-capped by server (got hp=${b2P1.hp})`);

// M1: Dead player switching maps via join_zone MUST revive cleanly at full HP!
b2P2.alive = false; b2P2.hp = 0; b2P2.respawn_at = Date.now() + 3000;
await b2Room._handleMessage(b2T2, JSON.stringify({ op: "join_zone", map_id: "capsule_city", zone_id: 0 }));
const revivedP2 = b2Room.zones.get("capsule_city:0").players.get("u-t2");
assert.equal(revivedP2.alive, true, "M1: Cross-map join_zone while dead MUST revive player");
assert.equal(revivedP2.hp, 1500, "M1: Cross-map revive MUST restore full max HP");
assert.equal(revivedP2.respawn_at, 0, "M1: Cross-map revive MUST clear respawn_at");

// M2: Budokai lethal KO MUST deliver combat_event to BOTH winner and loser BEFORE relocating to budokai_lobby!
await b2Room._handleMessage(b2G, JSON.stringify({ op: "join_zone", map_id: "budokai_lobby", zone_id: 0 }));
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "join_zone", map_id: "budokai_lobby", zone_id: 0 }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "budokai_checkin" }));
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "budokai_checkin" }));
b2Room.budokaiMatch.unlock_at = Date.now() - 50;
b2Room._stepBudokaiTournament();
const arenaZ2 = b2Room.zones.get("budokai_arena:0");
arenaZ2.players.get("u-g1").x = 1100;
arenaZ2.players.get("u-t1").x = 1160;
arenaZ2.players.get("u-t1").hp = 40;
b2G.sent.length = 0; b2T1.sent.length = 0;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "goku_heavy", target_kind: "player", target_id: "u-t1" }));
const gKoIdx = b2G.sent.findIndex((m) => m.op === "combat_event" && m.target_alive === false);
const gEndIdx = b2G.sent.findIndex((m) => m.op === "budokai_match_end");
const tKoIdx = b2T1.sent.findIndex((m) => m.op === "combat_event" && m.target_alive === false);
const tEndIdx = b2T1.sent.findIndex((m) => m.op === "budokai_match_end");
assert.ok(gKoIdx >= 0 && gEndIdx > gKoIdx, `M2: Winner MUST receive lethal combat_event BEFORE budokai_match_end (ko=${gKoIdx}, end=${gEndIdx})`);
assert.ok(tKoIdx >= 0 && tEndIdx > tKoIdx, `M2: Loser MUST receive lethal combat_event BEFORE budokai_match_end (ko=${tKoIdx}, end=${tEndIdx})`);
assert.equal(b2Room.zones.has("budokai_arena:0"), false, "M2: Empty budokai_arena:0 MUST hibernate immediately after KO finish");

// 2q. Map #15 (west_kaisa_town — Phía tây thị trấn Kaisa 5760x1350 Official v0.30.0): 20 zones x 20 cap, 0 monsters, spawn (-140, 830), maxX=5496, minY=-140, LOS blocked through wk_bldg1_horiz_block!
await b2Room._handleMessage(b2G, JSON.stringify({ op: "join_zone", map_id: "west_kaisa_town", zone_id: 0 }));
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "join_zone", map_id: "west_kaisa_town", zone_id: 0 }));
const wkZ = b2Room.zones.get("west_kaisa_town:0");
assert.ok(wkZ && wkZ.monsters.size === 0, "2q: west_kaisa_town must have 0 native monsters");
const wkG = wkZ.players.get("u-g1");
const wkT = wkZ.players.get("u-t1");
assert.equal(wkG.x, -140, "2q: west_kaisa_town default spawn_x must be -140");
assert.equal(wkG.y, 830, "2q: west_kaisa_town default spawn_y must be 830");
wkG.x = 280; wkG.y = 780; wkG.mana = 100; wkG.action_cd_ms = {}; wkG.kame_cast_paid_ms = 0; wkG.kame_hit_targets = new Set();
wkT.x = 1040; wkT.y = 780; wkT.hp = 1500; wkT.alive = true; wkT.barrier_until_ms = 0; wkT.invuln_until_ms = 0;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha_cast", target_kind: "self", target_id: "" }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-t1" }));
assert.equal(wkT.hp, 1500, "2q: Kamehameha through wk_bldg1_horiz_block solid_polygon MUST be blocked by Worker DO LOS!");
wkG.y = 600; wkT.y = 600;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-t1" }));
assert.equal(wkT.hp, 1140, "2q: Kamehameha in open air above wk_bldg1_horiz_block MUST hit cleanly!");

// 2r. Map #16 (black_beach — Bờ biển đen 4320x1350 Demo v1): 20 zones x 20 cap, 0 monsters, spawn (-140, 889), LOS blocked through bb_rock2_mid_reef, and real 10% TRƯỢT (MISS) accuracy debuff!
await b2Room._handleMessage(b2G, JSON.stringify({ op: "join_zone", map_id: "black_beach", zone_id: 0 }));
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "join_zone", map_id: "black_beach", zone_id: 0 }));
const bbZ = b2Room.zones.get("black_beach:0");
assert.ok(bbZ && bbZ.monsters.size === 0, "2r: black_beach must have 0 native monsters");
const bbG = bbZ.players.get("u-g1");
const bbT = bbZ.players.get("u-t1");
assert.equal(bbG.x, -140, "2r: black_beach default spawn_x must be -140");
assert.equal(bbG.y, 889, "2r: black_beach default spawn_y must be 889");
bbG.x = 2280; bbG.y = 760; bbG.mana = 100; bbG.action_cd_ms = {}; bbG.kame_cast_paid_ms = 0; bbG.kame_hit_targets = new Set();
bbT.x = 2620; bbT.y = 760; bbT.hp = 1500; bbT.alive = true; bbT.barrier_until_ms = 0; bbT.invuln_until_ms = 0;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha_cast", target_kind: "self", target_id: "" }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-t1" }));
assert.equal(bbT.hp, 1500, "2r: Kamehameha through bb_rock2_mid_reef solid_polygon MUST be blocked by Worker DO LOS!");
// Test real 10% accuracy debuff (roll=0.95 -> TRƯỢT / missed:true, 0 damage; roll=0.25 -> full damage!)
bbG.x = 2280; bbT.x = 2360; bbG.y = 500; bbT.y = 500; bbG.action_cd_ms = {}; bbG.kame_cast_paid_ms = 0; bbG.kame_hit_targets = new Set(); bbG.mana = 100;
b2G.sent.length = 0; b2T1.sent.length = 0;
b2Room._testAccuracyRoll = 0.95;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "attack_light", target_kind: "player", target_id: "u-t1" }));
assert.equal(bbT.hp, 1500, "2r: 10% accuracy debuff miss (roll=0.95) MUST deal 0 damage!");
assert.ok(b2G.sent.some((m) => m.op === "combat_event" && m.missed === true && m.damage === 0), "2r: Worker DO MUST broadcast combat_event with missed=true & damage=0!");
b2Room._testAccuracyRoll = 0.25;
bbG.action_cd_ms = {};
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "attack_light", target_kind: "player", target_id: "u-t1" }));
assert.ok(bbT.hp < 1500, "2r: Accuracy hit (roll=0.25 < 0.90) MUST deal damage cleanly!");
b2Room._testAccuracyRoll = -1;

// 2s. Map #17 (bungel_city — Thành phố Bungel 6912x1350 Official v0.32.0): 20 zones x 20 cap, 0 monsters, far-left manhole spawn (-70, 955), 0 accuracy debuff (pure visual fog wave + inverse wind trash), LOS blocked through bg_bldg4_fallen_sphere!
await b2Room._handleMessage(b2G, JSON.stringify({ op: "join_zone", map_id: "bungel_city", zone_id: 0 }));
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "join_zone", map_id: "bungel_city", zone_id: 0 }));
const bgZ = b2Room.zones.get("bungel_city:0");
assert.ok(bgZ && bgZ.monsters.size === 0, "2s: bungel_city must have 0 native monsters");
const bgG = bgZ.players.get("u-g1");
const bgT = bgZ.players.get("u-t1");
assert.equal(bgG.x, -70, "2s: bungel_city default spawn_x must be -70 (far-left manhole)");
assert.equal(bgG.y, 955, "2s: bungel_city default spawn_y must be 955");
bgG.x = 3500; bgG.y = 740; bgG.mana = 100; bgG.action_cd_ms = {}; bgG.kame_cast_paid_ms = 0; bgG.kame_hit_targets = new Set();
bgT.x = 4300; bgT.y = 740; bgT.hp = 1500; bgT.alive = true; bgT.barrier_until_ms = 0; bgT.invuln_until_ms = 0;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha_cast", target_kind: "self", target_id: "" }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-t1" }));
assert.equal(bgT.hp, 1500, "2s: Kamehameha through bg_bldg4_fallen_sphere solid_polygon MUST be blocked by Worker DO LOS!");
bgG.y = 420; bgT.y = 420;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-t1" }));
assert.equal(bgT.hp, 1140, "2s: Kamehameha in open air above bg_bldg4_fallen_sphere MUST hit cleanly (0 accuracy debuff)!");

// 2t. Map #18 (teinan_back — Sau lưng núi Teinan 4950x1350 v0.33.0 official): 20 zones x 20 cap, 0 monsters, right-entry spawn (4560, 840), standalone 8-leg open-ramp Frieza Spaceship FULL SOLID Tile Box blocks LOS & hits cleanly above dome!
await b2Room._handleMessage(b2G, JSON.stringify({ op: "join_zone", map_id: "teinan_back", zone_id: 0 }));
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "join_zone", map_id: "teinan_back", zone_id: 0 }));
const tbZ = b2Room.zones.get("teinan_back:0");
assert.ok(tbZ && tbZ.monsters.size === 0, "2t: teinan_back must have 0 native monsters");
const tbG = tbZ.players.get("u-g1");
const tbT = tbZ.players.get("u-t1");
assert.equal(tbG.x, 4560, "2t: teinan_back default spawn_x must be 4560 (right mountain entry)");
assert.equal(tbG.y, 840, "2t: teinan_back default spawn_y must be 840");
tbG.x = 880; tbG.y = 660; tbG.mana = 100; tbG.action_cd_ms = {}; tbG.kame_cast_paid_ms = 0; tbG.kame_hit_targets = new Set();
tbT.x = -160; tbT.y = 660; tbT.hp = 1500; tbT.alive = true; tbT.barrier_until_ms = 0; tbT.invuln_until_ms = 0;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha_cast", target_kind: "self", target_id: "" }));
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-t1" }));
assert.equal(tbT.hp, 1500, "2t: Kamehameha through standalone 8-leg Frieza Spaceship solid Tile Box MUST be blocked by Worker DO LOS!");
tbG.y = 310; tbT.y = 310;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "combat_action", action: "kamehameha", target_kind: "player", target_id: "u-t1" }));
assert.equal(tbT.hp, 1140, "2t: Kamehameha in open air above Frieza Spaceship dome MUST hit cleanly!");

// 2u. Map #19 (kirin_field — Cánh đồng Kirin 3600x3520 Demo v1): SOLO PERSONAL INSTANCE (zoned=false, personalInstance=true, 1 player per private instance!), peaceful_zone=true (PK/skills locked by default), far-left spawn (-70, 878), minY=-2220 for 2700px Korin Tower flight, and immediate idle hibernation on leave!
await b2Room._handleMessage(b2G, JSON.stringify({ op: "join_zone", map_id: "kirin_field", zone_id: 0 }));
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "join_zone", map_id: "kirin_field", zone_id: 0 }));
const kfGZone = b2Room.zones.get("kirin_field:solo:u-g1");
const kfTZone = b2Room.zones.get("kirin_field:solo:u-t1");
assert.ok(kfGZone && kfTZone && kfGZone !== kfTZone, "2u: Two users joining kirin_field MUST be placed in TWO separate personal instances!");
assert.equal(kfGZone.players.size, 1, "2u: Goku personal kirin_field instance must contain ONLY Goku");
assert.equal(kfTZone.players.size, 1, "2u: Tapion personal kirin_field instance must contain ONLY Tapion");
assert.equal(kfGZone.monsters.size, 0, "2u: kirin_field must have 0 native monsters");
const kfG = kfGZone.players.get("u-g1");
assert.equal(kfG.x, 40, "2u: kirin_field default spawn_x must be 40 (below-floor on-map link)");
assert.equal(kfG.y, 878, "2u: kirin_field default spawn_y must be 878");
assert.equal(kfG.pk_tan_sat, false, "2u: Joining peaceful kirin_field MUST reset pk_tan_sat=false");
await b2Room._handleMessage(b2G, JSON.stringify({ op: "set_pk_mode", pk_tan_sat: true }));
assert.equal(kfG.pk_tan_sat, false, "2u: set_pk_mode(true) MUST be blocked on peaceful kirin_field");
// Verify Goku can fly all the way up the +20% taller tower & upper sky pillar to `Cung điện Thiên Đàn` (y=-2720, minY=-2780)!
kfG.x = 2340; kfG.y = -2550;
await b2Room._handleMessage(b2G, JSON.stringify({ op: "intent", x: 2340, y: -2720, act: "fly" }));
assert.ok(kfG.y <= -2700, `2u: kirin_field must allow upper sky pillar flight to Cung điện Thiên Đàn (got y=${kfG.y})`);
// Leaving kirin_field MUST immediately hibernate each user's solo personal instance (0 CPU/RAM)!
await b2Room._handleMessage(b2G, JSON.stringify({ op: "join_zone", map_id: "city_outskirts", zone_id: 0 }));
assert.equal(b2Room.zones.has("kirin_field:solo:u-g1"), false, "2u: Goku's personal kirin_field instance MUST hibernate immediately when Goku leaves!");
assert.equal(b2Room.zones.has("kirin_field:solo:u-t1"), true, "2u: Tapion's separate personal kirin_field instance MUST remain active until Tapion leaves!");
await b2Room._handleMessage(b2T1, JSON.stringify({ op: "join_zone", map_id: "city_outskirts", zone_id: 0 }));
assert.equal(b2Room.zones.has("kirin_field:solo:u-t1"), false, "2u: Tapion's personal kirin_field instance MUST hibernate immediately when Tapion leaves!");

console.log("[OK] Cloudflare worker.js ZoneRoomDO SSOT parity, 20-player zoning, solo personal instance, hibernation, Budokai Bracket & 10+10 Spectator tests PASSED!");
