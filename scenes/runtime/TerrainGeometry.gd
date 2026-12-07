class_name TerrainGeometry
extends RefCounted
## Pure piecewise-linear & stepped 2D terrain geometry module extracted from ArenaSandbox.gd.
## Handles floor_profile sampling, organic cliffs (downhill + uphill), solid step blockers,
## horizontal movement clamping, projectile terrain LOS, and cliff clear-out.


static func sample_floor_profile_y(floor_profile: Array, world_x: float, fallback_ground_y: float) -> float:
	if floor_profile.is_empty():
		return fallback_ground_y
	if world_x <= float(floor_profile[0]["x"]):
		return float(floor_profile[0]["y"])
	for i in range(floor_profile.size() - 1):
		var a: Dictionary = floor_profile[i]
		var b: Dictionary = floor_profile[i + 1]
		var ax := float(a["x"])
		var bx := float(b["x"])
		if world_x <= bx:
			if bx <= ax + 0.0001:
				return float(b["y"])
			var t := clampf((world_x - ax) / (bx - ax), 0.0, 1.0)
			return lerpf(float(a["y"]), float(b["y"]), t)
	return float(floor_profile[floor_profile.size() - 1]["y"])


static func floor_profile_slope_at(floor_profile: Array, world_x: float) -> float:
	if floor_profile.size() < 2:
		return 0.0
	if world_x <= float(floor_profile[0]["x"]):
		return 0.0
	for i in range(floor_profile.size() - 1):
		var a: Dictionary = floor_profile[i]
		var b: Dictionary = floor_profile[i + 1]
		var ax := float(a["x"])
		var bx := float(b["x"])
		if world_x <= bx:
			return absf(float(b["y"]) - float(a["y"])) / maxf(1.0, bx - ax)
	return 0.0


static func is_floor_profile_walkable_at(floor_profile: Array, world_x: float) -> bool:
	if floor_profile.size() < 2:
		return false
	if world_x <= float(floor_profile[0]["x"]):
		return bool(floor_profile[0].get("walkable", false))
	for i in range(floor_profile.size() - 1):
		var a: Dictionary = floor_profile[i]
		var b: Dictionary = floor_profile[i + 1]
		if world_x <= float(b["x"]):
			return bool(a.get("walkable", false)) and bool(b.get("walkable", false))
	return bool(floor_profile[floor_profile.size() - 1].get("walkable", false))


static func compute_cache_key(
	map_id: String,
	has_ext: bool,
	fixed_single: bool,
	map_left_x: float,
	map_right_x: float,
	ground_y: float,
	step_configs: Array,
	floor_profile: Array
) -> int:
	var key: int = hash(map_id) ^ (1 if has_ext else 0) ^ (2 if fixed_single else 0) ^ hash(map_left_x) ^ hash(map_right_x) ^ hash(ground_y) ^ (step_configs.size() * 97) ^ (floor_profile.size() * 193)
	for st_h in step_configs:
		key = hash([key, float(st_h.get("drop_x", 0.0)), float(st_h.get("wall_x", 0.0)), float(st_h.get("drop_y", 0.0))])
	for kn_h in floor_profile:
		key = hash([key, float(kn_h.get("x", 0.0)), float(kn_h.get("y", 0.0)), bool(kn_h.get("walkable", false))])
	return key


static func build_sections_and_specs(
	has_ext: bool,
	map_left_x: float,
	map_right_x: float,
	ground_y: float,
	step_configs: Array,
	floor_profile: Array
) -> Dictionary:
	var sections: Array = []
	var specs: Array[Dictionary] = []
	if not floor_profile.is_empty():
		for i in range(floor_profile.size() - 1):
			var a: Dictionary = floor_profile[i]
			var b: Dictionary = floor_profile[i + 1]
			var ax := float(a["x"])
			var ay := float(a["y"])
			var bx := float(b["x"])
			var by := float(b["y"])
			var dy := absf(by - ay)
			var slope := dy / maxf(1.0, bx - ax)
			sections.append({"left_x": ax, "right_x": bx, "ground_y": minf(ay, by)})
			var is_walkable_seg := bool(a.get("walkable", false)) and bool(b.get("walkable", false))
			if (not is_walkable_seg) and ((dy >= 48.0 and slope > 0.65) or (dy >= 24.0 and slope >= 1.25)):
				specs.append({"drop_x": ax, "wall_x": bx, "upper_y": ay, "lower_y": by})
		if sections.is_empty():
			sections.append({"left_x": map_left_x, "right_x": map_right_x, "ground_y": ground_y})
		return {"sections": sections, "specs": specs}
	if not has_ext:
		sections.append({"left_x": map_left_x, "right_x": map_right_x, "ground_y": ground_y})
		return {"sections": sections, "specs": specs}
	var prev_x := map_left_x
	var prev_y := ground_y
	for st in step_configs:
		var dx := float(st["drop_x"])
		var lower_y := ground_y + float(st["drop_y"])
		sections.append({"left_x": prev_x, "right_x": dx, "ground_y": prev_y})
		specs.append({"drop_x": dx, "wall_x": float(st["wall_x"]), "upper_y": prev_y, "lower_y": lower_y})
		prev_x = dx
		prev_y = lower_y
	sections.append({"left_x": prev_x, "right_x": map_right_x, "ground_y": prev_y})
	return {"sections": sections, "specs": specs}


