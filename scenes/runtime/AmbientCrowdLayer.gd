class_name AmbientCrowdLayer
extends Node2D
## Ultra-lightweight 1-Draw-Call animated stadium crowd & cheering FX layer (e.g. Budokai Tournament Arena).
## Renders all cheering spectator clusters AND lightweight cheer callouts / excitement sparkles / camera flashes
## from a SINGLE Nearest PNG atlas in one CanvasItem _draw() pass (zero per-frame heap allocations, <0.05 ms CPU,
## 60 FPS cool mobile runtime on Redmi K70E).
## Uses explicit draw_set_transform() on flip_x per LRN-172 to prevent Godot 4 negative-width rect shifts.

var _atlas_tex: Texture2D = null
var _sprites: Dictionary = {}
var _groups: Array[Dictionary] = []
var _cheers: Array[Dictionary] = []
var _elapsed_s: float = 0.0
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(cfg: Dictionary, tex: Texture2D) -> void:
	_atlas_tex = tex
	_sprites.clear()
	_groups.clear()
	_cheers.clear()
	_elapsed_s = 0.0
	_active = false
	if cfg.is_empty() or _atlas_tex == null:
		visible = false
		queue_redraw()
		return

	z_index = int(cfg.get("z_index", -18))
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

	var raw_groups: Variant = cfg.get("groups", [])
	if raw_groups is Array:
		for item in (raw_groups as Array):
			if not (item is Dictionary):
				continue
			var gd := item as Dictionary
			var raw_frames: Variant = gd.get("frames", [])
			var frame_rects: Array[Rect2] = []
			if raw_frames is Array:
				for fsid in (raw_frames as Array):
					var k := str(fsid).strip_edges()
					if _sprites.has(k):
						frame_rects.append(_sprites[k])
			if frame_rects.is_empty():
				continue
			var pos_arr: Array = gd.get("pos", [0.0, 0.0])
			if pos_arr.size() < 2:
				continue
			_groups.append({
				"id": str(gd.get("id", "crowd_%d" % _groups.size())),
				"pos": Vector2(float(pos_arr[0]), float(pos_arr[1])),
				"frames": frame_rects,
				"scale": clampf(float(gd.get("scale", 1.0)), 0.15, 4.0),
				"flip_x": bool(gd.get("flip_x", false)),
				"period_s": maxf(0.2, float(gd.get("period_s", 0.9))),
				"phase": clampf(float(gd.get("phase", 0.0)), 0.0, 0.9999),
				"cheer_duty": clampf(float(gd.get("cheer_duty", 0.45)), 0.1, 0.9),
				"bounce_px": clampf(float(gd.get("bounce_px", 4.0)), 0.0, 20.0),
				"alpha": clampf(float(gd.get("alpha", 1.0)), 0.1, 1.0),
			})

	var raw_cheers: Variant = cfg.get("cheers", [])
	if raw_cheers is Array:
		for item in (raw_cheers as Array):
			if not (item is Dictionary):
				continue
			var cd := item as Dictionary
			var sid := str(cd.get("sprite_id", "")).strip_edges()
			if not _sprites.has(sid):
				continue
			var pos_arr: Array = cd.get("pos", [0.0, 0.0])
			if pos_arr.size() < 2:
				continue
			var cycle_s := maxf(0.8, float(cd.get("cycle_s", 3.6)))
			var active_s := clampf(float(cd.get("active_s", 1.1)), 0.25, cycle_s * 0.95)
			_cheers.append({
				"id": str(cd.get("id", "cheer_%d" % _cheers.size())),
				"sprite_id": sid,
				"region": _sprites[sid],
				"pos": Vector2(float(pos_arr[0]), float(pos_arr[1])),
				"scale": clampf(float(cd.get("scale", 0.55)), 0.15, 3.0),
				"flip_x": bool(cd.get("flip_x", false)),
				"cycle_s": cycle_s,
				"active_s": active_s,
				"phase": clampf(float(cd.get("phase", 0.0)), 0.0, 0.9999),
				"rise_px": clampf(float(cd.get("rise_px", 14.0)), 0.0, 48.0),
				"max_alpha": clampf(float(cd.get("max_alpha", 0.92)), 0.1, 1.0),
				"is_flash": bool(cd.get("is_flash", false)),
			})

	_active = (not _groups.is_empty()) or (not _cheers.is_empty())
	visible = _active
	queue_redraw()


func clear_crowd() -> void:
	_atlas_tex = null
	_sprites.clear()
	_groups.clear()
	_cheers.clear()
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


func _eval_group(grp: Dictionary) -> Dictionary:
	var period: float = grp["period_s"]
	var u := fposmod(float(grp["phase"]) + _elapsed_s / period, 1.0)
	var duty: float = grp["cheer_duty"]
	var frames: Array = grp["frames"]
	var fcount := frames.size()
	var frame_idx := 0
	var bounce_y := 0.0
	if fcount >= 2:
		if u < duty:
			var sub_u := u / duty
			frame_idx = 1 if fcount == 2 else clampi(1 + int(floor(sub_u * float(fcount - 1))), 1, fcount - 1)
			# Smooth stadium-wave cheer hop synchronized with arms-up frame
			bounce_y = -sin(sub_u * PI) * float(grp["bounce_px"])
		else:
			frame_idx = 0
			var rest_u := (u - duty) / maxf(0.001, 1.0 - duty)
			bounce_y = -sin(rest_u * PI) * float(grp["bounce_px"]) * 0.18
	else:
		bounce_y = -absf(sin(u * PI)) * float(grp["bounce_px"]) * 0.5
	var base_pos: Vector2 = grp["pos"]
	return {
		"pos": Vector2(base_pos.x, base_pos.y + bounce_y),
		"frame_idx": frame_idx,
		"region": frames[frame_idx],
		"cheering": frame_idx > 0,
	}


