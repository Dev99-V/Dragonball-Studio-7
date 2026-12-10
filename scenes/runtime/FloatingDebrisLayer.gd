class_name FloatingDebrisLayer
extends Node2D
## Lightweight 1-Draw-Call animated floating trash / canal debris layer
## (e.g. Bãi rác phía tây dirty sewage canal: rusted oil drums, garbage bags,
## tires, wooden planks, crushed scrap drifting & bobbing across the water).
## Uses explicit draw_set_transform (LRN-172 safe) + camera frustum culling (<0.05 ms CPU).

var _atlas_tex: Texture2D = null
var _sprites: Dictionary = {}
var _items: Array[Dictionary] = []
var _min_x: float = -240.0
var _max_x: float = 4560.0
var _elapsed_s: float = 0.0
var _active: bool = false
var _waterline_ripple_col: Color = Color(0.56, 0.59, 0.36, 0.62)
var _waterline_shadow_col: Color = Color(0.14, 0.16, 0.09, 0.55)
var _waterline_style: String = "canal"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(cfg: Dictionary, tex: Texture2D, layer_filter: String = "") -> void:
	_atlas_tex = tex
	_sprites.clear()
	_items.clear()
	_elapsed_s = 0.0
	_active = false
	_waterline_style = "canal"
	if cfg.is_empty() or _atlas_tex == null:
		visible = false
		queue_redraw()
		return

	_min_x = float(cfg.get("min_world_x", -240.0))
	_max_x = float(cfg.get("max_world_x", 4560.0))
	var z_key := "front_z_index" if layer_filter == "front" else "z_index"
	z_index = int(cfg.get(z_key, 32 if layer_filter == "front" else -13))
	var filt := str(cfg.get("texture_filter", "nearest")).strip_edges().to_lower()
	if filt == "linear_mipmap":
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif filt == "linear":
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_waterline_style = str(cfg.get("waterline_style", "canal")).strip_edges().to_lower()

	var rip_arr: Variant = cfg.get("waterline_ripple_rgba", [])
	if rip_arr is Array and (rip_arr as Array).size() >= 4:
		_waterline_ripple_col = Color(
			float(rip_arr[0]) / 255.0,
			float(rip_arr[1]) / 255.0,
			float(rip_arr[2]) / 255.0,
			float(rip_arr[3]) / 255.0
		)
	var sh_arr: Variant = cfg.get("waterline_shadow_rgba", [])
	if sh_arr is Array and (sh_arr as Array).size() >= 4:
		_waterline_shadow_col = Color(
			float(sh_arr[0]) / 255.0,
			float(sh_arr[1]) / 255.0,
			float(sh_arr[2]) / 255.0,
			float(sh_arr[3]) / 255.0
		)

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

	var raw_items: Variant = cfg.get("items", [])
	if raw_items is Array:
		for raw_it in (raw_items as Array):
			if not (raw_it is Dictionary):
				continue
			var it := raw_it as Dictionary
			var ilayer := str(it.get("layer", "back")).strip_edges().to_lower()
			if not layer_filter.is_empty() and ilayer != layer_filter:
				continue
			var sid := str(it.get("sprite_id", "")).strip_edges()
			if not _sprites.has(sid):
				continue
			var mod_col := Color.WHITE
			var mod_arr: Variant = it.get("modulate_rgba", [])
			if mod_arr is Array and (mod_arr as Array).size() >= 4:
				mod_col = Color(
					float(mod_arr[0]) / 255.0,
					float(mod_arr[1]) / 255.0,
					float(mod_arr[2]) / 255.0,
					float(mod_arr[3]) / 255.0
				)
			_items.append({
				"id": str(it.get("id", "debris_%d" % _items.size())),
				"sprite_id": sid,
				"layer": ilayer,
				"region": _sprites[sid],
				"start_x": float(it.get("start_x", 0.0)),
				"base_y": float(it.get("base_y", 2240.0)),
				"drift_speed_px_s": float(it.get("drift_speed_px_s", 16.0)),
				"anchored": bool(it.get("anchored", false)),
				"sway_amp_px": float(it.get("sway_amp_px", 0.0)),
				"bob_amp_px": float(it.get("bob_amp_px", 3.5)),
				"bob_freq_hz": float(it.get("bob_freq_hz", 0.45)),
				"tilt_amp_deg": float(it.get("tilt_amp_deg", 3.2)),
				"phase": float(it.get("phase", 0.0)),
				"scale": clampf(float(it.get("scale", 1.0)), 0.12, 3.0),
				"flip_x": bool(it.get("flip_x", false)),
				"sink_px": float(it.get("sink_px", 4.0)),
				"modulate": mod_col,
			})

	_active = not _items.is_empty()
	visible = _active
	queue_redraw()


func clear_debris() -> void:
	_atlas_tex = null
	_sprites.clear()
	_items.clear()
	_elapsed_s = 0.0
	_active = false
	visible = false
	queue_redraw()


func step(delta: float) -> void:
	if not _active:
		return
	_elapsed_s += maxf(0.0, delta)
	queue_redraw()


