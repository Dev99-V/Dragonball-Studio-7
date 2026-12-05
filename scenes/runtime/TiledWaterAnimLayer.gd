class_name TiledWaterAnimLayer
extends Node2D
## Ultra-lightweight 1-Draw-Call horizontally tiled animated water / ankle-rim layer.
## Tiles a seamless (hframes x vframes) Nearest sprite-sheet frame across any canal width
## (e.g. 4800px Bãi rác phía tây) with camera frustum culling so atlas textures stay <= 4096px.

var _tex: Texture2D = null
var _hframes: int = 1
var _vframes: int = 1
var _frame_count: int = 1
var _frame: int = 0
var _frame_w: float = 0.0
var _frame_h: float = 0.0
var _origin: Vector2 = Vector2.ZERO
var _span_w: float = 0.0
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(tex: Texture2D, cfg: Dictionary) -> void:
	_tex = tex
	_active = false
	if _tex == null or cfg.is_empty():
		visible = false
		queue_redraw()
		return
	var tsz := _tex.get_size()
	_hframes = maxi(1, int(cfg.get("hframes", cfg.get("frame_count", 1))))
	_vframes = maxi(1, int(cfg.get("vframes", 1)))
	_frame_count = maxi(1, int(cfg.get("frame_count", _hframes * _vframes)))
	_frame_w = tsz.x / float(_hframes)
	_frame_h = tsz.y / float(_vframes)
	var wp: Variant = cfg.get("world_pos", [-240.0, 2110.0])
	if wp is Array and (wp as Array).size() >= 2:
		_origin = Vector2(float(wp[0]), float(wp[1]))
	else:
		_origin = Vector2(-240.0, 2110.0)
	_span_w = maxf(_frame_w, float(cfg.get("span_width_px", _frame_w)))
	z_index = int(cfg.get("z_index", -16))
	_frame = 0
	_active = _frame_w > 1.0 and _frame_h > 1.0
	visible = _active
	queue_redraw()


func set_anim_frame(f_idx: int) -> void:
	if not _active:
		return
	var next_f := posmod(f_idx, _frame_count)
	if next_f != _frame:
		_frame = next_f
		queue_redraw()


func get_anim_frame() -> int:
	return _frame


func _get_camera_cull_range_x() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var cam := vp.get_camera_2d()
	if cam == null:
		return Vector2(-1e9, 1e9)
	var half_w := (vp.get_visible_rect().size.x * 0.5) / maxf(0.1, cam.zoom.x) + 128.0
	var cx := cam.get_screen_center_position().x
	return Vector2(cx - half_w, cx + half_w)


func _draw() -> void:
	if not _active or _tex == null:
		return
	var col := _frame % _hframes
	var row := int(_frame / _hframes) % _vframes
	var src_base := Rect2(float(col) * _frame_w, float(row) * _frame_h, _frame_w, _frame_h)
	var end_x := _origin.x + _span_w
	var cur_x := _origin.x
	while cur_x < end_x - 0.1:
		var seg_w := minf(_frame_w, end_x - cur_x)
		var src := Rect2(src_base.position.x, src_base.position.y, seg_w, _frame_h)
		var dst := Rect2(cur_x, _origin.y, seg_w, _frame_h)
		draw_texture_rect_region(_tex, dst, src, Color.WHITE, false)
		cur_x += _frame_w
