class_name BudokaiRegistrationModal
extends Control
## Canonical Parchment & Timber UI (`[PIPE-UI]` — `image copy 11.png`) interactive dialogue modal
## for the World Martial Arts Tournament Ticket & Registration Clerk NPC (`npc_ghi_danh`) seated in
## the registration booth beside the Budokai gate on `capsule_city_center` (Trung tâm phía tây).

signal closed
signal register_requested
signal register_and_enter_requested
signal enter_lobby_requested
signal cancel_registration_requested

const RpgUiKitScript = preload("res://scenes/runtime/RpgUiKit.gd")
const NPC_TRES_PATH := "res://assets/maps/capsule_city_center/npcs/npc_ghi_danh/npc_ghi_danh.tres"

var _registered: bool = false
var _overlay_dim: ColorRect = null
var _panel: PanelContainer = null
var _ribbon_header: Control = null
var _wax_seal: Control = null
var _portrait_sprite: AnimatedSprite2D = null
var _status_badge: Label = null
var _dialogue_label: Label = null
var _btn_register: Button = null
var _btn_register_enter: Button = null
var _btn_enter_lobby: Button = null
var _btn_cancel_reg: Button = null
var _btn_close: Button = null


func _ready() -> void:
	name = "BudokaiRegistrationModal"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	_overlay_dim = ColorRect.new()
	_overlay_dim.color = Color(0.08, 0.05, 0.03, 0.62)
	_overlay_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay_dim)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -404.0
	_panel.offset_right = 404.0
	_panel.offset_top = -212.0
	_panel.offset_bottom = 212.0
	_panel.add_theme_stylebox_override("panel", RpgUiKitScript.make_parchment_panel_style(26, 22))
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_panel.add_child(vb)

	# Top Coral-Red Adventure Ribbon Header + Iconic Red `[X]` Close Button (`image copy 11.png`)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vb.add_child(top_row)

	var sp_l := Control.new()
	sp_l.custom_minimum_size = Vector2(40.0, 42.0)
	top_row.add_child(sp_l)

	_ribbon_header = Control.new()
	_ribbon_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ribbon_header.custom_minimum_size = Vector2(0.0, 46.0)
	_ribbon_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon_header.draw.connect(func() -> void:
		var sz := _ribbon_header.size
		if sz.x > 80.0:
			var r_w := minf(sz.x - 24.0, 520.0)
			var rx := (sz.x - r_w) * 0.5
			RpgUiKitScript.draw_ribbon_banner(_ribbon_header, ThemeDB.fallback_font, Rect2(rx, 4.0, r_w, 38.0), "TRẠM BÁN VÉ & GHI DANH ĐẠI HỘI", "red", 16)
	)
	top_row.add_child(_ribbon_header)

	var x_btn := RpgUiKitScript.make_close_x_button(40.0)
	x_btn.pressed.connect(Callable(self, "close_modal"))
	top_row.add_child(x_btn)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)

	# Left Slot-Cell Portrait Frame (`slot_cell.png`) displaying live animated NPC clerk
	var portrait_panel := PanelContainer.new()
	portrait_panel.custom_minimum_size = Vector2(168.0, 194.0)
	portrait_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_panel.add_theme_stylebox_override("panel", RpgUiKitScript.make_slot_style(10))
	body.add_child(portrait_panel)

	var portrait_holder := Control.new()
	portrait_holder.clip_contents = true
	portrait_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_panel.add_child(portrait_holder)

	if ResourceLoader.exists(NPC_TRES_PATH):
		var sf := ResourceLoader.load(NPC_TRES_PATH) as SpriteFrames
		if sf != null:
			_portrait_sprite = AnimatedSprite2D.new()
			_portrait_sprite.name = "NpcPortraitAnim"
			_portrait_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_portrait_sprite.sprite_frames = sf
			_portrait_sprite.centered = false
			_portrait_sprite.offset = Vector2(-80.0, -144.0)
			_portrait_sprite.position = Vector2(74.0, 162.0)
			_portrait_sprite.scale = Vector2(1.52, 1.52)
			portrait_holder.add_child(_portrait_sprite)
			if sf.has_animation(&"idle"):
				_portrait_sprite.play(&"idle")

	# Right Dialogue Parchment Card with crisp dark-brown ink text (`#332119`)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", RpgUiKitScript.make_panel_box(Color(0.98, 0.93, 0.85, 0.94), RpgUiKitScript.COL_WOOD_MID, 8, 2))
	body.add_child(card)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 8)
	card.add_child(text_col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	text_col.add_child(name_row)

	var npc_icon := TextureRect.new()
	npc_icon.texture = RpgUiKitScript.get_system_icon("checkin")
	npc_icon.custom_minimum_size = Vector2(24.0, 24.0)
	npc_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	npc_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	name_row.add_child(npc_icon)

	var npc_name := Label.new()
	npc_name.text = "Nhân viên Ghi danh (Quầy vé Đại hội)"
	npc_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	npc_name.add_theme_font_size_override("font_size", 15)
	npc_name.add_theme_color_override("font_color", RpgUiKitScript.COL_INK)
	npc_name.add_theme_constant_override("outline_size", 0)
	name_row.add_child(npc_name)

	_status_badge = Label.new()
	_status_badge.add_theme_font_size_override("font_size", 13)
	_status_badge.add_theme_constant_override("outline_size", 0)
	name_row.add_child(_status_badge)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 2.0)
	sep.color = RpgUiKitScript.COL_PARCHMENT_DARK
	text_col.add_child(sep)

	_dialogue_label = Label.new()
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialogue_label.add_theme_font_size_override("font_size", 14)
	_dialogue_label.add_theme_color_override("font_color", RpgUiKitScript.COL_INK)
	_dialogue_label.add_theme_constant_override("outline_size", 0)
	text_col.add_child(_dialogue_label)

	var note_lbl := Label.new()
	note_lbl.text = "* Demo hiện hành: Ghi danh → Vào Sảnh chờ → Tự vào sàn đấu; Thua (KO) hoặc Thắng đều tự rời sàn về Sảnh chờ ghép trận tiếp theo."
	note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_lbl.add_theme_font_size_override("font_size", 11)
	note_lbl.add_theme_color_override("font_color", RpgUiKitScript.COL_TEXT_MUTED)
	note_lbl.add_theme_constant_override("outline_size", 0)
	text_col.add_child(note_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	vb.add_child(footer)

	_wax_seal = Control.new()
	_wax_seal.custom_minimum_size = Vector2(44.0, 44.0)
	_wax_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wax_seal.draw.connect(func() -> void:
		RpgUiKitScript.draw_wax_seal(_wax_seal, Vector2(22.0, 22.0), 40.0)
	)
	footer.add_child(_wax_seal)

	var btn_row := HBoxContainer.new()
	btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 10)
	footer.add_child(btn_row)

	_btn_register = Button.new()
	_btn_register.text = "Đăng ký ghi danh"
	RpgUiKitScript.style_button(_btn_register, "olive", "checkin", 14, 16, 8)
	_btn_register.pressed.connect(func() -> void: register_requested.emit())

	_btn_register_enter = Button.new()
	_btn_register_enter.text = "Ghi danh & Vào Sảnh chờ"
	RpgUiKitScript.style_button(_btn_register_enter, "teal", "skills", 14, 16, 8)
	_btn_register_enter.pressed.connect(func() -> void:
		close_modal()
		register_and_enter_requested.emit()
	)

	_btn_enter_lobby = Button.new()
	_btn_enter_lobby.text = "Vào Sảnh chờ ngay"
	RpgUiKitScript.style_button(_btn_enter_lobby, "teal", "events", 14, 16, 8)
	_btn_enter_lobby.pressed.connect(func() -> void:
		close_modal()
		enter_lobby_requested.emit()
	)

	_btn_cancel_reg = Button.new()
	_btn_cancel_reg.text = "Hủy ghi danh"
	RpgUiKitScript.style_button(_btn_cancel_reg, "gold", "", 14, 14, 8)
	_btn_cancel_reg.pressed.connect(func() -> void: cancel_registration_requested.emit())

	_btn_close = Button.new()
	_btn_close.text = "Đóng"
	RpgUiKitScript.style_button(_btn_close, "red", "", 14, 14, 8)
	_btn_close.pressed.connect(Callable(self, "close_modal"))

	for b in [_btn_register, _btn_register_enter, _btn_enter_lobby, _btn_cancel_reg, _btn_close]:
		btn_row.add_child(b)

	_sync_state_ui()


