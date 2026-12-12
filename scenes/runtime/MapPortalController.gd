class_name MapPortalController
extends RefCounted
## World-space floating translucent frosted-glass map portal headers with proximity reveal (<= 20 px),
## strict click/tap-only-when-visible hit-testing, horizontal edge end-of-map auto-transition,
## and mid-map branch manual entrance controller.
## Follows DR7-Studio AGENTS.md Điều 7.3 & pipelines.md [PIPE-MAP] §5 (Owner 2026-12-01).

const EDGE_HEADER_HEIGHT_PX := 86.0
const BRANCH_HEADER_HEIGHT_PX := 88.0
const EDGE_HEADER_DEFAULT_ELEV_PX := 315.0
const BRANCH_HEADER_DEFAULT_ELEV_PX := 435.0
const PORTAL_PROXIMITY_REVEAL_PX := 20.0


static func _make_rounded_rect_pts(rect: Rect2, radius: float, segs: int = 6) -> PackedVector2Array:
	var r := clampf(radius, 2.0, minf(rect.size.x * 0.45, rect.size.y * 0.45))
	var pts := PackedVector2Array()
	var corners := [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r),
	]
	var start_angles := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for ci in range(4):
		var c: Vector2 = corners[ci]
		var a0: float = start_angles[ci]
		for si in range(segs + 1):
			var ang := a0 + (PI * 0.5) * (float(si) / float(segs))
			pts.append(c + Vector2(cos(ang) * r, sin(ang) * r))
	return pts


static func _format_header_title(_side: String, spec: Dictionary) -> String:
	return str(spec.get("target_display_name", spec.get("target_map_id", "Map tiếp theo")))


static func _draw_vector_arrow_icon(canvas: CanvasItem, center: Vector2, dir: String) -> void:
	# Crisp custom vector arrow polygon — zero missing-glyph tofu across Web/Android/iOS/Desktop!
	var pts := PackedVector2Array()
	if dir == "right":
		pts = PackedVector2Array([
			center + Vector2(-9.0, -3.5),
			center + Vector2(1.0, -3.5),
			center + Vector2(1.0, -8.5),
			center + Vector2(10.0, 0.0),
			center + Vector2(1.0, 8.5),
			center + Vector2(1.0, 3.5),
			center + Vector2(-9.0, 3.5),
		])
	elif dir == "left":
		pts = PackedVector2Array([
			center + Vector2(9.0, -3.5),
			center + Vector2(-1.0, -3.5),
			center + Vector2(-1.0, -8.5),
			center + Vector2(-10.0, 0.0),
			center + Vector2(-1.0, 8.5),
			center + Vector2(-1.0, 3.5),
			center + Vector2(9.0, 3.5),
		])
	elif dir == "down":
		# Down arrow for city/curb return entrances positioned below the walking line (Owner 1A)
		pts = PackedVector2Array([
			center + Vector2(-3.5, -9.0),
			center + Vector2(-3.5, 1.0),
			center + Vector2(-8.5, 1.0),
			center + Vector2(0.0, 10.0),
			center + Vector2(8.5, 1.0),
			center + Vector2(3.5, 1.0),
			center + Vector2(3.5, -9.0),
		])
	else:
		# Up arrow for mid-map branch trails
		pts = PackedVector2Array([
			center + Vector2(-3.5, 9.0),
			center + Vector2(-3.5, -1.0),
			center + Vector2(-8.5, -1.0),
			center + Vector2(0.0, -10.0),
			center + Vector2(8.5, -1.0),
			center + Vector2(3.5, -1.0),
			center + Vector2(3.5, 9.0),
		])
	var loop := pts.duplicate()
	loop.append(pts[0])
	canvas.draw_polyline(loop, Color(0.03, 0.08, 0.16, 0.94), 4.5, true)
	canvas.draw_colored_polygon(pts, Color(0.98, 1.0, 1.0, 1.0))


