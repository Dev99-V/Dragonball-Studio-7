class_name AmbientFogWaveLayer
extends Node2D
## 60FPS 1-Draw-Call Texture-Backed Continuous Dust & Periodic Obscuring Fog Wave Overlay (`GL Compatibility`).
## Pure visual environmental atmosphere (0 stat debuff per Owner):
##   - Continuous sunlit airborne dust motes & low-altitude dusty haze always drifting across ruins.
##   - Periodic dense rolling fog waves (`cycle_period_s`, default 20.0s) sweeping organically across
##     the battlefield to obscure visibility in waves, then clearing back to harsh sunlight & dust.
## Uses lossless periodic 256x256 `fog_noise_tile.png` + explicit `highp` shader math -> ZERO WebGL2/Mobile seams!

const FOG_WAVE_SHADER := preload("res://scenes/runtime/AmbientFogWaveShader.gdshader")

var _enabled: bool = false
var _direction: String = "right_to_left"
var _drift_speed: float = 1.0
var _dust_opacity: float = 0.14
var _fog_max_opacity: float = 0.72
var _cycle_period_s: float = 20.0
var _initial_phase_s: float = 0.0
var _time_s: float = 0.0
var _cam_pos: Vector2 = Vector2(960.0, 540.0)
var _view_size: Vector2 = Vector2(1920.0, 1080.0)
var _shader_mat: ShaderMaterial = null
var _noise_tex: Texture2D = null
var _wave_strength: float = 0.0
var _front_progress: float = 0.0
var _phase_name: String = "dust_clear"
var _dust_color_sun: Color = Color(0.95, 0.91, 0.82, 1.0)
var _fog_color_bright: Color = Color(0.93, 0.93, 0.90, 1.0)
var _fog_color_shadow: Color = Color(0.73, 0.74, 0.72, 1.0)


func configure(cfg: Dictionary, noise_tex: Texture2D = null) -> void:
	_enabled = bool(cfg.get("enabled", false))
	_direction = str(cfg.get("direction", "right_to_left")).strip_edges()
	_drift_speed = clampf(float(cfg.get("drift_speed", 1.0)), 0.1, 4.0)
	_dust_opacity = clampf(float(cfg.get("dust_opacity", 0.16)), 0.0, 0.35)
	_fog_max_opacity = clampf(float(cfg.get("fog_max_opacity", 0.86)), 0.0, 0.90)
	_cycle_period_s = maxf(6.0, float(cfg.get("cycle_period_s", 20.0)))
	_initial_phase_s = maxf(0.0, float(cfg.get("initial_phase_s", 0.0)))
	_time_s = _initial_phase_s
	z_index = int(cfg.get("z_index", 64))
	_noise_tex = noise_tex

	if cfg.has("dust_color_sun") and cfg["dust_color_sun"] is Array and (cfg["dust_color_sun"] as Array).size() >= 3:
		var a: Array = cfg["dust_color_sun"]
		_dust_color_sun = Color(float(a[0]), float(a[1]), float(a[2]), 1.0)
	if cfg.has("fog_color_bright") and cfg["fog_color_bright"] is Array and (cfg["fog_color_bright"] as Array).size() >= 3:
		var b: Array = cfg["fog_color_bright"]
		_fog_color_bright = Color(float(b[0]), float(b[1]), float(b[2]), 1.0)
	if cfg.has("fog_color_shadow") and cfg["fog_color_shadow"] is Array and (cfg["fog_color_shadow"] as Array).size() >= 3:
		var c: Array = cfg["fog_color_shadow"]
		_fog_color_shadow = Color(float(c[0]), float(c[1]), float(c[2]), 1.0)

	if _enabled and _noise_tex != null:
		if _shader_mat == null:
			_shader_mat = ShaderMaterial.new()
			_shader_mat.shader = FOG_WAVE_SHADER
		_shader_mat.set_shader_parameter(&"noise_tile_tex", _noise_tex)
		material = _shader_mat
		visible = true
		_recompute_wave_envelope()
		_sync_shader_uniforms()
	else:
		_enabled = false
		material = null
		visible = false
	queue_redraw()


func clear_fog_wave() -> void:
	_enabled = false
	_wave_strength = 0.0
	_front_progress = 0.0
	_phase_name = "dust_clear"
	material = null
	visible = false
	queue_redraw()


