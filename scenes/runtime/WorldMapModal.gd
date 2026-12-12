class_name WorldMapModal
extends Control
## DR7-Studio World Map & Zone Selector Modal (`[PIPE-UI]` — modeled directly after the
## folded accordion `ZONES` map scroll over dark timber planks in `image copy 11.png`!).
## Replaces clutter map/zone dropdowns on the main screen.

signal closed
signal back_to_menu_requested
signal map_selected(map_id: String)
signal zone_selected(zone_idx: int)

const RpgUiKitScript = preload("res://scenes/runtime/RpgUiKit.gd")
const WorldMapRegistryScript = preload("res://scenes/runtime/WorldMapRegistry.gd")

var arena: Node2D = null
var _overlay_dim: ColorRect = null
var _panel: PanelContainer = null
var _trail_scroll: ScrollContainer = null
var _scroll_canvas: Control = null
var _map_grid: GridContainer = null
var _zone_row: HFlowContainer = null
var _zone_info_lbl: Label = null
var _maps_cache: Array[Dictionary] = []


func _ready() -> void:
	name = "WorldMapModal"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func setup(owner_arena: Node2D) -> void:
	arena = owner_arena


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
	_panel.name = "WorldMapTimberPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -548.0
	_panel.offset_right = 548.0
	_panel.offset_top = -376.0
	_panel.offset_bottom = 376.0
	_panel.add_theme_stylebox_override("panel", RpgUiKitScript.make_parchment_panel_style(52, 34))
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	# Top Timber Header + Red `BẢN ĐỒ THẾ GIỚI` Ribbon (`ZONES` style from `image copy 11.png`)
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

	var map_ic := TextureRect.new()
	map_ic.texture = RpgUiKitScript.get_system_icon("map")
	map_ic.custom_minimum_size = Vector2(36.0, 36.0)
	map_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(map_ic)

	var title := Label.new()
	title.text = "BẢN ĐỒ THẾ GIỚI & PHÂN KHU"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", RpgUiKitScript.COL_GOLD_BRIGHT)
	title.add_theme_color_override("font_outline_color", RpgUiKitScript.COL_INK)
	title.add_theme_constant_override("outline_size", 3)
	hdr.add_child(title)

	var btn_close := RpgUiKitScript.make_close_x_button(40.0)
	btn_close.pressed.connect(Callable(self, "close_modal"))
	hdr.add_child(btn_close)

	# Folded Accordion World Trail Scroll (`scroll_map.png` from `image copy 11.png`), horizontally scrollable for 14->35+ maps!
	_trail_scroll = ScrollContainer.new()
	_trail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_trail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_trail_scroll.custom_minimum_size = Vector2(0.0, 134.0)
	vb.add_child(_trail_scroll)

	_scroll_canvas = Control.new()
	_scroll_canvas.custom_minimum_size = Vector2(960.0, 122.0)
	_scroll_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_canvas.draw.connect(Callable(self, "_draw_world_trail"))
	_trail_scroll.add_child(_scroll_canvas)

	# Map Cards Grid (Click any map to teleport immediately)
	var map_hdr := Label.new()
	map_hdr.text = "CHỌN KHU VỰC DI CHUYỂN NHANH"
	map_hdr.add_theme_font_size_override("font_size", 14)
	map_hdr.add_theme_color_override("font_color", RpgUiKitScript.COL_INK)
	vb.add_child(map_hdr)

	var map_scroll := ScrollContainer.new()
	map_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	map_scroll.custom_minimum_size = Vector2(0.0, 260.0)
	vb.add_child(map_scroll)

	_map_grid = GridContainer.new()
	_map_grid.columns = 3
	_map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_grid.add_theme_constant_override("h_separation", 10)
	_map_grid.add_theme_constant_override("v_separation", 8)
	map_scroll.add_child(_map_grid)

	# Zone Selector Panel (`20 người / khu`, idle zone hibernation info)
	var zone_box := PanelContainer.new()
	zone_box.add_theme_stylebox_override("panel", RpgUiKitScript.make_wood_panel_style(14, 10))
	vb.add_child(zone_box)

	var zvb := VBoxContainer.new()
	zvb.add_theme_constant_override("separation", 6)
	zone_box.add_child(zvb)

	_zone_info_lbl = Label.new()
	_zone_info_lbl.add_theme_font_size_override("font_size", 14)
	_zone_info_lbl.add_theme_color_override("font_color", RpgUiKitScript.COL_GOLD_BRIGHT)
	_zone_info_lbl.add_theme_color_override("font_outline_color", RpgUiKitScript.COL_INK)
	_zone_info_lbl.add_theme_constant_override("outline_size", 2)
	zvb.add_child(_zone_info_lbl)

	_zone_row = HFlowContainer.new()
	_zone_row.add_theme_constant_override("h_separation", 6)
	_zone_row.add_theme_constant_override("v_separation", 6)
	zvb.add_child(_zone_row)


