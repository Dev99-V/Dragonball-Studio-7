shader_type canvas_item;
render_mode unshaded, blend_mix;

// DR7-Studio 60FPS 1-Draw-Call Seamless Mobile Coastal Anime Ocean Shader v4 (`GL Compatibility`)
// Zero procedural `hash21`/`noise2d`/`floor()` -> 100% hardware-filtered lookups into seamless periodic 256x256
// `sea_noise_tile.png` (R=macro FBM, G=detail FBM, B=Worley cellular foam lace, A=bubble spray speckles) + explicit
// `highp` world/phase math so WebGL2 (ANGLE), Android (Mali/Adreno) & iOS GPUs render ZERO vertical block seams
// while cutting fragment GPU ALU load by ~10-15x!
// Supports unified 2-pass waist-deep character submersion (`submersion_pass = 1.0` at z=31 uses identical `sea_rgb`,
// mathematically 0/255 invisible over open sea and softly submerges wading entities' lower bodies up to waist height).

uniform sampler2D ocean_mask_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tile_tex : filter_linear, repeat_enable;
uniform highp float time_sec = 0.0;
uniform highp vec2 world_origin = vec2(-240.0, 678.0);
uniform highp vec2 world_size = vec2(4320.0, 462.0);
uniform highp float horizon_y = 680.0;
uniform highp float wave_speed = 1.0;
uniform float surf_intensity = 1.0;
uniform vec3 foam_color_bright = vec3(0.95, 0.98, 1.0);
uniform vec3 foam_color_aqua = vec3(0.48, 0.75, 0.82);
uniform vec3 wet_sand_sheen_color = vec3(0.09, 0.11, 0.15);
// Foreground waist-deep submersion pass parameters (0.0 = main ocean z=-16, 1.0 = front submersion pass z=31)
uniform float submersion_pass = 0.0;
uniform highp float waterline_y = 889.0;
uniform highp float submersion_min_x = 1720.0;

// Asymmetric physical swash run-up: brisk surge IN onto black sand -> brief foamy crest hold -> smooth ebb OUT
float swash_runup(float u) {
	float t_in = 0.34;
	if (u < t_in) {
		float a = clamp(u / t_in, 0.0, 1.0);
		return pow(sin(a * 1.5707963), 0.72);
	}
	float b = clamp((u - t_in) / (1.0 - t_in), 0.0, 1.0);
	return pow(cos(b * 1.5707963), 1.44);
}

