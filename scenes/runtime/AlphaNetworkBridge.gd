class_name AlphaNetworkBridge
extends RefCounted
## Encapsulates Alpha WSS session stepping, exponential reconnect backoff, auth_rejected stop,
## and 20Hz intent publishing extracted from ArenaSandbox.gd.


static func step_network(arena: Node2D, delta: float, move_dir: int = 0) -> void:
	if not bool(arena.get("alpha_session_active")):
		return
	var tr: Variant = arena.get("net_transport")
	var zs: Variant = arena.get("zone_sync")
	if tr == null or zs == null:
		return
	tr.poll_events()
	var fm: Variant = arena.get("field_manager")
	if fm != null and bool(fm.get("active")):
		fm.step_remote_players(delta)
	if not bool(tr.is_connected_state):
		if bool(arena.get("_net_auth_rejected")) or int(arena.get("_net_reconnect_attempts")) >= 8:
			return
		var is_connecting_now := bool(tr.get("_connecting")) if tr.get("_connecting") != null else false
		var profile: Dictionary = arena.get("alpha_session_profile")
		if not is_connecting_now and not profile.is_empty():
			var accum: float = float(arena.get("_net_reconnect_accum_s")) + delta
			var backoff: float = float(arena.get("_net_reconnect_backoff_s"))
			if accum >= backoff:
				arena.set("_net_reconnect_accum_s", 0.0)
				arena.set("_net_reconnect_attempts", int(arena.get("_net_reconnect_attempts")) + 1)
				arena.set("_net_reconnect_backoff_s", minf(30.0, backoff * 2.0))
				var ws_url := str(profile.get("ws_url", ""))
				var jwt := str(profile.get("access_token", ""))
				if not ws_url.is_empty() and not jwt.is_empty():
					zs.reset_session()
					tr.connect_to_zone(ws_url, zs.current_map_id, zs.current_zone_id, jwt)
			else:
				arena.set("_net_reconnect_accum_s", accum)
		return
	arena.set("_net_reconnect_accum_s", 0.0)
	if zs.is_ready_to_play():
		arena.set("_net_reconnect_backoff_s", 3.0)
		arena.set("_net_reconnect_attempts", 0)
	var pnode := arena.get("player_node") as Node2D
	if pnode == null or not zs.is_ready_to_play() or zs.current_map_id != str(arena.get("current_map_id")):
		return
	var pspr := pnode.get_node_or_null("Sprite") as AnimatedSprite2D
	var cur_act := String(pspr.animation) if pspr != null else "idle"
	var intent_accum: float = float(arena.get("_net_intent_accum_s")) + delta
	if intent_accum >= 0.05 or cur_act != str(arena.get("_last_sent_action")):
		arena.set("_net_intent_accum_s", 0.0)
		arena.set("_last_sent_action", cur_act)
		zs.send_player_intent(
			pnode.position,
			move_dir,
			cur_act,
			pnode.scale.x < 0.0,
			{"character_id": str(arena.get("active_character_id")), "pk_tan_sat": bool(arena.get("pk_tan_sat_enabled"))}
		)
	else:
		arena.set("_net_intent_accum_s", intent_accum)
