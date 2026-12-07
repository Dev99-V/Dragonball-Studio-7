shader_type canvas_item;
render_mode unshaded, blend_add;

// Eerie 60FPS Dark-Cloud Storm Lightning Shader (100% GL Compatibility / OpenGL3 / WebGL2 / Mobile)
// 1 Draw Call batched via v_modulate:
//   v_modulate.r = strike seed [0..1] (varies per storm cell & strike cycle for unique shapes)
//   v_modulate.g = mode (<0.50: deep volumetric in-cloud sheet glow; >=0.50: forked intra-cloud lightning vein)
//   v_modulate.b = intensity [0..1]
//   v_modulate.a = temporal flash envelope [0..1]

uniform float u_time = 0.0;

varying vec4 v_modulate;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.17);
	return fract(p.x * p.y);
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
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
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.04 + vec2(9.2, 5.7);
		amp *= 0.48;
	}
	return v;
}

float bolt_jitter(float t, float s) {
	float j = 0.0;
	j += (vnoise(vec2(t * 5.2 + s * 13.7, s * 3.1)) - 0.5) * 0.24;
	j += (vnoise(vec2(t * 12.8 + s * 29.3, s * 7.4)) - 0.5) * 0.11;
	j += (vnoise(vec2(t * 28.0 + s * 51.1, s * 11.9)) - 0.5) * 0.045;
	return j;
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float seed = v_modulate.r * 73.1;
	float mode = v_modulate.g;
	float intensity = v_modulate.b;
	float env = v_modulate.a;

	float edge_mask = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x)
		* smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.84, UV.y);

	if (env <= 0.004 || edge_mask <= 0.001) {
		COLOR = vec4(0.0);
	} else if (mode < 0.50) {
		// MODE 0: Volumetric In-Cloud Sheet Lightning & Brooding Storm Crevice Backlighting
		vec2 p = (UV - vec2(0.5, 0.46)) * vec2(2.0, 2.15);
		float r2 = dot(p, p);
		float pocket = exp(-r2 * 1.95) * (1.0 - smoothstep(0.58, 1.05, sqrt(r2)));

		// Organic swirling storm cloud density mask — illuminates fissures & undersides, keeps dark pillows moody!
		vec2 cp = vec2(UV.x * 4.4, UV.y * 3.1) + vec2(seed * 0.71, seed * 0.29);
		float warp = fbm(cp * 0.85 + vec2(u_time * 0.04, 0.0));
		float cloud_tex = fbm(cp * 1.35 + vec2(warp * 1.15, -warp * 0.65));
		float fissures = smoothstep(0.24, 0.70, cloud_tex);
		float hot_core = exp(-r2 * 5.2) * smoothstep(0.28, 0.72, cloud_tex);

		// Eerie cold storm palette: deep bruised violet outer -> electric indigo-blue -> pale icy flash core
		vec3 c_violet = vec3(0.36, 0.24, 0.86);
		vec3 c_blue = vec3(0.48, 0.72, 1.00);
		vec3 c_ice = vec3(0.92, 0.96, 1.00);

		vec3 col = mix(c_violet, c_blue, clamp(fissures * 1.20, 0.0, 1.0));
		col = mix(col, c_ice, clamp(hot_core * 1.45, 0.0, 1.0));

		float lum = (pocket * (0.34 + 0.86 * fissures) + hot_core * 0.78) * intensity * env * edge_mask;
		COLOR = vec4(col * lum, clamp(lum, 0.0, 1.0));
	} else {
		// MODE 1: Forked Spider-Web Intra-Cloud Lightning Veins (ducking behind dark storm clouds!)
		float flip_dir = hash11(seed * 1.37) > 0.5 ? 1.0 : -1.0;
		float sx = flip_dir > 0.0 ? UV.x : (1.0 - UV.x);
		float sy = UV.y;

		// Main lightning channel sweeping diagonally through the storm deck
		float tilt = (hash11(seed * 2.91) - 0.35) * 0.42;
		float base_y = 0.28 + 0.36 * sx + tilt * (sx - 0.5);
		float end_taper = sin(clamp((sx - 0.05) / 0.90, 0.0, 1.0) * 3.14159265);
		float main_y = base_y + bolt_jitter(sx, seed) * (0.38 + 0.78 * end_taper);
		float d_main = abs(sy - main_y);
		float main_mask = smoothstep(0.04, 0.13, sx) * smoothstep(0.96, 0.85, sx);

		// Primary core + glowing electric corona
		float core_main = exp(-d_main * 105.0) * main_mask;
		float halo_main = exp(-d_main * 18.0) * main_mask;

		// Fork 1 (long jagged split branching from mid-left)
		float f1_start = 0.22 + 0.16 * hash11(seed * 4.13);
		float f1_len = 0.34 + 0.14 * hash11(seed * 5.71);
		float f1_t = (sx - f1_start) / max(0.08, f1_len);
		float f1_dir = hash11(seed * 6.31) > 0.45 ? 1.0 : -1.0;
		float f1_anchor = 0.28 + 0.36 * f1_start + tilt * (f1_start - 0.5) + bolt_jitter(f1_start, seed) * (0.38 + 0.78 * sin(clamp((f1_start - 0.05) / 0.90, 0.0, 1.0) * 3.14159265));
		float f1_y = f1_anchor + f1_dir * (0.24 * f1_t + 0.07 * f1_t * f1_t) + bolt_jitter(f1_t * 1.45, seed + 19.7) * 0.62 * f1_t;
		float f1_valid = smoothstep(0.0, 0.05, f1_t) * smoothstep(1.0, 0.15, f1_t);
		float d_f1 = abs(sy - f1_y);
		float core_f1 = exp(-d_f1 * 135.0) * f1_valid * 0.86;
		float halo_f1 = exp(-d_f1 * 22.0) * f1_valid * 0.68;

		// Fork 2 (counter-branch splitting from mid-right)
		float f2_start = 0.48 + 0.16 * hash11(seed * 8.17);
		float f2_len = 0.30 + 0.14 * hash11(seed * 9.43);
		float f2_t = (sx - f2_start) / max(0.08, f2_len);
		float f2_dir = -f1_dir;
		float f2_anchor = 0.28 + 0.36 * f2_start + tilt * (f2_start - 0.5) + bolt_jitter(f2_start, seed) * (0.38 + 0.78 * sin(clamp((f2_start - 0.05) / 0.90, 0.0, 1.0) * 3.14159265));
		float f2_y = f2_anchor + f2_dir * (0.22 * f2_t) + bolt_jitter(f2_t * 1.55, seed + 37.3) * 0.54 * f2_t;
		float f2_valid = smoothstep(0.0, 0.05, f2_t) * smoothstep(1.0, 0.18, f2_t);
		float d_f2 = abs(sy - f2_y);
		float core_f2 = exp(-d_f2 * 148.0) * f2_valid * 0.78;
		float halo_f2 = exp(-d_f2 * 24.0) * f2_valid * 0.60;

		// Fork 3 (sharp eerie downward tendril off Fork 1)
		float f3_t = (f1_t - 0.38) / 0.52;
		float f3_anchor = f1_anchor + f1_dir * (0.24 * 0.38 + 0.07 * 0.38 * 0.38) + bolt_jitter(0.38 * 1.45, seed + 19.7) * 0.62 * 0.38;
		float f3_y = f3_anchor + (0.18 * f3_t) + bolt_jitter(f3_t * 1.8, seed + 61.9) * 0.44 * f3_t;
		float f3_valid = smoothstep(0.0, 0.06, f3_t) * smoothstep(1.0, 0.20, f3_t);
		float d_f3 = abs(sy - f3_y);
		float core_f3 = exp(-d_f3 * 165.0) * f3_valid * 0.66;
		float halo_f3 = exp(-d_f3 * 28.0) * f3_valid * 0.48;

		// Cloud-billow occlusion so lightning visibly weaves IN AND OUT behind dark storm clouds!
		float cloud_occ = 0.52 + 0.48 * smoothstep(0.22, 0.70, fbm(vec2(UV.x * 5.2, UV.y * 3.6) + vec2(seed * 0.41, seed * 0.17)));

		float core_sum = clamp((core_main + core_f1 + core_f2 + core_f3) * cloud_occ, 0.0, 1.45);
		float halo_sum = clamp((halo_main + halo_f1 + halo_f2 + halo_f3) * (0.66 + 0.34 * cloud_occ), 0.0, 1.10);

		vec3 c_corona = vec3(0.38, 0.30, 0.94);
		vec3 c_plasma = vec3(0.60, 0.82, 1.00);
		vec3 c_white = vec3(0.97, 0.99, 1.00);

		vec3 bolt_col = c_corona * halo_sum * 0.82 + mix(c_plasma, c_white, clamp(core_sum * 0.92, 0.0, 1.0)) * core_sum * 1.38;
		float final_gain = intensity * env * edge_mask;
		COLOR = vec4(bolt_col * final_gain, clamp((core_sum + halo_sum * 0.70) * final_gain, 0.0, 1.0));
	}
}