static func _get_player_body_world_rect(arena: Node2D) -> Rect2:
	var pnode := arena.get("player_node") as Node2D
	if pnode == null or not is_instance_valid(pnode):
		return Rect2()
	var fm: Variant = arena.get("field_manager")
	if bool(arena.get("field_mode_enabled")) and fm != null and (not bool(fm.get("player_spawned")) or bool(fm.get("player_dead"))):
		return Rect2()
	var player_rect: Rect2 = arena.call("get_fighter_body_rect", pnode, str(arena.get("active_character_id")), float(arena.get("char_scale")))
	if player_rect.size.x <= 1.0 or player_rect.size.y <= 1.0:
		var px := pnode.position.x
		var py := pnode.position.y
		var half_w := maxf(24.0, float(arena.get("walkable_min_x")) - float(arena.get("_map_left_x")))
		player_rect = Rect2(px - half_w, py - 96.0, half_w * 2.0, 96.0)
	return player_rect


static func _resolve_edge_dir(side: String, spec: Dictionary) -> String:
	if side == "left" or side == "right" or side == "top":
		return side
	if side.begins_with("edge_extra:"):
		var sd := str(spec.get("side", "right")).strip_edges().to_lower()
		if sd == "top":
			return "top"
		return "left" if sd == "left" else "right"
	return "entrance"


static func _is_edge_portal_side(side: String) -> bool:
	return side == "left" or side == "right" or side == "top" or side.begins_with("edge_extra:")


static func get_player_portal_distance_px(arena: Node2D, side: String, spec: Dictionary) -> float:
	var player_rect := _get_player_body_world_rect(arena)
	if player_rect.size.x <= 0.0:
		return 1e9
	var prect := get_portal_world_rect(arena, side, spec)
	var dx := 0.0
	if player_rect.end.x < prect.position.x:
		dx = prect.position.x - player_rect.end.x
	elif player_rect.position.x > prect.end.x:
		dx = player_rect.position.x - prect.end.x
	var edge_dir := _resolve_edge_dir(side, spec)
	if _is_edge_portal_side(side) and edge_dir != "top":
		# Horizontal edge portals reveal whether walking on ground or flying near the edge,
		# UNLESS explicit `portal_y` pins the portal to a specific vertical catwalk/canal level.
		if not spec.has("portal_y"):
			return dx
	var dy := 0.0
	if player_rect.end.y < prect.position.y:
		dy = prect.position.y - player_rect.end.y
	elif player_rect.position.y > prect.end.y:
		dy = player_rect.position.y - prect.end.y
	return maxf(dx, dy)


static func is_portal_header_visible(arena: Node2D, side: String, spec: Dictionary) -> bool:
	var stage_cfg: Dictionary = arena.get("stage_config")
	if not bool(stage_cfg.get("has_transition_header", false)):
		return false
	if spec.is_empty():
		return false
	var reveal_px := float(spec.get("reveal_distance_px", PORTAL_PROXIMITY_REVEAL_PX))
	return get_player_portal_distance_px(arena, side, spec) <= reveal_px


static func get_visible_portal_header_sides(arena: Node2D) -> Array[String]:
	var out: Array[String] = []
	var stage_cfg: Dictionary = arena.get("stage_config")
	if not bool(stage_cfg.get("has_transition_header", false)):
		return out
	var trans_cfg: Variant = stage_cfg.get("transitions", {})
	if not (trans_cfg is Dictionary):
		return out
	var tdict := trans_cfg as Dictionary
	for side_key in ["left", "right", "top"]:
		var val: Variant = tdict.get(side_key, null)
		if val is Dictionary and not (val as Dictionary).is_empty():
			if is_portal_header_visible(arena, side_key, val as Dictionary):
				out.append(side_key)
	var extra_edges: Variant = tdict.get("extra_edges", [])
	if extra_edges is Array:
		for xi in range((extra_edges as Array).size()):
			var xspec_v: Variant = (extra_edges as Array)[xi]
			if xspec_v is Dictionary and not (xspec_v as Dictionary).is_empty():
				var xspec := xspec_v as Dictionary
				var xside := "edge_extra:%s" % str(xspec.get("id", str(xi)))
				if is_portal_header_visible(arena, xside, xspec):
					out.append(xside)
	var ent_val: Variant = tdict.get("entrances", [])
	if ent_val is Array:
		for ei in range((ent_val as Array).size()):
			var espec_v: Variant = (ent_val as Array)[ei]
			if espec_v is Dictionary and not (espec_v as Dictionary).is_empty():
				var espec := espec_v as Dictionary
				var eside := "entrance:%s" % str(espec.get("id", str(ei)))
				if is_portal_header_visible(arena, eside, espec):
					out.append(eside)
	return out


