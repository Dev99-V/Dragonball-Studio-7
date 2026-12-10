class_name AmbientRainLayer
extends Node2D
## Lightweight 1-Draw-Call uniform map-wide drizzling rain + ground/crater surface splash rings.
## Uses a SINGLE constant-period 2D world-space rain tile (TILE_W x TILE_H = constant!) tiled seamlessly
## across the camera frustum so rain density is 100% uniform everywhere (flat roads, deep craters, extensions)
## and every raindrop falls strictly downward at constant velocity (ZERO fposmod modulus distortion / ZERO upward bounce!).

const TILE_W: float = 1200.0
const TILE_H: float = 1080.0

var _active: bool = false
var _elapsed_s: float = 0.0
var _min_x: float = -240.0
var _max_x: float = 3360.0
var _top_y: float = -210.0
var _base_ground_y: float = 889.0
var _ground_y_min: float = 840.0
var _ground_y_max: float = 1110.0
var _wind_dx_per_s: float = -95.0
var _fall_dy_per_s: float = 690.0
var _streak_len_px: float = 22.0
var _rain_col_back: Color = Color(0.76, 0.85, 0.94, 0.24)
var _rain_col_front: Color = Color(0.84, 0.92, 1.0, 0.38)
var _splash_col: Color = Color(0.82, 0.91, 0.98, 0.34)
var _tile_drops: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
var _floor_profile: Array = []
var _configured_drop_count: int = 0
var _accuracy_debuff_pct: float = 0.0
var _debuff_label: String = ""
var _drop_width_front: float = 1.55
var _drop_width_back: float = 1.10


static func _sample_local_ground_y(floor_profile: Array, world_x: float, fallback_y: float) -> float:
	if floor_profile.is_empty():
		return fallback_y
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


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(cfg: Dictionary, floor_profile: Array = []) -> void:
	_tile_drops.clear()
	_splashes.clear()
	_floor_profile = floor_profile.duplicate(true)
	_elapsed_s = 0.0
	_active = false
	_configured_drop_count = 0
	_accuracy_debuff_pct = 0.0
	_debuff_label = ""
	_drop_width_front = 1.55
	_drop_width_back = 1.10
	if cfg.is_empty() or not bool(cfg.get("enabled", false)):
		visible = false
		queue_redraw()
		return

	_min_x = float(cfg.get("min_world_x", -240.0))
	_max_x = float(cfg.get("max_world_x", 3360.0))
	_top_y = float(cfg.get("top_y", -210.0))
	_base_ground_y = float(cfg.get("base_ground_y", 889.0))
	_ground_y_min = float(cfg.get("ground_y_min", 830.0))
	_ground_y_max = float(cfg.get("ground_y_max", 1105.0))
	_wind_dx_per_s = float(cfg.get("wind_dx_per_s", -95.0))
	_fall_dy_per_s = maxf(200.0, float(cfg.get("fall_dy_per_s", 690.0)))
	_streak_len_px = clampf(float(cfg.get("streak_len_px", 22.0)), 8.0, 64.0)
	_drop_width_front = clampf(float(cfg.get("drop_width_front", 1.55)), 1.0, 3.2)
	_drop_width_back = clampf(float(cfg.get("drop_width_back", 1.10)), 0.8, 2.4)
	_accuracy_debuff_pct = clampf(float(cfg.get("accuracy_debuff_pct", 0.0)), 0.0, 50.0)
	_debuff_label = str(cfg.get("debuff_label", "Mưa lớn · Chính xác -%d%%" % int(round(_accuracy_debuff_pct)) if _accuracy_debuff_pct > 0.0 else ""))
	z_index = int(cfg.get("z_index", 36))

	var bc: Variant = cfg.get("color_back_rgba", [])
	if bc is Array and (bc as Array).size() >= 4:
		_rain_col_back = Color(float(bc[0]) / 255.0, float(bc[1]) / 255.0, float(bc[2]) / 255.0, float(bc[3]) / 255.0)
	var fc: Variant = cfg.get("color_front_rgba", [])
	if fc is Array and (fc as Array).size() >= 4:
		_rain_col_front = Color(float(fc[0]) / 255.0, float(fc[1]) / 255.0, float(fc[2]) / 255.0, float(fc[3]) / 255.0)
	var sc: Variant = cfg.get("splash_rgba", [])
	if sc is Array and (sc as Array).size() >= 4:
		_splash_col = Color(float(sc[0]) / 255.0, float(sc[1]) / 255.0, float(sc[2]) / 255.0, float(sc[3]) / 255.0)

	# Compute uniform per-tile drop density from configured map-wide drop_count (or explicit drops_per_tile)
	var raw_drop_count := clampi(int(cfg.get("drop_count", 140)), 12, 800)
	_configured_drop_count = raw_drop_count
	var map_w := maxf(TILE_W, _max_x - _min_x)
	var default_per_tile := int(round(float(raw_drop_count) * (TILE_W / map_w)))
	var drops_per_tile := clampi(int(cfg.get("drops_per_tile", default_per_tile)), 16, 220)
	var splash_count := clampi(int(cfg.get("splash_count", 48)), 0, 240)

	# R2 low-discrepancy quasi-random scatter inside ONE constant 960x1080 tile -> 100% uniform everywhere!
	const R2_A1 := 0.7548776662466927
	const R2_A2 := 0.5698402909980532
	for i in range(drops_per_tile):
		var fi := float(i + 1)
		var u_x := fposmod(0.5 + fi * R2_A1, 1.0)
		var u_y := fposmod(0.5 + fi * R2_A2, 1.0)
		var u_z := fposmod(0.31 + fi * 0.61803398875, 1.0)
		var is_front := (i % 3 == 0)
		var speed_mul := (1.04 + 0.18 * u_z) if is_front else (0.80 + 0.16 * u_z)
		var len_mul := (1.02 + 0.26 * u_z) if is_front else (0.72 + 0.22 * u_z)
		_tile_drops.append({
			"idx": i,
			"u_x": u_x,
			"u_y": u_y,
			"flat_offset": lerpf(_ground_y_min - _base_ground_y, _ground_y_max - _base_ground_y, u_z),
			"crater_offset": lerpf(-8.0, 26.0, u_z),
			"speed_mul": speed_mul,
			"len_mul": len_mul,
			"front": is_front,
			"width": _drop_width_front if is_front else _drop_width_back,
		})

	# Stratified uniform splash distribution across the entire map width (zero gap or cluster at old/new join!)
	var usable_w := maxf(100.0, (_max_x - 24.0) - (_min_x + 24.0))
	var rel_band_min := (_ground_y_min + 12.0) - _base_ground_y
	var rel_band_max := (_ground_y_max - 16.0) - _base_ground_y
	for si in range(splash_count):
		var fsi := float(si)
		var jitter_x := fposmod(float(si + 1) * 0.61803398875, 1.0)
		var v2 := fposmod(float(si + 1) * 0.73205080757 + 0.23, 1.0)
		var v3 := fposmod(float(si + 1) * 0.38196601125 + 0.41, 1.0)
		var sp_x := (_min_x + 24.0) + ((fsi + 0.15 + 0.70 * jitter_x) / float(maxi(1, splash_count))) * usable_w
		var local_gy := _sample_local_ground_y(_floor_profile, sp_x, _base_ground_y)
		var in_depressed := local_gy > _base_ground_y + 18.0
		var sp_y := (local_gy + lerpf(-6.0, 20.0, v2)) if in_depressed else (local_gy + lerpf(rel_band_min, rel_band_max, v2))
		_splashes.append({
			"x": sp_x,
			"y": sp_y,
			"period_s": 0.90 + 0.90 * v3,
			"phase": v2,
			"max_rx": 5.5 + 5.0 * v3,
		})

	_active = not _tile_drops.is_empty()
	visible = _active
	queue_redraw()


