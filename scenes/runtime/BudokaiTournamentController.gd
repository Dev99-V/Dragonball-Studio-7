class_name BudokaiTournamentController
extends RefCounted
## World Martial Arts Tournament (Đại hội võ thuật) Matchmaking, Check-in, Real-Time Bracket,
## Live TV Spectator Balconies (2x10 = 20/zone, walk-only, Peaceful) & Arena Combat State Machine.
## Implements Owner rules (2026-12-04):
## 1. Registration at West Center gate (`capsule_city_center` wx=2870) -> enter Waiting Lobby (`budokai_lobby`, Peaceful).
## 2. Lobby check-in timeout (`10.0s`): if a registered fighter is NOT present in `budokai_lobby` within 10s,
##    they are automatically disqualified (`disqualified_absent`) and the waiting opponent wins by walkover (`walkover_win`).
## 3. Auto-match into Arena (`budokai_arena`): once both contestants are present in `budokai_lobby`,
##    automatically transitions to `budokai_arena` (NO manual walk-in portal).
## 4. Arena Peaceful Default + 10s Ready Countdown: `budokai_arena` stays PEACEFUL (all combat/skills locked)
##    until both contestants are on the arena AND the 10.0s ready countdown reaches 0.0 -> unlocks PvP/skills (`fighting`).
## 5. Auto-return on defeat: losing fighter (KO) is automatically returned to `budokai_lobby` (wx=1192) and arena re-locks Peaceful.
## 6. Interactive Lobby Bracket Kiosk (`image copy 4.png`) -> real-time elimination bracket modal.
## 7. Interactive Lobby Arena TV (`image copy 5.png`) -> Live Spectator Mode on Left/Right special balconies (`image copy 6.png`),
##    max 20 spectators/zone (10 Left + 10 Right), walk-only strictly within balcony bounds, flight/jump/skills locked (Peaceful).

const BudokaiBracketModalScript = preload("res://scenes/runtime/BudokaiBracketModal.gd")
const BudokaiRegistrationModalScript = preload("res://scenes/runtime/BudokaiRegistrationModal.gd")
const RpgUiKitScript = preload("res://scenes/runtime/RpgUiKit.gd")

const LOBBY_CHECKIN_TIMEOUT_S := 10.0
const ARENA_READY_COUNTDOWN_S := 10.0
const MATCH_END_RETURN_DELAY_S := 2.2
const GATE_PROXIMITY_PX := 280.0
const WEST_GATE_WX := 2870.0
const REG_BOOTH_WX := 3388.0
const REG_BOOTH_INTERACT_DIST_PX := 220.0
const REG_BOOTH_HIT_RECT := Rect2(3295.0, 620.0, 186.0, 145.0)
const LOBBY_CENTER_SPAWN_WX := 1192.0
const ARENA_P1_SPAWN_WX := 920.0
const ARENA_P2_SPAWN_WX := 1480.0

const SPECTATOR_ZONE_CAP := 20
const SPECTATOR_SIDE_CAP := 10
const SPECTATOR_DEFAULT_SCALE := 0.44
const SPECTATOR_Z_INDEX := -16
const SPECTATOR_LEFT_DEFAULTS := {"min_x": 518.0, "max_x": 900.0, "floor_y": 512.0, "floor_y_left": 499.0, "floor_y_right": 525.0, "spawn_x": 702.0}
const SPECTATOR_RIGHT_DEFAULTS := {"min_x": 1500.0, "max_x": 1882.0, "floor_y": 512.0, "floor_y_left": 525.0, "floor_y_right": 499.0, "spawn_x": 1698.0}

var arena: Node2D = null

# Core tournament state
var registered: bool = false
var phase: String = "idle"  # idle | registered_waiting | checkin_10s | arena_countdown_10s | fighting | match_ended
var timer_s: float = 0.0
var end_delay_s: float = 0.0
var local_lost_pending_return: bool = false
var local_match_return_pending: bool = false
var local_match_won_return: bool = false
var last_result_code: String = ""  # "" | "walkover_win" | "disqualified_absent" | "victory" | "defeat"
var last_result_message: String = ""
var opponent_name: String = ""
var opponent_present_in_lobby: bool = false
var opponent_ready_in_arena: bool = false
var solo_bot_mode: bool = false
var solo_bot_slot: Dictionary = {}
var online_authoritative: bool = false

# Live TV Spectator Mode state (2 special balconies: 10 Left + 10 Right = 20/zone, Walk-only, Peaceful)
var is_spectator_mode: bool = false
var spectator_side: String = ""  # "" | "left" | "right"
var spectator_zone_id: int = 0
var spectator_balcony_min_x: float = 518.0
var spectator_balcony_max_x: float = 900.0
var spectator_floor_y: float = 512.0
var spectator_floor_y_left: float = 499.0
var spectator_floor_y_right: float = 525.0
var spectator_scale: float = SPECTATOR_DEFAULT_SCALE
var spectator_counts: Dictionary = {"left": 0, "right": 0}
var _saved_player_z_index: int = 30
var _saved_player_z_as_relative: bool = true
var _has_saved_player_z: bool = false
var _exhibition_fighters: Array[Dictionary] = []
var _exhibition_anim_time_s: float = 0.0

# Real-time tournament bracket tree (Quarterfinals -> Semifinals -> Final -> Champion)
var bracket_data: Dictionary = {}

# Frosted-glass HUD & Bracket Modal
var _hud_panel: PanelContainer = null
var _title_label: Label = null
var _status_label: Label = null
var _btn_row: HBoxContainer = null
var _btn_register: Button = null
var _btn_match_bot: Button = null
var _btn_test_opp_absent: Button = null
var _btn_test_self_absent: Button = null
var _btn_open_bracket: Button = null
var _btn_watch_tv: Button = null
var _btn_switch_balcony: Button = null
var _btn_arena_start_test: Button = null
var _btn_arena_sim_win: Button = null
var _btn_arena_sim_loss: Button = null
var _btn_leave_arena: Button = null
var _countdown_banner: PanelContainer = null
var _countdown_label: Label = null
var _bracket_modal: Control = null
var _registration_modal: Control = null
var _hud_built: bool = false


func _init() -> void:
	_init_default_bracket()


func setup(owner_arena: Node2D, hud_layer: CanvasLayer) -> void:
	arena = owner_arena
	if bracket_data.is_empty():
		_init_default_bracket()
	if hud_layer != null and not _hud_built:
		_build_hud(hud_layer)


func _local_fighter_display_name() -> String:
	if arena != null:
		var zs: Variant = arena.get("zone_sync")
		if zs != null:
			var dn := str(zs.get("local_display_name")).strip_edges()
			if not dn.is_empty():
				return dn
		var cid := str(arena.get("active_character_id")).strip_edges().to_lower()
		if cid == "tapion" or cid == "tapion_demo" or cid == "hero_tapion":
			return "Tapion (Bạn)"
	return "Son Goku (Bạn)"


