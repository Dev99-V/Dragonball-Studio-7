class_name AmbientFireLayer
extends Node2D
## Smooth 60FPS Volumetric Additive Shader Fire, Floating Soft Embers, and Post-Explosion
## Blast-Zone Crater Aftermath Layer (GL Compatibility / WebGL2 / Mobile 1-Draw-Call safe).
## Replaces flat cutout fire stickers with continuous domain-warped FBM turbulent flames,
## warm concrete light-bleed, molten crater scorch fissures, and soft bokeh embers.

const FIRE_SHADER := preload("res://scenes/runtime/AmbientFireShader.gdshader")

var _white_tex: Texture2D = null
var _fire_mat: ShaderMaterial = null
var _emitters: Array[Dictionary] = []
var _blast_zones: Array[Dictionary] = []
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
	if _fire_mat == null:
		_fire_mat = ShaderMaterial.new()
		_fire_mat.shader = FIRE_SHADER
		_fire_mat.set_shader_parameter(&"u_time", 0.0)
	if material != _fire_mat:
		material = _fire_mat


func configure(cfg: Dictionary, _tex: Texture2D = null) -> void:
	_ensure_shader_resources()
	_emitters.clear()
	_blast_zones.clear()
	_elapsed_s = 0.0
	_active = false
	if cfg.is_empty() or not bool(cfg.get("enabled", false)):
		visible = false
		queue_redraw()
		return

	z_index = int(cfg.get("z_index", -11))

	var raw_emitters: Variant = cfg.get("emitters", [])
	if raw_emitters is Array:
		for raw_em in (raw_emitters as Array):
			if not (raw_em is Dictionary):
				continue
			var em := raw_em as Dictionary
			var pos_v: Variant = em.get("pos", [0.0, 0.0])
			var pos := Vector2(float(pos_v[0]), float(pos_v[1])) if (pos_v is Array and (pos_v as Array).size() >= 2) else Vector2.ZERO
			var sc := clampf(float(em.get("scale", 1.0)), 0.25, 3.5)
			var base_w := clampf(float(em.get("width_px", 150.0 * sc)), 36.0, 520.0)
			var base_h := clampf(float(em.get("height_px", 190.0 * sc)), 44.0, 520.0)
			_emitters.append({
				"id": str(em.get("id", "fire_%d" % _emitters.size())),
				"pos": pos,
				"width_px": base_w,
				"height_px": base_h,
				"intensity": clampf(float(em.get("intensity", 0.92)), 0.25, 1.0),
				"max_alpha": clampf(float(em.get("max_alpha", 0.90)), 0.15, 1.0),
				"phase": clampf(float(em.get("phase", float(_emitters.size()) * 0.071)), 0.0, 0.999),
				"ember_count": clampi(int(em.get("ember_count", 6)), 0, 16),
				"ember_rise_px": clampf(float(em.get("ember_rise_px", 155.0)), 32.0, 320.0),
				"wind_x_px": float(em.get("wind_x_px", 24.0)),
			})

	var raw_zones: Variant = cfg.get("blast_zones", [])
	if raw_zones is Array:
		for raw_z in (raw_zones as Array):
			if not (raw_z is Dictionary):
				continue
			var bz := raw_z as Dictionary
			var pos_v: Variant = bz.get("pos", [0.0, 0.0])
			var pos := Vector2(float(pos_v[0]), float(pos_v[1])) if (pos_v is Array and (pos_v as Array).size() >= 2) else Vector2.ZERO
			_blast_zones.append({
				"id": str(bz.get("id", "blast_%d" % _blast_zones.size())),
				"pos": pos,
				"radius_x": maxf(36.0, float(bz.get("radius_x", 180.0))),
				"radius_y": maxf(24.0, float(bz.get("radius_y", 72.0))),
				"pulse_hz": clampf(float(bz.get("pulse_hz", 1.25)), 0.25, 6.0),
				"flare_cycle_s": maxf(1.4, float(bz.get("flare_cycle_s", 3.4))),
				"flare_burst_s": clampf(float(bz.get("flare_burst_s", 0.72)), 0.20, 2.0),
				"spark_count": clampi(int(bz.get("spark_count", 14)), 0, 28),
				"phase": clampf(float(bz.get("phase", 0.1)), 0.0, 0.999),
				"intensity": clampf(float(bz.get("intensity", 0.88)), 0.20, 1.0),
			})

	_active = (not _emitters.is_empty()) or (not _blast_zones.is_empty())
	visible = _active
	if _fire_mat != null:
		_fire_mat.set_shader_parameter(&"u_time", _elapsed_s)
	queue_redraw()


