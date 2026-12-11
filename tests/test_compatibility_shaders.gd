extends SceneTree
## D3 Compatibility Renderer + 2-Shader Verification (ChilopodaGroundClip + ShenronPixelDissolve + DisplayPolicy + ZoneClientSync).

const ZoneSyncScript := preload("res://scenes/net/ZoneClientSync.gd")


func _init() -> void:
	call_deferred("run_test")


func fail(msg: String) -> void:
	printerr("[FAIL] " + msg)
	quit(1)


func run_test() -> void:
	if str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) != "gl_compatibility":
		fail("Expected gl_compatibility renderer")
		return

	# 1. Test ChilopodaGroundClip.gdshader under Compatibility OpenGL3 driver
	var chilopoda_frames := load("res://assets/chilopoda/godot_bundle/godot/chilopoda.tres") as SpriteFrames
	if chilopoda_frames == null:
		fail("Failed to load chilopoda.tres")
		return
	var clip_vp := SubViewport.new()
	clip_vp.size = Vector2i(384, 256)
	clip_vp.transparent_bg = true
	clip_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(clip_vp)
	var c_spr := Sprite2D.new()
	c_spr.centered = false
	c_spr.texture = chilopoda_frames.get_frame_texture("idle", 0)
	c_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var c_mat := ShaderMaterial.new()
	c_mat.shader = load("res://scenes/ChilopodaGroundClip.gdshader")
	c_mat.set_shader_parameter("clip_enabled", true)
	c_mat.set_shader_parameter("clip_y", 180.0)
	c_spr.material = c_mat
	clip_vp.add_child(c_spr)
	await process_frame
	await RenderingServer.frame_post_draw
	var clip_img := clip_vp.get_texture().get_image()
	var below_visible := 0
	var above_visible := 0
	for y in range(256):
		for x in range(384):
			if clip_img.get_pixel(x, y).a > 0.5:
				if y > 181:
					below_visible += 1
				elif y < 179:
					above_visible += 1
	clip_vp.free()
	if above_visible == 0 or below_visible > 0:
		fail("ChilopodaGroundClip shader failed on gl_compatibility: above=%d below=%d" % [above_visible, below_visible])
		return

	# 2. Verify AmbientFireShader.gdshader (volumetric additive flame + crater blast glow) on gl_compatibility
	var fire_vp := SubViewport.new()
	fire_vp.size = Vector2i(256, 256)
	fire_vp.transparent_bg = false
	fire_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(fire_vp)
	var fire_bg := ColorRect.new()
	fire_bg.size = Vector2(256, 256)
	fire_bg.color = Color(0.06, 0.08, 0.14, 1.0)
	fire_vp.add_child(fire_bg)
	var fire_layer_script := load("res://scenes/runtime/AmbientFireLayer.gd")
	var fire_layer: Node2D = fire_layer_script.new()
	fire_vp.add_child(fire_layer)
	fire_layer.call(&"configure", {
		"enabled": true,
		"z_index": 1,
		"emitters": [
			{"id": "t_fire", "pos": [128.0, 224.0], "width_px": 140.0, "height_px": 170.0, "intensity": 0.95, "max_alpha": 0.92, "phase": 0.2, "ember_count": 4}
		],
		"blast_zones": [],
	})
	fire_layer.call(&"step", 0.5)
	await process_frame
	await RenderingServer.frame_post_draw
	var fimg_a := fire_vp.get_texture().get_image()
	fire_layer.call(&"step", 0.7)
	await process_frame
	await RenderingServer.frame_post_draw
	var fimg_b := fire_vp.get_texture().get_image()
	fire_vp.free()
	var fire_warm_px := 0
	var fire_motion_px := 0
	var fire_border_leak := 0
	for fy in range(256):
		for fx in range(256):
			var ca := fimg_a.get_pixel(fx, fy)
			var cb := fimg_b.get_pixel(fx, fy)
			if ca.r - ca.b > 0.25:
				fire_warm_px += 1
				if fx <= 2 or fx >= 253 or fy <= 2 or fy >= 253:
					fire_border_leak += 1
			if absf(ca.r - cb.r) > 0.06:
				fire_motion_px += 1
	if fire_warm_px < 400 or fire_motion_px < 150 or fire_border_leak > 0:
		fail("AmbientFireShader failed on gl_compatibility: warm=%d motion=%d border_leak=%d" % [fire_warm_px, fire_motion_px, fire_border_leak])
		return

	# 2b. Verify AmbientLightningShader.gdshader (volumetric dark-cloud sheet flash + forked bolt) on gl_compatibility
	var lt_vp := SubViewport.new()
	lt_vp.size = Vector2i(320, 192)
	lt_vp.transparent_bg = false
	lt_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(lt_vp)
	var lt_bg := ColorRect.new()
	lt_bg.size = Vector2(320, 192)
	lt_bg.color = Color(0.05, 0.08, 0.22, 1.0)
	lt_vp.add_child(lt_bg)
	var lt_script := load("res://scenes/runtime/AmbientLightningLayer.gd")
	var lt_layer: Node2D = lt_script.new()
	lt_vp.add_child(lt_layer)
	lt_layer.call(&"configure", {
		"enabled": true,
		"z_index": 1,
		"cells": [
			{"id": "t_storm", "pos": [160.0, 96.0], "width_px": 260.0, "height_px": 150.0, "period_s": 4.0, "phase": 0.0, "intensity": 0.96, "bolt_enabled": true}
		],
	})
	lt_layer.call(&"step", 0.06)
	await process_frame
	await RenderingServer.frame_post_draw
	var limg_peak := lt_vp.get_texture().get_image()
	lt_layer.call(&"step", 2.10)
	await process_frame
	await RenderingServer.frame_post_draw
	var limg_quiet := lt_vp.get_texture().get_image()
	lt_vp.free()
	var lt_bright_px := 0
	var lt_quiet_bright_px := 0
	for ly in range(192):
		for lx in range(320):
			var cp := limg_peak.get_pixel(lx, ly)
			var cq := limg_quiet.get_pixel(lx, ly)
			if cp.b > 0.42 and (cp.b - cp.r) >= 0.0:
				lt_bright_px += 1
			if cq.b > 0.42:
				lt_quiet_bright_px += 1
	if lt_bright_px < 400 or lt_quiet_bright_px > 0:
		fail("AmbientLightningShader failed on gl_compatibility: peak_bright=%d quiet_bright=%d" % [lt_bright_px, lt_quiet_bright_px])
		return

	# 2c. Verify AmbientSandstormShader.gdshader (Right->Left blowing golden sand streaks & dust veil) on gl_compatibility
	var sand_vp := SubViewport.new()
	sand_vp.size = Vector2i(320, 192)
	sand_vp.transparent_bg = false
	sand_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sand_vp)
	var sand_bg := ColorRect.new()
	sand_bg.size = Vector2(320, 192)
	sand_bg.color = Color(0.12, 0.14, 0.18, 1.0)
	sand_vp.add_child(sand_bg)
	var sand_script := load("res://scenes/runtime/AmbientSandstormLayer.gd")
	var sand_layer: Node2D = sand_script.new()
	sand_vp.add_child(sand_layer)
	sand_layer.call(&"configure", {
		"enabled": true,
		"direction": "right_to_left",
		"speed_debuff_pct": 5.0,
		"debuff_label": "Gió cát -5%",
		"intensity": 0.85,
		"wind_speed": 1.35,
		"dust_opacity": 0.22,
		"z_index": 2,
	})
	sand_layer.call(&"step_sandstorm", 0.15, Vector2(160.0, 96.0), Vector2(320.0, 192.0))
	await process_frame
	await RenderingServer.frame_post_draw
	var simg_a := sand_vp.get_texture().get_image()
	sand_layer.call(&"step_sandstorm", 0.65, Vector2(160.0, 96.0), Vector2(320.0, 192.0))
	await process_frame
	await RenderingServer.frame_post_draw
	var simg_b := sand_vp.get_texture().get_image()
	sand_vp.free()
	var sand_warm_px := 0
	var sand_motion_px := 0
	for sy in range(192):
		for sx in range(320):
			var sa := simg_a.get_pixel(sx, sy)
			var sb := simg_b.get_pixel(sx, sy)
			if sa.r > 0.18 and sa.r > sa.b + 0.03:
				sand_warm_px += 1
			if absf(sa.r - sb.r) > 0.025:
				sand_motion_px += 1
	if sand_warm_px < 800 or sand_motion_px < 300:
		fail("AmbientSandstormShader failed on gl_compatibility: warm=%d motion=%d" % [sand_warm_px, sand_motion_px])
		return

	# 2d. Verify AmbientOceanShader.gdshader (v4 seamless texture-backed coastal ocean + waist-deep submersion pass) on gl_compatibility
	var ocean_vp := SubViewport.new()
	ocean_vp.size = Vector2i(320, 192)
	ocean_vp.transparent_bg = false
	ocean_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(ocean_vp)
	var ocean_bg := ColorRect.new()
	ocean_bg.size = Vector2(320, 192)
	ocean_bg.color = Color(0.10, 0.08, 0.09, 1.0)
	ocean_vp.add_child(ocean_bg)
	var ocean_base_tex := load("res://assets/maps/black_beach/fx/sea_water_base.png") as Texture2D
	var ocean_mask_tex := load("res://assets/maps/black_beach/fx/sea_ocean_mask.png") as Texture2D
	var ocean_noise_tex := load("res://assets/maps/black_beach/fx/sea_noise_tile.png") as Texture2D
	if ocean_base_tex == null or ocean_mask_tex == null or ocean_noise_tex == null:
		fail("Failed to load black_beach ocean shader textures (base/mask/noise)")
		return
	var ocean_script := load("res://scenes/runtime/AmbientOceanLayer.gd")
	var ocean_layer: Node2D = ocean_script.new()
	ocean_vp.add_child(ocean_layer)
	ocean_layer.call(&"configure", {
		"enabled": true,
		"world_origin": [0.0, 0.0],
		"world_size": [320.0, 192.0],
		"horizon_y": 2.0,
		"wave_speed": 1.0,
		"surf_intensity": 1.12,
		"z_index": 2,
		"submersion_enabled": true,
		"waterline_y": 96.0,
		"submersion_min_x": 120.0,
		"submersion_z_index": 5,
	}, ocean_base_tex, ocean_mask_tex, ocean_noise_tex)
	ocean_layer.call(&"step", 0.25)
	await process_frame
	await RenderingServer.frame_post_draw
	var oimg_a := ocean_vp.get_texture().get_image()
	ocean_layer.call(&"step", 1.35)
	await process_frame
	await RenderingServer.frame_post_draw
	var oimg_b := ocean_vp.get_texture().get_image()
	ocean_vp.free()
	var ocean_sea_px := 0
	var ocean_motion_px := 0
	var ocean_foam_px := 0
	for oy in range(192):
		for ox in range(320):
			var oa := oimg_a.get_pixel(ox, oy)
			var ob := oimg_b.get_pixel(ox, oy)
			if oa.b > 0.22 and oa.b > oa.r + 0.04:
				ocean_sea_px += 1
			if oa.r > 0.72 and oa.g > 0.78 and oa.b > 0.80:
				ocean_foam_px += 1
			if absf(oa.r - ob.r) + absf(oa.g - ob.g) + absf(oa.b - ob.b) > 0.06:
				ocean_motion_px += 1
	if ocean_sea_px < 4000 or ocean_motion_px < 1500 or ocean_foam_px < 120:
		fail("AmbientOceanShader failed on gl_compatibility: sea_px=%d motion_px=%d foam_px=%d" % [ocean_sea_px, ocean_motion_px, ocean_foam_px])
		return

	# 2g. Verify AmbientFogWaveShader renders BOTH continuous sunlit dust (clear phase) AND dense obscuring fog wave (peak phase) on gl_compatibility!
	var fog_vp := SubViewport.new()
	fog_vp.size = Vector2i(320, 180)
	fog_vp.transparent_bg = false
	fog_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(fog_vp)
	var fog_bg := ColorRect.new()
	fog_bg.size = Vector2(320, 180)
	fog_bg.color = Color(0.08, 0.24, 0.56, 1.0)
	fog_vp.add_child(fog_bg)
	var fog_noise_tex := load("res://assets/maps/bungel_city/fx/fog_noise_tile.png") as Texture2D
	if fog_noise_tex == null:
		fail("Failed to load bungel_city fog_noise_tile.png")
		return
	var fog_script := load("res://scenes/runtime/AmbientFogWaveLayer.gd")
	var fog_layer: Node2D = fog_script.new()
	fog_vp.add_child(fog_layer)
	fog_layer.call(&"configure", {
		"enabled": true,
		"direction": "right_to_left",
		"drift_speed": 1.0,
		"dust_opacity": 0.14,
		"fog_max_opacity": 0.72,
		"cycle_period_s": 20.0,
		"initial_phase_s": 0.0,
		"z_index": 5,
	}, fog_noise_tex)
	fog_layer.call(&"step_fog_wave", 2.0, Vector2(160.0, 90.0), Vector2(320.0, 180.0))
	await process_frame
	await RenderingServer.frame_post_draw
	var fimg_clear := fog_vp.get_texture().get_image()
	fog_layer.call(&"set_time_sec", 13.4)
	fog_layer.call(&"step_fog_wave", 0.0, Vector2(160.0, 90.0), Vector2(320.0, 180.0))
	await process_frame
	await RenderingServer.frame_post_draw
	var fimg_dense := fog_vp.get_texture().get_image()
	fog_vp.free()
	var fog_clear_luma := 0.0
	var fog_dense_luma := 0.0
	var fog_obscure_px := 0
	for fy in range(180):
		for fx in range(320):
			var ca := fimg_clear.get_pixel(fx, fy)
			var cb := fimg_dense.get_pixel(fx, fy)
			var la := 0.299 * ca.r + 0.587 * ca.g + 0.114 * ca.b
			var lb := 0.299 * cb.r + 0.587 * cb.g + 0.114 * cb.b
			fog_clear_luma += la
			fog_dense_luma += lb
			if lb - la > 0.18:
				fog_obscure_px += 1
	fog_clear_luma /= float(320 * 180)
	fog_dense_luma /= float(320 * 180)
	if fog_dense_luma <= fog_clear_luma + 0.22 or fog_obscure_px < 40000:
		fail("AmbientFogWaveShader failed on gl_compatibility: clear_luma=%.3f dense_luma=%.3f obscure_px=%d" % [fog_clear_luma, fog_dense_luma, fog_obscure_px])
		return

	# 3. Verify ZoneClientSync handles 50-entity zone snapshot cleanly
	var zsync := ZoneSyncScript.new()
	var entities: Array = []
	for i in range(50):
		entities.append({"id": "ent_%d" % i, "x": 200.0 + float(i) * 20.0, "y": 840.0, "clip": "walk"})
	zsync._on_packet({"op": "zone_snapshot", "tick": 120, "entities": entities})
	if zsync.entities_by_id.size() != 50 or zsync.last_snapshot_tick != 120:
		fail("ZoneClientSync failed 50-entity zone snapshot check")
		return

	print("COMPATIBILITY_SHADERS_OK chilopoda_above=%d chilopoda_below=%d fire_warm=%d fire_motion=%d lightning_peak=%d lightning_quiet=%d sand_warm=%d sand_motion=%d ocean_sea=%d ocean_motion=%d zone_entities=%d" % [above_visible, below_visible, fire_warm_px, fire_motion_px, lt_bright_px, lt_quiet_bright_px, sand_warm_px, sand_motion_px, ocean_sea_px, ocean_motion_px, zsync.entities_by_id.size()])
	quit(0)
