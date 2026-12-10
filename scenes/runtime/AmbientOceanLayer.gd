class_name AmbientOceanLayer
extends Node2D
## 60FPS Seamless Mobile GPU Shader Unified Coastal Ocean & Waist-Deep Submersion Layer (`GL Compatibility`).
## - Pass 1 (`z = -16`): 1 draw call covering the ENTIRE surrounding ocean (`wy = 678..1140`) with texture-backed
##   seamless periodic FBM + Worley cellular seafoam lace (ZERO WebGL2/Mobile mediump seams), rolling swells,
##   rich breaking white shoreline surf & rock-base crashing surf collars.
## - Pass 2 (`OceanSubmersionOverlay`, `z = 31`, optional): 1 lightweight foreground draw call below `waterline_y`
##   sharing the exact same shader & `sea_rgb` so wading heroes/monsters visibly submerge up to waist height behind
##   live waves & foam while remaining mathematically 0/255 invisible over open ocean.

const OCEAN_SHADER := preload("res://scenes/runtime/AmbientOceanShader.gdshader")

var _enabled: bool = false
var _base_tex: Texture2D = null
var _mask_tex: Texture2D = null
var _noise_tex: Texture2D = null
var _world_origin: Vector2 = Vector2(-240.0, 678.0)
var _world_size: Vector2 = Vector2(4320.0, 462.0)
var _horizon_y: float = 680.0
var _wave_speed: float = 1.0
var _surf_intensity: float = 1.0
var _time_s: float = 0.0
var _shader_mat: ShaderMaterial = null

var _submersion_enabled: bool = false
var _waterline_y: float = 889.0
var _submersion_min_x: float = 1720.0
var _submersion_z_index: int = 31
var _submersion_node: Node2D = null
var _submersion_mat: ShaderMaterial = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func configure(cfg: Dictionary, base_tex: Texture2D, mask_tex: Texture2D, noise_tex: Texture2D = null) -> void:
	_enabled = bool(cfg.get("enabled", false)) and base_tex != null and mask_tex != null
	_base_tex = base_tex
	_mask_tex = mask_tex
	_noise_tex = noise_tex
	_time_s = 0.0
	if not _enabled:
		material = null
		visible = false
		_teardown_submersion_node()
		queue_redraw()
		return

	var wo: Variant = cfg.get("world_origin", [-240.0, 678.0])
	if wo is Array and (wo as Array).size() >= 2:
		_world_origin = Vector2(float(wo[0]), float(wo[1]))
	else:
		_world_origin = Vector2(-240.0, 678.0)
	var ws: Variant = cfg.get("world_size", [4320.0, 462.0])
	if ws is Array and (ws as Array).size() >= 2:
		_world_size = Vector2(maxf(32.0, float(ws[0])), maxf(32.0, float(ws[1])))
	else:
		_world_size = Vector2(4320.0, 462.0)

	_horizon_y = float(cfg.get("horizon_y", 680.0))
	_wave_speed = clampf(float(cfg.get("wave_speed", 1.0)), 0.1, 3.0)
	_surf_intensity = clampf(float(cfg.get("surf_intensity", 1.0)), 0.0, 2.0)
	z_index = int(cfg.get("z_index", -16))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	_submersion_enabled = bool(cfg.get("submersion_enabled", false))
	_waterline_y = float(cfg.get("waterline_y", 889.0))
	_submersion_min_x = float(cfg.get("submersion_min_x", 1720.0))
	_submersion_z_index = int(cfg.get("submersion_z_index", 31))

	if _shader_mat == null:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = OCEAN_SHADER
	material = _shader_mat
	visible = true
	_sync_shader_uniforms(_shader_mat, cfg, false)

	if _submersion_enabled:
		_ensure_submersion_node(cfg)
	else:
		_teardown_submersion_node()
	queue_redraw()


func _ensure_submersion_node(cfg: Dictionary) -> void:
	if _submersion_node == null or not is_instance_valid(_submersion_node):
		_submersion_node = Node2D.new()
		_submersion_node.name = "OceanSubmersionOverlay"
		_submersion_node.z_as_relative = false
		_submersion_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_submersion_node.draw.connect(_on_submersion_draw)
		add_child(_submersion_node)
	_submersion_node.z_index = _submersion_z_index
	if _submersion_mat == null:
		_submersion_mat = ShaderMaterial.new()
		_submersion_mat.shader = OCEAN_SHADER
	_submersion_node.material = _submersion_mat
	_submersion_node.visible = true
	_sync_shader_uniforms(_submersion_mat, cfg, true)
	_submersion_node.queue_redraw()


