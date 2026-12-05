class_name RpgUiKit
extends RefCounted
## DR7-Studio Canonical Adventure UI-Kit (`[PIPE-UI]`):
## - Table / Panel / Ribbon / Button concept: `image copy 11.png`
##   (Hand-drawn Stylized Adventure Parchment & Timber UI: torn parchment #F2E2CC/#DFC6A6,
##    nailed timber planks #6B4A35/#4A3022, ink contour #332119, wax seal #C84D48,
##    flat cel coral-red / teal / honey-gold / olive cloth banners).
## - System Icon concept: `image copy 12.png` -> `res://assets/ui/icons/system/*.png`
## - Skill Icon concept:  `image copy 13.png` -> `res://assets/ui/icons/skills/*.png`
## - Tactile 60 FPS click/tap feedback: hover lift/brighten, press squash (0.94x0.91),
##   depressed bevel, warm highlight flash & expanding ripple burst.

const COL_PARCHMENT := Color(0.949, 0.886, 0.800, 1.0)
const COL_PARCHMENT_MID := Color(0.875, 0.776, 0.651, 1.0)
const COL_PARCHMENT_DARK := Color(0.769, 0.647, 0.510, 1.0)
const COL_WOOD_LIGHT := Color(0.490, 0.337, 0.235, 1.0)
const COL_WOOD_MID := Color(0.420, 0.290, 0.208, 1.0)
const COL_WOOD_DARK := Color(0.290, 0.188, 0.133, 1.0)
const COL_INK := Color(0.200, 0.129, 0.098, 1.0)
const COL_SLOT_BG := Color(0.310, 0.220, 0.169, 0.96)
const COL_CORAL_RED := Color(0.839, 0.345, 0.302, 1.0)
const COL_WAX_RED := Color(0.784, 0.302, 0.282, 1.0)
const COL_TEAL := Color(0.157, 0.541, 0.580, 1.0)
const COL_HONEY_GOLD := Color(0.941, 0.686, 0.165, 1.0)
const COL_OLIVE := Color(0.569, 0.643, 0.169, 1.0)
const COL_PLUM := Color(0.435, 0.216, 0.529, 1.0)

# Backward-compatible aliases mapped cleanly onto the Parchment & Timber palette
const COL_BG_DEEP := Color(0.290, 0.188, 0.133, 0.96)
const COL_BG_CARD := Color(0.949, 0.886, 0.800, 0.98)
const COL_BG_BRONZE := Color(0.420, 0.290, 0.208, 0.96)
const COL_GOLD := Color(0.941, 0.686, 0.165, 1.0)
const COL_GOLD_BRIGHT := Color(1.0, 0.88, 0.44, 1.0)
const COL_GOLD_DIM := Color(0.54, 0.38, 0.25, 0.82)
const COL_INDIGO := Color(0.157, 0.541, 0.580, 1.0)
const COL_EMERALD := Color(0.569, 0.643, 0.169, 1.0)
const COL_SAPPHIRE := Color(0.157, 0.541, 0.580, 1.0)
const COL_CRIMSON := Color(0.839, 0.345, 0.302, 1.0)
const COL_TEXT_CREAM := Color(0.99, 0.96, 0.89, 1.0)
const COL_TEXT_INK := Color(0.200, 0.129, 0.098, 1.0)
const COL_TEXT_MUTED := Color(0.45, 0.33, 0.24, 0.95)

const UI_KIT_DIR := "res://assets/ui/parchment_timber/"
const SYSTEM_ICON_DIR := "res://assets/ui/icons/system/"
const SKILL_ICON_DIR := "res://assets/ui/icons/skills/"

static var _tex_cache: Dictionary = {}
static var _icon_cache: Dictionary = {}


