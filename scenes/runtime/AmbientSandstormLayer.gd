class_name AmbientSandstormLayer
extends Node2D
## 60FPS 1-Draw-Call GPU Shader Ambient Sandstorm Overlay (`GL Compatibility`) + Environmental Speed Debuff SSOT.
## Renders windblown golden sand streaks & translucent dust gusts across the active viewport (default Right -> Left)
## and exposes the configured movement speed multiplier (e.g. 0.95 for -5% debuff) to ArenaSandbox.

const SANDSTORM_SHADER := preload("res://scenes/runtime/AmbientSandstormShader.gdshader")

var _enabled: bool = false
var _direction: String = "right_to_left"
var _speed_debuff_pct: float = 0.0
var _debuff_label: String = "Gió cát -5%"
var _intensity: float = 0.78
var _wind_speed: float = 1.35
var _dust_opacity: float = 0.20
var _time_s: float = 0.0
var _cam_pos: Vector2 = Vector2(960.0, 540.0)
var _view_size: Vector2 = Vector2(1920.0, 1080.0)
var _shader_mat: ShaderMaterial = null


func configure(cfg: Dictionary) -> void:
	_enabled = bool(cfg.get("enabled", false))
	_direction = str(cfg.get("direction", "right_to_left")).strip_edges()
	_speed_debuff_pct = clampf(float(cfg.get("speed_debuff_pct", 5.0 if _enabled else 0.0)), 0.0, 50.0)
	_debuff_label = str(cfg.get("debuff_label", "Gió cát -%d%%" % int(round(_speed_debuff_pct))))
	_intensity = clampf(float(cfg.get("intensity", 0.78)), 0.0, 1.5)
	_wind_speed = clampf(float(cfg.get("wind_speed", 1.35)), 0.1, 4.0)
	_dust_opacity = clampf(float(cfg.get("dust_opacity", 0.20)), 0.0, 0.45)
	z_index = int(cfg.get("z_index", 58))
	_time_s = 0.0
	if _enabled:
		if _shader_mat == null:
			_shader_mat = ShaderMaterial.new()
			_shader_mat.shader = SANDSTORM_SHADER
		material = _shader_mat
		visible = true
		_sync_shader_uniforms()
	else:
		material = null
		visible = false
	queue_redraw()


func clear_sandstorm() -> void:
	_enabled = false
	_speed_debuff_pct = 0.0
	material = null
	visible = false
	queue_redraw()


func is_enabled() -> bool:
	return _enabled


func get_speed_debuff_pct() -> float:
	return _speed_debuff_pct if _enabled else 0.0


func get_speed_multiplier() -> float:
	if not _enabled or _speed_debuff_pct <= 0.0:
		return 1.0
	return clampf(1.0 - (_speed_debuff_pct / 100.0), 0.5, 1.0)


func get_debuff_label() -> String:
	return _debuff_label if _enabled else ""


func step_sandstorm(delta: float, cam_pos: Vector2, view_size: Vector2) -> void:
	if not _enabled:
		return
	_time_s += maxf(0.0, delta)
	_cam_pos = cam_pos
	if view_size.x > 32.0 and view_size.y > 32.0:
		_view_size = view_size
	position = _cam_pos - _view_size * 0.5
	_sync_shader_uniforms()
	queue_redraw()


func _sync_shader_uniforms() -> void:
	if _shader_mat == null:
		return
	var dir_sign := 1.0 if _direction == "left_to_right" else -1.0
	_shader_mat.set_shader_parameter(&"time_sec", _time_s)
	_shader_mat.set_shader_parameter(&"wind_speed", _wind_speed)
	_shader_mat.set_shader_parameter(&"intensity", _intensity)
	_shader_mat.set_shader_parameter(&"dust_opacity", _dust_opacity)
	_shader_mat.set_shader_parameter(&"direction_sign", dir_sign)
	_shader_mat.set_shader_parameter(&"camera_offset", _cam_pos)
	_shader_mat.set_shader_parameter(&"viewport_size", _view_size)


func _draw() -> void:
	if not _enabled:
		return
	draw_rect(Rect2(Vector2.ZERO, _view_size), Color.WHITE, true)


func get_sandstorm_states() -> Dictionary:
	if not _enabled:
		return {}
	return {
		"enabled": true,
		"direction": _direction,
		"speed_debuff_pct": _speed_debuff_pct,
		"speed_multiplier": get_speed_multiplier(),
		"debuff_label": _debuff_label,
		"intensity": _intensity,
		"wind_speed": _wind_speed,
		"dust_opacity": _dust_opacity,
		"time_s": _time_s,
	}
