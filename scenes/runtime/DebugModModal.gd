class_name DebugModModal
extends Control
## DR7-Studio Consolidated Debuging & Test-Mod Modal (`[PIPE-UI]` — `image copy 11.png` Parchment & Timber).
## Houses ALL developer test/mod buttons, live FPS/coords telemetry toggle, hero/boss spawners,
## Shenron & Dragon Ball test tools, PK toggle, ruler, key bindings, and logout — keeping the
## main gameplay viewport ultra-clean (`Open Menu` + `Analog` + `Skill` only).

signal closed
signal back_to_menu_requested

const RpgUiKitScript = preload("res://scenes/runtime/RpgUiKit.gd")

var arena: Node2D = null
var _overlay_dim: ColorRect = null
var _panel: PanelContainer = null
var _telemetry_lbl: Label = null
var _btn_fps_hud: Button = null
var _btn_inf_mana: Button = null
var _btn_immortal: Button = null
var _btn_pk: Button = null
var _btn_toggle_hero: Button = null
var _hero_opt: OptionButton = null
var _boss_opt: OptionButton = null
var _btn_item_vis: Button = null
var _btn_toggle_ui: Button = null
var _syncing_opts: bool = false


func _ready() -> void:
	name = "DebugModModal"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func setup(owner_arena: Node2D) -> void:
	arena = owner_arena


func _process(_delta: float) -> void:
	if visible:
		_refresh_live_telemetry()


