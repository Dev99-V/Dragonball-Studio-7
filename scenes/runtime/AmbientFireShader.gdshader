shader_type canvas_item;
render_mode unshaded;

// Realistic 60FPS Volumetric Turbulent Fire, Deep Blast Crater Molten Scorch & Soft Embers
// 100% GL Compatibility (OpenGL3 / WebGL2 / Mobile 60FPS), 1 Draw Call batched via v_modulate:
//   v_modulate.r = unique phase seed [0..1]
//   v_modulate.g = mode (<0.45: volumetric turbulent fire; 0.45..0.78: crater molten scorch; >0.78: soft glowing ember)
//   v_modulate.b = intensity [0..1]
//   v_modulate.a = opacity [0..1]

uniform float u_time = 0.0;

varying vec4 v_modulate;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.17);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.08 + vec2(11.3, 6.7);
		amp *= 0.5;
	}
	return v;
}

float ridged_fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		float n = 1.0 - abs(vnoise(p) * 2.0 - 1.0);
		v += amp * n * n;
		p = rot * p * 2.12 + vec2(7.1, 13.4);
		amp *= 0.48;
	}
	return v;
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float seed = v_modulate.r * 59.3;
	float mode = v_modulate.g;
	float intensity = v_modulate.b;
	float opacity = v_modulate.a;

	float edge_mask = smoothstep(0.0, 0.09, UV.x) * smoothstep(1.0, 0.91, UV.x)
		* smoothstep(0.0, 0.09, UV.y) * smoothstep(1.0, 0.91, UV.y);

	if (mode > 0.78) {
		// MODE 2: Soft glowing floating ember spark
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float r2 = dot(p, p);
		float halo = exp(-r2 * 4.5);
		float core = exp(-r2 * 18.0);
		vec3 col = mix(vec3(1.0, 0.30, 0.03), vec3(1.0, 0.92, 0.52), clamp(core * 1.4, 0.0, 1.0));
		float a = clamp(halo * 0.92, 0.0, 1.0) * intensity * opacity * edge_mask;
		COLOR = vec4(col, a);
	} else if (mode >= 0.45) {
		// MODE 1: Deep Blast-Zone Crater Aftermath — glowing molten red-orange scorch cracks + warm ember heat
		vec2 p = (UV - vec2(0.5, 0.58)) * vec2(2.0, 2.25);
		float r = length(p);
		float bowl = exp(-r * r * 2.25) * (1.0 - smoothstep(0.60, 1.0, r));
		float pulse = 0.76 + 0.24 * sin(u_time * 1.85 + seed);

		vec2 cp = vec2(UV.x * 7.5, UV.y * 5.6) + vec2(seed * 0.7, seed * 0.31);
		float warp = fbm(cp * 0.9 + vec2(0.0, -u_time * 0.14));
		float ridge = ridged_fbm(cp * 1.35 + vec2(warp * 1.1, u_time * 0.10));
		float cracks = pow(clamp(ridge, 0.0, 1.0), 3.6) * bowl;

		// Subtle warm ember shimmer rising gently out of crater floor
		float y_up = clamp(1.0 - UV.y, 0.0, 1.0);
		float hn = fbm(vec2(UV.x * 5.2, y_up * 3.4 - u_time * 1.35) + seed);
		float haze = smoothstep(0.38, 0.82, hn) * exp(-p.x * p.x * 2.5) * smoothstep(0.06, 0.30, y_up) * (1.0 - smoothstep(0.42, 0.94, y_up));

		// Pure fiery crimson -> molten orange -> golden hot core (ZERO greenish cast!)
		vec3 col_scorch = vec3(0.72, 0.12, 0.02);
		vec3 col_lava = mix(vec3(0.96, 0.26, 0.03), vec3(1.0, 0.68, 0.14), smoothstep(0.24, 0.68, cracks));
		vec3 col = mix(col_scorch, col_lava, clamp(cracks * 3.0, 0.0, 1.0));
		col = mix(col, vec3(0.95, 0.30, 0.04), haze * 0.45);
		float a = clamp((bowl * 0.30 * pulse + cracks * 1.08 * pulse + haze * 0.18) * intensity * opacity * edge_mask, 0.0, 0.86);
		COLOR = vec4(col, a);
	} else {
		// MODE 0: True Cinematic Volumetric Fire — subtractive high-frequency turbulent tongues & wisps!
		float y = 1.0 - UV.y; // 0 at bottom fuel bed, 1 at top tip
		float wind = (0.14 + 0.10 * sin(u_time * 1.35 + seed * 0.7)) * y * y;
		float x = (UV.x - 0.5) * 2.0 - wind;

		// High-detail domain-warped upward fire convection (ragged irregular base + curling flame tongues!)
		float speed = 3.05 + 0.65 * fract(seed * 0.17);
		vec2 base_p = vec2(x * 3.8, y * 3.0 - u_time * speed) + vec2(seed, seed * 0.43);
		float wx = fbm(base_p * 1.25 + vec2(0.0, -u_time * 1.05)) - 0.5;
		float wy = fbm(base_p * 1.75 + vec2(4.7, -u_time * 1.55)) - 0.5;
		vec2 warped_p = base_p + vec2(wx * 1.68, wy * 1.12);

		float turb_main = fbm(warped_p);
		float turb_fine = ridged_fbm(warped_p * 1.85 + vec2(0.0, -u_time * 1.35));
		float turb = mix(turb_main, turb_fine, 0.50);

		// Organic flat-hugged irregular rubble fuel bed -> narrow flickering separated ribbons as y rises!
		float x_wobbled = x + wx * (0.34 + 0.78 * y) + sin(y * 7.5 - u_time * 5.2 + seed) * 0.12 * y;
		float base_jit = 0.04 + 0.08 * vnoise(vec2(x * 4.5 + seed, u_time * 0.8));
		float radial_w = mix(0.78, 0.14, pow(y, 0.62));
		float base_soft = smoothstep(base_jit, base_jit + 0.14, y) * smoothstep(0.98, 0.28, y);
		float shape = exp(-(x_wobbled * x_wobbled) / max(0.035, radial_w * radial_w * 0.48)) * base_soft;

		// Strong subtractive turbulence carves delicate dancing tongues & dark curling gaps (NO solid blob!)
		float erode = (1.0 - turb) * (0.46 + 1.05 * pow(y, 0.74));
		float density = clamp((shape * 1.26 - erode) * (0.88 + 0.14 * sin(u_time * 8.6 + seed)), 0.0, 1.0);

		// Delicate wispy outer edges fading smoothly into twilight air
		float flame_a = smoothstep(0.06, 0.44, density);

		// Subtle rising dark-warm charcoal smoke curling naturally directly out of upper flame tips
		float smoke_n = fbm(vec2(x * 2.8 + wx * 0.7, y * 2.4 - u_time * 1.45) + vec2(seed + 8.3, seed));
		float smoke_env = exp(-x * x * 3.6) * smoothstep(0.26, 0.56, y) * smoothstep(0.98, 0.68, y);
		float smoke_a = smoothstep(0.36, 0.78, smoke_n) * smoke_env * 0.42;

		// Soft warm firelight ambient bleed bathing the concrete rubble around the fuel bed
		vec2 gp = vec2(x * 0.88, (y - 0.16) * 1.55);
		float amb_glow = exp(-dot(gp, gp) * 3.2) * (0.28 + 0.06 * sin(u_time * 6.2 + seed));

		// Authentic physical fire color ramp: deep crimson licks -> blazing orange -> rich gold -> tiny hot core!
		vec3 c_crimson = vec3(0.64, 0.08, 0.012);
		vec3 c_orange = vec3(0.96, 0.30, 0.02);
		vec3 c_gold = vec3(1.00, 0.68, 0.12);
		vec3 c_core = vec3(1.00, 0.92, 0.56);

		vec3 fcol = mix(c_crimson, c_orange, smoothstep(0.06, 0.34, density));
		fcol = mix(fcol, c_gold, smoothstep(0.34, 0.64, density));
		fcol = mix(fcol, c_core, smoothstep(0.62, 0.88, density) * (1.0 - smoothstep(0.08, 0.38, y)));

		// Composite dark smoke behind tips + subtle amber glow + rich dancing flame wisps
		vec3 c_smoke = vec3(0.11, 0.09, 0.12);
		float glow_a = amb_glow * 0.32;
		vec3 bg_col = mix(vec3(0.95, 0.32, 0.04), c_smoke, clamp(smoke_a / max(0.001, smoke_a + glow_a), 0.0, 1.0));
		float bg_a = clamp(smoke_a + glow_a, 0.0, 0.56);

		float final_a = clamp(flame_a * 0.90 + bg_a * (1.0 - flame_a * 0.85), 0.0, 0.94) * opacity * edge_mask;
		vec3 final_col = mix(bg_col, fcol * (0.88 + 0.18 * intensity), clamp(flame_a / max(0.001, flame_a + bg_a * 0.45), 0.0, 1.0));
		COLOR = vec4(final_col, final_a);
	}
}
