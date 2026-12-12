/**
 * DR7-Studio Alpha Staging Worker (Cloudflare Workers Free + Private R2 Bucket + Free SQLite Durable Object Relay).
 * - Serves all large artifacts (>25 MiB APK, IPA, WASM, PCK) from R2 via manifest.json.
 * - Authenticates alpha test admin users (vinhadmin -> Vinh, thaiadmin -> Thái) against real Supabase Auth.
 * - /ws routes to GODOT_WS_ORIGIN (real Godot 4.7.2 Headless Server) when configured, otherwise uses
 *   ZoneRoomDO (transparently labeled "cloudflare_do_staging_relay" in /api/health) so Vinh & Thái can
 *   test real-time 2-Drum multiplayer (PvP + PvE + zone switch) over Internet at 0d immediately.
 */

const DEFAULT_HERO_CID = "songoku";
const PLAYER_MAX_HP = 1500;
const PLAYER_MAX_MANA = 100;
const DEFAULT_MAX_PLAYERS_PER_ZONE = 20;
const BUDOKAI_SPECTATOR_SIDE_CAP = 10;
const BUDOKAI_SPECTATOR_ZONE_CAP = 20;
// Live staging heroes: legacy Supabase user_metadata "drum" auto-upgrades to "songoku" (matches ArenaSandbox.gd).
const ALLOWED_HERO_CIDS = new Set(["songoku", "tapion"]);

function normalizeHeroCharacterId(raw) {
  const s = String(raw || "").trim();
  if (!s || s === "drum" || s === "songoku_hero_demo") return DEFAULT_HERO_CID;
  if (s === "tapion_demo") return "tapion";
  return ALLOWED_HERO_CIDS.has(s) ? s : DEFAULT_HERO_CID;
}

function finiteNum(val, fallback) {
  if (val === null || val === undefined || val === "") return fallback;
  const n = Number(val);
  return Number.isFinite(n) ? n : fallback;
}