func _init_default_bracket() -> void:
	var me := _local_fighter_display_name()
	bracket_data = {
		"tournament_name": "Đại hội Võ thuật Thế giới",
		"current_round_label": "Vòng Tứ Kết · Trực tiếp",
		"spectator_count": int(spectator_counts.get("left", 0)) + int(spectator_counts.get("right", 0)),
		"spectator_zone_cap": SPECTATOR_ZONE_CAP,
		"quarterfinals": [
			{"id": "QF1", "branch": "Tứ Kết 1 · Nhánh Trái", "p1": me, "p2": "Vegeta", "status": "pending", "winner": ""},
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


func _sync_local_bracket_progress(status_code: String, winner_name: String = "") -> void:
	if bracket_data.is_empty():
		_init_default_bracket()
	var me := _local_fighter_display_name()
	var opp := opponent_name if not opponent_name.is_empty() else "Vegeta"
	var qf: Array = bracket_data.get("quarterfinals", [])
	var sf: Array = bracket_data.get("semifinals", [])
	if qf.size() > 0 and qf[0] is Dictionary:
		var m0 := qf[0] as Dictionary
		m0["p1"] = me
		m0["p2"] = opp
		m0["status"] = status_code
		m0["winner"] = winner_name
		qf[0] = m0
	if sf.size() > 0 and sf[0] is Dictionary:
		var s0 := sf[0] as Dictionary
		s0["p1"] = winner_name if not winner_name.is_empty() else "Thắng TK1"
		sf[0] = s0
	bracket_data["quarterfinals"] = qf
	bracket_data["semifinals"] = sf
	bracket_data["spectator_count"] = int(spectator_counts.get("left", 0)) + int(spectator_counts.get("right", 0))
	bracket_data["spectator_zone_cap"] = SPECTATOR_ZONE_CAP
	if status_code == "live":
		bracket_data["current_round_label"] = "Tứ Kết 1 · ĐANG THI ĐẤU (%s vs %s)" % [me, opp]
	elif not winner_name.is_empty():
		bracket_data["current_round_label"] = "Tứ Kết 1 hoàn tất · %s vào Bán Kết 1!" % winner_name
	else:
		bracket_data["current_round_label"] = "Vòng Tứ Kết · Chờ ghép trận tại Sảnh chờ"
	if _bracket_modal != null and is_instance_valid(_bracket_modal) and _bracket_modal.visible:
		_bracket_modal.call(&"update_bracket", get_bracket_snapshot())


func get_bracket_snapshot() -> Dictionary:
	if bracket_data.is_empty():
		_init_default_bracket()
	var snap := bracket_data.duplicate(true)
	snap["spectator_count"] = int(spectator_counts.get("left", 0)) + int(spectator_counts.get("right", 0))
	snap["spectator_zone_cap"] = SPECTATOR_ZONE_CAP
	snap["spectator_zone_id"] = spectator_zone_id
	return snap


func open_bracket_modal() -> Dictionary:
	close_registration_modal()
	if _is_online_connected():
		_send_online_op("budokai_get_bracket", {})
	var snap := get_bracket_snapshot()
	if _bracket_modal != null and is_instance_valid(_bracket_modal):
		_bracket_modal.call(&"open_modal", snap)
	return snap


func close_bracket_modal() -> void:
	if _bracket_modal != null and is_instance_valid(_bracket_modal):
		_bracket_modal.call(&"close_modal")


func is_bracket_modal_open() -> bool:
	return _bracket_modal != null and is_instance_valid(_bracket_modal) and _bracket_modal.visible


func open_registration_modal() -> Dictionary:
	close_bracket_modal()
	if _registration_modal != null and is_instance_valid(_registration_modal):
		_registration_modal.call(&"open_modal", registered)
	return get_state_snapshot()


func close_registration_modal() -> void:
	if _registration_modal != null and is_instance_valid(_registration_modal):
		_registration_modal.call(&"close_modal")


func is_registration_modal_open() -> bool:
	return _registration_modal != null and is_instance_valid(_registration_modal) and _registration_modal.visible


func cancel_registration() -> Dictionary:
	registered = false
	if phase == "registered_waiting":
		phase = "idle"
	if _registration_modal != null and is_instance_valid(_registration_modal) and _registration_modal.visible:
		_registration_modal.call(&"update_registration_state", false)
	if arena != null:
		arena.call(&"show_portal_notice", "Đã hủy ghi danh Đại hội võ thuật.", 2.4)
	_refresh_hud()
	return get_state_snapshot()


func try_click_registration_npc_at_world_pos(world_pos: Vector2) -> bool:
	if arena == null or str(arena.get("current_map_id")) != "capsule_city_center":
		return false
	if not REG_BOOTH_HIT_RECT.has_point(world_pos):
		return false
	var pnode := arena.get("player_node") as Node2D
	if pnode == null or not is_instance_valid(pnode):
		return false
	if absf(pnode.position.x - REG_BOOTH_WX) > REG_BOOTH_INTERACT_DIST_PX:
		arena.call(&"show_portal_notice", "Hãy lại gần Trạm bán vé hơn để trò chuyện với NPC Ghi danh!", 2.2)
		return true
	open_registration_modal()
	return true


func handle_lobby_interaction(action: String) -> bool:
	var act := action.strip_edges()
	if act == "open_budokai_registration_npc":
		open_registration_modal()
		return true
	if act == "open_budokai_bracket":
		open_bracket_modal()
		return true
	if act == "enter_budokai_spectator":
		enter_spectator_mode()
		return true
	return false


func _make_btn(text: String, variant: String, icon_id: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	RpgUiKitScript.style_button(b, variant, icon_id, 12, 10, 5)
	b.pressed.connect(cb)
	return b


func _build_hud(hud_layer: CanvasLayer) -> void:
	_hud_built = true
	_hud_panel = PanelContainer.new()
	_hud_panel.name = "BudokaiTournamentHud"
	_hud_panel.visible = false
	_hud_panel.anchor_left = 1.0
	_hud_panel.anchor_right = 1.0
	_hud_panel.anchor_top = 0.0
	_hud_panel.anchor_bottom = 0.0
	_hud_panel.offset_left = -780.0
	_hud_panel.offset_right = -24.0
	_hud_panel.offset_top = 18.0
	_hud_panel.offset_bottom = 98.0
	_hud_panel.add_theme_stylebox_override(
		"panel",
		RpgUiKitScript.make_wood_panel_style(16, 8)
	)
	hud_layer.add_child(_hud_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_hud_panel.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	vb.add_child(top_hb)

	var badge_ic := TextureRect.new()
	badge_ic.texture = RpgUiKitScript.get_icon_texture("trophy", 16)
	badge_ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	top_hb.add_child(badge_ic)

	_title_label = Label.new()
	_title_label.text = "ĐẠI HỘI VÕ THUẬT"
	_title_label.add_theme_font_size_override("font_size", 14)
	_title_label.add_theme_color_override("font_color", RpgUiKitScript.COL_GOLD_BRIGHT)
	top_hb.add_child(_title_label)

	_status_label = Label.new()
	_status_label.text = "Khu Hòa Bình"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", RpgUiKitScript.COL_TEXT_CREAM)
	top_hb.add_child(_status_label)

	_btn_row = HBoxContainer.new()
	_btn_row.add_theme_constant_override("separation", 6)
	vb.add_child(_btn_row)

	_btn_register = _make_btn("Ghi danh tại cổng", "emerald", "scroll", Callable(self, "on_register_button_pressed"))
	_btn_match_bot = _make_btn("Ghép trận (Tự vào sàn)", "sapphire", "swords", Callable(self, "start_solo_matched_checkin"))
	_btn_open_bracket = _make_btn("Bảng đấu", "indigo", "bracket", Callable(self, "open_bracket_modal"))
	_btn_watch_tv = _make_btn("Xem Tivi (Khán đài)", "indigo", "eye", Callable(self, "enter_spectator_mode"))
	_btn_test_opp_absent = _make_btn("Test ĐT vắng 10s", "gold", "warn", Callable(self, "start_solo_opponent_absent_test"))
	_btn_test_self_absent = _make_btn("Test Mình vắng 10s", "crimson", "warn", Callable(self, "start_solo_self_absent_test"))
	_btn_switch_balcony = _make_btn("Đổi khán đài Trái/Phải", "sapphire", "swap", Callable(self, "switch_spectator_balcony_side"))
	_btn_arena_start_test = _make_btn("Đấu thử (Đếm ngược 10s)", "sapphire", "swords", Callable(self, "trigger_solo_arena_test_match"))
	_btn_arena_sim_win = _make_btn("Thử Thắng (Về sảnh)", "emerald", "trophy", Callable(self, "trigger_player_demo_victory"))
	_btn_arena_sim_loss = _make_btn("Thử Thua (Về sảnh)", "crimson", "warn", Callable(self, "trigger_player_forfeit_loss"))
	_btn_leave_arena = _make_btn("Rời về Sảnh chờ", "bronze", "flag", Callable(self, "request_leave_arena_to_lobby"))

	for b in [
		_btn_register, _btn_match_bot, _btn_open_bracket, _btn_watch_tv,
		_btn_test_opp_absent, _btn_test_self_absent,
		_btn_switch_balcony, _btn_arena_start_test, _btn_arena_sim_win, _btn_arena_sim_loss, _btn_leave_arena
	]:
		_btn_row.add_child(b)

	# Center big countdown / result frosted banner (clearly visible above fighting ring, never covers VIP box)
	_countdown_banner = PanelContainer.new()
	_countdown_banner.name = "BudokaiCountdownBanner"
	_countdown_banner.visible = false
	_countdown_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_banner.anchor_left = 0.5
	_countdown_banner.anchor_right = 0.5
	_countdown_banner.anchor_top = 0.0
	_countdown_banner.anchor_bottom = 0.0
	_countdown_banner.offset_left = -260.0
	_countdown_banner.offset_right = 260.0
	_countdown_banner.offset_top = 250.0
	_countdown_banner.offset_bottom = 298.0
	_countdown_banner.add_theme_stylebox_override(
		"panel",
		RpgUiKitScript.make_wood_panel_style(18, 10)
	)
	hud_layer.add_child(_countdown_banner)

	_countdown_label = Label.new()
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.add_theme_font_size_override("font_size", 20)
	_countdown_label.add_theme_color_override("font_color", RpgUiKitScript.COL_PARCHMENT)
	_countdown_banner.add_child(_countdown_label)

	# Real-time Tournament Bracket Modal overlay
	_bracket_modal = BudokaiBracketModalScript.new()
	hud_layer.add_child(_bracket_modal)
	if _bracket_modal.has_signal(&"watch_live_requested"):
		_bracket_modal.connect(&"watch_live_requested", Callable(self, "enter_spectator_mode"))

	# Ticket & Registration Clerk NPC interactive modal (`capsule_city_center` booth)
	_registration_modal = BudokaiRegistrationModalScript.new()
	hud_layer.add_child(_registration_modal)
	_registration_modal.connect(&"register_requested", Callable(self, "register_for_tournament"))
	_registration_modal.connect(&"register_and_enter_requested", Callable(self, "register_and_enter_lobby"))
	_registration_modal.connect(&"enter_lobby_requested", Callable(self, "enter_lobby_if_registered"))
	_registration_modal.connect(&"cancel_registration_requested", Callable(self, "cancel_registration"))


func _is_online_connected() -> bool:
	if arena == null or not bool(arena.get("alpha_session_active")):
		return false
	var tr: Variant = arena.get("net_transport")
	var zs: Variant = arena.get("zone_sync")
	return tr != null and zs != null and bool(tr.get("is_connected_state")) and bool(zs.call(&"is_ready_to_play"))


func _send_online_op(op: String, extra: Dictionary = {}) -> void:
	if not _is_online_connected():
		return
	var zs: Variant = arena.get("zone_sync")
	if zs != null and zs.has_method(&"send_budokai_action"):
		zs.call(&"send_budokai_action", op, extra)


func is_hud_point_hit(screen_pos: Vector2) -> bool:
	if is_bracket_modal_open() or is_registration_modal_open():
		return true
	if _hud_panel != null and _hud_panel.visible and _hud_panel.get_global_rect().has_point(screen_pos):
		return true
	return false


func is_arena_combat_unlocked() -> bool:
	return (not is_spectator_mode) and phase == "fighting"


func can_enter_budokai_lobby_via_portal() -> bool:
	if registered:
		return true
	if arena != null:
		arena.call(&"show_portal_notice", "Chưa ghi danh! Hãy tới Trạm bán vé bên phải gặp NPC để đăng ký trước khi vào Sảnh chờ.", 3.4)
	_refresh_hud()
	return false


func on_register_button_pressed() -> Dictionary:
	if not registered:
		return register_for_tournament()
	return enter_lobby_if_registered()


func enter_lobby_if_registered() -> Dictionary:
	if not can_enter_budokai_lobby_via_portal():
		return get_state_snapshot()
	if arena != null and str(arena.get("current_map_id")) != "budokai_lobby":
		arena.call(&"switch_map", "budokai_lobby", LOBBY_CENTER_SPAWN_WX, false, true)
	_refresh_hud()
	return get_state_snapshot()


func _apply_arena_peaceful_lock(is_peaceful: bool) -> void:
	if arena == null:
		return
	var map_id := str(arena.get("current_map_id"))
	if map_id == "budokai_lobby" or is_spectator_mode:
		is_peaceful = true
	elif map_id != "budokai_arena":
		return
	arena.set("current_map_peaceful_zone", is_peaceful)
	var fm: Variant = arena.get("field_manager")
	if fm != null:
		fm.call(&"set_peaceful_zone", is_peaceful)
		fm.call(&"set_pk_special_mode_override", not is_peaceful)
	if is_peaceful and bool(arena.get("hero_auto_battle_enabled")):
		arena.call(&"set_hero_auto_battle", false)


func _read_balcony_spec(side: String) -> Dictionary:
	var fallback := SPECTATOR_LEFT_DEFAULTS if side == "left" else SPECTATOR_RIGHT_DEFAULTS
	if arena == null:
		return fallback.duplicate(true)
	var scfg: Variant = arena.get("stage_config")
	if scfg is Dictionary:
		var map_d: Variant = (scfg as Dictionary).get("map", {})
		if map_d is Dictionary:
			var vb_d: Variant = (map_d as Dictionary).get("vip_booth", {})
			if vb_d is Dictionary:
				var sb_d: Variant = (vb_d as Dictionary).get("spectator_balconies", {})
				if sb_d is Dictionary:
					var sd: Variant = (sb_d as Dictionary).get(side, {})
					if sd is Dictionary and not (sd as Dictionary).is_empty():
						var out := (sd as Dictionary).duplicate(true)
						out["spectator_scale"] = float((sb_d as Dictionary).get("spectator_scale", SPECTATOR_DEFAULT_SCALE))
						out["spectator_z_index"] = int((sb_d as Dictionary).get("spectator_z_index", SPECTATOR_Z_INDEX))
						return out
	var fb := fallback.duplicate(true)
	fb["spectator_scale"] = SPECTATOR_DEFAULT_SCALE
	fb["spectator_z_index"] = SPECTATOR_Z_INDEX
	return fb


func _restore_player_visual_from_spectator() -> void:
	if arena == null:
		return
	var pnode := arena.get("player_node") as Node2D
	if pnode != null and is_instance_valid(pnode):
		if _has_saved_player_z:
			pnode.z_as_relative = _saved_player_z_as_relative
			pnode.z_index = _saved_player_z_index
		else:
			pnode.z_as_relative = true
		var base_sc := float(arena.get("char_scale"))
		if base_sc <= 0.05:
			base_sc = 2.0
		var face_left := bool(arena.get("player_facing_left"))
		pnode.scale = Vector2(-base_sc if face_left else base_sc, base_sc)
	_has_saved_player_z = false


func _clear_exhibition_duelists() -> void:
	for rec in _exhibition_fighters:
		var n := rec.get("node", null) as Node
		if n != null and is_instance_valid(n):
			n.queue_free()
	_exhibition_fighters.clear()
	_exhibition_anim_time_s = 0.0


func _spawn_exhibition_duelists() -> void:
	_clear_exhibition_duelists()
	if arena == null or _is_online_connected():
		return
	var parent_layer: Node = arena.get("fighters_layer") as Node
	if parent_layer == null or not is_instance_valid(parent_layer):
		parent_layer = arena
	var specs := [
		{"cid": "tapion", "tscn": "res://assets/tapion/godot_bundle/godot/tapion.tscn", "x": 980.0, "face_left": false, "scale": 1.0, "name": "Tapion"},
		{"cid": "drum", "tscn": "res://assets/drum/godot_bundle/godot/drum.tscn", "x": 1420.0, "face_left": true, "scale": 1.0, "name": "Drum"},
	]
	for sp_cfg in specs:
		var tscn_p := str(sp_cfg["tscn"])
		if not ResourceLoader.exists(tscn_p):
			continue
		var ps := ResourceLoader.load(tscn_p) as PackedScene
		if ps == null:
			continue
		var root := ps.instantiate() as Node2D
		if root == null:
			continue
		root.name = "BudokaiExhibition_%s" % str(sp_cfg["cid"])
		var gy := float(arena.call(&"_ground_y_at", float(sp_cfg["x"])))
		var fl := bool(sp_cfg["face_left"])
		var sc := float(sp_cfg.get("scale", 1.0))
		parent_layer.add_child(root)
		arena.call(&"_configure_fighter_instance", root, float(sp_cfg["x"]), gy, fl, sc)
		root.z_index = 28
		var anim := root.get_node_or_null("Sprite") as AnimatedSprite2D
		if anim != null and anim.sprite_frames != null:
			var clip: StringName = &"attack_light" if anim.sprite_frames.has_animation(&"attack_light") else (&"idle" if anim.sprite_frames.has_animation(&"idle") else StringName(anim.sprite_frames.get_animation_names()[0]))
			anim.play(clip)
		_exhibition_fighters.append({
			"node": root,
			"anim": anim,
			"base_x": float(sp_cfg["x"]),
			"face_left": fl,
			"scale": sc,
		})


func _step_exhibition_duelists(delta: float) -> void:
	if _exhibition_fighters.is_empty() or not is_spectator_mode:
		return
	_exhibition_anim_time_s += delta
	for i in range(_exhibition_fighters.size()):
		var rec := _exhibition_fighters[i]
		var root := rec.get("node", null) as Node2D
		var anim := rec.get("anim", null) as AnimatedSprite2D
		if root == null or not is_instance_valid(root) or anim == null or not is_instance_valid(anim):
			continue
		var phase_t := _exhibition_anim_time_s * 1.45 + float(i) * PI
		var dash_x := sin(phase_t) * 84.0 * (1.0 if i == 0 else -1.0)
		var base_x := float(rec.get("base_x", 1200.0))
		root.position.x = clampf(base_x + dash_x, 660.0, 1740.0)
		if anim.sprite_frames != null:
			var want_clip: StringName = &"attack_light" if absf(cos(phase_t)) > 0.45 else (&"walk" if anim.sprite_frames.has_animation(&"walk") else &"idle")
			if not anim.sprite_frames.has_animation(want_clip):
				want_clip = &"idle" if anim.sprite_frames.has_animation(&"idle") else StringName(anim.sprite_frames.get_animation_names()[0])
			if anim.animation != want_clip or not anim.is_playing():
				anim.play(want_clip)


func get_spectator_floor_y_at(wx: float) -> float:
	var span := maxf(1.0, spectator_balcony_max_x - spectator_balcony_min_x)
	var t := clampf((wx - spectator_balcony_min_x) / span, 0.0, 1.0)
	return lerpf(spectator_floor_y_left, spectator_floor_y_right, t)


func _place_player_on_spectator_balcony(side: String) -> void:
	if arena == null:
		return
	var spec := _read_balcony_spec(side)
	spectator_side = side
	spectator_balcony_min_x = float(spec.get("min_x", 518.0 if side == "left" else 1500.0))
	spectator_balcony_max_x = float(spec.get("max_x", 900.0 if side == "left" else 1882.0))
	spectator_floor_y = float(spec.get("floor_y", 512.0))
	spectator_floor_y_left = float(spec.get("floor_y_left", spectator_floor_y))
	spectator_floor_y_right = float(spec.get("floor_y_right", spectator_floor_y))
	spectator_scale = float(spec.get("spectator_scale", SPECTATOR_DEFAULT_SCALE))
	var spawn_x := float(spec.get("spawn_x", (spectator_balcony_min_x + spectator_balcony_max_x) * 0.5))
	var spawn_y := get_spectator_floor_y_at(spawn_x)
	var face_left := (side == "right")

	var pnode := arena.get("player_node") as Node2D
	if pnode != null and is_instance_valid(pnode):
		if not _has_saved_player_z:
			_saved_player_z_index = int(pnode.z_index)
			_saved_player_z_as_relative = bool(pnode.z_as_relative)
			_has_saved_player_z = true
		pnode.z_as_relative = false
		pnode.z_index = int(spec.get("spectator_z_index", SPECTATOR_Z_INDEX))
		pnode.position = Vector2(spawn_x, spawn_y)
		arena.set("player_facing_left", face_left)
		arena.set("player_vy", 0.0)
		pnode.scale = Vector2(-spectator_scale if face_left else spectator_scale, spectator_scale)
		if pnode.get("flight_state") != null:
			pnode.set("flight_state", "ground")
		if pnode.get("hover_timer_s") != null:
			pnode.set("hover_timer_s", 0.0)
		var spr := pnode.get_node_or_null("Sprite") as AnimatedSprite2D
		if spr != null:
			spr.position.y = 0.0
			if spr.sprite_frames != null and spr.sprite_frames.has_animation(&"idle"):
				spr.play(&"idle")


func enter_spectator_mode(preferred_side: String = "") -> Dictionary:
	close_bracket_modal()
	_clear_solo_bot()
	var side := preferred_side.strip_edges().to_lower()
	if side != "left" and side != "right":
		if int(spectator_counts.get("left", 0)) < SPECTATOR_SIDE_CAP:
			side = "left"
		elif int(spectator_counts.get("right", 0)) < SPECTATOR_SIDE_CAP:
			side = "right"
		else:
			spectator_zone_id += 1
			spectator_counts = {"left": 0, "right": 0}
			side = "left"

	# Update solo local spectator counts cleanly (authoritative count overrides on online ack)
	if not _is_online_connected():
		if not is_spectator_mode:
			spectator_counts[side] = mini(SPECTATOR_SIDE_CAP, int(spectator_counts.get(side, 0)) + 1)
		elif spectator_side != side:
			if spectator_side == "left" or spectator_side == "right":
				spectator_counts[spectator_side] = maxi(0, int(spectator_counts.get(spectator_side, 0)) - 1)
			spectator_counts[side] = mini(SPECTATOR_SIDE_CAP, int(spectator_counts.get(side, 0)) + 1)

	is_spectator_mode = true
	spectator_side = side
	if arena != null:
		if str(arena.get("current_map_id")) != "budokai_arena":
			arena.call(&"switch_map", "budokai_arena", 692.0 if side == "left" else 1708.0, side == "right", true)
		_apply_arena_peaceful_lock(true)
		_place_player_on_spectator_balcony(side)
		_spawn_exhibition_duelists()
		var side_vn := "Trái" if side == "left" else "Phải"
		var total_in_zone := int(spectator_counts.get("left", 0)) + int(spectator_counts.get("right", 0))
		arena.call(
			&"show_portal_notice",
			"Khán đài Đặc biệt %s · Khu %d (%d/10 bên · %d/20 khu) — Hòa Bình (Chỉ đi bộ)" % [
				side_vn, spectator_zone_id, int(spectator_counts.get(side, 0)), total_in_zone
			],
			3.4
		)
	if _is_online_connected():
		_send_online_op("budokai_spectate", {"preferred_side": side, "zone_id": spectator_zone_id})
	_refresh_hud()
	return get_state_snapshot()


func switch_spectator_balcony_side() -> Dictionary:
	if not is_spectator_mode:
		return get_state_snapshot()
	var next_side := "right" if spectator_side == "left" else "left"
	return enter_spectator_mode(next_side)


func leave_spectator_mode() -> bool:
	if not is_spectator_mode:
		return false
	var prev_side := spectator_side
	is_spectator_mode = false
	spectator_side = ""
	if not _is_online_connected() and (prev_side == "left" or prev_side == "right"):
		spectator_counts[prev_side] = maxi(0, int(spectator_counts.get(prev_side, 0)) - 1)
	_clear_exhibition_duelists()
	_restore_player_visual_from_spectator()
	if _is_online_connected():
		_send_online_op("budokai_leave_spectate", {})
	if arena != null and str(arena.get("current_map_id")) == "budokai_arena":
		arena.call(&"switch_map", "budokai_lobby", LOBBY_CENTER_SPAWN_WX, false, true)
	_refresh_hud()
	return true


func _clear_solo_bot() -> void:
	if arena == null:
		return
	var fm: Variant = arena.get("field_manager")
	if fm != null:
		var bslot: Dictionary = fm.get("boss_slot")
		if not bslot.is_empty() and bool(bslot.get("budokai_opponent", false)):
			var bn := bslot.get("node", null) as Node
			if bn != null and is_instance_valid(bn):
				bn.queue_free()
			fm.set("boss_slot", {})
		if not solo_bot_slot.is_empty():
			var slots: Array = fm.get("slots")
			var idx := slots.find(solo_bot_slot)
			if idx >= 0:
				var n := solo_bot_slot.get("node", null) as Node
				if n != null and is_instance_valid(n):
					n.queue_free()
				slots.remove_at(idx)
	solo_bot_slot = {}


func _spawn_solo_opponent_on_ring() -> void:
	_clear_solo_bot()
	if arena == null:
		return
	var fm: Variant = arena.get("field_manager")
	if fm == null:
		return
	# Use Drum boss prefab on the opposite ring corner (x = 1480.0, facing left) for crisp solo sparring!
	var spawned: Variant = fm.call(&"spawn_boss", "drum", ARENA_P2_SPAWN_WX)
	if spawned is Dictionary and not (spawned as Dictionary).is_empty():
		solo_bot_slot = spawned as Dictionary
		solo_bot_slot["display_name"] = opponent_name if not opponent_name.is_empty() else "Đối thủ Đại hội"
		solo_bot_slot["facing_left"] = true
		solo_bot_slot["budokai_opponent"] = true
		var bn := solo_bot_slot.get("node", null) as Node2D
		if bn != null and is_instance_valid(bn):
			var gy := float(arena.call(&"_ground_y_at", ARENA_P2_SPAWN_WX))
			bn.position = Vector2(ARENA_P2_SPAWN_WX, gy)


func on_map_changed(new_map_id: String) -> void:
	close_bracket_modal()
	close_registration_modal()
	if new_map_id != "budokai_arena" and is_spectator_mode:
		var prev_side := spectator_side
		is_spectator_mode = false
		spectator_side = ""
		if not _is_online_connected() and (prev_side == "left" or prev_side == "right"):
			spectator_counts[prev_side] = maxi(0, int(spectator_counts.get(prev_side, 0)) - 1)
		_clear_exhibition_duelists()
		_restore_player_visual_from_spectator()

	if new_map_id == "budokai_lobby":
		_clear_solo_bot()
		_clear_exhibition_duelists()
		_apply_arena_peaceful_lock(true)
		if _is_online_connected() and registered:
			_send_online_op("budokai_checkin", {"map_id": "budokai_lobby"})
		# If player just returned to lobby during a solo checkin window where opponent was waiting -> auto enter arena!
		if phase == "checkin_10s" and solo_bot_mode and opponent_present_in_lobby:
			_enter_arena_auto_match()
	elif new_map_id == "budokai_arena":
		if is_spectator_mode:
			_apply_arena_peaceful_lock(true)
			_place_player_on_spectator_balcony(spectator_side if not spectator_side.is_empty() else "left")
		elif phase != "arena_countdown_10s" and phase != "fighting":
			phase = "idle"
			timer_s = 0.0
			_apply_arena_peaceful_lock(true)
		elif phase == "arena_countdown_10s":
			_apply_arena_peaceful_lock(true)
		else:
			_apply_arena_peaceful_lock(false)
	else:
		_clear_solo_bot()
		_clear_exhibition_duelists()
		is_spectator_mode = false
		spectator_side = ""
		var fm_leave: Variant = arena.get("field_manager") if arena != null else null
		if fm_leave != null and fm_leave.has_method(&"set_pk_special_mode_override"):
			fm_leave.call(&"set_pk_special_mode_override", false)
		# Leaving lobby while checkin_10s is active keeps the 10s absence timer & registration ticking!
		# Voluntarily leaving to West Center when NOT in checkin_10s clears registration so re-entry requires re-registering at gate.
		if phase != "checkin_10s":
			registered = false
		if phase == "arena_countdown_10s" or phase == "fighting" or phase == "match_ended":
			phase = "idle"
			timer_s = 0.0
			end_delay_s = 0.0
			local_lost_pending_return = false
			local_match_return_pending = false
			local_match_won_return = false
	_refresh_hud()


func register_for_tournament() -> Dictionary:
	registered = true
	last_result_code = ""
	last_result_message = ""
	if phase == "idle" or phase == "match_ended":
		phase = "registered_waiting"
		timer_s = 0.0
	_sync_local_bracket_progress("pending", "")
	if _registration_modal != null and is_instance_valid(_registration_modal) and _registration_modal.visible:
		_registration_modal.call(&"update_registration_state", true)
	if _is_online_connected():
		online_authoritative = true
		_send_online_op("budokai_register", {"map_id": str(arena.get("current_map_id"))})
	else:
		online_authoritative = false
	if arena != null:
		arena.call(&"show_portal_notice", "Đã ghi danh Đại hội võ thuật! Bấm bảng cổng [Đại hội võ thuật] hoặc nút để vào Sảnh chờ.", 3.2)
	_refresh_hud()
	return get_state_snapshot()


func register_and_enter_lobby() -> Dictionary:
	register_for_tournament()
	if arena != null and str(arena.get("current_map_id")) != "budokai_lobby":
		arena.call(&"switch_map", "budokai_lobby", LOBBY_CENTER_SPAWN_WX, false, true)
	_refresh_hud()
	return get_state_snapshot()


func start_checkin_window(opponent_present: bool, is_solo_bot: bool = true, opp_label: String = "Thí sinh Đại hội") -> Dictionary:
	registered = true
	solo_bot_mode = is_solo_bot
	opponent_present_in_lobby = opponent_present
	opponent_name = opp_label
	last_result_code = ""
	last_result_message = ""
	phase = "checkin_10s"
	timer_s = LOBBY_CHECKIN_TIMEOUT_S
	local_lost_pending_return = false
	_sync_local_bracket_progress("pending", "")

	# If BOTH local player AND opponent are already inside `budokai_lobby` -> auto-enter `budokai_arena` immediately!
	var cur_map := str(arena.get("current_map_id")) if arena != null else ""
	if cur_map == "budokai_lobby" and opponent_present_in_lobby:
		_enter_arena_auto_match()
	_refresh_hud()
	return get_state_snapshot()


func start_solo_matched_checkin() -> void:
	if _is_online_connected():
		register_for_tournament()
		_send_online_op("budokai_checkin", {"map_id": "budokai_lobby"})
		return
	start_checkin_window(true, true, "Đối thủ Đại hội (Bot)")


func start_solo_opponent_absent_test() -> void:
	start_checkin_window(false, true, "Đối thủ vắng mặt")
	if arena != null:
		arena.call(&"show_portal_notice", "Bắt đầu điểm danh 10s tại Sảnh chờ — Đối thủ chưa có mặt!", 2.5)


func start_solo_self_absent_test() -> void:
	# Starts a 10s check-in where opponent is waiting in lobby; moves player out or warns them to step out to test DQ!
	registered = true
	solo_bot_mode = true
	opponent_present_in_lobby = true
	opponent_name = "Đối thủ chờ ở Sảnh"
	last_result_code = ""
	last_result_message = ""
	phase = "checkin_10s"
	timer_s = LOBBY_CHECKIN_TIMEOUT_S
	_sync_local_bracket_progress("pending", "")
	if arena != null and str(arena.get("current_map_id")) == "budokai_lobby":
		# Step out to West Center gate so player can observe the 10s absence DQ (or rush back in time!)
		arena.call(&"switch_map", "capsule_city_center", WEST_GATE_WX, false, true)
		arena.call(&"show_portal_notice", "Bạn đang ngoài Sảnh chờ! Vào Sảnh trong 10s kẻo bị xử thua tự động!", 3.5)
	_refresh_hud()


func _enter_arena_auto_match() -> void:
	if is_spectator_mode:
		is_spectator_mode = false
		spectator_side = ""
		_clear_exhibition_duelists()
		_restore_player_visual_from_spectator()
	phase = "arena_countdown_10s"
	timer_s = ARENA_READY_COUNTDOWN_S
	opponent_ready_in_arena = true
	last_result_code = ""
	last_result_message = ""
	local_lost_pending_return = false
	local_match_return_pending = false
	local_match_won_return = false
	_sync_local_bracket_progress("live", "")
	if arena != null:
		if str(arena.get("current_map_id")) != "budokai_arena":
			arena.call(&"switch_map", "budokai_arena", ARENA_P1_SPAWN_WX, false, true)
		else:
			var pnode := arena.get("player_node") as Node2D
			if pnode != null and is_instance_valid(pnode):
				var gy := float(arena.call(&"_ground_y_at", ARENA_P1_SPAWN_WX))
				pnode.position = Vector2(ARENA_P1_SPAWN_WX, gy)
		_apply_arena_peaceful_lock(true)
		if solo_bot_mode:
			_spawn_solo_opponent_on_ring()
	_refresh_hud()


func trigger_solo_arena_test_match() -> Dictionary:
	registered = true
	solo_bot_mode = true
	opponent_present_in_lobby = true
	opponent_name = "Đối thủ Đại hội (Bot)"
	_enter_arena_auto_match()
	return get_state_snapshot()


func trigger_player_demo_victory() -> Dictionary:
	if phase != "fighting" and phase != "arena_countdown_10s":
		return get_state_snapshot()
	_conclude_match(true, "victory", "CHIẾN THẮNG! Tự động rời sàn về Sảnh chờ ghép trận tiếp theo...")
	return get_state_snapshot()


func trigger_player_forfeit_loss() -> Dictionary:
	if phase != "fighting" and phase != "arena_countdown_10s":
		return get_state_snapshot()
	_conclude_match(false, "defeat", "Bạn đã thua trận! Tự động quay về Sảnh chờ...")
	return get_state_snapshot()


func request_leave_arena_to_lobby() -> bool:
	if is_spectator_mode:
		return leave_spectator_mode()
	if arena == null or str(arena.get("current_map_id")) != "budokai_arena":
		return false
	# Locked during 10s countdown & active fight! Only allowed when Arena is Peaceful (idle / match_ended)
	if phase == "arena_countdown_10s" or phase == "fighting":
		arena.call(&"show_portal_notice", "Không thể rời sàn khi đang chuẩn bị / thi đấu!", 2.0)
		return false
	_clear_solo_bot()
	phase = "registered_waiting" if (registered and last_result_code == "victory") else "idle"
	timer_s = 0.0
	end_delay_s = 0.0
	local_lost_pending_return = false
	local_match_return_pending = false
	local_match_won_return = false
	arena.call(&"switch_map", "budokai_lobby", LOBBY_CENTER_SPAWN_WX, false, true)
	_refresh_hud()
	return true


func _conclude_match(local_won: bool, code: String, msg: String) -> void:
	phase = "match_ended"
	timer_s = 0.0
	last_result_code = code
	last_result_message = msg
	# Owner rule (2026-12-05): BOTH KO (defeat) AND victory auto-return to Waiting Lobby;
	# winner keeps `registered = true` to await the next match!
	local_lost_pending_return = not local_won
	local_match_return_pending = true
	local_match_won_return = local_won
	end_delay_s = MATCH_END_RETURN_DELAY_S
	var winner_nm := _local_fighter_display_name() if local_won else (opponent_name if not opponent_name.is_empty() else "Đối thủ Đại hội")
	_sync_local_bracket_progress("completed", winner_nm)
	_apply_arena_peaceful_lock(true)
	if arena != null:
		arena.call(&"show_portal_notice", msg, 3.2)
	_refresh_hud()


func apply_server_budokai_event(ev: Dictionary) -> void:
	if ev.is_empty():
		return
	online_authoritative = true
	solo_bot_mode = false
	var ev_op := str(ev.get("op", ""))
	if ev_op == "budokai_state":
		registered = bool(ev.get("registered", registered))
		phase = str(ev.get("phase", phase))
		timer_s = maxf(0.0, float(ev.get("timer_s", timer_s)))
		opponent_name = str(ev.get("opponent_name", opponent_name))
		opponent_present_in_lobby = bool(ev.get("opponent_present_in_lobby", opponent_present_in_lobby))
		opponent_ready_in_arena = bool(ev.get("opponent_ready_in_arena", opponent_ready_in_arena))
		if arena != null and str(arena.get("current_map_id")) == "budokai_arena":
			_apply_arena_peaceful_lock(is_spectator_mode or phase != "fighting")
	elif ev_op == "budokai_bracket":
		var bdata: Variant = ev.get("bracket", {})
		if bdata is Dictionary and not (bdata as Dictionary).is_empty():
			bracket_data = (bdata as Dictionary).duplicate(true)
			if _bracket_modal != null and is_instance_valid(_bracket_modal) and _bracket_modal.visible:
				_bracket_modal.call(&"update_bracket", get_bracket_snapshot())
	elif ev_op == "budokai_spectate_ok":
		is_spectator_mode = true
		var assigned_side := str(ev.get("side", "left"))
		spectator_zone_id = int(ev.get("zone_id", spectator_zone_id))
		spectator_counts["left"] = int(ev.get("left_count", spectator_counts.get("left", 0)))
		spectator_counts["right"] = int(ev.get("right_count", spectator_counts.get("right", 0)))
		if arena != null:
			if str(arena.get("current_map_id")) != "budokai_arena":
				arena.call(&"switch_map", "budokai_arena", 692.0 if assigned_side == "left" else 1708.0, assigned_side == "right", true)
			_apply_arena_peaceful_lock(true)
			_place_player_on_spectator_balcony(assigned_side)
	elif ev_op == "budokai_match_start":
		if is_spectator_mode:
			is_spectator_mode = false
			spectator_side = ""
			_clear_exhibition_duelists()
			_restore_player_visual_from_spectator()
		registered = true
		opponent_name = str(ev.get("opponent_name", "Đối thủ"))
		opponent_present_in_lobby = true
		opponent_ready_in_arena = true
		phase = "arena_countdown_10s"
		timer_s = float(ev.get("countdown_s", ARENA_READY_COUNTDOWN_S))
		_sync_local_bracket_progress("live", "")
		var spawn_x := float(ev.get("spawn_x", ARENA_P1_SPAWN_WX))
		var face_left := bool(ev.get("facing_left", false))
		if arena != null:
			arena.call(&"switch_map", "budokai_arena", spawn_x, face_left, true)
			_apply_arena_peaceful_lock(true)
			arena.call(&"show_portal_notice", "Ghép trận thành công! Đếm ngược 10s chuẩn bị...", 3.0)
	elif ev_op == "budokai_fight_unlock":
		phase = "fighting"
		timer_s = 0.0
		_apply_arena_peaceful_lock(is_spectator_mode)
		if arena != null:
			arena.call(&"show_portal_notice", "THI ĐẤU BẮT ĐẦU! Kỹ năng đã được mở khóa!", 2.6)
	elif ev_op == "budokai_walkover_win":
		phase = "match_ended"
		timer_s = 0.0
		registered = false
		last_result_code = "walkover_win"
		last_result_message = str(ev.get("message", "Đối thủ vắng mặt quá 10s — Bạn được xét THẮNG!"))
		_sync_local_bracket_progress("walkover", _local_fighter_display_name())
		if arena != null:
			arena.call(&"show_portal_notice", last_result_message, 3.8)
	elif ev_op == "budokai_disqualified":
		phase = "match_ended"
		timer_s = 0.0
		registered = false
		last_result_code = "disqualified_absent"
		last_result_message = str(ev.get("message", "Vắng mặt ở Sảnh chờ quá 10s — Bạn đã bị loại!"))
		_sync_local_bracket_progress("dq", opponent_name if not opponent_name.is_empty() else "Đối thủ Đại hội")
		if arena != null:
			arena.call(&"show_portal_notice", last_result_message, 3.8)
	elif ev_op == "budokai_match_end":
		var local_won := bool(ev.get("won", false))
		var msg := str(ev.get("message", "Bạn đã chiến thắng!" if local_won else "Bạn đã thua trận! Quay về Sảnh chờ..."))
		_conclude_match(local_won, "victory" if local_won else "defeat", msg)
	elif ev_op == "budokai_return_lobby":
		_clear_solo_bot()
		_clear_exhibition_duelists()
		if is_spectator_mode:
			is_spectator_mode = false
			spectator_side = ""
			_restore_player_visual_from_spectator()
		var keep_reg := bool(ev.get("keep_registered", false))
		phase = "registered_waiting" if keep_reg else "idle"
		timer_s = 0.0
		end_delay_s = 0.0
		local_lost_pending_return = false
		local_match_return_pending = false
		local_match_won_return = false
		registered = keep_reg
		if arena != null:
			var fm: Variant = arena.get("field_manager")
			if fm != null:
				fm.call(&"respawn_player_at_left")
			arena.call(&"switch_map", "budokai_lobby", LOBBY_CENTER_SPAWN_WX, false, true)
			if keep_reg:
				arena.call(&"show_portal_notice", "CHIẾN THẮNG! Đã về Sảnh chờ — Chờ ghép trận tiếp theo!", 3.2)
	_refresh_hud()


func step(delta: float) -> void:
	if arena == null:
		return
	var dt := maxf(0.0, delta)
	var map_id := str(arena.get("current_map_id"))

	if is_spectator_mode and map_id == "budokai_arena":
		_apply_arena_peaceful_lock(true)
		_step_exhibition_duelists(dt)

	if not online_authoritative:
		if phase == "checkin_10s":
			var self_in_lobby := (map_id == "budokai_lobby")
			if self_in_lobby and opponent_present_in_lobby:
				_enter_arena_auto_match()
			else:
				timer_s = maxf(0.0, timer_s - dt)
				if timer_s <= 0.0:
					registered = false
					if self_in_lobby and not opponent_present_in_lobby:
						phase = "match_ended"
						last_result_code = "walkover_win"
						last_result_message = "Đối thủ không có mặt tại Sảnh chờ sau 10s (Bị loại) — Bạn được xét THẮNG!"
						_sync_local_bracket_progress("walkover", _local_fighter_display_name())
						arena.call(&"show_portal_notice", last_result_message, 4.0)
					elif (not self_in_lobby) and opponent_present_in_lobby:
						phase = "match_ended"
						last_result_code = "disqualified_absent"
						last_result_message = "Bạn không có mặt tại Sảnh chờ sau 10s — Tự động BỊ LOẠI! Đối thủ được xét thắng."
						_sync_local_bracket_progress("dq", opponent_name if not opponent_name.is_empty() else "Đối thủ Đại hội")
						arena.call(&"show_portal_notice", last_result_message, 4.0)
					else:
						phase = "match_ended"
						last_result_code = "disqualified_absent"
						last_result_message = "Cả 2 thí sinh vắng mặt sau 10s — Hủy lượt đấu!"
						_sync_local_bracket_progress("dq", "")
		elif phase == "arena_countdown_10s":
			if map_id == "budokai_arena" and not is_spectator_mode:
				_apply_arena_peaceful_lock(true)
				if opponent_ready_in_arena:
					timer_s = maxf(0.0, timer_s - dt)
					if timer_s <= 0.0:
						phase = "fighting"
						_apply_arena_peaceful_lock(false)
						arena.call(&"show_portal_notice", "HẾT 10s CHUẨN BỊ — THI ĐẤU BẮT ĐẦU!", 2.5)
		elif phase == "fighting":
			if map_id == "budokai_arena" and not is_spectator_mode:
				var fm: Variant = arena.get("field_manager")
				if fm != null:
					var p_dead := bool(fm.get("player_dead")) or float(fm.get("player_hp")) <= 0.0
					var opp_dead := false
					if solo_bot_mode and not solo_bot_slot.is_empty():
						opp_dead = (not bool(solo_bot_slot.get("alive", true))) or float(solo_bot_slot.get("hp", 0.0)) <= 0.0
					if p_dead:
						_conclude_match(false, "defeat", "Bạn đã thua trận! Tự động quay về Sảnh chờ...")
					elif opp_dead:
						_conclude_match(true, "victory", "CHIẾN THẮNG! Tự động rời sàn về Sảnh chờ ghép trận tiếp theo...")
		elif phase == "match_ended" and local_match_return_pending:
			end_delay_s = maxf(0.0, end_delay_s - dt)
			if end_delay_s <= 0.0:
				var won_ret := local_match_won_return
				local_match_return_pending = false
				local_lost_pending_return = false
				local_match_won_return = false
				_clear_solo_bot()
				phase = "registered_waiting" if won_ret else "idle"
				registered = won_ret
				var fm2: Variant = arena.get("field_manager")
				if fm2 != null:
					fm2.call(&"respawn_player_at_left")
				arena.call(&"switch_map", "budokai_lobby", LOBBY_CENTER_SPAWN_WX, false, true)
				if won_ret:
					arena.call(&"show_portal_notice", "CHIẾN THẮNG! Đã quay về Sảnh chờ — Chờ ghép trận tiếp theo!", 3.2)
	else:
		# Online authoritative: smoothly decrement visual countdown locally between server ticks
		if (phase == "checkin_10s" or phase == "arena_countdown_10s") and timer_s > 0.0:
			timer_s = maxf(0.0, timer_s - dt)

	_refresh_hud()


func _refresh_hud() -> void:
	if not _hud_built or _hud_panel == null or arena == null:
		return
	var map_id := str(arena.get("current_map_id"))
	var pnode := arena.get("player_node") as Node2D
	var near_west_gate := false
	if map_id == "capsule_city_center" and pnode != null and is_instance_valid(pnode):
		near_west_gate = (pnode.position.x >= WEST_GATE_WX - GATE_PROXIMITY_PX) and (pnode.position.x <= REG_BOOTH_WX + 240.0)
	var show_panel := (map_id == "budokai_lobby") or (map_id == "budokai_arena") or near_west_gate or (phase == "checkin_10s")
	_hud_panel.visible = show_panel
	if not show_panel:
		if _countdown_banner != null:
			_countdown_banner.visible = false
		return

	var is_online := _is_online_connected()
	_btn_register.visible = (map_id == "capsule_city_center" or (map_id == "budokai_lobby" and not registered))
	if map_id == "capsule_city_center":
		_btn_register.text = "Vào Sảnh chờ (Đã ghi danh)" if registered else "Ghi danh tại cổng"
	else:
		_btn_register.text = "Ghi danh Đại hội"
	_btn_match_bot.visible = (map_id == "budokai_lobby") and (phase != "checkin_10s")
	_btn_match_bot.text = "Báo danh ghép Online" if is_online else "Ghép trận (Tự vào sàn)"
	_btn_open_bracket.visible = (map_id == "budokai_lobby") or (map_id == "budokai_arena" and is_spectator_mode)
	_btn_watch_tv.visible = (map_id == "budokai_lobby") and (phase != "checkin_10s")
	_btn_test_opp_absent.visible = (map_id == "budokai_lobby") and (not is_online) and (phase != "checkin_10s")
	_btn_test_self_absent.visible = (map_id == "budokai_lobby") and (not is_online) and (phase != "checkin_10s")
	_btn_switch_balcony.visible = (map_id == "budokai_arena") and is_spectator_mode
	_btn_arena_start_test.visible = (map_id == "budokai_arena") and (not is_spectator_mode) and (not is_online) and (phase == "idle" or phase == "match_ended")
	_btn_arena_sim_win.visible = (map_id == "budokai_arena") and (not is_spectator_mode) and (not is_online) and (phase == "fighting")
	_btn_arena_sim_loss.visible = (map_id == "budokai_arena") and (not is_spectator_mode) and (not is_online) and (phase == "fighting")
	_btn_leave_arena.visible = (map_id == "budokai_arena")
	_btn_leave_arena.text = "Rời khán đài về Sảnh" if is_spectator_mode else "Rời về Sảnh chờ"
	_btn_leave_arena.disabled = (not is_spectator_mode) and (phase == "arena_countdown_10s" or phase == "fighting")

	if map_id == "budokai_arena" and is_spectator_mode:
		var side_vn := "Trái" if spectator_side == "left" else "Phải"
		var side_cnt := int(spectator_counts.get(spectator_side, 1))
		var total_cnt := int(spectator_counts.get("left", 0)) + int(spectator_counts.get("right", 0))
		_status_label.text = "Khán đài %s · Khu %d (%d/10 · %d/20) — Hòa Bình (Chỉ đi bộ)" % [side_vn, spectator_zone_id, side_cnt, total_cnt]
		_countdown_banner.visible = false
	elif phase == "checkin_10s":
		var sec := int(ceil(timer_s))
		_status_label.text = "Điểm danh Sảnh chờ: còn %ds (Vắng mặt quá 10s sẽ bị loại!)" % sec
		_countdown_banner.visible = true
		_countdown_label.text = "ĐIỂM DANH SẢNH CHỜ: %ds" % sec
	elif phase == "arena_countdown_10s":
		var sec2 := int(ceil(timer_s))
		_status_label.text = "Hòa Bình (Khóa kỹ năng) — Chuẩn bị thi đấu: %ds" % sec2
		_countdown_banner.visible = true
		_countdown_label.text = "CHUẨN BỊ THI ĐẤU: %ds (KHÓA KỸ NĂNG)" % sec2
	elif phase == "fighting":
		_status_label.text = "ĐANG THI ĐẤU — Kỹ năng đã mở khóa!"
		_countdown_banner.visible = false
	elif phase == "match_ended" and not last_result_message.is_empty():
		_status_label.text = last_result_message
		_countdown_banner.visible = true
		_countdown_label.text = last_result_message
	elif map_id == "budokai_arena":
		_status_label.text = "Sân đấu Hòa Bình — Khóa kỹ năng cho tới khi đủ thí sinh & hết 10s chuẩn bị"
		_countdown_banner.visible = false
	elif map_id == "budokai_lobby":
		_status_label.text = "Sảnh chờ Hòa Bình — Đã ghi danh (chờ ghép trận) · Chạm Kiosk xem Bảng đấu, Tivi lên Khán đài" if registered else "Sảnh chờ Hòa Bình — Ghi danh để vào hàng chờ ghép đấu tự động"
		_countdown_banner.visible = false
	else:
		_status_label.text = "Cổng Đại hội — Đã ghi danh! Bấm cổng hoặc nút để vào Sảnh chờ" if registered else "Cổng Đại hội — Chưa ghi danh! Gặp NPC Trạm bán vé bên phải để đăng ký"
		_countdown_banner.visible = false


func get_state_snapshot() -> Dictionary:
	return {
		"registered": registered,
		"phase": phase,
		"timer_s": roundf(timer_s * 100.0) / 100.0,
		"end_delay_s": roundf(end_delay_s * 100.0) / 100.0,
		"local_lost_pending_return": local_lost_pending_return,
		"local_match_return_pending": local_match_return_pending,
		"last_result_code": last_result_code,
		"last_result_message": last_result_message,
		"opponent_name": opponent_name,
		"opponent_present_in_lobby": opponent_present_in_lobby,
		"opponent_ready_in_arena": opponent_ready_in_arena,
		"arena_combat_unlocked": is_arena_combat_unlocked(),
		"online_authoritative": online_authoritative,
		"can_leave_arena": is_spectator_mode or (phase != "arena_countdown_10s" and phase != "fighting"),
		"bracket_modal_open": is_bracket_modal_open(),
		"registration_modal_open": is_registration_modal_open(),
		"is_spectator_mode": is_spectator_mode,
		"spectator_side": spectator_side,
		"spectator_zone_id": spectator_zone_id,
		"spectator_zone_cap": SPECTATOR_ZONE_CAP,
		"spectator_side_cap": SPECTATOR_SIDE_CAP,
		"spectator_counts": spectator_counts.duplicate(true),
		"spectator_balcony_bounds_x": [spectator_balcony_min_x, spectator_balcony_max_x],
		"spectator_floor_y": spectator_floor_y,
		"spectator_scale": spectator_scale,
		"exhibition_fighter_count": _exhibition_fighters.size(),
	}
