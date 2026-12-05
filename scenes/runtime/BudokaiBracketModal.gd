class_name BudokaiBracketModal
extends Control
## Canonical Parchment & Timber UI (`[PIPE-UI]` — `image copy 11.png`) Real-Time Tournament Bracket Modal
## triggered by interacting with the registration kiosk in `budokai_lobby` or `BXH` in Open Menu.

signal closed
signal watch_live_requested

const RpgUiKitScript = preload("res://scenes/runtime/RpgUiKit.gd")

var _bracket_data: Dictionary = {}
var _overlay_dim: ColorRect = null
var _panel: PanelContainer = null
var _canvas_draw: Control = null
var _subtitle_label: Label = null
var _btn_watch: Button = null
var _btn_close: Button = null


func _ready() -> void:
	name = "BudokaiBracketModal"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	_overlay_dim = ColorRect.new()
	_overlay_dim.color = Color(0.08, 0.05, 0.03, 0.64)
	_overlay_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay_dim)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -616.0
	_panel.offset_right = 616.0
	_panel.offset_top = -324.0
	_panel.offset_bottom = 324.0
	_panel.add_theme_stylebox_override("panel", RpgUiKitScript.make_parchment_panel_style(26, 20))
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)

	var hdr_bar := PanelContainer.new()
	hdr_bar.add_theme_stylebox_override("panel", RpgUiKitScript.make_wood_panel_style(16, 8))
	vb.add_child(hdr_bar)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	hdr_bar.add_child(header)

	var title_icon := TextureRect.new()
	title_icon.texture = RpgUiKitScript.get_system_icon("leaderboard")
	title_icon.custom_minimum_size = Vector2(36.0, 36.0)
	title_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(title_icon)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)

	var title := Label.new()
	title.text = "BẢNG ĐẤU ĐẠI HỘI VÕ THUẬT — TRỰC TIẾP THEO THỜI GIAN THỰC"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", RpgUiKitScript.COL_GOLD_BRIGHT)
	title.add_theme_color_override("font_outline_color", RpgUiKitScript.COL_INK)
	title.add_theme_constant_override("outline_size", 3)
	title_box.add_child(title)

	_subtitle_label = Label.new()
	_subtitle_label.text = "Cập nhật trực tiếp các nhánh Tứ Kết → Bán Kết → Chung Kết (Thắng / Thua / Đang đấu)"
	_subtitle_label.add_theme_font_size_override("font_size", 12)
	_subtitle_label.add_theme_color_override("font_color", RpgUiKitScript.COL_TEXT_CREAM)
	title_box.add_child(_subtitle_label)

	_btn_watch = Button.new()
	_btn_watch.text = "Xem trực tiếp trên Khán đài"
	RpgUiKitScript.style_button(_btn_watch, "teal", "map", 13, 14, 7)
	_btn_watch.pressed.connect(func() -> void:
		close_modal()
		watch_live_requested.emit()
	)
	header.add_child(_btn_watch)

	_btn_close = RpgUiKitScript.make_close_x_button(40.0)
	_btn_close.pressed.connect(Callable(self, "close_modal"))
	header.add_child(_btn_close)

	_canvas_draw = Control.new()
	_canvas_draw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas_draw.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas_draw.custom_minimum_size = Vector2(1152.0, 496.0)
	_canvas_draw.draw.connect(Callable(self, "_on_draw_bracket"))
	vb.add_child(_canvas_draw)


