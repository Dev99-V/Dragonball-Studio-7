class_name BudokaiVipBoothLayer
extends Node2D
## Renders the elevated Budokai Tournament VIP Booth NPCs (`Satan` & `BLV`) BEHIND
## a crystal-clear foreground glass + balcony railing overlay (`vip_glass_overlay.png`).
## All NPC SpriteFrames use Nearest filtering @ 60Hz ticks with Combined 1-Layer atlases.

var _npc_nodes: Array[Dictionary] = []
var _glass_sprite: Sprite2D = null
var _spec_back_sprite: Sprite2D = null
var _spec_rail_sprite: Sprite2D = null
var _active: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(cfg: Dictionary, glass_tex: Texture2D) -> void:
	clear_vip_booth()
	if cfg.is_empty() or not bool(cfg.get("enabled", false)):
		visible = false
		return

	var raw_npcs: Variant = cfg.get("npcs", [])
	if raw_npcs is Array:
		for item in (raw_npcs as Array):
			if not (item is Dictionary):
				continue
			var nd := item as Dictionary
			var tres_path := str(nd.get("tres_res_path", "")).strip_edges()
			if tres_path.is_empty() or not ResourceLoader.exists(tres_path):
				continue
			var sf := ResourceLoader.load(tres_path) as SpriteFrames
			if sf == null:
				continue
			var clip_name := str(nd.get("clip", "idle"))
			if not sf.has_animation(clip_name):
				var anims := sf.get_animation_names()
				if anims.is_empty():
					continue
				clip_name = str(anims[0])
			var anim := AnimatedSprite2D.new()
			anim.name = "VipNpc_%s" % str(nd.get("id", str(_npc_nodes.size())))
			anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			anim.sprite_frames = sf
			anim.centered = false
			var anc: Array = nd.get("anchor_px", [80.0, 144.0])
			if anc.size() >= 2:
				anim.offset = Vector2(-float(anc[0]), -float(anc[1]))
			var pos_arr: Array = nd.get("pos", [1200.0, 534.0])
			if pos_arr.size() >= 2:
				anim.position = Vector2(float(pos_arr[0]), float(pos_arr[1]))
			var sc := clampf(float(nd.get("scale", 0.72)), 0.15, 3.0)
			anim.scale = Vector2(sc, sc)
			anim.flip_h = bool(nd.get("flip_h", false))
			anim.z_index = int(nd.get("z_index", -16))
			add_child(anim)
			anim.play(clip_name)
			_npc_nodes.append({
				"id": str(nd.get("id", "")),
				"display_name": str(nd.get("display_name", "")),
				"clip": clip_name,
				"frame_count": sf.get_frame_count(clip_name),
				"node": anim,
			})

	if glass_tex != null:
		_glass_sprite = Sprite2D.new()
		_glass_sprite.name = "VipTransparentGlassOverlay"
		_glass_sprite.texture = glass_tex
		_glass_sprite.centered = false
		_glass_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var gpos: Array = cfg.get("glass_overlay_pos", [985.0, 405.0])
		if gpos.size() >= 2:
			_glass_sprite.position = Vector2(float(gpos[0]), float(gpos[1]))
		_glass_sprite.z_index = int(cfg.get("glass_overlay_z_index", -15))
		add_child(_glass_sprite)

	# Mount the 2 special upper spectator balconies (Left & Right of VIP dome, crisp Nearest!)
	var sb_cfg: Variant = cfg.get("spectator_balconies", {})
	if sb_cfg is Dictionary and bool((sb_cfg as Dictionary).get("enabled", false)):
		var sb := sb_cfg as Dictionary
		var sb_pos_arr: Array = sb.get("overlay_pos", [456.0, 418.0])
		var sb_pos := Vector2(float(sb_pos_arr[0]), float(sb_pos_arr[1])) if sb_pos_arr.size() >= 2 else Vector2(456.0, 418.0)
		var back_path := str(sb.get("backdrop_overlay_res_path", "")).strip_edges()
		if not back_path.is_empty() and ResourceLoader.exists(back_path):
			var back_tex := ResourceLoader.load(back_path) as Texture2D
			if back_tex != null:
				_spec_back_sprite = Sprite2D.new()
				_spec_back_sprite.name = "SpectatorBalconiesBackdrop"
				_spec_back_sprite.texture = back_tex
				_spec_back_sprite.centered = false
				_spec_back_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_spec_back_sprite.position = sb_pos
				_spec_back_sprite.z_index = int(sb.get("back_z_index", -17))
				add_child(_spec_back_sprite)
		var rail_path := str(sb.get("front_rail_overlay_res_path", "")).strip_edges()
		if not rail_path.is_empty() and ResourceLoader.exists(rail_path):
			var rail_tex := ResourceLoader.load(rail_path) as Texture2D
			if rail_tex != null:
				_spec_rail_sprite = Sprite2D.new()
				_spec_rail_sprite.name = "SpectatorBalconiesFrontRail"
				_spec_rail_sprite.texture = rail_tex
				_spec_rail_sprite.centered = false
				_spec_rail_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_spec_rail_sprite.position = sb_pos
				_spec_rail_sprite.z_index = int(sb.get("front_rail_z_index", -15))
				add_child(_spec_rail_sprite)

	_active = (not _npc_nodes.is_empty()) or (_glass_sprite != null)
	visible = _active


func clear_vip_booth() -> void:
	for rec in _npc_nodes:
		var n := rec.get("node", null) as Node
		if n != null and is_instance_valid(n):
			n.queue_free()
	_npc_nodes.clear()
	if _glass_sprite != null and is_instance_valid(_glass_sprite):
		_glass_sprite.queue_free()
	_glass_sprite = null
	if _spec_back_sprite != null and is_instance_valid(_spec_back_sprite):
		_spec_back_sprite.queue_free()
	_spec_back_sprite = null
	if _spec_rail_sprite != null and is_instance_valid(_spec_rail_sprite):
		_spec_rail_sprite.queue_free()
	_spec_rail_sprite = null
	_active = false
	visible = false


func get_vip_booth_states() -> Dictionary:
	if not _active:
		return {}
	var npcs_out: Array[Dictionary] = []
	for rec in _npc_nodes:
		var anim := rec.get("node", null) as AnimatedSprite2D
		if anim == null or not is_instance_valid(anim):
			continue
		npcs_out.append({
			"id": str(rec.get("id", "")),
			"display_name": str(rec.get("display_name", "")),
			"clip": str(anim.animation),
			"frame": int(anim.frame),
			"frame_count": int(rec.get("frame_count", 0)),
			"playing": anim.is_playing(),
			"pos": anim.position,
			"z_index": int(anim.z_index),
		})
	return {
		"active": _active,
		"npc_count": npcs_out.size(),
		"has_glass_overlay": _glass_sprite != null and is_instance_valid(_glass_sprite),
		"glass_z_index": int(_glass_sprite.z_index) if (_glass_sprite != null and is_instance_valid(_glass_sprite)) else 0,
		"npcs": npcs_out,
	}
