class_name CombatBalanceRegistry
extends RefCounted
## Single Source of Truth (SSOT) loader for `res://assets/config/character_balance.json`.
## Shared by Godot 4 Client (`SaiyanHeroFighter2D`, `TapionHeroFighter2D`, `FieldCombatManager`, `ArenaSandbox`)
## and Godot 4 Headless Dedicated Server (`server/headless_zone_server.gd`).

const BALANCE_PATH := "res://assets/config/character_balance.json"

static var _loaded: bool = false
static var _data: Dictionary = {}


static func reload() -> Dictionary:
	_loaded = false
	return get_data()


static func get_data() -> Dictionary:
	if _loaded:
		return _data
	_loaded = true
	_data = {}
	if not FileAccess.file_exists(BALANCE_PATH):
		return _data
	var f := FileAccess.open(BALANCE_PATH, FileAccess.READ)
	if f == null:
		return _data
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_data = parsed
	return _data


static func get_global_float(key: String, fallback: float) -> float:
	var g: Variant = get_data().get("global", {})
	if g is Dictionary and g.has(key):
		return float(g[key])
	return fallback


static func get_character(character_id: String) -> Dictionary:
	var chars: Variant = get_data().get("characters", {})
	if chars is Dictionary and chars.has(character_id):
		var c: Variant = chars[character_id]
		if c is Dictionary:
			return c
	return {}


static func get_base_stat(character_id: String, key: String, fallback: float) -> float:
	var c := get_character(character_id)
	var b: Variant = c.get("base_stats", {})
	if b is Dictionary and b.has(key):
		return float(b[key])
	return fallback


static func get_movement_stat(character_id: String, key: String, fallback: float) -> float:
	var c := get_character(character_id)
	var m: Variant = c.get("movement", {})
	if m is Dictionary and m.has(key):
		return float(m[key])
	return fallback


static func get_skill_stat(character_id: String, skill_id: String, key: String, fallback: float) -> float:
	var c := get_character(character_id)
	var skills: Variant = c.get("skills", {})
	if skills is Dictionary and skills.has(skill_id):
		var s: Variant = skills[skill_id]
		if s is Dictionary and s.has(key):
			return float(s[key])
	return fallback


static func get_skill_int(character_id: String, skill_id: String, key: String, fallback: int) -> int:
	return int(round(get_skill_stat(character_id, skill_id, key, float(fallback))))


static func get_action_specs(fallback: Dictionary = {}) -> Dictionary:
	var raw: Variant = get_data().get("action_specs", {})
	if raw is Dictionary and not raw.is_empty():
		return raw
	return fallback


static func get_monster_stats(character_id: String, fallback: Dictionary) -> Dictionary:
	var c := get_character(character_id)
	if c.is_empty():
		return fallback.duplicate(true)
	var out := fallback.duplicate(true)
	var b: Variant = c.get("base_stats", {})
	if b is Dictionary:
		if b.has("max_hp"):
			out["hp"] = float(b["max_hp"])
		if b.has("max_stamina"):
			out["stamina"] = float(b["max_stamina"])
	var m: Variant = c.get("movement", {})
	if m is Dictionary and m.has("flying"):
		out["flying"] = bool(m["flying"])
	var sk: Variant = c.get("skills", {})
	if sk is Dictionary:
		if sk.get("attack_light") is Dictionary and sk["attack_light"].has("default_dmg"):
			out["light_dmg"] = float(sk["attack_light"]["default_dmg"])
		if sk.get("attack_heavy") is Dictionary and sk["attack_heavy"].has("default_dmg"):
			out["heavy_dmg"] = float(sk["attack_heavy"]["default_dmg"])
		if sk.get("power_up") is Dictionary and sk["power_up"].has("default_dmg"):
			out["power_dmg"] = float(sk["power_up"]["default_dmg"])
	return out