func _teardown_submersion_node() -> void:
	_submersion_enabled = false
	if _submersion_node != null and is_instance_valid(_submersion_node):
		_submersion_node.queue_free()
	_submersion_node = null
	_submersion_mat = null


func clear_ocean() -> void:
	_enabled = false
	_base_tex = null
	_mask_tex = null
	_noise_tex = null
	_time_s = 0.0
	material = null
	visible = false
	_teardown_submersion_node()
	queue_redraw()


func is_enabled() -> bool:
	return _enabled


func step(delta: float) -> void:
	if not _enabled:
		return
	_time_s += maxf(0.0, delta)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter(&"time_sec", _time_s)
	if _submersion_mat != null:
		_submersion_mat.set_shader_parameter(&"time_sec", _time_s)


func _sync_shader_uniforms(mat: ShaderMaterial, cfg: Dictionary, is_submersion: bool) -> void:
	if mat == null:
		return
	mat.set_shader_parameter(&"ocean_mask_tex", _mask_tex)
	if _noise_tex != null:
		mat.set_shader_parameter(&"noise_tile_tex", _noise_tex)
	mat.set_shader_parameter(&"time_sec", _time_s)
	mat.set_shader_parameter(&"world_origin", _world_origin)
	mat.set_shader_parameter(&"world_size", _world_size)
	mat.set_shader_parameter(&"horizon_y", _horizon_y)
	mat.set_shader_parameter(&"wave_speed", _wave_speed)
	mat.set_shader_parameter(&"surf_intensity", _surf_intensity)
	mat.set_shader_parameter(&"submersion_pass", 1.0 if is_submersion else 0.0)
	mat.set_shader_parameter(&"waterline_y", _waterline_y)
	mat.set_shader_parameter(&"submersion_min_x", _submersion_min_x)
	var fb: Variant = cfg.get("foam_color_bright", null)
	if fb is Array and (fb as Array).size() >= 3:
		mat.set_shader_parameter(&"foam_color_bright", Vector3(float(fb[0]), float(fb[1]), float(fb[2])))
	var fa: Variant = cfg.get("foam_color_aqua", null)
	if fa is Array and (fa as Array).size() >= 3:
		mat.set_shader_parameter(&"foam_color_aqua", Vector3(float(fa[0]), float(fa[1]), float(fa[2])))


func _draw() -> void:
	if not _enabled or _base_tex == null:
		return
	draw_texture_rect(_base_tex, Rect2(_world_origin, _world_size), false)


func _on_submersion_draw() -> void:
	if not _enabled or not _submersion_enabled or _base_tex == null or _submersion_node == null:
		return
	# Draw ONLY the interactive foreground submersion strip below `waterline_y - 6px` using exact region UVs!
	var x0 := clampf(_submersion_min_x, _world_origin.x, _world_origin.x + _world_size.x)
	var y0 := clampf(_waterline_y - 6.0, _world_origin.y, _world_origin.y + _world_size.y)
	var x1 := _world_origin.x + _world_size.x
	var y1 := _world_origin.y + _world_size.y
	if x1 <= x0 + 1.0 or y1 <= y0 + 1.0:
		return
	var tex_sz := _base_tex.get_size()
	var u0 := (x0 - _world_origin.x) / _world_size.x
	var v0 := (y0 - _world_origin.y) / _world_size.y
	var u1 := (x1 - _world_origin.x) / _world_size.x
	var v1 := (y1 - _world_origin.y) / _world_size.y
	var dst := Rect2(x0, y0, x1 - x0, y1 - y0)
	var src := Rect2(u0 * tex_sz.x, v0 * tex_sz.y, (u1 - u0) * tex_sz.x, (v1 - v0) * tex_sz.y)
	_submersion_node.draw_texture_rect_region(_base_tex, dst, src)


func get_ocean_states() -> Dictionary:
	if not _enabled:
		return {}
	return {
		"enabled": true,
		"world_origin": [_world_origin.x, _world_origin.y],
		"world_size": [_world_size.x, _world_size.y],
		"horizon_y": _horizon_y,
		"wave_speed": _wave_speed,
		"surf_intensity": _surf_intensity,
		"z_index": z_index,
		"submersion_enabled": _submersion_enabled,
		"submersion_z_index": _submersion_z_index if _submersion_enabled else 0,
		"waterline_y": _waterline_y,
		"time_s": _time_s,
	}