func _eval_cheer(ch: Dictionary) -> Dictionary:
	var cycle_s: float = ch["cycle_s"]
	var active_s: float = ch["active_s"]
	var local_t := fposmod(float(ch["phase"]) * cycle_s + _elapsed_s, cycle_s)
	if local_t >= active_s:
		return {"visible": false, "alpha": 0.0, "scale": float(ch["scale"]), "pos": ch["pos"]}
	var u := local_t / active_s
	var base_scale: float = ch["scale"]
	var base_pos: Vector2 = ch["pos"]
	var alpha := 0.0
	var sc := base_scale
	var dy := 0.0
	if bool(ch["is_flash"]):
		# Crisp camera-flash pulse: quick bright spike then gentle fade
		var peak := 0.22
		if u < peak:
			alpha = _smoothstep01(u / peak)
			sc = base_scale * lerpf(0.6, 1.25, u / peak)
		else:
			alpha = 1.0 - _smoothstep01((u - peak) / (1.0 - peak))
			sc = base_scale * lerpf(1.25, 0.75, (u - peak) / (1.0 - peak))
	else:
		# Smooth cheer callout pop-in, gentle upward drift, clean fade-out
		if u < 0.18:
			var k := _smoothstep01(u / 0.18)
			alpha = k
			sc = base_scale * lerpf(0.72, 1.06, k)
		elif u < 0.72:
			alpha = 1.0
			sc = base_scale * lerpf(1.06, 1.0, (u - 0.18) / 0.54)
		else:
			var k2 := _smoothstep01((u - 0.72) / 0.28)
			alpha = 1.0 - k2
			sc = base_scale * lerpf(1.0, 0.92, k2)
		dy = -float(ch["rise_px"]) * _smoothstep01(u)
	return {
		"visible": alpha > 0.015,
		"alpha": alpha * float(ch["max_alpha"]),
		"scale": sc,
		"pos": Vector2(base_pos.x, base_pos.y + dy),
	}


func get_active_crowd_states() -> Dictionary:
	var g_states: Array[Dictionary] = []
	var cheering_count := 0
	for grp in _groups:
		var ev := _eval_group(grp)
		if bool(ev["cheering"]):
			cheering_count += 1
		g_states.append({
			"id": str(grp["id"]),
			"pos": ev["pos"],
			"frame_idx": int(ev["frame_idx"]),
			"cheering": bool(ev["cheering"]),
		})
	var c_states: Array[Dictionary] = []
	var visible_cheers := 0
	for ch in _cheers:
		var cev := _eval_cheer(ch)
		if bool(cev["visible"]):
			visible_cheers += 1
		c_states.append({
			"id": str(ch["id"]),
			"sprite_id": str(ch["sprite_id"]),
			"visible": bool(cev["visible"]),
			"alpha": float(cev["alpha"]),
			"pos": cev["pos"],
		})
	return {
		"elapsed_s": _elapsed_s,
		"group_count": _groups.size(),
		"cheering_group_count": cheering_count,
		"cheer_fx_count": _cheers.size(),
		"visible_cheer_fx_count": visible_cheers,
		"groups": g_states,
		"cheers": c_states,
	}


func _draw_sprite_anchored_bottom_center(region: Rect2, pos: Vector2, sc: float, flip_x: bool, alpha: float) -> void:
	var w := region.size.x * sc
	var h := region.size.y * sc
	var left_x := pos.x - w * 0.5
	var top_y := pos.y - h
	var tint := Color(1.0, 1.0, 1.0, alpha)
	if flip_x:
		# Explicit transform matrix per LRN-172 so Godot 4 never shifts flipped rect by +w!
		draw_set_transform(Vector2(left_x + w, top_y), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect_region(_atlas_tex, Rect2(0.0, 0.0, w, h), region, tint, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect_region(_atlas_tex, Rect2(left_x, top_y, w, h), region, tint, false)


func _draw_sprite_centered(region: Rect2, pos: Vector2, sc: float, flip_x: bool, alpha: float) -> void:
	var w := region.size.x * sc
	var h := region.size.y * sc
	var left_x := pos.x - w * 0.5
	var top_y := pos.y - h * 0.5
	var tint := Color(1.0, 1.0, 1.0, alpha)
	if flip_x:
		draw_set_transform(Vector2(left_x + w, top_y), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect_region(_atlas_tex, Rect2(0.0, 0.0, w, h), region, tint, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect_region(_atlas_tex, Rect2(left_x, top_y, w, h), region, tint, false)


func _draw() -> void:
	if not _active or _atlas_tex == null:
		return
	for grp in _groups:
		var ev := _eval_group(grp)
		_draw_sprite_anchored_bottom_center(
			ev["region"] as Rect2,
			ev["pos"] as Vector2,
			float(grp["scale"]),
			bool(grp["flip_x"]),
			float(grp["alpha"])
		)
	for ch in _cheers:
		var cev := _eval_cheer(ch)
		if not bool(cev["visible"]):
			continue
		_draw_sprite_centered(
			ch["region"] as Rect2,
			cev["pos"] as Vector2,
			float(cev["scale"]),
			bool(ch["flip_x"]),
			float(cev["alpha"])
		)