static func step_wall_x_at_y(spec: Dictionary, y: float) -> float:
	var drop_x := float(spec["drop_x"])
	var wall_x := float(spec["wall_x"])
	var upper_y := float(spec["upper_y"])
	var lower_y := float(spec["lower_y"])
	if lower_y >= upper_y:
		if y <= upper_y:
			return drop_x
		if y >= lower_y:
			return wall_x
		var t_dn := (y - upper_y) / maxf(1.0, lower_y - upper_y)
		return lerpf(drop_x, wall_x, t_dn)
	if y <= lower_y:
		return wall_x
	if y >= upper_y:
		return drop_x
	var t_up := (y - lower_y) / maxf(1.0, upper_y - lower_y)
	return lerpf(wall_x, drop_x, t_up)


static func ground_y_at(world_x: float, floor_profile: Array, has_ext: bool, step_configs: Array, ground_y: float) -> float:
	if not floor_profile.is_empty():
		return sample_floor_profile_y(floor_profile, world_x, ground_y)
	if not has_ext:
		return ground_y
	var y := ground_y
	for st in step_configs:
		if world_x < float(st["drop_x"]):
			return y
		y = ground_y + float(st["drop_y"])
	return y


static func terrain_surface_y_at(world_x: float, floor_profile: Array, has_ext: bool, step_configs: Array, ground_y: float) -> float:
	if not floor_profile.is_empty():
		return sample_floor_profile_y(floor_profile, world_x, ground_y)
	if not has_ext:
		return ground_y
	var prev_y := ground_y
	for st in step_configs:
		var drop_x := float(st["drop_x"])
		var wall_x := float(st["wall_x"])
		var lower_y := ground_y + float(st["drop_y"])
		if world_x <= drop_x:
			return prev_y
		if world_x < wall_x and wall_x > drop_x:
			var frac := (world_x - drop_x) / (wall_x - drop_x)
			return lerpf(prev_y, lower_y, frac)
		prev_y = lower_y
	return prev_y


static func terrain_blocks_segment(
	from_pos: Vector2,
	to_pos: Vector2,
	floor_profile: Array,
	specs: Array[Dictionary],
	has_ext: bool,
	step_configs: Array,
	ground_y: float,
	platforms: Array = []
) -> bool:
	if not platforms.is_empty():
		for plat in platforms:
			if plat is Dictionary:
				if segment_intersects_solid_platform(from_pos, to_pos, plat as Dictionary):
					return true
	if from_pos.y > terrain_surface_y_at(from_pos.x, floor_profile, has_ext, step_configs, ground_y) + 0.001:
		return true
	if to_pos.y >= terrain_surface_y_at(to_pos.x, floor_profile, has_ext, step_configs, ground_y):
		return true
	if not floor_profile.is_empty():
		var dx_p := to_pos.x - from_pos.x
		if absf(dx_p) <= 0.0001:
			return maxf(from_pos.y, to_pos.y) >= sample_floor_profile_y(floor_profile, from_pos.x, ground_y)
		var min_px := minf(from_pos.x, to_pos.x)
		var max_px := maxf(from_pos.x, to_pos.x)
		for knot in floor_profile:
			var kx := float(knot["x"])
			if kx > min_px and kx < max_px:
				var tk := (kx - from_pos.x) / dx_p
				var yk := lerpf(from_pos.y, to_pos.y, tk)
				if yk >= float(knot["y"]):
					return true
		return false
	if specs.is_empty():
		return false
	var dx := to_pos.x - from_pos.x
	if absf(dx) <= 0.0001:
		return maxf(from_pos.y, to_pos.y) >= terrain_surface_y_at(from_pos.x, floor_profile, has_ext, step_configs, ground_y)
	var min_sx := minf(from_pos.x, to_pos.x)
	var max_sx := maxf(from_pos.x, to_pos.x)
	for spec in specs:
		var drop_x := float(spec["drop_x"])
		var wall_x := float(spec["wall_x"])
		var upper_y := float(spec["upper_y"])
		var lower_y := float(spec["lower_y"])
		if drop_x > min_sx and drop_x < max_sx:
			var t_drop := (drop_x - from_pos.x) / dx
			if lerpf(from_pos.y, to_pos.y, t_drop) >= upper_y:
				return true
		if wall_x > min_sx and wall_x < max_sx:
			var t_wall := (wall_x - from_pos.x) / dx
			if lerpf(from_pos.y, to_pos.y, t_wall) >= lower_y:
				return true
	return false