const WORLD_MAP_REGISTRY = {
  teinan_back: { minX: -216, maxX: 4686, defX: 4560, defY: 840, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  rocky_plateau: { minX: -216, maxX: 6336, defX: 560, defY: 840, minY: 60, maxY: 1060, monstersEnabled: true, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  teinan_slope: { minX: -216, maxX: 4536, defX: -140, defY: 515, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  teinan_riverbank: { minX: -216, maxX: 4536, defX: -120, defY: 755, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  city_outskirts: { minX: -216, maxX: 4536, defX: -120, defY: 878, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  kirin_field: { minX: -216, maxX: 3336, defX: 40, defY: 878, minY: -2780, maxY: 1060, monstersEnabled: false, peacefulZone: true, zoned: false, personalInstance: true, zoneCount: 1, maxPlayersPerZone: 1, idleZoneHibernation: true, nonZonedReason: "Map cá nhân riêng biệt (solo personal instance, 1 người/khu vực riêng) — mỗi user vào tách biệt hoàn toàn để làm nhiệm vụ riêng trên Cánh đồng & Tháp Kirin" },
  capsule_city: { minX: -216, maxX: 6936, defX: 3312, defY: 889, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: true, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  capsule_city_center: { minX: -216, maxX: 4536, defX: -120, defY: 889, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: true, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  city_back_alley: { minX: -216, maxX: 3336, defX: -120, defY: 889, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  west_junkyard: { minX: -216, maxX: 4536, defX: -80, defY: 940, minY: 40, maxY: 2400, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  lower_sewer: { minX: -216, maxX: 3336, defX: -100, defY: 889, minY: -110, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  power_substation: { minX: -216, maxX: 5136, defX: -100, defY: 889, minY: -140, maxY: 1460, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  kaisa_town: { minX: -216, maxX: 4536, defX: -100, defY: 889, minY: -140, maxY: 1120, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  west_kaisa_town: { minX: -216, maxX: 5496, defX: -140, defY: 830, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  black_beach: { minX: -216, maxX: 4056, defX: -140, defY: 889, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true, accuracyDebuffPct: 10 },
  bungel_city: { minX: -216, maxX: 6648, defX: -70, defY: 955, minY: -140, maxY: 1060, monstersEnabled: false, peacefulZone: false, zoned: true, zoneCount: 20, maxPlayersPerZone: 20, idleZoneHibernation: true },
  budokai_lobby: { minX: 24, maxX: 2376, defX: 1192, defY: 968, minY: 120, maxY: 1060, monstersEnabled: false, peacefulZone: true, zoned: true, zoneCount: 10, maxPlayersPerZone: 20, idleZoneHibernation: true },
  budokai_arena: { minX: 24, maxX: 2376, defX: 920, defY: 856, minY: 140, maxY: 960, monstersEnabled: false, peacefulZone: true, zoned: true, zoneCount: 10, maxPlayersPerZone: 20, idleZoneHibernation: true, matchInstanceNonZoned: true, spectatorSideCap: 10, nonZonedReason: "Sàn thi đấu 1v1 giữa 2 thí sinh là 1 phiên riêng (non-zoned); khán đài đặc biệt xem trực tiếp phân khu tối đa 20 người/khu (10 Trái + 10 Phải)" },
  cell_arena: { minX: 24, maxX: 2376, defX: 1200, defY: 935.2, minY: 60, maxY: 982, monstersEnabled: false, peacefulZone: false, zoned: false, zoneCount: 1, maxPlayersPerZone: 20, idleZoneHibernation: true, nonZonedReason: "Map Đấu Trường Cell PvP nhanh dùng 1 phòng chung không phân khu" },
};

// Kept 1:1 with convex solid polygons/platforms in assets/maps/*/terrain.json (verified by test_worker_do_parity.mjs!)
const WORLD_MAP_TERRAIN_SOLIDS = {
  kirin_field: [
    [[1569.5, -1959.5], [1641.5, -2014.5], [1790.5, -2090.0], [1908.0, -2135.5], [2041.5, -2170.0], [2174.5, -2190.0], [2284.5, -2195.5], [2341.0, -2198.0], [2397.0, -2195.5], [2507.0, -2188.5], [2640.5, -2168.0], [2773.5, -2133.5], [2891.0, -2088.0], [3040.0, -2013.0], [3112.0, -1959.5]],
    [[1682.0, -1494.0], [3237.5, -1494.0], [3237.5, -1470.0], [1682.0, -1470.0]],
    [[1444.0, -1494.0], [1572.5, -1494.0], [1572.5, -1470.0], [1444.0, -1470.0]],
    [[1572.5, -1494.0], [1944.0, -1241.0], [1944.0, -1207.0], [1572.5, -1460.0]],
    [[1944.0, -1241.0], [2193.5, -1241.0], [2193.5, -1207.0], [1944.0, -1207.0]],
    [[2120.5, 582.0], [2560.5, 582.0], [2560.5, 614.0], [2120.5, 614.0]],
    [[2235.0, 516.0], [2445.0, 516.0], [2458.5, 540.0], [2458.5, 582.0], [2223.5, 582.0], [2223.5, 540.0]],
    [[2274.0, 310.0], [2408.0, 310.0], [2427.0, 516.0], [2255.0, 516.0]],
    [[2276.5, 225.0], [2405.5, 225.0], [2423.0, 264.5], [2423.0, 280.5], [2408.0, 310.0], [2274.0, 310.0], [2259.0, 280.5], [2259.0, 264.5]],
  ],
  teinan_back: [
    [[-60, 544], [-28, 514], [120, 422], [180, 399], [240, 387], [310, 382], [380, 386], [450, 399], [520, 424], [580, 459], [640, 506], [696, 554], [748, 622], [780, 712], [655, 844], [18, 844], [-132, 728], [-100, 628]],
    [[-6, 504], [16, 462], [40, 438], [64, 428], [92, 425], [118, 427], [124, 502], [6, 548]],
  ],
  kaisa_town: [
    [[628, 534], [986, 356], [1492, 886], [1492, 905], [824, 905]],
    [[2458, 596], [3352, 622], [3352, 910], [2458, 970]],
    [[3872, 696], [4156, 710], [4095, 905], [3735, 1035]],
  ],
  west_kaisa_town: [
    [[360, 889], [360, 682], [968, 686], [968, 889]],
    [[1095, 889], [1315, 504], [1488, 622], [1355, 889]],
    [[1915, 889], [1915, 648], [2348, 648], [2348, 889]],
    [[2350, 889], [2350, 795], [2985, 795], [2985, 889]],
    [[3418, 889], [3275, 472], [3578, 382], [3818, 889]],
  ],
  black_beach: [
    [[2022, 935], [2060, 795], [2224, 795], [2248, 935]],
    [[2328, 935], [2376, 648], [2504, 648], [2530, 728], [2576, 935]],
    [[2678, 935], [2716, 645], [2742, 540], [2876, 540], [2914, 935]],
    [[3032, 935], [3082, 740], [3206, 740], [3254, 935]],
    [[3384, 935], [3428, 588], [3566, 588], [3622, 935]],
    [[3748, 935], [3802, 696], [3908, 696], [3982, 935]],
  ],
  bungel_city: [
    [[466, 691], [1337, 691], [1337, 726], [466, 726]],
    [[1492, 955], [1755, 847], [1755, 959], [1492, 959]],
    [[1755, 847], [2085, 692], [2085, 959], [1755, 959]],
    [[2085, 692], [2215, 616], [2215, 959], [2085, 959]],
    [[2215, 616], [2305, 496], [2385, 495], [2435, 518], [2465, 595], [2435, 700], [2345, 815], [2215, 860]],
    [[2215, 785], [2330, 785], [2385, 875], [2365, 959], [2215, 959]],
    [[2738, 959], [2732, 815], [2760, 770], [2815, 745], [3170, 745], [3195, 775], [3195, 959]],
    [[3170, 745], [3248, 795], [3245, 830], [3195, 835], [3170, 795]],
    [[3595, 544], [4220, 545], [4205, 625], [3645, 625]],
    [[3645, 625], [4205, 625], [4195, 760], [4160, 845], [4095, 959], [3705, 959], [3625, 850], [3620, 770]],
    [[4095, 825], [4152, 825], [4245, 959], [4095, 959]],
    [[4635, 825], [4445, 415], [4490, 328], [4790, 259], [4830, 305], [5118, 825]],
    [[4645, 959], [4625, 800], [5104, 800], [5145, 959]],
    [[5520, 986], [5576, 678], [5645, 647], [6210, 647], [6268, 690], [6322, 959]],
  ],
  power_substation: [
    [[274, 837], [422, 837], [422, 889], [274, 889]],
    [[858, 815], [1034, 815], [1034, 889], [858, 889]],
    [[1530, 805], [1612, 805], [1612, 889], [1530, 889]],
    [[2148, 823], [2386, 823], [2386, 889], [2148, 889]],
    [[2796, 827], [2952, 827], [2952, 889], [2796, 889]],
    [[55, 156], [180, 130], [180, 160], [55, 186]],
    [[180, 130], [535, 202], [535, 232], [180, 160]],
    [[675, 44], [1013, 180], [1013, 206], [675, 70]],
    [[1035, 252], [1125, 244], [1125, 272], [1035, 280]],
    [[1125, 244], [1352, 290], [1352, 318], [1125, 272]],
    [[1820, 130], [1925, 96], [1925, 134], [1820, 168]],
    [[1925, 96], [2410, 156], [2410, 194], [1925, 134]],
    [[2410, 164], [2672, 200], [2672, 234], [2410, 198]],
    [[2748, 22], [3038, 172], [3038, 196], [2748, 46]],
    [[3370, 466], [3482, 434], [3482, 458], [3370, 490]],
    [[3482, 434], [3576, 464], [3576, 488], [3482, 458]],
    [[4035, 420], [4155, 404], [4155, 428], [4035, 444]],
    [[4155, 404], [4235, 426], [4235, 450], [4155, 428]],
    [[4560, 548], [4820, 560], [4820, 586], [4560, 574]],
    [[4965, 576], [5155, 576], [5155, 602], [4965, 602]],
  ],
  west_junkyard: [
    [[-244, 940], [608, 940], [608, 1000], [-244, 1000]],
    [[922, 865], [1538, 865], [1538, 925], [922, 925]],
    [[1862, 945], [2538, 945], [2538, 1005], [1862, 1005]],
    [[2822, 870], [3398, 870], [3398, 930], [2822, 930]],
    [[3692, 940], [4564, 940], [4564, 1000], [3692, 1000]],
    [[492, 1310], [948, 1310], [948, 1370], [492, 1370]],
    [[2072, 1330], [2508, 1330], [2508, 1390], [2072, 1390]],
    [[2952, 1300], [3408, 1300], [3408, 1360], [2952, 1360]],
    [[12, 1680], [428, 1680], [428, 1740], [12, 1740]],
    [[1152, 1665], [1628, 1665], [1628, 1725], [1152, 1725]],
    [[2392, 1690], [2868, 1690], [2868, 1750], [2392, 1750]],
    [[3512, 1670], [4028, 1670], [4028, 1730], [3512, 1730]],
    [[612, 1920], [988, 1920], [988, 1980], [612, 1980]],
    [[1752, 1930], [2148, 1930], [2148, 1990], [1752, 1990]],
    [[2992, 1920], [3368, 1920], [3368, 1980], [2992, 1980]],
    [[4012, 1925], [4368, 1925], [4368, 1985], [4012, 1985]],
  ],
};

function segmentIntersectsConvexPolygon(ax, ay, bx, by, poly) {
  const n = poly ? poly.length : 0;
  if (n < 3) return false;
  const dx = bx - ax;
  const dy = by - ay;
  let tEnter = 0.0;
  let tLeave = 1.0;
  for (let i = 0; i < n; i++) {
    const p0 = poly[i];
    const p1 = poly[(i + 1) % n];
    const ex = p1[0] - p0[0];
    const ey = p1[1] - p0[1];
    // Outward normal for clockwise polygon in Y-down screen coordinates: (ey, -ex)
    const nx = ey;
    const ny = -ex;
    const num = nx * (ax - p0[0]) + ny * (ay - p0[1]);
    const den = nx * dx + ny * dy;
    if (Math.abs(den) < 1e-6) {
      if (num > 0.0) return false;
    } else {
      const t = -num / den;
      if (den < 0.0) {
        if (t > tEnter) tEnter = t;
      } else {
        if (t < tLeave) tLeave = t;
      }
      if (tEnter > tLeave) return false;
    }
  }
  return tEnter <= tLeave && tLeave >= 0.0 && tEnter <= 1.0;
}

function terrainBlocksSegment(mapId, ax, ay, bx, by) {
  const solids = WORLD_MAP_TERRAIN_SOLIDS[mapId];
  if (!solids || solids.length === 0) return false;
  for (const poly of solids) {
    if (segmentIntersectsConvexPolygon(ax, ay, bx, by, poly)) return true;
  }
  return false;
}

function getMapBoundsAndSpawn(mapId) {
  return WORLD_MAP_REGISTRY[mapId] || WORLD_MAP_REGISTRY.rocky_plateau;
}

function serializePublicPlayer(p) {
  return {
    id: p.id,
    kind: "player",
    display_name: p.display_name,
    character_id: p.character_id,
    x: p.x,
    y: p.y,
    facing_left: Boolean(p.facing_left),
    act: p.act,
    hp: p.hp,
    max_hp: p.max_hp,
    mana: p.mana,
    max_mana: p.max_mana,
    alive: Boolean(p.alive),
    pk_tan_sat: Boolean(p.pk_tan_sat),
  };
}

const ALPHA_USERS = {
  vinhadmin: {
    email: "vinhadmin@dr7-alpha.local",
    display_name: "Vinh",
    character_id: DEFAULT_HERO_CID,
    spawn_x: 560.0,
  },
  thaiadmin: {
    email: "thaiadmin@dr7-alpha.local",
    display_name: "Thái",
    character_id: DEFAULT_HERO_CID,
    spawn_x: 760.0,
  },
};

const MIME_BY_EXT = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".wasm": "application/wasm",
  ".pck": "application/octet-stream",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".svg": "image/svg+xml",
  ".json": "application/json; charset=utf-8",
  ".ico": "image/x-icon",
};

const DEFAULT_MONSTERS = [
  { id: "g0", character_id: "chilopoda", hp: 1300, x: 330, y: 840, zmin: -103, zmax: 766 },
  { id: "g1", character_id: "spinosaurus", hp: 1500, x: 1160, y: 840, zmin: 730, zmax: 1590 },
  { id: "g2", character_id: "tasmanian_king_crab", hp: 1300, x: 1990, y: 840, zmin: 1560, zmax: 2430 },
  { id: "g3", character_id: "t_rex", hp: 1800, x: 3270, y: 890, zmin: 2900, zmax: 3640 },
  { id: "g4", character_id: "sarcosuchus", hp: 1500, x: 4125, y: 945, zmin: 3750, zmax: 4490 },
  { id: "g5", character_id: "dilophosaurus", hp: 1300, x: 5180, y: 975, zmin: 4790, zmax: 5500 },
  { id: "g6", character_id: "spinosaurus", hp: 1500, x: 5960, y: 1030, zmin: 5610, zmax: 6310 },
  { id: "f0", character_id: "bat_chiroptera", hp: 900, x: 330, y: 240, zmin: -190, zmax: 855 },
  { id: "f1", character_id: "pteranodon", hp: 1000, x: 1160, y: 240, zmin: 635, zmax: 1685 },
  { id: "f2", character_id: "floating_camera", hp: 800, x: 1990, y: 240, zmin: 1465, zmax: 2515 },
  { id: "f3", character_id: "bat_chiroptera", hp: 900, x: 3270, y: 260, zmin: 2745, zmax: 3795 },
  { id: "f4", character_id: "pteranodon", hp: 1000, x: 4125, y: 280, zmin: 3600, zmax: 4540 },
  { id: "f5", character_id: "floating_camera", hp: 800, x: 5180, y: 300, zmin: 4740, zmax: 5560 },
  { id: "f6", character_id: "bat_chiroptera", hp: 900, x: 5960, y: 320, zmin: 5560, zmax: 6360 },
];

const DAMAGE_TABLE = {
  attack_light: 200,
  attack_heavy: 320,
  power_up: 400,
  goku_light: 15,
  goku_heavy: 50,
  goku_gold_slash: 60,
  flurry_kick: 30,
  atomic_blast: 55,
  kamehameha: 360,
  genki_cast: 0,
  genki: 400,
  kentaima: 60,
  mahasenko: 65,
  antamina_cast: 0,
  antamina: 80,
  bukadai: 85,
};

// Kept 1:1 with assets/config/character_balance.json (enforced by automated parity unit test!)
const ACTION_SPECS = {
  attack_light: { allowed_characters: ["drum", "songoku", "tapion"], min_dmg: 200, max_dmg: 200, default_dmg: 200, mana_delta: 20, mana_cost: 0, cooldown_s: 0.15, ranged: false, pvp_range: 280, check_los: false },
  attack_heavy: { allowed_characters: ["drum", "songoku", "tapion"], min_dmg: 320, max_dmg: 320, default_dmg: 320, mana_delta: 20, mana_cost: 0, cooldown_s: 0.25, ranged: false, pvp_range: 280, check_los: false },
  power_up: { allowed_characters: ["drum"], min_dmg: 400, max_dmg: 400, default_dmg: 400, mana_delta: 0, mana_cost: 100, cooldown_s: 1.0, ranged: true, pvp_range: 1400, check_los: true },
  goku_light: { allowed_characters: ["songoku", "tapion"], min_dmg: 10, max_dmg: 20, default_dmg: 15, mana_delta: 20, mana_cost: 0, cooldown_s: 0.0, ranged: false, pvp_range: 280, check_los: false },
  goku_heavy: { allowed_characters: ["songoku", "tapion"], min_dmg: 50, max_dmg: 50, default_dmg: 50, mana_delta: 20, mana_cost: 0, cooldown_s: 0.0, ranged: false, pvp_range: 280, check_los: false },
  goku_gold_slash: { allowed_characters: ["songoku", "tapion"], min_dmg: 60, max_dmg: 60, default_dmg: 60, mana_delta: 20, mana_cost: 0, cooldown_s: 0.0, ranged: false, pvp_range: 280, check_los: false },
  flurry_kick: { allowed_characters: ["songoku"], min_dmg: 30, max_dmg: 30, default_dmg: 30, mana_delta: 8, mana_cost: 0, cooldown_s: 0.05, ranged: false, pvp_range: 300, check_los: false },
  atomic_blast: { allowed_characters: ["songoku"], min_dmg: 55, max_dmg: 55, default_dmg: 55, mana_delta: 0, mana_cost: 0, cooldown_s: 0.05, ranged: true, pvp_range: 1400, check_los: false },
  kamehameha: { allowed_characters: ["songoku"], min_dmg: 360, max_dmg: 360, default_dmg: 360, mana_delta: 0, mana_cost: 80, cooldown_s: 0.0, cast_window_ms: 5000, cast_key: "kame_cast_paid_ms", ranged: true, pvp_range: 1400, check_los: true },
  genki_cast: { allowed_characters: ["songoku"], min_dmg: 0, max_dmg: 0, default_dmg: 0, mana_delta: 0, mana_cost: 100, cooldown_s: 12.0, ranged: true, pvp_range: 1050, check_los: false },
  genki: { allowed_characters: ["songoku"], min_dmg: 400, max_dmg: 500, default_dmg: 400, mana_delta: 0, mana_cost: 100, cooldown_s: 0.0, cast_window_ms: 9500, cast_key: "genki_cast_paid_ms", ranged: true, pvp_range: 1050, check_los: false },
  kentaima: { allowed_characters: ["tapion"], min_dmg: 60, max_dmg: 60, default_dmg: 60, mana_delta: 10, mana_cost: 0, cooldown_s: 1.2, ranged: true, pvp_range: 1240, check_los: true },
  mahasenko: { allowed_characters: ["tapion"], min_dmg: 65, max_dmg: 65, default_dmg: 65, mana_delta: 10, mana_cost: 0, cooldown_s: 0.05, ranged: true, pvp_range: 1240, check_los: true },
  antamina_cast: { allowed_characters: ["tapion"], min_dmg: 0, max_dmg: 0, default_dmg: 0, mana_delta: 0, mana_cost: 100, cooldown_s: 1.8, ranged: true, pvp_range: 99999, unlimited_range: true, check_los: false },
  antamina: { allowed_characters: ["tapion"], min_dmg: 80, max_dmg: 104, default_dmg: 80, mana_delta: 0, mana_cost: 100, cooldown_s: 0.0, cast_window_ms: 8500, cast_key: "antamina_cast_paid_ms", max_hits_per_cast: 7, ranged: true, pvp_range: 99999, unlimited_range: true, check_los: false },
  bukadai: { allowed_characters: ["tapion"], min_dmg: 85, max_dmg: 85, default_dmg: 85, mana_delta: 15, mana_cost: 0, cooldown_s: 1.5, ranged: false, pvp_range: 1240, check_los: false },
};

const RATE_LIMIT_MAP = new Map();

function corsHeaders(extra = {}) {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET, HEAD, POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization",
    ...extra,
  };
}

function jsonResp(data, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(data, null, 2), {
    status,
    headers: corsHeaders({
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      ...extraHeaders,
    }),
  });
}

function formatMiB(bytes) {
  return `${(Number(bytes || 0) / (1024 * 1024)).toFixed(2)} MiB`;
}

function getMime(path) {
  const lower = path.toLowerCase();
  for (const [ext, mime] of Object.entries(MIME_BY_EXT)) {
    if (lower.endsWith(ext)) return mime;
  }
  return "application/octet-stream";
}

function checkRateLimit(ip) {
  const now = Date.now();
  const windowMs = 60_000;
  const maxAttempts = 30;
  const prev = (RATE_LIMIT_MAP.get(ip) || []).filter((ts) => now - ts < windowMs);
  if (prev.length >= maxAttempts) {
    RATE_LIMIT_MAP.set(ip, prev);
    return false;
  }
  prev.push(now);
  RATE_LIMIT_MAP.set(ip, prev);
  return true;
}

async function readManifest(env) {
  const obj = await env.ARTIFACTS.get("manifest.json");
  if (!obj) return null;
  try {
    return await obj.json();
  } catch {
    return null;
  }
}

const SW_SELF_PURGE_JS = `// DR7-Studio Staging Service Worker Cleanup:
// Immediately replace any stale Godot PWA cache-first SW, wipe all CacheStorage entries,
// unregister itself, and reload controlled windows so /play/ always loads the latest R2 build.
self.addEventListener("install", () => {
  self.skipWaiting();
});
self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    try {
      const keys = await caches.keys();
      await Promise.all(keys.map((k) => caches.delete(k)));
    } catch {}
    try {
      await self.clients.claim();
      const clients = await self.clients.matchAll({ type: "window" });
      for (const c of clients) {
        try { c.postMessage({ type: "DR7_SW_PURGED" }); } catch {}
        try { if (c.navigate) c.navigate(c.url); } catch {}
      }
    } catch {}
    try {
      await self.registration.unregister();
    } catch {}
  })());
});
self.addEventListener("fetch", (event) => {
  event.respondWith(fetch(event.request));
});
`;

const CLIENT_SW_CLEANUP_SNIPPET = `<script>
(function(){
  try {
    if ("caches" in window) {
      caches.keys().then(function(ks){ ks.forEach(function(k){ caches.delete(k); }); });
    }
    if ("serviceWorker" in navigator) {
      var hadCtrl = Boolean(navigator.serviceWorker.controller);
      navigator.serviceWorker.getRegistrations().then(function(regs){
        var hadAny = regs.length > 0;
        Promise.all(regs.map(function(r){ return r.unregister(); })).then(function(){
          if ((hadCtrl || hadAny) && !sessionStorage.getItem("dr7_sw_cleaned_once")) {
            sessionStorage.setItem("dr7_sw_cleaned_once", "1");
            location.reload();
          }
        });
      });
    }
  } catch(e) {}
})();
</script>`;

function renderPortalHtml(manifest, origin, wsBackend) {
  const ver = manifest?.version || "0.17.0";
  const commit = manifest?.commit_short || "unknown";
  const builtAt = manifest?.built_at_utc || "N/A";
  const apk = manifest?.artifacts?.apk || null;
  const ipa = manifest?.artifacts?.ipa || null;
  const win = manifest?.artifacts?.windows || null;
  const web = manifest?.artifacts?.web || null;
  const apkTag = apk?.sha256 ? apk.sha256.slice(0, 12) : commit;
  const ipaTag = ipa?.sha256 ? ipa.sha256.slice(0, 12) : commit;
  const winTag = win?.sha256 ? win.sha256.slice(0, 12) : commit;
  const webTag = web?.pck_sha256 ? web.pck_sha256.slice(0, 12) : commit;

  const esc = (s) =>
    String(s ?? "")
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;");

  const wsLabel =
    wsBackend === "godot_headless_origin"
      ? "Godot Headless Origin (Live)"
      : "Cloudflare DO Staging Relay (Live 0đ)";

  return `<!doctype html>
<html lang="vi">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>DR7-Studio Alpha Staging v${esc(ver)}</title>
  ${CLIENT_SW_CLEANUP_SNIPPET}
  <style>
    :root { --bg:#080d18; --card:#101828; --border:#2b3c58; --accent:#2bb8ff; --gold:#f5c443; --text:#eef4ff; --muted:#9fb0cc; }
    * { box-sizing:border-box; }
    body { margin:0; font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif; background:radial-gradient(circle at top,#13223b 0%,var(--bg) 62%); color:var(--text); min-height:100vh; padding:24px 16px 48px; }
    .wrap { max-width:960px; margin:0 auto; }
    .hero { background:var(--card); border:1px solid var(--border); border-radius:16px; padding:24px; margin-bottom:20px; box-shadow:0 14px 36px rgba(0,0,0,.35); }
    h1 { margin:0 0 8px; font-size:26px; letter-spacing:.2px; }
    .meta { color:var(--muted); font-size:14px; display:flex; flex-wrap:wrap; gap:12px; }
    .badge { display:inline-block; padding:3px 9px; border-radius:999px; font-size:12px; font-weight:600; border:1px solid var(--border); background:#0c1424; }
    .badge-warn { border-color:#d48c28; color:#ffd479; background:rgba(212,140,40,.14); }
    .badge-ok { border-color:#26a869; color:#7cf0b4; background:rgba(38,168,105,.14); }
    .grid { display:grid; grid-template-columns:repeat(auto-fit,minmax(290px,1fr)); gap:16px; }
    .card { background:var(--card); border:1px solid var(--border); border-radius:14px; padding:20px; display:flex; flex-direction:column; gap:12px; }
    .card h2 { margin:0; font-size:19px; }
    .btn { display:inline-flex; align-items:center; justify-content:center; padding:12px 16px; border-radius:10px; font-weight:700; text-decoration:none; color:#04101d; background:linear-gradient(135deg,#3cd0ff,#1594e5); border:1px solid rgba(255,255,255,.35); }
    .btn-gold { background:linear-gradient(135deg,#ffd666,#e8a620); }
    .btn-win { background:linear-gradient(135deg,#78e8a8,#24b36b); }
    .btn-muted { background:#1c2940; color:var(--text); border-color:var(--border); }
    .sha { font-family:ui-monospace,SFMono-Regular,Menlo,monospace; font-size:11.5px; color:#b8cae8; word-break:break-all; background:#09101d; padding:8px 10px; border-radius:8px; border:1px solid #1d2b44; }
    .small { font-size:13px; color:var(--muted); line-height:1.5; }
    .foot { margin-top:20px; padding:16px 20px; border-radius:12px; background:rgba(16,24,40,.75); border:1px solid var(--border); font-size:13px; color:var(--muted); line-height:1.6; }
  </style>
</head>
<body>
  <div class="wrap">
    <div class="hero">
      <h1>DR7-Studio Alpha Staging — v${esc(ver)}</h1>
      <div class="meta">
        <span class="badge">Commit: ${esc(commit)}</span>
        <span class="badge">Build UTC: ${esc(builtAt)}</span>
        <span class="badge badge-ok">R2 Artifact Hosting (&gt;25 MiB safe)</span>
        <span class="badge badge-ok">WSS: ${esc(wsLabel)}</span>
      </div>
    </div>

    <div class="grid">
      <div class="card">
        <h2>Android APK (Redmi K70E)</h2>
        <div class="small">Build <code>arm64-v8a</code> cài trực tiếp trên K70E.<br/>
        Kích thước: <b>${apk ? `${esc(apk.bytes.toLocaleString("en-US"))} B (${formatMiB(apk.bytes)})` : "Chưa có"}</b></div>
        ${apk ? `<div class="sha">SHA-256: ${esc(apk.sha256)}</div><a class="btn btn-gold" href="/download/apk?v=${esc(apkTag)}">Tải Android APK (.apk)</a>` : `<span class="badge badge-warn">Chưa upload APK</span>`}
      </div>

      <div class="card">
        <h2>iOS IPA <span class="badge badge-warn">Unsigned — chờ ký</span></h2>
        <div class="small">Bản đóng gói đồng bộ PCK từ cùng mã nguồn (chưa ký Apple Cert; Owner đã hoãn bước ký).<br/>
        Kích thước: <b>${ipa ? `${esc(ipa.bytes.toLocaleString("en-US"))} B (${formatMiB(ipa.bytes)})` : "Chưa có"}</b></div>
        ${ipa ? `<div class="sha">SHA-256: ${esc(ipa.sha256)}</div><a class="btn btn-muted" href="/download/ipa?v=${esc(ipaTag)}">Tải iOS IPA Unsigned (.ipa)</a>` : `<span class="badge badge-warn">Chưa upload IPA</span>`}
      </div>

      <div class="card">
        <h2>Windows PC <span class="badge badge-warn">setup.exe x64</span></h2>
        <div class="small">Bộ cài NSIS 64-bit không cần quyền Admin (cài vào user, kèm shortcut Desktop &amp; Gỡ cài đặt). Alpha chưa ký: nếu hiện SmartScreen bấm <b>More info → Run anyway</b>.<br/>
        Kích thước: <b>${win ? `${esc(win.bytes.toLocaleString("en-US"))} B (${formatMiB(win.bytes)})` : "Chưa có"}</b></div>
        ${win ? `<div class="sha">SHA-256: ${esc(win.sha256)}</div><a class="btn btn-win" href="/download/windows?v=${esc(winTag)}">Tải Windows Setup (.exe)</a>` : `<span class="badge badge-warn">Chưa upload setup.exe</span>`}
      </div>

      <div class="card">
        <h2>Godot Web (Compatibility)</h2>
        <div class="small">Chạy trực tiếp bản export Godot 4.7.2 Web từ Cloudflare R2 (không bị giới hạn 25 MiB của Workers Static Assets).<br/>
        WASM: <b>${web?.wasm_bytes ? formatMiB(web.wasm_bytes) : "N/A"}</b> · PCK: <b>${web?.pck_bytes ? formatMiB(web.pck_bytes) : "N/A"}</b></div>
        ${web ? `<div class="sha">PCK SHA-256: ${esc(web.pck_sha256)}</div><a class="btn" href="/play/v/${esc(webTag)}/index.html">Mở Godot Web Staging</a>` : `<span class="badge badge-warn">Chưa upload Web</span>`}
      </div>
    </div>

    <div class="foot">
      <b>Trạng thái Alpha & Chính sách:</b><br/>
      • Tài khoản test nội bộ: <code>vinhadmin</code> (tên hiển thị <b>Vinh</b>) và <code>thaiadmin</code> (tên hiển thị <b>Thái</b>), mặc định tướng <b>Son Goku</b>. Hai tài khoản ngoại lệ này sẽ được gỡ trước khi thương mại hóa.<br/>
      • Chính sách chặn IP (JP 100% / chặn tải VN) <b>chưa bật</b> trong giai đoạn Alpha nội bộ chưa thương mại theo chỉ đạo Owner.<br/>
      • Kiểm chứng tự động: <a style="color:#69d2ff" href="/manifest.json">${esc(origin)}/manifest.json</a> · <a style="color:#69d2ff" href="/api/health">${esc(origin)}/api/health</a>
    </div>
  </div>
</body>
</html>`;
}

async function handleAlphaLogin(request, env, origin) {
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders() });
  }
  if (request.method !== "POST") {
    return jsonResp({ error: "method_not_allowed" }, 405);
  }
  const clientIp = request.headers.get("CF-Connecting-IP") || "unknown";
  if (!checkRateLimit(clientIp)) {
    return jsonResp({ error: "rate_limited", error_message: "Thử đăng nhập quá nhiều lần, vui lòng đợi 1 phút." }, 429);
  }
  let body;
  try {
    body = await request.json();
  } catch {
    return jsonResp({ error: "invalid_json", error_message: "Dữ liệu đăng nhập không hợp lệ." }, 400);
  }
  const username = String(body?.username || "").trim().toLowerCase();
  const password = String(body?.password || "");
  if (!username || !password) {
    return jsonResp({ error: "missing_fields", error_message: "Vui lòng nhập đầy đủ tên đăng nhập và mật khẩu." }, 400);
  }
  const userSpec = ALPHA_USERS[username];
  if (!userSpec) {
    return jsonResp({ error: "invalid_credentials", error_message: "Sai tên đăng nhập hoặc mật khẩu." }, 401);
  }
  if (!env.SUPABASE_URL || !env.SUPABASE_ANON_KEY) {
    return jsonResp({ error: "auth_not_configured", error_message: "Máy chủ xác thực chưa cấu hình Supabase." }, 503);
  }

  const sbResp = await fetch(`${env.SUPABASE_URL.replace(/\/+$/, "")}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: {
      apikey: env.SUPABASE_ANON_KEY,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      email: userSpec.email,
      password,
    }),
  });

  if (!sbResp.ok) {
    return jsonResp({ error: "invalid_credentials", error_message: "Sai tên đăng nhập hoặc mật khẩu." }, 401);
  }
  const sbData = await sbResp.json();
  const accessToken = String(sbData?.access_token || "");
  const userObj = sbData?.user || {};
  const userId = String(userObj?.id || "");
  if (!accessToken || !userId) {
    return jsonResp({ error: "auth_upstream_error", error_message: "Phản hồi xác thực Supabase thiếu token." }, 502);
  }

  const meta = userObj.user_metadata || {};
  const wsUrl = env.PUBLIC_WS_URL || `${origin.replace(/^https:/, "wss:").replace(/^http:/, "ws:")}/ws`;
  return jsonResp({
    access_token: accessToken,
    user_id: userId,
    username,
    display_name: String(meta.display_name || userSpec.display_name),
    character_id: normalizeHeroCharacterId(meta.character_id || userSpec.character_id),
    map_id: "rocky_plateau",
    zone_id: 0,
    spawn_x: Number(meta.spawn_x ?? userSpec.spawn_x ?? 560.0),
    ws_url: wsUrl,
  });
}

async function serveR2Object(env, key, opts = {}) {
  const isHead = opts.method === "HEAD";
  const obj = isHead ? await env.ARTIFACTS.head(key) : await env.ARTIFACTS.get(key);
  if (!obj) {
    return new Response("Artifact not found", { status: 404, headers: corsHeaders() });
  }
  const headers = new Headers(corsHeaders());
  headers.set("Content-Type", opts.contentType || obj.httpMetadata?.contentType || getMime(key));
  headers.set("Content-Length", String(obj.size));
  if (obj.httpEtag) headers.set("ETag", obj.httpEtag);
  headers.set("Cache-Control", opts.cacheControl || "no-store, no-cache, must-revalidate");
  if (opts.downloadName) {
    headers.set("Content-Disposition", `attachment; filename="${opts.downloadName}"`);
  }
  if (opts.sha256) headers.set("X-DR7-SHA256", opts.sha256);
  if (opts.extraHeaders) {
    for (const [k, v] of Object.entries(opts.extraHeaders)) headers.set(k, v);
  }
  return new Response(isHead ? null : obj.body, { status: 200, headers });
}

/**
 * Cloudflare Free SQLite Durable Object — Staging WebSocket Zone Relay.
 * Implements the exact same protocol as server/headless_zone_server.gd so Vinh & Thái
 * can log in, see each other as 2 Drums, interact PvP/PvE, and switch zones over Internet at 0d.
 */
export class ZoneRoomDO {
  constructor(state, env) {
    this.state = state;
    this.env = env;
    this.zones = new Map(); // "map:zone" -> { map_id, zone_id, tick, players: Map, monsters: Map, sockets: Set }
    this.peers = new Map(); // ws -> peerInfo
    this.budokaiQueue = new Map(); // user_id -> { ws, user_id, display_name, deadline_at }
    this.budokaiMatch = null; // { zone_key, p1_id, p2_id, phase, unlock_at }
    this.budokaiSpectatorZones = new Map(); // zoneId -> { left: Set<string>, right: Set<string> }
    this.budokaiBracket = this._createDefaultBracket();
    this._testAccuracyRoll = -1;
  }

  _createDefaultBracket() {
    return {
      tournament_name: "Đại hội Võ thuật Thế giới",
      current_round_label: "Vòng Tứ Kết · Trực tiếp",
      spectator_count: 0,
      spectator_zone_cap: BUDOKAI_SPECTATOR_ZONE_CAP,
      quarterfinals: [
        { id: "QF1", branch: "Tứ Kết 1 · Nhánh Trái", p1: "Chờ thí sinh", p2: "Chờ thí sinh", status: "pending", winner: "" },
        { id: "QF2", branch: "Tứ Kết 2 · Nhánh Trái", p1: "Piccolo", p2: "Krillin", status: "completed", winner: "Piccolo" },
        { id: "QF3", branch: "Tứ Kết 3 · Nhánh Phải", p1: "Tapion", p2: "Tenshinhan", status: "live", winner: "" },
        { id: "QF4", branch: "Tứ Kết 4 · Nhánh Phải", p1: "Yamcha", p2: "Drum", status: "completed", winner: "Drum" },
      ],
      semifinals: [
        { id: "SF1", branch: "Bán Kết 1 · Nhánh Trái", p1: "Thắng TK1", p2: "Piccolo", status: "pending", winner: "" },
        { id: "SF2", branch: "Bán Kết 2 · Nhánh Phải", p1: "Thắng TK3", p2: "Drum", status: "pending", winner: "" },
      ],
      final_match: { id: "FIN", branch: "Chung Kết", p1: "Thắng BK1", p2: "Thắng BK2", status: "pending", winner: "" },
      champion: "",
    };
  }

  _totalBudokaiSpectators() {
    let total = 0;
    for (const b of this.budokaiSpectatorZones.values()) {
      total += b.left.size + b.right.size;
    }
    return total;
  }

  _updateBudokaiBracketQf1(p1Name, p2Name, statusCode, winnerName) {
    if (!this.budokaiBracket) this.budokaiBracket = this._createDefaultBracket();
    const q0 = this.budokaiBracket.quarterfinals[0];
    if (q0) {
      if (p1Name) q0.p1 = p1Name;
      if (p2Name) q0.p2 = p2Name;
      q0.status = statusCode;
      q0.winner = winnerName || "";
    }
    const s0 = this.budokaiBracket.semifinals[0];
    if (s0) {
      s0.p1 = winnerName || "Thắng TK1";
    }
    this.budokaiBracket.spectator_count = this._totalBudokaiSpectators();
  }

  _releaseBudokaiSpectator(uid) {
    if (!uid) return;
    for (const [zid, bucket] of this.budokaiSpectatorZones.entries()) {
      bucket.left.delete(uid);
      bucket.right.delete(uid);
      if (bucket.left.size === 0 && bucket.right.size === 0) {
        this.budokaiSpectatorZones.delete(zid);
      }
    }
  }

  _resolveAvailableZoneId(mapId, requestedZone, excludeUserId = "") {
    const mb = getMapBoundsAndSpawn(mapId);
    if (mb.personalInstance === true) return 0;
    const zoned = mb.zoned !== false;
    const zcnt = Math.max(1, Number(mb.zoneCount || 20));
    const cap = Math.max(1, Number(mb.maxPlayersPerZone || DEFAULT_MAX_PLAYERS_PER_ZONE));
    if (!zoned || zcnt <= 1) {
      const singleKey = `${mapId || "rocky_plateau"}:0`;
      const existingSingle = this.zones.get(singleKey);
      if (!existingSingle) return 0;
      let scnt = existingSingle.players.size;
      if (excludeUserId && existingSingle.players.has(excludeUserId)) scnt -= 1;
      return scnt < cap ? 0 : -1;
    }
    const baseZid = Math.max(0, Math.min(zcnt - 1, Number(requestedZone ?? 0) | 0));
    for (let off = 0; off < zcnt; off++) {
      const cand = (baseZid + off) % zcnt;
      const key = `${mapId || "rocky_plateau"}:${cand}`;
      const existing = this.zones.get(key);
      if (!existing) return cand;
      let cnt = existing.players.size;
      if (excludeUserId && existing.players.has(excludeUserId)) cnt -= 1;
      if (cnt < cap) return cand;
    }
    return -1;
  }

  _hibernateZoneIfEmpty(zoneKey) {
    if (!zoneKey || !this.zones.has(zoneKey)) return;
    const z = this.zones.get(zoneKey);
    if (z.sockets.size === 0 && z.players.size === 0) {
      if (this.budokaiMatch && this.budokaiMatch.zone_key === zoneKey) return;
      const mb = getMapBoundsAndSpawn(z.map_id);
      if (mb.idleZoneHibernation !== false) {
        this.zones.delete(zoneKey);
      }
    }
  }

  _assignBudokaiSpectator(ws, info, preferredSide = "", requestedZone = 0) {
    this._releaseBudokaiSpectator(info.user_id);
    const mb = getMapBoundsAndSpawn("budokai_arena");
    const zcnt = Math.max(1, Number(mb.zoneCount || 10));
    const baseZid = Math.max(0, Math.min(zcnt - 1, Number(requestedZone ?? 0) | 0));
    const pref = String(preferredSide || "").trim().toLowerCase();
    let chosenZid = baseZid;
    let chosenSide = "left";
    let found = false;
    for (let off = 0; off < zcnt; off++) {
      const cand = (baseZid + off) % zcnt;
      const b = this.budokaiSpectatorZones.get(cand) || { left: new Set(), right: new Set() };
      if (b.left.size + b.right.size >= BUDOKAI_SPECTATOR_ZONE_CAP) continue;
      if (pref === "right" && b.right.size < BUDOKAI_SPECTATOR_SIDE_CAP) {
        chosenZid = cand;
        chosenSide = "right";
        found = true;
        break;
      }
      if (pref === "left" && b.left.size < BUDOKAI_SPECTATOR_SIDE_CAP) {
        chosenZid = cand;
        chosenSide = "left";
        found = true;
        break;
      }
      if (b.left.size < BUDOKAI_SPECTATOR_SIDE_CAP) {
        chosenZid = cand;
        chosenSide = "left";
        found = true;
        break;
      }
      if (b.right.size < BUDOKAI_SPECTATOR_SIDE_CAP) {
        chosenZid = cand;
        chosenSide = "right";
        found = true;
        break;
      }
    }
    if (!found) {
      return {
        op: "budokai_spectate_full",
        message: `Toàn bộ khán đài đã kín chỗ (${zcnt} khu × ${BUDOKAI_SPECTATOR_ZONE_CAP} khán giả)!`,
      };
    }
    let bucket = this.budokaiSpectatorZones.get(chosenZid);
    if (!bucket) {
      bucket = { left: new Set(), right: new Set() };
      this.budokaiSpectatorZones.set(chosenZid, bucket);
    }
    bucket[chosenSide].add(info.user_id);
    const sx = chosenSide === "left" ? 692 : 1708;
    const z = this._movePeerToMap(ws, info, "budokai_arena", chosenZid, sx, chosenSide === "right", true, true);
    const p = z.players.get(info.user_id);
    if (p) {
      p.spectator_side = chosenSide;
      p.x = sx;
      p.y = 506;
      p.facing_left = chosenSide === "right";
      p.pk_tan_sat = false;
      p.act = "idle";
      this._emitSnapshot(z);
    }
    return {
      op: "budokai_spectate_ok",
      side: chosenSide,
      zone_id: chosenZid,
      left_count: bucket.left.size,
      right_count: bucket.right.size,
      zone_cap: BUDOKAI_SPECTATOR_ZONE_CAP,
      side_cap: BUDOKAI_SPECTATOR_SIDE_CAP,
    };
  }

  _isZonePeaceful(z) {
    if (!z) return false;
    if (z.map_id === "budokai_arena" && z.budokai_fight_unlocked === true) {
      return false;
    }
    return Boolean(getMapBoundsAndSpawn(z.map_id).peacefulZone);
  }

  _findPeerByUserId(uid) {
    for (const [sock, info] of this.peers.entries()) {
      if (info && info.user_id === uid) return { ws: sock, info };
    }
    return null;
  }

  _movePeerToMap(sock, info, targetMap, targetZone, spawnX, facingLeft = false, keepSpectator = false, forceExactZone = false) {
    if (!keepSpectator) {
      this._releaseBudokaiSpectator(info.user_id);
    }
    const mb = getMapBoundsAndSpawn(targetMap);
    const zcnt = Math.max(1, Number(mb.zoneCount || 20));
    const resolvedZone = (keepSpectator || forceExactZone)
      ? Math.max(0, Math.min(zcnt - 1, Number(targetZone ?? 0) | 0))
      : this._resolveAvailableZoneId(targetMap, targetZone, info.user_id);
    const effZone = resolvedZone < 0 ? 0 : resolvedZone;
    const oldKey = info.zone_key;
    const oldZ = this.zones.get(oldKey);
    let preserved = null;
    if (oldZ) {
      oldZ.sockets.delete(sock);
      preserved = oldZ.players.get(info.user_id) || null;
      oldZ.players.delete(info.user_id);
      this._broadcastZone(oldZ, { op: "zone_leave", map_id: oldZ.map_id, zone_id: oldZ.zone_id, id: info.user_id });
      this._hibernateZoneIfEmpty(oldKey);
    }
    const newZ = this._getZone(targetMap, effZone);
    if (!preserved) {
      preserved = {
        id: info.user_id,
        kind: "player",
        display_name: info.display_name,
        character_id: info.character_id,
        x: spawnX,
        y: mb.defY,
        facing_left: facingLeft,
        act: "idle",
        hp: PLAYER_MAX_HP,
        max_hp: PLAYER_MAX_HP,
        mana: info.character_id === "songoku" ? PLAYER_MAX_MANA : 0,
        max_mana: PLAYER_MAX_MANA,
        alive: true,
        pk_tan_sat: false,
        spectator_side: "",
        respawn_at: 0,
      };
    } else {
      preserved.x = spawnX;
      preserved.y = mb.defY;
      preserved.facing_left = facingLeft;
      preserved.act = "idle";
      preserved.alive = true;
      preserved.hp = preserved.max_hp || PLAYER_MAX_HP;
      preserved.respawn_at = 0;
      preserved.pk_tan_sat = false;
      if (!keepSpectator) preserved.spectator_side = "";
    }
    info.map_id = targetMap;
    info.zone_id = effZone;
    info.zone_key = this._zoneKey(targetMap, effZone);
    newZ.sockets.add(sock);
    newZ.players.set(info.user_id, preserved);
    this._send(sock, { op: "zone_joined", map_id: targetMap, zone_id: effZone });
    this._emitSnapshot(newZ);
    return newZ;
  }

  _stepBudokaiTournament() {
    const now = Date.now();
    // 1. Check 10s lobby check-in timeouts
    if (this.budokaiQueue.size > 0) {
      const present = [];
      const absentTimedOut = [];
      for (const [uid, entry] of this.budokaiQueue.entries()) {
        const peer = this._findPeerByUserId(uid);
        if (!peer) {
          this.budokaiQueue.delete(uid);
          continue;
        }
        if (peer.info.map_id === "budokai_lobby") {
          present.push({ uid, entry, peer });
        } else if (now >= entry.deadline_at) {
          absentTimedOut.push({ uid, entry, peer });
        }
      }
      for (const ab of absentTimedOut) {
        this.budokaiQueue.delete(ab.uid);
        this._send(ab.peer.ws, {
          op: "budokai_disqualified",
          message: "Vắng mặt ở Sảnh chờ quá 10s — Bạn đã bị loại!",
        });
        if (present.length > 0) {
          const winner = present.shift();
          this.budokaiQueue.delete(winner.uid);
          this._send(winner.peer.ws, {
            op: "budokai_walkover_win",
            message: "Đối thủ vắng mặt quá 10s — Bạn được xét THẮNG!",
          });
        }
      }
      // 2. Auto-match 2 contestants present in budokai_lobby -> budokai_arena (10s countdown!)
      if (!this.budokaiMatch && present.length >= 2) {
        const c1 = present[0];
        const c2 = present[1];
        this.budokaiQueue.delete(c1.uid);
        this.budokaiQueue.delete(c2.uid);
        const arenaZ = this._getZone("budokai_arena", 0);
        arenaZ.budokai_fight_unlocked = false;
        arenaZ.force_pvp_mode = false;
        this._movePeerToMap(c1.peer.ws, c1.peer.info, "budokai_arena", 0, 920, false, false, true);
        this._movePeerToMap(c2.peer.ws, c2.peer.info, "budokai_arena", 0, 1480, true, false, true);
        this.budokaiMatch = {
          zone_key: this._zoneKey("budokai_arena", 0),
          p1_id: c1.uid,
          p2_id: c2.uid,
          p1_name: c1.peer.info.display_name,
          p2_name: c2.peer.info.display_name,
          phase: "arena_countdown_10s",
          unlock_at: now + 10000,
        };
        this._updateBudokaiBracketQf1(c1.peer.info.display_name, c2.peer.info.display_name, "live", "");
        this._send(c1.peer.ws, { op: "budokai_match_start", opponent_name: c2.peer.info.display_name, countdown_s: 10.0, spawn_x: 920, facing_left: false });
        this._send(c2.peer.ws, { op: "budokai_match_start", opponent_name: c1.peer.info.display_name, countdown_s: 10.0, spawn_x: 1480, facing_left: true });
      }
    }

    // 3. Enforce fighter presence across BOTH countdown and fighting phases + unlock combat after 10s
    if (this.budokaiMatch) {
      const zkey = this.budokaiMatch.zone_key;
      const z = this.zones.get(zkey);
      const p1 = this._findPeerByUserId(this.budokaiMatch.p1_id);
      const p2 = this._findPeerByUserId(this.budokaiMatch.p2_id);
      const p1Ok = Boolean(p1 && p1.info.map_id === "budokai_arena");
      const p2Ok = Boolean(p2 && p2.info.map_id === "budokai_arena");
      if (!z || !p1Ok || !p2Ok) {
        if (z) { z.budokai_fight_unlocked = false; z.force_pvp_mode = false; }
        const p1Name = this.budokaiMatch.p1_name || "P1";
        const p2Name = this.budokaiMatch.p2_name || "P2";
        const remPeer = (p1Ok && !p2Ok) ? p1 : ((p2Ok && !p1Ok) ? p2 : null);
        const remName = (p1Ok && !p2Ok) ? p1Name : ((p2Ok && !p1Ok) ? p2Name : "");
        this.budokaiMatch = null;
        if (remPeer) {
          this._updateBudokaiBracketQf1(p1Name, p2Name, "completed", remName);
          this._send(remPeer.ws, { op: "budokai_match_end", won: true, message: "Đối thủ rời sàn/ngắt kết nối — Bạn được xử THẮNG! Tự động về Sảnh chờ..." });
          this._movePeerToMap(remPeer.ws, remPeer.info, "budokai_lobby", 0, 1192, false);
          this._send(remPeer.ws, { op: "budokai_return_lobby", keep_registered: true, won: true });
        }
        this._hibernateZoneIfEmpty(zkey);
      } else if (this.budokaiMatch.phase === "arena_countdown_10s" && now >= this.budokaiMatch.unlock_at) {
        this.budokaiMatch.phase = "fighting";
        z.budokai_fight_unlocked = true;
        z.force_pvp_mode = true;
        this._send(p1.ws, { op: "budokai_fight_unlock" });
        this._send(p2.ws, { op: "budokai_fight_unlock" });
      }
    }
  }

  _zoneKey(mapId, zoneId, ownerUserId = "") {
    const m = mapId || "rocky_plateau";
    const mb = getMapBoundsAndSpawn(m);
    if (mb.personalInstance === true) {
      const soloTag = String(ownerUserId || "solo").trim() || "solo";
      return `${m}:solo:${soloTag}`;
    }
    const zcnt = Math.max(1, Number(mb.zoneCount || 20));
    const z = mb.zoned === false || zcnt <= 1 ? 0 : Math.max(0, Math.min(zcnt - 1, Number(zoneId) | 0));
    return `${m}:${z}`;
  }

  _getZone(mapId, zoneId, ownerUserId = "") {
    const m = mapId || "rocky_plateau";
    const mb = getMapBoundsAndSpawn(m);
    const isPersonal = mb.personalInstance === true;
    const zcnt = isPersonal ? 1 : Math.max(1, Number(mb.zoneCount || 20));
    const zid = isPersonal || mb.zoned === false || zcnt <= 1 ? 0 : Math.max(0, Math.min(zcnt - 1, Number(zoneId) | 0));
    const key = this._zoneKey(m, zid, ownerUserId);
    if (this.zones.has(key)) return this.zones.get(key);
    const monsters = new Map();
    const mapCfg = getMapBoundsAndSpawn(m);
    if (mapCfg.monstersEnabled) {
      for (const d of DEFAULT_MONSTERS) {
        monsters.set(d.id, {
          id: d.id,
          kind: "monster",
          character_id: d.character_id,
          x: d.x,
          y: d.y,
          zmin: d.zmin,
          zmax: d.zmax,
          hp: d.hp,
          max_hp: d.hp,
          alive: true,
          respawn_at: 0,
        });
      }
    }
    const zObj = { key, map_id: m, zone_id: zid, tick: 0, last_snapshot_ms: 0, force_pvp_mode: false, players: new Map(), monsters, sockets: new Set() };
    this.zones.set(key, zObj);
    return zObj;
  }

  _send(ws, payload) {
    try {
      ws.send(JSON.stringify(payload));
    } catch {
      // ignore closed socket
    }
  }

  _broadcastZone(z, payload) {
    const raw = JSON.stringify(payload);
    for (const sock of z.sockets) {
      try {
        sock.send(raw);
      } catch {
        // ignore closed
      }
    }
  }

  _processRespawns(z) {
    const now = Date.now();
    let changed = false;
    for (const p of z.players.values()) {
      if (!p.alive) {
        if (!p.respawn_at || p.respawn_at <= 0) {
          p.respawn_at = now + 3000;
        } else if (now >= p.respawn_at) {
          const mb = getMapBoundsAndSpawn(z.map_id);
          p.alive = true;
          p.hp = p.max_hp;
          p.x = mb.defX;
          p.y = mb.defY;
          p.act = "idle";
          p.respawn_at = 0;
          changed = true;
        }
      }
    }
    for (const m of z.monsters.values()) {
      if (!m.alive) {
        if (!m.respawn_at || m.respawn_at <= 0) {
          m.respawn_at = now + 12000;
        } else if (now >= m.respawn_at) {
          m.alive = true;
          m.hp = m.max_hp;
          m.respawn_at = 0;
          changed = true;
        }
      }
    }
    return changed;
  }

  async _scheduleNextRespawnAlarm() {
    let soonest = 0;
    for (const z of this.zones.values()) {
      if (!z.sockets || z.sockets.size === 0) continue;
      for (const p of z.players.values()) {
        if (!p.alive && p.respawn_at > 0 && (soonest === 0 || p.respawn_at < soonest)) {
          soonest = p.respawn_at;
        }
      }
      for (const m of z.monsters.values()) {
        if (!m.alive && m.respawn_at > 0 && (soonest === 0 || m.respawn_at < soonest)) {
          soonest = m.respawn_at;
        }
      }
    }
    for (const entry of this.budokaiQueue.values()) {
      if (entry.deadline_at > 0 && (soonest === 0 || entry.deadline_at < soonest)) {
        soonest = entry.deadline_at;
      }
    }
    if (this.budokaiMatch && this.budokaiMatch.phase === "arena_countdown_10s" && this.budokaiMatch.unlock_at > 0) {
      if (soonest === 0 || this.budokaiMatch.unlock_at < soonest) soonest = this.budokaiMatch.unlock_at;
    }
    if (soonest > 0 && this.state?.storage?.setAlarm) {
      try {
        await this.state.storage.setAlarm(Math.max(Date.now() + 100, soonest + 50));
      } catch {
        // ignore alarm errors in environments without DO alarm support
      }
    }
  }

  async alarm() {
    this._stepBudokaiTournament();
    for (const z of this.zones.values()) {
      if (!z.sockets || z.sockets.size === 0) continue;
      if (this._processRespawns(z)) {
        this._emitSnapshot(z);
      }
    }
    await this._scheduleNextRespawnAlarm();
  }

  _emitSnapshot(z) {
    this._processRespawns(z);
    z.tick += 1;
    z.last_snapshot_ms = Date.now();
    const entities = [];
    for (const p of z.players.values()) entities.push(serializePublicPlayer(p));
    for (const m of z.monsters.values()) entities.push({ ...m });
    this._broadcastZone(z, {
      op: "zone_snapshot",
      map_id: z.map_id,
      zone_id: z.zone_id,
      tick: z.tick,
      entities,
    });
  }

  async _verifySupabaseJwt(token) {
    if (!token || !this.env.SUPABASE_URL || !this.env.SUPABASE_ANON_KEY) return null;
    try {
      const resp = await fetch(`${this.env.SUPABASE_URL.replace(/\/+$/, "")}/auth/v1/user`, {
        method: "GET",
        headers: {
          apikey: this.env.SUPABASE_ANON_KEY,
          Authorization: `Bearer ${token}`,
        },
      });
      if (!resp.ok) return null;
      const u = await resp.json();
      if (!u?.id) return null;
      const meta = u.user_metadata || {};
      return {
        user_id: String(u.id),
        username: String(meta.username || u.email || ""),
        display_name: String(meta.display_name || "Player"),
        character_id: normalizeHeroCharacterId(meta.character_id),
        spawn_x: Number(meta.spawn_x ?? 560.0),
      };
    } catch {
      return null;
    }
  }

  _removePeer(ws) {
    const info = this.peers.get(ws);
    if (!info) return;
    const prevMap = info.map_id;
    this._releaseBudokaiSpectator(info.user_id);
    if (info.zone_key && this.zones.has(info.zone_key)) {
      const z = this.zones.get(info.zone_key);
      z.sockets.delete(ws);
      if (info.user_id && z.players.has(info.user_id)) {
        z.players.delete(info.user_id);
        this._broadcastZone(z, {
          op: "zone_leave",
          map_id: z.map_id,
          zone_id: z.zone_id,
          id: info.user_id,
        });
      }
      this._hibernateZoneIfEmpty(info.zone_key);
    }
    this.peers.delete(ws);
    if (prevMap === "budokai_arena" && this.budokaiMatch) {
      this._stepBudokaiTournament();
    }
  }

  async _handleMessage(ws, raw) {
    let pkt;
    try {
      pkt = JSON.parse(typeof raw === "string" ? raw : new TextDecoder().decode(raw));
    } catch {
      return;
    }
    if (!pkt || typeof pkt !== "object") return;
    const info = this.peers.get(ws);
    if (!info) return;
    const op = String(pkt.op || pkt.type || "");

    if (op === "auth") {
      if (info.authenticated) return;
      const token = String(pkt.token || "").trim();
      const claims = await this._verifySupabaseJwt(token);
      if (!claims) {
        this._send(ws, { op: "auth_error", reason: "invalid_supabase_jwt" });
        try { ws.close(4001, "invalid_supabase_jwt"); } catch {}
        return;
      }
      // Evict older duplicate socket for same user_id
      for (const [otherWs, otherInfo] of this.peers.entries()) {
        if (otherWs !== ws && otherInfo.user_id === claims.user_id) {
          this._removePeer(otherWs);
          try { otherWs.close(1000, "replaced_by_new_session"); } catch {}
        }
      }
      const mapId = String(pkt.map_id || "rocky_plateau").trim() || "rocky_plateau";
      const zoneId = this._resolveAvailableZoneId(mapId, Number(pkt.zone_id ?? 0), claims.user_id);
      if (zoneId < 0) {
        this._send(ws, { op: "auth_error", reason: "zone_full" });
        try { ws.close(4003, "zone_full"); } catch {}
        return;
      }
      const z = this._getZone(mapId, zoneId, claims.user_id);
      info.authenticated = true;
      info.user_id = claims.user_id;
      info.display_name = claims.display_name;
      info.character_id = claims.character_id;
      info.map_id = mapId;
      info.zone_id = zoneId;
      info.zone_key = z.key;
      z.sockets.add(ws);
      const mbAuth = getMapBoundsAndSpawn(mapId);
      const sx = Math.max(mbAuth.minX, Math.min(mbAuth.maxX, finiteNum(claims.spawn_x, mbAuth.defX)));
      const sy = mbAuth.defY;
      const initMana = claims.character_id === "songoku" ? 100 : 0;
      z.players.set(claims.user_id, {
        id: claims.user_id,
        kind: "player",
        display_name: claims.display_name,
        character_id: claims.character_id,
        x: sx,
        y: sy,
        facing_left: false,
        act: "idle",
        hp: 1500,
        max_hp: 1500,
        mana: initMana,
        max_mana: 100,
        alive: true,
        pk_tan_sat: false,
        respawn_at: 0,
        kame_cast_paid_ms: 0,
        kame_hit_targets: new Set(),
        action_cd_ms: {},
        bukadai_teleport_until_ms: 0,
      });
      this._send(ws, {
        op: "auth_ok",
        user_id: claims.user_id,
        display_name: claims.display_name,
        character_id: claims.character_id,
        map_id: mapId,
        zone_id: zoneId,
        spawn_x: sx,
        spawn_y: sy,
        ws_backend: "cloudflare_do_staging_relay",
      });
      this._emitSnapshot(z);
      return;
    }

    if (!info.authenticated) {
      this._send(ws, { op: "auth_error", reason: "not_authenticated" });
      return;
    }

    if (op === "join_zone") {
      const targetMap = String(pkt.map_id || "rocky_plateau").trim() || "rocky_plateau";
      const targetZone = this._resolveAvailableZoneId(targetMap, Number(pkt.zone_id ?? 0), info.user_id);
      const mbJoin = getMapBoundsAndSpawn(targetMap);
      if (targetZone < 0) {
        this._send(ws, { op: "zone_full", map_id: targetMap, max_players_per_zone: Number(mbJoin.maxPlayersPerZone || DEFAULT_MAX_PLAYERS_PER_ZONE) });
        return;
      }
      this._releaseBudokaiSpectator(info.user_id);
      let oldMap = "";
      let preserved = null;
      const oldZoneKey = info.zone_key;
      if (oldZoneKey && this.zones.has(oldZoneKey)) {
        const oldZ = this.zones.get(oldZoneKey);
        oldMap = String(oldZ.map_id || "");
        preserved = oldZ.players.get(info.user_id) || null;
        oldZ.players.delete(info.user_id);
        oldZ.sockets.delete(ws);
        this._broadcastZone(oldZ, { op: "zone_leave", map_id: oldZ.map_id, zone_id: oldZ.zone_id, id: info.user_id });
        this._hibernateZoneIfEmpty(oldZoneKey);
      }
      const newZ = this._getZone(targetMap, targetZone, info.user_id);
      info.map_id = targetMap;
      info.zone_id = targetZone;
      info.zone_key = newZ.key;
      newZ.sockets.add(ws);
      const hasReqSpawnX = pkt.spawn_x !== undefined && pkt.spawn_x !== null && Number.isFinite(Number(pkt.spawn_x));
      const hasReqSpawnY = pkt.spawn_y !== undefined && pkt.spawn_y !== null && Number.isFinite(Number(pkt.spawn_y));
      const minYJoin = finiteNum(mbJoin.minY, 40);
      const effX = hasReqSpawnX ? Math.max(mbJoin.minX, Math.min(mbJoin.maxX, Number(pkt.spawn_x))) : mbJoin.defX;
      const effY = hasReqSpawnY ? Math.max(minYJoin, Math.min(mbJoin.maxY, Number(pkt.spawn_y))) : mbJoin.defY;
      const hasReqFacing = typeof pkt.facing_left === "boolean";
      if (preserved) {
        preserved.spectator_side = "";
      }
      if (preserved && oldMap !== targetMap) {
        preserved.x = effX;
        preserved.y = effY;
        if (hasReqFacing) preserved.facing_left = pkt.facing_left;
        preserved.act = "idle";
        preserved.barrier_until_ms = 0;
        preserved.invuln_until_ms = 0;
        if (!preserved.alive) {
          preserved.alive = true;
          preserved.hp = preserved.max_hp || 1500;
          preserved.respawn_at = 0;
        }
      }
      if (preserved && mbJoin.peacefulZone) {
        preserved.pk_tan_sat = false;
      }
      newZ.players.set(
        info.user_id,
        preserved || {
          id: info.user_id,
          kind: "player",
          display_name: info.display_name,
          character_id: info.character_id,
          x: effX,
          y: effY,
          facing_left: hasReqFacing ? pkt.facing_left : false,
          act: "idle",
          hp: 1500,
          max_hp: 1500,
          mana: info.character_id === "songoku" ? 100 : 0,
          max_mana: 100,
          alive: true,
          pk_tan_sat: false,
          respawn_at: 0,
          kame_cast_paid_ms: 0,
          kame_hit_targets: new Set(),
          action_cd_ms: {},
          bukadai_teleport_until_ms: 0,
        }
      );
      this._send(ws, { op: "zone_joined", map_id: targetMap, zone_id: targetZone });
      this._emitSnapshot(newZ);
      if (oldMap === "budokai_arena" && targetMap !== "budokai_arena" && this.budokaiMatch) {
        this._stepBudokaiTournament();
      }
      return;
    }

    const z = this.zones.get(info.zone_key);
    if (!z) return;
    const p = z.players.get(info.user_id);
    if (!p) return;

    if (op === "budokai_register" || op === "budokai_checkin") {
      this.budokaiQueue.set(info.user_id, {
        ws,
        user_id: info.user_id,
        display_name: info.display_name,
        deadline_at: Date.now() + 10000,
      });
      this._stepBudokaiTournament();
      await this._scheduleNextRespawnAlarm();
      return;
    }

    if (op === "budokai_get_bracket") {
      if (!this.budokaiBracket) this.budokaiBracket = this._createDefaultBracket();
      this.budokaiBracket.spectator_count = this._totalBudokaiSpectators();
      this._send(ws, { op: "budokai_bracket", bracket: this.budokaiBracket });
      return;
    }

    if (op === "budokai_spectate") {
      const resp = this._assignBudokaiSpectator(ws, info, pkt.preferred_side, pkt.zone_id);
      this._send(ws, resp);
      return;
    }

    if (op === "budokai_leave_spectate") {
      this._releaseBudokaiSpectator(info.user_id);
      p.spectator_side = "";
      this._movePeerToMap(ws, info, "budokai_lobby", 0, 1192, false);
      return;
    }

    if (op === "set_pk_mode") {
      p.pk_tan_sat = this._isZonePeaceful(z) ? false : Boolean(pkt.pk_tan_sat);
      this._emitSnapshot(z);
      return;
    }

    if (op === "intent") {
      if (!p.alive) {
        if (this._processRespawns(z)) {
          this._emitSnapshot(z);
        }
        return;
      }
      if (p.spectator_side) {
        const bmin = p.spectator_side === "left" ? 484 : 1498;
        const bmax = p.spectator_side === "left" ? 902 : 1916;
        p.x = Math.round(Math.max(bmin, Math.min(bmax, finiteNum(pkt.x, p.x))) * 10) / 10;
        p.y = 506;
        p.facing_left = Boolean(pkt.facing_left ?? p.facing_left);
        p.pk_tan_sat = false;
        p.act = String(pkt.act || "idle") === "walk" ? "walk" : "idle";
        this._emitSnapshot(z);
        return;
      }
      const mb = getMapBoundsAndSpawn(z.map_id);
      const rawX = finiteNum(pkt.x, p.x);
      const rawY = finiteNum(pkt.y, p.y);
      const minY = finiteNum(mb.minY, 40);
      let rx = Math.max(mb.minX, Math.min(mb.maxX, rawX));
      let ry = Math.max(minY, Math.min(mb.maxY, rawY));
      const nowMsI = Date.now();
      const maxStep = (p.character_id === "tapion" && nowMsI <= (p.bukadai_teleport_until_ms || 0)) ? 1240 : 420;
      const distStep = Math.hypot(rx - p.x, ry - p.y);
      if (distStep > maxStep && distStep > 0) {
        const ratio = maxStep / distStep;
        rx = p.x + (rx - p.x) * ratio;
        ry = p.y + (ry - p.y) * ratio;
      }
      p.x = Math.round(rx * 10) / 10;
      p.y = Math.round(ry * 10) / 10;
      p.facing_left = Boolean(pkt.facing_left ?? p.facing_left);
      if (typeof pkt.pk_tan_sat === "boolean") {
        p.pk_tan_sat = this._isZonePeaceful(z) ? false : pkt.pk_tan_sat;
      }
      if (pkt.character_id) {
        const nextCid = normalizeHeroCharacterId(pkt.character_id);
        p.character_id = nextCid;
        info.character_id = nextCid;
      }
      const prevAct = p.act;
      const act = String(pkt.act || "idle");
      if (/^[a-z0-9_]{1,36}$/.test(act)) {
        p.act = act;
      }
      // Throttle intent broadcasts to 20Hz (50ms) unless animation action changed to prevent O(N^2) fan-out spam.
      if (p.act !== prevAct || nowMsI - (z.last_snapshot_ms || 0) >= 50) {
        this._emitSnapshot(z);
      }
      return;
    }

    if (op === "player_pve_state") {
      if (this._isZonePeaceful(z) || p.spectator_side || z.monsters.size === 0) return;
      const dmg = Math.max(0, Math.min(250, finiteNum(pkt.damage, 0)));
      if (dmg > 0 && p.alive) {
        p.hp = Math.max(0, p.hp - dmg);
        if (p.hp <= 0) {
          p.hp = 0;
          p.alive = false;
          p.act = "ko";
          p.respawn_at = Date.now() + 3000;
          await this._scheduleNextRespawnAlarm();
        }
        this._emitSnapshot(z);
      }
      return;
    }

    if (op === "defense_state") {
      if (!p.alive || p.spectator_side) return;
      if (p.character_id !== "songoku" && p.character_id !== "tapion") return;
      const dNow = Date.now();
      if (typeof pkt.barrier_active === "boolean") {
        if (pkt.barrier_active) {
          if (dNow >= Number(p.barrier_cd_until_ms || 0) && dNow >= Number(p.barrier_until_ms || 0)) {
            p.barrier_until_ms = dNow + 10500;
            p.barrier_cd_until_ms = dNow + 15000;
          }
        } else {
          p.barrier_until_ms = 0;
        }
      }
      if (typeof pkt.invuln_active === "boolean") {
        if (pkt.invuln_active) {
          if (p.character_id === "songoku" && dNow >= Number(p.invuln_cd_until_ms || 0) && dNow >= Number(p.invuln_until_ms || 0)) {
            p.invuln_until_ms = dNow + 1200;
            p.invuln_cd_until_ms = dNow + 2500;
          }
        } else {
          p.invuln_until_ms = 0;
        }
      }
      return;
    }

    if (op === "recover_heal") {
      if (!p.alive || p.spectator_side) return;
      if (p.character_id !== "songoku" && p.character_id !== "tapion") return;
      const reqHeal = Math.max(0, Math.min(120, finiteNum(pkt.amount, 0)));
      if (reqHeal <= 0) return;
      const rNow = Date.now();
      let winStart = Number(p.recover_window_start_ms || 0);
      let winHealed = Number(p.recover_window_healed || 0);
      if (winStart === 0 || rNow - winStart >= 9000) {
        winStart = rNow;
        winHealed = 0;
        p.recover_window_start_ms = winStart;
        p.recover_window_healed = 0;
      } else if (rNow - winStart > 3600) {
        return;
      }
      const remBudget = Math.max(0, 1150 - winHealed);
      const maxByTime = ((rNow - winStart) / 1000 + 0.35) * 380;
      const allowedHeal = Math.min(reqHeal, remBudget, Math.max(0, maxByTime - winHealed));
      if (allowedHeal <= 0.01) return;
      p.recover_window_healed = winHealed + allowedHeal;
      p.hp = Math.min(p.max_hp || 1500, p.hp + allowedHeal);
      this._emitSnapshot(z);
      return;
    }

    if (op === "combat_action") {
      this._stepBudokaiTournament();
      if (!p.alive) return;
      if (p.spectator_side) return;
      if (this._isZonePeaceful(z)) return;
      const action = String(pkt.action || "attack_light");
      const nowMs = Date.now();
      if (!p.action_cd_ms || typeof p.action_cd_ms !== "object") p.action_cd_ms = {};
      if (action === "kamehameha_cast") {
        if (p.character_id !== "songoku") return;
        const kLast = Number(p.action_cd_ms.kamehameha_cast || 0);
        if (kLast > 0 && nowMs - kLast < 1200) return;
        const kCost = Number(ACTION_SPECS.kamehameha.mana_cost || 80);
        if (p.mana + 0.001 < kCost) return;
        p.mana = Math.max(0, p.mana - kCost);
        p.kame_cast_paid_ms = nowMs;
        p.kame_hit_targets = new Set();
        p.action_cd_ms.kamehameha_cast = nowMs;
        this._emitSnapshot(z);
        return;
      }
      if (action === "antamina_cast") {
        if (p.character_id !== "tapion") return;
        const aCdMs = Math.round(Number(ACTION_SPECS.antamina_cast.cooldown_s || 1.8) * 1000);
        const aLast = Number(p.action_cd_ms.antamina_cast || 0);
        if (aLast > 0 && aCdMs > 0 && nowMs - aLast < aCdMs) return;
        const aCost = Number(ACTION_SPECS.antamina_cast.mana_cost || 100);
        if (p.mana + 0.001 < aCost) return;
        p.mana = Math.max(0, p.mana - aCost);
        p.antamina_cast_paid_ms = nowMs;
        p.antamina_shots_left = 7;
        p.action_cd_ms.antamina_cast = nowMs;
        this._emitSnapshot(z);
        return;
      }
      if (action === "genki_cast") {
        if (p.character_id !== "songoku") return;
        const gCdMs = Math.round(Number(ACTION_SPECS.genki_cast.cooldown_s || 12.0) * 1000);
        const gLast = Number(p.action_cd_ms.genki_cast || 0);
        if (gLast > 0 && gCdMs > 0 && nowMs - gLast < gCdMs) return;
        const gCost = Number(ACTION_SPECS.genki_cast.mana_cost || 100);
        if (p.mana + 0.001 < gCost) return;
        p.mana = Math.max(0, p.mana - gCost);
        p.genki_cast_paid_ms = nowMs;
        p.genki_hit_targets = new Set();
        p.action_cd_ms.genki_cast = nowMs;
        this._emitSnapshot(z);
        return;
      }
      const spec = ACTION_SPECS[action];
      if (!spec) return;
      if (Array.isArray(spec.allowed_characters) && spec.allowed_characters.length > 0) {
        if (!spec.allowed_characters.includes(p.character_id)) return;
      }
      const targetKind = String(pkt.target_kind || "player");
      if (targetKind !== "player" && targetKind !== "monster") return;
      const targetId = String(pkt.target_id || "").trim();
      if (!targetId || (targetKind === "player" && targetId === info.user_id)) return;
      const isMultiAoe = action === "flurry_kick" || action === "atomic_blast" || action === "mahasenko";
      const cdKey = isMultiAoe ? `${action}:${targetKind}:${targetId}` : action;
      const cdMs = Math.round(Number(spec.cooldown_s || 0) * 1000);
      if (cdMs > 0) {
        const lastActMs = Number(p.action_cd_ms[cdKey] || 0);
        if (lastActMs > 0 && nowMs - lastActMs < cdMs) return;
      }
      const target = targetKind === "player" ? z.players.get(targetId) : z.monsters.get(targetId);
      if (!target || !target.alive) return;
      if (targetKind === "player") {
        if (target.spectator_side) return;
        const canPvp = Boolean(p.pk_tan_sat) || Boolean(target.pk_tan_sat) || Boolean(z.force_pvp_mode);
        if (!canPvp) return;
        if (nowMs < Number(target.barrier_until_ms || 0) || nowMs < Number(target.invuln_until_ms || 0)) return;
      }
      if (targetKind === "monster") {
        if (!spec.unlimited_range) {
          const pad = (spec.ranged || action === "bukadai") ? 1400 : 520;
          const px = finiteNum(p.x, 0);
          if (px < (target.zmin ?? target.x) - pad || px > (target.zmax ?? target.x) + pad) return;
        }
      } else {
        if (!spec.unlimited_range) {
          const dist = Math.hypot((p.x || 0) - (target.x || 0), (p.y || 0) - (target.y || 0));
          const maxRange = Number(spec.pvp_range || 280);
          if (dist > maxRange) return;
        }
        if (spec.check_los && terrainBlocksSegment(z.map_id, p.x || 0, (p.y || 0) - 36, target.x || 0, (target.y || 0) - 36)) {
          return;
        }
      }
      if (spec.mana_cost > 0) {
        const castWin = Number(spec.cast_window_ms || 0);
        const castKey = spec.cast_key || "kame_cast_paid_ms";
        const paidMs = Number(p[castKey] || 0);
        let alreadyPaid = castWin > 0 && paidMs > 0 && nowMs - paidMs <= castWin;
        if (alreadyPaid && action === "antamina" && Number(p.antamina_shots_left || 0) <= 0) {
          alreadyPaid = false;
        }
        if (alreadyPaid && action === "genki" && p.genki_hit_targets instanceof Set && p.genki_hit_targets.has(`${targetKind}:${targetId}`)) {
          return;
        }
        if (alreadyPaid && action === "kamehameha" && p.kame_hit_targets instanceof Set && p.kame_hit_targets.has(`${targetKind}:${targetId}`)) {
          return;
        }
        if (!alreadyPaid) {
          if (p.mana + 0.001 < spec.mana_cost) return;
          p.mana = Math.max(0, p.mana - spec.mana_cost);
          if (castWin > 0) {
            p[castKey] = nowMs;
            if (action === "antamina") p.antamina_shots_left = 7;
            if (action === "genki") p.genki_hit_targets = new Set();
            if (action === "kamehameha") p.kame_hit_targets = new Set();
          }
        }
        if (action === "antamina") {
          p.antamina_shots_left = Math.max(0, Number(p.antamina_shots_left || 1) - 1);
        } else if (action === "genki") {
          if (!(p.genki_hit_targets instanceof Set)) p.genki_hit_targets = new Set();
          p.genki_hit_targets.add(`${targetKind}:${targetId}`);
        } else if (action === "kamehameha") {
          if (!(p.kame_hit_targets instanceof Set)) p.kame_hit_targets = new Set();
          p.kame_hit_targets.add(`${targetKind}:${targetId}`);
        }
      }
      if (cdMs > 0) p.action_cd_ms[cdKey] = nowMs;
      if (action === "bukadai") p.bukadai_teleport_until_ms = nowMs + 1500;
      const mbAcc = WORLD_MAP_REGISTRY[z.map_id] || WORLD_MAP_REGISTRY.rocky_plateau;
      const accDebuffPct = Math.max(0, Math.min(50, Number(mbAcc.accuracyDebuffPct || 0)));
      if (accDebuffPct > 0) {
        const accRoll = this._testAccuracyRoll >= 0 ? this._testAccuracyRoll : Math.random();
        if (accRoll >= 1.0 - accDebuffPct / 100.0) {
          this._broadcastZone(z, {
            op: "combat_event",
            map_id: z.map_id,
            zone_id: z.zone_id,
            action,
            attacker_id: info.user_id,
            target_id: targetId,
            target_kind: targetKind,
            damage: 0,
            missed: true,
            target_hp: target.hp,
            target_alive: target.alive,
            attacker_mana: p.mana,
          });
          return;
        }
      }
      let dmg = spec.max_dmg;
      if (spec.max_dmg > spec.min_dmg) {
        const safeDmg = finiteNum(pkt.damage, spec.default_dmg);
        dmg = Math.max(spec.min_dmg, Math.min(spec.max_dmg, safeDmg));
      }
      target.hp = Math.max(0, target.hp - dmg);
      if (spec.mana_delta > 0) p.mana = Math.min(p.max_mana, p.mana + spec.mana_delta);
      let budokaiKoFinish = false;
      if (target.hp <= 0) {
        target.alive = false;
        target.respawn_at = Date.now() + (targetKind === "player" ? 3000 : 12000);
        if (targetKind === "player") {
          target.act = "ko";
          target.barrier_until_ms = 0;
          target.invuln_until_ms = 0;
        }
        await this._scheduleNextRespawnAlarm();
        if (targetKind === "player" && z.map_id === "budokai_arena" && this.budokaiMatch && this.budokaiMatch.phase === "fighting") {
          budokaiKoFinish = true;
        }
      }
      // Broadcast lethal combat_event BEFORE relocating Budokai fighters so both clients receive the KO hit!
      this._broadcastZone(z, {
        op: "combat_event",
        map_id: z.map_id,
        zone_id: z.zone_id,
        action,
        attacker_id: info.user_id,
        target_id: targetId,
        target_kind: targetKind,
        damage: dmg,
        target_hp: target.hp,
        target_alive: target.alive,
        attacker_mana: p.mana,
      });
      if (budokaiKoFinish) {
        z.budokai_fight_unlocked = false;
        z.force_pvp_mode = false;
        const loserPeer = this._findPeerByUserId(targetId);
        const winnerPeer = this._findPeerByUserId(info.user_id);
        this._updateBudokaiBracketQf1(this.budokaiMatch.p1_name, this.budokaiMatch.p2_name, "completed", p.display_name || "Người thắng");
        this.budokaiMatch = null;
        if (winnerPeer) {
          this._send(winnerPeer.ws, { op: "budokai_match_end", won: true, message: "CHIẾN THẮNG! Tự động rời sàn về Sảnh chờ ghép trận tiếp theo..." });
          this._movePeerToMap(winnerPeer.ws, winnerPeer.info, "budokai_lobby", 0, 1192, false);
          this._send(winnerPeer.ws, { op: "budokai_return_lobby", keep_registered: true, won: true });
        }
        if (loserPeer) {
          this._send(loserPeer.ws, { op: "budokai_match_end", won: false, message: "Bạn đã thua trận! Tự động quay về Sảnh chờ..." });
          this._movePeerToMap(loserPeer.ws, loserPeer.info, "budokai_lobby", 0, 1192, false);
          this._send(loserPeer.ws, { op: "budokai_return_lobby", keep_registered: false, won: false });
        }
        this._hibernateZoneIfEmpty(z.key);
      } else {
        this._emitSnapshot(z);
      }
    }
  }

  async fetch(request) {
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response("Expected WebSocket upgrade", { status: 426 });
    }
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    server.accept();
    this.peers.set(server, {
      authenticated: false,
      user_id: "",
      display_name: "",
      character_id: DEFAULT_HERO_CID,
      map_id: "rocky_plateau",
      zone_id: 0,
      zone_key: "",
    });
    server.addEventListener("message", (evt) => {
      this._handleMessage(server, evt.data);
    });
    server.addEventListener("close", () => this._removePeer(server));
    server.addEventListener("error", () => this._removePeer(server));
    return new Response(null, { status: 101, webSocket: client });
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const path = url.pathname;
    const origin = url.origin;
    const wsBackend = env.GODOT_WS_ORIGIN ? "godot_headless_origin" : "cloudflare_do_staging_relay";

    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    if (path === "/api/alpha/login") {
      return handleAlphaLogin(request, env, origin);
    }

    if (path === "/api/health") {
      const manifest = await readManifest(env);
      return jsonResp({
        ok: true,
        service: "dr7-alpha-staging",
        version: manifest?.version || null,
        commit_short: manifest?.commit_short || null,
        r2_ready: Boolean(manifest),
        supabase_configured: Boolean(env.SUPABASE_URL && env.SUPABASE_ANON_KEY),
        ws_backend: wsBackend,
        godot_ws_origin_configured: Boolean(env.GODOT_WS_ORIGIN),
        geo_block_active: false,
      });
    }

    if (path === "/manifest.json") {
      const manifest = await readManifest(env);
      if (!manifest) return jsonResp({ error: "manifest_not_found" }, 404);
      return jsonResp(manifest, 200, { "Cache-Control": "no-store, no-cache, must-revalidate" });
    }

    if (path === "/ws") {
      if (env.GODOT_WS_ORIGIN) {
        const target = new URL(env.GODOT_WS_ORIGIN);
        target.search = url.search;
        return fetch(new Request(target.toString(), request));
      }
      const roomId = env.ZONE_ROOMS.idFromName("alpha-global-hub");
      const stub = env.ZONE_ROOMS.get(roomId);
      return stub.fetch(request);
    }

    if (path === "/" || path === "/index.html") {
      const manifest = await readManifest(env);
      return new Response(renderPortalHtml(manifest, origin, wsBackend), {
        status: 200,
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "no-store, no-cache, must-revalidate",
        },
      });
    }

    if (path === "/download/apk" || path === "/download/dr7-studio-debug.apk") {
      const manifest = await readManifest(env);
      const apk = manifest?.artifacts?.apk;
      if (!apk?.r2_key) return new Response("APK not available", { status: 404 });
      return serveR2Object(env, apk.r2_key, {
        method: request.method,
        contentType: "application/vnd.android.package-archive",
        downloadName: "dr7-studio-debug.apk",
        sha256: apk.sha256,
        extraHeaders: { "X-DR7-Build-Commit": manifest.commit_short || "" },
      });
    }

    if (path === "/download/ipa" || path === "/download/dr7-studio-unsigned.ipa") {
      const manifest = await readManifest(env);
      const ipa = manifest?.artifacts?.ipa;
      if (!ipa?.r2_key) return new Response("IPA not available", { status: 404 });
      return serveR2Object(env, ipa.r2_key, {
        method: request.method,
        contentType: "application/octet-stream",
        downloadName: "dr7-studio-unsigned.ipa",
        sha256: ipa.sha256,
        extraHeaders: {
          "X-DR7-Build-Commit": manifest.commit_short || "",
          "X-DR7-Signing-Status": "unsigned",
        },
      });
    }

    if (path === "/download/windows" || path === "/download/dr7-studio-setup.exe") {
      const manifest = await readManifest(env);
      const win = manifest?.artifacts?.windows;
      if (!win?.r2_key) return new Response("Windows setup.exe not available", { status: 404 });
      const ver = manifest?.version || "alpha";
      return serveR2Object(env, win.r2_key, {
        method: request.method,
        contentType: "application/vnd.microsoft.portable-executable",
        downloadName: `DR7-Studio-v${ver}-Setup.exe`,
        sha256: win.sha256,
        extraHeaders: {
          "X-DR7-Build-Commit": manifest.commit_short || "",
          "X-DR7-Signing-Status": "unsigned",
        },
      });
    }

    if (path === "/play" || path === "/play/") {
      const manifest = await readManifest(env);
      const webTag = manifest?.artifacts?.web?.pck_sha256 ? manifest.artifacts.web.pck_sha256.slice(0, 12) : "latest";
      return Response.redirect(`${origin}/play/v/${webTag}/index.html`, 302);
    }

    if (path.startsWith("/play/")) {
      const manifest = await readManifest(env);
      const webPrefix = manifest?.artifacts?.web?.r2_prefix;
      if (!webPrefix) return new Response("Godot Web build not available", { status: 404 });
      const pckSha = manifest?.artifacts?.web?.pck_sha256 || "";
      const webTag = pckSha ? pckSha.slice(0, 12) : "latest";
      let rel = path.slice("/play/".length);
      // Support cache-busted versioned namespace: /play/v/<pck_hash12>/<file>
      if (rel.startsWith("v/")) {
        const parts = rel.split("/");
        if (parts.length < 3 || !parts[1]) {
          return Response.redirect(`${origin}/play/v/${webTag}/index.html`, 302);
        }
        rel = parts.slice(2).join("/");
      }
      if (!rel || rel.includes("..") || rel.startsWith("/")) {
        return new Response("Invalid path", { status: 400 });
      }
      // Replace Godot's cache-first PWA service worker on staging with an immediate self-purging SW
      // so browsers with an older SW cached under /play/ immediately wipe stale index.pck caches.
      if (rel === "index.service.worker.js") {
        return new Response(request.method === "HEAD" ? null : SW_SELF_PURGE_JS, {
          status: 200,
          headers: corsHeaders({
            "Content-Type": "application/javascript; charset=utf-8",
            "Cache-Control": "no-store, no-cache, must-revalidate",
            "X-DR7-PCK-SHA256": pckSha,
          }),
        });
      }
      if (rel === "index.html") {
        const obj = await env.ARTIFACTS.get(`${webPrefix}/index.html`);
        if (!obj) return new Response("Artifact not found", { status: 404, headers: corsHeaders() });
        let html = await obj.text();
        // Disable Godot PWA serviceWorker registration on staging & purge any old SW/CacheStorage
        html = html.replace('"serviceWorker":"index.service.worker.js"', '"serviceWorker":""');
        html = html.replace("</head>", `${CLIENT_SW_CLEANUP_SNIPPET}\n</head>`);
        return new Response(request.method === "HEAD" ? null : html, {
          status: 200,
          headers: corsHeaders({
            "Content-Type": "text/html; charset=utf-8",
            "Cache-Control": "no-store, no-cache, must-revalidate",
            "X-DR7-PCK-SHA256": pckSha,
          }),
        });
      }
      return serveR2Object(env, `${webPrefix}/${rel}`, {
        method: request.method,
        contentType: getMime(rel),
        cacheControl: "no-store, no-cache, must-revalidate",
        extraHeaders: { "X-DR7-PCK-SHA256": pckSha },
      });
    }

    return new Response("Not Found", { status: 404 });
  },
};