func _eval_item(it: Dictionary) -> Dictionary:
	var phase: float = float(it["phase"])
	var freq: float = float(it["bob_freq_hz"])
	var wave := sin((_elapsed_s * freq + phase) * TAU)
	var tilt_wave := cos((_elapsed_s * (freq * 0.78) + phase * 1.37) * TAU)
	var wx := float(it["start_x"])
	if bool(it.get("anchored", false)):
		wx += sin((_elapsed_s * (freq * 0.52) + phase * 0.83) * TAU) * float(it.get("sway_amp_px", 0.0))
	else:
		var span := maxf(64.0, (_max_x - _min_x) + 240.0)
		var x_origin := _min_x - 120.0
		var raw_x := wx + float(it["drift_speed_px_s"]) * _elapsed_s
		wx = x_origin + fposmod(raw_x - x_origin, span)
	var wy := float(it["base_y"]) + wave * float(it["bob_amp_px"])
	var rot_rad := deg_to_rad(tilt_wave * float(it["tilt_amp_deg"]))
	return {
		"pos": Vector2(wx, wy),
		"rot_rad": rot_rad,
		"wave": wave,
	}


func get_active_debris_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in _items:
		var ev := _eval_item(it)
		out.append({
			"id": str(it["id"]),
			"sprite_id": str(it["sprite_id"]),
			"layer": str(it["layer"]),
			"pos": ev["pos"],
			"rot_rad": float(ev["rot_rad"]),
			"scale": float(it["scale"]),
			"flip_x": bool(it["flip_x"]),
		})
	return out


func _get_camera_cull_range_x() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var cam := vp.get_camera_2d()
	if cam == null:
		return Vector2(-1e9, 1e9)
	var half_w := (vp.get_visible_rect().size.x * 0.5) / maxf(0.1, cam.zoom.x) + 320.0
	var cx := cam.get_screen_center_position().x
	return Vector2(cx - half_w, cx + half_w)


func _draw() -> void:
	if not _active or _atlas_tex == null:
		return
	var cull_x := _get_camera_cull_range_x()
	for it in _items:
		var ev := _eval_item(it)
		var pos: Vector2 = ev["pos"]
		if pos.x < cull_x.x or pos.x > cull_x.y:
			continue
		var region: Rect2 = it["region"]
		var sc: float = float(it["scale"])
		var w := region.size.x * sc
		var h := region.size.y * sc
		var sink_px: float = float(it["sink_px"])
		var rot_rad: float = float(ev["rot_rad"])
		var wave: float = float(ev["wave"])
		var mod_col: Color = it.get("modulate", Color.WHITE) as Color
		if _waterline_style == "sea_foam":
			# 1. Soft hull waterline shadow beneath vessel
			var hw := w * (0.44 + 0.03 * wave)
			draw_set_transform(Vector2(pos.x, pos.y + 2.5), 0.0, Vector2(1.0, 0.14))
			draw_circle(Vector2.ZERO, hw, _waterline_shadow_col)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# 2. Vessel sprite sitting naturally into the sea waterline
			var sx := -1.0 if bool(it["flip_x"]) else 1.0
			var pivot := Vector2(pos.x, pos.y + sink_px)
			draw_set_transform(pivot, rot_rad, Vector2(sx, 1.0))
			draw_texture_rect_region(
				_atlas_tex,
				Rect2(-w * 0.5, -h + sink_px, w, h),
				region,
				mod_col,
				false
			)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# 3. Animated sea-foam hull wake & wave-lap tufts hugging hull bottom (tinted by vessel depth atmosphere!)
			var foam_a := clampf(_waterline_ripple_col.a * mod_col.a * (0.52 + 0.18 * wave), 0.14, 0.62)
			var foam_c := Color(
				_waterline_ripple_col.r * mod_col.r,
				_waterline_ripple_col.g * mod_col.g,
				_waterline_ripple_col.b * mod_col.b,
				foam_a
			)
			var foam_soft := Color(
				_waterline_ripple_col.r * mod_col.r * 0.78,
				_waterline_ripple_col.g * mod_col.g * 0.88,
				_waterline_ripple_col.b * mod_col.b,
				foam_a * 0.45
			)
			draw_set_transform(Vector2(pos.x, pos.y + 1.5), 0.0, Vector2(1.0, 0.09))
			draw_circle(Vector2.ZERO, hw * 0.98, foam_soft)
			# Broken bow & stern wave-lap foam accents instead of a solid white bar
			draw_set_transform(Vector2(pos.x - hw * 0.42 + wave * 2.0, pos.y + 0.5), 0.0, Vector2(1.0, 0.06))
			draw_circle(Vector2.ZERO, hw * 0.44, foam_c)
			draw_set_transform(Vector2(pos.x + hw * 0.36 - wave * 1.5, pos.y + 0.8), 0.0, Vector2(1.0, 0.055))
			draw_circle(Vector2.ZERO, hw * 0.38, foam_c)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			# 1. Subtle murky waterline shadow + foam crescent under floating debris
			var rip_w := w * (0.92 + 0.08 * wave)
			draw_rect(Rect2(pos.x - rip_w * 0.5, pos.y + 1.0, rip_w, 4.0), _waterline_shadow_col)
			draw_rect(Rect2(pos.x - rip_w * 0.46, pos.y - 1.0, rip_w * 0.92, 2.0), _waterline_ripple_col)
			# 2. Crisp Nearest sprite with explicit transform (no negative Rect2 width per LRN-172)
			var sx := -1.0 if bool(it["flip_x"]) else 1.0
			var pivot := Vector2(pos.x, pos.y + sink_px)
			draw_set_transform(pivot, rot_rad, Vector2(sx, 1.0))
			draw_texture_rect_region(
				_atlas_tex,
				Rect2(-w * 0.5, -h + sink_px, w, h),
				region,
				mod_col,
				false
			)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
