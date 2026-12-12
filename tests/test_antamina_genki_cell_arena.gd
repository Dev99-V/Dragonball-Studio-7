extends SceneTree

var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		print("[FAIL] ", msg)
		_fails.append(msg)


func _make_mock_remote(arena: Node2D, uid: String, x: float, y: float, pk_on: bool) -> Dictionary:
	var n := Node2D.new()
	n.name = "MockRemote_" + uid
	n.position = Vector2(x, y)
	arena.fighters_layer.add_child(n)
	return {
		"id": uid,
		"character_id": "songoku",
		"display_name": uid,
		"is_remote_player": true,
		"alive": true,
		"hp": 1000.0,
		"max_hp": 1000.0,
		"mana": 100.0,
		"max_mana": 100.0,
		"stamina": 100.0,
		"max_stamina": 100.0,
		"stun_timer_s": 0.0,
		"hard_stun_timer_s": 0.0,
		"hit_flash_s": 0.0,
		"hit_shake_s": 0.0,
		"scale_val": 2.0,
		"pk_tan_sat": pk_on,
		"node": n,
	}


func _step_sim(arena: Node2D, fm: Object, steps: int, dt: float = 1.0 / 60.0) -> void:
	for _i in range(steps):
		arena.step_player_movement(dt, 0, 0, false, false, false, Vector2.ZERO)
		fm.call(&"step", dt)
		if arena.player_node != null and arena.player_node.has_method(&"is_hero_tapion") and bool(arena.player_node.call(&"is_hero_tapion")):
			arena.player_node.step_tapion_runtime(dt)


