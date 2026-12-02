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


func _zone_key(map_id: String, zone_id: int) -> String:
	return "%s:%d" % [map_id, clampi(zone_id, 0, MAX_ZONES_PER_MAP - 1)]


func _get_or_create_zone(map_id: String, zone_id: int) -> Dictionary:
	var zid := clampi(zone_id, 0, MAX_ZONES_PER_MAP - 1)
	var key := _zone_key(map_id, zid)
	if zones.has(key):
		return zones[key]
	var mons := {}
	var geo := _get_map_geo(map_id)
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
	var zone_id := clampi(req_zone, 0, MAX_ZONES_PER_MAP - 1)
	var spawn_x := clampf(float(claims.get("spawn_x", 560.0)), _stage_left_x + 40.0, _stage_right_x - 40.0)

	# Evict any older stale peer with the same user_id
	for other_pid_v in peers.keys():
		var other_pid := int(other_pid_v)
		if other_pid != pid and str(peers[other_pid].get("user_id", "")) == uid:
			_disconnect_peer(other_pid)

	var pinfo: Dictionary = peers[pid]
	pinfo["authenticated"] = true
	pinfo["user_id"] = uid
	pinfo["display_name"] = dname
	pinfo["character_id"] = cid
	pinfo["map_id"] = map_id
	pinfo["zone_id"] = zone_id

	var z := _get_or_create_zone(map_id, zone_id)
	pinfo["zone_key"] = str(z["key"])
	if not (pid in z["peer_ids"]):
		z["peer_ids"].append(pid)
	var z_geo := _get_map_geo(map_id)
	var min_bx_auth := float(z_geo.get("min_x", _stage_left_x + 24.0))
	var max_bx_auth := float(z_geo.get("max_x", _stage_right_x - 24.0))
	var eff_spawn_x := clampf(spawn_x, min_bx_auth, max_bx_auth)
	var spawn_y := _terrain_surface_y_for_map(map_id, eff_spawn_x)
	var init_mana := PLAYER_MAX_MANA if cid == "songoku" else 0.0
	z["players"][uid] = {
		"id": uid,
		"kind": "player",
		"display_name": dname,
		"character_id": cid,
		"x": eff_spawn_x,
		"y": spawn_y,
		"facing_left": false,
		"act": "idle",
		"hp": PLAYER_MAX_HP,
		"max_hp": PLAYER_MAX_HP,
		"mana": init_mana,
		"max_mana": PLAYER_MAX_MANA,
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
		_switch_peer_zone(pid, target_map, target_zone)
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
		var geo_now := _get_map_geo(map_id_now)
		var min_bx := float(geo_now.get("min_x", _stage_left_x + 24.0))
		var max_bx := float(geo_now.get("max_x", _stage_right_x - 24.0))
		var req_x := clampf(float(pkt.get("x", pdata["x"])), min_bx, max_bx)
		var max_y := _terrain_surface_y_for_map(map_id_now, req_x)
		var req_y := clampf(float(pkt.get("y", pdata["y"])), 40.0, max_y)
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
			pdata["pk_tan_sat"] = false if bool(geo_now.get("peaceful_zone", false)) else bool(pkt.get("pk_tan_sat", false))
		var act := str(pkt.get("act", "idle")).strip_edges()
		if not act.is_empty() and act.length() <= 36:
			pdata["act"] = act
		return

	if op == "set_pk_mode":
		var geo_pk := _get_map_geo(str(z.get("map_id", "rocky_plateau")))
		pdata["pk_tan_sat"] = false if bool(geo_pk.get("peaceful_zone", false)) else bool(pkt.get("pk_tan_sat", false))
		_emit_zone_snapshot(z)
		return

	if op == "player_pve_state":
		var raw_dmg := float(pkt.get("damage", 0.0))
		if is_nan(raw_dmg) or is_inf(raw_dmg):
			raw_dmg = 0.0
		var dmg := clampf(raw_dmg, 0.0, 250.0)
		var alive_req := bool(pkt.get("alive", true))
		if dmg > 0.0 and bool(pdata["alive"]):
			pdata["hp"] = maxf(0.0, float(pdata["hp"]) - dmg)
			if float(pdata["hp"]) <= 0.0 or not alive_req:
				pdata["hp"] = 0.0
				pdata["alive"] = false
				pdata["act"] = "ko"
				pdata["respawn_timer_s"] = _player_respawn_s
			_emit_zone_snapshot(z)
		return

	if op == "combat_action":
		_handle_combat_action(z, uid, pkt)
		return


func _handle_combat_action(z: Dictionary, attacker_id: String, pkt: Dictionary) -> void:
	if not z["players"].has(attacker_id):
		return
	var z_geo := _get_map_geo(str(z.get("map_id", "rocky_plateau")))
	if bool(z_geo.get("peaceful_zone", false)):
		return
	var attacker: Dictionary = z["players"][attacker_id]
	if not bool(attacker.get("alive", false)):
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
	var cd_ms := int(round(float(spec.get("cooldown_s", 0.0)) * 1000.0))
	if cd_ms > 0:
		var last_act_ms := int(cd_map.get(action, 0))
		if last_act_ms > 0 and (now_ms - last_act_ms) < cd_ms:
			return
	var target_kind := str(pkt.get("target_kind", "player"))
	var target_id := str(pkt.get("target_id", "")).strip_edges()
	if target_id.is_empty():
		return
	if target_kind == "player" and target_id == attacker_id:
		return

	var target: Dictionary = {}
	if target_kind == "player":
		if not z["players"].has(target_id):
			return
		target = z["players"][target_id]
		var can_pvp := bool(attacker.get("pk_tan_sat", false)) or bool(target.get("pk_tan_sat", false)) or bool(z.get("force_pvp_mode", false))
		if not can_pvp:
			return
	elif target_kind == "monster":
		if not z["monsters"].has(target_id):
			return
		target = z["monsters"][target_id]
	else:
		return
	if not bool(target.get("alive", false)):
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

	# Authoritative distance & continuous terrain LOS check (NEVER trust spoofed client pkt.x!)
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

	if cd_ms > 0:
		cd_map[action] = now_ms
		attacker["action_cd_ms"] = cd_map
	if action == "bukadai":
		attacker["bukadai_teleport_until_ms"] = now_ms + 1500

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
	if float(target["hp"]) <= 0.0:
		target["alive"] = false
		target["respawn_timer_s"] = _player_respawn_s if target_kind == "player" else _monster_respawn_s
		if target_kind == "player":
			target["act"] = "ko"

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
	_emit_zone_snapshot(z)


func _switch_peer_zone(pid: int, target_map: String, target_zone: int) -> void:
	var pinfo: Dictionary = peers[pid]
	var uid := str(pinfo["user_id"])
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

	var new_z := _get_or_create_zone(target_map, target_zone)
	pinfo["map_id"] = target_map
	pinfo["zone_id"] = target_zone
	pinfo["zone_key"] = str(new_z["key"])
	if not (pid in new_z["peer_ids"]):
		new_z["peer_ids"].append(pid)
	var target_geo := _get_map_geo(target_map)
	var default_sx := float(target_geo.get("spawn_x", 560.0))
	var default_sy := _terrain_surface_y_for_map(target_map, default_sx)
	if preserved_player.is_empty():
		var init_z_mana := PLAYER_MAX_MANA if str(pinfo["character_id"]) == "songoku" else 0.0
		preserved_player = {
			"id": uid,
			"kind": "player",
			"display_name": str(pinfo["display_name"]),
			"character_id": str(pinfo["character_id"]),
			"x": default_sx,
			"y": default_sy,
			"facing_left": false,
			"act": "idle",
			"hp": PLAYER_MAX_HP,
			"max_hp": PLAYER_MAX_HP,
			"mana": init_z_mana,
			"max_mana": PLAYER_MAX_MANA,
			"alive": true,
			"pk_tan_sat": false,
			"respawn_timer_s": 0.0,
			"kame_cast_paid_ms": 0,
		}
	elif old_map != target_map:
		preserved_player["x"] = default_sx
		preserved_player["y"] = default_sy
		preserved_player["act"] = "idle"
	if bool(target_geo.get("peaceful_zone", false)):
		preserved_player["pk_tan_sat"] = false
	new_z["players"][uid] = preserved_player
	_send_to_peer(pid, {"op": "zone_joined", "map_id": target_map, "zone_id": target_zone})
	_emit_zone_snapshot(new_z)


func _disconnect_peer(pid: int) -> void:
	if not peers.has(pid):
		return
	var pinfo: Dictionary = peers[pid]
	var zkey := str(pinfo.get("zone_key", ""))
	var uid := str(pinfo.get("user_id", ""))
	if zones.has(zkey):
		var z: Dictionary = zones[zkey]
		z["peer_ids"].erase(pid)
		if not uid.is_empty() and z["players"].has(uid):
			z["players"].erase(uid)
			_broadcast_zone(z, {"op": "zone_leave", "map_id": z["map_id"], "zone_id": z["zone_id"], "id": uid})
	peers.erase(pid)


func _step_active_zones(dt: float) -> void:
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
					p["alive"] = true
					p["hp"] = float(p["max_hp"])
					p["x"] = rsx
					p["y"] = _terrain_surface_y_for_map(rmap, rsx)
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
