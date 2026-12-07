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
  assert.equal(wm.defY, rm.default_ground_y, `worker.js WORLD_MAP_REGISTRY.${mid}.defY drifted`);
  assert.equal(wm.maxY, rm.max_ground_y, `worker.js WORLD_MAP_REGISTRY.${mid}.maxY drifted`);
  assert.equal(wm.monstersEnabled, rm.monsters_enabled, `worker.js WORLD_MAP_REGISTRY.${mid}.monstersEnabled drifted`);
  assert.equal(wm.zoned, rm.zoned, `worker.js WORLD_MAP_REGISTRY.${mid}.zoned drifted`);
  assert.equal(wm.zoneCount, rm.zone_count, `worker.js WORLD_MAP_REGISTRY.${mid}.zoneCount drifted`);
  assert.equal(wm.maxPlayersPerZone, rm.max_players_per_zone, `worker.js WORLD_MAP_REGISTRY.${mid}.maxPlayersPerZone drifted`);
  assert.equal(wm.idleZoneHibernation, rm.idle_zone_hibernation, `worker.js WORLD_MAP_REGISTRY.${mid}.idleZoneHibernation drifted`);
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

console.log("[OK] Cloudflare worker.js ZoneRoomDO SSOT parity, 20-player zoning, hibernation, Budokai Bracket & 10+10 Spectator tests PASSED!");