func clear_fire() -> void:
	_emitters.clear()
	_blast_zones.clear()
	_elapsed_s = 0.0
	_active = false
	visible = false
	queue_redraw()


func step(delta: float) -> void:
	if not _active:
		return
	_elapsed_s += maxf(0.0, delta)
	if _fire_mat != null:
		_fire_mat.set_shader_parameter(&"u_time", _elapsed_s)
	queue_redraw()


func _eval_blast_zone(bz: Dictionary) -> Dictionary:
	var ph: float = bz["phase"]
	var pulse_hz: float = bz["pulse_hz"]
	var glow_wave := 0.5 + 0.5 * sin((_elapsed_s * pulse_hz + ph) * TAU)
	var glow_alpha := (0.58 + 0.32 * glow_wave) * float(bz["intensity"])
	var cyc: float = bz["flare_cycle_s"]
	var burst: float = minf(float(bz["flare_burst_s"]), cyc * 0.72)
	var t_in := fposmod(_elapsed_s + ph * cyc, cyc)
	var flare_visible := false
	var flare_alpha := 0.0
	var flare_scale_k := 1.0
	var flare_offset_x := 0.0
	if t_in <= burst:
		var u := t_in / maxf(0.01, burst)
		var env := sin(u * PI)
		flare_alpha = clampf(env * float(bz["intensity"]) * 0.86, 0.0, 1.0)
		flare_scale_k = 0.72 + 0.42 * sin(u * PI * 0.85)
		var cycle_idx := int(floor((_elapsed_s + ph * cyc) / cyc))
		var hash_u := fposmod(sin(float(cycle_idx) * 12.9898 + ph * 78.233) * 43758.5453, 1.0)
		flare_offset_x = (hash_u - 0.5) * float(bz["radius_x"]) * 0.72
		flare_visible = flare_alpha > 0.05
	return {
		"glow_alpha": glow_alpha,
		"flare_visible": flare_visible,
		"flare_alpha": flare_alpha,
		"flare_scale_k": flare_scale_k,
		"flare_offset_x": flare_offset_x,
	}


func get_active_fire_states() -> Dictionary:
	var em_out: Array[Dictionary] = []
	for em in _emitters:
		var ph: float = em["phase"]
		var breathe := 1.0 + 0.08 * sin((_elapsed_s * 3.1 + ph) * TAU)
		em_out.append({
			"id": str(em["id"]),
			"pos": em["pos"],
			"width_px": float(em["width_px"]),
			"height_px": float(em["height_px"]),
			"alpha": float(em["max_alpha"]),
			"scale_y": breathe,
		})
	var bz_out: Array[Dictionary] = []
	for bz in _blast_zones:
		var ev := _eval_blast_zone(bz)
		bz_out.append({
			"id": str(bz["id"]),
			"pos": bz["pos"],
			"radius_x": float(bz["radius_x"]),
			"glow_alpha": float(ev["glow_alpha"]),
			"flare_visible": bool(ev["flare_visible"]),
			"flare_alpha": float(ev["flare_alpha"]),
		})
	return {
		"active": _active,
		"shader_mode": "volumetric_additive_fbm",
		"emitter_count": _emitters.size(),
		"blast_zone_count": _blast_zones.size(),
		"emitters": em_out,
		"blast_zones": bz_out,
	}


func _get_camera_cull_range_x() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var cam := vp.get_camera_2d()
	if cam == null:
		return Vector2(-1e9, 1e9)
	var half_w := (vp.get_visible_rect().size.x * 0.5) / maxf(0.1, cam.zoom.x) + 380.0
	var cx := cam.get_screen_center_position().x
	return Vector2(cx - half_w, cx + half_w)


