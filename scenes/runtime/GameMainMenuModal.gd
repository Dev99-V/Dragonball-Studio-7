class_name GameMainMenuModal
extends Control
## DR7-Studio System Menu Modal (`[PIPE-UI]`):
## - Styled after `image copy 11.png` (Parchment & Timber Adventure UI) with `image copy 12.png`
##   3/4 casual adventure painted system icons (`res://assets/ui/icons/system/*.png`).
## - Prominent cutout character avatar (100% transparent background, zero backdrop box)
##   featured directly on the top wooden header so the active hero stands out clearly.
## - Exact 15 Owner-ordered system icons (5x3 grid):
##   1. Balo, 2. Thông tin nhân vật, 3. Kỹ năng, 4. Sự Kiện, 5. Điểm danh,
##   6. BXH, 7. Bang hội, 8. Cài đặt, 9. Cửa hàng, 10. Quản lý nhân vật,
##   11. Chợ, 12. Đấu giá, 13. Bộ sưu tập, 14. Map, 15. Debuging.

signal closed
signal menu_item_selected(item_id: String, display_name: String)
signal quick_action_requested(action_id: String)

const RpgUiKitScript = preload("res://scenes/runtime/RpgUiKit.gd")

const MENU_ITEMS: Array[Dictionary] = [
	{"id": "bag",         "label": "Balo",               "desc": "Túi đồ nhân vật, Ngọc Rồng (0–7 sao), trang bị và vật phẩm nhặt được."},
	{"id": "char_info",   "label": "Thông tin nhân vật", "desc": "Chỉ số chiến đấu hiện tại (HP, Mana, KI, Thể lực, Sức đánh, Giáp, PK)."},
	{"id": "skills",      "label": "Kỹ năng",            "desc": "Bảng chiêu thức của nhân vật hiện tại và tùy chỉnh vị trí nút chiêu."},
	{"id": "events",      "label": "Sự Kiện",            "desc": "Sự kiện Đại hội Võ thuật, săn Boss thế giới và nhiệm vụ theo mùa."},
	{"id": "checkin",     "label": "Điểm danh",          "desc": "Điểm danh hàng ngày nhận thưởng tích lũy & mốc quà chuỗi ngày."},
	{"id": "leaderboard", "label": "BXH",                "desc": "Bảng xếp hạng Sức mạnh, Võ đài Đại hội và Bang hội toàn máy chủ."},
	{"id": "guild",       "label": "Bang hội",           "desc": "Thông tin Bang hội, thành viên, nhiệm vụ chung và hoạt động bang chiến."},
	{"id": "settings",    "label": "Cài đặt",            "desc": "Cài đặt gán phím, chế độ PK Hòa Bình / Tàn Sát và Đăng xuất tài khoản."},
	{"id": "shop",        "label": "Cửa hàng",           "desc": "Cửa hàng vật phẩm hỗ trợ, cải trang và gói tài nguyên hệ thống."},
	{"id": "char_manage", "label": "Quản lý nhân vật",   "desc": "Đổi tướng điều khiển (Son Goku, Tapion...) và quản lý trạng thái tướng."},
	{"id": "market",      "label": "Chợ",                "desc": "Khu giao dịch mua bán vật phẩm tự do giữa các người chơi."},
	{"id": "auction",     "label": "Đấu giá",            "desc": "Sàn đấu giá vật phẩm hiếm theo thời gian thực toàn máy chủ."},
	{"id": "collection",  "label": "Bộ sưu tập",         "desc": "Từ điển nhân vật, quái thú, vật phẩm, danh hiệu và thành tựu đã mở khóa."},
	{"id": "map",         "label": "Map",                "desc": "Bản đồ thế giới DR7 — di chuyển nhanh giữa các map, Đấu trường & đổi Khu (0–19)."},
	{"id": "debugging",   "label": "Debuging",           "desc": "Toàn bộ công cụ Test & Mod (Vô hạn Mana, Bất tử, Đổi tướng, Boss, Shenron, Ngọc, Thước, FPS)."},
]