func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/ArenaSandbox.tscn")
	var arena := scene.instantiate() as Node2D
	root.add_child(arena)
	await process_frame
	arena.enable_field_mode(true, false)
	await process_frame
	var fm: Object = arena.get("field_manager")
	_check(fm != null, "FieldCombatManager initialized")

	# Verify MobileActionPad Slot 11 directly (touch HUD skips creation under headless DisplayServer)
	var PadScript: Script = load("res://scenes/runtime/MobileActionPad.gd")
	var pad: Control = PadScript.new()
	root.add_child(pad)
	pad.call(&"configure_for_character", "tapion", PackedStringArray(["kentaima_cast", "antamina_combo"]), false)
	var slot11_tap := str((pad.get("_slot_bindings") as Dictionary).get(11, ""))
	_check(slot11_tap == "empty", "Tapion Slot 11 is empty (NOT genki; got: %s)" % slot11_tap)
	pad.call(&"configure_for_character", "songoku", PackedStringArray(["genki_cast", "kame_ground_horiz"]), false)
	var slot11_goku := str((pad.get("_slot_bindings") as Dictionary).get(11, ""))
	_check(slot11_goku == "genki", "Son Goku Slot 11 bound to genki (got: %s)" % slot11_goku)
	pad.call(&"set_hero_genki_state", 0.0, false)
	_check(not bool(pad.get("_hero_airborne_for_genki")), "Slot 11 Genki marked not ready when grounded")
	pad.call(&"set_hero_genki_state", 0.0, true)
	_check(bool(pad.get("_hero_airborne_for_genki")), "Slot 11 Genki marked ready when airborne")
	pad.queue_free()

	# =========================================================================
	# PART 1: TAPION (OFFICIAL) ANTAMINA LOCKED FACING + OVERHEAD U-TURN ARC
	# =========================================================================
	arena.set_field_hero_visible(true, "tapion")
	await process_frame
	var tapion: Node2D = arena.player_node
	_check(tapion != null and bool(tapion.call(&"is_hero_tapion")), "Official Tapion active hero selected")

	var tspr := tapion.get_node_or_null("Sprite") as AnimatedSprite2D
	_check(tspr != null and tspr.sprite_frames != null and tspr.sprite_frames.get_animation_names().size() == 30, "Tapion pruned to exact 30 active body clips (got %d)" % (tspr.sprite_frames.get_animation_names().size() if (tspr != null and tspr.sprite_frames != null) else -1))
	for pruned_clip in [&"turntable_360", &"antamina_charge", &"antamina_rings", &"antamina_fire"]:
		_check(tspr != null and tspr.sprite_frames != null and not tspr.sprite_frames.has_animation(pruned_clip), "Pruned unused Tapion body clip absent: %s" % String(pruned_clip))

	var slots_arr: Array = fm.get("slots")
	_check(slots_arr.size() >= 3, "Field slots spawned (%d)" % slots_arr.size())
	var tgt_slot: Dictionary = slots_arr[0]
	var tgt_node: Node2D = tgt_slot["node"]
	var gy_800: float = float(arena.call(&"get_nearest_support_y_below", 800.0, 200.0))
	var gy_400: float = float(arena.call(&"get_nearest_support_y_below", 400.0, 200.0))
	var gy_1350: float = float(arena.call(&"get_nearest_support_y_below", 1350.0, 200.0))

	# Test 1A: Enemy starts LEFT -> Tapion locks facing LEFT -> enemy crosses RIGHT behind Tapion!
	tapion.position = Vector2(800.0, gy_800)
	tapion.scale = Vector2(absf(tapion.scale.x), tapion.scale.y) # Initially facing RIGHT before cast
	tgt_slot["alive"] = true
	tgt_slot["hp"] = 1000.0
	tgt_slot["max_hp"] = 1000.0
	tgt_node.position = Vector2(400.0, gy_400)
	fm.set("pointer_kind", "enemy")
	fm.set("pointer_slot_id", str(tgt_slot["id"]))
	fm.set("player_mana", 100.0)
	fm.set("player_infinite_mana", false)
	tapion.set("antamina_cooldown_s", 0.0)

	arena.call(&"_on_touch_action", "antamina")
	_check(bool(tapion.call(&"is_antamina_active")), "Antamina started charging")
	_check(tapion.scale.x < 0.0, "Tapion faced LEFT toward enemy at cast start (scale.x=%.2f)" % tapion.scale.x)

	# Step 1.0s into charge (still facing LEFT)
	var rotated_during_cast := false
	for _i in range(60):
		arena.step_player_movement(1.0 / 60.0, 0)
		fm.call(&"step", 1.0 / 60.0)
		tapion.step_tapion_runtime(1.0 / 60.0)
		if tapion.scale.x >= 0.0:
			rotated_during_cast = true

	# Teleport enemy BEHIND Tapion to the RIGHT (x = 1350)!
	tgt_node.position = Vector2(1350.0, gy_1350)
	var hp_before_uturn: float = float(tgt_slot["hp"])
	var saw_uturn_mode := false
	var min_proj_x := 99999.0
	var min_proj_y := 99999.0
	var max_proj_x := -99999.0

	# Step 5.0s (remaining 2.0s charge + 2.6s firing + ending)
	for _i in range(300):
		tgt_node.position = Vector2(1350.0, gy_1350) # Keep enemy on right behind Tapion
		arena.step_player_movement(1.0 / 60.0, 0)
		fm.call(&"step", 1.0 / 60.0)
		tapion.step_tapion_runtime(1.0 / 60.0)
		if bool(tapion.call(&"is_antamina_active")) and tapion.scale.x >= 0.0:
			rotated_during_cast = true
		var projs: Array = tapion.get("_active_projectiles")
		for pr in projs:
			if str(pr.get("curve_mode", "")) == "overhead_uturn":
				saw_uturn_mode = true
				var ppos: Vector2 = pr["pos"]
				min_proj_x = minf(min_proj_x, ppos.x)
				max_proj_x = maxf(max_proj_x, ppos.x)
				min_proj_y = minf(min_proj_y, ppos.y)

	var hp_after_uturn: float = float(tgt_slot["hp"])
	_check(not rotated_during_cast, "Tapion NEVER rotated during entire Antamina charge/fire/end when enemy crossed behind")
	_check(saw_uturn_mode, "Antamina spawned overhead_uturn Bezier beam when enemy crossed behind")
	_check(min_proj_x < tapion.position.x - 15.0, "U-turn beam launched FORWARD in front of Tapion (min_x=%.1f < %.1f)" % [min_proj_x, tapion.position.x - 15.0])
	_check(min_proj_y < tapion.position.y - 140.0, "U-turn beam curved HIGH OVER Tapion's head (min_y=%.1f < %.1f)" % [min_proj_y, tapion.position.y - 140.0])
	_check(hp_after_uturn < hp_before_uturn, "U-turn beam looped back behind Tapion and hit enemy (hp %.1f -> %.1f)" % [hp_before_uturn, hp_after_uturn])

	# =========================================================================
	# PART 2: SON GOKU GENKI (ASSETS, AIR-ONLY GATE, SLOT 11 HUD)
	# =========================================================================
	arena.set_field_hero_visible(true, "songoku")
	await process_frame
	var goku: Node2D = arena.player_node
	_check(goku != null and not (goku.has_method(&"is_hero_tapion") and bool(goku.call(&"is_hero_tapion"))), "Son Goku active hero selected")

	var gspr := goku.get_node_or_null("Sprite") as AnimatedSprite2D
	_check(gspr != null and gspr.sprite_frames != null and gspr.sprite_frames.has_animation(&"genki_cast"), "Goku SpriteFrames has genki_cast animation")
	_check(gspr != null and gspr.sprite_frames.get_frame_count(&"genki_cast") == 10, "Goku genki_cast has 10 whole-pose frames (incl. 4 overhead flutter loop frames; got %d)" % (gspr.sprite_frames.get_frame_count(&"genki_cast") if gspr != null else -1))

	var tfx := load("res://assets/fx/tapion_skills_fx/tapion_skills_fx.tres") as SpriteFrames
	_check(tfx != null and tfx.get_animation_names().size() == 19, "Official Tapion FX has exact 19 active clips (got %d)" % (tfx.get_animation_names().size() if tfx != null else -1))
	_check(tfx != null and not tfx.has_animation(&"antamina_flash_fx"), "Pruned unused antamina_flash_fx absent from tapion_skills_fx.tres")
	_check(tfx != null and tfx.has_animation(&"kentai_burn_fx") and tfx.get_frame_count(&"kentai_burn_fx") == 6, "Tapion FX has 6-frame looping kentai_burn_fx")

	var gfx := load("res://assets/fx/genki_fx/genki_fx.tres") as SpriteFrames
	_check(gfx != null and gfx.has_animation(&"genki_charge_fx") and gfx.has_animation(&"genki_charge_hold_fx") and gfx.has_animation(&"genki_fly_fx") and gfx.has_animation(&"genki_impact_fx") and gfx.has_animation(&"genki_explode_fx"), "Dedicated genki_fx.tres loads with all 5 clips")
	_check(gfx != null and gfx.get_frame_count(&"genki_charge_fx") == 12 and gfx.get_frame_count(&"genki_charge_hold_fx") == 4 and gfx.get_frame_count(&"genki_fly_fx") == 4 and gfx.get_frame_count(&"genki_impact_fx") == 4 and gfx.get_frame_count(&"genki_explode_fx") == 4, "genki_fx frame counts exact (12 smooth charge + 4 ray-ring hold + 4 fly + 4 impact + 4 explode)")
	_check(absf(float(fm.get("GENKI_ORB_FLIGHT_SPEED_PX_S")) - 1064.0) < 0.1, "Genki flight speed increased +40%% to 1064 px/s")

	var amb_layer := arena.get("_field_ambient_flash_node") as Node2D
	_check(amb_layer != null and amb_layer.z_index == 5, "Ambient flash layer z_index=5 (strictly above bg/trees -10/-20 and below monsters 10 / heroes 20)")

	# Transform Goku to SSJ1 on ground
	goku.set("is_ssj", true)
	goku.set("flight_state", "ground")
	goku.set("ki", 50.0)
	goku.set("genki_cooldown_s", 0.0)
	var gy_900: float = float(arena.call(&"get_nearest_support_y_below", 900.0, 200.0))
	goku.position = Vector2(900.0, gy_900)
	arena.set("player_vy", 0.0)
	fm.set("player_mana", 100.0)
	fm.set("player_hp", 1000.0)
	fm.set("player_dead", false)

	_check(not bool(arena.call(&"is_player_airborne_for_genki")), "Grounded Goku is NOT airborne for Genki")
	_check(not bool(fm.call(&"request_player_genki")), "Genki cast REJECTED while grounded")

	# =========================================================================
	# PART 3: PLAYER CONTRIBUTION COUNT (CAP 20, INCL. PK HOSTILE, EXCL. MONSTERS/BOSS)
	# =========================================================================
	var remotes: Dictionary = fm.get("remote_player_slots")
	remotes.clear()
	remotes["p1"] = _make_mock_remote(arena, "p1", 1180.0, gy_900, false)
	remotes["p2"] = _make_mock_remote(arena, "p2", 1240.0, gy_900, true)
	remotes["p3"] = _make_mock_remote(arena, "p3", 2200.0, gy_900, false)
	remotes["p4"] = _make_mock_remote(arena, "p4", 2300.0, gy_900, true)
	_check(int(fm.call(&"get_genki_contributing_player_count")) == 4, "Contrib count = 4 (counts peaceful + PK hostile players, excludes monsters/boss; got %d)" % int(fm.call(&"get_genki_contributing_player_count")))
	_check(absf(float(fm.call(&"get_genki_current_damage")) - 420.0) < 0.01, "Genki dmg with 4 players = 420 (got %.1f)" % float(fm.call(&"get_genki_current_damage")))

	# Add 20 extra players (24 total) -> MUST cap at 20 (500 dmg)
	for k in range(5, 25):
		var uid := "p%d" % k
		remotes[uid] = _make_mock_remote(arena, uid, 2350.0, gy_900, false)
	_check(int(fm.call(&"get_genki_contributing_player_count")) == 20, "Contrib count CAPPED at 20 with 24 players (got %d)" % int(fm.call(&"get_genki_contributing_player_count")))
	_check(absf(float(fm.call(&"get_genki_current_damage")) - 500.0) < 0.01, "Genki max dmg capped at 500 (got %.1f)" % float(fm.call(&"get_genki_current_damage")))
	# Remove extras back to 4 players
	for k in range(5, 25):
		var uid := "p%d" % k
		var n_rm: Node2D = remotes[uid]["node"]
		if is_instance_valid(n_rm):
			n_rm.queue_free()
		remotes.erase(uid)

	# =========================================================================
	# PART 4: AIRBORNE CAST + 5S CHARGE + BLUE WISPS + CC IMMUNITY + DEATH LOSS
	# =========================================================================
	goku.position = Vector2(900.0, gy_900 - 220.0)
	goku.scale = Vector2(absf(goku.scale.x), goku.scale.y)
	goku.set("flight_state", "hovering")
	goku.set("hover_timer_s", 3.0)
	goku.set("ki", 40.0)
	fm.set("player_mana", 100.0)
	fm.set("player_hp", 1000.0)
	fm.set("player_armor", 10.0)
	fm.set("player_armor_broken_timer_s", 0.0)
	fm.set("player_hard_stun_timer_s", 0.0)

	_check(bool(arena.call(&"is_player_airborne_for_genki")), "Mid-air SSJ1 Goku IS airborne for Genki")
	_check(bool(fm.call(&"request_player_genki")), "Genki cast ACCEPTED while mid-air SSJ1")
	_check(absf(float(fm.get("player_mana"))) < 0.01, "Genki consumed 100 MP")
	_check(bool(goku.get("genki_casting")), "goku.genki_casting = true")

	var start_y: float = goku.position.y
	var start_ki: float = float(goku.get("ki"))
	var seen_hold_frames: Dictionary = {}
	for _hi in range(90):
		arena.step_player_movement(1.0 / 60.0, 0)
		fm.call(&"step", 1.0 / 60.0)
		if String(gspr.animation) == "genki_cast" and gspr.frame >= 3 and gspr.frame <= 6:
			seen_hold_frames[gspr.frame] = true
	_check(absf(goku.position.y - start_y) < 1.0, "Goku stayed suspended mid-air during charge (dy=%.2f)" % absf(goku.position.y - start_y))
	_check(absf(float(goku.get("ki")) - start_ki) < 0.01, "Flight KI paused during Genki charge (ki=%.2f)" % float(goku.get("ki")))
	_check(seen_hold_frames.size() == 4, "Goku cycles ALL 4 fluttering overhead loop frames (#3..#6) @ 120ms during 5s charge (seen=%s)" % str(seen_hold_frames.keys()))
	_check((fm.get("_genki_wisps") as Array).size() > 0, "Continuous cyan energy wisps flying from players (%d active)" % (fm.get("_genki_wisps") as Array).size())

	# Test CC Immunity + Still Takes HP Damage
	var hp_pre_hit: float = float(fm.get("player_hp"))
	fm.call(&"apply_hard_stun_to_player", 2.5)
	_check(float(fm.get("player_hard_stun_timer_s")) == 0.0 and str(fm.get("_genki_phase")) == "charging", "Genki IMMUNE to hard stun")

	fm.call(&"apply_damage_to_player", 120.0, goku.position, false, "armor_break")
	_check(absf(float(fm.get("player_hp")) - (hp_pre_hit - 120.0)) < 0.1, "Goku STILL takes HP damage during Genki (%.1f -> %.1f)" % [hp_pre_hit, float(fm.get("player_hp"))])
	_check(float(fm.get("player_armor_broken_timer_s")) == 0.0 and str(fm.get("_genki_phase")) == "charging" and String(gspr.animation) == "genki_cast", "Goku IMMUNE to armor-break stun/hit interrupt during Genki")

	# Test Death Cancels Genki!
	fm.call(&"apply_damage_to_player", 9999.0, goku.position, false, "heavy")
	_check(bool(fm.get("player_dead")), "Goku died from lethal damage")
	_check(str(fm.get("_genki_phase")) == "" and not bool(goku.get("genki_casting")) and (fm.get("_genki_wisps") as Array).is_empty(), "Death immediately cancelled & lost Genki")

	# =========================================================================
	# PART 5: GROUND THROW (50..200PX AHEAD, IGNORES POINTED TARGET) + 700PX AOE + PK GATING
	# =========================================================================
	fm.call(&"respawn_player_at_left")
	goku.set("is_ssj", true)
	goku.set("genki_cooldown_s", 0.0)
	goku.set("flight_state", "hovering")
	goku.set("hover_timer_s", 3.0)
	goku.set("ki", 50.0)
	goku.position = Vector2(900.0, gy_900 - 220.0)
	goku.scale = Vector2(absf(goku.scale.x), goku.scale.y) # Facing RIGHT
	fm.set("player_mana", 100.0)
	fm.set("player_hp", 1000.0)
	fm.set("pk_tan_sat_enabled", false)
	fm.set("pk_special_mode_override", false)

	# Position 3 monsters: m_behind (pointed, behind Goku >700px away), m_in_range (inside 700px), m_far (>700px away)
	var m_behind: Dictionary = slots_arr[0]
	var m_in_range: Dictionary = slots_arr[1]
	var m_far: Dictionary = slots_arr[2]
	m_behind["alive"] = true; m_behind["hp"] = 1000.0; m_behind["max_hp"] = 1000.0; (m_behind["node"] as Node2D).position = Vector2(120.0, float(arena.call(&"get_nearest_support_y_below", 120.0, 200.0)))
	m_in_range["alive"] = true; m_in_range["hp"] = 1000.0; m_in_range["max_hp"] = 1000.0; (m_in_range["node"] as Node2D).position = Vector2(1520.0, float(arena.call(&"get_nearest_support_y_below", 1520.0, 200.0)))
	m_far["alive"] = true; m_far["hp"] = 1000.0; m_far["max_hp"] = 1000.0; (m_far["node"] as Node2D).position = Vector2(1960.0, float(arena.call(&"get_nearest_support_y_below", 1960.0, 200.0)))
	# Point at m_behind to prove throw NEVER aims at pointed target!
	fm.set("pointer_kind", "enemy")
	fm.set("pointer_slot_id", str(m_behind["id"]))

	# Reset remote player HP (p1 peaceful inside 700px, p2 PK hostile inside 700px)
	remotes["p1"]["hp"] = 1000.0; (remotes["p1"]["node"] as Node2D).position = Vector2(1200.0, gy_900)
	remotes["p2"]["hp"] = 1000.0; (remotes["p2"]["node"] as Node2D).position = Vector2(1260.0, gy_900)

	_check(bool(fm.call(&"request_player_genki")), "Second Genki cast started (facing RIGHT, pointed target behind at x=120)")

	var captured_land_pos := Vector2(-1.0, -1.0)
	var saw_throw_frame_7 := false
	var saw_throw_frame_8 := false
	var saw_throw_frame_9 := false
	var saw_explosion := false
	var saw_micro_shake := false
	var saw_ambient_flash := false
	# Step 7.2s (5.0s charge + 0.48s throw + flight + 0.40s impact + 0.48s explosion + settle)
	for _i in range(440):
		# Pin monsters so AI doesn't wander out of test positions
		(m_behind["node"] as Node2D).position.x = 120.0
		(m_in_range["node"] as Node2D).position.x = 1520.0
		(m_far["node"] as Node2D).position.x = 1960.0
		arena.step_player_movement(1.0 / 60.0, 0)
		fm.call(&"step", 1.0 / 60.0)
		if String(gspr.animation) == "genki_cast":
			if gspr.frame == 7:
				saw_throw_frame_7 = true
			elif gspr.frame == 8:
				saw_throw_frame_8 = true
			elif gspr.frame == 9:
				saw_throw_frame_9 = true
		var gprojs: Array = fm.get("_genki_projectiles")
		if captured_land_pos.x < 0.0 and gprojs.size() > 0:
			captured_land_pos = gprojs[0]["land_pos"]
		if (fm.get("_genki_explosions") as Array).size() > 0:
			saw_explosion = true
		if float(arena.get("_camera_shake_timer_s")) > 0.0:
			saw_micro_shake = true
		if float(fm.get("_genki_ambient_flash_s")) > 0.0:
			saw_ambient_flash = true

	_check(saw_throw_frame_7 and saw_throw_frame_8 and saw_throw_frame_9, "Goku played exact 3-frame throw (#7 wind-up -> #8 downward arc hurl -> #9 crouched follow-through)")
	_check(saw_micro_shake, "Genki impact frames 11..12 triggered light camera micro-shake")
	_check(saw_ambient_flash, "Genki impact frames 11..12 triggered under-entity ambient brightening flash")
	_check(float(arena.get("_camera_shake_timer_s")) <= 0.001, "Camera micro-shake decayed cleanly back to zero")
	_check(not bool(goku.get("genki_casting")), "goku.genki_casting cleared after throw")
	var land_dx: float = captured_land_pos.x - 900.0
	var expected_land_y: float = float(arena.call(&"get_nearest_support_y_below", captured_land_pos.x, gy_900 - 220.0))
	_check(land_dx >= 50.0 and land_dx <= 200.0, "Genki landed strictly in front within [50, 200]px ignoring pointed target behind (dx=%.1fpx)" % land_dx)
	_check(absf(captured_land_pos.y - expected_land_y) < 2.0, "Genki impacted exact terrain ground surface (y=%.1f vs %.1f)" % [captured_land_pos.y, expected_land_y])
	_check(saw_explosion, "Genki ground detonation explosion spawned")

	# Verify exact 700px AoE damage = 420 (400 base + 4*5) & PK Tàn Sát gating
	_check(absf(float(m_in_range["hp"]) - 580.0) < 0.5, "Monster inside 700px took exact 420 dmg (hp=%.1f)" % float(m_in_range["hp"]))
	_check(absf(float(m_far["hp"]) - 1000.0) < 0.5, "Monster outside 700px took 0 dmg (hp=%.1f)" % float(m_far["hp"]))
	_check(absf(float(m_behind["hp"]) - 1000.0) < 0.5, "Pointed monster behind (>700px) took 0 dmg (hp=%.1f)" % float(m_behind["hp"]))
	_check(absf(float(remotes["p1"]["hp"]) - 1000.0) < 0.5, "Peaceful remote player inside 700px (PK OFF) took 0 dmg (hp=%.1f)" % float(remotes["p1"]["hp"]))
	_check(absf(float(remotes["p2"]["hp"]) - 580.0) < 0.5, "Hostile PK remote player inside 700px took exact 420 dmg (hp=%.1f)" % float(remotes["p2"]["hp"]))

	# =========================================================================
	# PART 6: AUTO-BATTLE AI SURVIVAL RULES (HP < 30% HEAL, HP < 10% BARRIER)
	# =========================================================================
	goku.position = Vector2(900.0, gy_900)
	goku.set("flight_state", "ground")
	goku.set("is_ssj", true)
	goku.set("barrier_timer_s", 0.0)
	goku.set("barrier_cooldown_s", 0.0)
	goku.set("recover_timer_s", 0.0)
	goku.set("recover_cooldown_s", 0.0)
	arena.set("player_vy", 0.0)
	if gspr != null:
		gspr.play(&"idle_combat")

	# 6A: HP = 80% -> normal combat (NO barrier / NO recover)
	fm.set("player_hp", 800.0)
	var dec_80: Dictionary = fm.call(&"step_hero_auto_battle", 1.0 / 60.0)
	_check(str(dec_80.get("intent", "")) != "barrier" and str(dec_80.get("intent", "")) != "energy_recover", "Auto-Battle at 80%% HP uses normal combat (intent=%s)" % str(dec_80.get("intent", "")))

	# 6B: HP = 25% (< 30%) grounded -> triggers energy_recover!
	if gspr != null:
		gspr.play(&"idle_combat")
	fm.set("player_hp", 250.0)
	var dec_25: Dictionary = fm.call(&"step_hero_auto_battle", 1.0 / 60.0)
	_check(str(dec_25.get("intent", "")) == "energy_recover" and float(goku.get("recover_timer_s")) > 0.0, "Auto-Battle at 25%% HP (<30%%) auto-casts energy_recover (intent=%s)" % str(dec_25.get("intent", "")))

	# 6C: HP = 8% (< 10%) -> triggers barrier FIRST!
	goku.set("recover_timer_s", 0.0)
	goku.set("recover_cooldown_s", 0.0)
	goku.set("barrier_timer_s", 0.0)
	goku.set("barrier_cooldown_s", 0.0)
	if gspr != null:
		gspr.play(&"idle_combat")
	fm.set("player_hp", 80.0)
	var dec_8: Dictionary = fm.call(&"step_hero_auto_battle", 1.0 / 60.0)
	_check(str(dec_8.get("intent", "")) == "barrier" and float(goku.get("barrier_timer_s")) > 0.0, "Auto-Battle at 8%% HP (<10%%) auto-activates protective barrier (intent=%s)" % str(dec_8.get("intent", "")))

	# =========================================================================
	# PART 7: CELL ARENA 1-VIEW SOLO PVP MAP (RED-LINE FLOOR, TOPMOST PILLARS, NO MONSTERS, UI TOGGLE)
	# =========================================================================
	var map_btn: Button = arena.get("map_switch_button") as Button
	_check(map_btn != null, "Quick MapSwitchButton exists on ArenaSandbox HUD (NO transition header)")
	_check(bool(arena.call(&"switch_map", "cell_arena")), "switch_map('cell_arena') succeeded")
	await process_frame
	_check(str(arena.get("current_map_id")) == "cell_arena", "current_map_id == 'cell_arena'")
	_check(bool(arena.get("_fixed_single_view_map")), "Cell Arena is fixed 1-view map")
	_check(absf(float(arena.get("_map_left_x"))) < 0.1 and absf(float(arena.get("_map_right_x")) - 2400.0) < 0.1, "Cell Arena exact K70E 1-view width 0..2400")
	_check((fm.get("slots") as Array).size() == 0, "Cell Arena Solo PvP spawns ZERO monsters (slots=%d)" % (fm.get("slots") as Array).size())

	# Check exact red-line floor_profile interpolation at left apron, center ring, and right apron!
	var gy_left: float = float(arena.call(&"_ground_y_at", 100.0))
	var gy_ring: float = float(arena.call(&"_ground_y_at", 1200.0))
	var gy_right: float = float(arena.call(&"_ground_y_at", 2300.0))
	_check(absf(gy_left - 981.1) < 1.0, "Cell Arena left apron red-line floor y=%.1f (expected 981.1)" % gy_left)
	_check(absf(gy_ring - 935.2) < 1.0, "Cell Arena center ring red-line floor y=%.1f (expected 935.2)" % gy_ring)
	_check(absf(gy_right - 977.4) < 1.0, "Cell Arena right apron red-line floor y=%.1f (expected 977.4)" % gy_right)

	# Check solid red-line floor blocks skills aiming below floor AND 2 foreground pillars are z_index=80 with ZERO collision!
	_check(bool(arena.call(&"terrain_blocks_segment", Vector2(1200.0, 800.0), Vector2(1200.0, 960.0))), "Red-line floor blocks downward projectile cleanly")
	_check(not bool(arena.call(&"terrain_blocks_segment", Vector2(200.0, 600.0), Vector2(400.0, 600.0))), "Left foreground pillar does NOT block skills/projectiles")
	_check(not bool(arena.call(&"terrain_blocks_segment", Vector2(2050.0, 600.0), Vector2(2250.0, 600.0))), "Right foreground pillar does NOT block skills/projectiles")
	var pil_sp: Sprite2D = arena.get("_foreground_pillars") as Sprite2D
	_check(pil_sp != null and pil_sp.visible and pil_sp.z_index == 80, "2 front metallic pillars mounted on topmost world layer z_index=80 (visible=%s, z=%d)" % [str(pil_sp != null and pil_sp.visible), pil_sp.z_index if pil_sp != null else -1])

	# Verify K70E (2712x1220 -> 2400.8x1080 logic) fixed 1-view camera does NOT scroll when player walks across the ring!
	arena.call(&"apply_device_profile", "redmi_k70e")
	var cam: Camera2D = arena.get("_arena_camera") as Camera2D
	var p_ca: Node2D = arena.player_node
	p_ca.position = Vector2(300.0, float(arena.call(&"_ground_y_at", 300.0)))
	arena.call(&"_update_follow_camera")
	var cam_x_left: float = cam.position.x if cam != null else -1.0
	p_ca.position = Vector2(2100.0, float(arena.call(&"_ground_y_at", 2100.0)))
	arena.call(&"_update_follow_camera")
	var cam_x_right: float = cam.position.x if cam != null else -1.0
	_check(absf(cam_x_left - 1200.0) < 1.0 and absf(cam_x_right - 1200.0) < 1.0, "K70E 1-view camera locked at center x=1200 with ZERO scrolling (left=%.1f, right=%.1f)" % [cam_x_left, cam_x_right])

	# Verify switching back to rocky_plateau restores full 4-step map & 14 monsters cleanly!
	_check(bool(arena.call(&"switch_map", "rocky_plateau")), "switch_map('rocky_plateau') restored cleanly")
	await process_frame
	_check(str(arena.get("current_map_id")) == "rocky_plateau" and not bool(arena.get("_fixed_single_view_map")), "Back on rocky_plateau extended map")
	_check((fm.get("slots") as Array).size() == 14, "Rocky Plateau restored all 14 field monsters (slots=%d)" % (fm.get("slots") as Array).size())
	_check(pil_sp == null or not pil_sp.visible, "Cell Arena foreground pillars hidden on Rocky Plateau")

	# =========================================================================
	# PART 8: QA SUBAGENT REGRESSION LOCK (BUGS #1, #2, #3, #4, #7, #8)
	# =========================================================================
	# 8.1: Hero switch mid-Genki / mid-Atomic / mid-Kamehameha clears ALL hero combat state (Bug #1)
	arena.set_field_hero_visible(true, "songoku")
	await process_frame
	var g_qa: Node2D = arena.player_node
	g_qa.set("is_ssj", true)
	g_qa.set("flight_state", "hovering")
	g_qa.set("hover_timer_s", 3.0)
	g_qa.set("ki", 50.0)
	g_qa.set("genki_cooldown_s", 0.0)
	var gy_qa: float = float(arena.call(&"get_nearest_support_y_below", 900.0, 200.0))
	g_qa.position = Vector2(900.0, gy_qa - 220.0)
	fm.set("player_mana", 100.0)
	_check(bool(fm.call(&"request_player_genki")), "QA-8.1: Goku started Genki before hero switch")
	arena.set_field_hero_visible(true, "tapion")
	await process_frame
	_check(str(fm.get("_genki_phase")) == "" and (fm.get("_genki_wisps") as Array).is_empty() and (fm.get("_hero_atomic_pending_bolts") as Array).is_empty() and not bool(fm.get("_hero_kame_charging")), "QA-8.1: Switching Goku -> Tapion mid-Genki resets all Goku skill state cleanly")

	# 8.2: Remote online Tapion NEVER runs local combat/facing logic (Bug #2)
	arena.set_field_hero_visible(true, "songoku")
	await process_frame
	arena.set("player_facing_left", false)
	var tap_prefab: PackedScene = load("res://scenes/TapionHero.tscn")
	var remote_tap := tap_prefab.instantiate() as Node2D
	remote_tap.position = Vector2(1200.0, gy_qa)
	arena.fighters_layer.add_child(remote_tap)
	var s0_qa: Dictionary = (fm.get("slots") as Array)[0]
	s0_qa["alive"] = true
	s0_qa["hp"] = 1500.0
	var hp_before_remote := float(s0_qa["hp"])
	var rspr := remote_tap.get_node_or_null("Sprite") as AnimatedSprite2D
	if rspr != null:
		rspr.play(&"kentaima_cast")
		rspr.frame = 2
	for _ri in range(10):
		remote_tap.step_tapion_runtime(1.0 / 60.0)
	_check(absf(float(s0_qa["hp"]) - hp_before_remote) < 0.01 and not bool(arena.get("player_facing_left")), "QA-8.2: Remote Tapion never damages local slots or hijacks local player_facing_left")
	remote_tap.queue_free()

	# 8.3: Airborne Auto-Battle <30% HP stays in fast_drop until grounded and triggers energy_recover (Bug #3)
	arena.set_field_hero_visible(true, "tapion")
	await process_frame
	var t_qa: Node2D = arena.player_node
	t_qa.position = Vector2(900.0, gy_qa - 220.0)
	t_qa.set("flight_state", "hovering")
	t_qa.set("hover_timer_s", 3.0)
	t_qa.set("recover_timer_s", 0.0)
	t_qa.set("recover_cooldown_s", 0.0)
	t_qa.set("mahasenko_cooldown_s", 9.0)
	t_qa.set("kentaima_cooldown_s", 9.0)
	t_qa.set("antamina_cooldown_s", 9.0)
	fm.set("player_hp", 250.0)
	fm.set("player_mana", 0.0)
	var recovered_after_drop := false
	for _di in range(120):
		var dec_drop: Dictionary = fm.call(&"step_hero_auto_battle", 1.0 / 60.0)
		if str(dec_drop.get("intent", "")) == "energy_recover" or float(t_qa.get("recover_timer_s")) > 0.0:
			recovered_after_drop = true
			break
	_check(recovered_after_drop, "QA-8.3: Airborne Tapion at 25%% HP completes fast_drop continuously and casts energy_recover")

	# 8.4: Field mode keyboard 3/Q do NOT mutate hero scale or swap hero to monster (Bug #4)
	var orig_sc_qa: float = float(arena.get("char_scale"))
	var ev3 := InputEventKey.new()
	ev3.keycode = KEY_3
	ev3.pressed = true
	arena._unhandled_input(ev3)
	var evq := InputEventKey.new()
	evq.keycode = KEY_Q
	evq.pressed = true
	arena._unhandled_input(evq)
	_check(absf(float(arena.get("char_scale")) - orig_sc_qa) < 0.001 and str(arena.get("active_character_id")) == "tapion", "QA-8.4: Field mode ignores legacy sandbox 3/Q scale & monster-swap hotkeys")

	# 8.5: Hide/Show Hero preserves Tapion & clears micro-shake cleanly (Bug #7)
	arena.call(&"trigger_camera_micro_shake", 5.0, 0.25)
	arena.set_field_hero_visible(false)
	_check(float(arena.get("_camera_shake_timer_s")) == 0.0, "QA-8.5a: Hiding hero resets active camera micro-shake immediately")
	arena.set_field_hero_visible(true)
	await process_frame
	_check(str(arena.get("active_character_id")) == "tapion" and bool(arena.player_node.call(&"is_hero_tapion")), "QA-8.5b: Re-showing hero preserves active Tapion instead of resetting to Son Goku")

	# 8.6: Mobile HUD hit-test covers pk_toggle_button & map_switch_button (Bug #8)
	var pk_btn := arena.get("pk_toggle_button") as Control
	var mp_btn := arena.get("map_switch_button") as Control
	if pk_btn != null and pk_btn.visible:
		_check(bool(arena.call(&"_is_point_over_hud_controls", pk_btn.get_global_rect().get_center())), "QA-8.6a: pk_toggle_button blocks touch target passthrough")
	if mp_btn != null and mp_btn.visible:
		_check(bool(arena.call(&"_is_point_over_hud_controls", mp_btn.get_global_rect().get_center())), "QA-8.6b: map_switch_button blocks touch target passthrough")

	# =========================================================================
	# PART 9: NÚI TEINAN (TERMINAL LEFT) <-> SƯỜN NÚI TEINAN (80% WIDTH, 6 STEPS, FROSTED HEADER, PINE & FLORA)
	# =========================================================================
	_check(bool(arena.call(&"switch_map", "rocky_plateau")), "9.1: switch_map('rocky_plateau') ready")
	await process_frame
	arena.set_field_hero_visible(true, "songoku")
	await process_frame
	var t_st_init: Dictionary = arena.call(&"get_map_transition_state")
	_check(str(t_st_init.get("current_display_name", "")) == "Núi Teinan", "9.1b: rocky_plateau display_name is 'Núi Teinan' (got '%s')" % str(t_st_init.get("current_display_name", "")))

	# Left portal check on Núi Teinan: standing within <=20px of leftmost walkable bound reveals left frosted-glass header to Map #18 Sau lưng núi Teinan (`teinan_back`)!
	var p_tn: Node2D = arena.player_node
	var min_wx_tn: float = float(arena.get("walkable_min_x"))
	var max_wx_tn: float = float(arena.get("walkable_max_x"))
	p_tn.position = Vector2(min_wx_tn + 10.0, float(arena.call(&"_ground_y_at", min_wx_tn + 10.0)))
	arena.call(&"_update_map_transition_header")
	var t_st_left: Dictionary = arena.call(&"get_map_transition_state")
	_check(str(t_st_left.get("side", "")) == "left" and str(t_st_left.get("target_map_id", "")) == "teinan_back" and str(t_st_left.get("target_display_name", "")) == "Sau lưng núi Teinan", "9.2: Núi Teinan left edge (<=20px) connects to Map #18 Sau lưng núi Teinan ('teinan_back')")

	# Verify Son Goku preserves SSJ1 across map switches (Owner A4)!
	p_tn.set("is_ssj", true)
	# Verify NO early trigger when hero is 65px away from the slim 26px right portal (body has NOT touched frosted glass!)
	p_tn.position = Vector2(max_wx_tn - 65.0, float(arena.call(&"_ground_y_at", max_wx_tn - 65.0)))
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var t_st_far: Dictionary = arena.call(&"get_map_transition_state")
	_check(not bool(t_st_far.get("portal_touching", true)), "9.2b: Character 65px away from slim 26px portal MUST NOT trigger early transition")

	# Right end of Núi Teinan -> Physically touching slim 26px frosted-glass portal auto-switches to Sườn núi Teinan at (-140, 515) AND preserves SSJ1!
	p_tn.position = Vector2(max_wx_tn, float(arena.call(&"_ground_y_at", max_wx_tn)))
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var t_st_right: Dictionary = arena.call(&"get_map_transition_state")
	_check(bool(t_st_right.get("portal_layer_visible", false)) and bool(t_st_right.get("portal_touching", false)) and absf(float(t_st_right.get("portal_width_px", 0.0)) - 26.0) < 0.5 and str(t_st_right.get("side", "")) == "right" and str(t_st_right.get("target_map_id", "")) == "teinan_slope" and str(t_st_right.get("target_display_name", "")) == "Sườn núi Teinan", "9.3: Physically touching slim 26px frosted-glass portal at right end of Núi Teinan detects 'Sườn núi Teinan'")

	# Walk character right (+1) into the frosted-glass portal -> automatic character-touch transition preserving Goku SSJ1!
	arena.call(&"step_player_movement", 0.1, 1)
	await process_frame
	var ts_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var ts_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	_check(str(arena.get("current_map_id")) == "teinan_slope" and absf(ts_w - 4800.0) < 0.5 and absf(ts_h - 1350.0) < 0.5, "9.4: Character touching right frosted-glass portal auto-transitioned to Sườn núi Teinan (4800x1350)")
	var p_ts: Node2D = arena.player_node
	_check(absf(p_ts.position.x - (-140.0)) < 15.0 and absf(p_ts.position.y - 515.0) < 2.0 and not bool(arena.get("player_facing_left")) and bool(p_ts.get("is_ssj")), "9.5: Spawned at (-140, 515) AND preserved Son Goku SSJ1 state across map switch (got %.1f, %.1f, ssj=%s)" % [p_ts.position.x, p_ts.position.y, str(p_ts.get("is_ssj"))])
	_check((fm.get("slots") as Array).size() == 0, "9.6: Sườn núi Teinan demo has 0 monsters configured")

	var fg_trees_node := arena.get("_foreground_trees") as Node2D
	_check(fg_trees_node != null and fg_trees_node.z_index == -15 and fg_trees_node.get_child_count() >= 1 and (fg_trees_node.get_child(0) as Node2D).scale.is_equal_approx(Vector2.ONE), "9.7: Mounted 1:1 native pine canopy overhang at z=-15 (above waterfall z=-16, below characters z=10..20, 0%% downscale shimmer)")

	# Bidirectional step verification across Owner v6 blocking hill & organic boulder/turf profile:
	# (a) First tick crossing downward Step 1 (drop_x = 110: 515 -> 575) MUST begin falling!
	p_ts.position = Vector2(109.0, 515.0)
	arena.set("player_vy", 0.0)
	p_ts.position.x = 114.0
	var v_drop1: Dictionary = arena.call(&"_integrate_player_vertical", 1.0 / 60.0, false)
	_check(p_ts.position.y > 515.0 and float(arena.get("player_vy")) > 0.0 and not bool(v_drop1.get("landed", true)), "9.8a: Crossing downward Step 1 (x=110, 515->575) immediately starts gravity fall on tick 1")

	# (b) Walking right on Courtyard (y=768) into Step 4 organic cục đất rise (x=1425, y=672) blocks ground walk, while normal jump clears it!
	var res_blocked_r: float = float(arena.call(&"_resolve_terrain_horizontal_move", 1380.0, 1480.0, 768.0, false, -216.0, 4536.0, 40.0))
	var res_jump_r: float = float(arena.call(&"_resolve_terrain_horizontal_move", 1380.0, 1480.0, 665.0, false, -216.0, 4536.0, 40.0))
	_check(res_blocked_r < 1425.0 and absf(res_jump_r - 1480.0) < 0.5, "9.8b: Step 4 cục đất rise (x=1425, 768->672) blocks ground walk (%.1f) and allows jump (%.1f)" % [res_blocked_r, res_jump_r])

	# (c) Blocking hill approach (785 -> 678 -> 570 -> 682 -> 792, each <= 112px) blocks unjumped walk both ways & allows normal jump!
	var res_mesa_blk: float = float(arena.call(&"_resolve_terrain_horizontal_move", 3420.0, 3550.0, 678.0, false, -216.0, 4536.0, 40.0))
	var res_mesa_jmp: float = float(arena.call(&"_resolve_terrain_horizontal_move", 3420.0, 3550.0, 562.0, false, -216.0, 4536.0, 40.0))
	var res_right_blk: float = float(arena.call(&"_resolve_terrain_horizontal_move", 4340.0, 4210.0, 792.0, false, -216.0, 4536.0, 40.0))
	var res_right_jmp: float = float(arena.call(&"_resolve_terrain_horizontal_move", 4340.0, 4210.0, 675.0, false, -216.0, 4536.0, 40.0))
	_check(res_mesa_blk < 3485.0 and absf(res_mesa_jmp - 3550.0) < 0.5 and res_right_blk > 4265.0 and absf(res_right_jmp - 4210.0) < 0.5, "9.8c: Blocking hill steps (3485 & 4265) block ground walk and allow normal jump in both directions")

	# (d) Projectile LOS blocked by both left boulder cliff and raised organic mesa face!
	_check(bool(arena.call(&"terrain_blocks_segment", Vector2(360.0, 710.0), Vector2(210.0, 710.0))), "9.8d: Projectile blocked by left boulder face")
	_check(bool(arena.call(&"terrain_blocks_segment", Vector2(3400.0, 625.0), Vector2(3580.0, 625.0))), "9.8e: Projectile blocked by Step 9 organic mesa face")

	# (e) Widened 740px Pebble-Rich River [2205..2945] + Standalone .tres WaterfallRiverCompleteAsset (-20% speed tpf=5) + intact 13f Splash!
	var w_init: Dictionary = arena.call(&"get_interactive_water_metrics")
	var river_bed_y: float = float(arena.call(&"_ground_y_at", 2593.0))
	_check(bool(w_init.get("enabled", false)) and absf(float(w_init.get("width_px", 0.0)) - 740.0) < 0.1 and absf(river_bed_y - 895.0) < 0.1, "9.10a: Widened 740px pebble-rich river ford [2205..2945] has walkable stone floor y=895 (got %.1f)" % river_bed_y)
	_check(bool(w_init.get("standalone_tres_mounted", false)) and bool(w_init.get("waterfall_mounted", false)) and bool(w_init.get("ankle_rim_mounted", false)) and int(w_init.get("waterfall_z_index", 0)) == -16 and int(w_init.get("ankle_rim_z_index", 0)) >= 31, "9.10b: Standalone waterfall_river.tres asset (-16) & ankle wave strip (>=31) mounted")
	_check(absf(float(arena.call(&"get_water_wade_sink_px", 2593.0, 895.0)) - 6.0) < 0.1 and absf(float(arena.call(&"get_water_wade_sink_px", 2593.0, 800.0))) < 0.01 and absf(float(arena.call(&"get_water_wade_sink_px", 3100.0, 785.0))) < 0.01 and absf(float(arena.call(&"get_water_speed_multiplier", 2593.0, 895.0)) - 1.0) < 0.01, "9.10c: Grounded wading sinks ~6px in [2205..2945], 0px airborne/dry, and preserves 100%% walk speed")
	p_ts.position = Vector2(2593.0, 895.0)
	for _wi in range(18):
		arena.call(&"step_interactive_water", 1.0 / 60.0)
	var w_stepped: Dictionary = arena.call(&"get_interactive_water_metrics")
	_check(int(w_stepped.get("waterfall_frame", 0)) > 0 and int(w_stepped.get("ankle_rim_frame", 0)) > 0 and int(w_stepped.get("active_splash_count", 0)) >= 1, "9.10d: 60Hz standalone waterfall_river.tres (-20%% speed) & ankle wave frames advance and plunge zone spawns splashes")
	_check(bool(arena.call(&"notify_projectile_terrain_impact", Vector2(2680.0, 895.0), 1.35)) and not bool(arena.call(&"notify_projectile_terrain_impact", Vector2(3120.0, 785.0), 1.35)), "9.10e: Projectile/skill impacts inside river zone trigger intact 13-frame water splash plumes + ripples")

	# (e2) Verify Shenron summon layer sits strictly ABOVE HP/Mana FieldOverlayLayer (z=65) AND HUDLayer (layer=1)!
	var sh_parent_layer := arena.shenron_summon.get_parent() as CanvasLayer
	var main_hud_layer := arena.get_node_or_null("HUDLayer") as CanvasLayer
	var sh_ctrl_layer := arena.wish_panel.get_parent() as CanvasLayer
	_check(arena.shenron_summon.z_index > arena._field_overlay_node.z_index and sh_parent_layer != null and sh_parent_layer.follow_viewport_enabled and main_hud_layer != null and sh_parent_layer.layer > main_hud_layer.layer and sh_ctrl_layer != null and sh_ctrl_layer.layer > sh_parent_layer.layer, "9.10f: Shenron layer (CanvasLayer=%d, z=%d) renders strictly above HP/Mana FieldOverlay (z=%d) and HUDLayer (CanvasLayer=%d)" % [sh_parent_layer.layer if sh_parent_layer != null else -1, arena.shenron_summon.z_index, arena._field_overlay_node.z_index, main_hud_layer.layer if main_hud_layer != null else -1])

	# (e3) Verify Teinan Slope vertical camera follow has ZERO step discontinuity & smooth critically-damped flight/fall tracking (LRN-160)!
	arena.call(&"apply_device_profile", "redmi_k70e")
	var cam_ts: Camera2D = arena.get("_arena_camera") as Camera2D
	p_ts.set("is_ssj", true)
	p_ts.set("ki", 50.0)
	p_ts.position = Vector2(2593.0, 895.0)
	arena.call(&"_update_follow_camera")
	var prev_snap_cy: float = cam_ts.position.y if cam_ts != null else 0.0
	var max_snap_slope: float = 0.0
	for sweep_y in range(894, 59, -1):
		p_ts.position.y = float(sweep_y)
		arena.call(&"_update_follow_camera")
		var step_cy: float = absf(cam_ts.position.y - prev_snap_cy)
		max_snap_slope = maxf(max_snap_slope, step_cy)
		prev_snap_cy = cam_ts.position.y
	p_ts.position = Vector2(2593.0, 895.0)
	p_ts.set("flight_state", "flying")
	arena.set("player_vy", 0.0)
	arena.call(&"_update_follow_camera")
	var smooth_prev_cy: float = cam_ts.position.y
	var smooth_prev_dy: float = 0.0
	var max_fly_up_dy: float = 0.0
	var max_fly_up_d2: float = 0.0
	for _fu in range(150):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1, false, false, false, Vector2(0.0, -1.0))
		arena.call(&"_update_follow_camera", 1.0 / 60.0)
		var fdy: float = cam_ts.position.y - smooth_prev_cy
		max_fly_up_dy = maxf(max_fly_up_dy, absf(fdy))
		max_fly_up_d2 = maxf(max_fly_up_d2, absf(fdy - smooth_prev_dy))
		smooth_prev_cy = cam_ts.position.y
		smooth_prev_dy = fdy
	p_ts.call(&"trigger_fast_drop_from_flight")
	arena.set("player_vy", 520.0)
	var max_fall_dn_dy: float = 0.0
	var max_fall_dn_d2: float = 0.0
	smooth_prev_dy = 0.0
	for _fd in range(80):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 0, false, false, false, Vector2.ZERO)
		arena.call(&"_update_follow_camera", 1.0 / 60.0)
		var ddy: float = cam_ts.position.y - smooth_prev_cy
		max_fall_dn_dy = maxf(max_fall_dn_dy, absf(ddy))
		max_fall_dn_d2 = maxf(max_fall_dn_d2, absf(ddy - smooth_prev_dy))
		smooth_prev_cy = cam_ts.position.y
		smooth_prev_dy = ddy
	var cam_within_world := cam_ts != null and cam_ts.position.y >= 330.0 - 0.1 and cam_ts.position.y <= 600.0 + 0.1
	_check(max_snap_slope <= 1.05 and max_fly_up_dy <= 8.0 and max_fly_up_d2 <= 1.5 and max_fall_dn_dy <= 22.0 and max_fall_dn_d2 <= 3.0 and cam_within_world, "9.10g: Teinan Slope vertical camera continuous & smooth on fly up/fall down (snap_slope=%.2f, up_dy=%.2f/d2=%.2f, dn_dy=%.2f/d2=%.2f)" % [max_snap_slope, max_fly_up_dy, max_fly_up_d2, max_fall_dn_dy, max_fall_dn_d2])
	p_ts.set("flight_state", "ground")
	arena.set("player_vy", 0.0)

	# (f) Right end of Sườn núi Teinan (wy=792): physically touching slim 26px portal auto-transitions to Bờ sông Teinan (Map 3) & preserves SSJ1!
	var max_wx_ts: float = float(arena.get("walkable_max_x"))
	p_ts.position = Vector2(max_wx_ts, float(arena.call(&"_ground_y_at", max_wx_ts)))
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, 1)
	await process_frame
	var rb_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var rb_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var p_rb: Node2D = arena.player_node
	_check(str(arena.get("current_map_id")) == "teinan_riverbank" and absf(rb_w - 4800.0) < 0.5 and absf(rb_h - 1350.0) < 0.5 and absf(p_rb.position.x - (-120.0)) < 2.0 and absf(p_rb.position.y - 755.0) < 2.0 and bool(p_rb.get("is_ssj")) and (fm.get("slots") as Array).size() == 0, "9.9a: Physically touching right portal of Sườn núi Teinan auto-transitioned to Bờ sông Teinan (4800x1350, 0 monsters, spawn (-120,755), preserved SSJ1)")

	# (f1) Verify Owner red-line organic ground contour on Bờ sông Teinan (755, 836, knoll=714 at x=630 / 710 at x=690, ridge=666, shoulder=706, terrace=736, flagstones=840)!
	var rb_y0: float = float(arena.call(&"_ground_y_at", 0.0))
	var rb_y1: float = float(arena.call(&"_ground_y_at", 300.0))
	var rb_y2: float = float(arena.call(&"_ground_y_at", 630.0))
	var rb_y2_crest: float = float(arena.call(&"_ground_y_at", 690.0))
	var rb_y3: float = float(arena.call(&"_ground_y_at", 1300.0))
	var rb_y4: float = float(arena.call(&"_ground_y_at", 2369.0))
	var rb_y4s: float = float(arena.call(&"_ground_y_at", 2492.0))
	var rb_y5: float = float(arena.call(&"_ground_y_at", 2925.0))
	var rb_y6: float = float(arena.call(&"_ground_y_at", 4000.0))
	_check(absf(rb_y0 - 755.0) < 0.5 and absf(rb_y1 - 836.0) < 0.5 and absf(rb_y2 - 713.7) < 0.8 and absf(rb_y2_crest - 710.0) < 0.5 and absf(rb_y3 - 836.0) < 0.5 and absf(rb_y4 - 666.0) < 0.5 and absf(rb_y4s - 706.0) < 1.0 and absf(rb_y5 - 736.0) < 0.5 and absf(rb_y6 - 840.0) < 0.5, "9.11a: Bờ sông Teinan Owner red-line organic floor_profile matches measured elevations (%.0f,%.0f,%.1f/%.0f,%.0f,%.0f,%.0f,%.0f,%.0f)" % [rb_y0, rb_y1, rb_y2, rb_y2_crest, rb_y3, rb_y4, rb_y4s, rb_y5, rb_y6])

	# Steep boulder cliff (Deck 1->Knoll #1 at x=450, 836->726) blocks uphill walk without jump/fly; Deck 0 bank (836->755, 81px) clears in 1 tap jump;
	# Knoll #1 rounded top [494..793] walks smoothly BOTH ways from (526,717) & crest lip without snag; gentle shoulder [2431..2616] walks smoothly;
	# steep knoll right rim (x=793) falls on frame 1; projectiles hit hill!
	p_rb.position = Vector2(370.0, 836.0)
	arena.set("player_vy", 0.0)
	for _rbw in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var blocked_up2: bool = p_rb.position.x < 450.0 and absf(p_rb.position.y - 836.0) < 1.5
	# Regression for Screenshot 2026-12-01 114037.png: standing at (526, 717) AND landing on crest lip (491, 733) must walk smoothly right & left across entire Knoll #1!
	p_rb.position = Vector2(526.0, float(arena.call(&"_ground_y_at", 526.0)))
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	var knoll_max_err: float = 0.0
	for _kwr in range(55):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
		if p_rb.position.x <= 793.0:
			knoll_max_err = maxf(knoll_max_err, absf(p_rb.position.y - float(arena.call(&"_ground_y_at", p_rb.position.x))))
	var knoll_walk_right_ok: bool = p_rb.position.x > 700.0 and knoll_max_err < 2.5
	p_rb.position = Vector2(770.0, float(arena.call(&"_ground_y_at", 770.0)))
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	for _kwl in range(80):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
		if p_rb.position.x >= 494.0:
			knoll_max_err = maxf(knoll_max_err, absf(p_rb.position.y - float(arena.call(&"_ground_y_at", p_rb.position.x))))
	var knoll_walk_left_ok: bool = p_rb.position.x < 520.0 and knoll_max_err < 2.5
	# Crest lip test: landing at x=491 (just 7.5px below crest y=726 inside [450..494]) walking right must mantle onto Knoll #1 smoothly without deadlocking!
	p_rb.position = Vector2(491.0, float(arena.call(&"_ground_y_at", 491.0)))
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	for _klip in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var crest_lip_ok: bool = p_rb.position.x > 540.0
	# Single-tap jump up Deck 1 -> Deck 0 bank (x=148->108, delta=81px < 100px Goku jump apex!)
	p_rb.position = Vector2(195.0, 836.0)
	arena.set("player_vy", 0.0)
	arena.call(&"step_player_movement", 1.0 / 60.0, -1, 0, true)
	for _rbj in range(42):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var climbed_up0: bool = p_rb.position.x < 108.0 and absf(p_rb.position.y - 755.0) < 2.0
	# Smooth organic slope walk down & up Deck 4 -> Deck 5 shoulder (x=2420..2640, 669<->745) without getting blocked or bouncing!
	p_rb.position = Vector2(2420.0, float(arena.call(&"_ground_y_at", 2420.0)))
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	var max_slope_dn_err: float = 0.0
	for _rbs in range(70):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
		max_slope_dn_err = maxf(max_slope_dn_err, absf(p_rb.position.y - float(arena.call(&"_ground_y_at", p_rb.position.x))))
	var walked_slope_down: bool = p_rb.position.x > 2616.0 and max_slope_dn_err < 2.5
	var max_slope_up_err: float = 0.0
	for _rbsu in range(75):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
		max_slope_up_err = maxf(max_slope_up_err, absf(p_rb.position.y - float(arena.call(&"_ground_y_at", p_rb.position.x))))
	var walked_slope_up: bool = p_rb.position.x < 2431.0 and max_slope_up_err < 2.5
	# First frame stepping past Knoll #1 right boulder crest (x=793, y=733) must start falling by gravity!
	p_rb.position = Vector2(792.0, 733.0)
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var fell_first_frame: bool = p_rb.position.x > 793.0 and float(arena.get("player_vy")) > 0.0 and p_rb.position.y > 733.0
	var proj_blocked_wall2: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(400.0, 760.0), Vector2(600.0, 760.0)))
	var proj_clear_above2: bool = not bool(arena.call(&"terrain_blocks_segment", Vector2(400.0, 680.0), Vector2(600.0, 680.0)))
	_check(blocked_up2 and knoll_walk_right_ok and knoll_walk_left_ok and crest_lip_ok and climbed_up0 and walked_slope_down and walked_slope_up and fell_first_frame and proj_blocked_wall2 and proj_clear_above2, "9.11b: Bờ sông Teinan hybrid organic slope + Knoll #1 red-line smooth walk + steep boulder collision (blocked_up=%s, knoll_r=%s, knoll_l=%s, lip=%s, jump_climb=%s, slope_dn=%s, slope_up=%s, first_frame_fall=%s, proj_block=%s, proj_clear=%s)" % [str(blocked_up2), str(knoll_walk_right_ok), str(knoll_walk_left_ok), str(crest_lip_ok), str(climbed_up0), str(walked_slope_down), str(walked_slope_up), str(fell_first_frame), str(proj_blocked_wall2), str(proj_clear_above2)])

	# (f2) Quick MapSelectorDropdown synced to 'teinan_riverbank' (now hosted cleanly via WorldMapModal), and visible Open Menu HUD button blocks touch passthrough!
	var map_sel: OptionButton = arena.get("map_selector") as OptionButton
	var sel_meta: String = str(map_sel.get_item_metadata(map_sel.selected)) if (map_sel != null and map_sel.selected >= 0) else ""
	var om_btn: Control = arena.get("open_menu_button") as Control
	var sel_blocks_touch: bool = om_btn != null and om_btn.visible and bool(arena.call(&"_is_point_over_hud_controls", om_btn.get_global_rect().get_center()))
	var rb_stage_cfg: Dictionary = arena.get("stage_config")
	var rb_approved: bool = bool(rb_stage_cfg.get("map", {}).get("extended_map", {}).get("approved_by_owner", false))
	_check(map_sel != null and map_sel.item_count >= 5 and sel_meta == "teinan_riverbank" and sel_blocks_touch and rb_approved, "9.11c: MapSelectorDropdown synced to approved teinan_riverbank (%s, maps=%d, approved=%s) & OpenMenu HUD blocks touch passthrough (%s)" % [sel_meta, map_sel.item_count if map_sel != null else 0, str(rb_approved), str(sel_blocks_touch)])

	# (f3) Bờ sông Teinan vertical camera smooth continuity (zero step jump when flying up/falling down)
	arena.call(&"apply_device_profile", "redmi_k70e")
	var cam_rb: Camera2D = arena.get("_arena_camera") as Camera2D
	p_rb.position = Vector2(1300.0, 838.0)
	arena.call(&"_update_follow_camera")
	var prev_rb_cy: float = cam_rb.position.y if cam_rb != null else 0.0
	var max_rb_slope: float = 0.0
	for rsy in range(837, 59, -1):
		p_rb.position.y = float(rsy)
		arena.call(&"_update_follow_camera")
		max_rb_slope = maxf(max_rb_slope, absf(cam_rb.position.y - prev_rb_cy))
		prev_rb_cy = cam_rb.position.y
	_check(max_rb_slope <= 1.05, "9.11d: Bờ sông Teinan vertical camera continuous (max_slope=%.2f)" % max_rb_slope)

	# (f4) Right end of Bờ sông Teinan (wy=840): physically touching slim 26px right portal auto-transitions to Ngoại ô thành phố (Map 4)!
	var max_wx_rb: float = float(arena.get("walkable_max_x"))
	p_rb.position = Vector2(max_wx_rb, float(arena.call(&"_ground_y_at", max_wx_rb)))
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, 1)
	await process_frame
	var co_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var co_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var p_co: Node2D = arena.player_node
	_check(str(arena.get("current_map_id")) == "city_outskirts" and absf(co_w - 4800.0) < 0.5 and absf(co_h - 1350.0) < 0.5 and absf(p_co.position.x - (-120.0)) < 2.0 and absf(p_co.position.y - 878.0) < 2.0 and bool(p_co.get("is_ssj")) and (fm.get("slots") as Array).size() == 0, "9.11e: Physically touching right portal of Bờ sông Teinan auto-transitioned to Ngoại ô thành phố (4800x1350, 0 monsters, spawn (-120,878), preserved SSJ1)")

	# (f4a) Ngoại ô thành phố flat ground y=878 across entire 4800px world & MapSelectorDropdown synced!
	var co_flat_ok: bool = true
	for cx_chk in [-200.0, 0.0, 1200.0, 1516.0, 2400.0, 3600.0, 4500.0]:
		if absf(float(arena.call(&"_ground_y_at", cx_chk)) - 878.0) > 0.2:
			co_flat_ok = false
	var co_stage_cfg: Dictionary = arena.get("stage_config") as Dictionary
	var co_approved: bool = bool(co_stage_cfg.get("map", {}).get("extended_map", {}).get("approved_by_owner", false))
	var sel_meta_co: String = str(map_sel.get_item_metadata(map_sel.selected)) if (map_sel != null and map_sel.selected >= 0) else ""
	_check(co_flat_ok and co_approved and sel_meta_co == "city_outskirts", "9.12a: Ngoại ô thành phố approved flat blue-line ground y=878.0 across full 4800px & dropdown synced (%s, approved=%s)" % [sel_meta_co, str(co_approved)])

	# (f4b) STRICT RULE (Owner 2026-12-02 / LRN-169): Mid-map entrance at wx=1516 MUST NEVER trigger on horizontal run, jump, flight, or analog-UP — ONLY explicit click/tap on visible header!
	arena.call(&"set_pk_tan_sat_enabled", true)
	var pk_before_city: bool = bool(arena.get("pk_tan_sat_enabled"))
	var co_trans_init: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var co_ents_init: Array = co_trans_init.get("entrances", [])
	var m5_hdr_init: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:city_path_map5", co_ents_init[0]) if co_ents_init.size() >= 1 else Rect2()
	p_co.position = Vector2(1505.0, 878.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.set("_pending_portal_notice_shown", false)
	arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var ent_horiz_safe: bool = str(arena.get("current_map_id")) == "city_outskirts" and float(arena.get("_wish_notice_timer_s")) <= 0.0
	# Jump + analog UP + flight UP while inside entrance: MUST STILL stay in city_outskirts!
	arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1, true, false, false, Vector2(0.0, -1.0))
	await process_frame
	var ent_jump_up_safe: bool = str(arena.get("current_map_id")) == "city_outskirts" and float(arena.get("_wish_notice_timer_s")) <= 0.0
	# Now stand within <=20px and explicitly click/tap visible header -> transitions cleanly to capsule_city!
	p_co.position = Vector2(1516.0, 878.0)
	arena.call(&"_update_map_transition_header")
	var clicked_m5_into_city: bool = bool(arena.call(&"try_click_portal_header_at_world_pos", m5_hdr_init.get_center()))
	await process_frame
	var entered_city_via_click: bool = clicked_m5_into_city and str(arena.get("current_map_id")) == "capsule_city"
	_check(pk_before_city and ent_horiz_safe and ent_jump_up_safe and entered_city_via_click, "9.12b: Mid-map Map 5 entrance ignores horizontal run AND jump/UP touch (horiz=%s, jump_up=%s) and enters Thành phố Capsule ONLY via explicit header click/tap (click=%s)" % [str(ent_horiz_safe), str(ent_jump_up_safe), str(entered_city_via_click)])

	# (f4b-city) Comprehensive verification of Thành phố Capsule (Map 5): 7200x1350, exact 6-riser terraced stairs (including last step Riser 6 @ 1414..1442 & top Riser 1 @ 2006..2030), peaceful zone (Goku SSJ1 allowed, all other skills/PK/monsters blocked), 4A flying cars, 1A below-floor header!
	var p_cc: Node2D = arena.player_node
	var cc_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var cc_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var cc_y_lower: float = float(arena.call(&"_ground_y_at", 1248.0))
	var cc_y_t5: float = float(arena.call(&"_ground_y_at", 1540.0))
	var cc_y_t4: float = float(arena.call(&"_ground_y_at", 1700.0))
	var cc_y_t3: float = float(arena.call(&"_ground_y_at", 1800.0))
	var cc_y_t2: float = float(arena.call(&"_ground_y_at", 1890.0))
	var cc_y_t1: float = float(arena.call(&"_ground_y_at", 1975.0))
	var cc_y_upper: float = float(arena.call(&"_ground_y_at", 3312.0))
	var cc_y_right: float = float(arena.call(&"_ground_y_at", 6200.0))
	var cc_stairs_terraced: bool = absf(cc_y_lower - 946.0) < 0.5 and absf(cc_y_t5 - 937.0) < 0.5 and absf(cc_y_t4 - 928.0) < 0.5 and absf(cc_y_t3 - 918.0) < 0.5 and absf(cc_y_t2 - 909.0) < 0.5 and absf(cc_y_t1 - 899.0) < 0.5 and absf(cc_y_upper - 889.0) < 0.5 and absf(cc_y_right - 889.0) < 0.5
	# Verify normal tile step interaction across ALL 6 steps: walk smoothly UP (1360 -> >2040) & DOWN (2060 -> <1380), contact shadow on last tread, and LOS ray blocking on Riser 6 (last step)!
	p_cc.position = Vector2(1360.0, 946.0)
	var cc_stepped_onto_last_tread: bool = false
	for _st_up in range(210):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
		if p_cc.position.x >= 1460.0 and p_cc.position.x <= 1620.0 and absf(p_cc.position.y - 937.0) < 1.0:
			cc_stepped_onto_last_tread = true
	var cc_walked_up_stairs: bool = cc_stepped_onto_last_tread and p_cc.position.x > 2040.0 and absf(p_cc.position.y - 889.0) < 1.5
	p_cc.position = Vector2(2060.0, 889.0)
	var cc_down_max_err: float = 0.0
	for _st_dn in range(210):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
		cc_down_max_err = maxf(cc_down_max_err, absf(p_cc.position.y - float(arena.call(&"_ground_y_at", p_cc.position.x))))
	var cc_walked_down_stairs: bool = p_cc.position.x < 1380.0 and absf(p_cc.position.y - 946.0) < 1.5 and cc_down_max_err < 2.0
	var cc_last_step_blocks_ray: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(1360.0, 941.0), Vector2(1540.0, 941.0)))
	var cc_step_blocks_ray: bool = cc_last_step_blocks_ray and bool(arena.call(&"terrain_blocks_segment", Vector2(1600.0, 932.0), Vector2(2050.0, 932.0)))
	var cc_last_tread_shadow: Dictionary = arena.call(&"compute_contact_shadow_params", 1540.0, 937.0, 56.0, true)
	var cc_last_tread_shadow_ok: bool = bool(cc_last_tread_shadow.get("visible", false)) and absf(float(cc_last_tread_shadow.get("support_y", 0.0)) - 937.0) < 0.5
	var cc_stage_cfg: Dictionary = arena.get("stage_config") as Dictionary
	var cc_approved: bool = bool(cc_stage_cfg.get("map", {}).get("extended_map", {}).get("approved_by_owner", false))
	p_cc.position = Vector2(3312.0, 889.0)
	_check(cc_approved and absf(cc_w - 7200.0) < 0.5 and absf(cc_h - 1350.0) < 0.5 and (fm.get("slots") as Array).size() == 0 and cc_stairs_terraced and cc_walked_up_stairs and cc_walked_down_stairs and cc_step_blocks_ray and cc_last_tread_shadow_ok, "9.13a: Thành phố Capsule approved=%s 7200x1350, 0 monsters, exact 6-riser terraced treads (946->937->928->918->909->899->889), up=%s, down=%s(err=%.2f), last_step_ray=%s, shadow=%s" % [str(cc_approved), str(cc_walked_up_stairs), str(cc_walked_down_stairs), cc_down_max_err, str(cc_last_step_blocks_ray), str(cc_last_tread_shadow_ok)])

	# Peaceful Zone checks: PK auto-cleared & blocked, Goku SSJ1 transform ALLOWED (Base <-> SSJ1), while ALL other skills/attacks/boss spawn remain blocked!
	var pk_cleared_on_entry: bool = (not bool(arena.get("pk_tan_sat_enabled"))) and bool(arena.call(&"is_peaceful_zone_active")) and (not bool(fm.get("pk_tan_sat_enabled")))
	arena.call(&"set_pk_tan_sat_enabled", true)
	var pk_still_blocked: bool = not bool(arena.get("pk_tan_sat_enabled"))
	var cc_pk_btn: Button = arena.get("pk_toggle_button")
	var pk_btn_peaceful: bool = (cc_pk_btn == null) or ("Hòa Bình" in cc_pk_btn.text)
	arena.set("_peaceful_notice_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.call(&"_on_touch_action", "kamehameha")
	var skill_blocked_ok: bool = (not bool(arena.call(&"_is_player_action_playing"))) and float(arena.get("_wish_notice_timer_s")) > 0.0
	arena.set("_peaceful_notice_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.call(&"_on_touch_action", "barrier")
	var barrier_blocked_ok: bool = (not bool(arena.call(&"_is_player_action_playing"))) and float(arena.get("_wish_notice_timer_s")) > 0.0
	var req_act_blocked: bool = not bool(arena.call(&"_request_player_action", "attack_light"))
	var boss_blocked: bool = (arena.call(&"spawn_selected_boss_now", "drum") as Dictionary).is_empty()
	var ssj_before_toggle: bool = bool(p_cc.get("is_ssj"))
	arena.call(&"_on_touch_action", "transform_ssj")
	var ssj_after_toggle1: bool = bool(p_cc.get("is_ssj"))
	arena.call(&"_on_touch_action", "transform_ssj")
	var ssj_after_toggle2: bool = bool(p_cc.get("is_ssj"))
	var goku_ssj_peaceful_ok: bool = (ssj_after_toggle1 != ssj_before_toggle) and (ssj_after_toggle2 == ssj_before_toggle)
	var p_cc_spr := p_cc.get_node_or_null("Sprite") as AnimatedSprite2D
	if p_cc_spr != null and p_cc_spr.sprite_frames != null and p_cc_spr.sprite_frames.has_animation(&"idle_ssj_aura" if ssj_after_toggle2 else &"idle"):
		p_cc_spr.play(&"idle_ssj_aura" if ssj_after_toggle2 else &"idle")
	_check(pk_cleared_on_entry and pk_still_blocked and pk_btn_peaceful and goku_ssj_peaceful_ok and skill_blocked_ok and barrier_blocked_ok and req_act_blocked and boss_blocked, "9.13b: Peaceful Zone (Thành phố Capsule) allows Goku SSJ1 transform (ok=%s) while blocking PK, all other skills/attacks & boss spawn" % str(goku_ssj_peaceful_ok))

	# Ambient flying cars check (4A: 7 lanes, deterministic motion & smooth endpoint fade!)
	var cars_t0: Array = arena.call(&"get_ambient_traffic_states")
	arena.call(&"step_ambient_traffic", 1.5)
	var cars_t1: Array = arena.call(&"get_ambient_traffic_states")
	var cars_moved: bool = cars_t0.size() == 7 and cars_t1.size() == 7 and (cars_t0[0]["pos"] as Vector2).distance_to(cars_t1[0]["pos"] as Vector2) > 40.0
	_check(cars_moved, "9.13c: AmbientTrafficLayer runs 7 deterministic flying hovercar lanes on 1 atlas (lanes=%d)" % cars_t0.size())

	# Below-floor frosted header (1A) + <=20px proximity reveal + click returns to Ngoại ô thành phố (wx=1516)!
	var cc_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var cc_ents: Array = cc_trans.get("entrances", [])
	var cc_ret_spec: Dictionary = cc_ents[0] if cc_ents.size() >= 1 else {}
	var cc_ret_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:outskirts_return_map4", cc_ret_spec)
	var cc_hdr_below: bool = cc_ret_hdr.position.y > 889.0 + 10.0 and cc_ret_hdr.end.y <= 1140.0
	# Far away at x=1800: header hidden & unclickable!
	p_cc.position = Vector2(1800.0, float(arena.call(&"_ground_y_at", 1800.0)))
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var cc_far_hidden: bool = (arena.call(&"get_visible_portal_header_sides") as Array).is_empty() and (not bool(arena.call(&"try_click_portal_header_at_world_pos", cc_ret_hdr.get_center())))
	# Left pending edge check (`Khu Phố Tây`):
	var cc_left_pending_ok: bool = false
	p_cc.position = Vector2(float(arena.get("walkable_min_x")), float(arena.call(&"_ground_y_at", float(arena.get("walkable_min_x")))))
	arena.set("_wish_notice_timer_s", 0.0)
	arena.set("_pending_portal_notice_shown", false)
	arena.call(&"step_player_movement", 0.05, -1)
	cc_left_pending_ok = str(arena.get("current_map_id")) == "capsule_city" and float(arena.get("_wish_notice_timer_s")) > 0.0

	# (f4b-center) Right edge of Trung tâm thành phố Capsule transitions LIVE 2-way into Trung tâm phía tây (`capsule_city_center`, 4800x1350)!
	var cc_name_ok: bool = str((arena.get("stage_config") as Dictionary).get("display_name", "")) == "Trung tâm thành phố Capsule"
	p_cc.position = Vector2(float(arena.get("walkable_max_x")), float(arena.call(&"_ground_y_at", float(arena.get("walkable_max_x")))))
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, 1)
	await process_frame
	var p_ccc: Node2D = arena.player_node
	var ccc_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var ccc_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var ccc_cfg: Dictionary = arena.get("stage_config") as Dictionary
	var ccc_name_ok: bool = str(ccc_cfg.get("display_name", "")) == "Trung tâm phía tây"
	var ccc_approved: bool = bool(((ccc_cfg.get("map", {}) as Dictionary).get("extended_map", {}) as Dictionary).get("approved_by_owner", false))
	var ccc_flat_ok: bool = true
	for ccc_x in [-200.0, 0.0, 1200.0, 2400.0, 2870.0, 4400.0]:
		if absf(float(arena.call(&"_ground_y_at", ccc_x)) - 889.0) > 0.2:
			ccc_flat_ok = false
	var ccc_peaceful_ok: bool = bool(arena.call(&"is_peaceful_zone_active")) and (fm.get("slots") as Array).size() == 0 and (not bool(arena.get("pk_tan_sat_enabled")))
	_check(cc_name_ok and ccc_name_ok and ccc_approved and str(arena.get("current_map_id")) == "capsule_city_center" and absf(ccc_w - 4800.0) < 0.5 and absf(ccc_h - 1350.0) < 0.5 and absf(p_ccc.position.x - (-120.0)) < 2.0 and absf(p_ccc.position.y - 889.0) < 2.0 and ccc_flat_ok and ccc_peaceful_ok, "9.14a: Right portal of Trung tâm thành phố Capsule enters Trung tâm phía tây (approved=%s, 4800x1350, flat wy=889, spawn -120, peaceful 0 monsters, names synced)" % str(ccc_approved))

	# 9.14b: Streetlamps disabled (0 foreground streetlamps per Owner), Portal layer z=85 > 80, and AmbientTrafficLayer (7 lanes)!
	var ccc_props: Array = arena.call(&"get_foreground_props_states")
	var ccc_props_ok: bool = ccc_props.is_empty()
	var ccc_portal_z: int = (arena.get("_world_portal_layer") as Node2D).z_index if arena.get("_world_portal_layer") != null else 0
	var ccc_cars0: Array = arena.call(&"get_ambient_traffic_states")
	arena.call(&"step_ambient_traffic", 1.5)
	arena.call(&"step_foreground_props", 1.5)
	var ccc_cars1: Array = arena.call(&"get_ambient_traffic_states")
	var ccc_cars_ok: bool = ccc_cars0.size() == 7 and ccc_cars1.size() == 7 and (ccc_cars0[0]["pos"] as Vector2).distance_to(ccc_cars1[0]["pos"] as Vector2) > 40.0
	_check(ccc_props_ok and ccc_portal_z > 80 and ccc_cars_ok, "9.14b: Trung tâm phía tây has 0 streetlamps (props=%d), portal layer z=%d > 80, and 7 flying hovercar lanes" % [ccc_props.size(), ccc_portal_z])

	# 9.14c: Mid-map `Đại hội võ thuật` entrance centered at exact modern gate axis (wx=2870.0) enforces <=20px proximity, click-only (ignores horiz/jump/UP), right `Bãi sau thành phố` pending notice, and clicking enters `budokai_lobby` LIVE!
	var ccc_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var ccc_ents: Array = ccc_trans.get("entrances", [])
	var ccc_arena_spec: Dictionary = ccc_ents[0] if ccc_ents.size() >= 1 else {}
	var ccc_arena_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:budokai_arena_entrance", ccc_arena_spec)
	var ccc_hdr_centered: bool = absf(ccc_arena_hdr.get_center().x - 2870.0) < 0.5
	p_ccc.position = Vector2(1200.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var ccc_far_hidden: bool = (arena.call(&"get_visible_portal_header_sides") as Array).is_empty() and (not bool(arena.call(&"try_click_portal_header_at_world_pos", ccc_arena_hdr.get_center())))
	p_ccc.position = Vector2(2870.0, 889.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.set("_pending_portal_notice_shown", false)
	arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var ccc_ent_horiz_safe: bool = str(arena.get("current_map_id")) == "capsule_city_center"
	arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1, true, false, false, Vector2(0.0, -1.0))
	await process_frame
	var ccc_ent_jump_safe: bool = str(arena.get("current_map_id")) == "capsule_city_center"
	# 9.14c-alley: Right edge of Trung tâm phía tây transitions LIVE 2-way into Sau lưng thành phố (`city_back_alley` v2: 3600x1350 with +1200px left bright->dark transition, combat map 0 monsters, 14 animated sewer smoke plumes, mid-map `west_junkyard_gate` @wx=3115 arrow_up click-only -> pending `Bãi rác phía tây`, NO right-wall portal)!
	p_ccc.position = Vector2(float(arena.get("walkable_max_x")), 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.set("_pending_portal_notice_shown", false)
	arena.call(&"step_player_movement", 0.05, 1)
	await process_frame
	var p_alley: Node2D = arena.player_node
	var alley_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var alley_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var alley_cfg: Dictionary = arena.get("stage_config") as Dictionary
	var alley_name_ok: bool = str(alley_cfg.get("display_name", "")) == "Sau lưng thành phố"
	var alley_approved: bool = bool(((alley_cfg.get("map", {}) as Dictionary).get("extended_map", {}) as Dictionary).get("approved_by_owner", false))
	var alley_flat_ok: bool = true
	for ax in [-200.0, 200.0, 1000.0, 1800.0, 2600.0, 3115.0, 3300.0]:
		if absf(float(arena.call(&"_ground_y_at", ax)) - 889.0) > 0.2:
			alley_flat_ok = false
	var alley_combat_ok: bool = (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0
	var alley_enter_ok: bool = str(arena.get("current_map_id")) == "city_back_alley" and alley_name_ok and alley_approved and absf(alley_w - 3600.0) < 0.5 and absf(alley_h - 1350.0) < 0.5 and absf(p_alley.position.x - (-120.0)) < 2.0 and absf(p_alley.position.y - 889.0) < 2.0 and alley_flat_ok and alley_combat_ok
	# Verify animated rising sewer smoke FX (14 plumes moving upward over 1.2s)
	var alley_sm0: Array = arena.call(&"get_ambient_smoke_states")
	arena.call(&"step_ambient_smoke", 1.2)
	var alley_sm1: Array = arena.call(&"get_ambient_smoke_states")
	var alley_smoke_ok: bool = alley_sm0.size() == 14 and alley_sm1.size() == 14 and (alley_sm0[0]["pos"] as Vector2).distance_to(alley_sm1[0]["pos"] as Vector2) > 15.0
	# Verify NO right-wall transition; instead mid-map `west_junkyard_gate` @wx=3115 (<=20px reveal, click-only, ignores horiz/jump/UP, triggers pending Bãi rác phía tây)!
	var alley_trans: Dictionary = alley_cfg.get("transitions", {}) as Dictionary
	var alley_no_right_wall: bool = alley_trans.get("right", null) == null
	var alley_ents: Array = alley_trans.get("entrances", [])
	var alley_gate_spec: Dictionary = alley_ents[0] if alley_ents.size() >= 1 else {}
	var alley_gate_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:west_junkyard_gate", alley_gate_spec)
	var alley_gate_centered: bool = str(alley_gate_spec.get("id", "")) == "west_junkyard_gate" and str(alley_gate_spec.get("target_display_name", "")) == "Bãi rác phía tây" and absf(alley_gate_hdr.get_center().x - 3115.0) < 0.5
	# Far from gate: header hidden & click blocked
	p_alley.position = Vector2(1200.0, 889.0)
	arena.call(&"_update_map_transition_header")
	var alley_far_hidden: bool = (arena.call(&"get_visible_portal_header_sides") as Array).is_empty() and (not bool(arena.call(&"try_click_portal_header_at_world_pos", alley_gate_hdr.get_center())))
	# Standing at gate @wx=3115: walking/jumping does NOT auto-trigger; clicking visible header shows pending notice!
	p_alley.position = Vector2(3115.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.set("_pending_portal_notice_shown", false)
	arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1, true, false, false, Vector2(0.0, -1.0))
	await process_frame
	var alley_gate_touch_safe: bool = str(arena.get("current_map_id")) == "city_back_alley" and float(arena.get("_wish_notice_timer_s")) <= 0.0
	p_alley.position = Vector2(3115.0, 889.0)
	arena.call(&"_update_map_transition_header")
	var alley_gate_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var alley_gate_click_ok: bool = alley_gate_vis.size() == 1 and str(alley_gate_vis[0]) == "entrance:west_junkyard_gate" and bool(arena.call(&"try_click_portal_header_at_world_pos", alley_gate_hdr.get_center()))
	await process_frame
	var alley_right_gate_ok: bool = alley_no_right_wall and alley_gate_centered and alley_far_hidden and alley_gate_touch_safe and alley_gate_click_ok and str(arena.get("current_map_id")) == "west_junkyard"

	# 9.14e: Verify Bãi rác phía tây (`west_junkyard` Demo v2 — 4800x2700 2-surface dirty canal):
	#   - Entered live via `west_junkyard_gate` on upper-left concrete-to-steel entry @(-80, 940), 0 monsters, combat map (not peaceful)
	#   - 16 SOLID 4-way platforms (`one_way = false, thickness_px = 60.0`, `linear_mipmap` 7-piece atlas, strictly 2 wall brackets, broken ends except entry concrete & exit wet bluestone):
	#     * drop_req does NOT drop through solid deck
	#     * jumping UP & flying UP from underneath are BLOCKED by solid underside (cannot pierce upward!)
	#     * flying DOWN onto platform lands solidly on top (cannot pierce downward!)
	#     * moving horizontally into slab thickness stops cleanly outside edge
	#     * projectile LOS (`terrain_blocks_segment`) blocked by solid slab
	#   - Falling through open gap plunges into dirty canal water floor (y=2220, splash, ripple, ankle rim z>=31, 7px wade sink, 30 floating debris, 12 culvert smoke plumes)
	#   - Dual right-edge portals gated by height: upper wet bluestone `Vùng đá xanh` (`right` @y=940) & lower canal `Hạ lưu cống ngầm` (`edge_extra:right_canal_lower` @y=2220)
	#   - Upper-left concrete portal (`-216, 940`) returns live to Sau lưng thành phố @wx=3115 while far-left canal bottom (`-216, 2220`) stays safely inside!
	var p_wj: Node2D = arena.player_node
	var wj_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var wj_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var wj_plats: Array = arena.get("terrain_platforms")
	var wj_all_solid: bool = wj_plats.size() == 16
	for wp_v in wj_plats:
		if not (wp_v is Dictionary) or bool((wp_v as Dictionary).get("one_way", true)) or absf(float((wp_v as Dictionary).get("thickness_px", 0.0)) - 60.0) > 0.5:
			wj_all_solid = false
	var wj_tiles_cfg: Dictionary = (arena.get("terrain_config") as Dictionary).get("platforms_sheet", {})
	var wj_pieces_dict: Dictionary = wj_tiles_cfg.get("pieces", {})
	var wj_p0: Dictionary = wj_plats[0] if wj_plats.size() >= 1 else {}
	var wj_p4: Dictionary = wj_plats[4] if wj_plats.size() >= 5 else {}
	var wj_flush_edges_ok: bool = float(wj_p0.get("x", 0.0)) <= -240.0 and str(wj_p0.get("left_piece", "x")) == "" and float(wj_p0.get("solid_inset_left_px", 99.0)) == 0.0 and (float(wj_p4.get("x", 0.0)) + float(wj_p4.get("w", 0.0))) >= 4560.0 and str(wj_p4.get("right_piece", "x")) == "" and float(wj_p4.get("solid_inset_right_px", 99.0)) == 0.0
	var wj_atlas_v2_ok: bool = str(wj_tiles_cfg.get("texture_filter", "")) == "linear_mipmap" and wj_pieces_dict.size() == 5 and wj_pieces_dict.has("broken_left_cap") and wj_pieces_dict.has("mid_tile") and wj_pieces_dict.has("broken_right_cap") and (not wj_pieces_dict.has("entry_concrete_to_steel")) and (not wj_pieces_dict.has("exit_steel_to_wet_bluestone")) and wj_flush_edges_ok
	var wj_ext_cfg: Dictionary = ((arena.get("stage_config") as Dictionary).get("map", {}) as Dictionary).get("extended_map", {})
	var wj_approved: bool = bool(wj_ext_cfg.get("approved_by_owner", false)) and str(wj_ext_cfg.get("demo_status", "")) == "approved_official"
	var wj_enter_ok: bool = str(arena.get("current_map_id")) == "west_junkyard" and wj_approved and absf(wj_w - 4800.0) < 0.5 and absf(wj_h - 2700.0) < 0.5 and (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0 and absf(p_wj.position.x - (-80.0)) < 2.0 and absf(p_wj.position.y - 940.0) < 2.0 and wj_all_solid and wj_atlas_v2_ok
	# Stand steady on upper concrete-to-steel entry + press drop_req -> MUST stay solidly at y=940 (no drop-through!), 0 water wade sink!
	arena.call(&"step_player_movement", 1.0 / 60.0, 0, 0, false, true)
	for _wu in range(18):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var wj_upper_hold_ok: bool = absf(p_wj.position.y - 940.0) < 2.0 and float(arena.call(&"get_water_wade_sink_px", p_wj.position.x, p_wj.position.y)) == 0.0
	arena.call(&"_update_follow_camera", -1.0)
	var cam_upper_y: float = (arena.get("_arena_camera") as Camera2D).position.y
	# SOLID 4-WAY CHECK 1: Upward jump impulse from underneath catwalk_upper_center (x=1830..2570, y=945..1005) MUST bonk ceiling (>= 1005 + body_h)!
	var wj_fdims: Vector2 = arena.call(&"_get_fighter_solid_collision_dims", str(arena.get("active_character_id")), float(arena.get("char_scale")))
	var wj_ceil_min_foot_y: float = 1005.0 + wj_fdims.y
	p_wj.position = Vector2(2150.0, wj_ceil_min_foot_y + 30.0)
	p_wj.set("flight_state", "ground")
	arena.set("player_vy", -880.0)
	var wj_jump_up_blocked: bool = true
	for _wju in range(30):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
		if p_wj.position.y < wj_ceil_min_foot_y - 1.5:
			wj_jump_up_blocked = false
	# SOLID 4-WAY CHECK 2: Flying UP from underneath catwalk_upper_center MUST remain hard-blocked below underside!
	p_wj.position = Vector2(2150.0, wj_ceil_min_foot_y + 40.0)
	p_wj.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	arena.set("player_vy", 0.0)
	var wj_fly_up_blocked: bool = true
	for _wfu in range(50):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1, false, false, false, Vector2(0.0, -1.0))
		if p_wj.position.y < wj_ceil_min_foot_y - 1.5:
			wj_fly_up_blocked = false
	# SOLID 4-WAY CHECK 3: Flying DOWN onto catwalk_upper_center from above MUST land solidly at y=945 (cannot fly down through)!
	p_wj.position = Vector2(2150.0, 880.0)
	p_wj.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _wfd in range(45):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 1, false, false, false, Vector2(0.0, 0.55))
	var wj_fly_down_landed: bool = absf(p_wj.position.y - 945.0) < 2.5 and str(p_wj.get("flight_state")) == "ground"
	# SOLID 4-WAY CHECK 4: Flying horizontally into catwalk_upper_center's solid side slab (y=995, solid_x=1830+32=1862) MUST stop outside x=1862!
	p_wj.position = Vector2(1740.0, 995.0)
	p_wj.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _wfs in range(45):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1, 0, false, false, false, Vector2(1.0, 0.0))
	var wj_side_blocked: bool = p_wj.position.x <= 1862.0 - wj_fdims.x + 2.0
	# SOLID 4-WAY CHECK 5: Projectile LOS vertical ray across solid catwalk slab MUST be blocked!
	var wj_los_blocked: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(2150.0, 1080.0), Vector2(2150.0, 880.0)))
	# SOLID 4-WAY CHECK 6 (Owner image copy 2.png regression): Exact broken-edge drop-off on catwalk_low_4 (x=3480, inset_l=32 -> solid_l=3512, y=1670)!
	p_wj.position = Vector2(3514.0, 1670.0)
	p_wj.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _wes in range(10):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var wj_edge_stand_ok: bool = absf(p_wj.position.y - 1670.0) < 1.5
	p_wj.position = Vector2(3504.0, 1670.0)
	arena.set("player_vy", 0.0)
	for _wed in range(18):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var wj_edge_drop_ok: bool = wj_edge_stand_ok and p_wj.position.y > 1720.0
	var wj_solid_4way_ok: bool = wj_jump_up_blocked and wj_fly_up_blocked and wj_fly_down_landed and wj_side_blocked and wj_los_blocked and wj_edge_drop_ok
	# Fall off upper entry gap (x=760) -> caught solidly on mid catwalk_mid_1 (y=1310); then plunge down open shaft (x=1070) into dirty canal water floor (y=2220)!
	p_wj.position = Vector2(760.0, 940.0)
	p_wj.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _wd1 in range(90):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var wj_mid_catch_ok: bool = absf(p_wj.position.y - 1310.0) < 2.5
	p_wj.position = Vector2(1070.0, 1100.0)
	arena.set("player_vy", 0.0)
	for _wd2 in range(150):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	arena.call(&"_update_follow_camera", -1.0)
	arena.call(&"step_interactive_water", 0.25)
	var wj_wm: Dictionary = arena.call(&"get_interactive_water_metrics")
	var wj_wade_sink: float = float(arena.call(&"get_water_wade_sink_px", p_wj.position.x, p_wj.position.y))
	var wj_water_ok: bool = wj_mid_catch_ok and absf(p_wj.position.y - 2220.0) < 2.5 and bool(wj_wm.get("enabled", false)) and bool(wj_wm.get("river_surface_mounted", false)) and bool(wj_wm.get("ankle_rim_mounted", false)) and int(wj_wm.get("ankle_rim_z_index", 0)) >= 31 and absf(wj_wade_sink - 7.0) < 0.5 and int(wj_wm.get("active_ripple_count", 0)) >= 1
	var cam_lower_y: float = (arena.get("_arena_camera") as Camera2D).position.y
	var wj_cam_vertical_ok: bool = (cam_lower_y - cam_upper_y) > 600.0
	# Floating debris (30 items) & sewer culvert smoke (12 plumes) advance live!
	var deb0: Array = arena.call(&"get_floating_debris_states")
	arena.call(&"step_floating_debris", 1.0)
	var deb1: Array = arena.call(&"get_floating_debris_states")
	var wj_debris_ok: bool = deb0.size() == 30 and deb1.size() == 30 and absf((deb1[0]["pos"] as Vector2).x - (deb0[0]["pos"] as Vector2).x) > 5.0
	var wj_smoke_ok: bool = (arena.call(&"get_ambient_smoke_states") as Array).size() == 12
	# Dual right-edge portals gated strictly by height:
	# (1) Upper steel catwalk edge (x=4525, y=940) -> ONLY `right` (`Trạm biến áp`) visible & clickable -> transitions LIVE into `power_substation`!
	var wj_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var wj_right_upper_spec: Dictionary = wj_trans.get("right", {})
	var wj_extra_edges: Array = wj_trans.get("extra_edges", [])
	var wj_right_lower_spec: Dictionary = wj_extra_edges[0] if wj_extra_edges.size() >= 1 else {}
	var wj_upper_r_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "right", wj_right_upper_spec)
	var wj_lower_r_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "edge_extra:right_canal_lower", wj_right_lower_spec)
	p_wj.position = Vector2(4525.0, 940.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var wj_ur_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var wj_ur_click_ok: bool = wj_ur_vis.size() == 1 and str(wj_ur_vis[0]) == "right" and str(wj_right_upper_spec.get("target_display_name", "")) == "Trạm biến áp" and (not bool(arena.call(&"try_click_portal_header_at_world_pos", wj_lower_r_hdr.get_center()))) and bool(arena.call(&"try_click_portal_header_at_world_pos", wj_upper_r_hdr.get_center()))
	await process_frame
	# 9.14g: Verify Trạm biến áp (`power_substation` Demo v2 — 5400x1900 = 3600 substation + 1800 (+1/2) blast crater & Kaisa war-torn approach,
	#   5 variable-size SOLID broken fences, walkable 500px-radius x 500px-deep explosion crater @y=1389 + 14 gentle post-blast smoke plumes,
	#   drizzle rain conforming to crater + 10 electric arcs, pending right portal Thị trấn Kaisa, 2-way return to west_junkyard @(4420, 940)):
	var p_ps: Node2D = arena.player_node
	var ps_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var ps_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var ps_plats: Array = arena.get("terrain_platforms")
	var ps_fence_cnt: int = 0
	var ps_beam_cnt: int = 0
	var ps_obs_sizes_varied: bool = true
	var ps_uniq_dims: Dictionary = {}
	for pp_v in ps_plats:
		if not (pp_v is Dictionary) or bool((pp_v as Dictionary).get("one_way", true)):
			ps_obs_sizes_varied = false
		else:
			var ppd := pp_v as Dictionary
			if bool(ppd.get("elevated_beam", false)):
				ps_beam_cnt += 1
			else:
				ps_fence_cnt += 1
				ps_uniq_dims["%dx%d" % [int(ppd.get("w", 0)), int(ppd.get("thickness_px", 0))]] = true
	ps_obs_sizes_varied = ps_obs_sizes_varied and ps_fence_cnt == 5 and ps_uniq_dims.size() == 5 and ps_beam_cnt == 15
	var ps_enter_ok: bool = str(arena.get("current_map_id")) == "power_substation" and absf(ps_w - 5400.0) < 0.5 and absf(ps_h - 1900.0) < 0.5 and (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0 and absf(p_ps.position.x - (-100.0)) < 2.0 and absf(p_ps.position.y - 889.0) < 2.0 and ps_obs_sizes_varied
	# Ground walk collision against fence_obs_1_low (x=260..436, inset_l=14 -> solid_l=274, y=837..889) MUST block walking right through!
	var ps_fdims: Vector2 = arena.call(&"_get_fighter_solid_collision_dims", str(arena.get("active_character_id")), float(arena.get("char_scale")))
	p_ps.position = Vector2(200.0, 889.0)
	p_ps.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _psw in range(36):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var ps_walk_blocked: bool = p_ps.position.x <= 274.0 - ps_fdims.x + 12.0
	# Standing atop tallest broken fence fence_obs_3_tall (x=1520..1628, y=805.0) + stepping past right edge drops cleanly to ground 889!
	p_ps.position = Vector2(1570.0, 790.0)
	arena.set("player_vy", 0.0)
	for _pst in range(20):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var ps_stand_top_ok: bool = absf(p_ps.position.y - 805.0) < 2.0
	var ps_los_blocked: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(220.0, 865.0), Vector2(460.0, 865.0)))
	# Elevated Sloped 2-Sided Solid Beams (5 substation girders + 4 Kaisa ruins roofs, ZERO excess AABB hitbox!):
	# (a) Stand & walk downhill/uphill along sloped Tower 3 cross-arm (2748..3038, y=22..172 -> mid @2893 y=97.0)
	p_ps.position = Vector2(2893.0, 86.0)
	p_ps.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", false)
	for _pt3 in range(18):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var ps_t3_land_ok: bool = absf(p_ps.position.y - 97.0) < 2.5
	var ps_t3_start_x: float = p_ps.position.x
	for _pt3w in range(20):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var ps_t3_expected_y: float = 22.0 + (172.0 - 22.0) * ((p_ps.position.x - 2748.0) / (3038.0 - 2748.0))
	var ps_t3_walk_slope_ok: bool = p_ps.position.x > ps_t3_start_x + 35.0 and absf(p_ps.position.y - ps_t3_expected_y) < 3.0
	# (b) Fly UP from below Tower 1 cross-arm (844, top=112, bot=138) & Kaisa Dome terrace (4690, top=554, bot=580) -> MUST NOT pierce underside!
	p_ps.position = Vector2(844.0, 138.0 + ps_fdims.y + 18.0)
	p_ps.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2(0.0, -320.0))
	for _pfu in range(18):
		arena.call(&"step_flight_vertical", -1.0, 1.0 / 60.0)
	var ps_beam_bot_block_ok: bool = (p_ps.position.y - ps_fdims.y) >= 138.0 - 2.5
	p_ps.position = Vector2(4690.0, 580.0 + ps_fdims.y + 18.0)
	p_ps.set("flight_state", "flying")
	for _pfk in range(18):
		arena.call(&"step_flight_vertical", -1.0, 1.0 / 60.0)
	var ps_kaisa_roof_bot_ok: bool = (p_ps.position.y - ps_fdims.y) >= 580.0 - 2.5
	# (c) ZERO excess hitbox ("không dư khối") on sloped Tower 3 (2748..3038, y=22..172):
	#     - Empty air ABOVE low right end (x=3000, top=152): flying/LOS at y=80 MUST NOT be blocked by an AABB top=22!
	#     - Empty air BELOW high left end (x=2770, bot=57): LOS at y=130 MUST NOT be blocked by an AABB bot=196!
	#     - True steel beam interior (2880, 104) -> (2910, 104) MUST block LOS!
	var ps_no_excess_top_ok: bool = not bool(arena.call(&"terrain_blocks_segment", Vector2(2970.0, 75.0), Vector2(3030.0, 75.0)))
	var ps_no_excess_bot_ok: bool = not bool(arena.call(&"terrain_blocks_segment", Vector2(2755.0, 135.0), Vector2(2815.0, 135.0)))
	var ps_beam_true_los_ok: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(2893.0, 80.0), Vector2(2893.0, 140.0)))
	var ps_beams_ok: bool = ps_t3_land_ok and ps_t3_walk_slope_ok and ps_beam_bot_block_ok and ps_kaisa_roof_bot_ok and ps_no_excess_top_ok and ps_no_excess_bot_ok and ps_beam_true_los_ok
	# Blast Crater (radius=500px -> 3560..4560, exact depth=500px -> y=1389.0): walkable smoothly DOWN & BACK UP on foot both ways + blocks underground LOS!
	var ps_crater_depth_ok: bool = absf(float(arena.call(&"_ground_y_at", 4060.0)) - 1389.0) < 1.0 and absf(float(arena.call(&"_ground_y_at", 3520.0)) - 889.0) < 1.0 and absf(float(arena.call(&"_ground_y_at", 4610.0)) - 889.0) < 1.0
	p_ps.position = Vector2(3500.0, 889.0)
	p_ps.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	var ps_max_crater_y: float = 0.0
	for _pcw in range(420):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
		ps_max_crater_y = maxf(ps_max_crater_y, p_ps.position.y)
		if p_ps.position.x >= 4640.0:
			break
	var ps_crater_walk_r_ok: bool = ps_max_crater_y >= 1387.0 and p_ps.position.x >= 4630.0 and absf(p_ps.position.y - 889.0) < 2.0
	# Also walk back LEFT out of crater bottom (4060, 1389) up the western rim back to road (<= 3500, 889)!
	p_ps.position = Vector2(4060.0, 1389.0)
	p_ps.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	for _pcl in range(180):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
		if p_ps.position.x <= 3495.0:
			break
	var ps_crater_walk_l_ok: bool = p_ps.position.x <= 3505.0 and absf(p_ps.position.y - 889.0) < 2.0
	var ps_crater_los_ok: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(3500.0, 1180.0), Vector2(3900.0, 1180.0)))
	# Light drizzling rain (uniform constant-period tiled rain across 5400px: ZERO upward reversal at t=45s inside crater, uniform density old vs crater, zero underground pierce!)
	var ps_rain_layer: Node2D = arena.get("_ambient_rain_layer")
	arena.call(&"step_ambient_rain", 45.0)
	var ps_rain: Dictionary = arena.call(&"get_ambient_rain_states")
	var ps_crater_rect := Rect2(3520.0, 420.0, 1100.0, 1000.0)
	var ps_sub_rect := Rect2(400.0, -80.0, 1100.0, 960.0)
	var ps_r0: Array = ps_rain_layer.call(&"eval_drops_in_rect", ps_crater_rect) if ps_rain_layer != null else []
	var ps_r_sub: Array = ps_rain_layer.call(&"eval_drops_in_rect", ps_sub_rect) if ps_rain_layer != null else []
	var ps_r0_map: Dictionary = {}
	var ps_rain_no_underground: bool = true
	for dr0 in ps_r0:
		if dr0 is Dictionary:
			var d0 := dr0 as Dictionary
			ps_r0_map[str(d0["id"])] = d0["head"] as Vector2
			if (d0["head"] as Vector2).y > float(d0["cut_y"]) + 0.5:
				ps_rain_no_underground = false
	arena.call(&"step_ambient_rain", 0.05)
	var ps_r1: Array = ps_rain_layer.call(&"eval_drops_in_rect", ps_crater_rect) if ps_rain_layer != null else []
	var ps_rain_pairs: int = 0
	var ps_rain_upward_bugs: int = 0
	for dr1 in ps_r1:
		if dr1 is Dictionary:
			var d1 := dr1 as Dictionary
			var did := str(d1["id"])
			if ps_r0_map.has(did):
				var p0: Vector2 = ps_r0_map[did]
				var p1: Vector2 = d1["head"] as Vector2
				# Ignore exact TILE_H/TILE_W periodic wraps (> 400px jump)
				if absf(p1.y - p0.y) < 200.0 and absf(p1.x - p0.x) < 200.0:
					ps_rain_pairs += 1
					if p1.y <= p0.y + 0.5:
						ps_rain_upward_bugs += 1
	var ps_rain_uniform_ok: bool = ps_r0.size() >= 18 and ps_r_sub.size() >= 18 and absf(float(ps_r0.size()) - float(ps_r_sub.size())) <= maxf(18.0, float(ps_r_sub.size()) * 0.45)
	var ps_rain_ok: bool = bool(ps_rain.get("active", false)) and int(ps_rain.get("drop_count", 0)) == 204 and int(ps_rain.get("splash_count", 0)) == 68 and ps_rain_pairs >= 10 and ps_rain_upward_bugs == 0 and ps_rain_no_underground and ps_rain_uniform_ok
	var ps_sm0: Array = arena.call(&"get_ambient_smoke_states")
	arena.call(&"step_ambient_smoke", 0.45)
	var ps_sm1: Array = arena.call(&"get_ambient_smoke_states")
	var ps_smoke_ok: bool = ps_sm0.size() == 14 and ps_sm1.size() == 14 and (ps_sm1[0]["pos"] as Vector2).y != (ps_sm0[0]["pos"] as Vector2).y
	var ps_arc_seen_visible: bool = false
	var ps_arc_count: int = 0
	for _aei in range(24):
		arena.call(&"step_ambient_electric", 0.12)
		var arcs_now: Array = arena.call(&"get_ambient_electric_states")
		ps_arc_count = arcs_now.size()
		for ae_v in arcs_now:
			if ae_v is Dictionary and bool((ae_v as Dictionary).get("visible", false)):
				ps_arc_seen_visible = true
	var ps_electric_ok: bool = ps_arc_count == 10 and ps_arc_seen_visible
	# Right-edge LIVE portal Thị trấn Kaisa visible when <= 20px from right edge & click transitions LIVE into `kaisa_town`!
	var ps_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var ps_right_spec: Dictionary = ps_trans.get("right", {})
	var ps_right_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "right", ps_right_spec)
	p_ps.position = Vector2(float(arena.get("walkable_max_x")) - 4.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var ps_r_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var ps_kaisa_portal_ok: bool = ps_r_vis.size() == 1 and str(ps_r_vis[0]) == "right" and str(ps_right_spec.get("target_display_name", "")) == "Thị trấn Kaisa" and (not bool(ps_right_spec.get("pending_next_map", true))) and bool(arena.call(&"try_click_portal_header_at_world_pos", ps_right_hdr.get_center()))
	await process_frame

	# 9.14h: Verify Thị trấn Kaisa (`kaisa_town` Demo v4 — exact capsule_city_center 4800x1350 dimensions,
	#   twilight power_substation concept + refined far horizon, 0 rain, 12 logical volumetric shader fires + 3 deep crater blast zones
	#   + 6 eerie dark-cloud storm lightning cells + 16 smoke plumes + 10 war-torn decorative props,
	#   3 FULL CLOSED SOLID BOX TILES (`solid_polygon`) for Owner's 3 green-line collapsed skyscrapers blocking the road
	#   (walk/fly/beam blocked through all 3 building bodies, 0 excess air hitbox, must climb/fly over), 3 deep craters, 2-way return + teardown):
	var p_kt: Node2D = arena.player_node
	var kt_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var kt_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var kt_plats: Array = arena.get("terrain_platforms")
	var kt_obs_cnt: int = 0
	var kt_box_cnt: int = 0
	for kpi in kt_plats:
		if kpi is Dictionary:
			var kpd := kpi as Dictionary
			if bool(kpd.get("one_way", true)):
				kt_obs_cnt = -999
			elif bool(kpd.get("solid_building_box", false)) and TerrainGeometry.has_solid_polygon(kpd):
				kt_box_cnt += 1
			else:
				kt_obs_cnt += 1
	var kt_props_cnt: int = (arena.call(&"get_foreground_props_states") as Array).size()
	var kt_enter_ok: bool = str(arena.get("current_map_id")) == "kaisa_town" and absf(kt_w - 4800.0) < 0.5 and absf(kt_h - 1350.0) < 0.5 and (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0 and absf(p_kt.position.x - (-100.0)) < 2.0 and absf(p_kt.position.y - 889.0) < 2.0 and kt_obs_cnt == 0 and kt_box_cnt == 3 and kt_props_cnt == 10
	# NO rain & NO electric arcs in Kaisa Town; active 12 logical volumetric shader fires + 3 deep crater blast zones + 6 storm lightning cells + 16 smoke plumes!
	var kt_no_rain_ok: bool = (arena.call(&"get_ambient_rain_states") as Dictionary).is_empty() and (arena.call(&"get_ambient_electric_states") as Array).is_empty()
	var kt_fire_seen_flare: bool = false
	var kt_fire_em_cnt: int = 0
	var kt_fire_bz_cnt: int = 0
	var kt_fire_shader_mode: String = ""
	for _kfi in range(36):
		arena.call(&"step_ambient_fire", 0.12)
		var f_st: Dictionary = arena.call(&"get_ambient_fire_states")
		kt_fire_em_cnt = int(f_st.get("emitter_count", 0))
		kt_fire_bz_cnt = int(f_st.get("blast_zone_count", 0))
		kt_fire_shader_mode = str(f_st.get("shader_mode", ""))
		for bz_v in (f_st.get("blast_zones", []) as Array):
			if bz_v is Dictionary and bool((bz_v as Dictionary).get("flare_visible", false)):
				kt_fire_seen_flare = true
	var kt_fire_ok: bool = kt_fire_em_cnt == 12 and kt_fire_bz_cnt == 3 and kt_fire_seen_flare and kt_fire_shader_mode == "volumetric_additive_fbm"
	var kt_lt_seen_flash: bool = false
	var kt_lt_seen_bolt: bool = false
	var kt_lt_cnt: int = 0
	var kt_lt_mode: String = ""
	for _kli in range(120):
		arena.call(&"step_ambient_lightning", 0.05)
		var l_st: Dictionary = arena.call(&"get_ambient_lightning_states")
		kt_lt_cnt = int(l_st.get("cell_count", 0))
		kt_lt_mode = str(l_st.get("shader_mode", ""))
		if int(l_st.get("active_flash_count", 0)) >= 1:
			kt_lt_seen_flash = true
		for lc_v in (l_st.get("cells", []) as Array):
			if lc_v is Dictionary and float((lc_v as Dictionary).get("bolt_env", 0.0)) >= 0.75:
				kt_lt_seen_bolt = true
	var kt_lightning_ok: bool = kt_lt_cnt == 6 and kt_lt_mode == "volumetric_cloud_lightning" and kt_lt_seen_flash and kt_lt_seen_bolt
	arena.call(&"step_ambient_smoke", 0.5)
	var kt_smoke_ok: bool = (arena.call(&"get_ambient_smoke_states") as Array).size() == 16
	# 3 FULL CLOSED SOLID BUILDING BOX TILES blocking ground walk, flight & beams (MUST climb/fly over — ZERO pass-through, ZERO excess air, ZERO corner-stuck!):
	var kt_fdims: Vector2 = arena.call(&"_get_fighter_solid_collision_dims", str(arena.get("active_character_id")), float(arena.get("char_scale")))
	var kt_tap_dims: Vector2 = arena.call(&"_get_fighter_solid_collision_dims", "tapion", float(arena.get("char_scale")))
	# (a) Seated Skyscraper #1 closed box (flush on y=889..905): left ground walk blocked, mid-air right collision blocked, overhang ceiling blocked, walkable roof/ramp smooth, empty air clear!
	var kt_b1_blk_l: float = TerrainGeometry.resolve_solid_platforms_horizontal(kt_plats, 740.0, 1020.0, 889.0, kt_fdims.x, kt_fdims.y, -216.0, 4536.0)
	var kt_b1_blk_r_air: float = TerrainGeometry.resolve_solid_platforms_horizontal(kt_plats, 1460.0, 1180.0, 760.0, kt_fdims.x, kt_fdims.y, -216.0, 4536.0)
	var kt_b1_y0: float = float(arena.call(&"get_nearest_support_y_below", 680.0, 400.0))
	p_kt.position = Vector2(680.0, kt_b1_y0)
	p_kt.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _kb1 in range(84):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var kt_b1_walk_ok: bool = kt_b1_y0 > 495.0 and kt_b1_y0 < 525.0 and p_kt.position.x > 940.0 and p_kt.position.y < kt_b1_y0 - 110.0
	var kt_b1_overhang_chk: Dictionary = TerrainGeometry.resolve_solid_platforms_vertical_up(kt_plats, 700.0, 820.0, 680.0, kt_fdims.x, kt_fdims.y)
	var kt_b1_beam_blk: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(700.0, 740.0), Vector2(1300.0, 740.0)))
	var kt_b1_ok: bool = kt_b1_blk_l < 810.0 and kt_b1_blk_r_air >= 1340.0 and kt_b1_walk_ok and bool(kt_b1_overhang_chk.get("hit_ceiling", false)) and kt_b1_beam_blk
	# (b) Horizontal Skyscraper #2 closed box (2458..3352, roof lowered to exact Owner red line y=596..622): blocks walk left/right + beams + flush roof!
	var kt_b2_blk_l: float = TerrainGeometry.resolve_solid_platforms_horizontal(kt_plats, 2390.0, 2700.0, 889.0, kt_fdims.x, kt_fdims.y, -216.0, 4536.0)
	var kt_b2_blk_r: float = TerrainGeometry.resolve_solid_platforms_horizontal(kt_plats, 3410.0, 3100.0, 889.0, kt_fdims.x, kt_fdims.y, -216.0, 4536.0)
	var kt_b2_sup: float = float(arena.call(&"get_nearest_support_y_below", 2900.0, 480.0))
	var kt_b2_beam_blk: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(2400.0, 760.0), Vector2(3400.0, 760.0)))
	var kt_b2_ok: bool = kt_b2_blk_l <= 2448.0 and kt_b2_blk_r >= 3360.0 and kt_b2_sup > 602.0 and kt_b2_sup < 616.0 and kt_b2_beam_blk
	# (c) Crater-slumped Building #3 closed box (3735..4156, roof lowered to exact Owner red line y=696..710): blocks walk from Crater #3 & east road + beams + flush roof + steep wall non-walkable!
	var kt_b3_blk_l: float = TerrainGeometry.resolve_solid_platforms_horizontal(kt_plats, 3680.0, 3920.0, 1020.0, kt_fdims.x, kt_fdims.y, -216.0, 4536.0)
	var kt_b3_blk_r: float = TerrainGeometry.resolve_solid_platforms_horizontal(kt_plats, 4200.0, 3980.0, 889.0, kt_fdims.x, kt_fdims.y, -216.0, 4536.0)
	var kt_b3_sup: float = float(arena.call(&"get_nearest_support_y_below", 4010.0, 580.0))
	var kt_b3_steep_no_stand: bool = float(arena.call(&"get_nearest_support_y_below", 3800.0, 740.0)) > 960.0
	var kt_b3_beam_blk: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(3700.0, 820.0), Vector2(4200.0, 820.0)))
	var kt_b3_ok: bool = kt_b3_blk_l < 3760.0 and kt_b3_blk_r >= 4100.0 and kt_b3_sup > 696.0 and kt_b3_sup < 710.0 and kt_b3_steep_no_stand and kt_b3_beam_blk
	# (d) Anti-stuck corner-drop regression (image copy 5 & 6): BOTH Tapion dims and Goku dropping right beside Bldg #1 tip (1494) & Bldg #3 right wall (4135) MUST ALWAYS move away freely!
	var kt_tap_unstuck_b1: float = TerrainGeometry.resolve_solid_platforms_horizontal(kt_plats, 1495.0, 1525.0, 889.0, kt_tap_dims.x, kt_tap_dims.y, -216.0, 4536.0)
	var kt_tap_unstuck_b3: float = TerrainGeometry.resolve_solid_platforms_horizontal(kt_plats, 4135.0, 4165.0, 889.0, kt_tap_dims.x, kt_tap_dims.y, -216.0, 4536.0)
	p_kt.position = Vector2(4140.0, kt_b3_sup)
	p_kt.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _kdrop3 in range(55):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var kt_unstuck_ok: bool = absf(kt_tap_unstuck_b1 - 1525.0) < 0.5 and absf(kt_tap_unstuck_b3 - 4165.0) < 0.5 and p_kt.position.x > 4280.0 and absf(p_kt.position.y - 889.0) < 2.0
	# Zero-excess air check above tilted Skyscraper #1 right slope & outside slanted walls!
	var kt_no_excess_ok: bool = (not bool(arena.call(&"terrain_blocks_segment", Vector2(1260.0, 440.0), Vector2(1380.0, 440.0)))) and (not bool(arena.call(&"terrain_blocks_segment", Vector2(600.0, 680.0), Vector2(650.0, 680.0))))
	var kt_boxes_ok: bool = kt_b1_ok and kt_b2_ok and kt_b3_ok and kt_unstuck_ok and kt_no_excess_ok
	# 3 DEEP walkable battle craters (Crater #2 left lip aligned 1:1 to x=1860 per image copy 6.png!):
	var kt_c1_y: float = float(arena.call(&"_ground_y_at", 570.0))
	var kt_c2_lip_y: float = float(arena.call(&"_ground_y_at", 1860.0))
	var kt_c2_y: float = float(arena.call(&"_ground_y_at", 2180.0))
	var kt_c3_y: float = float(arena.call(&"_ground_y_at", 3680.0))
	p_kt.position = Vector2(1740.0, 889.0)
	p_kt.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	var kt_c2_max_y: float = 0.0
	for _kcr in range(260):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
		kt_c2_max_y = maxf(kt_c2_max_y, p_kt.position.y)
	# Walking across Crater #2 descends from rocky lip x=1860 to deep floor (>=1068) and stops dead at fallen Skyscraper #2's solid left wall (x <= 2450)!
	var kt_crater_walk_ok: bool = absf(kt_c2_lip_y - 889.0) < 0.5 and kt_c2_max_y >= 1068.0 and p_kt.position.x >= 2410.0 and p_kt.position.x <= 2452.0
	var kt_craters_ok: bool = absf(kt_c1_y - 1046.0) < 1.5 and absf(kt_c2_y - 1072.0) < 1.5 and absf(kt_c3_y - 1052.0) < 1.5 and kt_crater_walk_ok
	# Batch 2 platform-aware item support & safe teleport checks while on kaisa_town (zero building entombment!)
	var kt_item_roof_y: float = float(arena.call(&"get_item_support_y", 960.0, -999999.0))
	var kt_tele_roof: Dictionary = arena.call(&"resolve_safe_teleport_pos", 2900.0, 608.0, 22.0, 124.0, -216.0, 4536.0, false, 36.0)
	var kt_tele_wall: Dictionary = arena.call(&"resolve_safe_teleport_pos", 2482.0, 889.0, 22.0, 124.0, -216.0, 4536.0, false, 36.0)
	var kt_batch2_phys_ok: bool = kt_item_roof_y < 520.0 and absf(float(kt_tele_roof["x"]) - 2900.0) < 1.0 and absf(float(kt_tele_roof["y"]) - 608.5) < 4.0 and float(kt_tele_wall["x"]) < 2450.0
	# 9.14k: Verify Map #15 Phía tây thị trấn Kaisa (`west_kaisa_town` Official v0.30.0 via Codex CLI — 5760x1350: natural City->Bay->Promenade->Sea coastal transition across Bldg #5 + copy 5 exact red-line west terrace wy=830 & Crater #1 wy=904 + harmonious overcast left sky + 5 blueprint solid buildings + 3 curved craters + 6 elongated ~2x Goku coastal sea reefs + 100% LIVE 60FPS full-canopy palm fires (9 emitters) + 14 charcoal smoke + Sandstorm -5%!)
	p_kt.position = Vector2(4505.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var kt_r_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var kt_r_spec: Dictionary = ((arena.get("stage_config") as Dictionary).get("transitions", {}) as Dictionary).get("right", {})
	var kt_r_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "right", kt_r_spec)
	var kt_to_wk_click: bool = kt_r_vis.size() == 1 and str(kt_r_vis[0]) == "right" and str(kt_r_spec.get("target_map_id", "")) == "west_kaisa_town" and bool(arena.call(&"try_click_portal_header_at_world_pos", kt_r_hdr.get_center()))
	await process_frame
	var p_wk: Node2D = arena.player_node
	var wk_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var wk_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var wk_plats: Array = arena.get("terrain_platforms")
	var wk_props_cnt: int = (arena.call(&"get_foreground_props_states") as Array).size()
	var wk_smoke_cnt: int = (arena.call(&"get_ambient_smoke_states") as Array).size()
	var wk_fire_st: Dictionary = arena.call(&"get_ambient_fire_states")
	var wk_light_st: Dictionary = arena.call(&"get_ambient_lightning_states")
	var wk_rain_st: Dictionary = arena.call(&"get_ambient_rain_states")
	var wk_sand_st: Dictionary = arena.call(&"get_ambient_sandstorm_states")
	var wk_env_mul: float = float(arena.call(&"get_environment_speed_multiplier"))
	var wk_badge: Variant = arena.get("env_debuff_badge")
	var wk_sand_ok: bool = bool(wk_sand_st.get("enabled", false)) and str(wk_sand_st.get("direction", "")) == "left_to_right" and absf(wk_env_mul - 0.95) < 0.001 and wk_badge is Control and bool((wk_badge as Control).visible)
	# Verify -5% speed debuff actually scales player movement distance on west_kaisa_town & spawn (-140) sits on exact copy 5 red-line flat terrace (wy=830)!
	var wk_spd_x0: float = p_wk.position.x
	var wk_spawn_gnd_y: float = float(arena.call(&"_ground_y_at", wk_spd_x0))
	var wk_saved_ssj: bool = bool(p_wk.get("is_ssj"))
	p_wk.set("flight_state", "ground")
	p_wk.set("is_ssj", false)
	arena.call(&"step_player_movement", 0.25, 1)
	var wk_walk_dx: float = p_wk.position.x - wk_spd_x0
	p_wk.set("is_ssj", wk_saved_ssj)
	var wk_debuff_move_ok: bool = absf(wk_walk_dx - (200.0 * 0.95 * 0.25)) < 1.5
	var wk_enter_ok: bool = kt_to_wk_click and str(arena.get("current_map_id")) == "west_kaisa_town" and absf(wk_w - 5760.0) < 0.5 and absf(wk_h - 1350.0) < 0.5 and (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0 and absf(wk_spd_x0 - (-140.0)) < 2.0 and absf(p_wk.position.y - 830.0) < 2.0 and absf(wk_spawn_gnd_y - 830.0) < 0.5
	var wk_fx_ok: bool = wk_plats.size() == 5 and wk_props_cnt == 4 and wk_smoke_cnt == 14 and int(wk_fire_st.get("emitter_count", 0)) == 9 and int(wk_fire_st.get("blast_zone_count", -1)) == 0 and wk_light_st.is_empty() and wk_rain_st.is_empty() and wk_sand_ok and wk_debuff_move_ok
	# Verify single-jump onto 80%-sand-buried Building #4 rooftop (wy=795, 94px step!) AND solid wall blocking at Building #1 right wall (wx=968)!
	p_wk.position = Vector2(3005.0, 889.0)
	p_wk.set("flight_state", "ground")
	arena.set("player_vy", -780.0)
	arena.set("_prev_player_on_ground", false)
	for _wkj in range(58):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var wk_b4_jump_ok: bool = p_wk.position.x < 2982.0 and absf(p_wk.position.y - 795.0) < 3.0
	p_wk.position = Vector2(1025.0, 889.0)
	p_wk.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	for _wkw in range(30):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var wk_wall_block_ok: bool = p_wk.position.x >= 970.0 and absf(p_wk.position.y - 889.0) < 2.0
	var wk_b1_roof_y: float = float(arena.call(&"get_nearest_support_y_below", 664.0, 600.0))
	var wk_b3_roof_y: float = float(arena.call(&"get_nearest_support_y_below", 2130.0, 580.0))
	var wk_b4_roof_y: float = float(arena.call(&"get_nearest_support_y_below", 2660.0, 720.0))
	var wk_b5_roof_y: float = float(arena.call(&"get_nearest_support_y_below", 3426.5, 300.0))
	var wk_pit1_y: float = float(arena.call(&"_ground_y_at", 260.0))
	var wk_pit3_y: float = float(arena.call(&"_ground_y_at", 3205.0))
	var wk_beach_y: float = float(arena.call(&"_ground_y_at", 5200.0))
	var wk_los_ok: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(280.0, 780.0), Vector2(1040.0, 780.0))) and (not bool(arena.call(&"terrain_blocks_segment", Vector2(280.0, 600.0), Vector2(1040.0, 600.0))))
	var WmrClsWk = load("res://scenes/runtime/WorldMapRegistry.gd")
	WmrClsWk.clear_cache()
	var wk_srv_geo: Dictionary = WmrClsWk.load_server_map_geometry("west_kaisa_town")
	var wk_srv_ok: bool = absf(float(wk_srv_geo.get("min_y", 0.0)) - (-140.0)) < 0.5 and (wk_srv_geo.get("platforms", []) as Array).size() == 5 and (wk_srv_geo.get("specs", []) as Array).is_empty() and bool(WmrClsWk.blocks_segment_for_geometry(wk_srv_geo, Vector2(280.0, 780.0), Vector2(1040.0, 780.0)))
	# 9.14l: Verify Map #16 Bờ biển đen (`black_beach` Official v0.31.0 via Codex CLI — terminal westernmost sea map 4320x1350: seamless texture-backed 60FPS AmbientOceanShader v4 + rich shoreline/rock breaking foam + smooth cosine walkable waist-deep beach slope 889->933px with ZERO drop + z=31 submersion overlay + 6 anchored bobbing sea vessels + 7 coastal props + 13f sea splash + 6 varied-height solid 4-way sea-reef rocks + heavy non-obstructive rain + real 10% TRƯỢT accuracy debuff!)
	p_wk.position = Vector2(float(arena.get("walkable_max_x")) - 6.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var wk_r_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var wk_r_spec: Dictionary = ((arena.get("stage_config") as Dictionary).get("transitions", {}) as Dictionary).get("right", {})
	var wk_r_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "right", wk_r_spec)
	var wk_to_bb_click: bool = wk_r_vis.size() == 1 and str(wk_r_vis[0]) == "right" and str(wk_r_spec.get("target_map_id", "")) == "black_beach" and bool(arena.call(&"try_click_portal_header_at_world_pos", wk_r_hdr.get_center()))
	await process_frame
	var p_bb: Node2D = arena.player_node
	var bb_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var bb_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var bb_plats_cnt: int = (arena.get("terrain_platforms") as Array).size()
	var bb_props_cnt: int = (arena.call(&"get_foreground_props_states") as Array).size()
	var bb_rain_st: Dictionary = arena.call(&"get_ambient_rain_states")
	var bb_acc_mul: float = float(arena.call(&"get_environment_accuracy_multiplier"))
	var bb_acc_pct: float = float(arena.call(&"get_environment_accuracy_debuff_pct"))
	var bb_badge: Variant = arena.get("env_debuff_badge")
	var bb_badge_lbl: Variant = arena.get("env_debuff_label")
	var bb_right_null: bool = ((arena.get("stage_config") as Dictionary).get("transitions", {}) as Dictionary).get("right") == null
	var bb_enter_ok: bool = wk_to_bb_click and str(arena.get("current_map_id")) == "black_beach" and absf(bb_w - 4320.0) < 0.5 and absf(bb_h - 1350.0) < 0.5 and bb_right_null and (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0 and absf(p_bb.position.x - (-140.0)) < 2.0 and absf(p_bb.position.y - 889.0) < 2.0
	var bb_rain_ok: bool = bool(bb_rain_st.get("active", false)) and int(bb_rain_st.get("drops_per_tile", 0)) >= 80 and absf(bb_acc_pct - 10.0) < 0.01 and absf(bb_acc_mul - 0.90) < 0.001 and bb_badge is Control and bool((bb_badge as Control).visible) and bb_badge_lbl is Label and str((bb_badge_lbl as Label).text).contains("10%") and (arena.call(&"get_ambient_sandstorm_states") as Dictionary).is_empty()
	var bb_ocean_st: Dictionary = arena.call(&"get_ambient_ocean_states")
	var bb_vessels_cnt: int = (arena.call(&"get_floating_debris_states") as Array).size()
	var bb_ocean_ok: bool = bool(bb_ocean_st.get("enabled", false)) and absf(float(bb_ocean_st.get("horizon_y", 0.0)) - 680.0) < 0.5 and bool(bb_ocean_st.get("submersion_enabled", false)) and int(bb_ocean_st.get("submersion_z_index", 0)) == 31 and bb_vessels_cnt == 6
	# Verify smooth cosine beach-to-sea slope (`889.0 -> 933.0`, 44px waist depth) with ZERO falling/airborne drop when walking right into sea!
	var bb_dry_y: float = float(arena.call(&"_ground_y_at", 1700.0))
	var bb_mid_slope_y: float = float(arena.call(&"_ground_y_at", 1890.0))
	var bb_deep_y: float = float(arena.call(&"_ground_y_at", 2290.0))
	p_bb.position = Vector2(1720.0, 889.0)
	p_bb.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	var bb_slope_no_fall_ok: bool = true
	var bb_prev_y_walk: float = p_bb.position.y
	for _bbs in range(110):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
		var step_dy_w: float = p_bb.position.y - bb_prev_y_walk
		if (not bool(arena.get("_prev_player_on_ground"))) or absf(float(arena.get("player_vy"))) > 0.1 or step_dy_w < -0.5 or step_dy_w > 3.0:
			bb_slope_no_fall_ok = false
			break
		bb_prev_y_walk = p_bb.position.y
	var bb_slope_ok: bool = absf(bb_dry_y - 889.0) < 0.5 and bb_mid_slope_y > 905.0 and bb_mid_slope_y < 918.0 and absf(bb_deep_y - 933.0) < 0.5 and bb_slope_no_fall_ok and p_bb.position.x > 1960.0 and p_bb.position.y > 922.0
	var bb_water_ok: bool = (not bool(arena.call(&"is_point_in_interactive_water", 1000.0, 889.0))) and bool(arena.call(&"is_point_in_interactive_water", 2290.0, 933.0)) and (not bool(arena.call(&"is_point_in_interactive_water", 2140.0, 795.0))) and bb_slope_ok and bool(arena.call(&"spawn_water_splash", 1890.0, 889.0, 1.2, true))
	# Verify single-jump onto low Rock #1 (wy=795) from waist-deep surf AND solid wall block on Rock #2 (wx=2328) at waist depth (wy=933)!
	var bb_r1_start_y: float = float(arena.call(&"_ground_y_at", 2002.0))
	p_bb.position = Vector2(2002.0, bb_r1_start_y)
	p_bb.set("flight_state", "ground")
	arena.set("player_vy", -780.0)
	arena.set("_prev_player_on_ground", false)
	for _bbj in range(58):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var bb_r1_jump_ok: bool = p_bb.position.x > 2055.0 and absf(p_bb.position.y - 795.0) < 3.0
	p_bb.position = Vector2(2290.0, 933.0)
	p_bb.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	arena.set("_prev_player_on_ground", true)
	for _bbw in range(28):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var bb_wall_blk_ok: bool = p_bb.position.x <= 2328.0 and absf(p_bb.position.y - 933.0) < 2.0
	var bb_r1_y: float = float(arena.call(&"get_nearest_support_y_below", 2140.0, 700.0))
	var bb_r2_y: float = float(arena.call(&"get_nearest_support_y_below", 2440.0, 580.0))
	var bb_r3_y: float = float(arena.call(&"get_nearest_support_y_below", 2800.0, 480.0))
	var bb_r4_y: float = float(arena.call(&"get_nearest_support_y_below", 3140.0, 680.0))
	var bb_r5_y: float = float(arena.call(&"get_nearest_support_y_below", 3495.0, 520.0))
	var bb_r6_y: float = float(arena.call(&"get_nearest_support_y_below", 3855.0, 620.0))
	var bb_los_ok: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(2280.0, 760.0), Vector2(2620.0, 760.0))) and (not bool(arena.call(&"terrain_blocks_segment", Vector2(2280.0, 500.0), Vector2(2620.0, 500.0))))
	# Verify real 10% TRƯỢT (MISS) combat mechanic deterministically via accuracy_roll_override!
	var bb_mock_slot: Dictionary = _make_mock_remote(arena, "bb_miss_dummy", 2100.0, 889.0, true)
	bb_mock_slot["is_remote_player"] = false
	var bb_ft_before: int = (fm.get("floating_texts") as Array).size()
	fm.set("accuracy_roll_override", 0.95)
	fm.call(&"apply_damage_to_slot", bb_mock_slot, 120.0, 10.0, Vector2(2100.0, 850.0), "melee", false, Vector2.RIGHT, "local")
	var bb_fts_after: Array = fm.get("floating_texts")
	var bb_miss_txt_ok: bool = bb_fts_after.size() > bb_ft_before and str((bb_fts_after[bb_fts_after.size() - 1] as Dictionary).get("text", "")) == "TRƯỢT" and absf(float(bb_mock_slot["hp"]) - 1000.0) < 0.01
	fm.set("accuracy_roll_override", 0.25)
	fm.call(&"apply_damage_to_slot", bb_mock_slot, 120.0, 10.0, Vector2(2100.0, 850.0), "melee", false, Vector2.RIGHT, "local")
	var bb_hit_ok: bool = absf(float(bb_mock_slot["hp"]) - 880.0) < 0.01
	fm.set("accuracy_roll_override", -1.0)
	if is_instance_valid(bb_mock_slot.get("node")):
		(bb_mock_slot["node"] as Node).queue_free()
	var bb_srv_geo: Dictionary = WmrClsWk.load_server_map_geometry("black_beach")
	var bb_srv_ok: bool = (bb_srv_geo.get("platforms", []) as Array).size() == 6 and absf(float(bb_srv_geo.get("accuracy_debuff_pct", 0.0)) - 10.0) < 0.01 and bool(WmrClsWk.blocks_segment_for_geometry(bb_srv_geo, Vector2(2280.0, 760.0), Vector2(2620.0, 760.0)))
	# 2-way return from black_beach left edge (-216, 889) -> back to west_kaisa_town (5360, 889) facing left & clears accuracy debuff!
	p_bb.position = Vector2(float(arena.get("walkable_min_x")), 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var bb_l_vis: Array = arena.call(&"get_visible_portal_header_sides")
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_wk = arena.player_node
	var bb_ret_ok: bool = bb_l_vis.size() == 1 and str(bb_l_vis[0]) == "left" and str(arena.get("current_map_id")) == "west_kaisa_town" and absf(p_wk.position.x - 5360.0) < 2.0 and absf(p_wk.position.y - 889.0) < 2.0 and bool(arena.get("player_facing_left")) and absf(float(arena.call(&"get_environment_accuracy_multiplier")) - 1.0) < 0.001
	_check(bb_enter_ok and bb_plats_cnt == 6 and bb_props_cnt == 7 and bb_ocean_ok and bb_rain_ok and bb_water_ok and bb_r1_jump_ok and bb_wall_blk_ok and absf(bb_r1_y - 795.0) < 4.0 and absf(bb_r2_y - 648.0) < 4.0 and absf(bb_r3_y - 540.0) < 4.0 and absf(bb_r4_y - 740.0) < 4.0 and absf(bb_r5_y - 588.0) < 4.0 and absf(bb_r6_y - 696.0) < 4.0 and bb_los_ok and bb_miss_txt_ok and bb_hit_ok and bb_srv_ok and bb_ret_ok, "9.14l: Bờ biển đen Official v0.31.0 Terminal Sea Map (4320x1350, enter=%s, 6rocks+7props+6vessels=%d/%d/%d, ocean60fps+sub31=%s, rain+acc10pct=%s, waistSlope44pxNoFall=%s, r1Jump=%s/wallBlk=%s, summits=%.0f/%.0f/%.0f/%.0f/%.0f/%.0f, los=%s, miss10pct=%s/hit=%s, srv=%s, 2wayReturn=%s)" % [str(bb_enter_ok), bb_plats_cnt, bb_props_cnt, bb_vessels_cnt, str(bb_ocean_ok), str(bb_rain_ok), str(bb_water_ok), str(bb_r1_jump_ok), str(bb_wall_blk_ok), bb_r1_y, bb_r2_y, bb_r3_y, bb_r4_y, bb_r5_y, bb_r6_y, str(bb_los_ok), str(bb_miss_txt_ok), str(bb_hit_ok), str(bb_srv_ok), str(bb_ret_ok)])
	# 2-way return from west_kaisa_town left edge (-216, 830) -> back to kaisa_town (4420, 889) facing left & clears sandstorm debuff!
	p_wk.position = Vector2(float(arena.get("walkable_min_x")), 830.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var wk_l_vis: Array = arena.call(&"get_visible_portal_header_sides")
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_kt = arena.player_node
	var wk_sand_cleared_ok: bool = (arena.call(&"get_ambient_sandstorm_states") as Dictionary).is_empty() and absf(float(arena.call(&"get_environment_speed_multiplier")) - 1.0) < 0.001 and (not (wk_badge is Control and bool((wk_badge as Control).visible)))
	var wk_ret_ok: bool = wk_l_vis.size() == 1 and str(wk_l_vis[0]) == "left" and str(arena.get("current_map_id")) == "kaisa_town" and absf(p_kt.position.x - 4420.0) < 2.0 and absf(p_kt.position.y - 889.0) < 2.0 and bool(arena.get("player_facing_left")) and wk_sand_cleared_ok
	_check(wk_enter_ok and wk_fx_ok and wk_b4_jump_ok and wk_wall_block_ok and absf(wk_b1_roof_y - 684.0) < 4.0 and absf(wk_b3_roof_y - 648.0) < 4.0 and absf(wk_b4_roof_y - 795.0) < 4.0 and absf(wk_b5_roof_y - 427.0) < 5.0 and absf(wk_pit1_y - 904.0) < 2.0 and absf(wk_pit3_y - 974.0) < 2.0 and absf(wk_beach_y - 889.0) < 1.0 and wk_los_ok and wk_srv_ok and wk_ret_ok, "9.14k: Phía tây thị trấn Kaisa Official v0.30.0 Natural Coastal Transition + Copy5 RedLine + Overcast Sky + 2xGoku Sea Reefs + 100%% Live 60FPS Palm Fires (5760x1350, enter=%s, fx+sand5pct=%s [dx=%.1f], b4Jump=%s/wallBlk=%s, roofs=%.1f/%.1f/%.1f/%.1f/pits=%.1f/%.1f/beach=%.1f, los=%s/srv=%s, 2wayReturn+clear=%s)" % [str(wk_enter_ok), str(wk_fx_ok), wk_walk_dx, str(wk_b4_jump_ok), str(wk_wall_block_ok), wk_b1_roof_y, wk_b3_roof_y, wk_b4_roof_y, wk_b5_roof_y, wk_pit1_y, wk_pit3_y, wk_beach_y, str(wk_los_ok), str(wk_srv_ok), str(wk_ret_ok)])
	# Return via left edge of Thị trấn Kaisa (-216, 889) -> arrives LIVE back at Trạm biến áp (4960, 889) facing left & tears down fire, lightning & props!
	p_kt.position = Vector2(float(arena.get("walkable_min_x")), 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var kt_l_vis: Array = arena.call(&"get_visible_portal_header_sides")
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_ps = arena.player_node
	var kt_return_ok: bool = kt_l_vis.size() == 1 and str(kt_l_vis[0]) == "left" and str(arena.get("current_map_id")) == "power_substation" and absf(p_ps.position.x - 4960.0) < 2.0 and absf(p_ps.position.y - 889.0) < 2.0 and bool(arena.get("player_facing_left")) and (arena.call(&"get_ambient_fire_states") as Dictionary).is_empty() and (arena.call(&"get_ambient_lightning_states") as Dictionary).is_empty() and (arena.call(&"get_foreground_props_states") as Array).is_empty()
	_check(kt_enter_ok and kt_no_rain_ok and kt_fire_ok and kt_lightning_ok and kt_smoke_ok and kt_boxes_ok and kt_craters_ok and kt_return_ok, "9.14h: Thị trấn Kaisa Demo v5 (4800x1350, noRain=%s, 12logicFire+3blast=%s, 6stormLightning=%s, 16smoke=%s, 10props=%d, 3closedBoxes b1=%s/b2=%s/b3=%s/unstuck=%s/noEx=%s, 3deepCraters=%s, 2wayReturn=%s)" % [str(kt_no_rain_ok), str(kt_fire_ok), str(kt_lightning_ok), str(kt_smoke_ok), kt_props_cnt, str(kt_b1_ok), str(kt_b2_ok), str(kt_b3_ok), str(kt_unstuck_ok), str(kt_no_excess_ok), str(kt_craters_ok), str(kt_return_ok)])
	# 9.14i: Regression checks for Plan A audit fixes (WorldMapRegistry LOS/walkable/min_y, sloped-beam tip escape, no phantom rocky_plateau steps/trees)
	var WmrCls = load("res://scenes/runtime/WorldMapRegistry.gd")
	var TgCls = load("res://scenes/runtime/TerrainGeometry.gd")
	WmrCls.clear_cache()
	var kt_srv_geo: Dictionary = WmrCls.load_server_map_geometry("kaisa_town")
	var ps_srv_geo: Dictionary = WmrCls.load_server_map_geometry("power_substation")
	var wmr_kt_ok: bool = absf(float(kt_srv_geo.get("min_y", 0.0)) - (-140.0)) < 0.5 and (kt_srv_geo.get("platforms", []) as Array).size() == 3 and (kt_srv_geo.get("specs", []) as Array).is_empty() and bool(WmrCls.blocks_segment_for_geometry(kt_srv_geo, Vector2(700.0, 853.0), Vector2(1560.0, 853.0))) and (not bool(WmrCls.blocks_segment_for_geometry(kt_srv_geo, Vector2(700.0, 300.0), Vector2(1560.0, 300.0))))
	var wmr_ps_ok: bool = absf(float(ps_srv_geo.get("min_y", 0.0)) - (-140.0)) < 0.5 and (ps_srv_geo.get("platforms", []) as Array).size() == 20 and (ps_srv_geo.get("specs", []) as Array).is_empty()
	# Sloped beam tip escape: on power_substation beam_tower3_arm right tip (3045, 280), pressing RIGHT MUST escape freely (> 3045)!
	var tip_esc_x: float = float(TgCls.resolve_solid_platforms_horizontal(ps_srv_geo.get("platforms", []), 3045.0, 3065.0, 280.0, 30.0, 124.0, -216.0, 5136.0))
	var tip_esc_ok: bool = tip_esc_x > 3055.0
	var no_phantom_steps_ok: bool = (arena.call(&"_get_terrain_step_edges") as Array).is_empty()
	_check(wmr_kt_ok and wmr_ps_ok and tip_esc_ok and no_phantom_steps_ok, "9.14i: Audit Plan A regressions (WorldMapRegistry LOS+walkable+minY kt=%s/ps=%s, slopedBeamTipEscape=%s [x=%.1f], zeroPhantomSteps=%s)" % [str(wmr_kt_ok), str(wmr_ps_ok), str(tip_esc_ok), tip_esc_x, str(no_phantom_steps_ok)])
	# 9.14j: Regression checks for Batch 2 fixes (platform-aware drops/teleports, fence obstacle jump, Tapion attack_10 60dmg finisher, modal blocking/mutual exclusion)
	var saved_ps_pos: Vector2 = p_ps.position
	p_ps.position = Vector2(246.0, 889.0)
	var ps_fence_jump_ok: bool = bool(fm.call(&"_is_ground_blocked_ahead", p_ps, 1))
	p_ps.position = saved_ps_pos
	var tap_script = load("res://scenes/TapionHeroFighter2D.gd")
	var tap_probe = tap_script.new()
	tap_probe.set("combo_step", 9)
	var tap_fin_info: Dictionary = tap_probe.call(&"pop_next_combo_attack")
	var tap_fin_roll: Dictionary = tap_probe.call(&"roll_strike_damage", bool(tap_fin_info.get("is_heavy", false)), bool(tap_fin_info.get("is_finisher", false)))
	var tap_finisher_ok: bool = str(tap_fin_info.get("clip", "")) == "attack_10" and bool(tap_fin_info.get("is_finisher", false)) and absf(float(tap_fin_roll.get("damage", 0.0)) - 60.0) < 0.1 and bool(tap_fin_roll.get("is_crit", false))
	tap_probe.free()
	arena.call(&"open_debug_modal")
	var mod_dbg_block_ok: bool = bool(arena.call(&"is_any_blocking_modal_open")) and bool(arena.call(&"is_debug_modal_open"))
	arena.call(&"open_world_map_modal")
	var mod_wm_excl_ok: bool = bool(arena.call(&"is_any_blocking_modal_open")) and bool(arena.call(&"is_world_map_modal_open")) and (not bool(arena.call(&"is_debug_modal_open")))
	arena.call(&"close_world_map_modal")
	var mod_closed_ok: bool = not bool(arena.call(&"is_any_blocking_modal_open"))
	_check(kt_batch2_phys_ok and ps_fence_jump_ok and tap_finisher_ok and mod_dbg_block_ok and mod_wm_excl_ok and mod_closed_ok, "9.14j: Audit Batch 2 regressions (kaisaDrop/SafeTele=%s [roofItemY=%.1f, wallX=%.1f], psFenceJump=%s, tapionAtk10_60=%s, modalBlock/Excl=%s/%s/%s)" % [str(kt_batch2_phys_ok), kt_item_roof_y, float(kt_tele_wall["x"]), str(ps_fence_jump_ok), str(tap_finisher_ok), str(mod_dbg_block_ok), str(mod_wm_excl_ok), str(mod_closed_ok)])

	# Return via left edge of Trạm biến áp (-216, 889) -> arrives LIVE back at Bãi rác phía tây upper catwalk (4420, 940) facing left & tears down rain/electric/smoke!
	p_ps.position = Vector2(float(arena.get("walkable_min_x")), 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_wj = arena.player_node
	var ps_teardown_ok: bool = (arena.call(&"get_ambient_rain_states") as Dictionary).is_empty() and (arena.call(&"get_ambient_electric_states") as Array).is_empty()
	var ps_return_ok: bool = str(arena.get("current_map_id")) == "west_junkyard" and absf(p_wj.position.x - 4420.0) < 2.0 and absf(p_wj.position.y - 940.0) < 2.0 and bool(arena.get("player_facing_left")) and ps_teardown_ok
	_check(ps_enter_ok and ps_walk_blocked and ps_stand_top_ok and ps_los_blocked and ps_beams_ok and ps_crater_depth_ok and ps_crater_walk_r_ok and ps_crater_walk_l_ok and ps_crater_los_ok and ps_rain_ok and ps_smoke_ok and ps_electric_ok and ps_kaisa_portal_ok and ps_return_ok, "9.14g: Trạm biến áp approved_official (5400x1900, 5 fences walkBlk=%s/top=%s/los=%s, 15 sloped beams t3=%s/walk=%s/bot=%s/kBot=%s/noEx=%s, 500x500 crater depth=%s/walkR=%s/walkL=%s/los=%s, rain=%s/14smoke=%s/10arcs=%s, KaisaPortal=%s, return=%s)" % [str(ps_walk_blocked), str(ps_stand_top_ok), str(ps_los_blocked), str(ps_t3_land_ok), str(ps_t3_walk_slope_ok), str(ps_beam_bot_block_ok), str(ps_kaisa_roof_bot_ok), str(ps_no_excess_top_ok and ps_no_excess_bot_ok and ps_beam_true_los_ok), str(ps_crater_depth_ok), str(ps_crater_walk_r_ok), str(ps_crater_walk_l_ok), str(ps_crater_los_ok), str(ps_rain_ok), str(ps_smoke_ok), str(ps_electric_ok), str(ps_kaisa_portal_ok), str(ps_return_ok)])
	var wj_ur_ok: bool = wj_ur_click_ok and ps_enter_ok and ps_return_ok
	# (2) Lower canal water edge (x=4525, y=2220) -> ONLY `edge_extra:right_canal_lower` (`Hạ lưu cống ngầm`) visible & clickable -> transitions LIVE into `lower_sewer`!
	p_wj.position = Vector2(4525.0, 2220.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var wj_lr_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var wj_lr_click_ok: bool = wj_lr_vis.size() == 1 and str(wj_lr_vis[0]) == "edge_extra:right_canal_lower" and str(wj_right_lower_spec.get("target_display_name", "")) == "Hạ lưu cống ngầm" and (not bool(arena.call(&"try_click_portal_header_at_world_pos", wj_upper_r_hdr.get_center()))) and bool(arena.call(&"try_click_portal_header_at_world_pos", wj_lower_r_hdr.get_center()))
	await process_frame
	# 9.14f: Verify Hạ lưu cống ngầm (`lower_sewer` approved_official — exact city_back_alley 3600x1350 dimensions, combat map 0 monsters, dirty underground sewer water + 20 debris + 10 smoke, 2-way return to west_junkyard canal bottom @y=2220):
	var p_ls: Node2D = arena.player_node
	var ls_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var ls_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var ls_ext_cfg: Dictionary = ((arena.get("stage_config") as Dictionary).get("map", {}) as Dictionary).get("extended_map", {})
	var ls_approved: bool = bool(ls_ext_cfg.get("approved_by_owner", false)) and str(ls_ext_cfg.get("demo_status", "")) == "approved_official"
	var ls_enter_ok: bool = str(arena.get("current_map_id")) == "lower_sewer" and ls_approved and absf(ls_w - 3600.0) < 0.5 and absf(ls_h - 1350.0) < 0.5 and (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0 and absf(p_ls.position.x - (-100.0)) < 2.0 and absf(p_ls.position.y - 889.0) < 2.0
	# Drop briefly into sewer water (y=800 -> 889) to verify splash, ripple & 7px wade sink!
	p_ls.position = Vector2(200.0, 800.0)
	p_ls.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _lsw in range(36):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	arena.call(&"step_interactive_water", 0.10)
	var ls_wm: Dictionary = arena.call(&"get_interactive_water_metrics")
	var ls_wade_sink: float = float(arena.call(&"get_water_wade_sink_px", p_ls.position.x, p_ls.position.y))
	var ls_water_ok: bool = bool(ls_wm.get("enabled", false)) and bool(ls_wm.get("river_surface_mounted", false)) and bool(ls_wm.get("ankle_rim_mounted", false)) and int(ls_wm.get("ankle_rim_z_index", 0)) >= 31 and absf(ls_wade_sink - 7.0) < 0.5 and int(ls_wm.get("active_ripple_count", 0)) >= 1
	var ls_deb0: Array = arena.call(&"get_floating_debris_states")
	arena.call(&"step_floating_debris", 1.0)
	var ls_deb1: Array = arena.call(&"get_floating_debris_states")
	var ls_debris_ok: bool = ls_deb0.size() == 20 and ls_deb1.size() == 20 and absf((ls_deb1[0]["pos"] as Vector2).x - (ls_deb0[0]["pos"] as Vector2).x) > 5.0
	var ls_smoke_ok: bool = (arena.call(&"get_ambient_smoke_states") as Array).size() == 10
	var ls_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var ls_no_right_ok: bool = ls_trans.get("right", null) == null
	# 9.14m: Verify 2-way CLICK-ONLY link between Hạ lưu cống ngầm closed iron gate (wx=2890) <-> Map #17 Thành phố Bungel (`bungel_city`, 6912x1350 = +20% west_kaisa_town):
	var ls_ents: Array = ls_trans.get("entrances", [])
	var ls_bg_spec: Dictionary = ls_ents[0] if (ls_ents.size() >= 1 and ls_ents[0] is Dictionary) else {}
	p_ls.position = Vector2(2890.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	# Walking/jumping/flying at closed iron gate MUST NOT auto-transition (strict click-only)!
	arena.call(&"step_player_movement", 0.05, 1)
	var ls_gate_no_auto: bool = str(arena.get("current_map_id")) == "lower_sewer"
	var ls_gate_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var ls_gate_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:to_bungel_city", ls_bg_spec)
	var ls_to_bg_click: bool = ls_gate_no_auto and ls_gate_vis.size() == 1 and str(ls_gate_vis[0]) == "entrance:to_bungel_city" and str(ls_bg_spec.get("target_map_id", "")) == "bungel_city" and bool(arena.call(&"try_click_portal_header_at_world_pos", ls_gate_hdr.get_center()))
	await process_frame
	var p_bg: Node2D = arena.player_node
	var bg_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var bg_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var bg_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var bg_no_edge_ok: bool = bg_trans.get("left", null) == null and bg_trans.get("right", null) == null
	var bg_climb_st0: Dictionary = arena.call(&"get_spawn_pipe_climb_state")
	var bg_enter_ok: bool = ls_to_bg_click and str(arena.get("current_map_id")) == "bungel_city" and absf(bg_w - 6912.0) < 0.5 and absf(bg_h - 1350.0) < 0.5 and bg_no_edge_ok and (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0 and absf(p_bg.position.x - (-70.0)) < 2.0 and absf(p_bg.position.y - 955.0) < 2.0 and bool(bg_climb_st0.get("active", false))
	# Step climb-pipe spawn FX to completion (0.38s) -> settles cleanly at Sprite offset 0!
	for _bgc in range(30):
		arena.call(&"_step_spawn_pipe_climb_fx", 1.0 / 60.0)
	var bg_climb_done: bool = not bool((arena.call(&"get_spawn_pipe_climb_state") as Dictionary).get("active", true))
	# Verify Tile 1 (image copy 8 RED canopy beam ONLY): walk freely underneath Building #1 at wy=955 AND stand cleanly on canopy deck wy=691!
	p_bg.position = Vector2(390.0, 955.0)
	p_bg.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _b1u in range(90):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var bg_t1_under_ok: bool = p_bg.position.x > 550.0 and absf(p_bg.position.y - 955.0) < 2.0
	p_bg.position = Vector2(880.0, 660.0)
	p_bg.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _b1t in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var bg_t1_canopy_ok: bool = absf(p_bg.position.y - 691.0) < 3.0
	# Verify Tile 2 (image copy 8 & 11 curved 5-part multi-convex ramp): walk straight right from ground (1460, 955) smoothly UP all 4 curved segments to crown (wy<=520) AND verify ZERO mid-air float at x=1860 (y=797.7)!
	p_bg.position = Vector2(1860.0, 770.0)
	p_bg.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _b2f in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var bg_t2_flush_ok: bool = absf(p_bg.position.y - 797.7) < 2.5
	p_bg.position = Vector2(1460.0, 955.0)
	p_bg.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	var bg_t2_min_y: float = 9999.0
	for _b2r in range(260):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
		bg_t2_min_y = minf(bg_t2_min_y, p_bg.position.y)
	var bg_t2_ramp_ok: bool = bg_t2_flush_ok and p_bg.position.x > 2150.0 and bg_t2_min_y < 520.0
	# Verify Tile 3 (shifted arcade wy=745), Tile 4 Fallen Sphere #4 deck (wy=545), Tile 6 annex (wy=647), wall block & LOS block!
	p_bg.position = Vector2(2980.0, 715.0)
	p_bg.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _b3t in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var bg_t3_top_ok: bool = absf(p_bg.position.y - 745.0) < 3.0
	p_bg.position = Vector2(3900.0, 515.0)
	p_bg.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _bgl in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var bg_sphere_top_ok: bool = absf(p_bg.position.y - 544.5) < 3.0
	p_bg.position = Vector2(5900.0, 615.0)
	p_bg.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _b6t in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var bg_t6_top_ok: bool = absf(p_bg.position.y - 647.0) < 3.0
	p_bg.position = Vector2(3540.0, 955.0)
	p_bg.set("flight_state", "ground")
	for _bgw in range(35):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var bg_wall_blk: bool = p_bg.position.x < 3640.0
	var bg_los_blk: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(3500.0, 740.0), Vector2(4300.0, 740.0))) and (not bool(arena.call(&"terrain_blocks_segment", Vector2(3500.0, 480.0), Vector2(4300.0, 480.0))))
	# Verify all 3 unobstructed wide-mouth craters recessed cleanly below wy=955 (crater1=1038 @2550, crater2=1044 @3400, crater3=1038 @5325)
	var bg_crater_ok: bool = absf(float(arena.call(&"_ground_y_at", 2550.0)) - 1038.0) < 2.0 and absf(float(arena.call(&"_ground_y_at", 3400.0)) - 1044.0) < 2.0 and absf(float(arena.call(&"_ground_y_at", 5325.0)) - 1038.0) < 2.0
	# Verify 18 continuous smoke plumes, 7 grounded props, periodic pure-visual FogWave (0 stat debuff!) AND inverse-synced WindDebris (plastic bags/papers active ONLY when fog is clear!)
	var bg_smoke_ok: bool = (arena.call(&"get_ambient_smoke_states") as Array).size() == 18
	var bg_props_ok: bool = (arena.call(&"get_foreground_props_states") as Array).size() == 7
	var bg_fog_clear: Dictionary = arena.call(&"get_ambient_fog_wave_states")
	arena.call(&"step_ambient_wind_debris", 0.5)
	var bg_wind_clear: Dictionary = arena.call(&"get_ambient_wind_debris_states")
	arena.call(&"step_ambient_fog_wave", 13.4)
	arena.call(&"step_ambient_wind_debris", 0.0)
	var bg_fog_dense: Dictionary = arena.call(&"get_ambient_fog_wave_states")
	var bg_wind_dense: Dictionary = arena.call(&"get_ambient_wind_debris_states")
	var bg_fog_ok: bool = bool(bg_fog_clear.get("enabled", false)) and str(bg_fog_clear.get("phase_name", "")) == "dust_clear" and str(bg_fog_dense.get("phase_name", "")) == "fog_dense" and float(bg_fog_dense.get("wave_strength", 0.0)) >= 0.90 and absf(float(bg_fog_dense.get("debuff_pct", -1.0))) < 0.001 and absf(float(arena.call(&"get_environment_accuracy_multiplier")) - 1.0) < 0.001 and absf(float(arena.call(&"get_environment_speed_multiplier")) - 1.0) < 0.001
	var bg_wind_inv_ok: bool = bool(bg_wind_clear.get("enabled", false)) and int(bg_wind_clear.get("item_count", 0)) == 14 and float(bg_wind_clear.get("wind_gust_factor", 0.0)) > 0.95 and int(bg_wind_clear.get("visible_count", 0)) >= 12 and float(bg_wind_dense.get("wind_gust_factor", 1.0)) < 0.01 and int(bg_wind_dense.get("visible_count", 1)) == 0
	var WmrClsBg := load("res://scenes/runtime/WorldMapRegistry.gd")
	var bg_srv_geo: Dictionary = WmrClsBg.load_server_map_geometry("bungel_city")
	var bg_srv_ok: bool = (bg_srv_geo.get("platforms", []) as Array).size() == 14
	# 2-way CLICK-ONLY return from Thành phố Bungel far-left floor sewer manhole (wx=-70, wy=955) -> back to Hạ lưu cống ngầm closed gate (2890, 889) facing left + clean fog & wind debris teardown!
	var bg_ents: Array = bg_trans.get("entrances", [])
	var bg_ret_spec: Dictionary = bg_ents[0] if (bg_ents.size() >= 1 and bg_ents[0] is Dictionary) else {}
	p_bg.position = Vector2(-70.0, 955.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	arena.call(&"step_player_movement", 0.05, -1)
	var bg_pipe_no_auto: bool = str(arena.get("current_map_id")) == "bungel_city"
	var bg_ret_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var bg_ret_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:to_lower_sewer", bg_ret_spec)
	var bg_to_ls_click: bool = bg_pipe_no_auto and bg_ret_vis.size() == 1 and str(bg_ret_vis[0]) == "entrance:to_lower_sewer" and bool(arena.call(&"try_click_portal_header_at_world_pos", bg_ret_hdr.get_center()))
	await process_frame
	p_ls = arena.player_node
	var bg_ret_ok: bool = bg_to_ls_click and str(arena.get("current_map_id")) == "lower_sewer" and absf(p_ls.position.x - 2890.0) < 2.0 and absf(p_ls.position.y - 889.0) < 2.0 and bool(arena.get("player_facing_left")) and (arena.call(&"get_ambient_fog_wave_states") as Dictionary).is_empty() and (arena.call(&"get_ambient_wind_debris_states") as Dictionary).is_empty()
	_check(bg_enter_ok and bg_climb_done and bg_t1_under_ok and bg_t1_canopy_ok and bg_t2_ramp_ok and bg_t3_top_ok and bg_sphere_top_ok and bg_t6_top_ok and bg_wall_blk and bg_los_blk and bg_crater_ok and bg_smoke_ok and bg_props_ok and bg_fog_ok and bg_wind_inv_ok and bg_srv_ok and bg_ret_ok, "9.14m: Map #17 Thành phố Bungel Official v0.32.0 (6912x1350, manhole@-70,955 clickOnly=%s/%s, T1=%s/%s, T2flush=%s/ramp=%s, T3=%s/T4=%s/T6=%s/wall=%s/los=%s/srv14=%s, 3craters=%s, 18smoke=%s/7props=%s, fog=%s, invTrash=%s)" % [str(ls_to_bg_click), str(bg_ret_ok), str(bg_t1_under_ok), str(bg_t1_canopy_ok), str(bg_t2_flush_ok), str(bg_t2_ramp_ok), str(bg_t3_top_ok), str(bg_sphere_top_ok), str(bg_t6_top_ok), str(bg_wall_blk), str(bg_los_blk), str(bg_srv_ok), str(bg_crater_ok), str(bg_smoke_ok), str(bg_props_ok), str(bg_fog_ok), str(bg_wind_inv_ok)])
	# Return via left edge of Hạ lưu cống ngầm (-216, 889) -> arrives LIVE back at Bãi rác phía tây canal bottom (4420, 2220) facing left!
	p_ls.position = Vector2(float(arena.get("walkable_min_x")), 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_wj = arena.player_node
	var ls_return_ok: bool = str(arena.get("current_map_id")) == "west_junkyard" and absf(p_wj.position.x - 4420.0) < 2.0 and absf(p_wj.position.y - 2220.0) < 2.0 and bool(arena.get("player_facing_left"))
	_check(ls_enter_ok and ls_water_ok and ls_debris_ok and ls_smoke_ok and ls_no_right_ok and ls_return_ok, "9.14f: Hạ lưu cống ngầm Demo v1 (3600x1350 exact city_back_alley size, combat map 0 monsters, sewer water wade=%s, 20 floating debris=%s, 10 smoke plumes=%s, 2-way return to west_junkyard canal @4420,2220=%s)" % [str(ls_water_ok), str(ls_debris_ok), str(ls_smoke_ok), str(ls_return_ok)])
	var wj_lr_ok: bool = wj_lr_click_ok and ls_enter_ok and ls_return_ok
	var wj_dual_right_ok: bool = wj_ur_ok and wj_lr_ok
	# Canal bottom at far-left (-216, 2220) MUST NOT trigger upper-catwalk return portal (portal_y=940)!
	p_wj.position = Vector2(float(arena.get("walkable_min_x")), 2220.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	var wj_bottom_portal_safe: bool = str(arena.get("current_map_id")) == "west_junkyard"
	# Return via upper-left concrete entry portal (-216, 940) -> arrives back at Sau lưng thành phố @wx=3115 & tears down floating debris!
	p_wj.position = Vector2(float(arena.get("walkable_min_x")), 940.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_alley = arena.player_node
	var wj_return_ok: bool = str(arena.get("current_map_id")) == "city_back_alley" and absf(p_alley.position.x - 3115.0) < 2.0 and (arena.call(&"get_floating_debris_states") as Array).is_empty()
	_check(wj_enter_ok and wj_upper_hold_ok and wj_solid_4way_ok and wj_water_ok and wj_cam_vertical_ok and wj_debris_ok and wj_smoke_ok and wj_dual_right_ok and wj_bottom_portal_safe and wj_return_ok, "9.14e: Bãi rác phía tây approved_official (4800x2700, 16 SOLID 4-way platforms jumpUp=%s/flyUp=%s/flyDn=%s/side=%s/los=%s/edgeDrop=%s, pure 5-piece flush=%s, dirty canal wade=%s, dual right portals upper=%s/lower=%s, return=%s)" % [str(wj_jump_up_blocked), str(wj_fly_up_blocked), str(wj_fly_down_landed), str(wj_side_blocked), str(wj_los_blocked), str(wj_edge_drop_ok), str(wj_atlas_v2_ok), str(wj_water_ok), str(wj_ur_ok), str(wj_lr_ok), str(wj_return_ok)])

	# Left edge of Sau lưng thành phố returns LIVE to Trung tâm phía tây @x=4440 facing left & tears down AmbientSmokeLayer!
	p_alley.position = Vector2(float(arena.get("walkable_min_x")), 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_ccc = arena.player_node
	var alley_smoke_torn_down: bool = (arena.call(&"get_ambient_smoke_states") as Array).is_empty()
	var alley_return_ok: bool = str(arena.get("current_map_id")) == "capsule_city_center" and absf(p_ccc.position.x - 4440.0) < 2.0 and absf(p_ccc.position.y - 889.0) < 2.0 and alley_smoke_torn_down
	_check(alley_enter_ok and alley_smoke_ok and alley_right_gate_ok and alley_return_ok, "9.14d: Sau lưng thành phố v2 (3600x1350 bright->dark left ext, combat map 0 monsters, 14 animated sewer smoke plumes=%s, mid-map click-only gate Bãi rác phía tây @wx=3115=%s, clean return & teardown=%s)" % [str(alley_smoke_ok), str(alley_right_gate_ok), str(alley_return_ok)])
	var ccc_right_pending_ok: bool = alley_enter_ok and alley_return_ok
	p_ccc.position = Vector2(2870.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var ccc_ent_vis: Array = arena.call(&"get_visible_portal_header_sides")
	# Owner rule (2026-12-04/05): Unregistered player MUST be blocked from entering budokai_lobby via gate portal!
	var bt_gate = arena.get("budokai_tournament")
	var unreg_click_res: bool = bool(arena.call(&"try_click_portal_header_at_world_pos", ccc_arena_hdr.get_center()))
	var unreg_blocked_ok: bool = (not unreg_click_res) and str(arena.get("current_map_id")) == "capsule_city_center"
	# Verify Registration Booth NPC (`npc_ghi_danh` 6f @z=-16 behind counter overlay @z=-15) & interactive header @wx=3388!
	var ccc_booth_st: Dictionary = arena.call(&"get_vip_booth_states")
	var ccc_booth_npcs: Array = ccc_booth_st.get("npcs", [])
	var ccc_npc_mounted_ok: bool = bool(ccc_booth_st.get("active", false)) and int(ccc_booth_st.get("npc_count", 0)) == 1 and bool(ccc_booth_st.get("has_glass_overlay", false)) and int(ccc_booth_st.get("glass_z_index", -99)) == -15 and ccc_booth_npcs.size() == 1 and str((ccc_booth_npcs[0] as Dictionary).get("id", "")) == "npc_ghi_danh" and int((ccc_booth_npcs[0] as Dictionary).get("frame_count", 0)) == 6 and bool((ccc_booth_npcs[0] as Dictionary).get("playing", false))
	var ccc_reg_spec: Dictionary = ccc_ents[1] if ccc_ents.size() >= 2 else {}
	var ccc_reg_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:budokai_registration_npc", ccc_reg_spec)
	p_ccc.position = Vector2(3388.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var ccc_reg_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var ccc_reg_click: bool = ccc_reg_vis.size() == 1 and str(ccc_reg_vis[0]) == "entrance:budokai_registration_npc" and bool(arena.call(&"try_click_portal_header_at_world_pos", ccc_reg_hdr.get_center())) and bool(bt_gate.call(&"is_registration_modal_open"))
	# Register through the Registration Booth NPC flow -> close modal -> walk back to gate @wx=2870 & enter budokai_lobby!
	bt_gate.call(&"register_for_tournament")
	bt_gate.call(&"close_registration_modal")
	p_ccc.position = Vector2(2870.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var ccc_ent_click_ok: bool = ccc_ent_vis.size() == 1 and str(ccc_ent_vis[0]) == "entrance:budokai_arena_entrance" and unreg_blocked_ok and ccc_npc_mounted_ok and ccc_reg_click and bool(arena.call(&"try_click_portal_header_at_world_pos", ccc_arena_hdr.get_center()))
	await process_frame
	_check(ccc_hdr_centered and ccc_far_hidden and ccc_ent_horiz_safe and ccc_ent_jump_safe and ccc_ent_click_ok and ccc_right_pending_ok, "9.14c: Trung tâm phía tây `Đại hội võ thuật` header @wx=2870 (ok=%s), Registration NPC booth mounted 6f (%s) & clickable header/modal @wx=3388 (%s), BLOCKS unregistered entry (%s), enters budokai_lobby after registering; right pending notice OK" % [str(ccc_hdr_centered), str(ccc_npc_mounted_ok), str(ccc_reg_click), str(unreg_blocked_ok)])

	# 9.15a: Verify Budokai Registration Lobby v4 (`budokai_lobby`: 2400x1350 zero-stitch seamless, flat wy=968 per Owner black line, Peaceful Zone 0 monsters, CENTER spawn x=1192, NO manual arena walk-in portal, 3 click-only entrances: center exit + Bracket Kiosk + Live TV)!
	var p_bl: Node2D = arena.player_node
	var bl_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var bl_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var bl_flat_ok: bool = true
	for bl_x in [40.0, 480.0, 1192.0, 1800.0, 2360.0]:
		if absf(float(arena.call(&"_ground_y_at", bl_x)) - 968.0) > 0.2:
			bl_flat_ok = false
	var bl_peaceful_ok: bool = bool(arena.call(&"is_peaceful_zone_active")) and (fm.get("slots") as Array).size() == 0 and (not bool(arena.get("pk_tan_sat_enabled")))
	var bl_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var bl_ents: Array = bl_trans.get("entrances", [])
	var bl_has_manual_arena := false
	for be_v in bl_ents:
		if be_v is Dictionary and str((be_v as Dictionary).get("target_map_id", "")) == "budokai_arena":
			bl_has_manual_arena = true
	var bl_only_exit_ok: bool = bl_trans.get("left", null) == null and bl_trans.get("right", null) == null and bl_ents.size() == 3 and str((bl_ents[0] as Dictionary).get("id", "")) == "capsule_city_center_exit" and (not bl_has_manual_arena)
	_check(str(arena.get("current_map_id")) == "budokai_lobby" and absf(bl_w - 2400.0) < 0.5 and absf(bl_h - 1350.0) < 0.5 and absf(p_bl.position.x - 1192.0) < 2.0 and absf(p_bl.position.y - 968.0) < 2.0 and bl_flat_ok and bl_peaceful_ok and bl_only_exit_ok, "9.15a: Budokai Lobby v4 entered at CENTER spawn x=1192 (2400x1350 zero-stitch, flat wy=968, peaceful 0 monsters, 3 click-only entrances: exit+kiosk+TV, 0 manual arena portal)")

	# 9.15b: Budokai Tournament Lobby 10s Check-in Flow:
	#   (1) Opponent absent 10s -> walkover_win!
	#   (2) Self absent outside lobby 10s -> disqualified_absent!
	#   (3) Both present in budokai_lobby -> AUTO transition to budokai_arena (10s ready countdown, peaceful locked)!
	var bt = arena.get("budokai_tournament")
	bt.call(&"start_checkin_window", false, true, "Đối thủ vắng")
	for _t_ab in range(105):
		arena.call(&"step_budokai_tournament", 0.1)
	var st_walkover: Dictionary = arena.call(&"get_budokai_tournament_state")
	var walkover_ok: bool = str(st_walkover.get("last_result_code", "")) == "walkover_win" and str(arena.get("current_map_id")) == "budokai_lobby"
	# Test self absent 10s outside lobby:
	bt.call(&"start_solo_self_absent_test")
	await process_frame
	for _t_self in range(105):
		arena.call(&"step_budokai_tournament", 0.1)
	var st_dq: Dictionary = arena.call(&"get_budokai_tournament_state")
	var dq_ok: bool = str(st_dq.get("last_result_code", "")) == "disqualified_absent" and str(arena.get("current_map_id")) == "capsule_city_center"
	# Return to lobby and auto-match both present -> automatically enters budokai_arena!
	arena.call(&"switch_map", "budokai_lobby", 1192.0, false, true)
	await process_frame
	bt.call(&"start_checkin_window", true, true, "Đối thủ Đại hội")
	await process_frame
	var st_cd: Dictionary = arena.call(&"get_budokai_tournament_state")
	var auto_enter_ok: bool = str(arena.get("current_map_id")) == "budokai_arena" and str(st_cd.get("phase", "")) == "arena_countdown_10s" and absf(float(st_cd.get("timer_s", 0.0)) - 10.0) < 0.2
	_check(walkover_ok and dq_ok and auto_enter_ok, "9.15b: Budokai 10s lobby check-in: opp absent->walkover_win (%s), self absent->DQ (%s), both present->auto-enter budokai_arena countdown_10s (%s)" % [str(walkover_ok), str(dq_ok), str(auto_enter_ok)])

	# 9.15c: Verify Budokai Arena v3:
	#   - Open VIP Balcony (glassless railing at z=-15) with 2 live 6-frame NPCs (`npc_satan` & `npc_blv` at z=-16)!
	#   - 100% real-backdrop stair-safe uniform AmbientCrowdLayer (>=120 groups, 30 cheer FX, 0 stair/struct overlap)!
	#   - Peaceful during 10s countdown (combat locked, leave button locked) -> unlocks fighting after 10s -> defeat auto-returns to budokai_lobby!
	var p_ba: Node2D = arena.player_node
	var ba_fixed: bool = bool(arena.get("_fixed_single_view_map"))
	var vip_st: Dictionary = arena.call(&"get_vip_booth_states")
	var vip_npcs: Array = vip_st.get("npcs", [])
	var blv_sf := ResourceLoader.load("res://assets/maps/budokai_arena/npcs/npc_blv/npc_blv.tres") as SpriteFrames
	var blv_200ms_ok: bool = blv_sf != null and blv_sf.get_frame_count(&"idle") == 12 and absf(blv_sf.get_frame_duration(&"idle", 0) - 12.0) < 0.01
	var vip_ok: bool = bool(vip_st.get("active", false)) and int(vip_st.get("npc_count", 0)) == 2 and bool(vip_st.get("has_glass_overlay", false)) and int(vip_st.get("glass_z_index", -99)) == -15 and vip_npcs.size() == 2 and int((vip_npcs[0] as Dictionary).get("frame_count", 0)) == 7 and int((vip_npcs[1] as Dictionary).get("frame_count", 0)) == 12 and blv_200ms_ok and bool((vip_npcs[0] as Dictionary).get("playing", false)) and bool((vip_npcs[1] as Dictionary).get("playing", false))
	var rpg_tactile_ok: bool = arena.get("summon_button") != null and bool((arena.get("summon_button") as Node).get_meta(&"rpg_tactile_bound", false))
	var crowd0: Dictionary = arena.call(&"get_ambient_crowd_states")
	arena.call(&"step_ambient_crowd", 0.55)
	var crowd1: Dictionary = arena.call(&"get_ambient_crowd_states")
	var crowd_cfg: Dictionary = ((arena.get("stage_config") as Dictionary).get("map", {}) as Dictionary).get("ambient_crowd", {})
	var ba_crowd_ok: bool = int(crowd0.get("group_count", 0)) >= 120 and int(crowd0.get("cheer_fx_count", 0)) == 30 and int(crowd1.get("cheering_group_count", 0)) > 0 and int(crowd_cfg.get("stair_overlap_px", -1)) == 0 and int(crowd_cfg.get("struct_overlap_px", -1)) == 0
	# Halfway through 10s countdown (5s): MUST remain peaceful and block leaving!
	for _t_cd1 in range(50):
		arena.call(&"step_budokai_tournament", 0.1)
	var cd_still_peaceful: bool = bool(arena.call(&"is_peaceful_zone_active")) and (not bool(bt.call(&"request_leave_arena_to_lobby")))
	# Finish remaining 5.2s of countdown -> combat unlocks!
	for _t_cd2 in range(52):
		arena.call(&"step_budokai_tournament", 0.1)
	var st_fight: Dictionary = arena.call(&"get_budokai_tournament_state")
	var fight_unlocked_ok: bool = str(st_fight.get("phase", "")) == "fighting" and (not bool(arena.call(&"is_peaceful_zone_active"))) and bool(fm.get("pk_special_mode_override"))
	_check(ba_fixed and vip_ok and rpg_tactile_ok and ba_crowd_ok and cd_still_peaceful and fight_unlocked_ok, "9.15c: Budokai Arena v5 open VIP rail+2 NPCs 1px 7f-Satan/12f-BLV@200ms (%s), RPG tactile buttons (%s), 14-bay real crowd %dg/30fx 0-bleed (%s), peaceful during 10s countdown (%s) -> unlocks combat at 0s (%s)" % [str(vip_ok), str(rpg_tactile_ok), int(crowd0.get("group_count", 0)), str(ba_crowd_ok), str(cd_still_peaceful), str(fight_unlocked_ok)])

	# 9.15d: Exact 8-knot perspective trapezoid ring collider matching Owner `image copy 7.png` green outline:
	#   - Outer floor=954, solid vertical red curbs (498->514 / 1886->1902, dy=32, slope=2.0), diagonal rim (514@922->698@856 & 1702@856->1886@922), flat ring=856 [698..1702]!
	#   - Walking horizontally into left OR right red ring wall MUST stop cleanly OUTSIDE x=498 / x=1902 (0px clipping into x=509/1891 red slab!)
	#   - Standing at x=1867 MUST follow the right diagonal rim (~915.2) instead of floating in mid-air at 856!
	#   - Single-tap Hero jump climbs over the solid red curb onto the ring rim and walks smoothly up onto y=856; low LOS blocked!
	#   - Defeat auto-returns to budokai_lobby @x=1192, y=968 (tearing down crowd & VIP booth)!
	var ba_outer_l: float = float(arena.call(&"_ground_y_at", 300.0))
	var ba_ring_c: float = float(arena.call(&"_ground_y_at", 1200.0))
	var ba_ring_edge_1867: float = float(arena.call(&"_ground_y_at", 1867.0))
	var ba_outer_r: float = float(arena.call(&"_ground_y_at", 2100.0))
	var ba_profile_ok: bool = absf(ba_outer_l - 954.0) < 0.5 and absf(ba_ring_c - 856.0) < 0.5 and absf(ba_outer_r - 954.0) < 0.5 and ba_ring_edge_1867 > 910.0 and ba_ring_edge_1867 < 922.0
	# Test walking right from left outer floor is BLOCKED cleanly outside left red ring wall (x < 498 -> boot/fist < 509):
	p_ba.position = Vector2(400.0, 954.0)
	arena.set("player_vy", 0.0)
	for _wl in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var blocked_left_wall: bool = p_ba.position.x < 498.0 and absf(p_ba.position.y - 954.0) < 2.0
	# Test walking left from right outer floor is BLOCKED cleanly outside right red ring wall (x > 1902 -> boot/fist > 1891):
	p_ba.position = Vector2(2000.0, 954.0)
	arena.set("player_vy", 0.0)
	for _wr in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var blocked_right_wall: bool = p_ba.position.x > 1902.0 and absf(p_ba.position.y - 954.0) < 2.0
	# Test single jump from left base clears solid red curb onto diagonal rim & walks cleanly onto raised ring y=856:
	p_ba.position = Vector2(473.0, 954.0)
	arena.set("player_vy", 0.0)
	arena.call(&"step_player_movement", 1.0 / 60.0, 1, 0, true)
	for _jm in range(90):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var jump_climb_ok: bool = p_ba.position.x >= 698.0 and absf(p_ba.position.y - 856.0) < 2.5
	# Test low projectile LOS blocked across both solid red curb (y=936) and diagonal ring body (y=900):
	var wall_los_blocked: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(440.0, 936.0), Vector2(600.0, 936.0))) and bool(arena.call(&"terrain_blocks_segment", Vector2(440.0, 900.0), Vector2(750.0, 900.0)))
	# Trigger defeat -> re-locks Peaceful immediately & auto-returns to budokai_lobby @x=1192, y=968 after 2.2s with registered=false!
	bt.call(&"trigger_player_forfeit_loss")
	var loss_relocked_peaceful: bool = bool(arena.call(&"is_peaceful_zone_active"))
	for _t_ret in range(26):
		arena.call(&"step_budokai_tournament", 0.1)
	await process_frame
	p_bl = arena.player_node
	var layers_torn_down: bool = (arena.call(&"get_ambient_crowd_states") as Dictionary).is_empty() and (arena.call(&"get_vip_booth_states") as Dictionary).is_empty()
	var defeat_return_ok: bool = str(arena.get("current_map_id")) == "budokai_lobby" and absf(p_bl.position.x - 1192.0) < 2.0 and absf(p_bl.position.y - 968.0) < 2.0 and layers_torn_down and (not bool(bt.get("registered")))
	# Owner rule (2026-12-05): Victory MUST ALSO auto-return to budokai_lobby @x=1192, y=968 while KEEPING registered=true (awaiting next match)!
	bt.call(&"start_checkin_window", true, true, "Đối thủ Vòng 2")
	await process_frame
	for _t_vcd in range(102):
		arena.call(&"step_budokai_tournament", 0.1)
	bt.call(&"trigger_player_demo_victory")
	var win_relocked_peaceful: bool = bool(arena.call(&"is_peaceful_zone_active"))
	for _t_wret in range(26):
		arena.call(&"step_budokai_tournament", 0.1)
	await process_frame
	p_bl = arena.player_node
	var victory_return_ok: bool = win_relocked_peaceful and str(arena.get("current_map_id")) == "budokai_lobby" and absf(p_bl.position.x - 1192.0) < 2.0 and absf(p_bl.position.y - 968.0) < 2.0 and bool(bt.get("registered")) and str(bt.get("phase")) == "registered_waiting"
	_check(ba_profile_ok and blocked_left_wall and blocked_right_wall and jump_climb_ok and wall_los_blocked and loss_relocked_peaceful and defeat_return_ok and victory_return_ok, "9.15d: 8-knot trapezoid ring (outer=954, rim 514..698/1702..1886, ring=856, y@1867=%.1f) blocks walk (L=%s R=%s) & LOS (%s), jump climbs onto 856 (%s), KO auto-returns unregistered (%s), VICTORY auto-returns registered_waiting (%s)" % [ba_ring_edge_1867, str(blocked_left_wall), str(blocked_right_wall), str(wall_los_blocked), str(jump_climb_ok), str(defeat_return_ok), str(victory_return_ok)])

	# 9.15e: Interactive Lobby Bracket Kiosk (`image copy 4.png`) + Live TV (`image copy 5.png`) -> Special Spectator Balconies (`image copy 6.png`, 10+10=20/zone, Walk-only, Peaceful)!
	var bl_kiosk_spec: Dictionary = bl_ents[1] if bl_ents.size() >= 2 else {}
	var bl_tv_spec: Dictionary = bl_ents[2] if bl_ents.size() >= 3 else {}
	var bl_kiosk_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:budokai_bracket_kiosk", bl_kiosk_spec)
	var bl_tv_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:budokai_live_tv", bl_tv_spec)
	p_bl.position = Vector2(430.0, 968.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var kiosk_clicked: bool = bool(arena.call(&"try_click_portal_header_at_world_pos", bl_kiosk_hdr.get_center()))
	var bracket_open_ok: bool = kiosk_clicked and bool(bt.call(&"is_bracket_modal_open"))
	var bsnap: Dictionary = bt.call(&"get_bracket_snapshot")
	var qf0_st: String = str(((bsnap.get("quarterfinals", []) as Array)[0] as Dictionary).get("status", "")) if (bsnap.get("quarterfinals", []) as Array).size() > 0 else ""
	var bracket_live_ok: bool = qf0_st == "completed"
	bt.call(&"close_bracket_modal")
	# Walk to Live TV (wx=1950) & click header -> enters budokai_arena in Spectator Mode on Left Balcony (walk-only, Peaceful, z=-16, scale=0.50)!
	p_bl.position = Vector2(1950.0, 968.0)
	arena.call(&"_update_map_transition_header")
	var tv_clicked: bool = bool(arena.call(&"try_click_portal_header_at_world_pos", bl_tv_hdr.get_center()))
	await process_frame
	var p_sp: Node2D = arena.player_node
	var sp_st: Dictionary = arena.call(&"get_budokai_tournament_state")
	var sp_exp_y0: float = float(bt.call(&"get_spectator_floor_y_at", p_sp.position.x))
	var sp_entered_ok: bool = tv_clicked and str(arena.get("current_map_id")) == "budokai_arena" and bool(sp_st.get("is_spectator_mode", false)) and str(sp_st.get("spectator_side", "")) == "left" and absf(p_sp.position.y - sp_exp_y0) < 0.5 and absf(absf(p_sp.scale.x) - 0.44) < 0.02 and int(p_sp.z_index) == -16 and (not bool(p_sp.z_as_relative)) and bool(arena.call(&"is_peaceful_zone_active")) and int(sp_st.get("exhibition_fighter_count", 0)) == 2
	# Walk-only verification: walking right clamps strictly <= 900, jump/fly MUST NOT lift off sloped balcony floor!
	for _sw in range(120):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1, -1, true, false, true, Vector2(1.0, -1.0))
	var sp_exp_yw: float = float(bt.call(&"get_spectator_floor_y_at", p_sp.position.x))
	var sp_walk_clamped_ok: bool = p_sp.position.x > 750.0 and p_sp.position.x <= 900.01 and absf(p_sp.position.y - sp_exp_yw) < 0.5
	# Switch to Right Balcony [1500..1882] & verify clamp + leave back to Lobby!
	bt.call(&"switch_spectator_balcony_side")
	var sp_st_r: Dictionary = arena.call(&"get_budokai_tournament_state")
	var sp_exp_yr: float = float(bt.call(&"get_spectator_floor_y_at", p_sp.position.x))
	var sp_right_ok: bool = str(sp_st_r.get("spectator_side", "")) == "right" and p_sp.position.x >= 1500.0 and p_sp.position.x <= 1882.0 and absf(p_sp.position.y - sp_exp_yr) < 0.5
	var sp_left_lobby_ok: bool = bool(bt.call(&"leave_spectator_mode"))
	await process_frame
	p_bl = arena.player_node
	var sp_restored_ok: bool = sp_left_lobby_ok and str(arena.get("current_map_id")) == "budokai_lobby" and (not bool(bt.get("is_spectator_mode"))) and bool(p_bl.z_as_relative) and absf(p_bl.position.y - 968.0) < 2.0
	# Click center exit door @wx=1192 to return to Trung tâm phía tây @wx=2870!
	var bl_exit_spec: Dictionary = bl_ents[0] if bl_ents.size() >= 1 else {}
	var bl_exit_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:capsule_city_center_exit", bl_exit_spec)
	p_bl.position = Vector2(1192.0, 968.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var lobby_exit_click: bool = bool(arena.call(&"try_click_portal_header_at_world_pos", bl_exit_hdr.get_center()))
	# 9.15f: Verify Canonical `[PIPE-UI]` Parchment & Timber UI Kit (`image copy 11`), 15-icon System Menu (`image copy 12`),
	# 26 Skill Icons (`image copy 13`), Ultra-Minimal HUD, Map & Debuging Modals, Cutout Header Avatar, and 1/6 Floating Analog!
	var expected_menu_labels: Array[String] = [
		"Balo", "Thông tin nhân vật", "Kỹ năng", "Sự Kiện", "Điểm danh",
		"BXH", "Bang hội", "Cài đặt", "Cửa hàng", "Quản lý nhân vật",
		"Chợ", "Đấu giá", "Bộ sưu tập", "Map", "Debuging",
	]
	var open_menu_btn = arena.get("open_menu_button")
	var menu_btn_ok: bool = open_menu_btn != null and (open_menu_btn as Control).visible and bool((open_menu_btn as Node).get_meta(&"rpg_tactile_bound", false))
	# Ultra-minimal main gameplay HUD: clutter test/mod buttons MUST be hidden off the main screen!
	var clutter_hidden_ok: bool = true
	for cl_key in ["hud_label", "logout_button", "zone_selector", "hero_selector", "hero_avatar_panel", "pk_toggle_button", "map_switch_button", "map_selector", "infinite_mana_button", "immortal_button", "boss_spawn_button", "summon_button", "item_toggle_button", "pad_settings_button", "toggle_ui_button"]:
		var cn = arena.get(cl_key)
		if cn != null and (cn as Control).visible:
			clutter_hidden_ok = false
			break
	var menu_opened: bool = bool(arena.call(&"toggle_main_menu")) and bool(arena.call(&"is_main_menu_open"))
	var menu_entries: Array = arena.call(&"get_main_menu_entries")
	var menu_order_ok: bool = menu_entries.size() == expected_menu_labels.size()
	if menu_order_ok:
		for mi in range(expected_menu_labels.size()):
			if str((menu_entries[mi] as Dictionary).get("label", "")) != expected_menu_labels[mi]:
				menu_order_ok = false
				break
	var mm_node: Node = arena.get("main_menu_modal") as Node
	var cutout_av: TextureRect = mm_node.find_child("HeaderHeroCutoutAvatar", true, false) as TextureRect if mm_node != null else null
	var cutout_av_ok: bool = cutout_av != null and cutout_av.texture != null
	var sel_auc: Dictionary = arena.call(&"select_main_menu_entry", "auction")
	var sel_dbg: Dictionary = arena.call(&"select_main_menu_entry", "debugging")
	var sel_map: Dictionary = arena.call(&"select_main_menu_entry", "map")
	var menu_select_ok: bool = str(sel_auc.get("label", "")) == "Đấu giá" and str(sel_dbg.get("label", "")) == "Debuging" and str(sel_map.get("label", "")) == "Map"
	arena.call(&"open_debug_modal")
	var dbg_open_ok: bool = bool(arena.call(&"is_debug_modal_open")) and not bool(arena.call(&"is_main_menu_open"))
	# Verify non-softlock HUD hide (Open Menu stays clickable/visible translucent even when hud_ui_hidden=true!)
	arena.call(&"set_hud_ui_hidden", true)
	var no_softlock_ok: bool = (open_menu_btn as Control).visible and (open_menu_btn as Control).modulate.a < 0.5
	arena.call(&"set_hud_ui_hidden", false)
	var hud_restore_ok: bool = (open_menu_btn as Control).visible and (open_menu_btn as Control).modulate.a > 0.95
	arena.call(&"open_world_map_modal")
	var map_open_ok: bool = bool(arena.call(&"is_world_map_modal_open")) and not bool(arena.call(&"is_debug_modal_open"))
	# Verify open_main_menu automatically closes overlapping sub-modals
	arena.call(&"open_main_menu")
	var modal_excl_ok: bool = bool(arena.call(&"is_main_menu_open")) and not bool(arena.call(&"is_world_map_modal_open"))
	arena.call(&"close_main_menu")
	var menu_closed_ok: bool = (not bool(arena.call(&"is_main_menu_open"))) and (not bool(arena.call(&"is_debug_modal_open"))) and (not bool(arena.call(&"is_world_map_modal_open"))) and no_softlock_ok and hud_restore_ok and modal_excl_ok
	# Verify all 3 Concept Asset packs load cleanly via RpgUiKit
	var ui_kit_cls = load("res://scenes/runtime/RpgUiKit.gd")
	var kit_ok: bool = ui_kit_cls.get_ui_texture("panel_parchment") != null and ui_kit_cls.get_ui_texture("panel_wood") != null and ui_kit_cls.get_ui_texture("scroll_map") != null and ui_kit_cls.get_ui_texture("btn_close") != null and ui_kit_cls.get_ui_texture("wax_seal") != null
	var sys_ic_ok: bool = ui_kit_cls.get_system_icon("bag") != null and ui_kit_cls.get_system_icon("map") != null and ui_kit_cls.get_system_icon("debugging") != null and ui_kit_cls.get_system_icon("open_menu") != null
	var sk_ic_ok: bool = ui_kit_cls.get_skill_icon("songoku", "kamehameha") != null and ui_kit_cls.get_skill_icon("songoku", "genki") != null and ui_kit_cls.get_skill_icon("tapion", "kentaima") != null and ui_kit_cls.get_skill_icon("tapion", "antamina") != null and ui_kit_cls.get_skill_icon("", "auto_battle") != null
	# Verify 1/6 Bottom-Left Dynamic Floating Analog Touch Zone & Follow-Hand behavior (works in both headless & windowed)
	var mp = arena.get("mobile_pad")
	var mp_temp: Control = null
	if mp == null:
		var mp_cls = load("res://scenes/runtime/MobileActionPad.gd")
		mp_temp = mp_cls.new() as Control
		arena.get_node("HUDLayer").add_child(mp_temp)
		await process_frame
		mp = mp_temp
	var analog_ok: bool = false
	if mp != null:
		var zone_r: Rect2 = mp.call(&"get_analog_touch_zone_rect")
		var vp_sz: Vector2 = arena.get_viewport_rect().size
		var zone_geom_ok: bool = absf(zone_r.position.x) < 2.0 and absf(zone_r.position.y - vp_sz.y * 0.5) < 4.0 and absf(zone_r.size.x - vp_sz.x / 3.0) < 6.0 and absf(zone_r.size.y - vp_sz.y * 0.5) < 6.0
		var touch_local := Vector2(zone_r.size.x * 0.65, zone_r.size.y * 0.40)
		mp.call(&"_begin_analog_touch_at_local", touch_local)
		var snapped_ok: bool = bool(mp.call(&"is_analog_floating_active")) and (mp.call(&"get_analog_center_screen") as Vector2).distance_to(zone_r.position + touch_local) < 24.0
		mp.call(&"_update_analog_from_local", touch_local + Vector2(56.0, -34.0))
		var drag_vec_ok: bool = int(mp.get("analog_dir_x")) == 1 and int(mp.get("analog_dir_y")) == -1 and (mp.get("analog_vector") as Vector2).length() > 0.7
		mp.call(&"_reset_analog")
		var reset_ok: bool = (not bool(mp.call(&"is_analog_floating_active"))) and int(mp.get("analog_dir_x")) == 0 and (mp.get("analog_vector") as Vector2).length() < 0.01
		analog_ok = zone_geom_ok and snapped_ok and drag_vec_ok and reset_ok
	if mp_temp != null:
		mp_temp.queue_free()
	# Also confirm npc_ghi_danh 6-frame continuous writing loop has uniform 11-tick (~183ms) loop timing
	var ghi_sf_chk := ResourceLoader.load("res://assets/maps/capsule_city_center/npcs/npc_ghi_danh/npc_ghi_danh.tres") as SpriteFrames
	var ghi_loop_ok: bool = ghi_sf_chk != null and ghi_sf_chk.get_frame_count(&"idle") == 6 and absf(ghi_sf_chk.get_frame_duration(&"idle", 5) - 11.0) < 0.05
	_check(menu_btn_ok and clutter_hidden_ok and menu_opened and menu_order_ok and cutout_av_ok and menu_select_ok and dbg_open_ok and map_open_ok and menu_closed_ok and kit_ok and sys_ic_ok and sk_ic_ok and analog_ok and ghi_loop_ok, "9.15f: [PIPE-UI] Ultra-Minimal HUD (%s) + 15-icon Menu (%s) + Cutout Header Avatar (%s) + Debug/Map Modals (%s/%s) + Concept Assets (11=%s,12=%s,13=%s) + 1/6 Floating Analog (%s) + GhiDanh 6f Writing Loop (%s)" % [str(clutter_hidden_ok), str(menu_order_ok), str(cutout_av_ok), str(dbg_open_ok), str(map_open_ok), str(kit_ok), str(sys_ic_ok), str(sk_ic_ok), str(analog_ok), str(ghi_loop_ok)])
	await process_frame
	p_ccc = arena.player_node
	var lobby_to_ccc_ok: bool = str(arena.get("current_map_id")) == "capsule_city_center" and absf(p_ccc.position.x - 2870.0) < 2.0 and (not bool(bt.get("registered")))
	_check(bracket_open_ok and bracket_live_ok and sp_entered_ok and sp_walk_clamped_ok and sp_right_ok and sp_restored_ok and lobby_exit_click and lobby_to_ccc_ok, "9.15e: Lobby Bracket Kiosk modal live (%s/%s) + Live TV Spectator Balconies (L=%s walk-only=%s R=%s restore=%s) + Lobby exit to West Center (%s)" % [str(bracket_open_ok), str(bracket_live_ok), str(sp_entered_ok), str(sp_walk_clamped_ok), str(sp_right_ok), str(sp_restored_ok), str(lobby_to_ccc_ok)])

	# 9.14d: Left edge of Trung tâm phía tây returns cleanly to Trung tâm thành phố Capsule @ x=6820 facing left & frees ForegroundPropsLayer!
	p_ccc.position = Vector2(float(arena.get("walkable_min_x")), 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_cc = arena.player_node
	var ccc_returned_ok: bool = str(arena.get("current_map_id")) == "capsule_city" and absf(p_cc.position.x - 6820.0) < 2.0 and bool(arena.get("player_facing_left")) and (arena.call(&"get_foreground_props_states") as Array).is_empty()
	_check(ccc_returned_ok, "9.14d: Left edge of Trung tâm phía tây returned to Trung tâm thành phố Capsule @x=6820 facing left & tore down ForegroundPropsLayer cleanly")

	# Return near center entrance (x=3312): header visible below curb, horizontal walk AND jump/UP MUST NOT hijack, clicking visible header returns to city_outskirts @ x=1516!
	p_cc.position = Vector2(3312.0, 889.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var cc_ent_horiz_safe: bool = str(arena.get("current_map_id")) == "capsule_city"
	arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1, true, false, false, Vector2(0.0, -1.0))
	await process_frame
	var cc_ent_jump_safe: bool = str(arena.get("current_map_id")) == "capsule_city"
	p_cc.position = Vector2(3312.0, 889.0)
	arena.call(&"_update_map_transition_header")
	var cc_ret_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var cc_ret_click: bool = cc_ret_vis.size() == 1 and str(cc_ret_vis[0]) == "entrance:outskirts_return_map4" and bool(arena.call(&"try_click_portal_header_at_world_pos", cc_ret_hdr.get_center()))
	await process_frame
	p_co = arena.player_node
	var returned_to_outskirts: bool = str(arena.get("current_map_id")) == "city_outskirts" and absf(p_co.position.x - 1516.0) < 2.0 and (not bool(arena.call(&"is_peaceful_zone_active")))
	_check(cc_hdr_below and cc_far_hidden and cc_left_pending_ok and cc_ent_horiz_safe and cc_ent_jump_safe and cc_ret_click and returned_to_outskirts, "9.13d: Capsule City below-floor frosted header (1A, y=%.1f) hides >20px, ignores horiz/jump touch, returns to Ngoại ô thành phố @x=1516 ONLY on click (ret=%s)" % [cc_ret_hdr.position.y, str(returned_to_outskirts)])

	# (f4c) Proximity reveal (<= 20px) & strict click-only-when-visible gate across all 4 portals on Ngoại ô thành phố!
	var co_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var co_ents: Array = co_trans.get("entrances", [])
	var m5_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:city_path_map5", co_ents[0]) if co_ents.size() >= 1 else Rect2()
	var m6_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:mountain_path_map6", co_ents[1]) if co_ents.size() >= 2 else Rect2()
	var m7_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "right", co_trans.get("right", {}))
	var m4_left_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "left", co_trans.get("left", {}))
	var hdr_elev_ok: bool = (m5_hdr.end.y <= 878.0 - 400.0) and (m6_hdr.end.y <= 878.0 - 400.0) and (m7_hdr.end.y <= 878.0 - 290.0) and (m4_left_hdr.end.y <= 878.0 - 290.0) and (m5_hdr.size.x >= 285.0) and (m6_hdr.size.x >= 285.0)

	# Standing far away in center (x=2400): ALL 4 headers MUST be hidden AND clicking any of their rects MUST be blocked!
	p_co.position = Vector2(2400.0, 878.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var far_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var far_click_blocked: bool = (not bool(arena.call(&"try_click_portal_header_at_world_pos", m4_left_hdr.get_center()))) and (not bool(arena.call(&"try_click_portal_header_at_world_pos", m5_hdr.get_center()))) and (not bool(arena.call(&"try_click_portal_header_at_world_pos", m6_hdr.get_center()))) and (not bool(arena.call(&"try_click_portal_header_at_world_pos", m7_hdr.get_center()))) and str(arena.get("current_map_id")) == "city_outskirts" and float(arena.get("_wish_notice_timer_s")) <= 0.0

	# Move near Map 5 (x=1516): ONLY Map 5 header appears & clicking enters capsule_city; then switch back to city_outskirts!
	p_co.position = Vector2(1516.0, 878.0)
	arena.call(&"_update_map_transition_header")
	var m5_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var m5_m6_blocked: bool = not bool(arena.call(&"try_click_portal_header_at_world_pos", m6_hdr.get_center()))
	var m5_click_fired: bool = bool(arena.call(&"try_click_portal_header_at_world_pos", m5_hdr.get_center()))
	await process_frame
	var m5_click_ok: bool = (m5_vis.size() == 1 and str(m5_vis[0]) == "entrance:city_path_map5") and m5_m6_blocked and m5_click_fired and str(arena.get("current_map_id")) == "capsule_city"
	arena.call(&"switch_map", "city_outskirts", 3470.0, false, true)
	await process_frame
	p_co = arena.player_node
	arena.set("_map_transition_cooldown_s", 0.0)

	# Move near Map 6 Kirin trail (x=3470): horizontal walk AND jump/UP MUST NOT trigger; ONLY clicking visible Map 6 header enters LIVE `kirin_field` (Cánh đồng Kirin), then switch back to city_outskirts for Map 7 check!
	p_co.position = Vector2(3470.0, 878.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.set("_pending_portal_notice_shown", false)
	arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var m6_horiz_safe: bool = str(arena.get("current_map_id")) == "city_outskirts" and float(arena.get("_wish_notice_timer_s")) <= 0.0
	arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1, true, false, false, Vector2(0.0, -1.0))
	var m6_jump_safe: bool = str(arena.get("current_map_id")) == "city_outskirts" and float(arena.get("_wish_notice_timer_s")) <= 0.0
	p_co.position = Vector2(3470.0, 878.0)
	arena.call(&"_update_map_transition_header")
	var t_co_m6: Dictionary = arena.call(&"get_map_transition_state")
	var m6_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var m6_click_fired: bool = (m6_vis.size() == 1 and str(m6_vis[0]) == "entrance:mountain_path_map6") and bool(arena.call(&"try_click_portal_header_at_world_pos", m6_hdr.get_center()))
	await process_frame
	var m6_click_ok: bool = m6_click_fired and str(arena.get("current_map_id")) == "kirin_field"
	arena.call(&"switch_map", "city_outskirts", 4480.0, false, true)
	await process_frame
	p_co = arena.player_node
	arena.set("_map_transition_cooldown_s", 0.0)

	# Approach right Map 7 edge within <= 20px (x=4505): ONLY Map 7 header appears & click succeeds!
	p_co.position = Vector2(4505.0, 878.0)
	arena.call(&"_update_map_transition_header")
	var m7_vis: Array = arena.call(&"get_visible_portal_header_sides")
	arena.set("_wish_notice_timer_s", 0.0)
	var m7_click_ok: bool = (m7_vis.size() == 1 and str(m7_vis[0]) == "right") and bool(arena.call(&"try_click_portal_header_at_world_pos", m7_hdr.get_center())) and float(arena.get("_wish_notice_timer_s")) > 0.0
	_check(far_vis.is_empty() and far_click_blocked and m6_horiz_safe and m6_jump_safe and str(t_co_m6.get("side", "")) == "entrance:mountain_path_map6" and (not bool(t_co_m6.get("pending_next_map", true))) and hdr_elev_ok and m5_click_ok and m6_click_ok and m7_click_ok, "9.12e: Proximity <=20px hides far headers & blocks hidden clicks; Map 5/6 ignore jump/UP & respond ONLY to explicit click (far_blocked=%s, elev=%s, m5=%s, m6=%s, m6_jump_safe=%s, m7=%s)" % [str(far_click_blocked), str(hdr_elev_ok), str(m5_click_ok), str(m6_click_ok), str(m6_jump_safe), str(m7_click_ok)])

	# (f4d) Horizontal edge click transitions ONLY when within <= 20px of edge: city_outskirts <-> teinan_riverbank!
	p_co.position = Vector2(-182.0, 878.0)
	arena.call(&"_update_map_transition_header")
	arena.set("_map_transition_cooldown_s", 0.0)
	var left_vis_ok: bool = arena.call(&"is_portal_header_visible", "left", co_trans.get("left", {}))
	var click_left_ok: bool = left_vis_ok and bool(arena.call(&"try_click_portal_header_at_world_pos", m4_left_hdr.get_center()))
	await process_frame
	var went_rb_by_click: bool = click_left_ok and str(arena.get("current_map_id")) == "teinan_riverbank"
	p_rb = arena.player_node
	var rb_trans_r: Dictionary = ((arena.get("stage_config") as Dictionary).get("transitions", {}) as Dictionary).get("right", {})
	var rb_right_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "right", rb_trans_r)
	# Far away on teinan_riverbank (x=2400): right header hidden & click MUST be blocked!
	p_rb.position = Vector2(2400.0, float(arena.call(&"_ground_y_at", 2400.0)))
	arena.set("_map_transition_cooldown_s", 0.0)
	var rb_far_blocked: bool = (not bool(arena.call(&"is_portal_header_visible", "right", rb_trans_r))) and (not bool(arena.call(&"try_click_portal_header_at_world_pos", rb_right_hdr.get_center())))
	# Approach within <= 20px of teinan_riverbank right edge (x=4505): right header visible & click returns to city_outskirts!
	p_rb.position = Vector2(4505.0, float(arena.call(&"_ground_y_at", 4505.0)))
	arena.call(&"_update_map_transition_header")
	var click_right_back_ok: bool = bool(arena.call(&"is_portal_header_visible", "right", rb_trans_r)) and bool(arena.call(&"try_click_portal_header_at_world_pos", rb_right_hdr.get_center()))
	await process_frame
	p_co = arena.player_node
	_check(went_rb_by_click and rb_far_blocked and click_right_back_ok and str(arena.get("current_map_id")) == "city_outskirts", "9.12f: Horizontal frosted-glass edge headers block hidden clicks (>20px) and transition city_outskirts <-> teinan_riverbank when clicked within <=20px")

	# (f4e) Right end of Ngoại ô thành phố (wy=878): slim 26px portal displays pending Nhà Son Goku (Map 7) notice!
	var max_wx_co: float = float(arena.get("walkable_max_x"))
	p_co.position = Vector2(max_wx_co, 878.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.set("_pending_portal_notice_shown", false)
	arena.call(&"step_player_movement", 0.05, 1)
	var t_co_r: Dictionary = arena.call(&"get_map_transition_state")
	_check(str(arena.get("current_map_id")) == "city_outskirts" and str(t_co_r.get("side", "")) == "right" and absf(float(t_co_r.get("portal_width_px", 0.0)) - 26.0) < 0.5 and bool(t_co_r.get("pending_next_map", false)) and float(arena.get("_wish_notice_timer_s")) > 0.0, "9.12c: Physically touching right portal of Ngoại ô thành phố displays pending Nhà Son Goku (Map 7) notice")

	# (f4d) Left end of Ngoại ô thành phố: touching slim 26px left portal returns to Bờ sông Teinan facing left preserving SSJ1!
	var min_wx_co: float = float(arena.get("walkable_min_x"))
	p_co.position = Vector2(min_wx_co, 878.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_rb = arena.player_node
	_check(str(arena.get("current_map_id")) == "teinan_riverbank" and p_rb.position.x > 4200.0 and bool(arena.get("player_facing_left")) and bool(p_rb.get("is_ssj")), "9.12d: Physically touching left portal of Ngoại ô thành phố returned to Bờ sông Teinan facing left preserving SSJ1")

	# (f5) Left end of Bờ sông Teinan: touching slim 26px left portal returns to Sườn núi Teinan facing left preserving SSJ1!
	var min_wx_rb: float = float(arena.get("walkable_min_x"))
	p_rb.position = Vector2(min_wx_rb, float(arena.call(&"_ground_y_at", min_wx_rb)))
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	p_ts = arena.player_node
	_check(str(arena.get("current_map_id")) == "teinan_slope" and p_ts.position.x > 4200.0 and bool(arena.get("player_facing_left")) and bool(p_ts.get("is_ssj")), "9.11f: Physically touching left portal of Bờ sông Teinan returned to Sườn núi Teinan facing left preserving SSJ1")

	# (g) Walking left (-1) to physically touch slim 26px left portal auto-returns to Núi Teinan AND preserves Son Goku SSJ1!
	var min_wx_ts: float = float(arena.get("walkable_min_x"))
	p_ts.position = Vector2(min_wx_ts, float(arena.call(&"_ground_y_at", min_wx_ts)))
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	var w_after_leave: Dictionary = arena.call(&"get_interactive_water_metrics")
	_check(str(arena.get("current_map_id")) == "rocky_plateau" and arena.player_node.position.x > 5500.0 and bool(arena.get("player_facing_left")) and bool(arena.player_node.get("is_ssj")) and (fm.get("slots") as Array).size() == 14 and not bool(w_after_leave.get("enabled", true)) and not bool(w_after_leave.get("standalone_tres_mounted", true)), "9.9b: Physically touching slim left portal auto-returned to Núi Teinan facing left preserving Goku SSJ1, 14 monsters & freed water nodes")

	# 9.14n: Verify 2-way horizontal link between Núi Teinan left edge <-> Map #18 Sau lưng núi Teinan (`teinan_back`, v0.33.0 approved_official — 4950x1350 = 3/4 rocky_plateau, flat wy=840 short-grass Mount Teinan ground plane, 8-leg Frieza Spaceship with open ground-touching boarding ramp + 8 uniform aligned lights + 2-layer upheaved claw earth cracks + 2-convex solid Tile Box, 9 diverse widened-canopy trees across 6 cel-ink species with 0 trunk bushes, +10% taller 14 low-grass strips, 38 lush lower-wall/rim bushes, 45 falling green leaves):
	var p_rp_l: Node2D = arena.player_node
	var rp_min_x: float = float(arena.get("walkable_min_x"))
	p_rp_l.position = Vector2(rp_min_x + 120.0, 840.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"_update_map_transition_header")
	var rp_left_far_hidden: bool = (arena.call(&"get_visible_portal_header_sides") as Array).is_empty()
	p_rp_l.position = Vector2(rp_min_x + 12.0, 840.0)
	arena.call(&"_update_map_transition_header")
	var rp_left_near_vis: Array = arena.call(&"get_visible_portal_header_sides")
	var rp_left_hdr_ok: bool = rp_left_far_hidden and rp_left_near_vis.size() == 1 and str(rp_left_near_vis[0]) == "left"
	p_rp_l.position = Vector2(rp_min_x, 840.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, -1)
	await process_frame
	var p_tb: Node2D = arena.player_node
	var tb_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var tb_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var tb_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var tb_left_null: bool = tb_trans.get("left", null) == null
	var tb_right_rp: bool = (tb_trans.get("right", {}) as Dictionary).get("target_map_id", "") == "rocky_plateau"
	var tb_enter_ok: bool = rp_left_hdr_ok and str(arena.get("current_map_id")) == "teinan_back" and absf(tb_w - 4950.0) < 0.5 and absf(tb_h - 1350.0) < 0.5 and tb_left_null and tb_right_rp and (not bool(arena.call(&"is_peaceful_zone_active"))) and (fm.get("slots") as Array).size() == 0 and absf(p_tb.position.x - 4560.0) < 2.0 and absf(p_tb.position.y - 840.0) < 2.0 and bool(arena.get("player_facing_left")) and bool(p_tb.get("is_ssj"))
	# Verify completely flat plateau floor wy=840.0 across full map width
	var tb_flat_ok: bool = absf(float(arena.call(&"_ground_y_at", -180.0)) - 840.0) < 0.5 and absf(float(arena.call(&"_ground_y_at", 1800.0)) - 840.0) < 0.5 and absf(float(arena.call(&"_ground_y_at", 4560.0)) - 840.0) < 0.5
	# Verify Frieza Spaceship Demo v4 STANDALONE 8-LEG FULL SOLID TILE BOX (`one_way=false`) + 9 monumental 540px trees (+60px vs 480px ship) + 38 full-coverage lush green lower-wall/rim bushes + 36 props (incl. 14 low-grass row strips) + 45 falling green leaves!
	# (a) Stand flush on top circular hatch (x=310, wy=382) & purple canopy dome (x=86, wy=426), walk smoothly along curved dome!
	p_tb.position = Vector2(310.0, 350.0)
	p_tb.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _tb1 in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var tb_hatch_ok: bool = absf(p_tb.position.y - 382.0) < 3.0
	p_tb.position = Vector2(86.0, 395.0)
	p_tb.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _tb2 in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var tb_canopy_ok: bool = absf(p_tb.position.y - 426.0) < 4.0
	# Walk right from canopy (86, 426) smoothly across saucer top dome to x > 420 without snagging!
	for _tb3 in range(120):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var tb_dome_walk_ok: bool = p_tb.position.x > 400.0 and p_tb.position.y < 450.0
	# (b) FULL SOLID Tile Box blocks fighter walking left from open plateau (x=880, wy=840 -> stops cleanly outside right hull/legs x > 740!)
	p_tb.position = Vector2(880.0, 840.0)
	p_tb.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _tbw in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var tb_wall_blk: bool = p_tb.position.x > 740.0 and absf(p_tb.position.y - 840.0) < 2.0
	# (c) Projectile LOS blocked 2-way through standalone solid spaceship hull (y=650) & clear in open air above hatch (y=310)!
	var tb_los_ok: bool = bool(arena.call(&"terrain_blocks_segment", Vector2(900.0, 650.0), Vector2(-160.0, 650.0))) and (not bool(arena.call(&"terrain_blocks_segment", Vector2(900.0, 310.0), Vector2(-160.0, 310.0))))
	# (d) 36 props (8 cracks + 1 standalone 8-leg ship + 9 trunk bushes + 14 low-grass row strips + 4 slabs/tufts), 9 monumental 540px trees (z=-16) + 38 full-green lower-wall/rim bushes (z=25), 45 falling green leaves advancing @ 60FPS, & Server geometry parity!
	var tb_props_ok: bool = (arena.call(&"get_foreground_props_states") as Array).size() == 36
	var tb_trees_node: Node2D = arena.get("_foreground_trees")
	var tb_flora_node: Node2D = arena.get("_foreground_flora")
	var tb_foliage_ok: bool = tb_trees_node != null and tb_trees_node.get_child_count() == 9 and tb_flora_node != null and tb_flora_node.get_child_count() == 38 and tb_flora_node.z_index == 25
	var tb_lf0: Dictionary = arena.call(&"get_ambient_wind_debris_states")
	arena.call(&"step_ambient_wind_debris", 0.8)
	var tb_lf1: Dictionary = arena.call(&"get_ambient_wind_debris_states")
	var tb_lf0_items: Array = tb_lf0.get("items", [])
	var tb_lf1_items: Array = tb_lf1.get("items", [])
	var tb_leaves_ok: bool = bool(tb_lf0.get("enabled", false)) and int(tb_lf0.get("item_count", 0)) == 45 and tb_lf0_items.size() == 45 and tb_lf1_items.size() == 45 and absf((tb_lf1_items[0]["pos"] as Vector2).y - (tb_lf0_items[0]["pos"] as Vector2).y) > 5.0
	var WmrClsTb := load("res://scenes/runtime/WorldMapRegistry.gd")
	var tb_srv_geo: Dictionary = WmrClsTb.load_server_map_geometry("teinan_back")
	var tb_srv_ok: bool = (tb_srv_geo.get("platforms", []) as Array).size() == 2
	# (e) 2-way return: walking right to edge of Sau lưng núi Teinan returns LIVE to Núi Teinan @x=-120, y=840 facing right, preserving SSJ1, 14 monsters & tearing down props + falling leaves!
	var tb_max_x: float = float(arena.get("walkable_max_x"))
	p_tb.position = Vector2(tb_max_x, 840.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 0.05, 1)
	await process_frame
	var p_rp_ret: Node2D = arena.player_node
	var tb_ret_ok: bool = str(arena.get("current_map_id")) == "rocky_plateau" and absf(p_rp_ret.position.x - (-120.0)) < 2.0 and absf(p_rp_ret.position.y - 840.0) < 2.0 and (not bool(arena.get("player_facing_left"))) and bool(p_rp_ret.get("is_ssj")) and (fm.get("slots") as Array).size() == 14 and (arena.call(&"get_foreground_props_states") as Array).is_empty() and (arena.call(&"get_ambient_wind_debris_states") as Dictionary).is_empty()
	_check(tb_enter_ok and tb_flat_ok and tb_hatch_ok and tb_canopy_ok and tb_dome_walk_ok and tb_wall_blk and tb_los_ok and tb_props_ok and tb_foliage_ok and tb_leaves_ok and tb_srv_ok and tb_ret_ok, "9.14n: Map #18 Sau lưng núi Teinan v0.33.0 official (4950x1350 flatShortGrassGround, enter=%s, flat840=%s, solid8LegOpenRampShip hatch=%s/canopy=%s/domeWalk=%s/wallBlk=%s/los=%s/srv2=%s, 9diverseWidenedTrees6Species+38frontBush+36propsUpheavedCracks=%s/%s, 45fallingLeaves=%s, 2wayReturn=%s)" % [str(tb_enter_ok), str(tb_flat_ok), str(tb_hatch_ok), str(tb_canopy_ok), str(tb_dome_walk_ok), str(tb_wall_blk), str(tb_los_ok), str(tb_srv_ok), str(tb_foliage_ok), str(tb_props_ok), str(tb_leaves_ok), str(tb_ret_ok)])

	# 9.14o: Verify Official Map #19 Cánh đồng Kirin (`kirin_field`, v0.34.0 — 3600x4096 = 3/4 city_outskirts width, +20% taller Korin Tower + 758px Upper Sky Pillar to `Cung điện Thiên Đàn` top flight portal, 1800px dome, green meadow grass ground + connecting stepping-stone trail without signpost, below-floor on-map return portal to city_outskirts, statue pedestal cleanly in front of rear balcony railing + foreground stair/doorway rail at z=42 strictly ABOVE Hero eff z=30 & Boss z=40, peaceful solo personal instance, 40 bidirectional translucent drifting clouds at z=43 incl. high tower tier, & 9 solid Korin Tower Tile Boxes):
	arena.call(&"switch_map", "city_outskirts", 3480.0, false, true)
	await process_frame
	var p_co_kf: Node2D = arena.player_node
	arena.set("_map_transition_cooldown_s", 0.0)
	var co_ents_kf: Array = ((arena.get("stage_config") as Dictionary).get("transitions", {}) as Dictionary).get("entrances", [])
	var kf_in_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:mountain_path_map6", co_ents_kf[1])
	p_co_kf.position = Vector2(3480.0, 878.0)
	arena.call(&"_update_map_transition_header")
	var kf_in_clicked: bool = bool(arena.call(&"try_click_portal_header_at_world_pos", kf_in_hdr.get_center()))
	await process_frame
	var p_kf: Node2D = arena.player_node
	var kf_w: float = float(arena.get("_map_right_x")) - float(arena.get("_map_left_x"))
	var kf_h: float = float(arena.get("_map_bottom_y")) - float(arena.get("_map_top_y"))
	var kf_trans: Dictionary = (arena.get("stage_config") as Dictionary).get("transitions", {})
	var kf_ents: Array = kf_trans.get("entrances", [])
	var kf_top_spec: Dictionary = kf_trans.get("top", {}) as Dictionary
	var kf_edges_ok: bool = kf_trans.get("left", null) == null and kf_trans.get("right", null) == null and (not kf_top_spec.is_empty()) and str(kf_top_spec.get("target_display_name", "")) == "Cung điện Thiên Đàn" and kf_ents.size() == 1 and str((kf_ents[0] as Dictionary).get("id", "")) == "to_city_outskirts" and bool((kf_ents[0] as Dictionary).get("header_below_floor", false)) and str((kf_ents[0] as Dictionary).get("arrow_dir", "")) == "down"
	var kf_ext_meta: Dictionary = ((arena.get("stage_config") as Dictionary).get("map", {}) as Dictionary).get("extended_map", {}) as Dictionary
	var kf_official_ok: bool = bool(kf_ext_meta.get("approved_by_owner", false)) and str(kf_ext_meta.get("demo_status", "")) == "approved_official"
	var kf_enter_ok: bool = kf_in_clicked and kf_official_ok and str(arena.get("current_map_id")) == "kirin_field" and absf(kf_w - 3600.0) < 0.5 and absf(kf_h - 4096.0) < 0.5 and kf_edges_ok and bool(arena.call(&"is_peaceful_zone_active")) and (fm.get("slots") as Array).size() == 0 and absf(p_kf.position.x - 40.0) < 2.0 and absf(p_kf.position.y - 878.0) < 2.0 and (not bool(arena.get("player_facing_left")))
	# Verify solo personal_instance metadata on WorldMapRegistry & foreground stair/doorway rail mounted strictly ABOVE Hero effective z (`FightersLayer.z + player.z = 30`) and Boss z (`40`)!
	var kf_srv_geo: Dictionary = WmrClsTb.load_server_map_geometry("kirin_field")
	var kf_flora_node: Node2D = arena.get("_foreground_flora")
	var kf_clouds_node: Node2D = arena.get("_ambient_wind_debris_layer")
	var kf_hero_eff_z: int = int(arena.fighters_layer.z_index) + int(p_kf.z_index)
	var kf_rail_layer_ok: bool = kf_flora_node != null and kf_flora_node.z_index == 42 and kf_flora_node.z_index > kf_hero_eff_z and kf_flora_node.get_child_count() >= 12 and kf_clouds_node != null and kf_clouds_node.z_index == 43 and kf_clouds_node.z_index > kf_flora_node.z_index
	var kf_solo_ok: bool = bool(kf_srv_geo.get("personal_instance", false)) and (not bool(kf_srv_geo.get("zoned", true))) and int(kf_srv_geo.get("zone_count", 0)) == 1 and int(kf_srv_geo.get("max_players_per_zone", 0)) == 1 and bool(kf_srv_geo.get("peaceful_zone", false)) and (kf_srv_geo.get("platforms", []) as Array).size() == 9 and kf_rail_layer_ok
	# Verify all 9 SOLID (`one_way = false`) Korin Tower Tile Boxes (`image copy 5/7/8/9.png`):
	#   1) No drop-through when pressing DOWN (keyboard OR mobile analog DOWN) on dome roof (golden band + cap), balcony floor, left ledge, staircase slope, lower doorway (-1241.0), or lotus base terrace (582.0)!
	#   2) On lotus base terrace (582.0), central flared pillar blocks walking through column from left & right shelves; flying ABOVE 1st lotus collar cutoff (y < 225.0) crosses freely with NO tile on upper shaft!
	#   3) Upward flight BLOCKED under lotus base terrace, staircase/ledge/doorway, from lower doorway up into balcony floor, & from balcony up into dome golden-band underside (-1959.5) — forcing detour around left/right edges!
	#   4) Smooth 2-way walking BOTH down AND up the exterior staircase with zero snag at stairwell/balcony seam, and unobstructed walking on meadow floor (878.0) below base terrace!
	var kf_plats_arr: Array = kf_srv_geo.get("platforms", []) as Array
	var kf_all_solid_flag: bool = kf_plats_arr.size() == 9
	for kp in kf_plats_arr:
		if not (kp is Dictionary) or bool((kp as Dictionary).get("one_way", true)):
			kf_all_solid_flag = false
	# (a) Dome roof peak (~2340, -2198.0) + press DOWN must NOT drop through!
	p_kf.position = Vector2(2340.0, -2230.0)
	p_kf.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _k1 in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var kf_dome_land_ok: bool = absf(p_kf.position.y - (-2198.0)) < 6.0
	for _k1d in range(20):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 1, false, true, false, Vector2(0.0, 1.0))
	var kf_dome_ok: bool = kf_dome_land_ok and absf(p_kf.position.y - (-2198.0)) < 6.0
	# (b) Open balcony veranda floor (x=2500, y=-1494.0) + press DOWN must NOT drop through!
	p_kf.position = Vector2(2500.0, -1525.0)
	p_kf.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _k2 in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var kf_bal_land_ok: bool = absf(p_kf.position.y - (-1494.0)) < 4.0
	for _k2d in range(20):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 1, false, true, false, Vector2(0.0, 1.0))
	var kf_balcony_ok: bool = kf_bal_land_ok and absf(p_kf.position.y - (-1494.0)) < 4.0
	# (c) Left curved exterior staircase: walk DOWN from top ledge (1520 -> >1950), press DOWN on doorway (-1241.0) & slope (NO drop-through!), then walk BACK UP to top ledge (<1560)!
	p_kf.position = Vector2(1520.0, -1515.0)
	p_kf.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _k3 in range(20):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var kf_stair_top_ok: bool = absf(p_kf.position.y - (-1494.0)) < 4.0
	for _k3d in range(15):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 1, false, true, false, Vector2(0.0, 1.0))
	kf_stair_top_ok = kf_stair_top_ok and absf(p_kf.position.y - (-1494.0)) < 4.0
	for _k4 in range(145):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var kf_stair_descend_ok: bool = p_kf.position.x > 1950.0 and absf(p_kf.position.y - (-1241.0)) < 5.0
	# Press DOWN at lower doorway (-1241.0) -> must NOT drop through!
	for _k4d in range(20):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 1, false, true, false, Vector2(0.0, 1.0))
	var kf_door_nodrop_ok: bool = absf(p_kf.position.y - (-1241.0)) < 4.0
	# Walk UP the staircase back to top-left ledge (2050 -> <1560), testing no-drop halfway up slope too!
	p_kf.position = Vector2(2050.0, -1241.0)
	p_kf.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _k4u1 in range(90):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var kf_mid_slope_y: float = p_kf.position.y
	for _k4ud in range(18):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 1, false, true, false, Vector2(0.0, 1.0))
	var kf_slope_nodrop_ok: bool = absf(p_kf.position.y - kf_mid_slope_y) < 4.0
	for _k4u2 in range(75):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var kf_stair_ascend_ok: bool = p_kf.position.x > 1450.0 and p_kf.position.x < 1560.0 and absf(p_kf.position.y - (-1494.0)) < 5.0
	# (c1b) Lotus Stone Base Terrace + Flared Column Base up to 1st Lotus Collar (`image copy 9.png` red outline):
	#       - Stand on LEFT terrace shelf (x=2165, y=582.0), press DOWN (0 drop), walk RIGHT -> BLOCKED by plinth column (x < 2225)!
	#       - Stand on RIGHT terrace shelf (x=2505, y=582.0), walk LEFT -> BLOCKED by plinth column (x > 2455)!
	#       - Fly freely across shaft ABOVE 1st lotus collar cutoff (y=170.0 < 225.0) from x=2165 -> >2490 (NO tile on upper shaft!)
	#       - Walking on meadow floor (y=878.0) underneath remains 100% unobstructed!
	p_kf.position = Vector2(2165.0, 550.0)
	p_kf.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _kb1 in range(25):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0)
	var kf_base_terrace_land_ok: bool = absf(p_kf.position.y - 582.0) < 4.0
	for _kb1d in range(20):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 1, false, true, false, Vector2(0.0, 1.0))
	var kf_base_terrace_nodrop_ok: bool = kf_base_terrace_land_ok and absf(p_kf.position.y - 582.0) < 4.0
	for _kb1r in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var kf_base_col_blk_l: bool = p_kf.position.x < 2225.0 and absf(p_kf.position.y - 582.0) < 4.0
	p_kf.position = Vector2(2505.0, 582.0)
	p_kf.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _kb1l in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var kf_base_col_blk_r: bool = p_kf.position.x > 2455.0 and absf(p_kf.position.y - 582.0) < 4.0
	p_kf.position = Vector2(2050.0, 878.0)
	p_kf.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	for _kbw in range(130):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1)
	var kf_base_meadow_walk_ok: bool = p_kf.position.x > 2400.0 and absf(p_kf.position.y - 878.0) < 4.0
	# (c2) Upward flight BLOCKED under lotus base terrace, staircase slope, lower doorway, balcony floor, AND dome golden-band ceiling — while flying above 1st lotus collar (y=170) crosses freely!
	p_kf.set("is_ssj", true)
	p_kf.set("ki", 50.0)
	p_kf.set("ki_exhausted", false)
	# (c2-0a) Flying horizontally ABOVE 1st lotus collar cutoff (y=170 < 225) crosses pillar freely (NO tile above red line!)
	p_kf.position = Vector2(2165.0, 170.0)
	p_kf.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _kabove in range(90):
		arena.call(&"step_player_movement", 1.0 / 60.0, 1, 0)
	var kf_above_collar_free: bool = p_kf.position.x > 2490.0
	# (c2-0) Flying UP from directly under lotus stone base terrace (x=2340, y=840) MUST stop below terrace underside (614 + 125 = 739)!
	p_kf.position = Vector2(2340.0, 840.0)
	p_kf.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _ku0 in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1)
	var kf_blk_base_up: bool = p_kf.position.y >= 734.0 and p_kf.position.y < 780.0
	# (c2-1) Flying UP from below staircase slope (x=1750, y=-1100) MUST stop below stair underside (~ -1203)!
	p_kf.position = Vector2(1750.0, -1100.0)
	p_kf.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _ku1 in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1)
	var kf_blk_stair_up: bool = p_kf.position.y >= -1212.0 and p_kf.position.y < -1135.0
	# (c2-2) Flying UP from below lower doorway (x=2050, y=-980) MUST stop below doorway underside (-1207 + 125 = -1082)!
	p_kf.position = Vector2(2050.0, -980.0)
	p_kf.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _ku2 in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1)
	var kf_blk_door_under: bool = p_kf.position.y >= -1088.0 and p_kf.position.y < -1030.0
	# (c2-3) Flying UP from lower doorway standing spot (x=2050, y=-1241.0) MUST be blocked by balcony floor underside (-1345)!
	p_kf.position = Vector2(2050.0, -1241.0)
	p_kf.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _ku3 in range(60):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1)
	var kf_blk_balcony_up: bool = p_kf.position.y >= -1350.0 and p_kf.position.y < -1300.0
	# (c2-4) Flying UP from balcony floor (x=2340, y=-1494.0) MUST be blocked by dome golden-band underside (-1959.5 + 125 = -1834.5)!
	p_kf.position = Vector2(2340.0, -1494.0)
	p_kf.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _ku4 in range(120):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1)
	var kf_blk_dome_up: bool = p_kf.position.y >= -1840.0 and p_kf.position.y < -1780.0
	# (c2-5) Flying AROUND outside the left eave (x=1400) clears both staircase & dome roof freely!
	p_kf.position = Vector2(1400.0, -1350.0)
	p_kf.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _ku5 in range(150):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, -1)
	var kf_detour_left_ok: bool = p_kf.position.y < -2150.0
	# (c2-6) Flying DOWN onto balcony floor (x=2500, y=-1560) lands solidly on -1494.0!
	p_kf.position = Vector2(2500.0, -1560.0)
	p_kf.set("flight_state", "flying")
	arena.set("_flight_vel", Vector2.ZERO)
	for _kd1 in range(40):
		arena.call(&"step_player_movement", 1.0 / 60.0, 0, 1)
	var kf_fly_land_ok: bool = absf(p_kf.position.y - (-1494.0)) < 4.0 and str(p_kf.get("flight_state")) == "ground"
	var kf_solid_tower_ok: bool = kf_all_solid_flag and kf_base_terrace_nodrop_ok and kf_base_col_blk_l and kf_base_col_blk_r and kf_above_collar_free and kf_base_meadow_walk_ok and kf_blk_base_up and kf_door_nodrop_ok and kf_slope_nodrop_ok and kf_stair_ascend_ok and kf_blk_stair_up and kf_blk_door_under and kf_blk_balcony_up and kf_blk_dome_up and kf_detour_left_ok and kf_fly_land_ok
	# (d) Top flight portal `Cung điện Thiên Đàn`: hidden down on balcony, reveals & triggers pending notice when flying up to touch top ceiling at upper sky pillar (x=2341.6, y=-2780)!
	p_kf.position = Vector2(2341.6, -1494.0)
	arena.call(&"_update_map_transition_header")
	var kf_top_far_hidden: bool = not bool(arena.call(&"is_portal_header_visible", "top", kf_top_spec))
	p_kf.position = Vector2(2341.6, -2780.0)
	p_kf.set("flight_state", "flying")
	arena.set("player_vy", 0.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.set("_wish_notice_timer_s", 0.0)
	arena.set("_pending_portal_notice_shown", false)
	arena.call(&"_update_map_transition_header")
	var kf_top_near_vis: bool = bool(arena.call(&"is_portal_header_visible", "top", kf_top_spec))
	arena.call(&"_step_portal_character_touch", 0, true)
	var kf_top_trigger_ok: bool = kf_top_far_hidden and kf_top_near_vis and float(arena.get("_wish_notice_timer_s")) > 0.0 and str(arena.get("current_map_id")) == "kirin_field"
	# (e) 40 translucent bidirectional drifting clouds (`z=26`, incl. >= 18 high-altitude clouds above balcony y < -1400!)
	var kf_cl0: Dictionary = arena.call(&"get_ambient_wind_debris_states")
	arena.call(&"step_ambient_wind_debris", 1.0)
	var kf_cl1: Dictionary = arena.call(&"get_ambient_wind_debris_states")
	var cl0_items: Array = kf_cl0.get("items", [])
	var cl1_items: Array = kf_cl1.get("items", [])
	var cl_moved_pos: bool = false
	var cl_moved_neg: bool = false
	var cl_high_cnt: int = 0
	var cl_sheer_ok: bool = not cl0_items.is_empty()
	for ci_k in range(mini(cl0_items.size(), cl1_items.size())):
		var p0_c: Vector2 = cl0_items[ci_k]["pos"] as Vector2
		var p1_c: Vector2 = cl1_items[ci_k]["pos"] as Vector2
		if p1_c.x - p0_c.x > 5.0:
			cl_moved_pos = true
		elif p1_c.x - p0_c.x < -5.0:
			cl_moved_neg = true
		if p0_c.y < -1400.0:
			cl_high_cnt += 1
		if float(cl0_items[ci_k]["alpha"]) > 0.50:
			cl_sheer_ok = false
	var kf_clouds_ok: bool = bool(kf_cl0.get("enabled", false)) and int(kf_cl0.get("item_count", 0)) == 40 and cl_moved_pos and cl_moved_neg and cl_sheer_ok and cl_high_cnt >= 18
	# (f) Below-floor click-only return portal on-map at (40, 878): walking ignores it; header sits below floor (y > 890) & clicking returns to city_outskirts @x=3480!
	p_kf.position = Vector2(40.0, 878.0)
	p_kf.set("flight_state", "ground")
	arena.set("player_vy", 0.0)
	arena.set("_map_transition_cooldown_s", 0.0)
	arena.call(&"step_player_movement", 1.0 / 60.0, -1)
	var kf_exit_walk_safe: bool = str(arena.get("current_map_id")) == "kirin_field"
	p_kf.position = Vector2(40.0, 878.0)
	arena.call(&"_update_map_transition_header")
	var kf_exit_hdr: Rect2 = arena.call(&"get_portal_header_world_rect", "entrance:to_city_outskirts", kf_ents[0])
	var kf_exit_below_ok: bool = kf_exit_hdr.position.y > 890.0
	var kf_exit_clicked: bool = bool(arena.call(&"try_click_portal_header_at_world_pos", kf_exit_hdr.get_center()))
	await process_frame
	var p_co_back: Node2D = arena.player_node
	var kf_return_ok: bool = kf_exit_walk_safe and kf_exit_below_ok and kf_exit_clicked and str(arena.get("current_map_id")) == "city_outskirts" and absf(p_co_back.position.x - 3480.0) < 2.0 and (not bool(arena.call(&"is_peaceful_zone_active")))
	_check(kf_enter_ok and kf_solo_ok and kf_dome_ok and kf_balcony_ok and kf_stair_top_ok and kf_stair_descend_ok and kf_solid_tower_ok and kf_top_trigger_ok and kf_clouds_ok and kf_return_ok, "9.14o: Map #19 Cánh đồng Kirin v0.34.0 official (3600x4096 +20%% tower + sky pillar + trail, enter=%s, soloPersonal+z42Rail>z%dHero+z43Clouds=%s, solid9(noDrop+upBlk:dome=%s/bal=%s/stTop=%s/stDn=%s/stUp=%s/doorNoDrop=%s/slopeNoDrop=%s/baseTer=%s/colBlkL=%s/colBlkR=%s/aboveFree=%s/baseWalk=%s/blkBase=%s/blkStair=%s/blkDoor=%s/blkBal=%s/blkDome=%s/detourL=%s/flyLand=%s), topPortalThienDan=%s, 40clouds(high=%d)=%s, belowFloorClickReturn=%s)" % [str(kf_enter_ok), kf_hero_eff_z, str(kf_solo_ok), str(kf_dome_ok), str(kf_balcony_ok), str(kf_stair_top_ok), str(kf_stair_descend_ok), str(kf_stair_ascend_ok), str(kf_door_nodrop_ok), str(kf_slope_nodrop_ok), str(kf_base_terrace_nodrop_ok), str(kf_base_col_blk_l), str(kf_base_col_blk_r), str(kf_above_collar_free), str(kf_base_meadow_walk_ok), str(kf_blk_base_up), str(kf_blk_stair_up), str(kf_blk_door_under), str(kf_blk_balcony_up), str(kf_blk_dome_up), str(kf_detour_left_ok), str(kf_fly_land_ok), str(kf_top_trigger_ok), cl_high_cnt, str(kf_clouds_ok), str(kf_return_ok)])

	if _fails.is_empty():
		print("=== ALL TAPION, GENKI & CELL ARENA CHECKS PASSED ===")
		quit(0)
	else:
		print("=== FAILED CHECKS (%d) ===" % _fails.size())
		for f in _fails:
			print("  - ", f)
		quit(1)