func _build_ui() -> void:
	_overlay_dim = ColorRect.new()
	_overlay_dim.color = Color(0.08, 0.05, 0.03, 0.62)
	_overlay_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_dim.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			close_modal()
	)
	add_child(_overlay_dim)

	_panel = PanelContainer.new()
	_panel.name = "DebugParchmentPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -536.0
	_panel.offset_right = 536.0
	_panel.offset_top = -356.0
	_panel.offset_bottom = 356.0
	_panel.add_theme_stylebox_override("panel", RpgUiKitScript.make_parchment_panel_style(52, 34))
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	# Wooden Title Bar
	var hdr_bar := PanelContainer.new()
	hdr_bar.add_theme_stylebox_override("panel", RpgUiKitScript.make_wood_panel_style(14, 8))
	vb.add_child(hdr_bar)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	hdr_bar.add_child(hdr)

	var btn_back := Button.new()
	btn_back.text = "← Menu"
	RpgUiKitScript.style_button(btn_back, "gold", "", 13, 12, 6)
	btn_back.pressed.connect(func() -> void:
		close_modal()
		back_to_menu_requested.emit()
	)
	hdr.add_child(btn_back)

	var dbg_icon := TextureRect.new()
	dbg_icon.texture = RpgUiKitScript.get_system_icon("debugging")
	dbg_icon.custom_minimum_size = Vector2(36.0, 36.0)
	dbg_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dbg_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(dbg_icon)

	var title := Label.new()
	title.text = "DEBUGING & CÔNG CỤ TEST MOD"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", RpgUiKitScript.COL_GOLD_BRIGHT)
	title.add_theme_color_override("font_outline_color", RpgUiKitScript.COL_INK)
	title.add_theme_constant_override("outline_size", 3)
	hdr.add_child(title)

	var btn_close := RpgUiKitScript.make_close_x_button(40.0)
	btn_close.pressed.connect(Callable(self, "close_modal"))
	hdr.add_child(btn_close)

	# Live Telemetry Card (replaces permanent clutter hud_label on main viewport!)
	var tele_box := PanelContainer.new()
	tele_box.add_theme_stylebox_override("panel", RpgUiKitScript.make_slot_style(10))
	vb.add_child(tele_box)

	var tele_row := HBoxContainer.new()
	tele_row.add_theme_constant_override("separation", 10)
	tele_box.add_child(tele_row)

	_telemetry_lbl = Label.new()
	_telemetry_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_telemetry_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_telemetry_lbl.add_theme_font_size_override("font_size", 13)
	_telemetry_lbl.add_theme_color_override("font_color", RpgUiKitScript.COL_TEXT_CREAM)
	tele_row.add_child(_telemetry_lbl)

	_btn_fps_hud = Button.new()
	_btn_fps_hud.text = "Dải FPS ngoài màn: TẮT"
	RpgUiKitScript.style_button(_btn_fps_hud, "teal", "", 12, 12, 6)
	_btn_fps_hud.pressed.connect(func() -> void:
		if arena != null and arena.has_method(&"set_debug_hud_label_visible"):
			var cur := bool(arena.get("debug_hud_label_visible"))
			arena.call(&"set_debug_hud_label_visible", not cur)
			_sync_controls()
	)
	tele_row.add_child(_btn_fps_hud)

	# Section 1: Combat & Hero Mod Controls
	vb.add_child(_make_section_label("1. CHỈNH CHIẾN ĐẤU & TƯỚNG"))
	var g1 := GridContainer.new()
	g1.columns = 3
	g1.add_theme_constant_override("h_separation", 10)
	g1.add_theme_constant_override("v_separation", 8)
	vb.add_child(g1)

	_btn_inf_mana = Button.new()
	_btn_inf_mana.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(_btn_inf_mana, "teal", "", 13, 12, 7)
	_btn_inf_mana.pressed.connect(func() -> void:
		if arena != null and arena.has_method(&"set_infinite_mana_enabled"):
			arena.call(&"set_infinite_mana_enabled", not bool(arena.get("hero_infinite_mana_enabled")))
			_sync_controls()
	)
	g1.add_child(_btn_inf_mana)

	_btn_immortal = Button.new()
	_btn_immortal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(_btn_immortal, "olive", "", 13, 12, 7)
	_btn_immortal.pressed.connect(func() -> void:
		if arena != null and arena.has_method(&"set_hero_immortal"):
			arena.call(&"set_hero_immortal", not bool(arena.get("hero_immortal_enabled")))
			_sync_controls()
	)
	g1.add_child(_btn_immortal)

	_btn_pk = Button.new()
	_btn_pk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(_btn_pk, "red", "", 13, 12, 7)
	_btn_pk.pressed.connect(func() -> void:
		if arena != null and arena.has_method(&"set_pk_tan_sat_enabled"):
			arena.call(&"set_pk_tan_sat_enabled", not bool(arena.get("pk_tan_sat_enabled")))
			_sync_controls()
	)
	g1.add_child(_btn_pk)

	_btn_toggle_hero = Button.new()
	_btn_toggle_hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(_btn_toggle_hero, "wood", "", 13, 12, 7)
	_btn_toggle_hero.pressed.connect(func() -> void:
		if arena != null and arena.has_method(&"set_field_hero_visible"):
			var fm: Variant = arena.get("field_manager")
			var sp := (fm != null and bool(fm.get("player_spawned")))
			arena.call(&"set_field_hero_visible", not sp)
			_sync_controls()
	)
	g1.add_child(_btn_toggle_hero)

	_hero_opt = OptionButton.new()
	_hero_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(_hero_opt, "gold", "", 13, 12, 7)
	_hero_opt.item_selected.connect(func(idx: int) -> void:
		if _syncing_opts or arena == null:
			return
		var cid := str(_hero_opt.get_item_metadata(idx))
		if not cid.is_empty():
			if bool(arena.get("field_mode_enabled")) and arena.has_method(&"set_field_hero_visible"):
				arena.call(&"set_field_hero_visible", true, cid)
			elif arena.has_method(&"select_character"):
				arena.call(&"select_character", cid)
			_sync_controls()
	)
	g1.add_child(_hero_opt)

	var btn_map_quick := Button.new()
	btn_map_quick.text = "Mở Bản Đồ & Khu"
	btn_map_quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(btn_map_quick, "teal", "map", 13, 12, 7)
	btn_map_quick.pressed.connect(func() -> void:
		close_modal()
		if arena != null and arena.has_method(&"open_world_map_modal"):
			arena.call(&"open_world_map_modal")
	)
	g1.add_child(btn_map_quick)

	# Section 2: Boss, Shenron & Dragon Balls Test Tools
	vb.add_child(_make_section_label("2. TRIỆU HỒI BOSS, SHENRON & TEST NGỌC RỒNG"))
	var g2 := GridContainer.new()
	g2.columns = 3
	g2.add_theme_constant_override("h_separation", 10)
	g2.add_theme_constant_override("v_separation", 8)
	vb.add_child(g2)

	_boss_opt = OptionButton.new()
	_boss_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(_boss_opt, "wood", "", 13, 12, 7)
	_boss_opt.item_selected.connect(func(idx: int) -> void:
		if _syncing_opts or arena == null:
			return
		var bsel: OptionButton = arena.get("boss_selector") as OptionButton
		if bsel != null and idx >= 0 and idx < bsel.item_count:
			bsel.select(idx)
	)
	g2.add_child(_boss_opt)

	var btn_boss := Button.new()
	btn_boss.text = "Gọi Boss Ngay"
	btn_boss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(btn_boss, "red", "", 13, 12, 7)
	btn_boss.pressed.connect(func() -> void:
		close_modal()
		if arena != null and arena.has_method(&"spawn_selected_boss_now"):
			arena.call(&"spawn_selected_boss_now")
	)
	g2.add_child(btn_boss)

	var btn_shenron := Button.new()
	btn_shenron.text = "Gọi Shenron"
	btn_shenron.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(btn_shenron, "gold", "", 13, 12, 7)
	btn_shenron.pressed.connect(func() -> void:
		close_modal()
		if arena != null and arena.has_method(&"_on_summon_button_pressed"):
			arena.call(&"_on_summon_button_pressed")
	)
	g2.add_child(btn_shenron)

	_btn_item_vis = Button.new()
	_btn_item_vis.text = "Ẩn / Hiện Ngọc"
	_btn_item_vis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(_btn_item_vis, "wood", "", 13, 12, 7)
	_btn_item_vis.pressed.connect(func() -> void:
		if arena != null and arena.has_method(&"toggle_dropped_items_visible"):
			arena.call(&"toggle_dropped_items_visible")
			_sync_controls()
	)
	g2.add_child(_btn_item_vis)

	var btn_drop := Button.new()
	btn_drop.text = "Quái Rơi Ngọc"
	btn_drop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(btn_drop, "olive", "", 13, 12, 7)
	btn_drop.pressed.connect(func() -> void:
		close_modal()
		if arena != null and arena.has_method(&"trigger_monster_death_drop"):
			arena.call(&"trigger_monster_death_drop", 0)
	)
	g2.add_child(btn_drop)

	var btn_pickup := Button.new()
	btn_pickup.text = "Nhặt Ngọc Vào Người"
	btn_pickup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(btn_pickup, "teal", "", 13, 12, 7)
	btn_pickup.pressed.connect(func() -> void:
		close_modal()
		if arena != null and arena.has_method(&"pickup_dropped_items"):
			arena.call(&"pickup_dropped_items")
	)
	g2.add_child(btn_pickup)

	# Section 3: Tools, HUD & Session
	vb.add_child(_make_section_label("3. CÔNG CỤ HỆ THỐNG & PHIÊN ĐĂNG NHẬP"))
	var g3 := GridContainer.new()
	g3.columns = 4
	g3.add_theme_constant_override("h_separation", 10)
	g3.add_theme_constant_override("v_separation", 8)
	vb.add_child(g3)

	var btn_pad := Button.new()
	btn_pad.text = "Cài đặt Phím"
	btn_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(btn_pad, "wood", "settings", 13, 10, 7)
	btn_pad.pressed.connect(func() -> void:
		close_modal()
		var mp: Variant = arena.get("mobile_pad") if arena != null else null
		if mp != null and mp.has_method(&"toggle_settings_modal"):
			mp.call(&"toggle_settings_modal")
	)
	g3.add_child(btn_pad)

	var btn_ruler := Button.new()
	btn_ruler.text = "Thước Pixel"
	btn_ruler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(btn_ruler, "teal", "", 13, 10, 7)
	btn_ruler.pressed.connect(func() -> void:
		close_modal()
		if arena != null and arena.has_method(&"set_ruler_modal_visible"):
			arena.call(&"set_ruler_modal_visible", true)
	)
	g3.add_child(btn_ruler)

	_btn_toggle_ui = Button.new()
	_btn_toggle_ui.text = "Ẩn / Hiện HUD"
	_btn_toggle_ui.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(_btn_toggle_ui, "gold", "", 13, 10, 7)
	_btn_toggle_ui.pressed.connect(func() -> void:
		if arena != null and arena.has_method(&"set_hud_ui_hidden"):
			arena.call(&"set_hud_ui_hidden", not bool(arena.get("hud_ui_hidden")))
			_sync_controls()
	)
	g3.add_child(_btn_toggle_ui)

	var btn_logout := Button.new()
	btn_logout.text = "Đăng xuất"
	btn_logout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RpgUiKitScript.style_button(btn_logout, "red", "", 13, 10, 7)
	btn_logout.pressed.connect(func() -> void:
		close_modal()
		if arena != null:
			var lb: Button = arena.get("logout_button") as Button
			if lb != null:
				lb.emit_signal("pressed")
	)
	g3.add_child(btn_logout)