var arena: Node2D = null
var _selected_id: String = "bag"
var _overlay_dim: ColorRect = null
var _root_stage: Control = null
var _panel: PanelContainer = null
var _avatar_cutout_rect: TextureRect = null
var _avatar_name_lbl: Label = null
var _avatar_stats_lbl: Label = null
var _ribbon_hdr: Control = null
var _wax_seal_ctrl: Control = null
var _grid: GridContainer = null
var _tile_buttons: Dictionary = {}
var _tile_overlays: Dictionary = {}
var _detail_icon_rect: TextureRect = null
var _detail_title: Label = null
var _detail_desc: Label = null
var _detail_action_btn: Button = null
var _detail_extra_btn: Button = null
var _active_quick_action: String = ""
var _active_extra_action: String = ""


func _ready() -> void:
	name = "GameMainMenuModal"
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

	# Centered wrapper holding both the Parchment Panel and the floating cutout Hero Avatar breaking out above the header!
	_root_stage = Control.new()
	_root_stage.name = "MenuStage"
	_root_stage.anchor_left = 0.5
	_root_stage.anchor_right = 0.5
	_root_stage.anchor_top = 0.5
	_root_stage.anchor_bottom = 0.5
	_root_stage.offset_left = -520.0
	_root_stage.offset_right = 520.0
	_root_stage.offset_top = -362.0
	_root_stage.offset_bottom = 362.0
	_root_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_stage)

	_panel = PanelContainer.new()
	_panel.name = "ParchmentMenuPanel"
	_panel.position = Vector2(0.0, 38.0)
	_panel.size = Vector2(1040.0, 686.0)
	_panel.add_theme_stylebox_override("panel", RpgUiKitScript.make_parchment_panel_style(52, 34))
	_root_stage.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	# Top Wooden Header Bar with left space reserved for the prominent cutout Hero Avatar!
	var header_bar := PanelContainer.new()
	header_bar.custom_minimum_size = Vector2(0.0, 74.0)
	header_bar.add_theme_stylebox_override("panel", RpgUiKitScript.make_wood_panel_style(16, 8))
	vb.add_child(header_bar)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 12)
	header_bar.add_child(hdr_row)

	# Reserved space where the background-free Hero Avatar floats prominently over the header
	var avatar_spacer := Control.new()
	avatar_spacer.custom_minimum_size = Vector2(126.0, 56.0)
	avatar_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_row.add_child(avatar_spacer)

	var hero_info_col := VBoxContainer.new()
	hero_info_col.custom_minimum_size = Vector2(236.0, 0.0)
	hero_info_col.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_info_col.add_theme_constant_override("separation", 2)
	hdr_row.add_child(hero_info_col)

	_avatar_name_lbl = Label.new()
	_avatar_name_lbl.text = "SON GOKU"
	_avatar_name_lbl.add_theme_font_size_override("font_size", 18)
	_avatar_name_lbl.add_theme_color_override("font_color", RpgUiKitScript.COL_GOLD_BRIGHT)
	_avatar_name_lbl.add_theme_color_override("font_outline_color", RpgUiKitScript.COL_INK)
	_avatar_name_lbl.add_theme_constant_override("outline_size", 3)
	hero_info_col.add_child(_avatar_name_lbl)

	_avatar_stats_lbl = Label.new()
	_avatar_stats_lbl.text = "HP 1500/1500 · KI 50/50 · Khu 0"
	_avatar_stats_lbl.add_theme_font_size_override("font_size", 12)
	_avatar_stats_lbl.add_theme_color_override("font_color", RpgUiKitScript.COL_TEXT_CREAM)
	_avatar_stats_lbl.add_theme_color_override("font_outline_color", RpgUiKitScript.COL_INK)
	_avatar_stats_lbl.add_theme_constant_override("outline_size", 2)
	hero_info_col.add_child(_avatar_stats_lbl)

	_ribbon_hdr = Control.new()
	_ribbon_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ribbon_hdr.custom_minimum_size = Vector2(310.0, 52.0)
	_ribbon_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon_hdr.draw.connect(func() -> void:
		var sz := _ribbon_hdr.size
		if sz.x > 100.0:
			var rw := minf(sz.x - 16.0, 390.0)
			var rx := (sz.x - rw) * 0.5
			RpgUiKitScript.draw_ribbon_banner(_ribbon_hdr, ThemeDB.fallback_font, Rect2(rx, 7.0, rw, 38.0), "DANH MỤC HỆ THỐNG", "red", 17)
	)
	hdr_row.add_child(_ribbon_hdr)

	var btn_close := RpgUiKitScript.make_close_x_button(44.0)
	btn_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_close.pressed.connect(Callable(self, "close_modal"))
	hdr_row.add_child(btn_close)

	# 5x3 Grid of all 15 System Icons (`image copy 12.png` style inside `image copy 11.png` torn slots)
	var grid_center := CenterContainer.new()
	grid_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(grid_center)

	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	grid_center.add_child(_grid)

	for item in MENU_ITEMS:
		var item_id := str(item["id"])
		var item_lbl := str(item["label"])
		var tile := _build_menu_tile(item_id, item_lbl)
		_grid.add_child(tile)

	# Bottom Wooden Detail Strip + Quick Action buttons
	var detail_panel := PanelContainer.new()
	detail_panel.custom_minimum_size = Vector2(0.0, 82.0)
	detail_panel.add_theme_stylebox_override("panel", RpgUiKitScript.make_wood_panel_style(16, 10))
	vb.add_child(detail_panel)

	var d_row := HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 12)
	detail_panel.add_child(d_row)

	_detail_icon_rect = TextureRect.new()
	_detail_icon_rect.custom_minimum_size = Vector2(54.0, 54.0)
	_detail_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	d_row.add_child(_detail_icon_rect)

	var d_text := VBoxContainer.new()
	d_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_text.alignment = BoxContainer.ALIGNMENT_CENTER
	d_text.add_theme_constant_override("separation", 2)
	d_row.add_child(d_text)

	_detail_title = Label.new()
	_detail_title.add_theme_font_size_override("font_size", 16)
	_detail_title.add_theme_color_override("font_color", RpgUiKitScript.COL_GOLD_BRIGHT)
	_detail_title.add_theme_color_override("font_outline_color", RpgUiKitScript.COL_INK)
	_detail_title.add_theme_constant_override("outline_size", 3)
	d_text.add_child(_detail_title)

	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.add_theme_font_size_override("font_size", 13)
	_detail_desc.add_theme_color_override("font_color", RpgUiKitScript.COL_TEXT_CREAM)
	d_text.add_child(_detail_desc)

	_detail_extra_btn = Button.new()
	_detail_extra_btn.visible = false
	_detail_extra_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RpgUiKitScript.style_button(_detail_extra_btn, "gold", "", 13, 14, 7)
	_detail_extra_btn.pressed.connect(func() -> void:
		if not _active_extra_action.is_empty():
			var act := _active_extra_action
			if act != "toggle_pk_mode":
				close_modal()
			quick_action_requested.emit(act)
			if visible:
				_refresh_hero_header()
				select_item(_selected_id)
	)
	d_row.add_child(_detail_extra_btn)

	_detail_action_btn = Button.new()
	_detail_action_btn.text = "Mở ngay"
	_detail_action_btn.visible = false
	_detail_action_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RpgUiKitScript.style_button(_detail_action_btn, "olive", "", 13, 16, 7)
	_detail_action_btn.pressed.connect(func() -> void:
		if not _active_quick_action.is_empty():
			var act := _active_quick_action
			close_modal()
			quick_action_requested.emit(act)
	)
	d_row.add_child(_detail_action_btn)

	# Prominent background-free cutout Hero Avatar breaking out cleanly above the left side of the Header!
	_avatar_cutout_rect = TextureRect.new()
	_avatar_cutout_rect.name = "HeaderHeroCutoutAvatar"
	_avatar_cutout_rect.position = Vector2(18.0, 2.0)
	_avatar_cutout_rect.size = Vector2(138.0, 138.0)
	_avatar_cutout_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_cutout_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar_cutout_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_avatar_cutout_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_stage.add_child(_avatar_cutout_rect)

	# Iconic red wax seal stamp accent (`image copy 11.png` bottom-right corner)
	_wax_seal_ctrl = Control.new()
	_wax_seal_ctrl.name = "ParchmentWaxSeal"
	_wax_seal_ctrl.position = Vector2(984.0, 678.0)
	_wax_seal_ctrl.size = Vector2(56.0, 56.0)
	_wax_seal_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wax_seal_ctrl.draw.connect(func() -> void:
		RpgUiKitScript.draw_wax_seal(_wax_seal_ctrl, Vector2(28.0, 28.0), 48.0)
	)
	_root_stage.add_child(_wax_seal_ctrl)

	select_item("bag")


