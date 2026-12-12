class_name AmbientWindDebrisLayer
extends Node2D
## Ultra-lightweight 1-Draw-Call windblown urban litter layer (plastic bags, papers, wrappers)
## synchronized INVERSELY with `AmbientFogWaveLayer` (`nghịch với thời gian sương mù xuất hiện`):
##   - During clear sunlit intervals (`fog_wave_strength == 0.0`): gusts blow fluttering plastic bags
##     and tumbling sheets of paper organically across the ruins (`wind_gust_factor == 1.0`).
##   - As the obscuring fog wave rolls in (`fog_wave_strength` rising past `fog_cutoff_strength`):
##     flying litter smoothly subsides (`wind_gust_factor -> 0.0`) so ZERO wind debris appears during
##     peak dense fog, then resumes naturally as the fog breaks apart.
## Uses explicit `draw_set_transform` (LRN-172 safe) + camera frustum culling (<0.05 ms CPU @ 60FPS).

var _atlas_tex: Texture2D = null
var _sprites: Dictionary = {}
var _items: Array[Dictionary] = []
var _min_x: float = -240.0
var _max_x: float = 6672.0
var _direction: String = "right_to_left"
var _motion_mode: String = "wind_horizontal"
var _sync_inverse_fog_wave: bool = true
var _fog_cutoff_strength: float = 0.45
var _cycle_period_s: float = 20.0
var _elapsed_s: float = 0.0
var _fog_wave_strength: float = 0.0
var _wind_gust_factor: float = 1.0
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func configure(cfg: Dictionary, tex: Texture2D) -> void:
	_atlas_tex = tex
	_sprites.clear()
	_items.clear()
	_elapsed_s = float(cfg.get("initial_phase_s", 0.0))
	_fog_wave_strength = 0.0
	_wind_gust_factor = 1.0
	_active = false
	if cfg.is_empty() or _atlas_tex == null or not bool(cfg.get("enabled", false)):
		visible = false
		queue_redraw()
		return

	_min_x = float(cfg.get("min_world_x", -240.0))
	_max_x = float(cfg.get("max_world_x", 6672.0))
	_direction = str(cfg.get("direction", "right_to_left")).strip_edges()
	_motion_mode = str(cfg.get("motion_mode", "wind_horizontal")).strip_edges()
	_sync_inverse_fog_wave = bool(cfg.get("sync_inverse_fog_wave", true))
	_fog_cutoff_strength = clampf(float(cfg.get("fog_cutoff_strength", 0.45)), 0.12, 0.90)
	_cycle_period_s = maxf(6.0, float(cfg.get("cycle_period_s", 20.0)))
	z_index = int(cfg.get("z_index", 42))

	var filt := str(cfg.get("texture_filter", "linear_mipmap")).strip_edges().to_lower()
	if filt == "nearest":
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	elif filt == "linear":
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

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
			var sid := str(it.get("sprite_id", "")).strip_edges()
			if not _sprites.has(sid):
				continue
			_items.append({
				"id": str(it.get("id", "wind_trash_%d" % _items.size())),
				"sprite_id": sid,
				"region": _sprites[sid],
				"start_x": float(it.get("start_x", 0.0)),
				"base_y": float(it.get("base_y", 660.0)),
				"dir_sign": float(it.get("dir_sign", 0.0)),
				"speed_px_s": maxf(4.0, float(it.get("speed_px_s", 210.0))),
				"gust_amp_px": float(it.get("gust_amp_px", 48.0)),
				"gust_freq_hz": float(it.get("gust_freq_hz", 0.32)),
				"bob_amp_px": float(it.get("bob_amp_px", 56.0)),
				"bob_freq_hz": float(it.get("bob_freq_hz", 0.42)),
				"lift_amp_px": float(it.get("lift_amp_px", 28.0)),
				"lift_freq_hz": float(it.get("lift_freq_hz", 0.19)),
				"spin_deg_s": float(it.get("spin_deg_s", 0.0)),
				"tilt_amp_deg": float(it.get("tilt_amp_deg", 22.0)),
				"tilt_freq_hz": float(it.get("tilt_freq_hz", 0.78)),
				"flutter_amp": clampf(float(it.get("flutter_amp", 0.14)), 0.0, 0.35),
				"flutter_hz": float(it.get("flutter_hz", 2.4)),
				"scale": clampf(float(it.get("scale", 0.34)), 0.10, 4.5),
				"scale_y": clampf(float(it.get("scale_y", it.get("scale", 0.34))), 0.10, 4.5),
				"max_alpha": clampf(float(it.get("max_alpha", 0.92)), 0.06, 1.0),
				"phase": float(it.get("phase", 0.0)),
				"flip_x": bool(it.get("flip_x", false)),
				"origin_x": float(it.get("origin_x", it.get("start_x", 0.0))),
				"start_y": float(it.get("start_y", it.get("base_y", 380.0))),
				"ground_y": float(it.get("ground_y", 842.0)),
				"duration_s": maxf(1.5, float(it.get("duration_s", 5.6))),
				"drift_x_px": float(it.get("drift_x_px", -65.0)),
				"sway_amp_px": float(it.get("sway_amp_px", 36.0)),
				"sway_freq_hz": float(it.get("sway_freq_hz", 0.55)),
				"hold_ground_frac": clampf(float(it.get("hold_ground_frac", 0.16)), 0.02, 0.35),
				"fade_in_frac": clampf(float(it.get("fade_in_frac", 0.10)), 0.02, 0.30),
				"fade_out_frac": clampf(float(it.get("fade_out_frac", 0.14)), 0.02, 0.35),
			})

	_active = not _items.is_empty()
	_recompute_gust_factor()
	visible = _active
	queue_redraw()


