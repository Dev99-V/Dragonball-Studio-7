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

console.log("[OK] Cloudflare worker.js ZoneRoomDO SSOT parity & anti-cheat tests PASSED!");