func _draw_world_trail() -> void:
	if _scroll_canvas == null:
		return
	var sz := _scroll_canvas.size
	if sz.x < 100.0:
		return
	var tex := RpgUiKitScript.get_ui_texture("scroll_map")
	if tex != null:
		_scroll_canvas.draw_texture_rect(tex, Rect2(Vector2.ZERO, sz), false)
	else:
		_scroll_canvas.draw_rect(Rect2(Vector2.ZERO, sz), RpgUiKitScript.COL_PARCHMENT, true)
		_scroll_canvas.draw_rect(Rect2(Vector2.ZERO, sz), RpgUiKitScript.COL_INK, false, 2.0)

	var cur_map := str(arena.get("current_map_id")) if arena != null else ""
	var n := _maps_cache.size()
	if n <= 0:
		return
	var font := ThemeDB.fallback_font
	var pad_x := 64.0
	var step_x := 112.0 if n > 8 else ((sz.x - pad_x * 2.0) / maxf(1.0, float(n - 1)))
	var cy := sz.y * 0.42
	if n > 1:
		var line_pts := PackedVector2Array()
		for li in range(n):
			line_pts.append(Vector2(pad_x + float(li) * step_x, cy))
		_scroll_canvas.draw_polyline(line_pts, Color(0.32, 0.20, 0.12, 0.55), 3.0, true)
	for i in range(n):
		var m: Dictionary = _maps_cache[i]
		var mid := str(m.get("map_id", ""))
		var nm := str(m.get("short_name", "")).strip_edges()
		if nm.is_empty():
			nm = str(m.get("display_name", mid)).substr(0, 11)
		var pt := Vector2(pad_x + float(i) * step_x, cy)
		var is_cur := (mid == cur_map)
		RpgUiKitScript.draw_hex_badge(
			_scroll_canvas,
			pt,
			44.0 if is_cur else 34.0,
			RpgUiKitScript.COL_CORAL_RED if is_cur else RpgUiKitScript.COL_WOOD_DARK
		)
		if font != null:
			_scroll_canvas.draw_string_outline(font, pt + Vector2(-14.0, 5.0), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 28.0, 13, 3, RpgUiKitScript.COL_INK)
			_scroll_canvas.draw_string(font, pt + Vector2(-14.0, 5.0), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 28.0, 13, RpgUiKitScript.COL_TEXT_CREAM)
			_scroll_canvas.draw_string(font, Vector2(pt.x - 52.0, sz.y - 16.0), nm, HORIZONTAL_ALIGNMENT_CENTER, 104.0, 11, RpgUiKitScript.COL_CORAL_RED if is_cur else RpgUiKitScript.COL_INK)


