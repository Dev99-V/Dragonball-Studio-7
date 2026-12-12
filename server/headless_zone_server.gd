extends SceneTree
## Phase 1 Authoritative Godot 4.7.2 Headless Dedicated WebSocket Server (ADR-0001).
## - Supports lazy 700-zone sharding (idle zones sleep at 0 CPU; active zones tick at 20Hz).
## - Loads exact Rocky Plateau bounds & 4 steps from assets/maps/rocky_plateau/arena-stage.json.
## - Verifies signed alpha session tokens (HMAC-SHA256) or Supabase JWT (/auth/v1/user).
## - Authoritatively simulates 2+ Drum players ("Vinh" & "Thái") + 14 zone monsters, PvP & PvE combat,
##   Mana enforcement, terrain LOS, zone switching, and monotonic snapshot ticks across reconnects.

const STAGE_JSON_PATH := "res://assets/maps/rocky_plateau/arena-stage.json"
const BALANCE_JSON_PATH := "res://assets/config/character_balance.json"
const WorldMapRegistryScript := preload("res://scenes/runtime/WorldMapRegistry.gd")
const SNAPSHOT_INTERVAL_S := 0.05 # 20 Hz
const MAX_ZONES_PER_MAP := 20
const MAX_PLAYERS_PER_ZONE := 20
const BUDOKAI_SPECTATOR_SIDE_CAP := 10
const BUDOKAI_SPECTATOR_ZONE_CAP := 20
const PLAYER_MAX_HP := 1500.0
const PLAYER_MAX_MANA := 100.0
const PLAYER_RESPAWN_S := 3.0
const MONSTER_RESPAWN_S := 12.0

const DAMAGE_TABLE := {
	"attack_light": 200.0,
	"attack_heavy": 320.0,
	"power_up": 400.0,
	"goku_light": 15.0,
	"goku_heavy": 50.0,
	"goku_gold_slash": 60.0,
	"flurry_kick": 30.0,
	"atomic_blast": 55.0,
	"kamehameha": 360.0,
	"genki_cast": 0.0,
	"genki": 400.0,
	"kentaima": 60.0,
	"mahasenko": 65.0,
	"antamina_cast": 0.0,
	"antamina": 80.0,
	"bukadai": 85.0,
}

const ACTION_SPECS := {
	"attack_light": {"min_dmg": 200.0, "max_dmg": 200.0, "default_dmg": 200.0, "mana_delta": 20.0, "mana_cost": 0.0, "ranged": false, "pvp_range": 280.0, "check_los": false},
	"attack_heavy": {"min_dmg": 320.0, "max_dmg": 320.0, "default_dmg": 320.0, "mana_delta": 20.0, "mana_cost": 0.0, "ranged": false, "pvp_range": 280.0, "check_los": false},
	"power_up": {"min_dmg": 400.0, "max_dmg": 400.0, "default_dmg": 400.0, "mana_delta": 0.0, "mana_cost": 100.0, "ranged": true, "pvp_range": 1400.0, "check_los": true},
	"goku_light": {"min_dmg": 10.0, "max_dmg": 20.0, "default_dmg": 15.0, "mana_delta": 20.0, "mana_cost": 0.0, "ranged": false, "pvp_range": 280.0, "check_los": false},
	"goku_heavy": {"min_dmg": 50.0, "max_dmg": 50.0, "default_dmg": 50.0, "mana_delta": 20.0, "mana_cost": 0.0, "ranged": false, "pvp_range": 280.0, "check_los": false},
	"goku_gold_slash": {"min_dmg": 60.0, "max_dmg": 60.0, "default_dmg": 60.0, "mana_delta": 20.0, "mana_cost": 0.0, "ranged": false, "pvp_range": 280.0, "check_los": false},
	"flurry_kick": {"min_dmg": 30.0, "max_dmg": 30.0, "default_dmg": 30.0, "mana_delta": 8.0, "mana_cost": 0.0, "ranged": false, "pvp_range": 300.0, "check_los": false},
	"atomic_blast": {"min_dmg": 55.0, "max_dmg": 55.0, "default_dmg": 55.0, "mana_delta": 0.0, "mana_cost": 0.0, "ranged": true, "pvp_range": 1400.0, "check_los": false},
	"kamehameha": {"min_dmg": 360.0, "max_dmg": 360.0, "default_dmg": 360.0, "mana_delta": 0.0, "mana_cost": 80.0, "cast_window_ms": 5000, "cast_key": "kame_cast_paid_ms", "ranged": true, "pvp_range": 1400.0, "check_los": true},
	"genki_cast": {"min_dmg": 0.0, "max_dmg": 0.0, "default_dmg": 0.0, "mana_delta": 0.0, "mana_cost": 100.0, "ranged": true, "pvp_range": 1050.0, "check_los": false},
	"genki": {"min_dmg": 400.0, "max_dmg": 500.0, "default_dmg": 400.0, "mana_delta": 0.0, "mana_cost": 100.0, "cast_window_ms": 9500, "cast_key": "genki_cast_paid_ms", "ranged": true, "pvp_range": 1050.0, "check_los": false},
	"kentaima": {"min_dmg": 60.0, "max_dmg": 60.0, "default_dmg": 60.0, "mana_delta": 10.0, "mana_cost": 0.0, "ranged": true, "pvp_range": 1240.0, "check_los": true},
	"mahasenko": {"min_dmg": 65.0, "max_dmg": 65.0, "default_dmg": 65.0, "mana_delta": 10.0, "mana_cost": 0.0, "ranged": true, "pvp_range": 1240.0, "check_los": true},
	"antamina_cast": {"min_dmg": 0.0, "max_dmg": 0.0, "default_dmg": 0.0, "mana_delta": 0.0, "mana_cost": 100.0, "ranged": true, "pvp_range": 99999.0, "unlimited_range": true, "check_los": false},
	"antamina": {"min_dmg": 80.0, "max_dmg": 104.0, "default_dmg": 80.0, "mana_delta": 0.0, "mana_cost": 100.0, "cast_window_ms": 8500, "cast_key": "antamina_cast_paid_ms", "max_hits_per_cast": 7, "ranged": true, "pvp_range": 99999.0, "unlimited_range": true, "check_los": false},
	"bukadai": {"min_dmg": 85.0, "max_dmg": 85.0, "default_dmg": 85.0, "mana_delta": 15.0, "mana_cost": 0.0, "ranged": false, "pvp_range": 1240.0, "check_los": false},
}

const DEFAULT_MONSTER_SLOTS := [
	{"id": "g0", "character_id": "chilopoda", "hp": 1300.0, "x": 330.0, "y": 840.0, "zmin": -103.0, "zmax": 766.0},
	{"id": "g1", "character_id": "spinosaurus", "hp": 1500.0, "x": 1160.0, "y": 840.0, "zmin": 730.0, "zmax": 1590.0},
	{"id": "g2", "character_id": "tasmanian_king_crab", "hp": 1300.0, "x": 1990.0, "y": 840.0, "zmin": 1560.0, "zmax": 2430.0},
	{"id": "g3", "character_id": "t_rex", "hp": 1800.0, "x": 3270.0, "y": 890.0, "zmin": 2900.0, "zmax": 3640.0},
	{"id": "g4", "character_id": "sarcosuchus", "hp": 1500.0, "x": 4125.0, "y": 945.0, "zmin": 3750.0, "zmax": 4490.0},
	{"id": "g5", "character_id": "dilophosaurus", "hp": 1300.0, "x": 5180.0, "y": 975.0, "zmin": 4790.0, "zmax": 5500.0},
	{"id": "g6", "character_id": "spinosaurus", "hp": 1500.0, "x": 5960.0, "y": 1030.0, "zmin": 5610.0, "zmax": 6310.0},
	{"id": "f0", "character_id": "bat_chiroptera", "hp": 900.0, "x": 330.0, "y": 240.0, "zmin": -190.0, "zmax": 855.0},
	{"id": "f1", "character_id": "pteranodon", "hp": 1000.0, "x": 1160.0, "y": 240.0, "zmin": 635.0, "zmax": 1685.0},
	{"id": "f2", "character_id": "floating_camera", "hp": 800.0, "x": 1990.0, "y": 240.0, "zmin": 1465.0, "zmax": 2515.0},
	{"id": "f3", "character_id": "bat_chiroptera", "hp": 900.0, "x": 3270.0, "y": 260.0, "zmin": 2745.0, "zmax": 3795.0},
	{"id": "f4", "character_id": "pteranodon", "hp": 1000.0, "x": 4125.0, "y": 280.0, "zmin": 3600.0, "zmax": 4540.0},
	{"id": "f5", "character_id": "floating_camera", "hp": 800.0, "x": 5180.0, "y": 300.0, "zmin": 4740.0, "zmax": 5560.0},
	{"id": "f6", "character_id": "bat_chiroptera", "hp": 900.0, "x": 5960.0, "y": 320.0, "zmin": 5560.0, "zmax": 6360.0},
]

var bind_host: String = "0.0.0.0"
var bind_port: int = 8788
var budokai_queue: Dictionary = {} # user_id -> { pid, user_id, display_name, deadline_ms }
var budokai_match: Dictionary = {} # { zone_key, p1_id, p2_id, phase, unlock_ms }
var budokai_spectator_zones: Dictionary = {} # zone_id -> { "left": Array[String], "right": Array[String] }
var budokai_bracket: Dictionary = {}
var hmac_secret: String = ""
var supabase_url: String = ""
var supabase_anon_key: String = ""

