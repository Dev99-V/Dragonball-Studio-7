class_name CameraFollowController
extends RefCounted
## Camera framing & critically damped vertical follow controller extracted from ArenaSandbox.gd.


static func update_follow_camera(arena: Node2D, delta: float = -1.0) -> void:
	var cam := arena.get("_arena_camera") as Camera2D
	if cam == null:
		return
	var vis: Vector2 = arena.call("_get_visible_logic_size")
	var has_ext: bool = bool(arena.call("_has_extended_terrain_steps"))
	var fixed_single: bool = bool(arena.get("_fixed_single_view_map"))
	var use_world := has_ext or fixed_single
	var vp_w: float = float(arena.get("viewport_width"))
	var vp_h: float = float(arena.get("viewport_height"))
	var left_b: float = float(arena.get("_map_left_x")) if use_world else 0.0
	var right_b: float = float(arena.get("_map_right_x")) if use_world else vp_w
	var top_b: float = float(arena.get("_map_top_y")) if use_world else 0.0
	var bottom_b: float = float(arena.get("_map_bottom_y")) if use_world else vp_h
	var map_w := maxf(1.0, right_b - left_b)
	var map_h := maxf(1.0, bottom_b - top_b)

	var cam_zoom := maxf(1.0, maxf(vis.x / map_w, vis.y / map_h)) if use_world else 1.0
	cam.zoom = Vector2(cam_zoom, cam_zoom)

	var eff_half_w := (vis.x / cam_zoom) * 0.5
	var eff_half_h := (vis.y / cam_zoom) * 0.5
	var min_cam_x := left_b + eff_half_w
	var max_cam_x := right_b - eff_half_w
	var min_cam_y := top_b + eff_half_h
	var max_cam_y := bottom_b - eff_half_h

	var pnode := arena.get("player_node") as Node2D
	var field_on := bool(arena.get("field_mode_enabled"))
	var target_x := pnode.position.x if pnode != null else ((left_b + right_b) * 0.5 if fixed_single else ((left_b + eff_half_w) if field_on else vp_w * 0.5))
	var cam_x := (left_b + right_b) * 0.5 if min_cam_x >= max_cam_x else clampf(target_x, min_cam_x, max_cam_x)

	var base_cam_y := (top_b + bottom_b) * 0.5 if fixed_single else vp_h * 0.5
	var target_y := base_cam_y
	var vert_cfg: Dictionary = arena.get("_camera_vertical_follow_cfg")
	var g_y: float = float(arena.get("ground_y"))
	var has_vert_cfg := (not fixed_single) and bool(vert_cfg.get("enabled", false))
	if has_vert_cfg:
		var py_off := float(vert_cfg.get("player_y_offset_px", -135.0))
		var cfg_min_y := maxf(min_cam_y, float(vert_cfg.get("min_cam_y", min_cam_y)))
		var cfg_max_y := minf(max_cam_y, float(vert_cfg.get("max_cam_y", max_cam_y)))
		if cfg_max_y < cfg_min_y:
			cfg_max_y = cfg_min_y
		if pnode != null:
			var raw_ty := pnode.position.y + py_off
			if raw_ty < cfg_min_y:
				var sky_ratio := clampf(float(vert_cfg.get("sky_follow_ratio", 0.65)), 0.1, 1.0)
				target_y = maxf(min_cam_y, cfg_min_y + (raw_ty - cfg_min_y) * sky_ratio)
			else:
				target_y = clampf(raw_ty, cfg_min_y, cfg_max_y)
		else:
			target_y = clampf(g_y + py_off, cfg_min_y, cfg_max_y)
	elif (not fixed_single) and pnode != null:
		var follow_dy := 0.0
		if pnode.position.y > g_y:
			follow_dy = minf(60.0, (pnode.position.y - g_y) * 0.45)
		elif pnode.position.y < 180.0:
			follow_dy = maxf(-120.0, (pnode.position.y - 180.0) * 0.6)
		target_y = base_cam_y + follow_dy
	var desired_cam_y := (top_b + bottom_b) * 0.5 if min_cam_y >= max_cam_y else clampf(target_y, min_cam_y, max_cam_y)
	var cam_y := desired_cam_y
	var vel_y: float = float(arena.get("_camera_vel_y"))
	if delta > 0.0 and (not fixed_single) and min_cam_y < max_cam_y:
		var dt := minf(delta, 0.05)
		var omega := clampf(float(vert_cfg.get("smooth_omega", 15.0)) if has_vert_cfg else 15.0, 4.0, 30.0)
		var prev_cam_y := clampf(cam.position.y, min_cam_y, max_cam_y)
		var x_err := prev_cam_y - desired_cam_y
		var temp := (vel_y + omega * x_err) * dt
		var exp_f := exp(-omega * dt)
		vel_y = (vel_y - omega * temp) * exp_f
		cam_y = desired_cam_y + (x_err + temp) * exp_f
		if cam_y <= min_cam_y:
			cam_y = min_cam_y
			if vel_y < 0.0:
				vel_y = 0.0
		elif cam_y >= max_cam_y:
			cam_y = max_cam_y
			if vel_y > 0.0:
				vel_y = 0.0
		if absf(desired_cam_y - cam_y) < 0.35 and absf(vel_y) < 6.0:
			cam_y = desired_cam_y
			vel_y = 0.0
	else:
		vel_y = 0.0
	arena.set("_camera_vel_y", vel_y)
	cam.position = Vector2(cam_x, cam_y)


static func get_visible_world_x_bounds(arena: Node2D, margin_px: float = 240.0) -> Vector2:
	var cam := arena.get("_arena_camera") as Camera2D
	if cam == null or DisplayServer.get_name() == "headless":
		return Vector2(-999999.0, 999999.0)
	var vis: Vector2 = arena.call("_get_visible_logic_size")
	var zx := maxf(0.1, cam.zoom.x)
	var half_w := (vis.x / zx) * 0.5 + margin_px
	var cx := cam.position.x + cam.offset.x
	return Vector2(cx - half_w, cx + half_w)