func open_modal(data: Dictionary) -> void:
	_bracket_data = data.duplicate(true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = true
	_sync_header()
	if _canvas_draw != null:
		_canvas_draw.queue_redraw()


func update_bracket(data: Dictionary) -> void:
	_bracket_data = data.duplicate(true)
	if visible:
		_sync_header()
		if _canvas_draw != null:
			_canvas_draw.queue_redraw()


func close_modal() -> void:
	if visible:
		visible = false
		closed.emit()


func _sync_header() -> void:
	if _subtitle_label == null:
		return
	var round_lbl := str(_bracket_data.get("current_round_label", "Vòng Tứ Kết"))
	var spec_cnt := int(_bracket_data.get("spectator_count", 0))
	var spec_cap := int(_bracket_data.get("spectator_zone_cap", 20))
	_subtitle_label.text = "%s  |  Khán đài xem trực tiếp: %d/%d người (10 Trái + 10 Phải)" % [round_lbl, spec_cnt, spec_cap]


func _status_color(st: String) -> Color:
	match st:
		"live":
			return RpgUiKitScript.COL_CORAL_RED
		"completed":
			return RpgUiKitScript.COL_OLIVE
		"walkover":
			return RpgUiKitScript.COL_TEAL
		"dq":
			return RpgUiKitScript.COL_WAX_RED
		_:
			return RpgUiKitScript.COL_WOOD_MID


func _status_text(st: String) -> String:
	match st:
		"live":
			return "ĐANG ĐẤU"
		"completed":
			return "ĐÃ XONG"
		"walkover":
			return "THẮNG 10s"
		"dq":
			return "BỊ LOẠI 10s"
		_:
			return "CHỜ ĐẤU"


func _draw_match_card(c: Control, font: Font, rect: Rect2, m: Dictionary) -> void:
	var st := str(m.get("status", "pending"))
	var badge_col := _status_color(st)
	var bg_col := RpgUiKitScript.COL_PARCHMENT if st != "live" else Color(1.0, 0.94, 0.78, 1.0)
	RpgUiKitScript.draw_ornate_frame(c, rect, bg_col, RpgUiKitScript.COL_INK, RpgUiKitScript.COL_PARCHMENT_DARK)

	var hdr_rect := Rect2(rect.position + Vector2(2.0, 2.0), Vector2(rect.size.x - 4.0, 22.0))
	c.draw_rect(hdr_rect, badge_col, true)
	c.draw_line(
		Vector2(rect.position.x + 2.0, rect.position.y + 24.0),
		Vector2(rect.end.x - 2.0, rect.position.y + 24.0),
		RpgUiKitScript.COL_INK,
		1.8
	)
	var branch := str(m.get("branch", "Nhánh"))
	c.draw_string(font, rect.position + Vector2(8.0, 17.0), branch, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x * 0.58, 10, RpgUiKitScript.COL_TEXT_CREAM)
	c.draw_string(font, rect.position + Vector2(rect.size.x * 0.54, 17.0), _status_text(st), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x * 0.46 - 8.0, 10, RpgUiKitScript.COL_GOLD_BRIGHT if st == "live" else RpgUiKitScript.COL_TEXT_CREAM)

	var p1 := str(m.get("p1", "Chờ thí sinh"))
	var p2 := str(m.get("p2", "Chờ thí sinh"))
	var winner := str(m.get("winner", ""))

	var r1 := Rect2(rect.position + Vector2(6.0, 28.0), Vector2(rect.size.x - 12.0, 24.0))
	var r2 := Rect2(rect.position + Vector2(6.0, 56.0), Vector2(rect.size.x - 12.0, 24.0))
	_draw_fighter_slot(c, font, r1, p1, winner, st)
	_draw_fighter_slot(c, font, r2, p2, winner, st)


func _draw_fighter_slot(c: Control, font: Font, rect: Rect2, fname: String, winner: String, st: String) -> void:
	var is_win := (not winner.is_empty()) and (winner == fname)
	var is_lose := (not winner.is_empty()) and (winner != fname) and (fname != "Chờ thí sinh") and (not fname.begins_with("Thắng "))
	var bg := Color(0.84, 0.92, 0.72, 1.0) if is_win else (Color(0.94, 0.80, 0.78, 1.0) if is_lose else Color(0.98, 0.94, 0.88, 1.0))
	var bd := RpgUiKitScript.COL_OLIVE if is_win else (RpgUiKitScript.COL_CORAL_RED if is_lose else RpgUiKitScript.COL_PARCHMENT_DARK)
	var txt_col := Color(0.18, 0.34, 0.08, 1.0) if is_win else (Color(0.56, 0.16, 0.14, 1.0) if is_lose else RpgUiKitScript.COL_INK)
	c.draw_rect(rect, bg, true)
	c.draw_rect(rect, bd, false, 1.5)
	var tag := "THẮNG" if is_win else ("THUA" if is_lose else ("LIVE" if st == "live" else ""))
	c.draw_string(font, rect.position + Vector2(7.0, 17.0), fname, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 58.0, 13, txt_col)
	if not tag.is_empty():
		var tcol := Color(0.20, 0.44, 0.10, 1.0) if is_win else (RpgUiKitScript.COL_CORAL_RED if is_lose else Color(0.76, 0.42, 0.04, 1.0))
		c.draw_string(font, rect.position + Vector2(rect.size.x - 54.0, 17.0), tag, HORIZONTAL_ALIGNMENT_RIGHT, 48.0, 11, tcol)


func _on_draw_bracket() -> void:
	if _canvas_draw == null:
		return
	var c := _canvas_draw
	var font := ThemeDB.fallback_font
	var sz := c.size
	if sz.x < 100.0 or sz.y < 100.0:
		return

	# Warm dark-timber board background like `ZONES` board in `image copy 11.png`
	RpgUiKitScript.draw_ornate_frame(c, Rect2(Vector2.ZERO, sz), RpgUiKitScript.COL_WOOD_DARK, RpgUiKitScript.COL_INK, RpgUiKitScript.COL_WOOD_LIGHT)

	var qf: Array = _bracket_data.get("quarterfinals", [])
	var sf: Array = _bracket_data.get("semifinals", [])
	var fin: Dictionary = _bracket_data.get("final_match", {})
	var champ := str(_bracket_data.get("champion", ""))

	var pad_x := 18.0
	var col_gap := 24.0
	var card_w := floorf((sz.x - pad_x * 2.0 - col_gap * 4.0) / 5.0)
	var card_h := 86.0
	var x_ql := pad_x
	var x_sl := x_ql + card_w + col_gap
	var x_fin := x_sl + card_w + col_gap
	var x_sr := x_fin + card_w + col_gap
	var x_qr := x_sr + card_w + col_gap

	var y_top_row := 64.0
	var y_bot_row := 312.0
	var y_mid := (y_top_row + y_bot_row) * 0.5

	c.draw_string(font, Vector2(x_ql, 30.0), "TỨ KẾT · NHÁNH TRÁI", HORIZONTAL_ALIGNMENT_CENTER, card_w, 12, RpgUiKitScript.COL_PARCHMENT)
	c.draw_string(font, Vector2(x_sl, 30.0), "BÁN KẾT TRÁI", HORIZONTAL_ALIGNMENT_CENTER, card_w, 12, RpgUiKitScript.COL_PARCHMENT)
	RpgUiKitScript.draw_ribbon_banner(c, font, Rect2(x_fin + 8.0, 10.0, card_w - 16.0, 28.0), "CHUNG KẾT", "red", 13)
	c.draw_string(font, Vector2(x_sr, 30.0), "BÁN KẾT PHẢI", HORIZONTAL_ALIGNMENT_CENTER, card_w, 12, RpgUiKitScript.COL_PARCHMENT)
	c.draw_string(font, Vector2(x_qr, 30.0), "TỨ KẾT · NHÁNH PHẢI", HORIZONTAL_ALIGNMENT_CENTER, card_w, 12, RpgUiKitScript.COL_PARCHMENT)

	# Parchment-gold adventure trail lines + hexagonal connector badges (`image copy 11.png` motif!)
	var line_col := RpgUiKitScript.COL_PARCHMENT_MID
	var mid_ql_x := (x_ql + card_w + x_sl) * 0.5
	var mid_qr_x := (x_sr + card_w + x_qr) * 0.5
	var y_top_c := y_top_row + card_h * 0.5
	var y_bot_c := y_bot_row + card_h * 0.5
	var y_mid_c := y_mid + card_h * 0.5
	c.draw_line(Vector2(x_ql + card_w, y_top_c), Vector2(mid_ql_x, y_top_c), line_col, 2.4)
	c.draw_line(Vector2(x_ql + card_w, y_bot_c), Vector2(mid_ql_x, y_bot_c), line_col, 2.4)
	c.draw_line(Vector2(mid_ql_x, y_top_c), Vector2(mid_ql_x, y_bot_c), line_col, 2.4)
	c.draw_line(Vector2(mid_ql_x, y_mid_c), Vector2(x_sl, y_mid_c), line_col, 2.4)
	c.draw_line(Vector2(x_qr, y_top_c), Vector2(mid_qr_x, y_top_c), line_col, 2.4)
	c.draw_line(Vector2(x_qr, y_bot_c), Vector2(mid_qr_x, y_bot_c), line_col, 2.4)
	c.draw_line(Vector2(mid_qr_x, y_top_c), Vector2(mid_qr_x, y_bot_c), line_col, 2.4)
	c.draw_line(Vector2(mid_qr_x, y_mid_c), Vector2(x_sr + card_w, y_mid_c), line_col, 2.4)
	c.draw_line(Vector2(x_sl + card_w, y_mid_c), Vector2(x_fin, y_mid_c), line_col, 2.4)
	c.draw_line(Vector2(x_sr, y_mid_c), Vector2(x_fin + card_w, y_mid_c), line_col, 2.4)
	for node_pt in [
		Vector2(mid_ql_x, y_mid_c),
		Vector2(mid_qr_x, y_mid_c),
		Vector2((x_sl + card_w + x_fin) * 0.5, y_mid_c),
		Vector2((x_fin + card_w + x_sr) * 0.5, y_mid_c),
	]:
		RpgUiKitScript.draw_hex_badge(c, node_pt, 18.0, RpgUiKitScript.COL_WOOD_DARK)

	if qf.size() >= 1:
		_draw_match_card(c, font, Rect2(x_ql, y_top_row, card_w, card_h), qf[0])
	if qf.size() >= 2:
		_draw_match_card(c, font, Rect2(x_ql, y_bot_row, card_w, card_h), qf[1])
	if sf.size() >= 1:
		_draw_match_card(c, font, Rect2(x_sl, y_mid, card_w, card_h), sf[0])
	_draw_match_card(c, font, Rect2(x_fin, y_mid, card_w, card_h), fin)
	if sf.size() >= 2:
		_draw_match_card(c, font, Rect2(x_sr, y_mid, card_w, card_h), sf[1])
	if qf.size() >= 3:
		_draw_match_card(c, font, Rect2(x_qr, y_top_row, card_w, card_h), qf[2])
	if qf.size() >= 4:
		_draw_match_card(c, font, Rect2(x_qr, y_bot_row, card_w, card_h), qf[3])

	var champ_rect := Rect2(x_fin - 34.0, sz.y - 78.0, card_w + 68.0, 52.0)
	RpgUiKitScript.draw_ribbon_banner(
		c,
		font,
		champ_rect,
		("QUÁN QUÂN: %s" % champ) if not champ.is_empty() else "QUÁN QUÂN: CHỜ TRANH TÀI",
		"gold",
		14
	)
	RpgUiKitScript.draw_wax_seal(c, Vector2(champ_rect.end.x + 12.0, champ_rect.position.y + 26.0), 42.0)