func _sync_state_ui() -> void:
	if _status_badge == null:
		return
	if _registered:
		_status_badge.text = "[ĐÃ GHI DANH]"
		_status_badge.add_theme_color_override("font_color", Color(0.22, 0.48, 0.14, 1.0))
		_dialogue_label.text = "\"Tuyệt vời! Vé thi đấu của bạn đã được ghi vào sổ Đại hội. Bạn có thể bấm nút bên dưới để vào Sảnh chờ ngay hoặc qua Cổng Đại hội bên trái nhé!\""
	else:
		_status_badge.text = "[CHƯA GHI DANH]"
		_status_badge.add_theme_color_override("font_color", RpgUiKitScript.COL_CORAL_RED)
		_dialogue_label.text = "\"Chào mừng võ sĩ tới Đại hội Võ thuật Thế giới! Mình đang ghi sổ danh sách thí sinh — bạn đăng ký ghi danh nhận vé để qua cổng vào Sảnh chờ nhé!\""
	_btn_register.visible = not _registered
	_btn_register_enter.visible = not _registered
	_btn_enter_lobby.visible = _registered
	_btn_cancel_reg.visible = _registered


func open_modal(is_registered: bool) -> void:
	_registered = is_registered
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sync_state_ui()
	visible = true


func update_registration_state(is_registered: bool) -> void:
	_registered = is_registered
	_sync_state_ui()


func close_modal() -> void:
	if visible:
		visible = false
		closed.emit()