func _make_section_label(txt: String) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", RpgUiKitScript.COL_INK)
	lbl.add_theme_constant_override("outline_size", 0)
	return lbl


func _refresh_live_telemetry() -> void:
	if _telemetry_lbl == null or arena == null or not is_instance_valid(arena):
		return
	var hl: Label = arena.get("hud_label") as Label
	if hl != null and not hl.text.is_empty():
		_telemetry_lbl.text = hl.text
	else:
		_telemetry_lbl.text = "Map: %s | Tướng: %s" % [str(arena.get("current_map_id")), str(arena.get("active_character_id"))]


func _sync_controls() -> void:
	if arena == null or not is_instance_valid(arena):
		return
	_refresh_live_telemetry()
	if _btn_fps_hud != null:
		var on_fps := bool(arena.get("debug_hud_label_visible"))
		_btn_fps_hud.text = "Dải FPS ngoài màn: BẬT" if on_fps else "Dải FPS ngoài màn: TẮT"
	if _btn_inf_mana != null:
		_btn_inf_mana.text = "Vô hạn Mana: BẬT" if bool(arena.get("hero_infinite_mana_enabled")) else "Vô hạn Mana: TẮT"
	if _btn_immortal != null:
		_btn_immortal.text = "Bất tử: BẬT" if bool(arena.get("hero_immortal_enabled")) else "Bất tử: TẮT"
	if _btn_pk != null:
		_btn_pk.text = "PK: Tàn Sát (ĐỎ)" if bool(arena.get("pk_tan_sat_enabled")) else "PK: Khu Hòa Bình"
	if _btn_toggle_hero != null:
		var fm: Variant = arena.get("field_manager")
		var sp := (fm != null and bool(fm.get("player_spawned")))
		_btn_toggle_hero.text = "Ẩn Tướng" if sp else "Hiện Tướng"
	if _btn_toggle_ui != null:
		_btn_toggle_ui.text = "Hiện lại HUD" if bool(arena.get("hud_ui_hidden")) else "Ẩn HUD Ngoài"
	if _btn_item_vis != null:
		var itb: Button = arena.get("item_toggle_button") as Button
		_btn_item_vis.text = itb.text if itb != null else "Ẩn / Hiện Ngọc"

	_syncing_opts = true
	if _hero_opt != null and arena.has_method(&"get_playable_hero_entries"):
		_hero_opt.clear()
		var heroes: Array = arena.call(&"get_playable_hero_entries")
		var cur_cid := str(arena.get("active_character_id"))
		var sel_i := 0
		for i in range(heroes.size()):
			var h: Dictionary = heroes[i]
			var cid := str(h.get("character_id", ""))
			_hero_opt.add_item("Tướng: %s" % str(h.get("display_name", cid)), i)
			_hero_opt.set_item_metadata(i, cid)
			if cid == cur_cid:
				sel_i = i
		if _hero_opt.item_count > 0:
			_hero_opt.select(sel_i)

	if _boss_opt != null and arena.has_method(&"get_available_boss_entries"):
		_boss_opt.clear()
		var bosses: Array = arena.call(&"get_available_boss_entries")
		for i in range(bosses.size()):
			var b: Dictionary = bosses[i]
			var cid := str(b.get("character_id", ""))
			var nm := "Boss Drum" if cid == "drum" else str(b.get("display_name", cid))
			_boss_opt.add_item(nm, i)
			_boss_opt.set_item_metadata(i, cid)
		if _boss_opt.item_count > 0:
			var bsel: OptionButton = arena.get("boss_selector") as OptionButton
			var cur_b := bsel.selected if (bsel != null and bsel.selected >= 0 and bsel.selected < _boss_opt.item_count) else 0
			_boss_opt.select(cur_b)
	_syncing_opts = false


func open_modal() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sync_controls()
	visible = true


func close_modal() -> void:
	if visible:
		visible = false
		closed.emit()


func is_screen_point_inside(screen_pos: Vector2) -> bool:
	if not visible:
		return false
	if _panel != null and is_instance_valid(_panel):
		return _panel.get_global_rect().has_point(screen_pos)
	return true
