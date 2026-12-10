class_name ZoneSnapshotSync
extends RefCounted
## Authoritative network snapshot & combat-event reconciler extracted from FieldCombatManager.gd.
## Preserves exact local HP/Mana grace + authoritative death override, remote player spawning,
## interpolation, and monster respawn self-healing.


static func sync_from_zone_snapshot(fm: Node, players_by_id: Dictionary, monsters_by_id: Dictionary, local_uid: String) -> void:
	var arena := fm.get("arena") as Node2D
	if arena == null or not bool(fm.get("active")):
		return
	var seen_remote := {}
	var remote_player_slots: Dictionary = fm.get("remote_player_slots")
	var player_max_hp: float = float(fm.get("player_max_hp"))
	var player_max_mana: float = float(fm.get("player_max_mana"))
	var player_max_armor: float = float(fm.get("player_max_armor"))

	for uid_key in players_by_id.keys():
		var pdata: Dictionary = players_by_id[uid_key]
		var uid := str(pdata.get("id", uid_key))
		if uid.is_empty():
			continue
		if uid == local_uid:
			var force_srv_dead := pdata.has("alive") and (not bool(pdata["alive"]))
			if force_srv_dead:
				fm.set("_local_hp_grace_s", 0.0)
			var hp_grace: float = float(fm.get("_local_hp_grace_s"))
			if pdata.has("hp"):
				var srv_hp := 0.0 if force_srv_dead else clampf(float(pdata["hp"]), 0.0, player_max_hp)
				var last_hp: float = float(fm.get("_last_srv_local_hp"))
				var hp_changed := last_hp < 0.0 or absf(srv_hp - last_hp) > 0.01
				if force_srv_dead or (hp_grace <= 0.0 and hp_changed):
					fm.set("_last_srv_local_hp", srv_hp)
					fm.set("player_hp", srv_hp)
			if pdata.has("mana"):
				var srv_mana := clampf(float(pdata["mana"]), 0.0, player_max_mana)
				var last_mana: float = float(fm.get("_last_srv_local_mana"))
				var mana_changed := last_mana < 0.0 or absf(srv_mana - last_mana) > 0.01
				if float(fm.get("_local_mana_grace_s")) <= 0.0 and mana_changed:
					fm.set("_last_srv_local_mana", srv_mana)
					fm.set("player_mana", srv_mana)
			if pdata.has("display_name") and not str(pdata["display_name"]).is_empty():
				fm.set("local_display_name", str(pdata["display_name"]))
			if pdata.has("alive") and (force_srv_dead or float(fm.get("_local_hp_grace_s")) <= 0.0):
				var alive_srv := bool(pdata["alive"])
				if not alive_srv and not bool(fm.get("player_dead")):
					fm.set("player_hp", 0.0)
					fm.set("_last_srv_local_hp", 0.0)
					fm.set("player_dead", true)
					fm.set("player_respawn_timer_s", float(fm.get("RESPAWN_PLAYER_DELAY_S")))
					fm.call("cancel_genki_on_player_death")
					fm.call("clear_all_tapion_marks")
					if arena.player_node != null:
						if arena.player_node.has_method(&"cancel_antamina_interrupt"):
							arena.player_node.call(&"cancel_antamina_interrupt")
						if bool(fm.call("_is_hero_songoku_node", arena.player_node)):
							arena.player_node.set("flight_state", "falling")
							arena.player_node.set("hover_timer_s", 0.0)
							arena.player_node.call(&"step_combat_move_frame", 0.0, 0)
						var kspr2 := arena.player_node.get_node_or_null("Sprite") as AnimatedSprite2D
						if kspr2 != null:
							kspr2.position.y = 0.0
						arena.call("_play_fighter_clip", arena.player_node, "ko")
				elif alive_srv and bool(fm.get("player_dead")) and float(fm.get("_last_srv_local_hp")) >= player_max_hp - 0.1:
					fm.set("player_dead", false)
					fm.set("player_respawn_timer_s", 0.0)
					fm.set("player_armor", player_max_armor)
					fm.set("player_armor_broken_timer_s", 0.0)
					fm.set("player_shield_break_icon_timer_s", 0.0)
					fm.set("player_hard_stun_timer_s", 0.0)
					fm.set("player_hit_flash_s", 0.0)
					fm.set("player_hit_shake_s", 0.0)
					if arena.player_node != null:
						arena.player_node.position = Vector2(float(pdata.get("x", arena.player_node.position.x)), float(pdata.get("y", arena.player_node.position.y)))
						var pspr_r := arena.player_node.get_node_or_null("Sprite") as AnimatedSprite2D
						if pspr_r != null:
							pspr_r.modulate = Color.WHITE
							pspr_r.position = Vector2.ZERO
						if bool(fm.call("_is_hero_songoku_node", arena.player_node)):
							arena.player_node.set("flight_state", "ground")
							arena.player_node.set("hover_timer_s", 0.0)
							arena.player_node.set("ki", float(arena.player_node.get("max_ki")))
							arena.player_node.set("ki_exhausted", false)
							arena.player_node.call(&"step_combat_move_frame", 0.0, 0)
						arena.call("_play_fighter_clip", arena.player_node, "idle")
			fm.player_state_changed.emit()
			continue

		seen_remote[uid] = true
		var rslot: Dictionary = remote_player_slots.get(uid, {})
		var cid := str(pdata.get("character_id", "")).strip_edges()
		var has_goku_entry: bool = not (arena.call("_find_character_entry_ro", "songoku") as Dictionary).is_empty()
		if has_goku_entry and (cid.is_empty() or cid == "drum" or cid == "songoku_hero_demo") and (DisplayServer.get_name() != "headless" or str(arena.active_character_id) == "songoku"):
			cid = "songoku"
		if cid.is_empty():
			cid = "drum"
		if (not rslot.is_empty()) and str(rslot.get("character_id", "")) != cid:
			var old_rnode := rslot.get("node") as Node2D
			if old_rnode != null and is_instance_valid(old_rnode):
				old_rnode.queue_free()
			remote_player_slots.erase(uid)
			rslot = {}
		if rslot.is_empty() or not is_instance_valid(rslot.get("node")):
			rslot = spawn_remote_player_slot(fm, uid, cid, pdata)
			if rslot.is_empty():
				continue
			remote_player_slots[uid] = rslot
		rslot["display_name"] = str(pdata.get("display_name", uid))
		rslot["hp"] = float(pdata.get("hp", player_max_hp))
		rslot["max_hp"] = float(pdata.get("max_hp", player_max_hp))
		rslot["mana"] = float(pdata.get("mana", 0.0))
		rslot["max_mana"] = float(pdata.get("max_mana", player_max_mana))
		rslot["alive"] = bool(pdata.get("alive", true))
		var prev_rpk := bool(rslot.get("pk_tan_sat", false))
		var next_rpk := bool(pdata.get("pk_tan_sat", false))
		rslot["pk_tan_sat"] = next_rpk
		if prev_rpk != next_rpk:
			fm.call("refresh_pointer_valid")
			arena.queue_redraw()
		rslot["target_pos"] = Vector2(float(pdata.get("x", 560.0)), float(pdata.get("y", arena.ground_y)))
		rslot["facing_left"] = bool(pdata.get("facing_left", false))
		var act := str(pdata.get("act", "idle"))
		if not act.is_empty():
			rslot["remote_act"] = act
		var rnode := rslot.get("node") as Node2D
		if rnode != null and is_instance_valid(rnode):
			rnode.visible = true
			var sc := float(rslot.get("scale_val", 2.0))
			rnode.scale = Vector2(-sc if bool(rslot["facing_left"]) else sc, sc)
			var rspr := rnode.get_node_or_null("Sprite") as AnimatedSprite2D
			if rspr != null and rspr.sprite_frames != null:
				var desired := act if rspr.sprite_frames.has_animation(StringName(act)) else "idle"
				if not bool(rslot["alive"]) and rspr.sprite_frames.has_animation(&"ko"):
					desired = "ko"
				if String(rspr.animation) != desired or not rspr.is_playing():
					arena.call("_play_fighter_clip", rnode, desired)

	for existing_uid in remote_player_slots.keys():
		if not seen_remote.has(existing_uid):
			var old_slot: Dictionary = remote_player_slots[existing_uid]
			var old_node := old_slot.get("node") as Node2D
			if old_node != null and is_instance_valid(old_node):
				old_node.queue_free()
			remote_player_slots.erase(existing_uid)

	var slot_grace: Dictionary = fm.get("_slot_local_hit_grace")
	var sim_t: float = float(fm.get("_sim_time_s"))
	var monster_respawn_s: float = float(fm.get("RESPAWN_MONSTER_DELAY_S"))
	for mid_key in monsters_by_id.keys():
		var mdata: Dictionary = monsters_by_id[mid_key]
		var mid := str(mdata.get("id", mid_key))
		var slot: Dictionary = fm.call("_find_slot_by_id", mid)
		if slot.is_empty():
			continue
		var prev_srv_alive: bool = bool(slot.get("_last_srv_alive", true))
		var prev_srv_hp: float = float(slot.get("_last_srv_hp", -1.0))
		var srv_alive: bool = bool(mdata.get("alive", true))
		var srv_hp: float = clampf(float(mdata.get("hp", slot.get("hp", 1000.0))), 0.0, float(slot.get("max_hp", 1500.0)))
		var explicit_respawn: bool = srv_alive and not prev_srv_alive
		if float(slot_grace.get(mid, 0.0)) > 0.0 and not explicit_respawn:
			if not srv_alive:
				slot["_last_srv_alive"] = false
				slot["_last_srv_hp"] = srv_hp
			continue
		slot["_last_srv_alive"] = srv_alive
		slot["_last_srv_hp"] = srv_hp
		var hp_changed := prev_srv_hp < 0.0 or absf(srv_hp - prev_srv_hp) > 0.01
		if hp_changed and bool(slot.get("alive", false)):
			slot["hp"] = srv_hp
		if not srv_alive and bool(slot.get("alive", false)):
			slot["hp"] = 0.0
			fm.call("_kill_slot_monster", slot)
		elif srv_alive and not bool(slot.get("alive", false)):
			var dead_age_s := sim_t - float(slot.get("_local_dead_time_s", sim_t))
			if explicit_respawn or dead_age_s >= monster_respawn_s:
				fm.call("_reset_slot_for_server_respawn", slot, srv_hp, str(mdata.get("character_id", "")))