static func _load_tex_cached(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				tex = ImageTexture.create_from_image(img)
	_tex_cache[res_path] = tex
	return tex


static func get_ui_texture(part_id: String) -> Texture2D:
	return _load_tex_cached(UI_KIT_DIR + part_id + ".png")


static func get_system_icon(icon_id: String) -> Texture2D:
	return _load_tex_cached(SYSTEM_ICON_DIR + icon_id + ".png")


static func get_skill_icon(char_id: String, action_id: String) -> Texture2D:
	var norm_char := char_id.to_lower()
	if norm_char == "songoku_hero_demo":
		norm_char = "songoku"
	elif norm_char == "tapion_demo":
		norm_char = "tapion"
	if not norm_char.is_empty():
		var char_path := SKILL_ICON_DIR + norm_char + "_" + action_id + ".png"
		var char_tex := _load_tex_cached(char_path)
		if char_tex != null:
			return char_tex
	return _load_tex_cached(SKILL_ICON_DIR + action_id + ".png")


class ButtonFxOverlay extends Control:
	var _ripple_t: float = 1.0
	var _hover_alpha: float = 0.0
	var _pressed_down: bool = false
	var _accent_col: Color = COL_HONEY_GOLD

	func _init(accent: Color = COL_HONEY_GOLD, _show_diamonds: bool = false) -> void:
		name = "RpgButtonFxOverlay"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_accent_col = accent
		set_process(false)

	func trigger_ripple() -> void:
		_ripple_t = 0.0
		set_process(true)
		queue_redraw()

	func set_hover_state(hovered: bool) -> void:
		_hover_alpha = 1.0 if hovered else 0.0
		queue_redraw()

	func set_pressed_state(down: bool) -> void:
		_pressed_down = down
		if down:
			trigger_ripple()
		else:
			queue_redraw()

	func _process(delta: float) -> void:
		if _ripple_t < 1.0:
			_ripple_t = minf(1.0, _ripple_t + delta / 0.24)
			queue_redraw()
			if _ripple_t >= 1.0:
				set_process(false)
		else:
			set_process(false)

	func _draw() -> void:
		var sz := size
		if sz.x < 8.0 or sz.y < 8.0:
			return
		# Subtle warm top bevel shimmer on hover/press (flat cel parchment/cloth aesthetic)
		if _hover_alpha > 0.01 and not _pressed_down:
			draw_rect(Rect2(Vector2(3.0, 3.0), sz - Vector2(6.0, 6.0)), Color(1.0, 0.96, 0.84, 0.12 * _hover_alpha), true)
		if _pressed_down:
			draw_rect(Rect2(Vector2(3.0, 3.0), sz - Vector2(6.0, 6.0)), Color(1.0, 0.90, 0.64, 0.20), true)

		# Tactile expanding ripple ring burst on click/tap
		if _ripple_t < 1.0:
			var ease_t := 1.0 - pow(1.0 - _ripple_t, 2.3)
			var fade := (1.0 - _ripple_t)
			var cx := sz.x * 0.5
			var cy := sz.y * 0.5
			var cur_r := lerpf(4.0, sz.x * 0.54, ease_t)
			draw_circle(Vector2(cx, cy), minf(cur_r, sz.y * 0.56), Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.24 * fade))
			draw_arc(Vector2(cx, cy), minf(cur_r, sz.x * 0.46), 0.0, TAU, 24, Color(1.0, 0.97, 0.85, 0.82 * fade), 2.2, true)


static func make_parchment_panel_style(pad_h: int = 52, pad_v: int = 38) -> StyleBox:
	var tex := get_ui_texture("panel_parchment")
	if tex != null:
		var st := StyleBoxTexture.new()
		st.texture = tex
		st.texture_margin_left = 52.0
		st.texture_margin_right = 52.0
		st.texture_margin_top = 56.0
		st.texture_margin_bottom = 44.0
		st.content_margin_left = maxi(pad_h, 52)
		st.content_margin_right = maxi(pad_h, 52)
		st.content_margin_top = maxi(pad_v, 36)
		st.content_margin_bottom = maxi(pad_v, 36)
		return st
	return make_panel_box(COL_PARCHMENT, COL_INK, 8, 3)


static func make_wood_panel_style(pad_h: int = 24, pad_v: int = 12) -> StyleBox:
	var tex := get_ui_texture("panel_wood")
	if tex != null:
		var st := StyleBoxTexture.new()
		st.texture = tex
		st.texture_margin_left = 48.0
		st.texture_margin_right = 48.0
		st.texture_margin_top = 20.0
		st.texture_margin_bottom = 24.0
		st.content_margin_left = maxi(pad_h, 24)
		st.content_margin_right = maxi(pad_h, 24)
		st.content_margin_top = maxi(pad_v, 10)
		st.content_margin_bottom = maxi(pad_v, 10)
		return st
	return make_panel_box(COL_WOOD_MID, COL_INK, 6, 3)