var tcp_server: TCPServer = TCPServer.new()
var peers: Dictionary = {} # peer_id -> Dictionary
var next_peer_id: int = 1
var zones: Dictionary = {} # "map_id:zone_id" -> Dictionary
var _tick_accum_s: float = 0.0
var _last_usec: int = 0
var _stage_left_x: float = -240.0
var _stage_right_x: float = 6360.0
var _stage_ground_y: float = 840.0
var test_accuracy_roll: float = -1.0
var _stage_steps: Array[Dictionary] = []
var _maps_geo: Dictionary = {}
var _action_specs: Dictionary = {}
var _monster_hp_by_cid: Dictionary = {}
var _player_max_hp: float = PLAYER_MAX_HP
var _player_max_mana: float = PLAYER_MAX_MANA
var _player_respawn_s: float = PLAYER_RESPAWN_S
var _monster_respawn_s: float = MONSTER_RESPAWN_S


func _init() -> void:
	_parse_args()
	_load_balance_config()
	_load_stage_geometry()
	var err := tcp_server.listen(bind_port, bind_host)
	if err != OK:
		printerr("[server][FAIL] Unable to listen on %s:%d (err=%d)" % [bind_host, bind_port, err])
		quit(1)
		return
	_last_usec = Time.get_ticks_usec()
	print("[server][OK] DR7-Studio Godot 4.7.2 Headless Zone Server listening on ws://%s:%d" % [bind_host, bind_port])


func _parse_args() -> void:
	hmac_secret = OS.get_environment("DR7_ALPHA_SESSION_SECRET")
	supabase_url = OS.get_environment("DR7_SUPABASE_URL").trim_suffix("/")
	supabase_anon_key = OS.get_environment("DR7_SUPABASE_ANON_KEY")
	var env_port := OS.get_environment("DR7_WS_PORT")
	if not env_port.is_empty() and env_port.is_valid_int():
		bind_port = int(env_port)
	var args := OS.get_cmdline_user_args()
	var all_args := OS.get_cmdline_args()
	var merged: PackedStringArray = all_args + args
	var i := 0
	while i < merged.size():
		var a := merged[i]
		if a == "--port" and i + 1 < merged.size() and merged[i + 1].is_valid_int():
			bind_port = int(merged[i + 1])
			i += 2
			continue
		elif a == "--host" and i + 1 < merged.size():
			bind_host = merged[i + 1]
			i += 2
			continue
		elif a == "--secret" and i + 1 < merged.size():
			hmac_secret = merged[i + 1]
			i += 2
			continue
		i += 1


func _load_balance_config() -> void:
	_action_specs = ACTION_SPECS.duplicate(true)
	_monster_hp_by_cid.clear()
	_player_max_hp = PLAYER_MAX_HP
	_player_max_mana = PLAYER_MAX_MANA
	_player_respawn_s = PLAYER_RESPAWN_S
	_monster_respawn_s = MONSTER_RESPAWN_S
	if not FileAccess.file_exists(BALANCE_JSON_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BALANCE_JSON_PATH))
	if not (parsed is Dictionary):
		return
	var g: Variant = parsed.get("global", {})
	if g is Dictionary:
		_player_respawn_s = float(g.get("player_respawn_s", PLAYER_RESPAWN_S))
		_monster_respawn_s = float(g.get("monster_respawn_s", MONSTER_RESPAWN_S))
	var specs: Variant = parsed.get("action_specs", {})
	if specs is Dictionary and not specs.is_empty():
		_action_specs = specs.duplicate(true)
	var chars: Variant = parsed.get("characters", {})
	if chars is Dictionary:
		var goku_c: Variant = chars.get("songoku", {})
		if goku_c is Dictionary:
			var gb: Variant = goku_c.get("base_stats", {})
			if gb is Dictionary:
				_player_max_hp = float(gb.get("max_hp", PLAYER_MAX_HP))
				_player_max_mana = float(gb.get("max_mana", PLAYER_MAX_MANA))
		for cid_k in chars.keys():
			var c_val: Variant = chars[cid_k]
			if c_val is Dictionary:
				var cb: Variant = c_val.get("base_stats", {})
				if cb is Dictionary and cb.has("max_hp"):
					_monster_hp_by_cid[str(cid_k)] = float(cb["max_hp"])


func _load_stage_geometry() -> void:
	_maps_geo = WorldMapRegistryScript.load_all_server_map_geometries()
	var def_geo := _get_map_geo("rocky_plateau")
	if not def_geo.is_empty():
		_stage_left_x = float(def_geo.get("left_x", -240.0))
		_stage_right_x = float(def_geo.get("right_x", 6360.0))
		_stage_ground_y = float(def_geo.get("ground_y", 840.0))
		_stage_steps.clear()
		for sp in def_geo.get("specs", []):
			if sp is Dictionary:
				_stage_steps.append(sp)
		return
	if not FileAccess.file_exists(STAGE_JSON_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(STAGE_JSON_PATH))
	if not (parsed is Dictionary):
		return
	var gp: Dictionary = parsed.get("gameplay", {})
	_stage_ground_y = float(gp.get("ground_y", 840.0))
	var ext: Dictionary = parsed.get("map", {}).get("extended_map", {})
	var wb: Dictionary = ext.get("world_bounds", {})
	_stage_left_x = float(wb.get("left_x", -240.0))
	_stage_right_x = float(wb.get("right_x", 6360.0))
	_stage_steps.clear()
	var prev_y := _stage_ground_y
	for st in ext.get("steps", []):
		if st is Dictionary:
			var lower_y := _stage_ground_y + float(st.get("drop_y", 0.0))
			_stage_steps.append({
				"drop_x": float(st.get("drop_x", 0.0)),
				"wall_x": float(st.get("wall_x", 0.0)),
				"upper_y": prev_y,
				"lower_y": lower_y,
			})
			prev_y = lower_y


func _get_map_geo(map_id: String) -> Dictionary:
	var key := map_id.strip_edges()
	if _maps_geo.has(key):
		return _maps_geo[key]
	if _maps_geo.has("rocky_plateau"):
		return _maps_geo["rocky_plateau"]
	return {}


func _terrain_surface_y_at(world_x: float) -> float:
	return _terrain_surface_y_for_map("rocky_plateau", world_x)


func _terrain_blocks_segment(from_pos: Vector2, to_pos: Vector2) -> bool:
	return _terrain_blocks_segment_for_map("rocky_plateau", from_pos, to_pos)


func _terrain_surface_y_for_map(map_id: String, world_x: float) -> float:
	var geo := _get_map_geo(map_id)
	if not geo.is_empty():
		return WorldMapRegistryScript.surface_y_for_geometry(geo, world_x)
	return _stage_ground_y


func _terrain_blocks_segment_for_map(map_id: String, from_pos: Vector2, to_pos: Vector2) -> bool:
	var geo := _get_map_geo(map_id)
	if not geo.is_empty():
		return WorldMapRegistryScript.blocks_segment_for_geometry(geo, from_pos, to_pos)
	return false


func _zone_key(map_id: String, zone_id: int, owner_uid: String = "") -> String:
	var geo := _get_map_geo(map_id)
	if bool(geo.get("personal_instance", false)):
		var solo_tag := owner_uid.strip_edges()
		if solo_tag.is_empty():
			solo_tag = "solo"
		return "%s:solo:%s" % [map_id, solo_tag]
	var zcnt := maxi(1, int(geo.get("zone_count", MAX_ZONES_PER_MAP)))
	var zoned := bool(geo.get("zoned", true))
	var zid := 0 if (not zoned or zcnt <= 1) else clampi(zone_id, 0, zcnt - 1)
	return "%s:%d" % [map_id, zid]


func _resolve_available_zone_id(map_id: String, requested_zone: int, exclude_uid: String = "") -> int:
	var geo := _get_map_geo(map_id)
	if bool(geo.get("personal_instance", false)):
		return 0
	var zoned := bool(geo.get("zoned", true))
	var zcnt := maxi(1, int(geo.get("zone_count", MAX_ZONES_PER_MAP)))
	var cap := maxi(1, int(geo.get("max_players_per_zone", MAX_PLAYERS_PER_ZONE)))
	if not zoned or zcnt <= 1:
		var single_key := "%s:0" % map_id
		if not zones.has(single_key):
			return 0
		var sz: Dictionary = zones[single_key]
		var sp_d: Dictionary = sz.get("players", {})
		var scnt := sp_d.size()
		if not exclude_uid.is_empty() and sp_d.has(exclude_uid):
			scnt -= 1
		return 0 if scnt < cap else -1
	var base_zid := clampi(requested_zone, 0, zcnt - 1)
	for offset in range(zcnt):
		var cand := (base_zid + offset) % zcnt
		var key := "%s:%d" % [map_id, cand]
		if not zones.has(key):
			return cand
		var z: Dictionary = zones[key]
		var players_d: Dictionary = z.get("players", {})
		var cnt := players_d.size()
		if not exclude_uid.is_empty() and players_d.has(exclude_uid):
			cnt -= 1
		if cnt < cap:
			return cand
	return -1


func _hibernate_zone_if_empty(zkey: String) -> void:
	if zkey.is_empty() or not zones.has(zkey):
		return
	var z: Dictionary = zones[zkey]
	if (z.get("peer_ids", []) as Array).is_empty() and (z.get("players", {}) as Dictionary).is_empty():
		if not budokai_match.is_empty() and str(budokai_match.get("zone_key", "")) == zkey:
			return
		var zgeo := _get_map_geo(str(z.get("map_id", "rocky_plateau")))
		if bool(zgeo.get("idle_zone_hibernation", true)):
			zones.erase(zkey)