static func can_cross_terrain_step(specs: Array[Dictionary], from_x: float, to_x: float, foot_y: float, flying: bool = false) -> bool:
	var min_x := minf(from_x, to_x)
	var max_x := maxf(from_x, to_x)
	var clearance := 0.0 if flying else 2.0
	for spec in specs:
		var drop_x := float(spec["drop_x"])
		var upper_y := float(spec["upper_y"])
		var lower_y := float(spec["lower_y"])
		if lower_y > upper_y:
			var wall_x := step_wall_x_at_y(spec, foot_y)
			var guard_x := wall_x + 52.0 if not flying else wall_x
			if to_x < from_x and min_x <= guard_x and max_x >= drop_x:
				if foot_y > upper_y - clearance:
					return false
		elif lower_y < upper_y:
			var guard_lx := drop_x - 52.0 if not flying else drop_x
			if to_x > from_x and min_x <= drop_x and max_x >= guard_lx:
				if foot_y > lower_y - clearance:
					return false
	return true


const CREST_LIP_STEP_PX := 14.0


static func resolve_terrain_horizontal_move(
	specs: Array[Dictionary],
	from_x: float,
	raw_target_x: float,
	foot_y: float,
	flying: bool,
	min_bound: float,
	max_bound: float,
	body_half_w: float = 0.0
) -> float:
	var target_x := clampf(raw_target_x, min_bound, max_bound)
	if is_equal_approx(from_x, target_x):
		return target_x
	var clearance := 0.0 if flying else 2.0
	var base_pad := 0.0 if flying else clampf(body_half_w * 0.65, 14.0, 48.0)
	if target_x < from_x:
		for i in range(specs.size() - 1, -1, -1):
			var spec: Dictionary = specs[i]
			var drop_x := float(spec["drop_x"])
			var upper_y := float(spec["upper_y"])
			var lower_y := float(spec["lower_y"])
			if lower_y > upper_y and foot_y > upper_y - clearance:
				var wall_x_at_foot := step_wall_x_at_y(spec, foot_y)
				var height_ratio := clampf((foot_y - upper_y) / maxf(1.0, lower_y - upper_y), 0.25, 1.0)
				var eff_pad := base_pad * height_ratio
				var wall_stop_x := wall_x_at_foot + eff_pad
				if from_x >= wall_stop_x and target_x < wall_stop_x:
					target_x = maxf(target_x, wall_stop_x)
				elif from_x >= drop_x and target_x < from_x and from_x < wall_stop_x:
					# Allow smooth lip-mantle onto upper plateau when already within CREST_LIP_STEP_PX of the top crest
					# (eliminates dead-zone snag when landing near a rounded mound crest).
					if foot_y > upper_y + CREST_LIP_STEP_PX:
						target_x = from_x
	else:
		for spec in specs:
			var edge_x := float(spec["drop_x"])
			var wall_x := float(spec["wall_x"])
			var left_y := float(spec["upper_y"])
			var right_y := float(spec["lower_y"])
			if right_y < left_y and foot_y > right_y - clearance:
				var stop_x := (edge_x - base_pad) if from_x <= edge_x - base_pad else (edge_x - 0.01)
				if from_x < edge_x and target_x > stop_x:
					target_x = minf(target_x, stop_x)
				elif from_x >= edge_x and from_x <= wall_x and target_x > from_x:
					# Allow smooth lip-mantle onto upper plateau when already within CREST_LIP_STEP_PX of the top crest.
					if foot_y > right_y + CREST_LIP_STEP_PX:
						var rise_t := clampf((left_y - foot_y) / maxf(1.0, left_y - right_y), 0.0, 1.0)
						var surf_x := lerpf(edge_x, wall_x, rise_t)
						target_x = minf(target_x, maxf(from_x, surf_x - 2.0))
	return clampf(target_x, min_bound, max_bound)