static func make_slot_style(pad: int = 12) -> StyleBox:
	## Clean hand-drawn Adventure Card/Slot box (`#4F382B` dark earth fill + `#DFC6A6` inner rim + `#332119` bold ink border)
	## sized cleanly for compact list/map/telemetry cards without 9-slice border overhang.
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_SLOT_BG
	sb.border_color = COL_INK
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.border_width_top = 3
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0.08, 0.04, 0.02, 0.34)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = maxi(pad, 14)
	sb.content_margin_right = maxi(pad, 14)
	sb.content_margin_top = maxi(pad, 10)
	sb.content_margin_bottom = maxi(pad, 10)
	return sb


static func make_panel_box(bg: Color = COL_PARCHMENT, border: Color = COL_INK, radius: int = 8, bw: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.border_width_bottom = bw + 2
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.08, 0.04, 0.02, 0.42)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func _variant_config(variant: String) -> Dictionary:
	match variant:
		"emerald", "olive":
			return {"part": "btn_olive", "bg": COL_OLIVE, "accent": Color(0.84, 0.94, 0.44, 1.0), "text": COL_TEXT_CREAM}
		"sapphire", "indigo", "teal":
			return {"part": "btn_teal", "bg": COL_TEAL, "accent": Color(0.54, 0.94, 0.96, 1.0), "text": COL_TEXT_CREAM}
		"crimson", "red":
			return {"part": "btn_red", "bg": COL_CORAL_RED, "accent": Color(1.0, 0.72, 0.62, 1.0), "text": COL_TEXT_CREAM}
		"gold":
			return {"part": "btn_gold", "bg": COL_HONEY_GOLD, "accent": COL_GOLD_BRIGHT, "text": COL_TEXT_INK}
		"slot":
			return {"part": "slot_cell", "bg": COL_SLOT_BG, "accent": COL_HONEY_GOLD, "text": COL_TEXT_CREAM}
		"parchment":
			return {"part": "panel_parchment", "bg": COL_PARCHMENT, "accent": COL_HONEY_GOLD, "text": COL_TEXT_INK}
		_:
			# "bronze" / "wood" -> nailed timber plank button from `image copy 11.png`
			return {"part": "panel_wood", "bg": COL_WOOD_MID, "accent": COL_HONEY_GOLD, "text": COL_TEXT_CREAM}


static func make_button_style_set(variant: String = "bronze", pad_h: int = 16, pad_v: int = 7, radius: int = 6) -> Dictionary:
	var cfg := _variant_config(variant)
	var part_id := str(cfg["part"])
	var tex := get_ui_texture(part_id)

	if tex != null:
		var m_lr := 40.0 if part_id == "panel_wood" else (30.0 if part_id == "slot_cell" else 38.0)
		var m_tb := 16.0 if part_id == "panel_wood" else (26.0 if part_id == "slot_cell" else 18.0)

		var st_norm := StyleBoxTexture.new()
		st_norm.texture = tex
		st_norm.texture_margin_left = m_lr
		st_norm.texture_margin_right = m_lr
		st_norm.texture_margin_top = m_tb
		st_norm.texture_margin_bottom = m_tb
		st_norm.expand_margin_top = 3.0 if part_id.begins_with("btn_") else 0.0
		st_norm.expand_margin_bottom = 3.0 if part_id.begins_with("btn_") else 0.0
		st_norm.content_margin_left = maxi(pad_h, 22)
		st_norm.content_margin_right = maxi(pad_h, 22)
		st_norm.content_margin_top = maxi(pad_v, 10)
		st_norm.content_margin_bottom = maxi(pad_v, 10)

		var st_hover := st_norm.duplicate() as StyleBoxTexture
		st_hover.modulate_color = Color(1.12, 1.09, 1.03, 1.0)

		var st_press := st_norm.duplicate() as StyleBoxTexture
		st_press.modulate_color = Color(0.86, 0.80, 0.74, 1.0)
		st_press.content_margin_top = pad_v + 2
		st_press.content_margin_bottom = maxi(2, pad_v - 2)

		var st_dis := st_norm.duplicate() as StyleBoxTexture
		st_dis.modulate_color = Color(0.62, 0.58, 0.54, 0.65)

		return {
			"normal": st_norm,
			"hover": st_hover,
			"pressed": st_press,
			"disabled": st_dis,
			"accent": cfg["accent"],
			"text": cfg["text"],
		}

	# Clean flat fallback when running outside assets dir
	var base_bg: Color = cfg["bg"]
	var st_f := StyleBoxFlat.new()
	st_f.bg_color = base_bg
	st_f.border_color = COL_INK
	st_f.border_width_left = 2
	st_f.border_width_right = 2
	st_f.border_width_top = 2
	st_f.border_width_bottom = 4
	st_f.set_corner_radius_all(radius)
	st_f.content_margin_left = pad_h
	st_f.content_margin_right = pad_h
	st_f.content_margin_top = pad_v
	st_f.content_margin_bottom = pad_v

	var st_fh := st_f.duplicate() as StyleBoxFlat
	st_fh.bg_color = base_bg.lightened(0.12)
	var st_fp := st_f.duplicate() as StyleBoxFlat
	st_fp.bg_color = base_bg.darkened(0.14)
	st_fp.border_width_top = 4
	st_fp.border_width_bottom = 2
	var st_fd := st_f.duplicate() as StyleBoxFlat
	st_fd.bg_color = Color(0.35, 0.30, 0.27, 0.60)
	return {"normal": st_f, "hover": st_fh, "pressed": st_fp, "disabled": st_fd, "accent": cfg["accent"], "text": cfg["text"]}