func _draw() -> void:
	if not _active or _white_tex == null:
		return
	var cull_x := _get_camera_cull_range_x()

	# 1. Deep Blast-Zone Crater Aftermath (smooth molten scorch veins + rising thermal haze + soft sparks + residual flare)
	for bz in _blast_zones:
		var pos: Vector2 = bz["pos"]
		var rx: float = bz["radius_x"]
		if (pos.x + rx) < cull_x.x or (pos.x - rx) > cull_x.y:
			continue
		var ry: float = bz["radius_y"]
		var ev := _eval_blast_zone(bz)
		var ph: float = bz["phase"]
		var ga := clampf(float(ev["glow_alpha"]), 0.0, 1.0)
		var inten := clampf(float(bz["intensity"]), 0.0, 1.0)

		# Molten scorch & thermal haze quad (shader Mode 1: g = 0.62)
		var zrect := Rect2(pos.x - rx * 1.15, pos.y - ry * 1.55, rx * 2.30, ry * 2.30)
		draw_texture_rect(_white_tex, zrect, false, Color(ph, 0.62, inten, ga))

		# Periodic soft low-hugging residual scorch flame surge erupting smoothly inside the crater floor (shader Mode 0)
		if bool(ev["flare_visible"]):
			var fsc: float = ev["flare_scale_k"]
			var fa: float = ev["flare_alpha"]
			var fx := pos.x + float(ev["flare_offset_x"])
			var fw := 152.0 * fsc
			var fh := 74.0 * fsc
			var frect := Rect2(fx - fw * 0.5, pos.y - fh * 0.72, fw, fh)
			draw_texture_rect(_white_tex, frect, false, Color(fposmod(ph + 0.37, 1.0), 0.24, inten, fa * 0.72))

		# Soft bokeh ember sparks drifting up out of the blast crater (shader Mode 2: g = 0.92)
		var scount: int = bz["spark_count"]
		for si in range(scount):
			var seed_f := float(si) * 1.61803 + ph * 11.3
			var dur := 1.75 + fposmod(seed_f * 0.73, 1.65)
			var u := fposmod(_elapsed_s / dur + fposmod(seed_f * 0.37, 1.0), 1.0)
			var base_dx := (fposmod(seed_f * 2.91, 1.0) - 0.5) * rx * 1.48
			var sway := sin((_elapsed_s * 1.6 + seed_f) * TAU) * (8.0 + 14.0 * u)
			var sp_x := pos.x + base_dx + sway + 18.0 * u
			var sp_y := pos.y - (10.0 + 165.0 * (1.0 - pow(1.0 - u, 1.35)))
			var sp_a := (1.0 - u) * minf(1.0, u * 5.0) * 0.90
			if sp_a <= 0.03:
				continue
			var sz := 11.0 if (si % 3 == 0) else 7.5
			draw_texture_rect(
				_white_tex,
				Rect2(sp_x - sz * 0.5, sp_y - sz * 0.5, sz, sz),
				false,
				Color(fposmod(seed_f, 1.0), 0.92, 0.95, sp_a)
			)

	# 2. Volumetric 60FPS Turbulent Fires (zero hard edges!) + Soft Rising Embers
	for em in _emitters:
		var pos: Vector2 = em["pos"]
		var w: float = em["width_px"]
		if (pos.x + w) < cull_x.x or (pos.x - w) > cull_x.y:
			continue
		var h: float = em["height_px"]
		var ph: float = em["phase"]
		var inten: float = em["intensity"]
		var ma: float = em["max_alpha"]

		# Subtle organic breathing of fire footprint
		var breathe_w := w * (1.0 + 0.04 * cos((_elapsed_s * 2.1 + ph) * TAU))
		var breathe_h := h * (1.0 + 0.07 * sin((_elapsed_s * 2.9 + ph * 1.7) * TAU))
		# Anchored at bottom-center with soft glow padding below fuel bed (y + 14% h)
		var frect := Rect2(pos.x - breathe_w * 0.5, pos.y - breathe_h * 0.86, breathe_w, breathe_h)
		draw_texture_rect(_white_tex, frect, false, Color(ph, 0.22, inten, ma))

		# Soft glowing bokeh embers rising lazily from the fire into the dusk sky
		var ecount: int = em["ember_count"]
		var erise: float = em["ember_rise_px"]
		var wind_x: float = em["wind_x_px"]
		for ei in range(ecount):
			var eseed := float(ei) * 2.17 + ph * 17.3
			var edur := 1.45 + fposmod(eseed * 0.53, 1.35)
			var eu := fposmod(_elapsed_s / edur + fposmod(eseed * 0.41, 1.0), 1.0)
			var start_dx := (fposmod(eseed * 1.93, 1.0) - 0.5) * w * 0.46
			var esway := sin((_elapsed_s * 1.9 + eseed) * TAU) * (6.0 + 11.0 * eu)
			var ex := pos.x + start_dx + wind_x * eu + esway
			var ey := pos.y - h * 0.22 - erise * eu
			var ea := (1.0 - eu) * minf(1.0, eu * 5.0) * ma * 0.92
			if ea <= 0.03:
				continue
			var esz := 10.0 if (ei % 2 == 0) else 6.5
			draw_texture_rect(
				_white_tex,
				Rect2(ex - esz * 0.5, ey - esz * 0.5, esz, esz),
				false,
				Color(fposmod(eseed, 1.0), 0.92, 0.96, ea)
			)