func clear_rain() -> void:
	_tile_drops.clear()
	_splashes.clear()
	_floor_profile.clear()
	_elapsed_s = 0.0
	_active = false
	_configured_drop_count = 0
	_accuracy_debuff_pct = 0.0
	_debuff_label = ""
	visible = false
	queue_redraw()


func is_enabled() -> bool:
	return _active


func get_accuracy_debuff_pct() -> float:
	return _accuracy_debuff_pct if _active else 0.0


func get_accuracy_multiplier() -> float:
	if not _active or _accuracy_debuff_pct <= 0.0:
		return 1.0
	return clampf(1.0 - (_accuracy_debuff_pct / 100.0), 0.5, 1.0)


func get_debuff_label() -> String:
	return _debuff_label if _active else ""


func step(delta: float) -> void:
	if not _active:
		return
	_elapsed_s += maxf(0.0, delta)
	queue_redraw()


func get_active_rain_states() -> Dictionary:
	return {
		"active": _active,
		"drop_count": _configured_drop_count,
		"drops_per_tile": _tile_drops.size(),
		"splash_count": _splashes.size(),
		"elapsed_s": _elapsed_s,
		"z_index": z_index,
		"accuracy_debuff_pct": get_accuracy_debuff_pct(),
		"accuracy_multiplier": get_accuracy_multiplier(),
		"debuff_label": get_debuff_label(),
	}


func _get_camera_cull_rect() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2(_min_x - 120.0, _top_y, (_max_x - _min_x) + 240.0, 1900.0)
	var cam := vp.get_camera_2d()
	if cam == null:
		return Rect2(_min_x - 120.0, _top_y, (_max_x - _min_x) + 240.0, 1900.0)
	var vp_size := vp.get_visible_rect().size
	var half_w := (vp_size.x * 0.5) / maxf(0.1, cam.zoom.x) + 120.0
	var half_h := (vp_size.y * 0.5) / maxf(0.1, cam.zoom.y) + 120.0
	var c := cam.get_screen_center_position()
	return Rect2(c.x - half_w, c.y - half_h, half_w * 2.0, half_h * 2.0)


func _ground_cutoff_y_at(wx: float, d: Dictionary) -> float:
	var local_gy := _sample_local_ground_y(_floor_profile, wx, _base_ground_y)
	if local_gy > _base_ground_y + 18.0:
		return local_gy + float(d["crater_offset"])
	return local_gy + float(d["flat_offset"])