func _rebuild_content() -> void:
	_maps_cache = WorldMapRegistryScript.get_maps()
	if _maps_cache.is_empty():
		_maps_cache = [{"map_id": "rocky_plateau", "display_name": "Núi Teinan", "zone_count": 20, "zoned": true}]
	var cur_map := str(arena.get("current_map_id")) if arena != null else ""

	if _map_grid != null:
		for ch in _map_grid.get_children():
			ch.queue_free()
		for m in _maps_cache:
			var mid := str(m.get("map_id", ""))
			var nm := str(m.get("display_name", mid))
			var zoned := bool(m.get("zoned", true))
			var zcnt := int(m.get("zone_count", 20))
			var is_cur := (mid == cur_map)

			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", RpgUiKitScript.make_slot_style(10))
			_map_grid.add_child(card)

			var cvb := VBoxContainer.new()
			cvb.add_theme_constant_override("separation", 5)
			card.add_child(cvb)

			var lbl := Label.new()
			lbl.text = ("%s ★" % nm) if is_cur else nm
			lbl.add_theme_font_size_override("font_size", 14)
			lbl.add_theme_color_override("font_color", RpgUiKitScript.COL_GOLD_BRIGHT if is_cur else RpgUiKitScript.COL_TEXT_CREAM)
			cvb.add_child(lbl)

			var sub := Label.new()
			var cap_p := int(m.get("max_players_per_zone", 20))
			var is_personal := bool(m.get("personal_instance", false))
			if is_personal:
				sub.text = "Khu cá nhân riêng biệt (1 người / khu riêng)"
			elif bool(m.get("match_instance_non_zoned", false)):
				var s_cap := int(m.get("spectator_balcony_cap_per_side", 10))
				sub.text = "Sàn 1v1 · Khán đài %d khu (%d+%d)" % [zcnt, s_cap, s_cap]
			else:
				sub.text = ("Phân khu: %d khu (%d người/khu)" % [zcnt, cap_p]) if zoned else ("Map dùng chung (Không phân khu · %d người)" % cap_p)
			sub.add_theme_font_size_override("font_size", 11)
			sub.add_theme_color_override("font_color", RpgUiKitScript.COL_PARCHMENT_MID)
			cvb.add_child(sub)

			var btn := Button.new()
			btn.text = "Đang ở đây" if is_cur else "DI CHUYỂN"
			btn.disabled = is_cur
			RpgUiKitScript.style_button(btn, "olive" if is_cur else "red", "", 12, 10, 5)
			var cap_mid := mid
			btn.pressed.connect(func() -> void:
				close_modal()
				map_selected.emit(cap_mid)
				if arena != null and arena.has_method(&"switch_map"):
					arena.call(&"switch_map", cap_mid)
			)
			cvb.add_child(btn)

	# Zone buttons strictly honor `world_registry.json` (`zoned` & `zone_count`: 20 on normal maps, 10 on Budokai, 0 switcher on non-zoned maps like cell_arena)
	if _zone_row != null:
		for ch in _zone_row.get_children():
			ch.queue_free()
		var cur_map_cfg: Dictionary = {}
		for m_entry in _maps_cache:
			if str(m_entry.get("map_id", "")) == cur_map:
				cur_map_cfg = m_entry
				break
		var is_cur_zoned := bool(cur_map_cfg.get("zoned", true))
		var is_cur_personal := bool(cur_map_cfg.get("personal_instance", false))
		var cfg_zone_count := int(cur_map_cfg.get("zone_count", 20))
		var max_p_zone := int(cur_map_cfg.get("max_players_per_zone", 20))
		var zsel: OptionButton = (arena.get("zone_selector") as OptionButton) if arena != null else null
		var cur_zone := zsel.selected if (zsel != null and zsel.selected >= 0) else 0
		if is_cur_personal:
			if _zone_info_lbl != null:
				_zone_info_lbl.text = "PHÂN KHU: Khu vực cá nhân riêng biệt (Mỗi người chơi 1 khu riêng · 1 người/khu)"
		elif not is_cur_zoned:
			if _zone_info_lbl != null:
				_zone_info_lbl.text = "PHÂN KHU: Map hiện tại là khu vực dùng chung (Không phân khu · %d người/phòng)" % max_p_zone
		else:
			var show_cnt := clampi(cfg_zone_count, 1, 20)
			if cur_zone >= show_cnt:
				cur_zone = 0
			if _zone_info_lbl != null:
				_zone_info_lbl.text = "CHUYỂN KHU NHANH (Đang ở Khu %d / %d khu · Tối đa %d người/khu · Khu trống ngủ đông 0 CPU)" % [cur_zone, show_cnt, max_p_zone]
			for zi in range(show_cnt):
				var zb := Button.new()
				zb.text = "Khu %d" % zi
				zb.custom_minimum_size = Vector2(72.0, 32.0)
				RpgUiKitScript.style_button(zb, "gold" if zi == cur_zone else "teal", "", 12, 8, 4)
				var cap_zi := zi
				zb.pressed.connect(func() -> void:
					if zsel != null and cap_zi < zsel.item_count:
						zsel.select(cap_zi)
						zsel.emit_signal("item_selected", cap_zi)
					zone_selected.emit(cap_zi)
					close_modal()
				)
				_zone_row.add_child(zb)

	if _scroll_canvas != null:
		var n_maps := _maps_cache.size()
		var pad_x := 64.0
		var need_w := maxf(960.0, pad_x * 2.0 + float(maxi(0, n_maps - 1)) * 112.0)
		_scroll_canvas.custom_minimum_size = Vector2(need_w, 122.0)
		_scroll_canvas.queue_redraw()
		if _trail_scroll != null and n_maps > 8:
			var cur_idx := 0
			for ci in range(n_maps):
				if str(_maps_cache[ci].get("map_id", "")) == cur_map:
					cur_idx = ci
					break
			var target_scroll := int(maxf(0.0, pad_x + float(cur_idx) * 112.0 - 460.0))
			_trail_scroll.scroll_horizontal = target_scroll


func open_modal() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rebuild_content()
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