func _build_menu_tile(item_id: String, label_txt: String) -> Button:
	var btn := Button.new()
	btn.name = "MenuTile_%s" % item_id
	btn.custom_minimum_size = Vector2(168.0, 126.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	var styles := RpgUiKitScript.make_button_style_set("slot", 6, 6, 8)
	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("disabled", styles["disabled"])

	var draw_ctl := Control.new()
	draw_ctl.name = "TileArt"
	draw_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	draw_ctl.draw.connect(func() -> void:
		var sz := draw_ctl.size
		var is_sel := (_selected_id == item_id)
		var is_special := (item_id == "map" or item_id == "debugging")
		if is_sel:
			draw_ctl.draw_rect(Rect2(Vector2(7.0, 7.0), sz - Vector2(14.0, 14.0)), Color(0.96, 0.76, 0.28, 0.24), true)
			draw_ctl.draw_rect(Rect2(Vector2(6.0, 6.0), sz - Vector2(12.0, 12.0)), RpgUiKitScript.COL_HONEY_GOLD, false, 3.0)
		var icon_tex := RpgUiKitScript.get_system_icon(item_id)
		if icon_tex != null:
			var icon_sz := 66.0 if is_sel else 62.0
			var ir := Rect2(Vector2((sz.x - icon_sz) * 0.5, 16.0), Vector2(icon_sz, icon_sz))
			draw_ctl.draw_texture_rect(icon_tex, ir, false)
		else:
			RpgUiKitScript.draw_rpg_vector_icon(draw_ctl, item_id, Vector2(sz.x * 0.5, 48.0), 28.0)

		# Small ribbon badge tag at bottom of tile (`image copy 11.png` inventory card badge!)
		var tag_h := 24.0
		var tag_r := Rect2(10.0, sz.y - tag_h - 10.0, sz.x - 20.0, tag_h)
		var tag_col := RpgUiKitScript.COL_TEAL if item_id == "map" else (RpgUiKitScript.COL_CORAL_RED if item_id == "debugging" else (RpgUiKitScript.COL_HONEY_GOLD if is_sel else RpgUiKitScript.COL_WOOD_DARK))
		draw_ctl.draw_rect(tag_r, tag_col, true)
		draw_ctl.draw_rect(tag_r, RpgUiKitScript.COL_INK, false, 1.8)
		var font := ThemeDB.fallback_font
		if font != null:
			var tcol := RpgUiKitScript.COL_INK if (is_sel and not is_special) else RpgUiKitScript.COL_TEXT_CREAM
			if tcol == RpgUiKitScript.COL_TEXT_CREAM:
				draw_ctl.draw_string_outline(font, Vector2(tag_r.position.x, tag_r.position.y + 17.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 13, 3, RpgUiKitScript.COL_INK)
			draw_ctl.draw_string(font, Vector2(tag_r.position.x, tag_r.position.y + 17.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 13, tcol)
	)
	btn.add_child(draw_ctl)
	RpgUiKitScript.attach_tactile_feedback(btn, RpgUiKitScript.COL_HONEY_GOLD, false)

	btn.pressed.connect(func() -> void:
		select_item(item_id)
		# Direct 1-tap open for Map & Debuging modals (Owner UX spec!)
		if item_id == "map":
			close_modal()
			quick_action_requested.emit("open_world_map_modal")
		elif item_id == "debugging":
			close_modal()
			quick_action_requested.emit("open_debug_modal")
	)
	_tile_buttons[item_id] = btn
	_tile_overlays[item_id] = draw_ctl
	return btn


func _extract_live_hero_cutout_texture() -> Texture2D:
	if arena == null or not is_instance_valid(arena):
		return null
	# 1) Prefer clean upright hero idle pose matching current transformation (never a mid-KO or attack blur frame!)
	var pnode: Node = arena.get("player_node") as Node
	if pnode != null and is_instance_valid(pnode):
		var spr: AnimatedSprite2D = pnode.get_node_or_null("Sprite") as AnimatedSprite2D
		if spr != null and spr.sprite_frames != null:
			var is_ssj_now := bool(pnode.get("is_ssj")) if pnode.get("is_ssj") != null else false
			var candidates: Array[StringName] = []
			if is_ssj_now:
				candidates.append(&"idle_combat")
				candidates.append(&"idle_ssj_aura")
			candidates.append(&"idle")
			candidates.append(spr.animation)
			var picked_anim: StringName = &""
			for cand in candidates:
				if spr.sprite_frames.has_animation(cand) and spr.sprite_frames.get_frame_count(cand) > 0:
					picked_anim = cand
					break
			if picked_anim != &"":
				var ftex := spr.sprite_frames.get_frame_texture(picked_anim, 0)
				if ftex != null:
					var img := ftex.get_image()
					if img != null:
						var used := img.get_used_rect()
						if used.size.x > 4 and used.size.y > 4:
							var cropped := img.get_region(used)
							return ImageTexture.create_from_image(cropped)
					return ftex
	# 2) Fallback to pre-extracted transparent avatar texture on ArenaSandbox (e.g., when hero is hidden)
	var av_rect: TextureRect = arena.get("hero_avatar_rect") as TextureRect
	if av_rect != null and av_rect.texture != null:
		return av_rect.texture
	return null


func _refresh_hero_header() -> void:
	if _avatar_cutout_rect != null:
		var tex := _extract_live_hero_cutout_texture()
		if tex != null:
			_avatar_cutout_rect.texture = tex
	if arena == null or not is_instance_valid(arena):
		return
	var char_id := str(arena.get("active_character_id")).to_upper()
	if char_id == "SONGOKU":
		char_id = "SON GOKU"
	elif char_id == "TAPION":
		char_id = "TAPION"
	var pk_on := bool(arena.get("pk_tan_sat_enabled"))
	var pk_txt := "PK Tàn Sát" if pk_on else "Hòa Bình"
	if _avatar_name_lbl != null:
		_avatar_name_lbl.text = "%s  [%s]" % [char_id, pk_txt]
	var cur_map := str(arena.get("current_map_id"))
	var zone_idx := int(arena.get("current_zone_index")) if arena.get("current_zone_index") != null else 0
	var hp_s := "—"
	var ki_s := "—"
	var fm: Variant = arena.get("field_manager")
	if fm != null and is_instance_valid(fm):
		hp_s = "%d/%d" % [int(round(float(fm.get("player_hp")))), int(round(float(fm.get("player_max_hp"))))]
		ki_s = "%d/%d" % [int(round(float(fm.get("player_mana")))), int(round(float(fm.get("player_max_mana"))))]
	if _avatar_stats_lbl != null:
		_avatar_stats_lbl.text = "HP %s · KI %s · %s (Khu %d)" % [hp_s, ki_s, cur_map, zone_idx]


func select_item(item_id: String) -> Dictionary:
	var found: Dictionary = {}
	for item in MENU_ITEMS:
		if str(item["id"]) == item_id:
			found = item
			break
	if found.is_empty():
		return {}
	_selected_id = item_id
	for k in _tile_overlays:
		var ov := _tile_overlays[k] as Control
		if ov != null and is_instance_valid(ov):
			ov.queue_redraw()
	if _detail_icon_rect != null:
		_detail_icon_rect.texture = RpgUiKitScript.get_system_icon(item_id)
	var title_txt := str(found["label"])
	var desc_txt := str(found["desc"])
	_active_quick_action = ""
	_active_extra_action = ""
	var action_label := ""
	var extra_label := ""

	if arena != null and is_instance_valid(arena):
		match item_id:
			"bag":
				var bag_arr: Variant = arena.get("collected_bag_balls")
				var ball_cnt := (bag_arr as Array).size() if bag_arr is Array else 0
				desc_txt = "Ngọc Rồng trong balo: %d/7 viên. Dùng nút nhanh để Ẩn/Hiện hoặc Nhặt Ngọc trên map." % ball_cnt
				_active_quick_action = "toggle_bag_items"
				action_label = "Ẩn/Hiện Ngọc"
				_active_extra_action = "pickup_bag_items"
				extra_label = "Nhặt Ngọc"
			"char_info":
				var char_id := str(arena.get("active_character_id"))
				var map_id := str(arena.get("current_map_id"))
				var pk_state := "PK Tàn Sát" if bool(arena.get("pk_tan_sat_enabled")) else "Khu Hòa Bình"
				desc_txt = "Tướng: %s | Map: %s | Chế độ: %s." % [char_id, map_id, pk_state]
				_active_extra_action = "toggle_pk_mode"
				extra_label = "Đổi PK"
			"skills":
				desc_txt = "Các chiêu thức đang hiển thị trực tiếp theo chuẩn icon đơn sắc trên cụm nút chiến đấu."
				_active_quick_action = "open_pad_settings"
				action_label = "Gán nút chiêu"
			"settings":
				var pk_lbl := "PK: Tàn Sát" if bool(arena.get("pk_tan_sat_enabled")) else "PK: Hòa Bình"
				desc_txt = "Tùy chỉnh gán nút chiêu 2..7, đổi chế độ %s hoặc đăng xuất tài khoản." % pk_lbl
				_active_quick_action = "open_pad_settings"
				action_label = "Cài đặt Phím"
				_active_extra_action = "logout_session"
				extra_label = "Đăng xuất"
			"char_manage":
				desc_txt = "Chuyển nhanh giữa các tướng đã mở khóa (Son Goku ⇄ Tapion) ngay tại bản đồ hiện tại."
				_active_quick_action = "cycle_playable_hero"
				action_label = "Đổi Tướng ngay"
			"leaderboard":
				_active_quick_action = "open_budokai_bracket"
				action_label = "Xem Bảng Đấu"
			"map":
				_active_quick_action = "open_world_map_modal"
				action_label = "Mở Bản Đồ"
			"debugging":
				_active_quick_action = "open_debug_modal"
				action_label = "Mở Debuging"

	if _detail_title != null:
		_detail_title.text = title_txt
	if _detail_desc != null:
		_detail_desc.text = desc_txt
	if _detail_action_btn != null:
		_detail_action_btn.visible = not _active_quick_action.is_empty()
		if _detail_action_btn.visible:
			_detail_action_btn.text = action_label
	if _detail_extra_btn != null:
		_detail_extra_btn.visible = not _active_extra_action.is_empty()
		if _detail_extra_btn.visible:
			_detail_extra_btn.text = extra_label

	menu_item_selected.emit(item_id, title_txt)
	return found


func get_menu_entries() -> Array[Dictionary]:
	return MENU_ITEMS.duplicate(true)


func get_menu_item_labels() -> PackedStringArray:
	var out := PackedStringArray()
	for item in MENU_ITEMS:
		out.append(str(item["label"]))
	return out


func get_menu_item_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for item in MENU_ITEMS:
		out.append(str(item["id"]))
	return out


func get_selected_item_id() -> String:
	return _selected_id


func open_modal() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_refresh_hero_header()
	select_item(_selected_id)
	visible = true


func close_modal() -> void:
	if visible:
		visible = false
		closed.emit()


func toggle_modal() -> bool:
	if visible:
		close_modal()
	else:
		open_modal()
	return visible


func is_screen_point_inside(screen_pos: Vector2) -> bool:
	if not visible:
		return false
	if _panel != null and is_instance_valid(_panel):
		return _panel.get_global_rect().has_point(screen_pos)
	return true