func clear_wind_debris() -> void:
	_atlas_tex = null
	_sprites.clear()
	_items.clear()
	_elapsed_s = 0.0
	_fog_wave_strength = 0.0
	_wind_gust_factor = 0.0
	_active = false
	visible = false
	queue_redraw()


func is_enabled() -> bool:
	return _active


static func _smoothstep01(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _fallback_fog_wave_strength(t: float) -> float:
	var u := fposmod(maxf(0.0, t), _cycle_period_s) / _cycle_period_s
	if u < 0.36:
		return 0.0
	if u < 0.54:
		return _smoothstep01((u - 0.36) / 0.18)
	if u < 0.80:
		var hold_u := (u - 0.54) / 0.26
		return 0.92 + 0.08 * sin(hold_u * PI)
	return 1.0 - _smoothstep01((u - 0.80) / 0.20)


func _recompute_gust_factor() -> void:
	if not _sync_inverse_fog_wave:
		_wind_gust_factor = 1.0
		return
	# Strictly inverse to fog wave presence:
	#   fog_wave_strength == 0.0             -> wind_gust_factor = 1.0 (full clear-sky wind gusts)
	#   fog_wave_strength >= fog_cutoff      -> wind_gust_factor = 0.0 (zero debris during dense fog)
	var inv_u := 1.0 - clampf(_fog_wave_strength / maxf(0.05, _fog_cutoff_strength), 0.0, 1.0)
	_wind_gust_factor = _smoothstep01(inv_u)


func set_time_sec(t: float, fog_strength: float = -1.0) -> void:
	_elapsed_s = maxf(0.0, t)
	if fog_strength >= 0.0:
		_fog_wave_strength = clampf(fog_strength, 0.0, 1.0)
	elif _sync_inverse_fog_wave:
		_fog_wave_strength = _fallback_fog_wave_strength(_elapsed_s)
	else:
		_fog_wave_strength = 0.0
	_recompute_gust_factor()
	queue_redraw()


func step_wind_debris(delta: float, fog_strength: float = -1.0, synced_time_s: float = -1.0) -> void:
	if not _active:
		return
	if synced_time_s >= 0.0:
		_elapsed_s = maxf(0.0, synced_time_s)
	else:
		_elapsed_s += maxf(0.0, delta)
	if fog_strength >= 0.0:
		_fog_wave_strength = clampf(fog_strength, 0.0, 1.0)
	elif _sync_inverse_fog_wave:
		_fog_wave_strength = _fallback_fog_wave_strength(_elapsed_s)
	else:
		_fog_wave_strength = 0.0
	_recompute_gust_factor()
	queue_redraw()


func _eval_item(it: Dictionary) -> Dictionary:
	if _motion_mode == "falling_leaves":
		var dur: float = float(it["duration_s"])
		var u := fposmod((_elapsed_s / dur) + float(it["phase"]), 1.0)
		var hold_f: float = float(it["hold_ground_frac"])
		var fall_end := maxf(0.45, 1.0 - hold_f)
		var fall_u := clampf(u / fall_end, 0.0, 1.0)
		var settle_damp := 1.0 - _smoothstep01((fall_u - 0.88) / 0.12)
		var wy := lerpf(float(it["start_y"]), float(it["ground_y"]), fall_u)
		var sway_t := _elapsed_s * float(it["sway_freq_hz"]) + float(it["phase"]) * 2.3
		var wx := float(it["origin_x"]) + float(it["drift_x_px"]) * fall_u + sin(sway_t * TAU) * float(it["sway_amp_px"]) * settle_damp
		var rot_deg := sin(sway_t * TAU + 0.65) * float(it["tilt_amp_deg"]) * settle_damp + float(it["spin_deg_s"]) * fall_u * dur * settle_damp
		var fl := sin((_elapsed_s * float(it["flutter_hz"]) + float(it["phase"]) * 3.1) * TAU) * float(it["flutter_amp"]) * settle_damp
		var sx := float(it["scale"]) * (1.0 + fl * 0.40)
		var sy := float(it["scale"]) * (1.0 - fl)
		var fi: float = float(it["fade_in_frac"])
		var fo: float = float(it["fade_out_frac"])
		var env := 1.0
		if u < fi:
			env = _smoothstep01(u / fi)
		elif u > 1.0 - fo:
			env = 1.0 - _smoothstep01((u - (1.0 - fo)) / fo)
		return {
			"pos": Vector2(wx, wy),
			"rot_rad": deg_to_rad(rot_deg),
			"scale_x": sx,
			"scale_y": sy,
			"alpha": float(it["max_alpha"]) * _wind_gust_factor * env,
		}
	if _motion_mode == "drifting_clouds":
		var item_dir := float(it.get("dir_sign", 0.0))
		var c_dir := item_dir if absf(item_dir) > 0.01 else (1.0 if _direction == "left_to_right" else -1.0)
		var c_pad := 480.0
		var c_span := maxf(640.0, (_max_x - _min_x) + c_pad * 2.0)
		var ct := _elapsed_s
		var cph: float = float(it["phase"])
		var c_raw_x: float = float(it["start_x"]) + c_dir * float(it["speed_px_s"]) * ct
		var c_wx := (_min_x - c_pad) + fposmod(c_raw_x - (_min_x - c_pad), c_span)
		var c_bob := sin((ct * float(it["bob_freq_hz"]) + cph * 1.73) * TAU) * float(it["bob_amp_px"])
		var c_wy := float(it["base_y"]) + c_bob
		var c_edge := 1.0
		if c_wx < _min_x:
			c_edge = _smoothstep01((c_wx - (_min_x - c_pad)) / c_pad)
		elif c_wx > _max_x:
			c_edge = _smoothstep01(((_max_x + c_pad) - c_wx) / c_pad)
		var c_breath := 0.88 + 0.12 * sin((ct * 0.14 + cph * 2.3) * TAU)
		return {
			"pos": Vector2(c_wx, c_wy),
			"rot_rad": 0.0,
			"scale_x": float(it["scale"]),
			"scale_y": float(it["scale_y"]),
			"alpha": float(it["max_alpha"]) * _wind_gust_factor * c_edge * c_breath,
		}
	var item_dir_h := float(it.get("dir_sign", 0.0))
	var dir_sign := item_dir_h if absf(item_dir_h) > 0.01 else (1.0 if _direction == "left_to_right" else -1.0)
	var pad := 180.0
	var span := maxf(320.0, (_max_x - _min_x) + pad * 2.0)
	var t := _elapsed_s
	var ph: float = it["phase"]
	var raw_x: float = float(it["start_x"]) + dir_sign * float(it["speed_px_s"]) * t
	var gust_dx: float = sin((t * float(it["gust_freq_hz"]) + ph) * TAU) * float(it["gust_amp_px"])
	var wx := (_min_x - pad) + fposmod(raw_x + gust_dx - (_min_x - pad), span)

	var bob_y := sin((t * float(it["bob_freq_hz"]) + ph * 1.37) * TAU) * float(it["bob_amp_px"])
	var lift_y := cos((t * float(it["lift_freq_hz"]) + ph * 2.13) * TAU) * float(it["lift_amp_px"])
	var wy := float(it["base_y"]) + bob_y + lift_y

	var rot_deg := 0.0
	if absf(float(it["spin_deg_s"])) > 0.01:
		rot_deg = float(it["spin_deg_s"]) * t + sin((t * float(it["tilt_freq_hz"]) + ph) * TAU) * float(it["tilt_amp_deg"])
	else:
		rot_deg = sin((t * float(it["tilt_freq_hz"]) + ph) * TAU) * float(it["tilt_amp_deg"])

	var fl := sin((t * float(it["flutter_hz"]) + ph * 3.1) * TAU) * float(it["flutter_amp"])
	var sx := float(it["scale"]) * (1.0 + fl * 0.45)
	var sy := float(it["scale"]) * (1.0 - fl)

	# Smooth spatial fade near extreme wrap margins + inverse fog envelope
	var edge_fade := 1.0
	if wx < _min_x:
		edge_fade = clampf((wx - (_min_x - pad)) / pad, 0.0, 1.0)
	elif wx > _max_x:
		edge_fade = clampf(((_max_x + pad) - wx) / pad, 0.0, 1.0)

	# Subtle individual intermittent gust breathing so trash feels organic, not robotic
	var item_wave := 0.78 + 0.22 * sin((t * 0.23 + ph * 2.7) * TAU)
	var alpha := float(it["max_alpha"]) * _wind_gust_factor * edge_fade * item_wave
	return {
		"pos": Vector2(wx, wy),
		"rot_rad": deg_to_rad(rot_deg),
		"scale_x": sx,
		"scale_y": sy,
		"alpha": alpha,
	}


func get_wind_debris_states() -> Dictionary:
	if not _active:
		return {}
	var items_out: Array[Dictionary] = []
	var visible_count := 0
	for it in _items:
		var ev := _eval_item(it)
		var a: float = ev["alpha"]
		if a > 0.02:
			visible_count += 1
		items_out.append({
			"id": str(it["id"]),
			"sprite_id": str(it["sprite_id"]),
			"pos": ev["pos"],
			"alpha": a,
		})
	return {
		"enabled": true,
		"direction": _direction,
		"sync_inverse_fog_wave": _sync_inverse_fog_wave,
		"time_s": _elapsed_s,
		"fog_wave_strength": _fog_wave_strength,
		"wind_gust_factor": _wind_gust_factor,
		"item_count": _items.size(),
		"visible_count": visible_count,
		"items": items_out,
	}


func _get_camera_cull_range_x() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var cam := vp.get_camera_2d()
	if cam == null:
		return Vector2(-1e9, 1e9)
	var pad_cull := 560.0 if _motion_mode == "drifting_clouds" else 240.0
	var half_w := (vp.get_visible_rect().size.x * 0.5) / maxf(0.1, cam.zoom.x) + pad_cull
	var cx := cam.get_screen_center_position().x
	return Vector2(cx - half_w, cx + half_w)


func _draw() -> void:
	if not _active or _atlas_tex == null or _wind_gust_factor <= 0.01:
		return
	var cull_x := _get_camera_cull_range_x()
	for it in _items:
		var ev := _eval_item(it)
		var alpha: float = ev["alpha"]
		if alpha <= 0.015:
			continue
		var pos: Vector2 = ev["pos"]
		if pos.x < cull_x.x or pos.x > cull_x.y:
			continue
		var region: Rect2 = it["region"]
		var w := region.size.x * float(ev["scale_x"])
		var h := region.size.y * float(ev["scale_y"])
		var flip_sign := -1.0 if bool(it["flip_x"]) else 1.0
		# LRN-172: Always transform around item center explicitly (zero negative-width Rect2 offset bugs!)
		draw_set_transform(pos, float(ev["rot_rad"]), Vector2(flip_sign, 1.0))
		draw_texture_rect_region(
			_atlas_tex,
			Rect2(-w * 0.5, -h * 0.5, w, h),
			region,
			Color(1.0, 1.0, 1.0, alpha),
			false
		)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
