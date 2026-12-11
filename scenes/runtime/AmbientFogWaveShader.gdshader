shader_type canvas_item;
render_mode unshaded, blend_mix;

// DR7-Studio 60FPS 1-Draw-Call Continuous Sunlit Dust & Periodic Obscuring Fog Wave Shader (`GL Compatibility`)
// 100% hardware-filtered lookups into seamless periodic 256x256 `fog_noise_tile.png` + explicit `highp`
// world/scroll math -> ZERO procedural hash21/noise2d/floor() -> ZERO WebGL2/Mobile mediump vertical seams!
// Renders:
//   1) Always-on sunlit drifting airborne dust motes & subtle low-altitude dusty haze (`khói bụi liên tục`)
//   2) Periodic rolling thick bright dusty-fog banks (`sương mù theo từng đợt gây chắn tầm nhìn`) sweeping
//      organically across the battlefield with billowing cloud structure while HUD stays 100% crisp.

uniform sampler2D noise_tile_tex : filter_linear, repeat_enable;
uniform highp float time_sec = 0.0;
uniform highp float drift_speed = 1.0;
uniform float direction_sign = -1.0; // -1.0 = Right -> Left, +1.0 = Left -> Right
uniform float dust_opacity = 0.14;
uniform float fog_wave_strength = 0.0; // [0.0 .. 1.0] periodic wave envelope computed in GDScript
uniform float fog_front_progress = 0.0; // [0.0 .. 1.0] organic horizontal sweep progress
uniform float fog_max_opacity = 0.72;
uniform highp vec2 camera_offset = vec2(0.0, 0.0);
uniform highp vec2 viewport_size = vec2(1920.0, 1080.0);
uniform vec3 dust_color_sun = vec3(0.95, 0.91, 0.82);
uniform vec3 fog_color_bright = vec3(0.93, 0.93, 0.90);
uniform vec3 fog_color_shadow = vec3(0.73, 0.74, 0.72);

void fragment() {
	highp vec2 uv_h = UV;
	highp vec2 world_px = uv_h * viewport_size + camera_offset * 0.55;
	highp float t = time_sec * drift_speed;
	highp float dir = direction_sign;

	// 4 hardware-filtered seamless periodic noise samples (ZERO hash21/floor!)
	highp vec2 uv_macro_a = vec2(
		world_px.x * 0.00052 - t * 0.038 * dir,
		world_px.y * 0.00088 - t * 0.009
	);
	highp vec2 uv_macro_b = vec2(
		world_px.x * 0.00095 - t * 0.064 * dir + 0.37,
		world_px.y * 0.00145 + t * 0.014 + 0.21
	);
	highp vec2 uv_wisp = vec2(
		world_px.x * 0.00185 - t * 0.115 * dir,
		world_px.y * 0.00240 - world_px.x * 0.00018 * (-dir) - t * 0.020
	);
	highp vec2 uv_motes_a = vec2(
		world_px.x * 0.0042 - t * 0.19 * dir,
		world_px.y * 0.0052 + t * 0.032
	);
	highp vec2 uv_motes_b = vec2(
		world_px.x * 0.0074 - t * 0.29 * dir + 0.43,
		world_px.y * 0.0086 - t * 0.024 + 0.61
	);

	vec4 n_a = texture(noise_tile_tex, uv_macro_a);
	vec4 n_b = texture(noise_tile_tex, uv_macro_b);
	vec4 n_w = texture(noise_tile_tex, uv_wisp);
	vec4 n_m1 = texture(noise_tile_tex, uv_motes_a);
	vec4 n_m2 = texture(noise_tile_tex, uv_motes_b);

	// 1) Continuous sunlit battle dust haze + sparkling floating rubble dust motes & streaks (always active!)
	float height_ground_bias = mix(0.22, 1.0, smoothstep(0.16, 0.88, uv_h.y));
	float dust_cloud = clamp(n_a.r * 0.48 + n_b.g * 0.34 + n_w.b * 0.32, 0.0, 1.0);
	float dust_band = smoothstep(0.28, 0.82, dust_cloud);
	// Low-altitude drifting dusty streaks across the ruined street floor
	float streak_n = texture(noise_tile_tex, vec2(world_px.x * 0.0028 - t * 0.24 * dir, world_px.y * 0.0095 - world_px.x * 0.0003 * (-dir))).b;
	float dust_streaks = smoothstep(0.60, 0.92, streak_n) * mix(0.25, 1.0, smoothstep(0.35, 0.92, uv_h.y));
	float mote_a = smoothstep(0.60, 0.88, n_m1.a);
	float mote_b = smoothstep(0.64, 0.92, n_m2.a);
	float dust_motes = clamp(mote_a * 0.72 + mote_b * 0.62, 0.0, 1.0) * mix(0.45, 1.0, height_ground_bias);
	float dust_veil_a = dust_band * dust_opacity * height_ground_bias + dust_streaks * 0.14;
	float dust_total_a = clamp(dust_veil_a + dust_motes * 0.30, 0.0, 0.38);

	// 2) Periodic billowing obscuring fog wave (thick rolling wall of sunlit dusty mist genuinely obscuring visibility!)
	float fog_billow = clamp(n_a.r * 0.48 + n_b.r * 0.34 + n_w.g * 0.28, 0.0, 1.0);
	float fog_curl = clamp(n_b.g * 0.56 + n_w.b * 0.44, 0.0, 1.0);
	// Organic ragged advancing/receding fog bank front sweeping horizontally across the screen
	float sweep_axis = (dir < 0.0) ? (1.0 - uv_h.x) : uv_h.x;
	float organic_front = clamp(
		(fog_front_progress * 1.56 - sweep_axis * 0.62 + (fog_billow - 0.46) * 0.48),
		0.0,
		1.0
	);
	float wave_local = fog_wave_strength * mix(0.48, 1.0, smoothstep(0.0, 0.82, organic_front));
	// Thick visibility-obscuring bank spans the whole combat zone (strongest across ground & mid-air ruins!)
	float fog_vert = mix(0.76, 1.0, smoothstep(0.0, 0.36, uv_h.y));
	float fog_density = mix(0.72, 1.0, smoothstep(0.18, 0.82, fog_billow * 0.68 + fog_curl * 0.32));
	float fog_a = clamp(wave_local * fog_density * fog_vert * fog_max_opacity, 0.0, 0.88);

	// Combine continuous sunlit dust + dense obscuring fog wave cleanly
	float out_a = clamp(1.0 - (1.0 - dust_total_a) * (1.0 - fog_a), 0.0, 0.89);

	// Rich billowing cloud lighting: bright sun-bleached misty crests vs thicker ash-gray fog cores
	vec3 fog_rgb = mix(fog_color_shadow, fog_color_bright, smoothstep(0.22, 0.84, fog_billow * 0.62 + fog_curl * 0.20 + (1.0 - uv_h.y) * 0.24));
	vec3 dust_rgb = mix(dust_color_sun * 0.84, vec3(1.0, 0.98, 0.90), clamp(dust_motes * 0.72 + dust_streaks * 0.40 + dust_band * 0.22, 0.0, 1.0));
	float fog_mix_w = fog_a / max(0.001, fog_a + dust_total_a);
	vec3 out_rgb = mix(dust_rgb, fog_rgb, fog_mix_w);
	COLOR = vec4(out_rgb, out_a);
}