static func spawn_remote_player_slot(fm: Node, uid: String, cid: String, pdata: Dictionary) -> Dictionary:
	var arena := fm.get("arena") as Node2D
	if arena == null:
		return {}
	var entry: Dictionary = arena.call("_find_character_entry_ro", cid)
	if entry.is_empty():
		entry = arena.call("_find_character_entry_ro", "drum")
		cid = "drum"
	if entry.is_empty():
		return {}
	var prefab_path := str(arena.call("_resolve_prefab_path", entry))
	if prefab_path.is_empty() or not ResourceLoader.exists(prefab_path):
		return {}
	var packed := ResourceLoader.load(prefab_path) as PackedScene
	if packed == null:
		return {}
	var inst := packed.instantiate() as Node2D
	if inst == null:
		return {}
	var parent_layer: Node = arena.fighters_layer if arena.fighters_layer != null else arena
	parent_layer.add_child(inst)
	inst.name = "RemotePlayer_%s" % uid.replace(":", "_")
	var sc := float(arena.call("_get_entry_default_scale", entry))
	var px := float(pdata.get("x", 640.0))
	var py := float(pdata.get("y", arena.call("_ground_y_at", px)))
	var f_left := bool(pdata.get("facing_left", false))
	if inst.get("external_orb_managed") != null:
		inst.set("external_orb_managed", true)
	arena.call("_configure_fighter_instance", inst, px, py, f_left, sc)
	inst.z_index = int(arena.call("get_fighter_layer_z", cid, false)) + 2
	var pmax_hp: float = float(fm.get("player_max_hp"))
	var pmax_mp: float = float(fm.get("player_max_mana"))
	return {
		"id": "player:" + uid,
		"user_id": uid,
		"is_remote_player": true,
		"is_boss": false,
		"is_flying": false,
		"character_id": cid,
		"display_name": str(pdata.get("display_name", uid)),
		"node": inst,
		"scale_val": sc,
		"hp": float(pdata.get("hp", pmax_hp)),
		"max_hp": float(pdata.get("max_hp", pmax_hp)),
		"mana": float(pdata.get("mana", 0.0)),
		"max_mana": float(pdata.get("max_mana", pmax_mp)),
		"stamina": 100.0,
		"max_stamina": 100.0,
		"stun_timer_s": 0.0,
		"alive": bool(pdata.get("alive", true)),
		"pk_tan_sat": bool(pdata.get("pk_tan_sat", false)),
		"facing_left": f_left,
		"target_pos": Vector2(px, py),
		"hit_flash_s": 0.0,
		"hit_shake_s": 0.0,
		"kentai_timer_s": 0.0,
		"an_nguc_stacks": 0,
		"remote_act": str(pdata.get("act", "idle")),
	}