func is_enabled() -> bool:
	return _enabled


func set_time_sec(t: float) -> void:
	_time_s = maxf(0.0, t)
	_recompute_wave_envelope()
	_sync_shader_uniforms()
	queue_redraw()


func step_fog_wave(delta: float, cam_pos: Vector2, view_size: Vector2) -> void:
	if not _enabled:
		return
	_time_s += maxf(0.0, delta)
	_cam_pos = cam_pos
	if view_size.x > 32.0 and view_size.y > 32.0:
		_view_size = view_size
	position = _cam_pos - _view_size * 0.5
	_recompute_wave_envelope()
	_sync_shader_uniforms()
	queue_redraw()


func _smoothstep01(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _recompute_wave_envelope() -> void:
	var u := fposmod(_time_s, _cycle_period_s) / _cycle_period_s
	# Periodic 4-stage wave envelope:
	#   0.00..0.36 (~7.2s): dust_clear (continuous sunlit dust, clear visibility)
	#   0.36..0.54 (~3.6s): fog_rolling_in (thick fog wave rolls in from right -> left)
	#   0.54..0.80 (~5.2s): fog_dense (peak visibility-obscuring billowing fog bank)
	#   0.80..1.00 (~4.0s): fog_clearing (breaks apart smoothly back to sunlit dust)
	if u < 0.36:
		_phase_name = "dust_clear"
		_wave_strength = 0.0
		_front_progress = 0.0
	elif u < 0.54:
		_phase_name = "fog_rolling_in"
		var k := _smoothstep01((u - 0.36) / 0.18)
		_wave_strength = k
		_front_progress = k
	elif u < 0.80:
		_phase_name = "fog_dense"
		var hold_u := (u - 0.54) / 0.26
		_wave_strength = 0.92 + 0.08 * sin(hold_u * PI)
		_front_progress = 1.0
	else:
		_phase_name = "fog_clearing"
		var k_out := _smoothstep01((u - 0.80) / 0.20)
		_wave_strength = 1.0 - k_out
		_front_progress = 1.0 - k_out * 0.45


func _sync_shader_uniforms() -> void:
	if _shader_mat == null:
		return
	var dir_sign := 1.0 if _direction == "left_to_right" else -1.0
	_shader_mat.set_shader_parameter(&"time_sec", _time_s)
	_shader_mat.set_shader_parameter(&"drift_speed", _drift_speed)
	_shader_mat.set_shader_parameter(&"direction_sign", dir_sign)
	_shader_mat.set_shader_parameter(&"dust_opacity", _dust_opacity)
	_shader_mat.set_shader_parameter(&"fog_wave_strength", _wave_strength)
	_shader_mat.set_shader_parameter(&"fog_front_progress", _front_progress)
	_shader_mat.set_shader_parameter(&"fog_max_opacity", _fog_max_opacity)
	_shader_mat.set_shader_parameter(&"camera_offset", _cam_pos)
	_shader_mat.set_shader_parameter(&"viewport_size", _view_size)
	_shader_mat.set_shader_parameter(&"dust_color_sun", Vector3(_dust_color_sun.r, _dust_color_sun.g, _dust_color_sun.b))
	_shader_mat.set_shader_parameter(&"fog_color_bright", Vector3(_fog_color_bright.r, _fog_color_bright.g, _fog_color_bright.b))
	_shader_mat.set_shader_parameter(&"fog_color_shadow", Vector3(_fog_color_shadow.r, _fog_color_shadow.g, _fog_color_shadow.b))


func _draw() -> void:
	if not _enabled:
		return
	draw_rect(Rect2(Vector2.ZERO, _view_size), Color.WHITE, true)


func get_fog_wave_states() -> Dictionary:
	if not _enabled:
		return {}
	return {
		"enabled": true,
		"direction": _direction,
		"cycle_period_s": _cycle_period_s,
		"time_s": _time_s,
		"phase_name": _phase_name,
		"wave_strength": _wave_strength,
		"front_progress": _front_progress,
		"dust_opacity": _dust_opacity,
		"fog_max_opacity": _fog_max_opacity,
		"visibility_obscuration_pct": round(_wave_strength * _fog_max_opacity * 1000.0) / 10.0,
		"debuff_pct": 0.0,
	}
