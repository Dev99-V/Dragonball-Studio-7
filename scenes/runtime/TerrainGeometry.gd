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
		key = hash([key, float(kn_h.get("x", 0.0)), float(kn_h.get("y", 0.0))])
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
			if (dy >= 48.0 and slope > 0.65) or (dy >= 24.0 and slope >= 1.25):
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
	ground_y: float
) -> bool:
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