static func clear_descending_cliff_x(specs: Array[Dictionary], pos_x: float, post_y: float, min_x: float, max_x: float) -> float:
	var out_x := pos_x
	for spec in specs:
		var drop_x := float(spec["drop_x"])
		var wall_x := float(spec["wall_x"])
		var upper_y := float(spec["upper_y"])
		var lower_y := float(spec["lower_y"])
		if lower_y > upper_y:
			var clear_x := step_wall_x_at_y(spec, post_y) + 6.0
			if post_y > upper_y + 10.0 and out_x >= drop_x and out_x < clear_x:
				out_x = minf(max_x, clear_x)
		elif lower_y < upper_y:
			var clear_lx := step_wall_x_at_y(spec, post_y) - 6.0
			if post_y > lower_y + 10.0 and out_x > clear_lx and out_x <= wall_x:
				out_x = maxf(min_x, clear_lx)
	return out_x


static func get_platform_walk_span(plat: Dictionary) -> Vector2:
	var px := float(plat.get("x", 0.0))
	var pw := maxf(8.0, float(plat.get("w", 64.0)))
	var inset_l := maxf(0.0, float(plat.get("solid_inset_left_px", 0.0)))
	var inset_r := maxf(0.0, float(plat.get("solid_inset_right_px", 0.0)))
	if inset_l + inset_r < pw - 16.0:
		return Vector2(px + inset_l, px + pw - inset_r)
	return Vector2(px, px + pw)


static func get_platform_thickness(plat: Dictionary) -> float:
	return clampf(float(plat.get("thickness_px", 56.0)), 12.0, 240.0)


static func is_sloped_platform(plat: Dictionary) -> bool:
	return plat.has("y_left") and plat.has("y_right") and not is_equal_approx(float(plat["y_left"]), float(plat["y_right"]))


static func get_platform_top_y_at(plat: Dictionary, world_x: float) -> float:
	var yl := float(plat.get("y_left", plat.get("y", 0.0)))
	var yr := float(plat.get("y_right", plat.get("y", yl)))
	if is_equal_approx(yl, yr):
		return yl
	var span := get_platform_walk_span(plat)
	var t := clampf((world_x - span.x) / maxf(1.0, span.y - span.x), 0.0, 1.0)
	return lerpf(yl, yr, t)


static func get_platform_bot_y_at(plat: Dictionary, world_x: float) -> float:
	return get_platform_top_y_at(plat, world_x) + get_platform_thickness(plat)


static func get_solid_platform_rect(plat: Dictionary) -> Rect2:
	if bool(plat.get("one_way", true)):
		return Rect2()
	var span := get_platform_walk_span(plat)
	var yl := float(plat.get("y_left", plat.get("y", 0.0)))
	var yr := float(plat.get("y_right", plat.get("y", yl)))
	var py := minf(yl, yr)
	var ph := get_platform_thickness(plat) + absf(yr - yl)
	return Rect2(span.x, py, maxf(8.0, span.y - span.x), ph)


static func segment_intersects_solid_platform(p0: Vector2, p1: Vector2, plat: Dictionary) -> bool:
	if bool(plat.get("one_way", true)):
		return false
	var span := get_platform_walk_span(plat)
	var w := span.y - span.x
	if w <= 0.0:
		return false
	var th := get_platform_thickness(plat)
	var yl := float(plat.get("y_left", plat.get("y", 0.0)))
	var yr := float(plat.get("y_right", plat.get("y", yl)))
	if is_equal_approx(yl, yr):
		return segment_intersects_rect(p0, p1, Rect2(span.x, yl, w, th))
	# Exact affine vertical shear maps the sloped parallelogram to an axis-aligned Rect2(span.x, 0, w, th)
	var slope := (yr - yl) / w
	var q0 := Vector2(p0.x, p0.y - (yl + slope * (p0.x - span.x)))
	var q1 := Vector2(p1.x, p1.y - (yl + slope * (p1.x - span.x)))
	return segment_intersects_rect(q0, q1, Rect2(span.x, 0.0, w, th))