func _ensure_budokai_bracket() -> Dictionary:
	if not budokai_bracket.is_empty():
		return budokai_bracket
	budokai_bracket = {
		"tournament_name": "Đại hội Võ thuật Thế giới",
		"current_round_label": "Vòng Tứ Kết · Trực tiếp",
		"spectator_count": _total_budokai_spectators(),
		"spectator_zone_cap": BUDOKAI_SPECTATOR_ZONE_CAP,
		"quarterfinals": [
			{"id": "QF1", "branch": "Tứ Kết 1 · Nhánh Trái", "p1": "Chờ thí sinh", "p2": "Chờ thí sinh", "status": "pending", "winner": ""},
			{"id": "QF2", "branch": "Tứ Kết 2 · Nhánh Trái", "p1": "Piccolo", "p2": "Krillin", "status": "completed", "winner": "Piccolo"},
			{"id": "QF3", "branch": "Tứ Kết 3 · Nhánh Phải", "p1": "Tapion", "p2": "Tenshinhan", "status": "live", "winner": ""},
			{"id": "QF4", "branch": "Tứ Kết 4 · Nhánh Phải", "p1": "Yamcha", "p2": "Drum", "status": "completed", "winner": "Drum"},
		],
		"semifinals": [
			{"id": "SF1", "branch": "Bán Kết 1 · Nhánh Trái", "p1": "Thắng TK1", "p2": "Piccolo", "status": "pending", "winner": ""},
			{"id": "SF2", "branch": "Bán Kết 2 · Nhánh Phải", "p1": "Thắng TK3", "p2": "Drum", "status": "pending", "winner": ""},
		],
		"final_match": {"id": "FIN", "branch": "Chung Kết", "p1": "Thắng BK1", "p2": "Thắng BK2", "status": "pending", "winner": ""},
		"champion": "",
	}
	return budokai_bracket


func _total_budokai_spectators() -> int:
	var total := 0
	for z_val in budokai_spectator_zones.values():
		var zd := z_val as Dictionary
		total += (zd.get("left", []) as Array).size() + (zd.get("right", []) as Array).size()
	return total


func _update_budokai_bracket_qf1(p1_name: String, p2_name: String, status_code: String, winner_name: String) -> void:
	_ensure_budokai_bracket()
	var qf: Array = budokai_bracket.get("quarterfinals", [])
	var sf: Array = budokai_bracket.get("semifinals", [])
	if qf.size() > 0 and qf[0] is Dictionary:
		var m0 := qf[0] as Dictionary
		if not p1_name.is_empty():
			m0["p1"] = p1_name
		if not p2_name.is_empty():
			m0["p2"] = p2_name
		m0["status"] = status_code
		m0["winner"] = winner_name
		qf[0] = m0
	if sf.size() > 0 and sf[0] is Dictionary:
		var s0 := sf[0] as Dictionary
		s0["p1"] = winner_name if not winner_name.is_empty() else "Thắng TK1"
		sf[0] = s0
	budokai_bracket["quarterfinals"] = qf
	budokai_bracket["semifinals"] = sf
	budokai_bracket["spectator_count"] = _total_budokai_spectators()


func _release_budokai_spectator(uid: String) -> void:
	if uid.is_empty():
		return
	var empty_zids: Array = []
	for zid_v in budokai_spectator_zones.keys():
		var bucket: Dictionary = budokai_spectator_zones[zid_v]
		var l_arr: Array = bucket.get("left", [])
		var r_arr: Array = bucket.get("right", [])
		l_arr.erase(uid)
		r_arr.erase(uid)
		if l_arr.is_empty() and r_arr.is_empty():
			empty_zids.append(zid_v)
	for ez in empty_zids:
		budokai_spectator_zones.erase(ez)


func _assign_budokai_spectator(pid: int, preferred_side: String = "", requested_zone: int = 0) -> Dictionary:
	if not peers.has(pid):
		return {}
	var pinfo: Dictionary = peers[pid]
	var uid := str(pinfo.get("user_id", ""))
	_release_budokai_spectator(uid)
	var geo := _get_map_geo("budokai_arena")
	var max_spec_zones := maxi(1, int(geo.get("zone_count", 10)))
	var base_zid := clampi(requested_zone, 0, max_spec_zones - 1)
	var pref := preferred_side.strip_edges().to_lower()
	var chosen_zid := base_zid
	var chosen_side := "left"
	var found := false
	for offset in range(max_spec_zones):
		var cand := (base_zid + offset) % max_spec_zones
		var bucket: Dictionary = budokai_spectator_zones.get(cand, {"left": [], "right": []})
		var l_arr: Array = bucket.get("left", [])
		var r_arr: Array = bucket.get("right", [])
		if l_arr.size() + r_arr.size() >= BUDOKAI_SPECTATOR_ZONE_CAP:
			continue
		if pref == "right" and r_arr.size() < BUDOKAI_SPECTATOR_SIDE_CAP:
			chosen_zid = cand
			chosen_side = "right"
			found = true
			break
		if pref == "left" and l_arr.size() < BUDOKAI_SPECTATOR_SIDE_CAP:
			chosen_zid = cand
			chosen_side = "left"
			found = true
			break
		if l_arr.size() < BUDOKAI_SPECTATOR_SIDE_CAP:
			chosen_zid = cand
			chosen_side = "left"
			found = true
			break
		if r_arr.size() < BUDOKAI_SPECTATOR_SIDE_CAP:
			chosen_zid = cand
			chosen_side = "right"
			found = true
			break
	if not found:
		return {
			"full": true,
			"message": "Toàn bộ khán đài đã kín chỗ (%d khu × %d khán giả)!" % [max_spec_zones, BUDOKAI_SPECTATOR_ZONE_CAP],
		}
	if not budokai_spectator_zones.has(chosen_zid):
		budokai_spectator_zones[chosen_zid] = {"left": [], "right": []}
	var final_b: Dictionary = budokai_spectator_zones[chosen_zid]
	(final_b[chosen_side] as Array).append(uid)
	_switch_peer_zone(pid, "budokai_arena", chosen_zid, true, true)
	var zkey := _zone_key("budokai_arena", chosen_zid)
	if zones.has(zkey) and zones[zkey]["players"].has(uid):
		var pd: Dictionary = zones[zkey]["players"][uid]
		pd["spectator_side"] = chosen_side
		pd["x"] = 692.0 if chosen_side == "left" else 1708.0
		pd["y"] = 506.0
		pd["facing_left"] = (chosen_side == "right")
		pd["pk_tan_sat"] = false
		pd["act"] = "idle"
		_emit_zone_snapshot(zones[zkey])
	return {
		"side": chosen_side,
		"zone_id": chosen_zid,
		"left_count": (final_b["left"] as Array).size(),
		"right_count": (final_b["right"] as Array).size(),
		"zone_cap": BUDOKAI_SPECTATOR_ZONE_CAP,
		"side_cap": BUDOKAI_SPECTATOR_SIDE_CAP,
	}


func _get_or_create_zone(map_id: String, zone_id: int, owner_uid: String = "") -> Dictionary:
	var geo := _get_map_geo(map_id)
	var is_personal := bool(geo.get("personal_instance", false))
	var zcnt := 1 if is_personal else maxi(1, int(geo.get("zone_count", MAX_ZONES_PER_MAP)))
	var zoned := (not is_personal) and bool(geo.get("zoned", true))
	var zid := 0 if (is_personal or not zoned or zcnt <= 1) else clampi(zone_id, 0, zcnt - 1)
	var key := _zone_key(map_id, zid, owner_uid)
	if zones.has(key):
		return zones[key]
	var mons := {}
	var monsters_on := bool(geo.get("monsters_enabled", map_id == "rocky_plateau"))
	if monsters_on:
		for m in DEFAULT_MONSTER_SLOTS:
			var mid := str(m["id"])
			var mcid := str(m["character_id"])
			var mhp := float(_monster_hp_by_cid.get(mcid, float(m["hp"])))
			mons[mid] = {
				"id": mid,
				"kind": "monster",
				"character_id": mcid,
				"x": float(m["x"]),
				"y": float(m["y"]),
				"zmin": float(m.get("zmin", float(m["x"]) - 300.0)),
				"zmax": float(m.get("zmax", float(m["x"]) + 300.0)),
				"hp": mhp,
				"max_hp": mhp,
				"alive": true,
				"respawn_timer_s": 0.0,
			}
	var z := {
		"key": key,
		"map_id": map_id,
		"zone_id": zid,
		"tick": 0,
		"force_pvp_mode": false,
		"players": {}, # user_id -> player dict
		"monsters": mons,
		"peer_ids": [],
	}
	zones[key] = z
	return z


func _process(delta: float) -> bool:
	var now_usec := Time.get_ticks_usec()
	var dt := float(now_usec - _last_usec) / 1000000.0
	_last_usec = now_usec
	if dt <= 0.0 or dt > 0.25:
		dt = delta if delta > 0.0 else 0.016

	# 1. Accept incoming TCP connections and upgrade to WebSocketPeer
	while tcp_server.is_connection_available():
		var tcp := tcp_server.take_connection()
		if tcp != null:
			var ws := WebSocketPeer.new()
			var err := ws.accept_stream(tcp)
			if err == OK:
				var pid := next_peer_id
				next_peer_id += 1
				peers[pid] = {
					"peer_id": pid,
					"ws": ws,
					"authenticated": false,
					"auth_pending": false,
					"user_id": "",
					"display_name": "",
					"character_id": "drum",
					"map_id": "rocky_plateau",
					"zone_id": 0,
					"zone_key": "",
				}

	# 2. Poll all WebSocket peers
	var to_remove: Array[int] = []
	for pid_v in peers.keys():
		var pid: int = int(pid_v)
		var pinfo: Dictionary = peers[pid]
		var ws := pinfo["ws"] as WebSocketPeer
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			if pinfo.has("close_at_msec") and Time.get_ticks_msec() >= int(pinfo["close_at_msec"]):
				ws.close(4001, str(pinfo.get("close_reason", "auth_rejected")))
				continue
			while ws.get_available_packet_count() > 0:
				var raw := ws.get_packet().get_string_from_utf8()
				var parsed = JSON.parse_string(raw)
				if parsed is Dictionary:
					_handle_peer_packet(pid, parsed as Dictionary)
		elif st == WebSocketPeer.STATE_CLOSED:
			to_remove.append(pid)

	for rpid in to_remove:
		_disconnect_peer(rpid)

	# 3. Authoritative 20Hz tick ONLY for active zones (idle zones sleep at 0 CPU)
	_tick_accum_s += dt
	while _tick_accum_s >= SNAPSHOT_INTERVAL_S:
		_tick_accum_s -= SNAPSHOT_INTERVAL_S
		_step_active_zones(SNAPSHOT_INTERVAL_S)

	return false