static func style_button(btn: BaseButton, variant: String = "bronze", icon_id: String = "", font_size: int = 14, pad_h: int = 16, pad_v: int = 7) -> BaseButton:
	if btn == null:
		return btn
	btn.focus_mode = Control.FOCUS_NONE
	var styles := make_button_style_set(variant, pad_h, pad_v)
	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("disabled", styles["disabled"])
	btn.add_theme_font_size_override("font_size", font_size)
	var tcol: Color = styles.get("text", COL_TEXT_CREAM)
	btn.add_theme_color_override("font_color", tcol)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.92, 1.0) if tcol == COL_TEXT_CREAM else COL_INK)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD_BRIGHT if tcol == COL_TEXT_CREAM else COL_INK)
	btn.add_theme_color_override("font_disabled_color", Color(0.66, 0.60, 0.54, 0.72))
	if tcol == COL_TEXT_CREAM:
		btn.add_theme_color_override("font_outline_color", COL_INK)
		btn.add_theme_constant_override("outline_size", 3)
	else:
		btn.add_theme_constant_override("outline_size", 0)
	if not icon_id.is_empty() and btn is Button:
		var sys_tex := get_system_icon(icon_id)
		if sys_tex != null:
			(btn as Button).icon = _resize_icon_tex(sys_tex, maxi(18, font_size + 6), icon_id)
		else:
			(btn as Button).icon = get_icon_texture(icon_id, maxi(16, font_size + 2))
		(btn as Button).add_theme_constant_override("h_separation", 6)
	attach_tactile_feedback(btn, styles["accent"], false)
	return btn


static func make_close_x_button(size_px: float = 40.0) -> Button:
	## Iconic coral-red square `[X]` button right from `image copy 11.png`!
	var btn := Button.new()
	btn.name = "CloseXButton"
	btn.text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(size_px, size_px)
	var tex := get_ui_texture("btn_close")
	if tex != null:
		var sn := StyleBoxTexture.new()
		sn.texture = tex
		var sh := sn.duplicate() as StyleBoxTexture
		sh.modulate_color = Color(1.12, 1.08, 1.04, 1.0)
		var sp := sn.duplicate() as StyleBoxTexture
		sp.modulate_color = Color(0.84, 0.78, 0.74, 1.0)
		btn.add_theme_stylebox_override("normal", sn)
		btn.add_theme_stylebox_override("hover", sh)
		btn.add_theme_stylebox_override("pressed", sp)
		btn.add_theme_stylebox_override("disabled", sp)
	else:
		btn.text = "X"
		style_button(btn, "crimson", "", 16, 8, 4)
	attach_tactile_feedback(btn, Color(1.0, 0.78, 0.68, 1.0), false)
	return btn


static func _resize_icon_tex(src: Texture2D, size_px: int, key_prefix: String) -> ImageTexture:
	var k := "sys_%s_%d" % [key_prefix, size_px]
	if _icon_cache.has(k):
		return _icon_cache[k] as ImageTexture
	var img := src.get_image()
	if img == null:
		return null
	var copy := img.duplicate() as Image
	copy.resize(size_px, size_px, Image.INTERPOLATE_LANCZOS)
	var out := ImageTexture.create_from_image(copy)
	_icon_cache[k] = out
	return out


