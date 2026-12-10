class_name AmbientSmokeLayer
extends Node2D
## Ultra-lightweight 1-Draw-Call ambient rising sewer smoke / toxic fume layer
## (e.g. Sau lưng thành phố manholes & storm drain grates, future polluted river junkyard).
## Renders deterministic rising, gently swaying, expanding & fading Nearest pixel-art smoke
## plumes from a single PNG atlas with camera frustum culling (<0.05 ms CPU, mobile 60FPS safe).

var _atlas_tex: Texture2D = null
var _sprites: Dictionary = {}
var _plumes: Array[Dictionary] = []
var _elapsed_s: float = 0.0
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(cfg: Dictionary, tex: Texture2D) -> void:
	_atlas_tex = tex
	_sprites.clear()
	_plumes.clear()
	_elapsed_s = 0.0
	_active = false
	if cfg.is_empty() or _atlas_tex == null:
		visible = false
		queue_redraw()
		return

	z_index = int(cfg.get("z_index", -10))
	var raw_sprites: Variant = cfg.get("sprites", {})
	if raw_sprites is Dictionary:
		for sid in (raw_sprites as Dictionary).keys():
			var rv: Variant = (raw_sprites as Dictionary)[sid]
			if rv is Array and (rv as Array).size() >= 4:
				_sprites[str(sid)] = Rect2(
					float(rv[0]),
					float(rv[1]),
					float(rv[2]),
					float(rv[3])
				)

	var raw_plumes: Variant = cfg.get("plumes", [])
	if raw_plumes is Array:
		for item in (raw_plumes as Array):
			if not (item is Dictionary):
				continue
			var pd := item as Dictionary
			var sid := str(pd.get("sprite_id", "")).strip_edges()
			if not _sprites.has(sid):
				continue
			var orig_arr: Array = pd.get("origin_pos", [0.0, 0.0])
			if orig_arr.size() < 2:
				continue
			_plumes.append({
				"id": str(pd.get("id", "plume_%d" % _plumes.size())),
				"sprite_id": sid,
				"region": _sprites[sid],
				"origin_pos": Vector2(float(orig_arr[0]), float(orig_arr[1])),
				"rise_height_px": maxf(16.0, float(pd.get("rise_height_px", 150.0))),
				"drift_x_px": float(pd.get("drift_x_px", 14.0)),
				"duration_s": maxf(0.8, float(pd.get("duration_s", 3.6))),
				"phase": clampf(float(pd.get("phase", 0.0)), 0.0, 0.9999),
				"scale_start": clampf(float(pd.get("scale_start", 0.45)), 0.15, 3.0),
				"scale_end": clampf(float(pd.get("scale_end", 1.15)), 0.2, 4.0),
				"sway_amp_px": float(pd.get("sway_amp_px", 10.0)),
				"sway_freq_hz": float(pd.get("sway_freq_hz", 0.55)),
				"fade_in_frac": clampf(float(pd.get("fade_in_frac", 0.16)), 0.02, 0.45),
				"fade_out_frac": clampf(float(pd.get("fade_out_frac", 0.34)), 0.05, 0.65),
				"max_alpha": clampf(float(pd.get("max_alpha", 0.78)), 0.08, 1.0),
				"flip_x": bool(pd.get("flip_x", false)),
			})

	_active = not _plumes.is_empty()
	visible = _active
	queue_redraw()


func clear_smoke() -> void:
	_atlas_tex = null
	_sprites.clear()
	_plumes.clear()
	_elapsed_s = 0.0
	_active = false
	visible = false
	queue_redraw()


func step(delta: float) -> void:
	if not _active:
		return
	_elapsed_s += maxf(0.0, delta)
	queue_redraw()


static func _smoothstep01(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _eval_plume(p: Dictionary) -> Dictionary:
	var dur: float = p["duration_s"]
	var phase: float = p["phase"]
	var u := fposmod(phase + _elapsed_s / dur, 1.0)
	var rise_u := 1.0 - pow(1.0 - u, 1.32)
	var orig: Vector2 = p["origin_pos"]
	var sway_amp: float = p["sway_amp_px"]
	var sway_freq: float = p["sway_freq_hz"]
	var sway_x := sin((_elapsed_s * sway_freq + phase * 4.7) * TAU) * sway_amp * (0.30 + 0.70 * u)
	var pos := Vector2(
		orig.x + float(p["drift_x_px"]) * u + sway_x,
		orig.y - float(p["rise_height_px"]) * rise_u
	)
	var sc := lerpf(float(p["scale_start"]), float(p["scale_end"]), u)
	var fi: float = p["fade_in_frac"]
	var fo: float = p["fade_out_frac"]
	var alpha_k := 1.0
	if u < fi:
		alpha_k = _smoothstep01(u / fi)
	elif u > (1.0 - fo):
		alpha_k = _smoothstep01((1.0 - u) / fo)
	var alpha := alpha_k * float(p["max_alpha"])
	return {"pos": pos, "scale": sc, "alpha": alpha, "u": u}


func get_active_plume_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _plumes:
		var ev := _eval_plume(p)
		out.append({
			"id": str(p["id"]),
			"sprite_id": str(p["sprite_id"]),
			"pos": ev["pos"],
			"scale": float(ev["scale"]),
			"alpha": float(ev["alpha"]),
			"u": float(ev["u"]),
			"flip_x": bool(p["flip_x"]),
		})
	return out


func _get_camera_cull_range_x() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var cam := vp.get_camera_2d()
	if cam == null:
		return Vector2(-1e9, 1e9)
	var half_w := (vp.get_visible_rect().size.x * 0.5) / maxf(0.1, cam.zoom.x) + 280.0
	var cx := cam.get_screen_center_position().x
	return Vector2(cx - half_w, cx + half_w)


func _draw() -> void:
	if not _active or _atlas_tex == null:
		return
	var cull_x := _get_camera_cull_range_x()
	for p in _plumes:
		var ev := _eval_plume(p)
		var alpha: float = ev["alpha"]
		if alpha <= 0.01:
			continue
		var pos: Vector2 = ev["pos"]
		if pos.x < cull_x.x or pos.x > cull_x.y:
			continue
		var region: Rect2 = p["region"]
		var sc: float = ev["scale"]
		var w := region.size.x * sc
		var h := region.size.y * sc
		if bool(p["flip_x"]):
			# LRN-172: Avoid Godot 4 negative-width Rect2 flip shift (+w right); mirror around pos via transform!
			draw_set_transform(Vector2(pos.x, pos.y), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect_region(_atlas_tex, Rect2(-w * 0.5, -h * 0.85, w, h), region, Color(1.0, 1.0, 1.0, alpha), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var draw_rect := Rect2(pos.x - w * 0.5, pos.y - h * 0.85, w, h)
			draw_texture_rect_region(_atlas_tex, draw_rect, region, Color(1.0, 1.0, 1.0, alpha), false)