func _send_to_peer(pid: int, payload: Dictionary) -> void:
	if not peers.has(pid):
		return
	var ws := peers[pid]["ws"] as WebSocketPeer
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(payload))


func _broadcast_zone(z: Dictionary, payload: Dictionary) -> void:
	var txt := JSON.stringify(payload)
	for pid_v in z["peer_ids"]:
		var pid := int(pid_v)
		if peers.has(pid):
			var ws := peers[pid]["ws"] as WebSocketPeer
			if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
				ws.send_text(txt)


func _verify_hmac_token(token: String) -> Dictionary:
	if hmac_secret.is_empty():
		return {}
	var parts := token.split(".")
	if parts.size() != 2:
		return {}
	var payload_b64 := parts[0]
	var sig_hex := parts[1].to_lower()
	var ctx := HMACContext.new()
	if ctx.start(HashingContext.HASH_SHA256, hmac_secret.to_utf8_buffer()) != OK:
		return {}
	ctx.update(payload_b64.to_utf8_buffer())
	var expected_hex := ctx.finish().hex_encode().to_lower()
	if expected_hex != sig_hex:
		return {}
	var pad := payload_b64.replace("-", "+").replace("_", "/")
	while pad.length() % 4 != 0:
		pad += "="
	var raw_json := Marshalls.base64_to_utf8(pad)
	var parsed = JSON.parse_string(raw_json)
	if not (parsed is Dictionary):
		return {}
	var claims: Dictionary = parsed
	if claims.has("exp") and int(claims["exp"]) < int(Time.get_unix_time_from_system()):
		return {}
	return claims


