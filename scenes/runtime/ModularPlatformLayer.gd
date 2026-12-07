class_name ModularPlatformLayer
extends Node2D
## Ultra-lightweight 1-Draw-Call modular industrial platform renderer.
## Supports:
##   - Zero-flicker hand-painted cel-shaded platforms via configurable `texture_filter`
##     (`linear_mipmap` with mipmaps enabled to eliminate 1px mesh moiré shimmer while scrolling/flying!)
##   - Strictly 2 wall-mounted steel support brackets per platform (left & right ends ONLY, regardless of length!)
##   - Per-platform `left_piece` & `right_piece` (broken jagged steel ends vs intact concrete entry / wet bluestone exit!)
##   - Optional back industrial safety guardrail & integer-snapped draw rects for 0.00 px alignment with solid physics Y.

var _tex: Texture2D = null
var _pieces: Dictionary = {}
var _platforms: Array[Dictionary] = []
var _scale_factor: float = 1.0
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(tex: Texture2D, sheet_cfg: Dictionary, platforms: Array) -> void:
	_tex = tex
	_pieces.clear()
	_platforms.clear()
	_active = false
	if _tex == null or sheet_cfg.is_empty() or platforms.is_empty():
		visible = false
		queue_redraw()
		return
	z_index = int(sheet_cfg.get("z_index", -14))
	_scale_factor = clampf(float(sheet_cfg.get("scale", 1.0)), 0.25, 4.0)
	var tf_str := str(sheet_cfg.get("texture_filter", "nearest")).strip_edges().to_lower()
	if tf_str == "linear_mipmap":
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif tf_str == "linear":
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var raw_pieces: Variant = sheet_cfg.get("pieces", {})
	if raw_pieces is Dictionary:
		for k in (raw_pieces as Dictionary).keys():
			var pv: Variant = (raw_pieces as Dictionary)[k]
			if pv is Dictionary:
				_pieces[str(k)] = pv
	for p in platforms:
		if p is Dictionary:
			_platforms.append(p as Dictionary)
	_active = not _platforms.is_empty() and not _pieces.is_empty()
	visible = _active
	queue_redraw()


func _rect_from_piece(key: String) -> Rect2:
	if key.is_empty() or not _pieces.has(key):
		return Rect2()
	var pm: Dictionary = _pieces[key]
	var arr: Variant = pm.get("rect_px", [])
	if arr is Array and (arr as Array).size() >= 4:
		return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
	return Rect2()


func _surf_off_from_piece(key: String) -> float:
	if key.is_empty() or not _pieces.has(key):
		return 0.0
	var pm: Dictionary = _pieces[key]
	return float(pm.get("surface_offset_y", 0.0)) * _scale_factor


