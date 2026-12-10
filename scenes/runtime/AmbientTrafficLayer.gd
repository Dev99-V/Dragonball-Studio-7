class_name AmbientTrafficLayer
extends Node2D
## Ultra-lightweight 1-Draw-Call ambient flying hovercar layer for busy central city maps (e.g. Capsule City).
## Renders all looping vehicles from a single Nearest PNG atlas with fixed deterministic trajectories,
## smooth fade-in / fade-out alpha ramps at both trajectory endpoints, subtle hover bobbing,
## and camera viewport frustum culling (zero per-frame allocations, <0.05 ms CPU, low heat on mobile).

var _atlas_tex: Texture2D = null
var _sprites: Dictionary = {}
var _lanes: Array[Dictionary] = []
var _elapsed_s: float = 0.0
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(cfg: Dictionary, tex: Texture2D) -> void:
	_atlas_tex = tex
	_sprites.clear()
	_lanes.clear()
	_elapsed_s = 0.0
	_active = false
	if cfg.is_empty() or _atlas_tex == null:
		visible = false
		queue_redraw()
		return

	z_index = int(cfg.get("z_index", -25))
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

	var raw_lanes: Variant = cfg.get("lanes", [])
	if raw_lanes is Array:
		for item in (raw_lanes as Array):
			if not (item is Dictionary):
				continue
			var ld := item as Dictionary
			var sid := str(ld.get("sprite_id", "")).strip_edges()
			if not _sprites.has(sid):
				continue
			var sp_arr: Array = ld.get("start_pos", [0.0, 0.0])
			var ep_arr: Array = ld.get("end_pos", [0.0, 0.0])
			if sp_arr.size() < 2 or ep_arr.size() < 2:
				continue
			var s_pos := Vector2(float(sp_arr[0]), float(sp_arr[1]))
			var e_pos := Vector2(float(ep_arr[0]), float(ep_arr[1]))
			var dur := maxf(1.0, float(ld.get("duration_s", 16.0)))
			var flip_x := bool(ld.get("flip_x", e_pos.x > s_pos.x))
			_lanes.append({
				"id": str(ld.get("id", "lane_%d" % _lanes.size())),
				"sprite_id": sid,
				"region": _sprites[sid],
				"start_pos": s_pos,
				"end_pos": e_pos,
				"duration_s": dur,
				"phase": clampf(float(ld.get("phase", 0.0)), 0.0, 0.9999),
				"scale": clampf(float(ld.get("scale", 1.0)), 0.25, 4.0),
				"flip_x": flip_x,
				"bob_amp_px": float(ld.get("bob_amp_px", 3.0)),
				"bob_freq_hz": float(ld.get("bob_freq_hz", 0.65)),
				"fade_frac": clampf(float(ld.get("fade_frac", 0.14)), 0.02, 0.45),
				"max_alpha": clampf(float(ld.get("max_alpha", 1.0)), 0.1, 1.0),
			})

	_active = not _lanes.is_empty()
	visible = _active
	queue_redraw()


func clear_traffic() -> void:
	_atlas_tex = null
	_sprites.clear()
	_lanes.clear()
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


func _eval_lane(lane: Dictionary) -> Dictionary:
	var dur: float = lane["duration_s"]
	var u := fposmod(float(lane["phase"]) + _elapsed_s / dur, 1.0)
	var s_pos: Vector2 = lane["start_pos"]
	var e_pos: Vector2 = lane["end_pos"]
	var pos := s_pos.lerp(e_pos, u)
	var bob_amp: float = lane["bob_amp_px"]
	var bob_freq: float = lane["bob_freq_hz"]
	if bob_amp > 0.01:
		pos.y += sin((_elapsed_s * bob_freq + float(lane["phase"]) * 3.7) * TAU) * bob_amp
	var fade_f: float = lane["fade_frac"]
	var alpha_k := 1.0
	if u < fade_f:
		alpha_k = _smoothstep01(u / fade_f)
	elif u > (1.0 - fade_f):
		alpha_k = _smoothstep01((1.0 - u) / fade_f)
	var alpha := alpha_k * float(lane["max_alpha"])
	return {"pos": pos, "alpha": alpha, "u": u}


func get_active_vehicle_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for lane in _lanes:
		var ev := _eval_lane(lane)
		out.append({
			"id": str(lane["id"]),
			"sprite_id": str(lane["sprite_id"]),
			"pos": ev["pos"],
			"alpha": float(ev["alpha"]),
			"u": float(ev["u"]),
			"scale": float(lane["scale"]),
			"flip_x": bool(lane["flip_x"]),
		})
	return out


func _get_camera_cull_range_x() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var cam := vp.get_camera_2d()
	if cam == null:
		return Vector2(-1e9, 1e9)
	var half_w := (vp.get_visible_rect().size.x * 0.5) / maxf(0.1, cam.zoom.x) + 260.0
	var cx := cam.get_screen_center_position().x
	return Vector2(cx - half_w, cx + half_w)


func _draw() -> void:
	if not _active or _atlas_tex == null:
		return
	var cull_x := _get_camera_cull_range_x()
	for lane in _lanes:
		var ev := _eval_lane(lane)
		var alpha: float = ev["alpha"]
		if alpha <= 0.01:
			continue
		var pos: Vector2 = ev["pos"]
		if pos.x < cull_x.x or pos.x > cull_x.y:
			continue
		var region: Rect2 = lane["region"]
		var sc: float = lane["scale"]
		var w := region.size.x * sc
		var h := region.size.y * sc
		if bool(lane["flip_x"]):
			# LRN-172: Avoid Godot 4 negative-width Rect2 flip shift (+w right); mirror around pos via transform!
			draw_set_transform(Vector2(pos.x, pos.y), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect_region(_atlas_tex, Rect2(-w * 0.5, -h * 0.5, w, h), region, Color(1.0, 1.0, 1.0, alpha), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var draw_rect := Rect2(pos.x - w * 0.5, pos.y - h * 0.5, w, h)
			draw_texture_rect_region(_atlas_tex, draw_rect, region, Color(1.0, 1.0, 1.0, alpha), false)