func _verify_supabase_jwt_async(pid: int, token: String, req_map: String, req_zone: int) -> void:
	var req := HTTPRequest.new()
	req.timeout = 8.0
	root.add_child(req)
	req.request_completed.connect(func(result: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if not peers.has(pid):
			return
		peers[pid]["auth_pending"] = false
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			_reject_peer_auth(pid, "invalid_supabase_jwt")
			return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if not (parsed is Dictionary):
			_reject_peer_auth(pid, "invalid_supabase_user")
			return
		var udoc: Dictionary = parsed
		var uid := str(udoc.get("id", "")).strip_edges()
		if uid.is_empty():
			_reject_peer_auth(pid, "missing_user_id")
			return
		var umeta: Dictionary = udoc.get("user_metadata", {}) if udoc.get("user_metadata") is Dictionary else {}
		var claims := {
			"user_id": uid,
			"username": str(umeta.get("username", udoc.get("email", ""))),
			"display_name": str(umeta.get("display_name", "Player")),
			"character_id": str(umeta.get("character_id", "drum")),
			"spawn_x": float(umeta.get("spawn_x", 560.0)),
		}
		_complete_peer_auth(pid, claims, req_map, req_zone)
	)
	var headers := PackedStringArray([
		"apikey: " + supabase_anon_key,
		"Authorization: Bearer " + token,
	])
	var err := req.request(supabase_url + "/auth/v1/user", headers, HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		if peers.has(pid):
			peers[pid]["auth_pending"] = false
		_reject_peer_auth(pid, "supabase_request_failed")


func _reject_peer_auth(pid: int, reason: String) -> void:
	_send_to_peer(pid, {"op": "auth_error", "reason": reason})
	if peers.has(pid):
		peers[pid]["close_at_msec"] = Time.get_ticks_msec() + 120
		peers[pid]["close_reason"] = reason


func _complete_peer_auth(pid: int, claims: Dictionary, req_map: String, req_zone: int) -> void:
	if not peers.has(pid):
		return
	var uid := str(claims.get("user_id", "")).strip_edges()
	var dname := str(claims.get("display_name", "Player")).strip_edges()
	var cid := str(claims.get("character_id", "drum")).strip_edges()
	if uid.is_empty():
		_reject_peer_auth(pid, "missing_user_id")
		return
	if cid.is_empty():
		cid = "drum"
	var map_id := req_map if not req_map.is_empty() else "rocky_plateau"
	# Evict any older stale peer with the same user_id BEFORE checking zone capacity
	for other_pid_v in peers.keys():
		var other_pid := int(other_pid_v)
		if other_pid != pid and str(peers[other_pid].get("user_id", "")) == uid:
			_disconnect_peer(other_pid)
	var zone_id := _resolve_available_zone_id(map_id, req_zone, uid)
	if zone_id < 0:
		_reject_peer_auth(pid, "zone_full")
		return
	var z_geo := _get_map_geo(map_id)
	var min_bx_auth := float(z_geo.get("min_x", _stage_left_x + 24.0))
	var max_bx_auth := float(z_geo.get("max_x", _stage_right_x - 24.0))
	var raw_spawn_x := float(claims.get("spawn_x", float(z_geo.get("spawn_x", 560.0))))
	if is_nan(raw_spawn_x) or is_inf(raw_spawn_x):
		raw_spawn_x = float(z_geo.get("spawn_x", 560.0))

	var pinfo: Dictionary = peers[pid]
	pinfo["authenticated"] = true
	pinfo["user_id"] = uid
	pinfo["display_name"] = dname
	pinfo["character_id"] = cid
	pinfo["map_id"] = map_id
	pinfo["zone_id"] = zone_id

	var z := _get_or_create_zone(map_id, zone_id, uid)
	pinfo["zone_key"] = str(z["key"])
	if not (pid in z["peer_ids"]):
		z["peer_ids"].append(pid)
	var eff_spawn_x := clampf(raw_spawn_x, min_bx_auth, max_bx_auth)
	var geo_sy_auth := float(z_geo.get("spawn_y", -999999.0))
	var spawn_y := geo_sy_auth if geo_sy_auth > -900000.0 else _terrain_surface_y_for_map(map_id, eff_spawn_x)
	var init_mana := _player_max_mana if cid == "songoku" else 0.0
	z["players"][uid] = {
		"id": uid,
		"kind": "player",
		"display_name": dname,
		"character_id": cid,
		"x": eff_spawn_x,
		"y": spawn_y,
		"facing_left": false,
		"act": "idle",
		"hp": _player_max_hp,
		"max_hp": _player_max_hp,
		"mana": init_mana,
		"max_mana": _player_max_mana,
		"alive": true,
		"pk_tan_sat": false,
		"respawn_timer_s": 0.0,
		"kame_cast_paid_ms": 0,
	}

	_send_to_peer(pid, {
		"op": "auth_ok",
		"user_id": uid,
		"display_name": dname,
		"character_id": cid,
		"map_id": map_id,
		"zone_id": zone_id,
		"spawn_x": eff_spawn_x,
		"spawn_y": spawn_y,
	})
	_emit_zone_snapshot(z)


func _handle_peer_packet(pid: int, pkt: Dictionary) -> void:
	if not peers.has(pid):
		return
	var pinfo: Dictionary = peers[pid]
	var op := str(pkt.get("op", pkt.get("type", "")))

	if op == "auth":
		if bool(pinfo["authenticated"]) or bool(pinfo["auth_pending"]):
			return
		var token := str(pkt.get("token", "")).strip_edges()
		var req_map := str(pkt.get("map_id", "rocky_plateau")).strip_edges()
		var req_zone := clampi(int(pkt.get("zone_id", 0)), 0, MAX_ZONES_PER_MAP - 1)
		if token.is_empty():
			_reject_peer_auth(pid, "missing_token")
			return
		var hmac_claims := _verify_hmac_token(token)
		if not hmac_claims.is_empty():
			_complete_peer_auth(pid, hmac_claims, req_map, req_zone)
			return
		if not supabase_url.is_empty() and not supabase_anon_key.is_empty():
			pinfo["auth_pending"] = true
			_verify_supabase_jwt_async(pid, token, req_map, req_zone)
			return
		_reject_peer_auth(pid, "invalid_token")
		return

	if not bool(pinfo["authenticated"]):
		_reject_peer_auth(pid, "not_authenticated")
		return

	if op == "join_zone":
		var target_map := str(pkt.get("map_id", "rocky_plateau")).strip_edges()
		if target_map.is_empty():
			target_map = "rocky_plateau"
		var target_zone := clampi(int(pkt.get("zone_id", 0)), 0, MAX_ZONES_PER_MAP - 1)
		var req_sx := -999999.0
		if pkt.has("spawn_x") and (pkt["spawn_x"] is int or pkt["spawn_x"] is float):
			var rsx := float(pkt["spawn_x"])
			if not is_nan(rsx) and not is_inf(rsx):
				req_sx = rsx
		var req_sy := -999999.0
		if pkt.has("spawn_y") and (pkt["spawn_y"] is int or pkt["spawn_y"] is float):
			var rsy := float(pkt["spawn_y"])
			if not is_nan(rsy) and not is_inf(rsy):
				req_sy = rsy
		var has_rfacing := pkt.has("facing_left")
		var req_facing := bool(pkt.get("facing_left", false))
		_switch_peer_zone(pid, target_map, target_zone, false, false, req_sx, req_sy, has_rfacing, req_facing)
		return

	var zkey := str(pinfo.get("zone_key", ""))
	if not zones.has(zkey):
		return
	var z: Dictionary = zones[zkey]
	var uid := str(pinfo["user_id"])
	if not z["players"].has(uid):
		return
	var pdata: Dictionary = z["players"][uid]

	if op == "intent":
		if not bool(pdata["alive"]):
			return
		var map_id_now := str(z.get("map_id", "rocky_plateau"))
		var spec_side := str(pdata.get("spectator_side", ""))
		if not spec_side.is_empty():
			var bmin := 484.0 if spec_side == "left" else 1498.0
			var bmax := 902.0 if spec_side == "left" else 1916.0
			pdata["x"] = snappedf(clampf(float(pkt.get("x", pdata["x"])), bmin, bmax), 0.1)
			pdata["y"] = 506.0
			pdata["facing_left"] = bool(pkt.get("facing_left", pdata["facing_left"]))
			pdata["pk_tan_sat"] = false
			var sact := str(pkt.get("act", "idle")).strip_edges()
			pdata["act"] = "walk" if sact == "walk" else "idle"
			return
		var geo_now := _get_map_geo(map_id_now)
		var min_bx := float(geo_now.get("min_x", _stage_left_x + 24.0))
		var max_bx := float(geo_now.get("max_x", _stage_right_x - 24.0))
		var req_x := clampf(float(pkt.get("x", pdata["x"])), min_bx, max_bx)
		var min_y := float(geo_now.get("min_y", 40.0))
		var max_y := _terrain_surface_y_for_map(map_id_now, req_x)
		var req_y := clampf(float(pkt.get("y", pdata["y"])), min_y, max_y)
		# Authoritative speed/step clamp (prevents blatant teleport-hacking while allowing legit Drum/Tapion Bukadai teleport)
		var cur_pos := Vector2(float(pdata["x"]), float(pdata["y"]))
		var next_pos := Vector2(req_x, req_y)
		var now_ms_i := Time.get_ticks_msec()
		var max_step_px := 1240.0 if (str(pdata.get("character_id", "")) == "tapion" and now_ms_i <= int(pdata.get("bukadai_teleport_until_ms", 0))) else 420.0
		if cur_pos.distance_to(next_pos) > max_step_px:
			next_pos = cur_pos + (next_pos - cur_pos).normalized() * max_step_px
		pdata["x"] = snappedf(next_pos.x, 0.1)
		pdata["y"] = snappedf(next_pos.y, 0.1)
		pdata["facing_left"] = bool(pkt.get("facing_left", pdata["facing_left"]))
		if pkt.has("character_id"):
			var req_cid := str(pkt.get("character_id", "")).strip_edges()
			if req_cid == "songoku_hero_demo":
				req_cid = "songoku"
			elif req_cid == "tapion_demo":
				req_cid = "tapion"
			if req_cid in ["songoku", "drum", "tapion"]:
				pdata["character_id"] = req_cid
				pinfo["character_id"] = req_cid
		if pkt.has("pk_tan_sat"):
			pdata["pk_tan_sat"] = false if _is_zone_peaceful(z) else bool(pkt.get("pk_tan_sat", false))
		var act := str(pkt.get("act", "idle")).strip_edges()
		if not act.is_empty() and act.length() <= 36:
			pdata["act"] = act
		return

	if op == "budokai_register" or op == "budokai_checkin":
		budokai_queue[uid] = {
			"pid": pid,
			"user_id": uid,
			"display_name": str(pinfo.get("display_name", "Player")),
			"deadline_ms": Time.get_ticks_msec() + 10000,
		}
		_step_budokai_tournament()
		return

	if op == "budokai_get_bracket":
		_ensure_budokai_bracket()
		budokai_bracket["spectator_count"] = _total_budokai_spectators()
		_send_to_peer(pid, {"op": "budokai_bracket", "bracket": budokai_bracket.duplicate(true)})
		return

	if op == "budokai_spectate":
		var pref_s := str(pkt.get("preferred_side", ""))
		var req_sz := int(pkt.get("zone_id", 0))
		var assigned := _assign_budokai_spectator(pid, pref_s, req_sz)
		if not assigned.is_empty():
			if bool(assigned.get("full", false)):
				_send_to_peer(pid, {"op": "budokai_spectate_full", "message": str(assigned.get("message", "Khán đài đã kín chỗ!"))})
			else:
				assigned["op"] = "budokai_spectate_ok"
				_send_to_peer(pid, assigned)
		return

	if op == "budokai_leave_spectate":
		_release_budokai_spectator(uid)
		pdata["spectator_side"] = ""
		_switch_peer_zone(pid, "budokai_lobby", 0)
		return

	if op == "set_pk_mode":
		pdata["pk_tan_sat"] = false if _is_zone_peaceful(z) else bool(pkt.get("pk_tan_sat", false))
		_emit_zone_snapshot(z)
		return

	if op == "player_pve_state":
		if _is_zone_peaceful(z):
			return
		if not str(pdata.get("spectator_side", "")).is_empty():
			return
		if (z.get("monsters", {}) as Dictionary).is_empty():
			return
		var raw_dmg := float(pkt.get("damage", 0.0))
		if is_nan(raw_dmg) or is_inf(raw_dmg):
			raw_dmg = 0.0
		var dmg := clampf(raw_dmg, 0.0, 250.0)
		if dmg > 0.0 and bool(pdata["alive"]):
			pdata["hp"] = maxf(0.0, float(pdata["hp"]) - dmg)
			if float(pdata["hp"]) <= 0.0:
				pdata["hp"] = 0.0
				pdata["alive"] = false
				pdata["act"] = "ko"
				pdata["respawn_timer_s"] = _player_respawn_s
			_emit_zone_snapshot(z)
		return

	if op == "defense_state":
		if not bool(pdata.get("alive", false)) or not str(pdata.get("spectator_side", "")).is_empty():
			return
		var d_cid := str(pdata.get("character_id", ""))
		if not (d_cid in ["songoku", "tapion"]):
			return
		var d_now := Time.get_ticks_msec()
		if pkt.has("barrier_active"):
			if bool(pkt.get("barrier_active", false)):
				if d_now >= int(pdata.get("barrier_cd_until_ms", 0)) and d_now >= int(pdata.get("barrier_until_ms", 0)):
					pdata["barrier_until_ms"] = d_now + 10500
					pdata["barrier_cd_until_ms"] = d_now + 15000
			else:
				pdata["barrier_until_ms"] = 0
		if pkt.has("invuln_active"):
			if bool(pkt.get("invuln_active", false)):
				if d_cid == "songoku" and d_now >= int(pdata.get("invuln_cd_until_ms", 0)) and d_now >= int(pdata.get("invuln_until_ms", 0)):
					pdata["invuln_until_ms"] = d_now + 1200
					pdata["invuln_cd_until_ms"] = d_now + 2500
			else:
				pdata["invuln_until_ms"] = 0
		return

	if op == "recover_heal":
		if not bool(pdata.get("alive", false)) or not str(pdata.get("spectator_side", "")).is_empty():
			return
		var r_cid := str(pdata.get("character_id", ""))
		if not (r_cid in ["songoku", "tapion"]):
			return
		var raw_heal := float(pkt.get("amount", 0.0))
		if is_nan(raw_heal) or is_inf(raw_heal):
			return
		var req_heal := clampf(raw_heal, 0.0, 120.0)
		if req_heal <= 0.0:
			return
		var r_now := Time.get_ticks_msec()
		var win_start := int(pdata.get("recover_window_start_ms", 0))
		var win_healed := float(pdata.get("recover_window_healed", 0.0))
		if win_start == 0 or (r_now - win_start) >= 9000:
			win_start = r_now
			win_healed = 0.0
			pdata["recover_window_start_ms"] = win_start
			pdata["recover_window_healed"] = 0.0
		elif (r_now - win_start) > 3600:
			return
		var rem_budget := maxf(0.0, 1150.0 - win_healed)
		var max_by_time := (float(r_now - win_start) / 1000.0 + 0.35) * 380.0
		var allowed_heal := minf(req_heal, minf(rem_budget, maxf(0.0, max_by_time - win_healed)))
		if allowed_heal <= 0.01:
			return
		pdata["recover_window_healed"] = win_healed + allowed_heal
		pdata["hp"] = minf(float(pdata.get("max_hp", _player_max_hp)), float(pdata.get("hp", 0.0)) + allowed_heal)
		_emit_zone_snapshot(z)
		return

	if op == "combat_action":
		_handle_combat_action(z, uid, pkt)
		return


func _is_zone_peaceful(z: Dictionary) -> bool:
	var mid := str(z.get("map_id", "rocky_plateau"))
	if mid == "budokai_arena" and bool(z.get("budokai_fight_unlocked", false)):
		return false
	var z_geo := _get_map_geo(mid)
	return bool(z_geo.get("peaceful_zone", false))


func _find_peer_id_by_user(uid: String) -> int:
	for k in peers.keys():
		if str(peers[k].get("user_id", "")) == uid:
			return int(k)
	return -1


func _step_budokai_tournament() -> void:
	var now_ms := Time.get_ticks_msec()
	if not budokai_queue.is_empty():
		var present: Array[Dictionary] = []
		var absent_timed_out: Array[Dictionary] = []
		for uid in budokai_queue.keys():
			var entry: Dictionary = budokai_queue[uid]
			var pid := _find_peer_id_by_user(str(uid))
			if pid < 0 or not peers.has(pid):
				budokai_queue.erase(uid)
				continue
			var pinfo: Dictionary = peers[pid]
			if str(pinfo.get("map_id", "")) == "budokai_lobby":
				present.append({"uid": str(uid), "pid": pid, "info": pinfo})
			elif now_ms >= int(entry.get("deadline_ms", 0)):
				absent_timed_out.append({"uid": str(uid), "pid": pid, "info": pinfo})
		for ab in absent_timed_out:
			budokai_queue.erase(ab["uid"])
			_send_to_peer(int(ab["pid"]), {"op": "budokai_disqualified", "message": "Vắng mặt ở Sảnh chờ quá 10s — Bạn đã bị loại!"})
			if not present.is_empty():
				var win_c: Dictionary = present.pop_front()
				budokai_queue.erase(win_c["uid"])
				_send_to_peer(int(win_c["pid"]), {"op": "budokai_walkover_win", "message": "Đối thủ vắng mặt quá 10s — Bạn được xét THẮNG!"})
		if budokai_match.is_empty() and present.size() >= 2:
			var c1: Dictionary = present[0]
			var c2: Dictionary = present[1]
			budokai_queue.erase(c1["uid"])
			budokai_queue.erase(c2["uid"])
			var arena_z := _get_or_create_zone("budokai_arena", 0)
			arena_z["budokai_fight_unlocked"] = false
			arena_z["force_pvp_mode"] = false
			_switch_peer_zone(int(c1["pid"]), "budokai_arena", 0, false, true)
			_switch_peer_zone(int(c2["pid"]), "budokai_arena", 0, false, true)
			if arena_z["players"].has(c1["uid"]):
				arena_z["players"][c1["uid"]]["x"] = 920.0
				arena_z["players"][c1["uid"]]["y"] = _terrain_surface_y_for_map("budokai_arena", 920.0)
				arena_z["players"][c1["uid"]]["facing_left"] = false
			if arena_z["players"].has(c2["uid"]):
				arena_z["players"][c2["uid"]]["x"] = 1480.0
				arena_z["players"][c2["uid"]]["y"] = _terrain_surface_y_for_map("budokai_arena", 1480.0)
				arena_z["players"][c2["uid"]]["facing_left"] = true
			budokai_match = {
				"zone_key": _zone_key("budokai_arena", 0),
				"p1_id": str(c1["uid"]),
				"p2_id": str(c2["uid"]),
				"p1_name": str(c1["info"].get("display_name", "P1")),
				"p2_name": str(c2["info"].get("display_name", "P2")),
				"phase": "arena_countdown_10s",
				"unlock_ms": now_ms + 10000,
			}
			_update_budokai_bracket_qf1(str(budokai_match["p1_name"]), str(budokai_match["p2_name"]), "live", "")
			_send_to_peer(int(c1["pid"]), {"op": "budokai_match_start", "opponent_name": str(c2["info"].get("display_name", "Đối thủ")), "countdown_s": 10.0, "spawn_x": 920.0, "facing_left": false})
			_send_to_peer(int(c2["pid"]), {"op": "budokai_match_start", "opponent_name": str(c1["info"].get("display_name", "Đối thủ")), "countdown_s": 10.0, "spawn_x": 1480.0, "facing_left": true})
			_emit_zone_snapshot(arena_z)

	if not budokai_match.is_empty():
		var mphase := str(budokai_match.get("phase", ""))
		var zkey := str(budokai_match.get("zone_key", ""))
		var z: Dictionary = zones.get(zkey, {})
		var p1_id := str(budokai_match.get("p1_id", ""))
		var p2_id := str(budokai_match.get("p2_id", ""))
		var p1_pid := _find_peer_id_by_user(p1_id)
		var p2_pid := _find_peer_id_by_user(p2_id)
		var p1_ok := p1_pid >= 0 and peers.has(p1_pid) and str(peers[p1_pid].get("map_id", "")) == "budokai_arena"
		var p2_ok := p2_pid >= 0 and peers.has(p2_pid) and str(peers[p2_pid].get("map_id", "")) == "budokai_arena"
		if z.is_empty() or not p1_ok or not p2_ok:
			if not z.is_empty():
				z["budokai_fight_unlocked"] = false
				z["force_pvp_mode"] = false
			var p1_nm := str(budokai_match.get("p1_name", "P1"))
			var p2_nm := str(budokai_match.get("p2_name", "P2"))
			var rem_pid := p1_pid if (p1_ok and not p2_ok) else (p2_pid if (p2_ok and not p1_ok) else -1)
			var rem_uid := p1_id if (p1_ok and not p2_ok) else (p2_id if (p2_ok and not p1_ok) else "")
			var rem_nm := p1_nm if (p1_ok and not p2_ok) else (p2_nm if (p2_ok and not p1_ok) else "")
			budokai_match.clear()
			if rem_pid >= 0:
				_update_budokai_bracket_qf1(p1_nm, p2_nm, "completed", rem_nm)
				_send_to_peer(rem_pid, {"op": "budokai_match_end", "won": true, "message": "Đối thủ rời sàn/ngắt kết nối — Bạn được xử THẮNG! Tự động về Sảnh chờ..."})
				_switch_peer_zone(rem_pid, "budokai_lobby", 0)
				var win_zkey := str(peers[rem_pid].get("zone_key", "")) if peers.has(rem_pid) else ""
				if zones.has(win_zkey) and zones[win_zkey]["players"].has(rem_uid):
					zones[win_zkey]["players"][rem_uid]["alive"] = true
					zones[win_zkey]["players"][rem_uid]["hp"] = float(zones[win_zkey]["players"][rem_uid].get("max_hp", _player_max_hp))
					zones[win_zkey]["players"][rem_uid]["respawn_timer_s"] = 0.0
					zones[win_zkey]["players"][rem_uid]["act"] = "idle"
					_emit_zone_snapshot(zones[win_zkey])
				_send_to_peer(rem_pid, {"op": "budokai_return_lobby", "keep_registered": true, "won": true})
			_hibernate_zone_if_empty(zkey)
		elif mphase == "arena_countdown_10s" and now_ms >= int(budokai_match.get("unlock_ms", 0)):
			budokai_match["phase"] = "fighting"
			z["budokai_fight_unlocked"] = true
			z["force_pvp_mode"] = true
			_send_to_peer(p1_pid, {"op": "budokai_fight_unlock"})
			_send_to_peer(p2_pid, {"op": "budokai_fight_unlock"})


func _handle_combat_action(z: Dictionary, attacker_id: String, pkt: Dictionary) -> void:
	if not z["players"].has(attacker_id):
		return
	if _is_zone_peaceful(z):
		return
	var attacker: Dictionary = z["players"][attacker_id]
	if not bool(attacker.get("alive", false)):
		return
	if not str(attacker.get("spectator_side", "")).is_empty():
		return
	var action := str(pkt.get("action", "attack_light"))
	var attacker_cid := str(attacker.get("character_id", "songoku"))
	var now_ms := Time.get_ticks_msec()
	var cd_map: Dictionary = attacker.get("action_cd_ms", {})
	if action == "kamehameha_cast":
		if attacker_cid != "songoku":
			return
		var k_last := int(cd_map.get("kamehameha_cast", 0))
		if k_last > 0 and (now_ms - k_last) < 1200:
			return
		var k_spec: Dictionary = _action_specs.get("kamehameha", {})
		var k_cost := float(k_spec.get("mana_cost", 80.0))
		if float(attacker.get("mana", 0.0)) + 0.001 < k_cost:
			return
		attacker["mana"] = maxf(0.0, float(attacker["mana"]) - k_cost)
		attacker["kame_cast_paid_ms"] = now_ms
		attacker["kame_hit_targets"] = {}
		cd_map["kamehameha_cast"] = now_ms
		attacker["action_cd_ms"] = cd_map
		_emit_zone_snapshot(z)
		return
	if action == "antamina_cast":
		if attacker_cid != "tapion":
			return
		var a_spec: Dictionary = _action_specs.get("antamina_cast", {})
		var a_cd_ms := int(round(float(a_spec.get("cooldown_s", 1.8)) * 1000.0))
		var a_last := int(cd_map.get("antamina_cast", 0))
		if a_last > 0 and a_cd_ms > 0 and (now_ms - a_last) < a_cd_ms:
			return
		var a_cost := float(a_spec.get("mana_cost", 100.0))
		if float(attacker.get("mana", 0.0)) + 0.001 < a_cost:
			return
		attacker["mana"] = maxf(0.0, float(attacker["mana"]) - a_cost)
		attacker["antamina_cast_paid_ms"] = now_ms
		attacker["antamina_shots_left"] = 7
		cd_map["antamina_cast"] = now_ms
		attacker["action_cd_ms"] = cd_map
		_emit_zone_snapshot(z)
		return
	if action == "genki_cast":
		if attacker_cid != "songoku":
			return
		var g_spec: Dictionary = _action_specs.get("genki_cast", {})
		var g_cd_ms := int(round(float(g_spec.get("cooldown_s", 12.0)) * 1000.0))
		var g_last := int(cd_map.get("genki_cast", 0))
		if g_last > 0 and g_cd_ms > 0 and (now_ms - g_last) < g_cd_ms:
			return
		var g_cost := float(g_spec.get("mana_cost", 100.0))
		if float(attacker.get("mana", 0.0)) + 0.001 < g_cost:
			return
		attacker["mana"] = maxf(0.0, float(attacker["mana"]) - g_cost)
		attacker["genki_cast_paid_ms"] = now_ms
		attacker["genki_hit_targets"] = {}
		cd_map["genki_cast"] = now_ms
		attacker["action_cd_ms"] = cd_map
		_emit_zone_snapshot(z)
		return
	if not _action_specs.has(action):
		return
	var spec: Dictionary = _action_specs[action]
	var allowed_chars: Variant = spec.get("allowed_characters", [])
	if allowed_chars is Array and not (allowed_chars as Array).is_empty():
		if not (attacker_cid in (allowed_chars as Array)):
			return
	var target_kind := str(pkt.get("target_kind", "player"))
	var target_id := str(pkt.get("target_id", "")).strip_edges()
	if target_id.is_empty():
		return
	if target_kind == "player" and target_id == attacker_id:
		return
	var is_multi_aoe := action in ["flurry_kick", "atomic_blast", "mahasenko"]
	var cd_key := "%s:%s:%s" % [action, target_kind, target_id] if is_multi_aoe else action
	var cd_ms := int(round(float(spec.get("cooldown_s", 0.0)) * 1000.0))
	if cd_ms > 0:
		var last_act_ms := int(cd_map.get(cd_key, 0))
		if last_act_ms > 0 and (now_ms - last_act_ms) < cd_ms:
			return

	var target: Dictionary = {}
	if target_kind == "player":
		if not z["players"].has(target_id):
			return
		target = z["players"][target_id]
		if not str(target.get("spectator_side", "")).is_empty():
			return
		var can_pvp := bool(attacker.get("pk_tan_sat", false)) or bool(target.get("pk_tan_sat", false)) or bool(z.get("force_pvp_mode", false))
		if not can_pvp:
			return
		if now_ms < int(target.get("barrier_until_ms", 0)) or now_ms < int(target.get("invuln_until_ms", 0)):
			return
	elif target_kind == "monster":
		if not z["monsters"].has(target_id):
			return
		target = z["monsters"][target_id]
	else:
		return
	if not bool(target.get("alive", false)):
		return

	# Authoritative distance & continuous terrain LOS check BEFORE mutating mana or per-target hit sets!
	var is_ranged := bool(spec.get("ranged", false))
	var unlimited_range := bool(spec.get("unlimited_range", false))
	var a_pos := Vector2(float(attacker["x"]), float(attacker["y"]) - 36.0)
	var t_pos := Vector2(float(target["x"]), float(target["y"]) - 36.0)
	if target_kind == "monster":
		if not unlimited_range:
			var pad := 1400.0 if (is_ranged or action == "bukadai") else 520.0
			var px := float(attacker["x"])
			if px < float(target.get("zmin", target["x"])) - pad or px > float(target.get("zmax", target["x"])) + pad:
				return
	else:
		var dist := a_pos.distance_to(t_pos)
		var max_range := float(spec.get("pvp_range", 280.0))
		if not unlimited_range and dist > max_range:
			return
		if bool(spec.get("check_los", false)) and _terrain_blocks_segment_for_map(str(z.get("map_id", "rocky_plateau")), a_pos, t_pos):
			return

	# Authoritative Mana enforcement (supports paid cast windows for Kamehameha, Antamina, and Genki with per-target dedup)
	var mana_cost := float(spec.get("mana_cost", 0.0))
	if mana_cost > 0.0:
		var cast_win := int(spec.get("cast_window_ms", 0))
		var cast_key := str(spec.get("cast_key", "kame_cast_paid_ms"))
		var paid_ms := int(attacker.get(cast_key, 0))
		var already_paid := cast_win > 0 and paid_ms > 0 and (now_ms - paid_ms) <= cast_win
		if already_paid and action == "antamina" and int(attacker.get("antamina_shots_left", 0)) <= 0:
			already_paid = false
		if already_paid and action == "genki":
			var hit_map: Dictionary = attacker.get("genki_hit_targets", {})
			if hit_map.has("%s:%s" % [target_kind, target_id]):
				return
		if already_paid and action == "kamehameha":
			var khit_map: Dictionary = attacker.get("kame_hit_targets", {})
			if khit_map.has("%s:%s" % [target_kind, target_id]):
				return
		if not already_paid:
			if float(attacker.get("mana", 0.0)) + 0.001 < mana_cost:
				return
			attacker["mana"] = maxf(0.0, float(attacker["mana"]) - mana_cost)
			if cast_win > 0:
				attacker[cast_key] = now_ms
				if action == "antamina":
					attacker["antamina_shots_left"] = 7
				elif action == "genki":
					attacker["genki_hit_targets"] = {}
				elif action == "kamehameha":
					attacker["kame_hit_targets"] = {}
		if action == "antamina":
			attacker["antamina_shots_left"] = maxi(0, int(attacker.get("antamina_shots_left", 1)) - 1)
		elif action == "genki":
			var gm: Dictionary = attacker.get("genki_hit_targets", {})
			gm["%s:%s" % [target_kind, target_id]] = true
			attacker["genki_hit_targets"] = gm
		elif action == "kamehameha":
			var km: Dictionary = attacker.get("kame_hit_targets", {})
			km["%s:%s" % [target_kind, target_id]] = true
			attacker["kame_hit_targets"] = km

	if cd_ms > 0:
		cd_map[cd_key] = now_ms
		attacker["action_cd_ms"] = cd_map
	if action == "bukadai":
		attacker["bukadai_teleport_until_ms"] = now_ms + 1500

	var map_geo_acc: Dictionary = _get_map_geo(str(z.get("map_id", "rocky_plateau")))
	var acc_debuff_pct := clampf(float(map_geo_acc.get("accuracy_debuff_pct", 0.0)), 0.0, 50.0)
	if acc_debuff_pct > 0.0:
		var acc_roll := test_accuracy_roll if test_accuracy_roll >= 0.0 else randf()
		if acc_roll >= (1.0 - acc_debuff_pct / 100.0):
			_broadcast_zone(z, {
				"op": "combat_event",
				"map_id": z["map_id"],
				"zone_id": z["zone_id"],
				"action": action,
				"attacker_id": attacker_id,
				"target_id": target_id,
				"target_kind": target_kind,
				"damage": 0.0,
				"missed": true,
				"target_hp": float(target["hp"]),
				"target_alive": bool(target["alive"]),
				"attacker_mana": float(attacker["mana"]),
			})
			return

	var min_dmg := float(spec["min_dmg"])
	var max_dmg := float(spec["max_dmg"])
	var dmg := max_dmg
	if max_dmg > min_dmg:
		var raw_dmg: Variant = pkt.get("damage", null)
		var req_dmg := float(spec.get("default_dmg", min_dmg))
		if raw_dmg is int or raw_dmg is float:
			var fdmg := float(raw_dmg)
			if not is_nan(fdmg) and not is_inf(fdmg):
				req_dmg = fdmg
		dmg = clampf(req_dmg, min_dmg, max_dmg)
	target["hp"] = maxf(0.0, float(target["hp"]) - dmg)
	var mana_delta := float(spec.get("mana_delta", 0.0))
	if mana_delta > 0.0:
		attacker["mana"] = minf(_player_max_mana, float(attacker["mana"]) + mana_delta)
	var budokai_ko_finish := false
	if float(target["hp"]) <= 0.0:
		target["alive"] = false
		target["respawn_timer_s"] = _player_respawn_s if target_kind == "player" else _monster_respawn_s
		if target_kind == "player":
			target["act"] = "ko"
			target["barrier_until_ms"] = 0
			target["invuln_until_ms"] = 0
			if str(z.get("map_id", "")) == "budokai_arena" and not budokai_match.is_empty() and str(budokai_match.get("phase", "")) == "fighting":
				budokai_ko_finish = true

	# Broadcast lethal combat_event BEFORE relocating Budokai fighters so both clients receive the KO hit!
	_broadcast_zone(z, {
		"op": "combat_event",
		"map_id": z["map_id"],
		"zone_id": z["zone_id"],
		"action": action,
		"attacker_id": attacker_id,
		"target_id": target_id,
		"target_kind": target_kind,
		"damage": dmg,
		"target_hp": float(target["hp"]),
		"target_alive": bool(target["alive"]),
		"attacker_mana": float(attacker["mana"]),
	})

	if budokai_ko_finish:
		z["budokai_fight_unlocked"] = false
		z["force_pvp_mode"] = false
		var loser_pid := _find_peer_id_by_user(target_id)
		var winner_pid := _find_peer_id_by_user(attacker_id)
		var win_name := str(attacker.get("display_name", "Người thắng"))
		_update_budokai_bracket_qf1(str(budokai_match.get("p1_name", "")), str(budokai_match.get("p2_name", "")), "completed", win_name)
		budokai_match.clear()
		if winner_pid >= 0:
			_send_to_peer(winner_pid, {"op": "budokai_match_end", "won": true, "message": "CHIẾN THẮNG! Tự động rời sàn về Sảnh chờ ghép trận tiếp theo..."})
			_switch_peer_zone(winner_pid, "budokai_lobby", 0)
			var win_zkey := str(peers[winner_pid].get("zone_key", "")) if peers.has(winner_pid) else ""
			if zones.has(win_zkey) and zones[win_zkey]["players"].has(attacker_id):
				zones[win_zkey]["players"][attacker_id]["alive"] = true
				zones[win_zkey]["players"][attacker_id]["hp"] = float(zones[win_zkey]["players"][attacker_id].get("max_hp", _player_max_hp))
				zones[win_zkey]["players"][attacker_id]["respawn_timer_s"] = 0.0
				zones[win_zkey]["players"][attacker_id]["act"] = "idle"
				_emit_zone_snapshot(zones[win_zkey])
			_send_to_peer(winner_pid, {"op": "budokai_return_lobby", "keep_registered": true, "won": true})
		if loser_pid >= 0:
			_send_to_peer(loser_pid, {"op": "budokai_match_end", "won": false, "message": "Bạn đã thua trận! Tự động quay về Sảnh chờ..."})
			_switch_peer_zone(loser_pid, "budokai_lobby", 0)
			var lose_zkey := str(peers[loser_pid].get("zone_key", "")) if peers.has(loser_pid) else ""
			if zones.has(lose_zkey) and zones[lose_zkey]["players"].has(target_id):
				zones[lose_zkey]["players"][target_id]["alive"] = true
				zones[lose_zkey]["players"][target_id]["hp"] = float(zones[lose_zkey]["players"][target_id].get("max_hp", _player_max_hp))
				zones[lose_zkey]["players"][target_id]["respawn_timer_s"] = 0.0
				zones[lose_zkey]["players"][target_id]["act"] = "idle"
				_emit_zone_snapshot(zones[lose_zkey])
			_send_to_peer(loser_pid, {"op": "budokai_return_lobby", "keep_registered": false, "won": false})
		_hibernate_zone_if_empty(str(z.get("key", "")))
	else:
		_emit_zone_snapshot(z)


func _switch_peer_zone(
	pid: int,
	target_map: String,
	target_zone: int,
	keep_spectator: bool = false,
	force_exact_zone: bool = false,
	req_spawn_x: float = -999999.0,
	req_spawn_y: float = -999999.0,
	has_req_facing: bool = false,
	req_facing_left: bool = false
) -> void:
	var pinfo: Dictionary = peers[pid]
	var uid := str(pinfo["user_id"])
	var target_geo := _get_map_geo(target_map)
	var eff_zone := clampi(target_zone, 0, maxi(1, int(target_geo.get("zone_count", MAX_ZONES_PER_MAP))) - 1) if (keep_spectator or force_exact_zone) else _resolve_available_zone_id(target_map, target_zone, uid)
	if eff_zone < 0:
		_send_to_peer(pid, {
			"op": "zone_full",
			"map_id": target_map,
			"max_players_per_zone": int(target_geo.get("max_players_per_zone", MAX_PLAYERS_PER_ZONE)),
		})
		return
	if not keep_spectator:
		_release_budokai_spectator(uid)
	var old_key := str(pinfo.get("zone_key", ""))
	var old_map := ""
	var preserved_player: Dictionary = {}
	if zones.has(old_key):
		var old_z: Dictionary = zones[old_key]
		old_map = str(old_z.get("map_id", ""))
		if old_z["players"].has(uid):
			preserved_player = old_z["players"][uid].duplicate(true)
			old_z["players"].erase(uid)
		old_z["peer_ids"].erase(pid)
		_broadcast_zone(old_z, {"op": "zone_leave", "map_id": old_z["map_id"], "zone_id": old_z["zone_id"], "id": uid})
		_hibernate_zone_if_empty(old_key)

	var new_z := _get_or_create_zone(target_map, eff_zone, uid)
	pinfo["map_id"] = target_map
	pinfo["zone_id"] = eff_zone
	pinfo["zone_key"] = str(new_z["key"])
	if not (pid in new_z["peer_ids"]):
		new_z["peer_ids"].append(pid)
	var min_bx_sw := float(target_geo.get("min_x", _stage_left_x + 24.0))
	var max_bx_sw := float(target_geo.get("max_x", _stage_right_x - 24.0))
	var min_by_sw := float(target_geo.get("min_y", 40.0))
	var max_by_sw := float(target_geo.get("max_y", 1060.0))
	var default_sx := float(target_geo.get("spawn_x", 560.0))
	var eff_sx := clampf(req_spawn_x, min_bx_sw, max_bx_sw) if req_spawn_x > -900000.0 else default_sx
	var geo_sy_sw := float(target_geo.get("spawn_y", -999999.0))
	var default_sy := geo_sy_sw if geo_sy_sw > -900000.0 else _terrain_surface_y_for_map(target_map, eff_sx)
	var eff_sy := clampf(req_spawn_y, min_by_sw, maxf(max_by_sw, _terrain_surface_y_for_map(target_map, eff_sx))) if req_spawn_y > -900000.0 else default_sy
	if preserved_player.is_empty():
		var init_z_mana := _player_max_mana if str(pinfo["character_id"]) == "songoku" else 0.0
		preserved_player = {
			"id": uid,
			"kind": "player",
			"display_name": str(pinfo["display_name"]),
			"character_id": str(pinfo["character_id"]),
			"x": eff_sx,
			"y": eff_sy,
			"facing_left": req_facing_left if has_req_facing else false,
			"act": "idle",
			"hp": _player_max_hp,
			"max_hp": _player_max_hp,
			"mana": init_z_mana,
			"max_mana": _player_max_mana,
			"alive": true,
			"pk_tan_sat": false,
			"spectator_side": "",
			"respawn_timer_s": 0.0,
			"kame_cast_paid_ms": 0,
		}
	elif old_map != target_map:
		preserved_player["x"] = eff_sx
		preserved_player["y"] = eff_sy
		if has_req_facing:
			preserved_player["facing_left"] = req_facing_left
		preserved_player["act"] = "idle"
		preserved_player["barrier_until_ms"] = 0
		preserved_player["invuln_until_ms"] = 0
		if not bool(preserved_player.get("alive", true)):
			preserved_player["alive"] = true
			preserved_player["hp"] = float(preserved_player.get("max_hp", _player_max_hp))
			preserved_player["respawn_timer_s"] = 0.0
	if not keep_spectator:
		preserved_player["spectator_side"] = ""
	if bool(target_geo.get("peaceful_zone", false)):
		preserved_player["pk_tan_sat"] = false
	new_z["players"][uid] = preserved_player
	_send_to_peer(pid, {"op": "zone_joined", "map_id": target_map, "zone_id": eff_zone})
	_emit_zone_snapshot(new_z)
	if old_map == "budokai_arena" and target_map != "budokai_arena" and not budokai_match.is_empty():
		_step_budokai_tournament()


func _disconnect_peer(pid: int) -> void:
	if not peers.has(pid):
		return
	var pinfo: Dictionary = peers[pid]
	var zkey := str(pinfo.get("zone_key", ""))
	var uid := str(pinfo.get("user_id", ""))
	var prev_map := str(pinfo.get("map_id", ""))
	_release_budokai_spectator(uid)
	if zones.has(zkey):
		var z: Dictionary = zones[zkey]
		z["peer_ids"].erase(pid)
		if not uid.is_empty() and z["players"].has(uid):
			z["players"].erase(uid)
			_broadcast_zone(z, {"op": "zone_leave", "map_id": z["map_id"], "zone_id": z["zone_id"], "id": uid})
		_hibernate_zone_if_empty(zkey)
	peers.erase(pid)
	if prev_map == "budokai_arena" and not budokai_match.is_empty():
		_step_budokai_tournament()


func _step_active_zones(dt: float) -> void:
	_step_budokai_tournament()
	for z_val in zones.values():
		var z: Dictionary = z_val
		if (z["peer_ids"] as Array).is_empty():
			continue # Idle zone sleeps at 0 CPU
		# Step player respawns
		for p_val in z["players"].values():
			var p: Dictionary = p_val
			if not bool(p["alive"]):
				p["respawn_timer_s"] = maxf(0.0, float(p["respawn_timer_s"]) - dt)
				if float(p["respawn_timer_s"]) <= 0.0:
					var rmap := str(z.get("map_id", "rocky_plateau"))
					var rgeo := _get_map_geo(rmap)
					var rsx := float(rgeo.get("spawn_x", 560.0))
					var geo_sy_r := float(rgeo.get("spawn_y", -999999.0))
					p["alive"] = true
					p["hp"] = float(p["max_hp"])
					p["x"] = rsx
					p["y"] = geo_sy_r if geo_sy_r > -900000.0 else _terrain_surface_y_for_map(rmap, rsx)
					p["act"] = "idle"
		# Step monster respawns
		for m_val in z["monsters"].values():
			var m: Dictionary = m_val
			if not bool(m["alive"]):
				m["respawn_timer_s"] = maxf(0.0, float(m["respawn_timer_s"]) - dt)
				if float(m["respawn_timer_s"]) <= 0.0:
					m["alive"] = true
					m["hp"] = float(m["max_hp"])
		_emit_zone_snapshot(z)


func _serialize_public_player(p: Dictionary) -> Dictionary:
	return {
		"id": p.get("id", ""),
		"kind": "player",
		"display_name": p.get("display_name", "Player"),
		"character_id": p.get("character_id", "songoku"),
		"x": p.get("x", 0.0),
		"y": p.get("y", 0.0),
		"facing_left": bool(p.get("facing_left", false)),
		"act": p.get("act", "idle"),
		"hp": p.get("hp", _player_max_hp),
		"max_hp": p.get("max_hp", _player_max_hp),
		"mana": p.get("mana", 0.0),
		"max_mana": p.get("max_mana", _player_max_mana),
		"alive": bool(p.get("alive", true)),
		"pk_tan_sat": bool(p.get("pk_tan_sat", false)),
	}


func _emit_zone_snapshot(z: Dictionary) -> void:
	z["tick"] = int(z["tick"]) + 1
	var entities: Array[Dictionary] = []
	for p_val in z["players"].values():
		entities.append(_serialize_public_player(p_val as Dictionary))
	for m_val in z["monsters"].values():
		entities.append((m_val as Dictionary).duplicate(true))
	_broadcast_zone(z, {
		"op": "zone_snapshot",
		"map_id": z["map_id"],
		"zone_id": z["zone_id"],
		"tick": int(z["tick"]),
		"entities": entities,
	})
