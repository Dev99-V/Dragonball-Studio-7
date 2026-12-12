class_name WorldMapRegistry
extends RefCounted
## Single-Source-of-Truth data-driven world map registry loader shared by
## Client (`ArenaSandbox.gd`) and Phase 1 Authoritative Server (`headless_zone_server.gd`).
## Reads `res://assets/maps/world_registry.json` and each map's `arena-stage.json` / `terrain.json`
## so scaling from 4 maps to 35+ maps requires ZERO hardcoded map_id branches.

const REGISTRY_JSON_PATH := "res://assets/maps/world_registry.json"
const TerrainGeometryScript := preload("res://scenes/runtime/TerrainGeometry.gd")

static var _cached_doc: Dictionary = {}
static var _cached_maps_by_id: Dictionary = {}


static func clear_cache() -> void:
	_cached_doc.clear()
	_cached_maps_by_id.clear()


static func _read_json_dict(res_path: String) -> Dictionary:
	if res_path.is_empty() or not FileAccess.file_exists(res_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(res_path))
	return parsed if parsed is Dictionary else {}


static func load_registry(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _cached_doc.is_empty():
		return _cached_doc
	_cached_doc = _read_json_dict(REGISTRY_JSON_PATH)
	_cached_maps_by_id.clear()
	var raw_maps: Variant = _cached_doc.get("maps", [])
	if raw_maps is Array:
		for item in raw_maps:
			if item is Dictionary:
				var mid := str(item.get("map_id", "")).strip_edges()
				if not mid.is_empty():
					_cached_maps_by_id[mid] = item
	return _cached_doc


static func get_default_map_id() -> String:
	var doc := load_registry()
	var def_id := str(doc.get("default_map_id", "rocky_plateau")).strip_edges()
	return def_id if not def_id.is_empty() else "rocky_plateau"


static func get_maps() -> Array[Dictionary]:
	var doc := load_registry()
	var out: Array[Dictionary] = []
	var raw_maps: Variant = doc.get("maps", [])
	if raw_maps is Array:
		for item in raw_maps:
			if item is Dictionary and not str(item.get("map_id", "")).strip_edges().is_empty():
				out.append(item)
	return out


static func has_map(map_id: String) -> bool:
	load_registry()
	return _cached_maps_by_id.has(map_id.strip_edges())


static func get_map_entry(map_id: String) -> Dictionary:
	load_registry()
	var key := map_id.strip_edges()
	if _cached_maps_by_id.has(key):
		return _cached_maps_by_id[key]
	var def_id := get_default_map_id()
	if _cached_maps_by_id.has(def_id):
		return _cached_maps_by_id[def_id]
	return {}


static func resolve_map_paths(map_id: String) -> Array[String]:
	var entry := get_map_entry(map_id)
	if not entry.is_empty():
		var sp := str(entry.get("stage_json_path", "")).strip_edges()
		var tp := str(entry.get("terrain_json_path", "")).strip_edges()
		if not sp.is_empty() and not tp.is_empty():
			return [sp, tp]
	return [
		"res://assets/maps/rocky_plateau/arena-stage.json",
		"res://assets/maps/rocky_plateau/terrain.json",
	]


static func load_server_map_geometry(map_id: String) -> Dictionary:
	var entry := get_map_entry(map_id)
	var mid := str(entry.get("map_id", map_id)).strip_edges()
	var paths := resolve_map_paths(mid)
	var stage_doc := _read_json_dict(paths[0])
	var terrain_doc := _read_json_dict(paths[1])
	var gp: Dictionary = stage_doc.get("gameplay", {}) if stage_doc.get("gameplay", {}) is Dictionary else {}
	var map_cfg: Dictionary = stage_doc.get("map", {}) if stage_doc.get("map", {}) is Dictionary else {}
	var ext_cfg: Dictionary = map_cfg.get("extended_map", {}) if map_cfg.get("extended_map", {}) is Dictionary else {}
	var wb: Dictionary = ext_cfg.get("world_bounds", {}) if (not ext_cfg.is_empty() and ext_cfg.get("world_bounds", {}) is Dictionary) else (map_cfg.get("world_bounds", {}) if map_cfg.get("world_bounds", {}) is Dictionary else {})

	var ground_y := float(gp.get("ground_y", entry.get("default_ground_y", 840.0)))
	var left_x := float(wb.get("left_x", -240.0))
	var right_x := float(wb.get("right_x", 6360.0))
	var bounds_arr: Variant = entry.get("walkable_bounds_x", gp.get("walkable_bounds_x", [left_x + 24.0, right_x - 24.0]))
	var min_x := left_x + 24.0
	var max_x := right_x - 24.0
	if bounds_arr is Array and (bounds_arr as Array).size() >= 2:
		min_x = float(bounds_arr[0])
		max_x = float(bounds_arr[1])

	var spawn_x := float(entry.get("default_spawn_x", gp.get("player_spawn_x", 560.0)))
	var has_spawn_y := entry.has("default_spawn_y") or gp.has("player_spawn_y")
	var spawn_y := float(entry.get("default_spawn_y", gp.get("player_spawn_y", ground_y))) if has_spawn_y else -999999.0
	var flight_cfg: Dictionary = gp.get("flight", {}) if gp.get("flight", {}) is Dictionary else {}
	var min_y := float(entry.get("min_flight_y", flight_cfg.get("min_y", 40.0)))
	var max_y := float(entry.get("max_ground_y", 1060.0))
	var monsters_enabled := bool(entry.get("monsters_enabled", stage_doc.get("monsters_enabled", false)))
	var peaceful_zone := bool(entry.get("peaceful_zone", stage_doc.get("peaceful_zone", false)))
	var zoned := bool(entry.get("zoned", true))
	var personal_instance := bool(entry.get("personal_instance", false))
	var zone_count := 1 if personal_instance else maxi(1, int(entry.get("zone_count", 20 if zoned else 1)))
	var max_players_per_zone := 1 if personal_instance else maxi(1, int(entry.get("max_players_per_zone", 20)))
	var idle_zone_hibernation := bool(entry.get("idle_zone_hibernation", true))
	var non_zoned_reason := str(entry.get("non_zoned_reason", ""))
	var rain_ext: Variant = ext_cfg.get("ambient_rain", {})
	var stage_acc_debuff := float((rain_ext as Dictionary).get("accuracy_debuff_pct", 0.0)) if (rain_ext is Dictionary and bool((rain_ext as Dictionary).get("enabled", false))) else 0.0
	var accuracy_debuff_pct := clampf(float(entry.get("accuracy_debuff_pct", stage_acc_debuff)), 0.0, 50.0)

	var floor_profile: Array[Dictionary] = []
	var raw_prof: Variant = null
	var g_doc: Variant = terrain_doc.get("ground", {})
	if g_doc is Dictionary and g_doc.has("floor_profile"):
		raw_prof = g_doc.get("floor_profile")
	if raw_prof == null and gp.has("floor_profile"):
		raw_prof = gp.get("floor_profile")
	if raw_prof is Array:
		for kn in raw_prof:
			if kn is Dictionary and kn.has("x") and kn.has("y"):
				var knot_d := {"x": float(kn["x"]), "y": float(kn["y"])}
				if bool(kn.get("walkable", false)):
					knot_d["walkable"] = true
				floor_profile.append(knot_d)
		floor_profile.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["x"]) < float(b["x"])
		)

	var platforms: Array = []
	var raw_plats: Variant = terrain_doc.get("platforms", [])
	if raw_plats is Array:
		for pl in raw_plats:
			if pl is Dictionary:
				platforms.append((pl as Dictionary).duplicate(true))

	var step_configs: Array[Dictionary] = []
	var raw_steps: Variant = ext_cfg.get("steps", [])
	if raw_steps is Array:
		for st in raw_steps:
			if st is Dictionary:
				step_configs.append({
					"drop_x": float(st.get("drop_x", 0.0)),
					"wall_x": float(st.get("wall_x", 0.0)),
					"drop_y": float(st.get("drop_y", 0.0)),
				})

	var has_ext := not step_configs.is_empty()
	var built: Dictionary = TerrainGeometryScript.build_sections_and_specs(
		has_ext, left_x, right_x, ground_y, step_configs, floor_profile
	)
	var specs: Array[Dictionary] = built.get("specs", [])

	return {
		"map_id": mid,
		"display_name": str(entry.get("display_name", stage_doc.get("display_name", mid))),
		"left_x": left_x,
		"right_x": right_x,
		"min_x": min_x,
		"max_x": max_x,
		"spawn_x": spawn_x,
		"spawn_y": spawn_y,
		"ground_y": ground_y,
		"min_y": min_y,
		"max_y": max_y,
		"monsters_enabled": monsters_enabled,
		"peaceful_zone": peaceful_zone,
		"zoned": zoned,
		"personal_instance": personal_instance,
		"zone_count": zone_count,
		"max_players_per_zone": max_players_per_zone,
		"idle_zone_hibernation": idle_zone_hibernation,
		"non_zoned_reason": non_zoned_reason,
		"accuracy_debuff_pct": accuracy_debuff_pct,
		"has_ext": has_ext,
		"floor_profile": floor_profile,
		"step_configs": step_configs,
		"specs": specs,
		"platforms": platforms,
	}