static func get_header_world_rect(arena: Node2D, side: String, spec: Dictionary) -> Rect2:
	var left_x := float(arena.get("_map_left_x"))
	var right_x := float(arena.get("_map_right_x"))
	var top_y := float(arena.get("_map_top_y"))
	var badge_txt := _format_header_title(side, spec)
	var is_branch := side.begins_with("entrance:")
	var th := float(spec.get("header_height_px", BRANCH_HEADER_HEIGHT_PX if is_branch else EDGE_HEADER_HEIGHT_PX))
	var min_w := 290.0 if is_branch else 248.0
	var max_w := 424.0 if is_branch else 420.0
	var tw := float(spec.get("header_width_px", clampf(float(badge_txt.length()) * 11.8 + 96.0, min_w, max_w)))
	var bx := 0.0
	var gy := 0.0
	var edge_dir := _resolve_edge_dir(side, spec)
	if edge_dir == "top":
		var cx_t := float(spec.get("header_world_x", spec.get("world_x", (left_x + right_x) * 0.5)))
		bx = clampf(cx_t - tw * 0.5, left_x + 16.0, right_x - tw - 16.0)
		var by_t := float(spec.get("header_world_y", top_y + 150.0))
		return Rect2(bx, by_t, tw, th)
	if is_branch:
		var cx := float(spec.get("header_world_x", spec.get("world_x", 0.0)))
		var sample_x := clampf(float(spec.get("world_x", cx)), float(arena.get("walkable_min_x")), float(arena.get("walkable_max_x")))
		gy = float(spec.get("portal_y", float(arena.call("_ground_y_at", sample_x))))
		bx = clampf(cx - tw * 0.5, left_x + 12.0, right_x - tw - 12.0)
	else:
		var is_right := (edge_dir == "right")
		var sample_x := clampf((right_x - 32.0) if is_right else (left_x + 32.0), float(arena.get("walkable_min_x")), float(arena.get("walkable_max_x")))
		gy = float(spec.get("portal_y", float(arena.call("_ground_y_at", sample_x))))
		bx = (right_x - tw - 16.0) if is_right else (left_x + 16.0)
	var by := 0.0
	if bool(spec.get("header_below_floor", false)):
		var below_off := float(spec.get("header_below_offset_px", 42.0))
		var bottom_y := float(arena.get("_map_bottom_y"))
		by = clampf(gy + below_off, gy + 12.0, bottom_y - th - 14.0)
	else:
		var elev := float(spec.get("header_elev_px", BRANCH_HEADER_DEFAULT_ELEV_PX if is_branch else EDGE_HEADER_DEFAULT_ELEV_PX))
		by = clampf(gy - elev - th, top_y + 240.0, gy - th - 120.0)
	return Rect2(bx, by, tw, th)