static func attach_tactile_feedback(btn: BaseButton, accent: Color = COL_HONEY_GOLD, show_diamonds: bool = false) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	if bool(btn.get_meta(&"rpg_tactile_bound", false)):
		return
	btn.set_meta(&"rpg_tactile_bound", true)
	btn.clip_contents = false

	var fx := ButtonFxOverlay.new(accent, show_diamonds)
	btn.add_child(fx)
	btn.set_meta(&"rpg_fx_overlay", fx)

	var sync_pivot := func() -> void:
		if is_instance_valid(btn):
			btn.pivot_offset = btn.size * 0.5

	btn.resized.connect(sync_pivot)
	sync_pivot.call()

	btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		sync_pivot.call()
		fx.set_hover_state(true)
		_tween_button_visual(btn, Vector2(1.035, 1.035), Color(1.07, 1.05, 1.00, 1.0), 0.08, Tween.TRANS_QUAD)
	)
	btn.mouse_exited.connect(func() -> void:
		if not is_instance_valid(btn):
			return
		sync_pivot.call()
		fx.set_hover_state(false)
		fx.set_pressed_state(false)
		_tween_button_visual(btn, Vector2.ONE, Color.WHITE, 0.11, Tween.TRANS_QUAD)
	)
	btn.button_down.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		sync_pivot.call()
		fx.set_pressed_state(true)
		_tween_button_visual(btn, Vector2(0.93, 0.90), Color(1.16, 1.08, 0.94, 1.0), 0.05, Tween.TRANS_QUAD)
	)
	btn.button_up.connect(func() -> void:
		if not is_instance_valid(btn):
			return
		sync_pivot.call()
		fx.set_pressed_state(false)
		var target_sc := Vector2(1.035, 1.035) if btn.is_hovered() and not btn.disabled else Vector2.ONE
		var target_col := Color(1.05, 1.03, 0.99, 1.0) if btn.is_hovered() and not btn.disabled else Color.WHITE
		_tween_button_visual(btn, target_sc, target_col, 0.16, Tween.TRANS_BACK)
	)
	btn.pressed.connect(func() -> void:
		if not is_instance_valid(btn):
			return
		sync_pivot.call()
		fx.trigger_ripple()
		btn.set_meta(&"rpg_last_press_msec", Time.get_ticks_msec())
	)


static func _tween_button_visual(btn: BaseButton, target_scale: Vector2, target_mod: Color, dur_s: float, trans: int) -> void:
	if not is_instance_valid(btn) or not btn.is_inside_tree():
		return
	var prev: Variant = btn.get_meta(&"rpg_tween", null)
	if prev is Tween and is_instance_valid(prev):
		(prev as Tween).kill()
	var tw := btn.create_tween()
	tw.set_parallel(true)
	tw.tween_property(btn, "scale", target_scale, dur_s).set_trans(trans).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "modulate", target_mod, dur_s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	btn.set_meta(&"rpg_tween", tw)


static func draw_ornate_frame(canvas: CanvasItem, rect: Rect2, fill_col: Color = COL_PARCHMENT, border_col: Color = COL_INK, inner_col: Color = COL_PARCHMENT_DARK) -> void:
	## Hand-drawn Parchment & Ink Adventure card frame (`image copy 11.png` style).
	if fill_col.a > 0.01:
		canvas.draw_rect(rect, fill_col, true)
	canvas.draw_rect(rect, border_col, false, 2.5)
	if rect.size.x > 16.0 and rect.size.y > 16.0:
		canvas.draw_rect(rect.grow(-4.0), Color(inner_col.r, inner_col.g, inner_col.b, 0.65), false, 1.2)
	# Small timber nail studs in corners
	var nr := 2.4
	for cp in [
		rect.position + Vector2(8.0, 8.0),
		Vector2(rect.end.x - 8.0, rect.position.y + 8.0),
		rect.end - Vector2(8.0, 8.0),
		Vector2(rect.position.x + 8.0, rect.end.y - 8.0),
	]:
		canvas.draw_circle(cp, nr + 0.9, COL_INK)
		canvas.draw_circle(cp, nr, COL_PARCHMENT_MID)