static func step_remote_players(remote_player_slots: Dictionary, delta: float) -> void:
	if delta <= 0.0:
		return
	var alpha := clampf(delta * 16.0, 0.0, 1.0)
	for rp_val in remote_player_slots.values():
		if not (rp_val is Dictionary):
			continue
		var rslot: Dictionary = rp_val
		var rnode := rslot.get("node") as Node2D
		if rnode == null or not is_instance_valid(rnode):
			continue
		var tgt_pos: Vector2 = rslot.get("target_pos", rnode.position)
		if rnode.position.distance_to(tgt_pos) > 360.0:
			rnode.position = tgt_pos
		else:
			rnode.position = rnode.position.lerp(tgt_pos, alpha)


static func apply_network_combat_event(fm: Node, ev: Dictionary, local_uid: String) -> void:
	var arena := fm.get("arena") as Node2D
	if arena == null or not bool(fm.get("active")):
		return
	var action := str(ev.get("action", "attack_light"))
	var attacker_id := str(ev.get("attacker_id", ""))
	var target_id := str(ev.get("target_id", ""))
	var target_kind := str(ev.get("target_kind", "player"))
	var dmg := float(ev.get("damage", 0.0))
	var missed := bool(ev.get("missed", false))
	var hit_kind := "melee"
	if action == "power_up":
		hit_kind = "skill"
	elif action in ["attack_heavy", "goku_heavy", "goku_gold_slash", "atomic_blast", "kamehameha", "genki"]:
		hit_kind = "heavy"

	var player_max_hp: float = float(fm.get("player_max_hp"))
	var player_max_mana: float = float(fm.get("player_max_mana"))
	var hit_shake_mul: float = float(fm.get("HIT_SHAKE_SCALE_MUL"))
	var def_exp_sc: float = float(fm.get("DEFAULT_EXPLOSION_SCALE"))

	if attacker_id == local_uid and ev.has("attacker_mana"):
		var srv_mp := clampf(float(ev["attacker_mana"]), 0.0, player_max_mana)
		fm.set("_last_srv_local_mana", srv_mp)
		if float(fm.get("_local_mana_grace_s")) <= 0.0:
			fm.set("player_mana", srv_mp)
			fm.player_state_changed.emit()

	if missed:
		if target_kind == "player" and target_id == local_uid and bool(fm.get("player_spawned")) and arena.player_node != null:
			fm.call("spawn_miss_popup", fm.call("_get_player_core_pos"))
			return
		var miss_remote: Dictionary = fm.get("remote_player_slots")
		var miss_slot: Dictionary = miss_remote.get(target_id, {}) if target_kind == "player" else fm.call("_find_slot_by_id", target_id)
		if not miss_slot.is_empty() and is_instance_valid(miss_slot.get("node")):
			fm.call("spawn_miss_popup", fm.call("_get_slot_core_pos", miss_slot))
		return

	if target_kind == "player" and target_id == local_uid and bool(fm.get("player_spawned")) and arena.player_node != null:
		var fx_pos: Vector2 = fm.call("_get_player_core_pos")
		fm.set("player_hit_flash_s", 0.19)
		fm.set("player_hit_shake_s", 0.09 * hit_shake_mul)
		fm.call("_spawn_hit_impact_fx", fx_pos, hit_kind, "-%d" % int(round(dmg)), Color(1.0, 0.30, 0.28, 1.0), Vector2.RIGHT)
		if action == "power_up":
			fm.call("_spawn_powerup_explosion", fx_pos, def_exp_sc)
		elif action in ["atomic_blast", "kamehameha"]:
			fm.call("_spawn_skill_explosion_33", fx_pos, 1.2 if action == "kamehameha" else 1.05)
		elif action == "genki":
			fm.call("_spawn_genki_explosion_fx", fx_pos, 1.0)
		elif action == "flurry_kick":
			fm.call("apply_hard_stun_to_player", 1.6)
		elif action == "bukadai":
			fm.call("apply_hard_stun_to_player", 2.0)
		if ev.has("target_hp"):
			var new_hp := clampf(float(ev["target_hp"]), 0.0, player_max_hp)
			fm.set("player_hp", new_hp)
			fm.set("_last_srv_local_hp", new_hp)
			if new_hp <= 0.0 and not bool(fm.get("player_dead")):
				fm.set("player_dead", true)
				fm.set("player_respawn_timer_s", float(fm.get("RESPAWN_PLAYER_DELAY_S")))
				fm.call("cancel_genki_on_player_death")
				fm.call("clear_all_tapion_marks")
				if arena.player_node != null:
					if arena.player_node.has_method(&"cancel_antamina_interrupt"):
						arena.player_node.call(&"cancel_antamina_interrupt")
					if bool(fm.call("_is_hero_songoku_node", arena.player_node)):
						arena.player_node.set("flight_state", "falling")
						arena.player_node.set("hover_timer_s", 0.0)
						arena.player_node.call(&"step_combat_move_frame", 0.0, 0)
					var kspr3 := arena.player_node.get_node_or_null("Sprite") as AnimatedSprite2D
					if kspr3 != null:
						kspr3.position.y = 0.0
					arena.call("_play_fighter_clip", arena.player_node, "ko")
		fm.player_state_changed.emit()
		return

	var remote_slots: Dictionary = fm.get("remote_player_slots")
	var tgt_slot: Dictionary = remote_slots.get(target_id, {}) if target_kind == "player" else fm.call("_find_slot_by_id", target_id)
	if not tgt_slot.is_empty() and is_instance_valid(tgt_slot.get("node")):
		if target_kind == "monster" and attacker_id == local_uid:
			if ev.has("target_hp"):
				tgt_slot["_last_srv_hp"] = maxf(0.0, float(ev["target_hp"]))
			if ev.has("target_alive"):
				tgt_slot["_last_srv_alive"] = bool(ev["target_alive"])
			return
		var fx_pos2: Vector2 = fm.call("_get_slot_core_pos", tgt_slot)
		tgt_slot["hit_flash_s"] = 0.16
		tgt_slot["hit_shake_s"] = 0.12 * hit_shake_mul
		if ev.has("target_hp"):
			tgt_slot["hp"] = maxf(0.0, float(ev["target_hp"]))
			tgt_slot["_last_srv_hp"] = float(tgt_slot["hp"])
		var dmg_col := Color(0.40, 0.94, 1.0, 1.0) if hit_kind == "skill" else Color(1.0, 0.92, 0.28, 1.0)
		fm.call("_spawn_hit_impact_fx", fx_pos2, hit_kind, "-%d" % int(round(dmg)) if dmg > 0.0 else "", dmg_col, Vector2.RIGHT)
		if action == "power_up" and attacker_id != local_uid:
			fm.call("_spawn_powerup_explosion", fx_pos2, def_exp_sc)
		elif action in ["atomic_blast", "kamehameha"] and attacker_id != local_uid:
			fm.call("_spawn_skill_explosion_33", fx_pos2, 1.2 if action == "kamehameha" else 1.05)
		elif action == "genki" and attacker_id != local_uid:
			fm.call("_spawn_genki_explosion_fx", fx_pos2, 1.0)
		if float(tgt_slot.get("hp", 1.0)) <= 0.0 and not bool(tgt_slot.get("is_remote_player", false)) and bool(tgt_slot.get("alive", false)):
			tgt_slot["_last_srv_alive"] = false
			fm.call("_kill_slot_monster", tgt_slot)
