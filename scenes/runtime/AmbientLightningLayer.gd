class_name AmbientLightningLayer
extends Node2D
## Eerie 60FPS Volumetric Dark-Cloud Storm Lightning Layer (GL Compatibility / WebGL2 / Mobile).
## Renders deep in-cloud sheet illumination and forked intra-cloud spider-web lightning veins
## inside upper dark storm clouds in 1 batched additive Draw Call.

const LIGHTNING_SHADER := preload("res://scenes/runtime/AmbientLightningShader.gdshader")

var _white_tex: Texture2D = null
var _mat: ShaderMaterial = null
var _cells: Array[Dictionary] = []
var _elapsed_s: float = 0.0
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ensure_shader_resources()


func _ensure_shader_resources() -> void:
	if _white_tex == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = LIGHTNING_SHADER
		_mat.set_shader_parameter(&"u_time", 0.0)
	if material != _mat:
		material = _mat


func configure(cfg: Dictionary) -> void:
	_ensure_shader_resources()
	_cells.clear()
	_elapsed_s = 0.0
	_active = false
	if cfg.is_empty() or not bool(cfg.get("enabled", false)):
		visible = false
		queue_redraw()
		return

	z_index = int(cfg.get("z_index", -18))

	var raw_cells: Variant = cfg.get("cells", [])
	if raw_cells is Array:
		for raw_c in (raw_cells as Array):
			if not (raw_c is Dictionary):
				continue
			var c := raw_c as Dictionary
			var pos_v: Variant = c.get("pos", [0.0, 0.0])
			var pos := Vector2(float(pos_v[0]), float(pos_v[1])) if (pos_v is Array and (pos_v as Array).size() >= 2) else Vector2.ZERO
			_cells.append({
				"id": str(c.get("id", "storm_%d" % _cells.size())),
				"pos": pos,
				"width_px": clampf(float(c.get("width_px", 760.0)), 220.0, 1600.0),
				"height_px": clampf(float(c.get("height_px", 320.0)), 120.0, 720.0),
				"period_s": clampf(float(c.get("period_s", 5.2)), 1.8, 16.0),
				"phase": clampf(float(c.get("phase", float(_cells.size()) * 0.17)), 0.0, 0.999),
				"intensity": clampf(float(c.get("intensity", 0.92)), 0.25, 1.0),
				"bolt_enabled": bool(c.get("bolt_enabled", true)),
			})

	_active = not _cells.is_empty()
	visible = _active
	if _mat != null:
		_mat.set_shader_parameter(&"u_time", _elapsed_s)
	queue_redraw()


func clear_lightning() -> void:
	_cells.clear()
	_elapsed_s = 0.0
	_active = false
	visible = false
	queue_redraw()


func step(delta: float) -> void:
	if not _active:
		return
	_elapsed_s += maxf(0.0, delta)
	if _mat != null:
		_mat.set_shader_parameter(&"u_time", _elapsed_s)
	queue_redraw()


func _eval_cell(c: Dictionary) -> Dictionary:
	var period_s: float = c["period_s"]
	var phase: float = c["phase"]
	var shifted := _elapsed_s + phase * period_s
	var cycle_idx := int(floor(shifted / period_s))
	var t_in := fposmod(shifted, period_s)

	# Realistic eerie storm double/triple-flicker strike envelope (~1.05s burst per cycle):
	#   0.00..0.11s: sharp ignition & primary flash hold 0 -> 1.0
	#   0.11..0.19s: sudden dip 1.0 -> 0.28
	#   0.19..0.34s: secondary strike surge -> 0.92
	#   0.34..0.48s: eerie shutter dip 0.22 -> tertiary flicker 0.48
	#   0.48..1.05s: haunting bruised-violet in-cloud afterglow decay -> 0.0
	var glow_env := 0.0
	var bolt_env := 0.0
	if t_in < 1.05:
		if t_in < 0.04:
			var u := t_in / 0.04
			glow_env = u
			bolt_env = pow(u, 0.6)
		elif t_in < 0.11:
			var u := (t_in - 0.04) / 0.07
			glow_env = lerpf(1.0, 0.88, u)
			bolt_env = lerpf(1.0, 0.90, u)
		elif t_in < 0.19:
			var u := (t_in - 0.11) / 0.08
			glow_env = lerpf(0.88, 0.28, u)
			bolt_env = lerpf(0.90, 0.14, u)
		elif t_in < 0.34:
			var u := (t_in - 0.19) / 0.15
			var peak := sin(u * PI)
			glow_env = 0.28 + 0.66 * peak
			bolt_env = 0.12 + 0.86 * peak
		elif t_in < 0.48:
			var u := (t_in - 0.34) / 0.14
			var pulse := sin(u * PI)
			glow_env = 0.22 + 0.30 * pulse
			bolt_env = 0.42 * pulse
		else:
			var u := (t_in - 0.48) / 0.57
			glow_env = 0.28 * pow(1.0 - u, 1.75)
			bolt_env = 0.0

	var strike_seed := fposmod(sin(float(cycle_idx) * 19.317 + phase * 91.73) * 43758.5453, 1.0)
	var jitter_x := (fposmod(strike_seed * 7.13 + 0.27, 1.0) - 0.5) * float(c["width_px"]) * 0.28
	var jitter_y := (fposmod(strike_seed * 13.71 + 0.11, 1.0) - 0.5) * float(c["height_px"]) * 0.16
	return {
		"glow_env": clampf(glow_env, 0.0, 1.0),
		"bolt_env": clampf(bolt_env, 0.0, 1.0),
		"strike_seed": strike_seed,
		"jitter_x": jitter_x,
		"jitter_y": jitter_y,
		"cycle_idx": cycle_idx,
	}


