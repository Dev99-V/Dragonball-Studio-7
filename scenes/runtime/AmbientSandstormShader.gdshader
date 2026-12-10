shader_type canvas_item;
render_mode unshaded, blend_mix;

// 60FPS Mobile GL Compatibility Sandstorm Overlay Shader (1 Draw Call!)
// Wind direction: Right -> Left (-X) with slight downward slant, fine sparkling sand grains + sweeping translucent dust gusts.

uniform float time_sec = 0.0;
uniform float wind_speed = 1.35;
uniform float intensity = 0.78;
uniform float dust_opacity = 0.20;
uniform float direction_sign = -1.0; // -1.0 = Right -> Left, +1.0 = Left -> Right
uniform vec2 camera_offset = vec2(0.0, 0.0);
uniform vec2 viewport_size = vec2(1920.0, 1080.0);
uniform vec3 sand_color_light = vec3(0.95, 0.80, 0.48);
uniform vec3 sand_color_deep = vec3(0.76, 0.56, 0.28);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	for (int i = 0; i < 3; i++) {
		v += amp * noise2d(p);
		p = p * 2.04 + vec2(17.3, 9.7);
		amp *= 0.48;
	}
	return v;
}

float sand_streak_layer(vec2 uv_px, float cell_w, float cell_h, float spd_px, float slope_y, float seed_off) {
	// Transform coordinates along wind vector (direction_sign = -1 moves streaks right -> left!)
	vec2 p = uv_px;
	p.y -= p.x * slope_y * (-direction_sign);
	p.x -= time_sec * spd_px * direction_sign;
	vec2 cell = floor(vec2(p.x / cell_w, p.y / cell_h));
	vec2 loc = fract(vec2(p.x / cell_w, p.y / cell_h));
	float rnd = hash21(cell + vec2(seed_off, seed_off * 1.7));
	if (rnd < 0.72) {
		return 0.0;
	}
	float cy = 0.2 + 0.6 * hash21(cell + vec2(seed_off + 3.1, 11.4));
	float streak_len = 0.26 + 0.52 * hash21(cell + vec2(7.9, seed_off + 5.2));
	float x_start = 0.08 + (0.84 - streak_len) * hash21(cell + vec2(2.3, seed_off + 9.1));
	float dx = (loc.x - x_start) / max(0.05, streak_len);
	float in_x = smoothstep(0.0, 0.22, dx) * (1.0 - smoothstep(0.68, 1.0, dx));
	float dy = abs(loc.y - cy);
	float in_y = 1.0 - smoothstep(0.02, 0.14, dy);
	float sparkle = 0.65 + 0.35 * sin(time_sec * 11.0 + rnd * 42.0);
	return in_x * in_y * sparkle;
}

void fragment() {
	vec2 world_px = UV * viewport_size + camera_offset * 0.45;
	// Subtle low-altitude windblown golden dust veil (stronger toward lower 65% of screen so sky stays crisp!)
	float height_weight = mix(0.32, 1.0, smoothstep(0.12, 0.92, UV.y));
	vec2 gust_uv = vec2(
		world_px.x * 0.0014 - time_sec * wind_speed * 0.58 * direction_sign,
		world_px.y * 0.0036 - world_px.x * 0.00022 * (-direction_sign)
	);
	float gust_n = fbm3(gust_uv);
	float gust_band = smoothstep(0.36, 0.84, gust_n);
	float surge = 0.76 + 0.24 * sin(time_sec * 1.15 + UV.x * 2.2);

	// 2 parallax layers of fast blowing golden sand streaks/grains (Right -> Left)
	float streaks_far = sand_streak_layer(world_px * 0.85, 165.0, 22.0, 560.0 * wind_speed, 0.10, 1.3);
	float streaks_near = sand_streak_layer(world_px, 118.0, 18.0, 920.0 * wind_speed, 0.13, 8.7);
	// Fine crisp blowing sand dots
	vec2 grain_p = world_px;
	grain_p.y -= grain_p.x * 0.12 * (-direction_sign);
	grain_p.x -= time_sec * 740.0 * wind_speed * direction_sign;
	vec2 g_cell = floor(grain_p / vec2(26.0, 14.0));
	vec2 g_loc = fract(grain_p / vec2(26.0, 14.0));
	float g_rnd = hash21(g_cell + vec2(23.1, 4.7));
	float grain = step(0.91, g_rnd) * (1.0 - smoothstep(0.08, 0.28, length((g_loc - vec2(0.5)) * vec2(1.0, 1.4))));

	float veil_a = gust_band * dust_opacity * height_weight * surge * intensity;
	float streak_a = clamp(streaks_far * 0.36 + streaks_near * 0.56 + grain * 0.52, 0.0, 0.78) * intensity * mix(0.55, 1.0, height_weight);
	float total_a = clamp(veil_a + streak_a * 0.72, 0.0, 0.48);

	vec3 col = mix(sand_color_deep, sand_color_light, clamp(gust_band * 0.65 + streaks_near * 0.5 + grain * 0.4, 0.0, 1.0));
	COLOR = vec4(col, total_a);
}