static func is_standing_on_one_way_platform(platforms: Array, pos_x: float, foot_y: float) -> bool:
	for plat in platforms:
		if not (plat is Dictionary):
			continue
		var pd := plat as Dictionary
		if not bool(pd.get("one_way", true)):
			continue
		var span := get_platform_walk_span(pd)
		var py := get_platform_top_y_at(pd, pos_x)
		if pos_x >= span.x - 10.0 and pos_x <= span.y + 10.0 and absf(foot_y - py) <= 6.0:
			return true
	return false


static func resolve_solid_platforms_horizontal(
	platforms: Array,
	from_x: float,
	raw_target_x: float,
	foot_y: float,
	body_half_w: float,
	body_h: float,
	min_bound: float,
	max_bound: float
) -> float:
	var target_x := clampf(raw_target_x, min_bound, max_bound)
	if platforms.is_empty() or is_equal_approx(from_x, target_x):
		return target_x
	var hw := clampf(body_half_w, 16.0, 96.0)
	var bh := clampf(body_h, 48.0, 260.0)
	var head_y := foot_y - bh
	for plat in platforms:
		if not (plat is Dictionary):
			continue
		var pd := plat as Dictionary
		if bool(pd.get("one_way", true)):
			continue
		var span := get_platform_walk_span(pd)
		if span.y <= span.x:
			continue
		var sloped := is_sloped_platform(pd)
		var eff_hw := clampf(body_half_w * 0.65, 14.0, 22.0) if (sloped or bool(pd.get("elevated_beam", false))) else hw
		if not sloped:
			var top_y := get_platform_top_y_at(pd, span.x)
			var bot_y := top_y + get_platform_thickness(pd)
			var top_grace := 14.0 if bool(pd.get("elevated_beam", false)) else 3.0
			if foot_y <= top_y + top_grace or head_y >= bot_y - 3.0:
				continue
			if target_x > from_x:
				var stop_l := span.x - eff_hw
				if from_x <= stop_l + 6.0 and target_x > stop_l:
					target_x = minf(target_x, stop_l)
				elif from_x > stop_l + 6.0 and from_x <= span.x + 6.0:
					target_x = from_x
			else:
				var stop_r := span.y + eff_hw
				if from_x >= stop_r - 6.0 and target_x < stop_r:
					target_x = maxf(target_x, stop_r)
				elif from_x < stop_r - 6.0 and from_x >= span.y - 6.0:
					target_x = from_x
		else:
			# Exact sloped solid beam horizontal check (zero AABB excess air box!)
			if target_x > from_x:
				var lead_from := from_x + eff_hw
				var lead_to := target_x + eff_hw
				if lead_to <= span.x or (from_x - eff_hw) >= span.y:
					continue
				# Check entry into left end face
				var yl := get_platform_top_y_at(pd, span.x)
				var bl := yl + get_platform_thickness(pd)
				if lead_from <= span.x + 6.0 and lead_to > span.x and foot_y > yl + 14.0 and head_y < bl - 3.0:
					target_x = minf(target_x, span.x - eff_hw)
					continue
				# Check sideways penetration into sloped beam interior across fighter span
				var probe_x := clampf(lead_to, span.x, span.y)
				var pt := get_platform_top_y_at(pd, probe_x)
				var pb := pt + get_platform_thickness(pd)
				var center_t := get_platform_top_y_at(pd, clampf(target_x, span.x, span.y))
				var standing_on_top := (foot_y <= pt + 18.0) or (foot_y <= center_t + 18.0)
				if (not standing_on_top) and head_y < pb - 2.0 and foot_y > pt + 14.0:
					target_x = from_x
			else:
				var lead_from_l := from_x - eff_hw
				var lead_to_l := target_x - eff_hw
				if lead_to_l >= span.y or (from_x + eff_hw) <= span.x:
					continue
				# Check entry into right end face
				var yr := get_platform_top_y_at(pd, span.y)
				var br := yr + get_platform_thickness(pd)
				if lead_from_l >= span.y - 6.0 and lead_to_l < span.y and foot_y > yr + 14.0 and head_y < br - 3.0:
					target_x = maxf(target_x, span.y + eff_hw)
					continue
				# Check sideways penetration into sloped beam interior across fighter span
				var probe_xl := clampf(lead_to_l, span.x, span.y)
				var ptl := get_platform_top_y_at(pd, probe_xl)
				var pbl := ptl + get_platform_thickness(pd)
				var center_tl := get_platform_top_y_at(pd, clampf(target_x, span.x, span.y))
				var standing_on_top_l := (foot_y <= ptl + 18.0) or (foot_y <= center_tl + 18.0)
				if (not standing_on_top_l) and head_y < pbl - 2.0 and foot_y > ptl + 14.0:
					target_x = from_x
	return clampf(target_x, min_bound, max_bound)