func get_active_lightning_states() -> Dictionary:
	var out: Array[Dictionary] = []
	var flashing := 0
	for c in _cells:
		var ev := _eval_cell(c)
		var ge: float = ev["glow_env"]
		var be: float = ev["bolt_env"]
		if ge > 0.05:
			flashing += 1
		out.append({
			"id": str(c["id"]),
			"pos": c["pos"],
			"glow_env": ge,
			"bolt_env": be,
			"cycle_idx": int(ev["cycle_idx"]),
		})
	return {
		"active": _active,
		"shader_mode": "volumetric_cloud_lightning",
		"cell_count": _cells.size(),
		"active_flash_count": flashing,
		"elapsed_s": _elapsed_s,
		"cells": out,
	}


func _get_camera_cull_range_x() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var cam := vp.get_camera_2d()
	if cam == null:
		return Vector2(-1e9, 1e9)
	var half_w := (vp.get_visible_rect().size.x * 0.5) / maxf(0.1, cam.zoom.x) + 640.0
	var cx := cam.get_screen_center_position().x
	return Vector2(cx - half_w, cx + half_w)


func _draw() -> void:
	if not _active or _white_tex == null:
		return
	var cull_x := _get_camera_cull_range_x()
	for c in _cells:
		var pos: Vector2 = c["pos"]
		var w: float = c["width_px"]
		if (pos.x + w * 0.7) < cull_x.x or (pos.x - w * 0.7) > cull_x.y:
			continue
		var ev := _eval_cell(c)
		var ge: float = ev["glow_env"]
		if ge <= 0.008:
			continue
		var h: float = c["height_px"]
		var inten: float = c["intensity"]
		var seed_v: float = ev["strike_seed"]
		var cx := pos.x + float(ev["jitter_x"])
		var cy := pos.y + float(ev["jitter_y"])

		# 1. Wide eerie in-cloud sheet glow illuminating dark storm crevices (Mode 0: g = 0.20)
		var glow_rect := Rect2(cx - w * 0.5, cy - h * 0.5, w, h)
		draw_texture_rect(_white_tex, glow_rect, false, Color(seed_v, 0.20, inten * 0.92, ge * 0.88))

		# 2. Secondary broader upper-cloud atmospheric rim bleed during strong strikes
		if ge > 0.25:
			var rim_w := w * 1.48
			var rim_h := h * 1.24
			var rim_rect := Rect2(cx - rim_w * 0.5, cy - rim_h * 0.46, rim_w, rim_h)
			draw_texture_rect(_white_tex, rim_rect, false, Color(fposmod(seed_v + 0.37, 1.0), 0.20, inten * 0.42, ge * 0.34))

		# 3. Forked spider-web intra-cloud lightning bolt crackling inside the storm bank (Mode 1: g = 0.82)
		var be: float = ev["bolt_env"]
		if bool(c["bolt_enabled"]) and be > 0.04:
			var bw := w * 0.62
			var bh := h * 0.76
			var bolt_rect := Rect2(cx - bw * 0.5, cy - bh * 0.48, bw, bh)
			draw_texture_rect(_white_tex, bolt_rect, false, Color(seed_v, 0.82, inten, be))