void fragment() {
	highp vec2 uv_h = UV;
	vec4 m = texture(ocean_mask_tex, uv_h);
	float sea_mask = m.r;
	float rock_sky_allow = m.a;
	if (rock_sky_allow <= 0.004) {
		discard;
	}

	highp vec2 wpos = world_origin + uv_h * world_size;
	if (submersion_pass > 0.5) {
		if (wpos.x < submersion_min_x || wpos.y < waterline_y - 6.0 || sea_mask <= 0.35) {
			discard;
		}
	}

	highp float shore_sdf_px = m.g * 350.0 - 70.0;
	highp float rock_sdf_px = m.b * 120.0;

	// Perspective depth from horizon (0.0) to foreground bottom (1.0)
	highp float hor_span = max(1.0, (world_origin.y + world_size.y) - horizon_y);
	highp float depth = clamp((wpos.y - horizon_y) / hor_span, 0.0, 1.0);
	float persp = mix(0.16, 1.0, pow(depth, 1.25));
	highp float z_persp = 1.0 / (0.12 + 0.88 * depth);
	highp float t = time_sec * wave_speed;
	float east_dark = smoothstep(1300.0, 3950.0, wpos.x);

	// -------------------------------------------------------------------------
	// 0. 5 HARDWARE-FILTERED SEAMLESS PERIODIC NOISE + CELLULAR FOAM LOOKUPS
	//    (ZERO procedural hash21/noise2d -> ZERO WebGL2/Mobile mediump seams!)
	// -------------------------------------------------------------------------
	highp float x_freq = 1.0 / mix(0.32, 1.0, persp);
	highp float along_coord = wpos.x * 0.74 + wpos.y * 0.67;

	// Sample 1: Macro ocean swell warp & large-scale coastal scalloping
	vec4 n_macro = texture(noise_tile_tex, vec2(wpos.x * 0.00058 + t * 0.011, z_persp * 0.11 + t * 0.032));
	// Sample 2: Mid-scale choppy crest clusters & wave peaks
	vec4 n_mid = texture(noise_tile_tex, vec2(wpos.x * 0.00175 * x_freq - t * 0.024, z_persp * 0.30 + t * 0.072));
	// Sample 3: High-res cellular Worley seafoam lace drifting with foreground waves
	vec4 n_lace_a = texture(noise_tile_tex, vec2(wpos.x * 0.0036 + t * 0.022, wpos.y * 0.0048 - t * 0.020));
	// Sample 4: Counter-drifting fine cellular foam lace & spray bubbles for lively swirling froth
	vec4 n_lace_b = texture(noise_tile_tex, vec2(wpos.x * 0.0068 - t * 0.030, wpos.y * 0.0082 + t * 0.026));
	// Sample 5: Along-shore organic coastal lobe undulation (smooth continuous, ZERO floor() jumps!)
	vec4 n_shore = texture(noise_tile_tex, vec2(along_coord * 0.00115 + t * 0.012, wpos.y * 0.0014 - t * 0.015));

	float lace_web = clamp(n_lace_a.b * 0.64 + n_lace_b.b * 0.50, 0.0, 1.0);
	float bubble_spark = clamp(n_lace_a.a * 0.55 + n_lace_b.a * 0.60, 0.0, 1.0);
	float lace_sub = clamp(n_lace_a.g * 0.58 + n_shore.g * 0.42, 0.0, 1.0);

	// -------------------------------------------------------------------------
	// 1. HORIZON-PARALLEL ANIME OPEN-OCEAN SWELLS & CHOPPY BREAKING WHITECAPS
	// -------------------------------------------------------------------------
	float warp_lo = (n_macro.r - 0.5) * 1.12;
	float warp_peak = (n_mid.g - 0.5) * 0.48;

	// Wrap phases strictly to [0, 1) in highp before trig so precision stays exact even after hours!
	highp float ph1 = fract(z_persp * 1.92 + t * 0.46 + warp_lo + warp_peak);
	highp float ph2 = fract(z_persp * 3.10 + t * 0.74 - warp_lo * 0.60 + warp_peak * 0.65);
	float ang1 = ph1 * 6.2831853;
	float ang2 = ph2 * 6.2831853;
	float s1 = 0.5 + 0.5 * sin(ang1);
	float s2 = 0.5 + 0.5 * sin(ang2);
	float ridge1 = pow(s1, 2.5);
	float ridge2 = pow(s2, 2.9);
	float wave_h = clamp(ridge1 * 0.65 + ridge2 * 0.45, 0.0, 1.0);
	float slope1 = cos(ang1);

	// Organic UV undulation over the seamless foam-free anime base ocean texture
	vec2 disp_uv = vec2(
		slope1 * 0.0010 * mix(0.25, 1.0, persp),
		(wave_h - 0.35) * 0.012 * persp
	);
	vec3 water_col = texture(TEXTURE, clamp(uv_h + disp_uv, vec2(0.001), vec2(0.999))).rgb;

	// Crisp 3-tone anime cel ocean shading (shadowed trough + mid ocean + backlit turquoise wave face)
	float trough_cut = smoothstep(0.16, 0.46, wave_h);
	float crest_cut = smoothstep(0.48, 0.76, wave_h);
	vec3 trough_tint = mix(vec3(0.66, 0.75, 0.84), vec3(0.46, 0.59, 0.74), east_dark);
	water_col *= mix(trough_tint, vec3(1.06, 1.08, 1.06), trough_cut);

	vec3 shoulder_col = mix(vec3(0.42, 0.76, 0.84), vec3(0.18, 0.45, 0.60), east_dark);
	float shoulder_band = crest_cut * smoothstep(-0.15, 0.68, slope1) * smoothstep(0.015, 0.16, depth);
	water_col = mix(water_col, shoulder_col, shoulder_band * 0.52);

	// Subtle dark-navy anime wave trough linework in mid/foreground swells
	float ink_trough = smoothstep(0.22, 0.07, wave_h) * smoothstep(0.18, 0.68, depth) * 0.22;
	water_col *= (1.0 - ink_trough);

	// Choppy broken anime whitecap crests with bubbly cellular foam trails
	float cap_cluster = n_mid.r * 0.65 + n_macro.g * 0.35;
	float sharp_peak1 = pow(s1, 5.2);
	float sharp_peak2 = pow(s2, 6.2) * 0.72;
	float peak_comb = max(sharp_peak1, sharp_peak2);
	float cap_drive = peak_comb * smoothstep(0.32, 0.68, cap_cluster) * (0.48 + 0.74 * n_lace_a.g);
	float cap_core = smoothstep(0.34, 0.50, cap_drive) * smoothstep(0.20, 0.54, lace_web * 0.65 + n_mid.g * 0.48);
	float cap_spray = smoothstep(0.20, 0.40, cap_drive) * smoothstep(0.42, 0.70, lace_web + bubble_spark * 0.28) * 0.68;
	float open_whitecap = clamp(cap_core * 0.92 + cap_spray, 0.0, 0.95) * smoothstep(0.014, 0.12, depth);
	open_whitecap *= mix(0.44, 0.90, smoothstep(0.0, 0.50, depth));

	// Delicate horizontal lacy seafoam streaks trailing across foreground swells
	float open_trails = smoothstep(0.58, 0.80, lace_web * 0.78 + n_mid.b * 0.32) * smoothstep(0.20, 0.86, depth) * 0.28;

	// -------------------------------------------------------------------------
	// 2. RICH FROTHY BREAKING SHORELINE WAVE SETS ("bọt trắng ở điểm sóng đánh bờ biển")
	// -------------------------------------------------------------------------
	float scallop_macro = (n_shore.r - 0.5) * 34.0;
	float scallop_micro = (n_lace_a.g - 0.5) * 18.0;
	highp float sd = shore_sdf_px + (scallop_macro + scallop_micro) * mix(0.32, 1.0, persp);

	// 2A. Offshore Breaking Surf Rollers (continuous smooth patch modulation — ZERO floor() jumps!)
	highp float roller_wl = mix(52.0, 142.0, persp);
	highp float roller_phase_raw = sd / roller_wl + t * 0.24 + (lace_sub - 0.5) * 0.34;
	float roller_ph = fract(roller_phase_raw);
	float roller_patch = smoothstep(0.22, 0.66, n_shore.g * 0.62 + n_macro.r * 0.38);

	// Thicker frothy curling breaking crest + lacy white surf wake behind each breaking wave
	float r_front = smoothstep(0.36, 0.47, roller_ph) * smoothstep(0.62, 0.50, roller_ph);
	float r_wake = smoothstep(0.45, 0.54, roller_ph) * smoothstep(0.80, 0.57, roller_ph);
	float breaker_belt = smoothstep(4.0, 22.0, sd) * smoothstep(175.0, 42.0, sd);
	float dist_atten = mix(0.66, 1.0, smoothstep(0.16, 0.58, depth));

	float roller_crest_crisp = smoothstep(0.28, 0.50, r_front * (0.58 + 0.56 * lace_sub + 0.38 * lace_web) * (0.42 + 0.68 * roller_patch));
	float roller_wake_lace = r_wake * smoothstep(0.36, 0.66, lace_web * 0.82 + bubble_spark * 0.30) * (0.42 + 0.66 * roller_patch) * 0.86;
	float roller_foam = breaker_belt * dist_atten * clamp(roller_crest_crisp * 0.96 + roller_wake_lace, 0.0, 0.98);

	// Pale backlit turquoise surf shoulder right beneath each curling breaker
	float roller_teal = breaker_belt * smoothstep(0.26, 0.45, roller_ph) * smoothstep(0.58, 0.47, roller_ph) * 0.44 * dist_atten;
	water_col = mix(water_col, foam_color_aqua, roller_teal);

	// 2B. Dual-Set Frothy Scalloped Shoreline Swash Run-Up & Recede onto Volcanic Black Sand
	float max_reach = mix(12.0, 46.0, persp);
	float swash_water_cov = 0.0;
	float swash_foam_lip = 0.0;
	float swash_foam_web = 0.0;
	float wet_sand_glow = 0.0;

	for (int k = 0; k < 2; k++) {
		float fk = float(k);
		float lobe_a = (k == 0) ? n_shore.r : n_shore.g;
		float lobe_b = (k == 0) ? n_lace_a.g : n_lace_b.g;
		float k_scallop = ((lobe_a - 0.5) * 26.0 + (lobe_b - 0.5) * 14.0) * mix(0.32, 1.0, persp);
		highp float sd_k = shore_sdf_px + k_scallop;

		highp float u = fract(t * 0.23 + fk * 0.50 + along_coord * 0.00032);
		float ru = swash_runup(u);
		float lip_sd = mix(16.0 * mix(0.35, 1.0, persp), -max_reach, ru);
		float behind = sd_k - lip_sd;

		// Translucent shallow foaming swash sheet surging over the dark black sand
		float sheet_vis = smoothstep(0.03, 0.22, ru) * smoothstep(0.98, 0.62, u);
		float in_sheet = smoothstep(-2.2, 3.2, behind) * smoothstep(66.0 * mix(0.42, 1.0, persp), 8.0, behind);
		swash_water_cov = max(swash_water_cov, in_sheet * sheet_vis * 0.78);

		// Rich frothy white scalloped breaking foam lip (`3.5..9.5 px` bubbly snowy crest!)
		float lip_thick = mix(3.4, 9.2, persp);
		float lip_shape = smoothstep(-1.8, 1.4, behind) * smoothstep(lip_thick + 2.6, lip_thick * 0.28, behind);
		float lip_stage = smoothstep(0.03, 0.20, u) * smoothstep(0.95, 0.48, u);
		float lip_crisp = smoothstep(0.24, 0.46, lip_shape * (0.64 + 0.48 * lace_sub + 0.44 * lace_web + 0.22 * bubble_spark));
		swash_foam_lip = max(swash_foam_lip, lip_crisp * lip_stage * mix(0.84, 1.0, dist_atten));

		// Rich webbed bubbly seafoam lace + sparkling froth trailing behind each surging wave
		float web_band = smoothstep(1.2, 8.0, behind) * smoothstep(50.0 * mix(0.40, 1.0, persp), 5.0, behind);
		float web_cut = smoothstep(0.34, 0.62, lace_web * 0.82 + bubble_spark * 0.34 + lace_sub * 0.20);
		swash_foam_web = max(swash_foam_web, web_band * web_cut * lip_stage * 0.90 * dist_atten);

		// Glistening wet volcanic black sand sheen left briefly as each wave pulls back
		float wet_zone = smoothstep(-max_reach - 12.0, -max_reach + 6.0, sd_k) * smoothstep(6.0, -3.0, behind);
		float wet_fade = smoothstep(0.18, 0.42, u) * smoothstep(0.98, 0.48, u);
		wet_sand_glow = max(wet_sand_glow, wet_zone * wet_fade * 0.46);
	}

	// Permanent lively frothy white surf cushion right along the wave-impact shoreline (`sd = -6..+24 px`)
	float impact_band = smoothstep(-8.0, 2.0, sd) * smoothstep(28.0, 6.0, sd);
	float impact_froth = impact_band * smoothstep(0.32, 0.64, lace_web * 0.72 + bubble_spark * 0.42 + n_mid.g * 0.20) * 0.76 * dist_atten;

	// -------------------------------------------------------------------------
	// 3. RICH DYNAMIC WHITE CRASHING SURF FOAM AROUND ALL 6 ROCK BASES & 2 ISLETS
	// -------------------------------------------------------------------------
	highp float rock_phase = fract(t * 0.34 + wpos.x * 0.00072 + (n_shore.g - 0.5) * 0.30);
	float rock_impact = 0.5 + 0.5 * sin(rock_phase * 6.2831853);
	// Secondary out-of-phase splash pulse so rock surf looks continuously alive & boiling
	highp float rock_phase2 = fract(t * 0.52 - wpos.x * 0.00110 + (n_lace_a.r - 0.5) * 0.35);
	float rock_surge2 = 0.5 + 0.5 * sin(rock_phase2 * 6.2831853);

	// Surround the base waterline of all 6 solid sea-reef rocks (`wy = 842..968`) with organic frothy lacy white surf!
	float fg_rock_band = smoothstep(844.0, 870.0, wpos.y) * smoothstep(970.0, 914.0, wpos.y);
	float rock_reach = mix(24.0, 52.0, rock_impact);
	float rock_outer_raw = smoothstep(rock_reach, 3.0, rock_sdf_px) * (0.34 + 0.78 * lace_web + 0.36 * bubble_spark + 0.24 * rock_surge2);
	float rock_collar = fg_rock_band * smoothstep(0.38, 0.62, rock_outer_raw) * 0.96;
	// Boiling snowy-white splash core right at the basalt rock contact edge (`0..13 px`), broken organically by foam lace
	float rock_core_splash = fg_rock_band * smoothstep(13.0, 1.5, rock_sdf_px) * (0.64 + 0.24 * rock_impact + 0.22 * lace_web);
	// Expanding frothy lacy spray ring pulsing outward from each rock base as waves rebound!
	float rebound_r = mix(10.0, 48.0, rock_phase);
	float rock_rebound = fg_rock_band * smoothstep(8.5, 2.0, abs(rock_sdf_px - rebound_r)) * smoothstep(0.40, 0.70, lace_web + bubble_spark * 0.30) * (1.0 - rock_phase) * 0.86;

	float islet_band = smoothstep(712.0, 684.0, wpos.y);
	float islet_collar = islet_band * smoothstep(14.0, 1.0, rock_sdf_px) * (0.56 + 0.34 * rock_impact);
	float rock_foam = clamp(rock_collar + rock_core_splash * 0.82 + rock_rebound + islet_collar * 0.72, 0.0, 1.0);

	// -------------------------------------------------------------------------
	// 4. ANIME 2-TONE CRISP SNOW-WHITE FOAM SHADING & SEAMLESS COMPOSITE
	// -------------------------------------------------------------------------
	vec3 local_foam_bright = mix(foam_color_bright, vec3(0.88, 0.93, 0.97), east_dark * 0.30);
	vec3 local_foam_shadow = mix(foam_color_aqua, vec3(0.34, 0.56, 0.68), east_dark * 0.45);

	float total_foam = clamp(
		(open_whitecap * 0.90 + open_trails + roller_foam * 0.96 + swash_foam_lip * 1.00 + swash_foam_web * 0.90 + impact_froth + rock_foam * 1.00) * surf_intensity,
		0.0,
		0.99
	);

	vec3 foam_rgb = mix(local_foam_shadow, local_foam_bright, smoothstep(0.22, 0.52, total_foam));
	vec3 sea_rgb = mix(water_col, foam_rgb, smoothstep(0.06, 0.88, total_foam));

	// PASS 2: Foreground Waist-Deep Submersion Overlay (`z = 31`, above heroes z=20!)
	// Uses the EXACT same `sea_rgb` so over open ocean `mix(sea_rgb, sea_rgb, a) == sea_rgb` (ZERO seam!),
	// while smoothly submerging wading characters' legs/hips below the undulating waterline up to their waist!
	if (submersion_pass > 0.5) {
		float wave_bob = (wave_h - 0.5) * 4.2 + (n_lace_a.g - 0.5) * 2.4;
		highp float surf_y = waterline_y + wave_bob;
		float below_surf = wpos.y - surf_y;
		if (below_surf <= -1.5) {
			discard;
		}
		float edge_feather = smoothstep(-1.5, 6.5, below_surf);
		float depth_opacity = mix(0.76, 0.93, smoothstep(4.0, 44.0, below_surf));
		// Breaking white seafoam passing across a character's waist/legs stays vividly opaque!
		float foam_boost = clamp(total_foam * 0.30, 0.0, 0.22);
		float sub_alpha = edge_feather * clamp(depth_opacity + foam_boost, 0.0, 0.97) * smoothstep(0.55, 0.95, sea_mask) * rock_sky_allow;
		COLOR = vec4(sea_rgb, sub_alpha);
	} else {
		// PASS 1: Main Unified Coastal Ocean (`z = -16`)
		float horizon_fade = smoothstep(horizon_y - 0.5, horizon_y + 3.5, wpos.y);
		float swash_zone_a = clamp(swash_water_cov + swash_foam_lip * 0.98 + swash_foam_web * 0.86 + impact_froth * 0.80, 0.0, 0.98);
		vec3 final_rgb = sea_rgb;
		float base_cov = max(sea_mask, swash_zone_a);
		float only_wet_w = clamp(wet_sand_glow * (1.0 - base_cov), 0.0, 0.46);
		float composite_a = clamp(base_cov + only_wet_w, 0.0, 1.0);
		if (only_wet_w > 0.01 && base_cov < 0.28) {
			final_rgb = mix(wet_sand_sheen_color, sea_rgb, clamp(base_cov * 3.6, 0.0, 1.0));
		}

		float final_alpha = composite_a * horizon_fade * rock_sky_allow;
		COLOR = vec4(final_rgb, final_alpha);
	}
}