func eval_drops_in_rect(view_rect: Rect2) -> Array[Dictionary]:
	## Deterministic pure evaluator for visible raindrops inside `view_rect` (used by _draw and automated QA tests).
	var out: Array[Dictionary] = []
	if not _active or _tile_drops.is_empty():
		return out
	var x0 := maxf(_min_x - 64.0, view_rect.position.x)
	var x1 := minf(_max_x + 64.0, view_rect.end.x)
	var y0 := maxf(_top_y, view_rect.position.y)
	var y1 := view_rect.end.y
	if x1 <= x0 or y1 <= y0:
		return out

	var tx_min := int(floor(x0 / TILE_W))
	var tx_max := int(floor(x1 / TILE_W))
	var ty_min := int(floor((y0 - _top_y) / TILE_H))
	var ty_max := int(floor((y1 - _top_y) / TILE_H))
	var dir_vec := Vector2(_wind_dx_per_s, _fall_dy_per_s).normalized()

	for ty in range(ty_min, ty_max + 1):
		var tile_base_y := _top_y + float(ty) * TILE_H
		for tx in range(tx_min, tx_max + 1):
			var tile_base_x := float(tx) * TILE_W
			for d in _tile_drops:
				var sm := float(d["speed_mul"])
				# TRUE SEAMLESS PERIODIC FIELD (constant TILE_W x TILE_H, zero per-tile phase jump):
				# Drops flow continuously across every tile boundary with strictly constant velocity (wind_dx*sm, +fall_dy*sm)!
				var lx := fposmod(float(d["u_x"]) * TILE_W + _wind_dx_per_s * sm * _elapsed_s, TILE_W)
				var ly := fposmod(float(d["u_y"]) * TILE_H + _fall_dy_per_s * sm * _elapsed_s, TILE_H)
				var wx := tile_base_x + lx
				var wy := tile_base_y + ly
				if wx < x0 or wx > x1 or wy < y0 or wy > y1:
					continue
				var seg := dir_vec * (_streak_len_px * float(d["len_mul"]))
				var tail := Vector2(wx, wy) - seg
				var cut_y := _ground_cutoff_y_at(wx, d)
				if tail.y >= cut_y:
					continue
				var head := Vector2(wx, wy)
				if head.y > cut_y:
					# Clip droplet tip smoothly right onto ground/crater surface (never pierces underground!)
					var frac := clampf((cut_y - tail.y) / maxf(0.001, head.y - tail.y), 0.0, 1.0)
					head = tail.lerp(head, frac)
				out.append({
					"id": "%d:%d:%d" % [tx, ty, int(d["idx"])],
					"head": head,
					"tail": tail,
					"front": bool(d["front"]),
					"width": float(d["width"]),
					"cut_y": cut_y,
				})
	return out


func _draw() -> void:
	if not _active:
		return
	var view_rect := _get_camera_cull_rect()

	# 1. Uniform map-wide drizzling rain streaks (constant downward velocity, cleanly surface-clipped)
	var drops := eval_drops_in_rect(view_rect)
	for dr in drops:
		var col := _rain_col_front if bool(dr["front"]) else _rain_col_back
		draw_line(dr["tail"] as Vector2, dr["head"] as Vector2, col, float(dr["width"]), false)

	# 2. Uniform ground & crater surface splash rings
	var cull_x0 := view_rect.position.x
	var cull_x1 := view_rect.end.x
	for sp in _splashes:
		var sx := float(sp["x"])
		if sx < cull_x0 or sx > cull_x1:
			continue
		var period := float(sp["period_s"])
		var cyc := fposmod(_elapsed_s / period + float(sp["phase"]), 1.0)
		if cyc > 0.32:
			continue
		var prog := cyc / 0.32
		var sy := float(sp["y"])
		var rx := lerpf(2.0, float(sp["max_rx"]), prog)
		var ry := maxf(1.2, rx * 0.32)
		var alpha := _splash_col.a * (1.0 - prog)
		var rc := Color(_splash_col.r, _splash_col.g, _splash_col.b, alpha)
		var pts := PackedVector2Array([
			Vector2(sx - rx, sy),
			Vector2(sx - rx * 0.55, sy - ry),
			Vector2(sx + rx * 0.55, sy - ry),
			Vector2(sx + rx, sy),
			Vector2(sx + rx * 0.55, sy + ry),
			Vector2(sx - rx * 0.55, sy + ry),
			Vector2(sx - rx, sy),
		])
		draw_polyline(pts, rc, 1.2, false)
		if prog < 0.45:
			var hop := sin((prog / 0.45) * PI) * 4.5
			if hop > 0.4:
				draw_line(Vector2(sx - 2.0, sy - 1.0), Vector2(sx - 4.0, sy - 1.0 - hop), rc, 1.1, false)
				draw_line(Vector2(sx + 2.0, sy - 1.0), Vector2(sx + 4.0, sy - 1.0 - hop), rc, 1.1, false)