static func load_all_server_map_geometries() -> Dictionary:
	var out: Dictionary = {}
	for entry in get_maps():
		var mid := str(entry.get("map_id", "")).strip_edges()
		if not mid.is_empty():
			out[mid] = load_server_map_geometry(mid)
	return out


static func surface_y_for_geometry(geo: Dictionary, world_x: float) -> float:
	if geo.is_empty():
		return 840.0
	return TerrainGeometryScript.terrain_surface_y_at(
		world_x,
		geo.get("floor_profile", []),
		bool(geo.get("has_ext", false)),
		geo.get("step_configs", []),
		float(geo.get("ground_y", 840.0))
	)


static func blocks_segment_for_geometry(geo: Dictionary, from_pos: Vector2, to_pos: Vector2) -> bool:
	if geo.is_empty():
		return false
	var specs_typed: Array[Dictionary] = []
	var raw_specs: Variant = geo.get("specs", [])
	if raw_specs is Array:
		for sp in raw_specs:
			if sp is Dictionary:
				specs_typed.append(sp)
	return TerrainGeometryScript.terrain_blocks_segment(
		from_pos,
		to_pos,
		geo.get("floor_profile", []),
		specs_typed,
		bool(geo.get("has_ext", false)),
		geo.get("step_configs", []),
		float(geo.get("ground_y", 840.0)),
		geo.get("platforms", [])
	)