static func draw_ribbon_banner(canvas: CanvasItem, font: Font, rect: Rect2, title: String, style: String = "red", font_size: int = 16) -> void:
	## Draws real Parchment & Timber cloth/wood ribbon banner (`image copy 11.png` concept).
	var part := "btn_red"
	var text_col := COL_TEXT_CREAM
	match style:
		"wood", "parchment":
			part = "panel_wood"
			text_col = COL_TEXT_CREAM
		"teal", "indigo":
			part = "btn_teal"
			text_col = COL_TEXT_CREAM
		"gold":
			part = "btn_gold"
			text_col = COL_TEXT_INK
		"olive", "emerald":
			part = "btn_olive"
			text_col = COL_TEXT_CREAM
		_:
			part = "btn_red"
			text_col = COL_TEXT_CREAM

	var tex := get_ui_texture(part)
	if tex != null:
		var draw_r := Rect2(rect.position - Vector2(12.0, 4.0), rect.size + Vector2(24.0, 8.0))
		canvas.draw_texture_rect(tex, draw_r, false)
	else:
		canvas.draw_rect(rect, COL_CORAL_RED if part == "btn_red" else COL_WOOD_MID, true)
		canvas.draw_rect(rect, COL_INK, false, 2.5)

	if font != null and not title.is_empty():
		var ty := rect.position.y + rect.size.y * 0.68
		if text_col == COL_TEXT_CREAM:
			canvas.draw_string_outline(font, Vector2(rect.position.x, ty), title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, 4, COL_INK)
		canvas.draw_string(font, Vector2(rect.position.x, ty), title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, text_col)


static func draw_wax_seal(canvas: CanvasItem, center: Vector2, size_px: float = 42.0) -> void:
	var tex := get_ui_texture("wax_seal")
	if tex != null:
		canvas.draw_texture_rect(tex, Rect2(center - Vector2(size_px, size_px) * 0.5, Vector2(size_px, size_px)), false)
	else:
		canvas.draw_circle(center, size_px * 0.45, COL_WAX_RED)
		canvas.draw_arc(center, size_px * 0.45, 0.0, TAU, 24, COL_INK, 2.2, true)


static func draw_hex_badge(canvas: CanvasItem, center: Vector2, size_px: float = 54.0, fill_col: Color = COL_SLOT_BG) -> void:
	canvas.draw_circle(center, size_px * 0.39, fill_col)
	var tex := get_ui_texture("hex_badge")
	if tex != null:
		var h := size_px * (198.0 / 224.0)
		canvas.draw_texture_rect(tex, Rect2(center - Vector2(size_px, h) * 0.5, Vector2(size_px, h)), false)
	else:
		canvas.draw_arc(center, size_px * 0.42, 0.0, TAU, 6, COL_HONEY_GOLD, 3.0, true)


static func draw_gold_medallion(canvas: CanvasItem, center: Vector2, radius: float, fill_col: Color = COL_SLOT_BG) -> void:
	## Draws wooden-gold adventure medallion (keeps method name for compatibility).
	draw_hex_badge(canvas, center, radius * 2.15, fill_col)


static func get_icon_texture(icon_id: String, size_px: int = 20) -> ImageTexture:
	## Maps UI action icons to the canonical `image copy 12.png` system icons when available.
	var sys_alias := {
		"scroll": "checkin",
		"swords": "skills",
		"trophy": "leaderboard",
		"eye": "map",
		"bracket": "leaderboard",
		"flag": "events",
		"shield": "guild",
		"swap": "map",
		"warn": "debugging",
	}
	var mapped := str(sys_alias.get(icon_id, icon_id))
	var sys_tex := get_system_icon(mapped)
	if sys_tex != null:
		var resized := _resize_icon_tex(sys_tex, size_px, mapped)
		if resized != null:
			return resized
	var key := "px_%s_%d" % [icon_id, size_px]
	if _icon_cache.has(key):
		return _icon_cache[key] as ImageTexture
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cream := COL_TEXT_CREAM
	var dark := COL_INK
	for i in range(3, 13):
		if icon_id == "close":
			img.set_pixel(i, i, cream)
			img.set_pixel(15 - i, i, cream)
			img.set_pixel(i, mini(15, i + 1), cream)
			img.set_pixel(15 - i, mini(15, i + 1), cream)
		else:
			img.set_pixel(i, 7, cream)
			img.set_pixel(i, 8, dark)
	if size_px != 16:
		img.resize(size_px, size_px, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex


static func draw_rpg_vector_icon(canvas: CanvasItem, icon_id: String, center: Vector2, r: float = 24.0) -> void:
	## Draws canonical `image copy 12.png` painted system icon centered at `center`.
	var mapped := "open_menu" if icon_id == "menu" else icon_id
	var tex := get_system_icon(mapped)
	if tex != null:
		var d := r * 2.0
		canvas.draw_texture_rect(tex, Rect2(center - Vector2(d, d) * 0.5, Vector2(d, d)), false)
		return
	canvas.draw_circle(center, r * 0.6, COL_HONEY_GOLD)
	canvas.draw_arc(center, r * 0.6, 0.0, TAU, 16, COL_INK, 2.0, true)