func _draw() -> void:
	if not _active or _tex == null:
		return
	var r_mid := _rect_from_piece("mid_tile")
	var r_brk := _rect_from_piece("wall_bracket")
	var r_rail := _rect_from_piece("guardrail")
	var mid_off_y := _surf_off_from_piece("mid_tile")
	var brk_off_y := _surf_off_from_piece("wall_bracket")
	var rail_off_y := _surf_off_from_piece("guardrail")
	var sc := _scale_factor

	for plat in _platforms:
		if not bool(plat.get("render", true)):
			continue
		var px := roundf(float(plat.get("x", 0.0)))
		var py := roundf(float(plat.get("y", 0.0)))
		var pw := roundf(maxf(32.0, float(plat.get("w", 256.0))))
		var single_key := str(plat.get("piece_id", "")).strip_edges()
		if not single_key.is_empty():
			var r_single := _rect_from_piece(single_key)
			if r_single.size.x > 1.0 and r_single.size.y > 1.0:
				var off_y := _surf_off_from_piece(single_key)
				var dw := roundf(float(plat.get("draw_w", pw)))
				var dh := roundf(float(plat.get("draw_h", r_single.size.y * (dw / maxf(1.0, r_single.size.x)))))
				var dy := roundf(py - off_y)
				if bool(plat.get("flip_x", false)):
					draw_set_transform(Vector2(px + dw, dy), 0.0, Vector2(-1.0, 1.0))
					draw_texture_rect_region(_tex, Rect2(0.0, 0.0, dw, dh), r_single, Color.WHITE, false)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					draw_texture_rect_region(_tex, Rect2(px, dy, dw, dh), r_single, Color.WHITE, false)
			continue
		var left_key := str(plat.get("left_piece", "left_cap"))
		var right_key := str(plat.get("right_piece", "right_cap"))
		var r_left := _rect_from_piece(left_key)
		var r_right := _rect_from_piece(right_key)
		var left_off_y := _surf_off_from_piece(left_key) if r_left.size.x > 1.0 else mid_off_y
		var right_off_y := _surf_off_from_piece(right_key) if r_right.size.x > 1.0 else mid_off_y

		# 1. Back industrial guardrail (optional, constrained to customizable [rail_start_x .. rail_end_x] span)
		if bool(plat.get("has_guardrail", false)) and r_rail.size.x > 1.0 and r_rail.size.y > 1.0:
			var rail_w := roundf(r_rail.size.x * sc)
			var rail_h := roundf(r_rail.size.y * sc)
			var rail_y := roundf(py - rail_h + rail_off_y)
			var r_pad_l := float(plat.get("guardrail_pad_left_px", 24.0))
			var r_pad_r := float(plat.get("guardrail_pad_right_px", 24.0))
			var rx_start := roundf(px + r_pad_l)
			var rx_end := roundf(px + pw - r_pad_r)
			var rx := rx_start
			while rx < rx_end - 4.0:
				var seg_w := minf(rail_w, rx_end - rx)
				var src_r := Rect2(r_rail.position.x, r_rail.position.y, seg_w / sc, r_rail.size.y)
				draw_texture_rect_region(_tex, Rect2(rx, rail_y, seg_w, rail_h), src_r, Color(0.92, 0.94, 0.96, 0.92), false)
				rx += rail_w

		# 2. STRICTLY 2 wall-mounted triangular steel support brackets per platform (left & right ends ONLY!)
		if bool(plat.get("has_brackets", true)) and r_brk.size.x > 1.0 and r_brk.size.y > 1.0:
			var bw := roundf(r_brk.size.x * sc)
			var bh := roundf(r_brk.size.y * sc)
			var by := roundf(py + brk_off_y)
			var b_inset_l := float(plat.get("bracket_inset_left_px", 42.0))
			var b_inset_r := float(plat.get("bracket_inset_right_px", 42.0))
			var bx_left := roundf(px + b_inset_l)
			var bx_right := roundf(px + pw - b_inset_r - bw)
			# Left bracket (normal orientation)
			draw_texture_rect_region(_tex, Rect2(bx_left, by, bw, bh), r_brk, Color.WHITE, false)
			# Right bracket (mirrored cleanly with explicit transform per LRN-172)
			if bx_right > bx_left + 8.0:
				draw_set_transform(Vector2(bx_right + bw, by), 0.0, Vector2(-1.0, 1.0))
				draw_texture_rect_region(_tex, Rect2(0.0, 0.0, bw, bh), r_brk, Color.WHITE, false)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3. Platform deck top (left_piece + seamlessly tiled mid_tile + right_piece)
		var lw := roundf(r_left.size.x * sc) if r_left.size.x > 1.0 else 0.0
		var rw := roundf(r_right.size.x * sc) if r_right.size.x > 1.0 else 0.0
		if lw + rw > pw:
			var k := pw / maxf(1.0, lw + rw)
			lw = roundf(lw * k)
			rw = pw - lw
		if lw > 1.0 and r_left.size.x > 1.0:
			var src_l := Rect2(r_left.position.x, r_left.position.y, minf(r_left.size.x, lw / sc), r_left.size.y)
			draw_texture_rect_region(_tex, Rect2(px, roundf(py - left_off_y), lw, roundf(r_left.size.y * sc)), src_l, Color.WHITE, false)
		var mid_x0 := px + lw
		var mid_x1 := px + pw - rw
		var mw := roundf(r_mid.size.x * sc)
		var deck_y := roundf(py - mid_off_y)
		var deck_h := roundf(r_mid.size.y * sc)
		var mx := mid_x0
		while mx < mid_x1 - 0.5 and mw > 1.0:
			var seg_w := minf(mw, mid_x1 - mx)
			var src_m := Rect2(r_mid.position.x, r_mid.position.y, seg_w / sc, r_mid.size.y)
			draw_texture_rect_region(_tex, Rect2(mx, deck_y, seg_w, deck_h), src_m, Color.WHITE, false)
			mx += mw
		if rw > 1.0 and r_right.size.x > 1.0:
			var src_r_w := minf(r_right.size.x, rw / sc)
			var src_rx := r_right.position.x + (r_right.size.x - src_r_w)
			var src_rr := Rect2(src_rx, r_right.position.y, src_r_w, r_right.size.y)
			draw_texture_rect_region(_tex, Rect2(mid_x1, roundf(py - right_off_y), rw, roundf(r_right.size.y * sc)), src_rr, Color.WHITE, false)