static func _draw_frosted_glass_header_card(arena: Node2D, canvas: CanvasItem, side: String, spec: Dictionary, is_touching: bool) -> void:
	if not is_portal_header_visible(arena, side, spec):
		return
	var rect := get_header_world_rect(arena, side, spec)
	var is_branch := side.begins_with("entrance:")
	var anim_t := float(arena.get("_portal_anim_time_s"))
	var click_flash_s := float(arena.get("_portal_click_flash_s")) if str(arena.get("_portal_click_flash_side")) == side else 0.0
	var click_k := clampf(click_flash_s / 0.28, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(anim_t * 3.2)
	var corner_r := 22.0

	# 1. Soft translucent outer halo (crisp frosted silver-cyan click flash pulse on tap!)
	var halo_rect := rect.grow(4.0 + 3.0 * click_k)
	var halo_pts := _make_rounded_rect_pts(halo_rect, corner_r + 3.0)
	canvas.draw_colored_polygon(halo_pts, Color(0.76, 0.95, 1.0, (0.18 if is_touching else (0.10 + 0.03 * pulse)) + 0.22 * click_k))

	# 2. Pure see-through frosted glass plate (background scenery remains clearly visible underneath!)
	var main_pts := _make_rounded_rect_pts(rect, corner_r)
	canvas.draw_colored_polygon(main_pts, Color(0.86, 0.96, 1.0, (0.32 if is_touching else (0.22 + 0.04 * pulse)) + 0.16 * click_k))
	canvas.draw_colored_polygon(main_pts, Color(0.06, 0.13, 0.24, 0.24 if is_touching else 0.18))

	# 3. Upper frosted glass specular sheen band
	var top_gloss := Rect2(rect.position.x + 5.0, rect.position.y + 4.0, rect.size.x - 10.0, rect.size.y * 0.40)
	var gloss_pts := _make_rounded_rect_pts(top_gloss, 16.0)
	canvas.draw_colored_polygon(gloss_pts, Color(1.0, 1.0, 1.0, (0.24 if is_touching else 0.18) + 0.16 * click_k))

	# 4. Crisp frosted silver-white outer border + subtle inner rim (100% pure frosted glass per Owner!)
	var border_loop := main_pts.duplicate()
	border_loop.append(main_pts[0])
	var border_col := Color(0.95, 1.0, 1.0, 0.98) if (is_touching or click_k > 0.05) else Color(0.90, 0.97, 1.0, 0.86 + 0.08 * pulse)
	canvas.draw_polyline(border_loop, border_col, 2.5 + 0.8 * click_k, true)

	var inner_pts := _make_rounded_rect_pts(rect.grow(-3.0), corner_r - 3.0)
	var inner_loop := inner_pts.duplicate()
	inner_loop.append(inner_pts[0])
	canvas.draw_polyline(inner_loop, Color(1.0, 1.0, 1.0, 0.30 + 0.18 * click_k), 1.2, true)

	# 5. Crisp custom vector arrow + pure Vietnamese title + action hint
	var title_y := rect.position.y + rect.size.y * 0.50
	var sub_y := rect.position.y + rect.size.y * 0.79
	var arrow_y := rect.position.y + rect.size.y * 0.38
	var text_x := rect.position.x + 42.0
	var text_w := rect.size.x - 54.0
	var edge_dir := _resolve_edge_dir(side, spec)
	if edge_dir == "right":
		_draw_vector_arrow_icon(canvas, Vector2(rect.end.x - 28.0, arrow_y), "right")
		text_x = rect.position.x + 12.0
	elif edge_dir == "left":
		_draw_vector_arrow_icon(canvas, Vector2(rect.position.x + 28.0, arrow_y), "left")
	elif edge_dir == "top":
		_draw_vector_arrow_icon(canvas, Vector2(rect.position.x + 28.0, arrow_y), "up")
	else:
		var custom_dir := str(spec.get("arrow_dir", "up")).strip_edges()
		if custom_dir not in ["up", "down", "left", "right"]:
			custom_dir = "up"
		_draw_vector_arrow_icon(canvas, Vector2(rect.position.x + 28.0, arrow_y), custom_dir)

	var font := ThemeDB.fallback_font
	if font != null:
		var badge_txt := _format_header_title(side, spec)
		var is_interaction := not str(spec.get("interaction_action", "")).strip_edges().is_empty()
		var default_sub := "Chạm / bấm bảng để tương tác" if is_interaction else ("Chạm / bấm bảng để sang map" if is_branch else ("Bay chạm đỉnh cột hoặc chạm bảng" if edge_dir == "top" else "Chạm bảng hoặc đi hết mép"))
		var sub_txt := str(spec.get("subtitle", default_sub))
		canvas.draw_string_outline(font, Vector2(text_x, title_y), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, text_w, 23, 6, Color(0.03, 0.08, 0.16, 0.92))
		canvas.draw_string(font, Vector2(text_x, title_y), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, text_w, 23, Color(0.98, 1.0, 1.0, 1.0))
		canvas.draw_string_outline(font, Vector2(rect.position.x, sub_y), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, 4, Color(0.03, 0.08, 0.16, 0.88))
		canvas.draw_string(font, Vector2(rect.position.x, sub_y), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, Color(0.84, 0.98, 1.0, 0.96))


static func draw_single_world_frosted_portal(arena: Node2D, canvas: CanvasItem, side: String, spec: Dictionary, is_touching: bool) -> void:
	_draw_frosted_glass_header_card(arena, canvas, side, spec, is_touching)


static func draw_entrance_portal(arena: Node2D, canvas: CanvasItem, spec: Dictionary, is_touching: bool) -> void:
	var eside := "entrance:%s" % str(spec.get("id", "branch"))
	_draw_frosted_glass_header_card(arena, canvas, eside, spec, is_touching)


static func hit_test_portal_header(arena: Node2D, world_pos: Vector2) -> Dictionary:
	var stage_cfg: Dictionary = arena.get("stage_config")
	if not bool(stage_cfg.get("has_transition_header", false)):
		return {}
	var trans_cfg: Variant = stage_cfg.get("transitions", {})
	if not (trans_cfg is Dictionary):
		return {}
	var tdict := trans_cfg as Dictionary
	for side_key in ["left", "right", "top"]:
		var val: Variant = tdict.get(side_key, null)
		if val is Dictionary and not (val as Dictionary).is_empty():
			var spec := val as Dictionary
			# Strict proximity gate: ONLY clickable when header is currently visible (<= 20px)!
			if not is_portal_header_visible(arena, side_key, spec):
				continue
			if get_header_world_rect(arena, side_key, spec).has_point(world_pos):
				return {"side": side_key, "spec": spec}
	var extra_edges: Variant = tdict.get("extra_edges", [])
	if extra_edges is Array:
		for xi in range((extra_edges as Array).size()):
			var xspec_v: Variant = (extra_edges as Array)[xi]
			if xspec_v is Dictionary and not (xspec_v as Dictionary).is_empty():
				var xspec := xspec_v as Dictionary
				var xside := "edge_extra:%s" % str(xspec.get("id", str(xi)))
				if not is_portal_header_visible(arena, xside, xspec):
					continue
				if get_header_world_rect(arena, xside, xspec).has_point(world_pos):
					return {"side": xside, "spec": xspec}
	var ent_val: Variant = tdict.get("entrances", [])
	if ent_val is Array:
		for ei in range((ent_val as Array).size()):
			var espec_v: Variant = (ent_val as Array)[ei]
			if espec_v is Dictionary and not (espec_v as Dictionary).is_empty():
				var espec := espec_v as Dictionary
				var eside := "entrance:%s" % str(espec.get("id", str(ei)))
				if not is_portal_header_visible(arena, eside, espec):
					continue
				if get_header_world_rect(arena, eside, espec).has_point(world_pos):
					return {"side": eside, "spec": espec}
	return {}


static func get_portal_world_rect(arena: Node2D, side: String, spec: Dictionary) -> Rect2:
	if _resolve_edge_dir(side, spec) == "top":
		var pw_t := clampf(float(spec.get("portal_width_px", 240.0)), 64.0, 520.0)
		var ph_t := clampf(float(spec.get("portal_height_px", 160.0)), 48.0, 360.0)
		var left_t := float(arena.get("_map_left_x"))
		var right_t := float(arena.get("_map_right_x"))
		var cx_t := float(spec.get("world_x", (left_t + right_t) * 0.5))
		var py_t := float(spec.get("portal_y", float(arena.get("_map_top_y"))))
		return Rect2(cx_t - pw_t * 0.5, py_t, pw_t, ph_t)
	if side.begins_with("entrance:"):
		var pw_e := clampf(float(spec.get("portal_width_px", 120.0)), 48.0, 240.0)
		var ph_e := clampf(float(spec.get("portal_height_px", 150.0)), 64.0, 260.0)
		var cx_e := float(spec.get("world_x", 0.0))
		var gy_e := float(spec.get("portal_y", float(arena.call("_ground_y_at", cx_e))))
		return Rect2(cx_e - pw_e * 0.5, gy_e - ph_e, pw_e, ph_e)
	var is_right := (_resolve_edge_dir(side, spec) == "right")
	var pw := clampf(float(spec.get("portal_width_px", 26.0)), 18.0, 96.0)
	var ph := clampf(float(spec.get("portal_height_px", 196.0)), 96.0, 260.0)
	var left_x := float(arena.get("_map_left_x"))
	var right_x := float(arena.get("_map_right_x"))
	var x0 := (right_x - pw) if is_right else left_x
	var sample_x := clampf((right_x - 32.0) if is_right else (left_x + 32.0), float(arena.get("walkable_min_x")), float(arena.get("walkable_max_x")))
	var gy := float(spec.get("portal_y", float(arena.call("_ground_y_at", sample_x))))
	return Rect2(x0, gy - ph, pw, ph)


static func is_player_physically_touching_portal(arena: Node2D, side: String, spec: Dictionary) -> bool:
	var pnode := arena.get("player_node") as Node2D
	var player_rect := _get_player_body_world_rect(arena)
	if pnode == null or not is_instance_valid(pnode) or player_rect.size.x <= 0.0:
		return false
	var prect := get_portal_world_rect(arena, side, spec)
	var edge_dir := _resolve_edge_dir(side, spec)
	if edge_dir == "left":
		var hit_l := player_rect.position.x <= prect.end.x or pnode.position.x <= float(arena.get("walkable_min_x")) + 1.5
		if spec.has("portal_y"):
			return hit_l and player_rect.end.y >= prect.position.y - PORTAL_PROXIMITY_REVEAL_PX and player_rect.position.y <= prect.end.y + PORTAL_PROXIMITY_REVEAL_PX
		return hit_l
	if edge_dir == "right":
		var hit_r := player_rect.end.x >= prect.position.x or pnode.position.x >= float(arena.get("walkable_max_x")) - 1.5
		if spec.has("portal_y"):
			return hit_r and player_rect.end.y >= prect.position.y - PORTAL_PROXIMITY_REVEAL_PX and player_rect.position.y <= prect.end.y + PORTAL_PROXIMITY_REVEAL_PX
		return hit_r
	if edge_dir == "top":
		var x_overlap := player_rect.end.x >= prect.position.x and player_rect.position.x <= prect.end.x
		var y_touch := player_rect.position.y <= prect.end.y or pnode.position.y <= float(arena.get("fly_min_y")) + 4.0
		return x_overlap and y_touch
	return player_rect.intersects(prect)


static func update_map_transition_header(arena: Node2D) -> void:
	var hdr: Variant = arena.get("map_transition_header")
	if hdr != null and is_instance_valid(hdr):
		hdr.visible = false
	arena.call("_setup_world_portal_layer")
	var stage_cfg: Dictionary = arena.get("stage_config")
	var pnode := arena.get("player_node") as Node2D
	if not bool(stage_cfg.get("has_transition_header", false)) or pnode == null or not is_instance_valid(pnode):
		arena.set("_active_transition_side", "")
		(arena.get("_active_transition_spec") as Dictionary).clear()
		return
	var fm: Variant = arena.get("field_manager")
	if bool(arena.get("field_mode_enabled")) and fm != null and (not bool(fm.get("player_spawned")) or bool(fm.get("player_dead"))):
		arena.set("_active_transition_side", "")
		(arena.get("_active_transition_spec") as Dictionary).clear()
		return
	var trans_cfg: Variant = stage_cfg.get("transitions", {})
	if not (trans_cfg is Dictionary):
		arena.set("_active_transition_side", "")
		(arena.get("_active_transition_spec") as Dictionary).clear()
		return
	var tdict := trans_cfg as Dictionary
	var matched_side := ""
	var matched_spec: Dictionary = {}
	var right_val: Variant = tdict.get("right", null)
	if right_val is Dictionary and not (right_val as Dictionary).is_empty():
		var rspec := right_val as Dictionary
		if is_player_physically_touching_portal(arena, "right", rspec):
			matched_side = "right"
			matched_spec = rspec
	if matched_side.is_empty():
		var left_val: Variant = tdict.get("left", null)
		if left_val is Dictionary and not (left_val as Dictionary).is_empty():
			var lspec := left_val as Dictionary
			if is_player_physically_touching_portal(arena, "left", lspec):
				matched_side = "left"
				matched_spec = lspec
	if matched_side.is_empty():
		var top_val: Variant = tdict.get("top", null)
		if top_val is Dictionary and not (top_val as Dictionary).is_empty():
			var tspec := top_val as Dictionary
			if is_player_physically_touching_portal(arena, "top", tspec):
				matched_side = "top"
				matched_spec = tspec
	if matched_side.is_empty():
		var extra_edges: Variant = tdict.get("extra_edges", [])
		if extra_edges is Array:
			for xi in range((extra_edges as Array).size()):
				var xspec_v: Variant = (extra_edges as Array)[xi]
				if xspec_v is Dictionary and not (xspec_v as Dictionary).is_empty():
					var xspec := xspec_v as Dictionary
					var xside := "edge_extra:%s" % str(xspec.get("id", str(xi)))
					if is_player_physically_touching_portal(arena, xside, xspec):
						matched_side = xside
						matched_spec = xspec
						break
	if matched_side.is_empty():
		var ent_val: Variant = tdict.get("entrances", [])
		if ent_val is Array:
			for ei in range((ent_val as Array).size()):
				var espec_v: Variant = (ent_val as Array)[ei]
				if espec_v is Dictionary and not (espec_v as Dictionary).is_empty():
					var espec := espec_v as Dictionary
					var eside := "entrance:%s" % str(espec.get("id", str(ei)))
					if is_player_physically_touching_portal(arena, eside, espec):
						matched_side = eside
						matched_spec = espec
						break
	if matched_side.is_empty():
		arena.set("_active_transition_side", "")
		(arena.get("_active_transition_spec") as Dictionary).clear()
		arena.set("_pending_portal_notice_shown", false)
		return
	var cur_side := str(arena.get("_active_transition_side"))
	var cur_spec: Dictionary = arena.get("_active_transition_spec")
	if cur_side != matched_side or cur_spec != matched_spec:
		arena.set("_active_transition_side", matched_side)
		arena.set("_active_transition_spec", matched_spec.duplicate(true))
		var wp: Variant = arena.get("_world_portal_layer")
		if wp != null and is_instance_valid(wp):
			wp.queue_redraw()


static func step_portal_character_touch(arena: Node2D, move_dir_x: int, move_up: bool = false) -> void:
	var active_side := str(arena.get("_active_transition_side"))
	var active_spec: Dictionary = arena.get("_active_transition_spec")
	if bool(arena.get("_map_transition_in_progress")) or float(arena.get("_map_transition_cooldown_s")) > 0.0 or active_side.is_empty() or active_spec.is_empty():
		return
	# STRICT CONSTITUTION RULE (Owner 2026-12-01 / 2026-12-02):
	# Mid-map branch entrances ("entrance:*") MUST NEVER transition via character touch, walk, run, jump, or flight!
	# Players MUST explicitly tap on Mobile or click with mouse on PC directly on the visible frosted-glass header!
	# Character touch auto-transition applies ONLY to far left/right/top end-of-map edge portals.
	if active_side.begins_with("entrance:") or bool(active_spec.get("click_only", false)):
		return
	var pnode := arena.get("player_node") as Node2D
	if pnode == null or not is_instance_valid(pnode):
		return
	if not is_player_physically_touching_portal(arena, active_side, active_spec):
		return
	var touching := false
	var edge_dir := _resolve_edge_dir(active_side, active_spec)
	if edge_dir == "right":
		touching = move_dir_x > 0
	elif edge_dir == "left":
		touching = move_dir_x < 0
	elif edge_dir == "top":
		touching = move_up or pnode.position.y <= float(arena.get("fly_min_y")) + 4.0
	if not touching:
		return
	if bool(active_spec.get("pending_next_map", false)) or str(active_spec.get("target_map_id", "")).strip_edges().is_empty():
		if not bool(arena.get("_pending_portal_notice_shown")):
			arena.set("_pending_portal_notice_shown", true)
			var wlbl: Variant = arena.get("wish_notice_label")
			if wlbl != null and is_instance_valid(wlbl):
				wlbl.text = str(active_spec.get("pending_notice", "◆ Khu vực tiếp theo sắp mở!"))
				wlbl.visible = true
				arena.set("_wish_notice_timer_s", 2.4)
		return
	arena.call("trigger_active_map_transition")