static func resolve_solid_platforms_vertical_up(
	platforms: Array,
	pos_x: float,
	prev_foot_y: float,
	next_foot_y: float,
	body_half_w: float,
	body_h: float
) -> Dictionary:
	var out_y := next_foot_y
	var hit := false
	if platforms.is_empty() or next_foot_y >= prev_foot_y:
		return {"foot_y": out_y, "hit_ceiling": false}
	var hw := clampf(body_half_w, 12.0, 22.0)
	var bh := clampf(body_h, 48.0, 260.0)
	var prev_head := prev_foot_y - bh
	var next_head := next_foot_y - bh
	for plat in platforms:
		if not (plat is Dictionary):
			continue
		var pd := plat as Dictionary
		if bool(pd.get("one_way", true)):
			continue
		var span := get_platform_walk_span(pd)
		if span.y <= span.x:
			continue
		var eff_hw := clampf(body_half_w * 0.65, 10.0, 18.0) if (is_sloped_platform(pd) or bool(pd.get("elevated_beam", false))) else hw
		if (pos_x + eff_hw) <= span.x + 2.0 or (pos_x - eff_hw) >= span.y - 2.0:
			continue
		var x_lo := clampf(pos_x - eff_hw, span.x, span.y)
		var x_hi := clampf(pos_x + eff_hw, span.x, span.y)
		var bot_y := maxf(get_platform_bot_y_at(pd, x_lo), get_platform_bot_y_at(pd, x_hi))
		# Head was below (or touching) slab underside and tried to move upward into/through slab
		if prev_head >= bot_y - 16.0 and next_head < bot_y:
			var clamp_foot := bot_y + bh
			if not hit or clamp_foot > out_y:
				out_y = clamp_foot
				hit = true
	return {"foot_y": out_y, "hit_ceiling": hit}


static func resolve_solid_platforms_vertical_down(
	platforms: Array,
	pos_x: float,
	prev_foot_y: float,
	next_foot_y: float,
	_body_half_w: float
) -> Dictionary:
	var out_y := next_foot_y
	var hit := false
	if platforms.is_empty() or next_foot_y < prev_foot_y:
		return {"foot_y": out_y, "hit_floor": false}
	const FOOT_EDGE_PAD := 4.0
	for plat in platforms:
		if not (plat is Dictionary):
			continue
		var pd := plat as Dictionary
		if bool(pd.get("one_way", true)):
			continue
		var span := get_platform_walk_span(pd)
		if span.y <= span.x:
			continue
		if pos_x < span.x - FOOT_EDGE_PAD or pos_x > span.y + FOOT_EDGE_PAD:
			continue
		var top_y := get_platform_top_y_at(pd, pos_x)
		var prev_tol := 18.0 if is_sloped_platform(pd) else 12.0
		if prev_foot_y <= top_y + prev_tol and next_foot_y >= top_y:
			if not hit or top_y < out_y:
				out_y = top_y
				hit = true
	return {"foot_y": out_y, "hit_floor": hit}


static func segment_intersects_rect(p0: Vector2, p1: Vector2, rect: Rect2) -> bool:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	if rect.has_point(p0) or rect.has_point(p1):
		return true
	var d := p1 - p0
	var tmin := 0.0
	var tmax := 1.0
	if absf(d.x) < 1e-6:
		if p0.x < rect.position.x or p0.x > rect.end.x:
			return false
	else:
		var inv_x := 1.0 / d.x
		var tx1 := (rect.position.x - p0.x) * inv_x
		var tx2 := (rect.end.x - p0.x) * inv_x
		tmin = maxf(tmin, minf(tx1, tx2))
		tmax = minf(tmax, maxf(tx1, tx2))
		if tmax < tmin:
			return false
	if absf(d.y) < 1e-6:
		if p0.y < rect.position.y or p0.y > rect.end.y:
			return false
	else:
		var inv_y := 1.0 / d.y
		var ty1 := (rect.position.y - p0.y) * inv_y
		var ty2 := (rect.end.y - p0.y) * inv_y
		tmin = maxf(tmin, minf(ty1, ty2))
		tmax = minf(tmax, maxf(ty1, ty2))
		if tmax < tmin:
			return false
	return tmax >= 0.0 and tmin <= 1.0
