class_name ForegroundPropsLayer
extends Node2D
## Ultra-lightweight 1-Draw-Call foreground architectural props & subtle lamp-glow layer
## (e.g., Capsule City Center streetlamps at z_index=80 rendered cleanly ABOVE heroes/FX with ZERO collision).
## Draws all visible props + optional localized bulb glow overlays from a SINGLE atlas texture with
## camera viewport frustum culling (zero per-frame allocations, <0.05 ms CPU on mobile).

var _atlas_tex: Texture2D = null
var _sprites: Dictionary = {}
var _placements: Array[Dictionary] = []
var _elapsed_s: float = 0.0
var _active: bool = false
var _has_pulse: bool = false


func configure(cfg: Dictionary, tex: Texture2D) -> void:
	_atlas_tex = tex
	_sprites.clear()
	_placements.clear()
	_elapsed_s = 0.0
	_active = false
	_has_pulse = false
	if cfg.is_empty() or _atlas_tex == null:
		visible = false
		queue_redraw()
		return

	z_index = int(cfg.get("z_index", 80))
	var filt := str(cfg.get("texture_filter", "linear")).strip_edges().to_lower()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if filt == "nearest" else CanvasItem.TEXTURE_FILTER_LINEAR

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

	var raw_pls: Variant = cfg.get("placements", [])
	if raw_pls is Array:
		for item in (raw_pls as Array):
			if not (item is Dictionary):
				continue
			var pd := item as Dictionary
			var sid := str(pd.get("sprite_id", "")).strip_edges()
			if not _sprites.has(sid):
				continue
			var reg: Rect2 = _sprites[sid]
			var anc_v: Variant = pd.get("anchor_px", [reg.size.x * 0.5, reg.size.y])
			var anc := Vector2(
				float(anc_v[0]) if (anc_v is Array and (anc_v as Array).size() >= 2) else reg.size.x * 0.5,
				float(anc_v[1]) if (anc_v is Array and (anc_v as Array).size() >= 2) else reg.size.y
			)
			var sc_v: Variant = pd.get("scale", [1.0, 1.0])
			var sc := Vector2(
				float(sc_v[0]) if (sc_v is Array and (sc_v as Array).size() >= 2) else 1.0,
				float(sc_v[1]) if (sc_v is Array and (sc_v as Array).size() >= 2) else 1.0
			)
			var flip_x := bool(pd.get("flip_x", false))
			var wx := float(pd.get("world_x", 0.0))
			var wy := float(pd.get("world_y", 0.0))
			var w := reg.size.x * sc.x
			var h := reg.size.y * sc.y
			var eff_anc_x := (reg.size.x - anc.x) * sc.x if flip_x else anc.x * sc.x
			var left_x := wx - eff_anc_x
			var top_y := wy - anc.y * sc.y
			var draw_rect := Rect2(left_x, top_y, w, h)

			var entry: Dictionary = {
				"id": str(pd.get("id", "prop_%d" % _placements.size())),
				"sprite_id": sid,
				"world_x": wx,
				"world_y": wy,
				"flip_x": flip_x,
				"region": reg,
				"draw_rect": draw_rect,
				"cull_min_x": left_x,
				"cull_max_x": left_x + w,
				"has_glow": false,
			}

			var glow_v: Variant = pd.get("glow", null)
			if glow_v is Dictionary and not (glow_v as Dictionary).is_empty():
				var gd := glow_v as Dictionary
				var gsid := str(gd.get("sprite_id", "")).strip_edges()
				if _sprites.has(gsid):
					var greg: Rect2 = _sprites[gsid]
					var ganc_v: Variant = gd.get("anchor_px", [greg.size.x * 0.5, greg.size.y * 0.5])
					var ganc := Vector2(
						float(ganc_v[0]) if (ganc_v is Array and (ganc_v as Array).size() >= 2) else greg.size.x * 0.5,
						float(ganc_v[1]) if (ganc_v is Array and (ganc_v as Array).size() >= 2) else greg.size.y * 0.5
					)
					var gsc_v: Variant = gd.get("scale", [1.0, 1.0])
					var gsc := Vector2(
						float(gsc_v[0]) if (gsc_v is Array and (gsc_v as Array).size() >= 2) else 1.0,
						float(gsc_v[1]) if (gsc_v is Array and (gsc_v as Array).size() >= 2) else 1.0
					)
					var gwx := float(gd.get("world_x", wx))
					var gwy := float(gd.get("world_y", wy))
					var gw := greg.size.x * gsc.x
					var gh := greg.size.y * gsc.y
					var g_left := gwx - ganc.x * gsc.x
					var g_top := gwy - ganc.y * gsc.y
					var p_amp := clampf(float(gd.get("pulse_amp", 0.0)), 0.0, 0.25)
					if p_amp > 0.001:
						_has_pulse = true
					entry["has_glow"] = true
					entry["glow_region"] = greg
					entry["glow_rect"] = Rect2(g_left, g_top, gw, gh)
					entry["glow_world_pos"] = Vector2(gwx, gwy)
					entry["glow_alpha"] = clampf(float(gd.get("alpha", 0.90)), 0.05, 1.0)
					entry["glow_pulse_amp"] = p_amp
					entry["glow_pulse_freq_hz"] = maxf(0.05, float(gd.get("pulse_freq_hz", 0.42)))
					entry["glow_phase"] = float(gd.get("phase", 0.0))
					entry["cull_min_x"] = minf(float(entry["cull_min_x"]), g_left)
					entry["cull_max_x"] = maxf(float(entry["cull_max_x"]), g_left + gw)

			_placements.append(entry)

	_active = not _placements.is_empty()
	visible = _active
	queue_redraw()


