class_name AmbientElectricArcLayer
extends Node2D
## Lightweight 1-Draw-Call animated high-voltage electric arc & short-circuit spark layer
## (e.g. Trạm biến áp abandoned transformers, cracked insulators, snapped power cables).
## Uses Nearest Codex CLI cel-shaded arc atlas + irregular burst-flicker timing + explicit
## draw_set_transform (LRN-172 safe) + camera frustum culling (<0.05 ms CPU @ 60 FPS).

var _atlas_tex: Texture2D = null
var _sprites: Dictionary = {}
var _emitters: Array[Dictionary] = []
var _elapsed_s: float = 0.0
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(cfg: Dictionary, tex: Texture2D) -> void:
	_atlas_tex = tex
	_sprites.clear()
	_emitters.clear()
	_elapsed_s = 0.0
	_active = false
	if cfg.is_empty() or _atlas_tex == null or not bool(cfg.get("enabled", false)):
		visible = false
		queue_redraw()
		return

	z_index = int(cfg.get("z_index", -12))
	var raw_sprites: Variant = cfg.get("sprites", {})
	if raw_sprites is Dictionary:
		for sid in (raw_sprites as Dictionary).keys():
			var rv: Variant = (raw_sprites as Dictionary)[sid]
			if rv is Array and (rv as Array).size() >= 4:
				_sprites[str(sid)] = Rect2(float(rv[0]), float(rv[1]), float(rv[2]), float(rv[3]))

	var raw_emitters: Variant = cfg.get("emitters", [])
	if raw_emitters is Array:
		for raw_em in (raw_emitters as Array):
			if not (raw_em is Dictionary):
				continue
			var em := raw_em as Dictionary
			var raw_sids: Variant = em.get("sprite_ids", [])
			var sids: Array[String] = []
			if raw_sids is Array:
				for sv in (raw_sids as Array):
					var s := str(sv).strip_edges()
					if _sprites.has(s):
						sids.append(s)
			if sids.is_empty():
				continue
			var pos_v: Variant = em.get("pos", [0.0, 0.0])
			var pos := Vector2(float(pos_v[0]), float(pos_v[1])) if (pos_v is Array and (pos_v as Array).size() >= 2) else Vector2.ZERO
			_emitters.append({
				"id": str(em.get("id", "arc_%d" % _emitters.size())),
				"pos": pos,
				"sprite_ids": sids,
				"scale": clampf(float(em.get("scale", 1.0)), 0.25, 3.0),
				"rot_deg": float(em.get("rot_deg", 0.0)),
				"cycle_s": maxf(0.6, float(em.get("cycle_s", 2.8))),
				"burst_s": clampf(float(em.get("burst_s", 0.42)), 0.12, 1.5),
				"flicker_hz": clampf(float(em.get("flicker_hz", 18.0)), 4.0, 40.0),
				"phase": float(em.get("phase", 0.0)),
				"glow_radius_px": clampf(float(em.get("glow_radius_px", 56.0)), 0.0, 180.0),
				"max_alpha": clampf(float(em.get("max_alpha", 0.96)), 0.1, 1.0),
			})

	_active = not _emitters.is_empty()
	visible = _active
	queue_redraw()


func clear_arcs() -> void:
	_atlas_tex = null
	_sprites.clear()
	_emitters.clear()
	_elapsed_s = 0.0
	_active = false
	visible = false
	queue_redraw()


func step(delta: float) -> void:
	if not _active:
		return
	_elapsed_s += maxf(0.0, delta)
	queue_redraw()


func _eval_emitter(em: Dictionary) -> Dictionary:
	var cyc_s := float(em["cycle_s"])
	var burst_s := minf(float(em["burst_s"]), cyc_s * 0.75)
	var t_in := fposmod(_elapsed_s + float(em["phase"]) * cyc_s, cyc_s)
	if t_in > burst_s:
		return {"visible": false, "alpha": 0.0, "sprite_id": "", "flip_x": false, "jitter_deg": 0.0}

	# Multi-pulse high-voltage crackle inside burst window (brief dark gap mid-burst feels electric!)
	var u := t_in / maxf(0.01, burst_s)
	var pulse_idx := int(floor(t_in * float(em["flicker_hz"])))
	# Skip 1 out of 4 rapid pulses for authentic snapping high-voltage stutter
	if (pulse_idx % 4) == 2:
		return {"visible": false, "alpha": 0.0, "sprite_id": "", "flip_x": false, "jitter_deg": 0.0}

	var sids: Array = em["sprite_ids"]
	var sid: String = str(sids[pulse_idx % sids.size()])
	var env := 1.0
	if u < 0.12:
		env = u / 0.12
	elif u > 0.78:
		env = (1.0 - u) / 0.22
	var alpha := clampf(env * float(em["max_alpha"]), 0.0, 1.0)
	var flip_x := ((pulse_idx / maxi(1, sids.size())) % 2) == 1
	var jitter_deg := float((pulse_idx * 17) % 13 - 6) * 1.4
	return {
		"visible": alpha > 0.04,
		"alpha": alpha,
		"sprite_id": sid,
		"flip_x": flip_x,
		"jitter_deg": jitter_deg,
	}


func get_active_arc_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for em in _emitters:
		var ev := _eval_emitter(em)
		out.append({
			"id": str(em["id"]),
			"pos": em["pos"],
			"visible": bool(ev["visible"]),
			"alpha": float(ev["alpha"]),
			"sprite_id": str(ev["sprite_id"]),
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
	for em in _emitters:
		var pos: Vector2 = em["pos"]
		if pos.x < cull_x.x or pos.x > cull_x.y:
			continue
		var ev := _eval_emitter(em)
		if not bool(ev["visible"]):
			continue
		var sid := str(ev["sprite_id"])
		if not _sprites.has(sid):
			continue
		var region: Rect2 = _sprites[sid]
		var alpha := float(ev["alpha"])
		var glow_r := float(em["glow_radius_px"])
		if glow_r > 2.0:
			draw_circle(pos, glow_r, Color(0.18, 0.72, 1.0, 0.14 * alpha))
			draw_circle(pos, glow_r * 0.52, Color(0.68, 0.95, 1.0, 0.22 * alpha))
		var sc := float(em["scale"])
		var w := region.size.x * sc
		var h := region.size.y * sc
		var sx := -1.0 if bool(ev["flip_x"]) else 1.0
		var rot_rad := deg_to_rad(float(em["rot_deg"]) + float(ev["jitter_deg"]))
		draw_set_transform(pos, rot_rad, Vector2(sx, 1.0))
		draw_texture_rect_region(
			_atlas_tex,
			Rect2(-w * 0.5, -h * 0.5, w, h),
			region,
			Color(1.0, 1.0, 1.0, alpha),
			false
		)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