func clear_props() -> void:
	_atlas_tex = null
	_sprites.clear()
	_placements.clear()
	_elapsed_s = 0.0
	_active = false
	_has_pulse = false
	visible = false
	queue_redraw()


func step(delta: float) -> void:
	if not _active:
		return
	_elapsed_s += maxf(0.0, delta)
	if _has_pulse:
		queue_redraw()


func get_prop_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pl in _placements:
		var item: Dictionary = {
			"id": str(pl["id"]),
			"sprite_id": str(pl["sprite_id"]),
			"world_x": float(pl["world_x"]),
			"world_y": float(pl["world_y"]),
			"flip_x": bool(pl["flip_x"]),
			"z_index": z_index,
			"has_glow": bool(pl["has_glow"]),
		}
		if bool(pl["has_glow"]):
			item["glow_world_pos"] = pl["glow_world_pos"]
			item["glow_rect"] = pl["glow_rect"]
		out.append(item)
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
	# Pass 1: Crisp architectural props (e.g. streetlamp poles/domes)
	for pl in _placements:
		if float(pl["cull_max_x"]) < cull_x.x or float(pl["cull_min_x"]) > cull_x.y:
			continue
		var dr: Rect2 = pl["draw_rect"] as Rect2
		var reg: Rect2 = pl["region"] as Rect2
		if bool(pl["flip_x"]):
			draw_set_transform(Vector2(dr.end.x, dr.position.y), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect_region(_atlas_tex, Rect2(0.0, 0.0, dr.size.x, dr.size.y), reg, Color.WHITE, false)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_texture_rect_region(_atlas_tex, dr, reg, Color.WHITE, false)
	# Pass 2: Subtle localized pale-yellow diffuser glows on the SAME atlas texture (still 1 Draw Call!)
	for pl in _placements:
		if not bool(pl["has_glow"]):
			continue
		if float(pl["cull_max_x"]) < cull_x.x or float(pl["cull_min_x"]) > cull_x.y:
			continue
		var base_a: float = pl["glow_alpha"]
		var amp: float = pl["glow_pulse_amp"]
		var alpha := base_a
		if amp > 0.001:
			var freq: float = pl["glow_pulse_freq_hz"]
			var ph: float = pl["glow_phase"]
			alpha = clampf(base_a + sin((_elapsed_s * freq + ph) * TAU) * amp, 0.05, 1.0)
		draw_texture_rect_region(_atlas_tex, pl["glow_rect"] as Rect2, pl["glow_region"] as Rect2, Color(1.0, 1.0, 1.0, alpha), false)
