class_name ArenaSandbox
extends Node2D

signal logout_requested()
## Official DR7-Studio 16:9 (1920x1080) Landscape Mobile Arena Scene.
## Reads `res://assets/maps/rocky_plateau/arena-stage.json` and `res://assets/roster.json`
## directly so Godot 4 builds (Editor, Headless, Android APK, iOS IPA) and localhost:8080
## maintain exact 1:1 coordinate, scale, and visual parity.

const STAGE_JSON_PATH := "res://assets/maps/rocky_plateau/arena-stage.json"
const TERRAIN_JSON_PATH := "res://assets/maps/rocky_plateau/terrain.json"
const EXTENDED_MAP_PATH := "res://assets/maps/rocky_plateau/rocky-plateau-extended-4steps.png"
const FOREGROUND_PLANTED_TREES_PATH := "res://assets/maps/rocky_plateau/rocky-plateau-foreground-trees.png"
const FOREGROUND_TREES_PATH := "res://assets/maps/rocky_plateau/rocky-plateau-foreground-trees.png"
const FOREGROUND_TREES_COMPLETE_PATH := "res://assets/maps/rocky_plateau/rocky-plateau-foreground-trees.png"
const MAP_LEFT_X := -240.0
const MAP_RIGHT_X := 6360.0
const MAP_TOP_Y := -210.0
const MAP_BOTTOM_Y := 1140.0
const MAP_JOIN_X := 2160.0
const STEP_ONE_X := 2850.0
const STEP_ONE_WALL_X := 2876.0
const STEP_TWO_X := 3695.0
const STEP_TWO_WALL_X := 3724.0
const STEP_THREE_X := 4740.0
const STEP_THREE_WALL_X := 4778.0
const STEP_FOUR_X := 5560.0
const STEP_FOUR_WALL_X := 5582.0
const STEP_ONE_DROP_Y := 50.0
const STEP_TWO_DROP_Y := 105.0
const STEP_THREE_DROP_Y := 135.0
const STEP_FOUR_DROP_Y := 190.0
const ROSTER_JSON_PATH := "res://assets/roster.json"
const REVIEW_ROSTER_JSON_PATH := "res://review/review-roster.json"
const BODY_SILHOUETTES_JSON_PATH := "res://assets/body_silhouettes.json"
const Z_LAYER_MONSTER := 10
const Z_LAYER_HERO := 20
const Z_LAYER_BOSS := 30
const PLAYER_LIGHT_ATTACK_COOLDOWN_S: float = 0.2
const ShenronSummonScript := preload("res://scenes/ShenronSummon2D.gd")
const DragonBallItemScene := preload("res://scenes/items/DragonBallItem2D.tscn")
const DisplayPolicyScript := preload("res://scenes/runtime/DisplayPolicy.gd")
const I18nManagerScript := preload("res://scenes/runtime/I18nManager.gd")
const PixelRulerModalScript := preload("res://scenes/runtime/PixelRulerModal.gd")
const ArenaThemeScript := preload("res://scenes/runtime/ArenaTheme.gd")
const CombatBalanceRegistryScript := preload("res://scenes/runtime/CombatBalanceRegistry.gd")
const RpgUiKitScript := preload("res://scenes/runtime/RpgUiKit.gd")
const GameMainMenuModalScript := preload("res://scenes/runtime/GameMainMenuModal.gd")
const DebugModModalScript := preload("res://scenes/runtime/DebugModModal.gd")
const WorldMapModalScript := preload("res://scenes/runtime/WorldMapModal.gd")
const MobileActionPadScript := preload("res://scenes/runtime/MobileActionPad.gd")
const FieldCombatManagerScript := preload("res://scenes/runtime/FieldCombatManager.gd")
const TerrainGeometryScript := preload("res://scenes/runtime/TerrainGeometry.gd")
const WorldMapRegistryScript := preload("res://scenes/runtime/WorldMapRegistry.gd")
const CameraFollowControllerScript := preload("res://scenes/runtime/CameraFollowController.gd")
const MapPortalControllerScript := preload("res://scenes/runtime/MapPortalController.gd")
const AmbientTrafficLayerScript := preload("res://scenes/runtime/AmbientTrafficLayer.gd")
const AmbientCrowdLayerScript := preload("res://scenes/runtime/AmbientCrowdLayer.gd")
const AmbientSmokeLayerScript := preload("res://scenes/runtime/AmbientSmokeLayer.gd")
const AmbientRainLayerScript := preload("res://scenes/runtime/AmbientRainLayer.gd")
const AmbientElectricArcLayerScript := preload("res://scenes/runtime/AmbientElectricArcLayer.gd")
const AmbientFireLayerScript := preload("res://scenes/runtime/AmbientFireLayer.gd")
const AmbientLightningLayerScript := preload("res://scenes/runtime/AmbientLightningLayer.gd")
const AmbientSandstormLayerScript := preload("res://scenes/runtime/AmbientSandstormLayer.gd")
const AmbientOceanLayerScript := preload("res://scenes/runtime/AmbientOceanLayer.gd")
const AmbientFogWaveLayerScript := preload("res://scenes/runtime/AmbientFogWaveLayer.gd")
const AmbientWindDebrisLayerScript := preload("res://scenes/runtime/AmbientWindDebrisLayer.gd")
const FloatingDebrisLayerScript := preload("res://scenes/runtime/FloatingDebrisLayer.gd")
const TiledWaterAnimLayerScript := preload("res://scenes/runtime/TiledWaterAnimLayer.gd")
const ModularPlatformLayerScript := preload("res://scenes/runtime/ModularPlatformLayer.gd")
const BudokaiVipBoothLayerScript := preload("res://scenes/runtime/BudokaiVipBoothLayer.gd")
const BudokaiTournamentControllerScript := preload("res://scenes/runtime/BudokaiTournamentController.gd")
const ForegroundPropsLayerScript := preload("res://scenes/runtime/ForegroundPropsLayer.gd")
const AlphaNetworkBridgeScript := preload("res://scenes/runtime/AlphaNetworkBridge.gd")
const WebSocketTransportScript := preload("res://scenes/net/WebSocketTransport.gd")
const ZoneClientSyncScript := preload("res://scenes/net/ZoneClientSync.gd")
const DragonBallLoadingOverlayScript := preload("res://scenes/ui/DragonBallLoadingOverlay.gd")

var shenron_summon: ShenronSummon2D
var summon_button: Button
var wish_panel: PanelContainer
var wish_notice_label: Label
var _wish_notice_timer_s: float = 0.0
var i18n_manager = null
var _extended_map_res_path: String = EXTENDED_MAP_PATH
var _map_left_x: float = MAP_LEFT_X
var _map_right_x: float = MAP_RIGHT_X
var _map_top_y: float = MAP_TOP_Y
var _map_bottom_y: float = MAP_BOTTOM_Y
var _extended_step_configs: Array[Dictionary] = []
var _active_floor_profile: Array[Dictionary] = []
var _fixed_single_view_map: bool = false
var _foreground_trees_cfg: Dictionary = {}
var _camera_vertical_follow_cfg: Dictionary = {}
var _interactive_water_cfg: Dictionary = {}
var _ambient_traffic_cfg: Dictionary = {}
var _ambient_traffic_layer: Node2D = null
var _ambient_crowd_cfg: Dictionary = {}
var _ambient_crowd_layer: Node2D = null
var _ambient_smoke_cfg: Dictionary = {}
var _ambient_smoke_layer: Node2D = null
var _ambient_rain_cfg: Dictionary = {}
var _ambient_rain_layer: Node2D = null
var _ambient_electric_cfg: Dictionary = {}
var _ambient_electric_layer: Node2D = null
var _ambient_fire_cfg: Dictionary = {}
var _ambient_fire_layer: Node2D = null
var _ambient_lightning_cfg: Dictionary = {}
var _ambient_lightning_layer: Node2D = null
var _ambient_sandstorm_cfg: Dictionary = {}
var _ambient_sandstorm_layer: Node2D = null
var _ambient_ocean_cfg: Dictionary = {}
var _ambient_ocean_layer: Node2D = null
var _ambient_fog_wave_cfg: Dictionary = {}
var _ambient_fog_wave_layer: Node2D = null
var _ambient_wind_debris_cfg: Dictionary = {}
var _ambient_wind_debris_layer: Node2D = null
var _spawn_pipe_climb_elapsed_s: float = 0.0
var _spawn_pipe_climb_duration_s: float = 0.0
var _spawn_pipe_climb_start_offset_y: float = 54.0
var _spawn_pipe_climb_arc_height_px: float = 34.0
var _spawn_pipe_climb_active: bool = false
var _spawn_pipe_climb_landed_dust: bool = false
var env_debuff_badge: PanelContainer = null
var env_debuff_label: Label = null
var _floating_debris_cfg: Dictionary = {}
var _floating_debris_back_layer: Node2D = null
var _floating_debris_front_layer: Node2D = null
var _water_surface_tiled_layer: Node2D = null
var _water_ankle_tiled_layer: Node2D = null
var _modular_platform_layer: Node2D = null
var _vip_booth_cfg: Dictionary = {}
var _vip_booth_layer: Node2D = null
var budokai_tournament = null
var open_menu_button: Button = null
var main_menu_modal: Control = null
var debug_mod_modal: Control = null
var world_map_modal: Control = null
var debug_hud_label_visible: bool = false
var current_zone_index: int = 0
var _foreground_props_cfg: Dictionary = {}
var _foreground_props_layer: Node2D = null
var _water_enabled: bool = false
var _water_min_x: float = 0.0
var _water_max_x: float = 0.0
var _water_bed_y: float = 820.0
var _water_wade_depth_px: float = 6.0
var _water_max_submerge_depth_px: float = 0.0
var _water_spray_min_x: float = 0.0
var _water_spray_max_x: float = 0.0
var _waterfall_river_asset: AnimatedSprite2D = null
var _waterfall_sprite: Sprite2D = null
var _water_surface_sprite: Sprite2D = null
var _water_ankle_rim_sprite: Sprite2D = null
var _water_ripple_overlay: Node2D = null
var _water_splash_tex: Texture2D = null
var _water_anim_elapsed_s: float = 0.0
var _water_spray_accum_s: float = 0.0
var _active_water_ripples: Array = []
var _world_portal_layer: Node2D = null
var _map_loading_layer: CanvasLayer = null
var _shenron_world_layer: CanvasLayer = null
var _shenron_ui_layer: CanvasLayer = null
var _map_loading_overlay: Control = null
var _map_transition_in_progress: bool = false
var _map_transition_cooldown_s: float = 0.0
var _pending_portal_notice_shown: bool = false
var _portal_anim_time_s: float = 0.0
var _portal_click_flash_s: float = 0.0
var _portal_click_flash_side: String = ""
var _arena_camera: Camera2D = null
var _camera_vel_y: float = 0.0
var _bg_left_ext: Sprite2D = null
var _bg_right_ext: Sprite2D = null
var _foreground_trees: Node2D = null
var _foreground_flora: Node2D = null
var _foreground_pillars: Sprite2D = null
var map_transition_header: PanelContainer = null
var map_transition_button: Button = null
var map_transition_title_lbl: Label = null
var map_transition_sub_lbl: Label = null
var _active_transition_side: String = ""
var _active_transition_spec: Dictionary = {}
var _enter_key_was_down: bool = false
var pixel_perfect_enabled: bool = false
var display_layout_info: Dictionary = {}
var net_transport: NetworkTransport = null
var zone_sync: ZoneClientSync = null
var alpha_session_active: bool = false
var alpha_session_profile: Dictionary = {}
var _net_intent_accum_s: float = 0.0
var _net_reconnect_accum_s: float = 0.0
var _net_reconnect_backoff_s: float = 3.0
var _net_reconnect_attempts: int = 0
var _net_auth_rejected: bool = false
var _last_sent_action: String = ""
var logout_button: Button = null
var zone_selector: OptionButton = null
var _zone_selector_syncing: bool = false

const UtilityAIControllerScript := preload("res://scenes/UtilityAIController.gd")

@export var default_character_id: String = "t_rex"

var stage_config: Dictionary = {}
var terrain_config: Dictionary = {}
var terrain_platforms: Array = []
var show_pixel_terrain: bool = true
var _terrain_root: Node2D = null
var _parallax_nodes: Array = []
var _ground_tilemap: TileMapLayer = null
var _dust_fx_layer: Node2D = null
var _dust_fx_tex: Texture2D = null
var _active_dust_fx: Array = []
var _player_drop_timer_s: float = 0.0
var _prev_player_on_ground: bool = true
var _step_dust_accum_px: float = 0.0
var roster_characters: Array = []
var _body_silhouettes: Dictionary = {}
var active_character_id: String = ""
var char_scale: float = 1.75
var enemy_scale: float = 1.75
var ground_y: float = 840.0
var walkable_min_x: float = 140.0
var walkable_max_x: float = 1780.0
var viewport_width: int = 1920
var viewport_height: int = 1080
var player_spawn_x: float = 560.0
var player_spawn_y: float = -999999.0
var dummy_spawn_x: float = 1360.0
var fly_min_y: float = 60.0
var fly_default_y: float = 250.0
var fly_vertical_speed_px_per_s: float = 240.0
var jump_velocity_px_per_s: float = -780.0
var gravity_px_per_s2: float = 2000.0
var show_grid_overlay: bool = false

var enemy_character_id: String = ""
var _enemy_pinned: bool = false
var player_node: Node2D = null
var dummy_node: Node2D = null
var player_vy: float = 0.0
var enemy_vy: float = 0.0
var player_facing_left: bool = false
var enemy_facing_left: bool = true
var utility_ai_enabled: bool = false
var hero_auto_battle_enabled: bool = false
var ai_controller = UtilityAIControllerScript.new()
var ai_last_decision: Dictionary = {}
var _ai_action_clip: String = ""
var _ai_action_timer_s: float = 0.0
var _ai_drum_teleport_relocated: bool = false
var _player_drum_teleport_relocated: bool = false
var player_light_cooldown_s: float = 0.0
var _player_light_clip_active: bool = false
var _enemy_orb_sprite: AnimatedSprite2D = null
var _enemy_orb_active: bool = false
var _enemy_orb_dir: float = 1.0
var _enemy_orb_elapsed_s: float = 0.0
var _enemy_orb_spawned_for_cast: bool = false
var _hero_skill_bar: HBoxContainer = null
var _role_mode_label: Label = null
var _player_select_opt: OptionButton = null
var _enemy_select_opt: OptionButton = null
var _hud_syncing: bool = false
var _player_turn_boost_s: float = 0.0
var _ai_turn_boost_s: float = 0.0
var _player_turn_elapsed_s: float = 0.0
var _player_turn_duration_s: float = 0.0
var _player_turn_prev_dir: int = 1
var _ai_turn_elapsed_s: float = 0.0
var _ai_turn_duration_s: float = 0.0
var _ai_turn_prev_dir: int = -1
var _ai_turn_target_left: bool = true
var _char_index: int = 0

var item_drop_enabled: bool = true
var item_drop_ball: int = 0
var item_drop_scale: float = 1.0
var _item_drop_layer: Node2D = null
var _dropped_item_nodes: Array[Node2D] = []
var _next_monster_drop_ball: int = 1
var collected_bag_balls: Array[int] = []
var item_toggle_button: Button = null
var item_drop_test_button: Button = null
var item_pickup_button: Button = null
var ruler_button: Button = null
var ruler_modal: PixelRulerModal = null
var ruler_modal_visible: bool = false
var ruler_pick_mode: bool = false
var ruler_grid_enabled: bool = false
var ruler_has_a: bool = false
var ruler_has_b: bool = false
var ruler_point_a: Vector2 = Vector2.ZERO
var ruler_point_b: Vector2 = Vector2.ZERO
var _ruler_dragging: bool = false
var _ruler_drag_start_screen: Vector2 = Vector2.ZERO
var _ruler_awaiting_b: bool = false
var _t_key_was_down: bool = false
var _tab_key_was_down: bool = false
var _v_key_was_down: bool = false
var _f_key_was_down: bool = false
var _k1_was_down: bool = false
var _k2_was_down: bool = false
var _k3_was_down: bool = false
var _k4_was_down: bool = false
var _k5_was_down: bool = false
var _last_touch_tap_msec: int = -10000
var _flight_vel: Vector2 = Vector2.ZERO
var combat_banner_label: Label = null
var _combat_banner_timer_s: float = 0.0
const COMBAT_BANNER_DURATION_S: float = 0.55

const DEFAULT_HERO_ID: String = "songoku"

var current_map_id: String = "rocky_plateau"
var current_map_peaceful_zone: bool = false
var _peaceful_notice_cooldown_s: float = 0.0
var field_mode_enabled: bool = false
var hud_ui_hidden: bool = false
var hero_immortal_enabled: bool = false
var hero_infinite_mana_enabled: bool = false
var pk_tan_sat_enabled: bool = false
var show_monster_ranges_enabled: bool = false
var field_manager = null
var _field_ambient_flash_node: Node2D = null
var _field_overlay_node: Node2D = null
var _field_back_overlay_node: Node2D = null
var _camera_shake_timer_s: float = 0.0
var _camera_shake_dur_s: float = 0.0
var _camera_shake_amp_px: float = 0.0
var _camera_shake_phase_s: float = 0.0
var mobile_pad = null
var hero_avatar_panel: PanelContainer = null
var hero_avatar_rect: TextureRect = null
var pk_toggle_button: Button = null
var map_switch_button: Button = null
var map_selector: OptionButton = null
var hero_selector: OptionButton = null
var boss_selector: OptionButton = null
var infinite_mana_button: Button = null
var pixel_perfect_button: Button = null
var toggle_hero_button: Button = null
var pad_settings_button: Button = null
var toggle_ui_button: Button = null
var immortal_button: Button = null
var monster_range_button: Button = null
var boss_spawn_button: Button = null
var _hero_selector_syncing: bool = false
var _boss_selector_syncing: bool = false
var _map_selector_syncing: bool = false
var _arena_theme: Theme = null
var _roster_by_id: Dictionary = {}
var _roster_cache_len: int = -1
var _terrain_cache_key: int = 0
var _cached_terrain_sections: Array = []
var _cached_terrain_step_specs: Array[Dictionary] = []
var _hud_tick_div: int = 0
var _last_hud_struct_hash: int = 0

@onready var background_sprite: Sprite2D = get_node_or_null("BackgroundLayer/BackgroundSprite")
@onready var fighters_layer: Node2D = get_node_or_null("FightersLayer")
@onready var hud_label: Label = get_node_or_null("HUDLayer/HudLabel")


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = 60
	i18n_manager = I18nManagerScript.new()
	load_stage_and_roster()
	_apply_stage_layout()
	_setup_camera_and_display_policy()
	_setup_network_client_stub()
	_apply_arena_theme()
	_setup_summon_control()
	_setup_item_controls()
	_setup_touch_hud()
	_setup_ruler_control()
	_setup_field_hud_controls()
	_ensure_field_manager()
	budokai_tournament = BudokaiTournamentControllerScript.new()
	budokai_tournament.setup(self, get_node_or_null("HUDLayer") as CanvasLayer)
	if DisplayServer.get_name() != "headless":
		enable_field_mode(true, true)
	else:
		_refresh_dropped_items()
		if not roster_characters.is_empty():
			var start_id := default_character_id
			if _find_character_entry(start_id).is_empty():
				start_id = str(roster_characters[0].get("character_id", ""))
			select_character(start_id)


func get_language_locale() -> String:
	if i18n_manager == null:
		i18n_manager = I18nManagerScript.new()
	return str(i18n_manager.get_locale())


func set_language_locale(code: String) -> bool:
	if i18n_manager == null:
		i18n_manager = I18nManagerScript.new()
	return bool(i18n_manager.set_locale(code))


func _setup_camera_and_display_policy() -> void:
	if _arena_camera == null and get_viewport() != null:
		_arena_camera = Camera2D.new()
		_arena_camera.name = "ArenaCamera"
		_arena_camera.position = Vector2(float(viewport_width) * 0.5, float(viewport_height) * 0.5)
		_arena_camera.enabled = true
		add_child(_arena_camera)
		_arena_camera.make_current()
	_update_follow_camera()
	var root_win := get_tree().root if get_tree() != null else null
	display_layout_info = DisplayPolicyScript.apply_to_root_window(root_win, pixel_perfect_enabled)
	_update_background_cover()
	_apply_hud_safe_area()
	if root_win != null and not root_win.size_changed.is_connected(_on_root_window_resized):
		root_win.size_changed.connect(_on_root_window_resized)


func _on_root_window_resized() -> void:
	var root_win := get_tree().root if get_tree() != null else null
	display_layout_info = DisplayPolicyScript.apply_to_root_window(root_win, pixel_perfect_enabled)
	_update_background_cover()
	_apply_hud_safe_area()
	if mobile_pad != null and is_instance_valid(mobile_pad):
		mobile_pad.apply_safe_area(display_layout_info)


func set_pixel_perfect_enabled(enabled: bool, sim_win_size: Vector2i = Vector2i.ZERO, sim_safe_rect: Rect2i = Rect2i()) -> Dictionary:
	pixel_perfect_enabled = enabled
	var root_win := get_tree().root if get_tree() != null else null
	display_layout_info = DisplayPolicyScript.apply_to_root_window(root_win, pixel_perfect_enabled, sim_win_size, sim_safe_rect)
	_update_background_cover()
	_apply_hud_safe_area()
	if mobile_pad != null and is_instance_valid(mobile_pad):
		mobile_pad.apply_safe_area(display_layout_info)
	if pixel_perfect_button != null:
		if bool(display_layout_info.get("below_1080p_guard", false)) and pixel_perfect_enabled:
			pixel_perfect_button.text = "Pixel: Guard (<1080p)"
		else:
			pixel_perfect_button.text = "Pixel: Integer" if bool(display_layout_info.get("pixel_perfect_applied", false)) else "Pixel: Fractional"
	return display_layout_info


func apply_device_profile(profile_id: String) -> Dictionary:
	var doc: Dictionary = DisplayPolicyScript.load_device_profiles()
	var prof: Dictionary = DisplayPolicyScript.find_profile(doc, profile_id)
	if prof.is_empty():
		return display_layout_info
	var win_sz := Vector2i(int(prof.get("width_px", viewport_width)), int(prof.get("height_px", viewport_height)))
	var sr: Array = prof.get("safe_area_px", [0, 0, win_sz.x, win_sz.y])
	var safe_rect := Rect2i(int(sr[0]), int(sr[1]), int(sr[2]), int(sr[3])) if sr.size() == 4 else Rect2i(0, 0, win_sz.x, win_sz.y)
	return set_pixel_perfect_enabled(pixel_perfect_enabled, win_sz, safe_rect)


func _setup_network_client_stub() -> void:
	net_transport = WebSocketTransportScript.new()
	zone_sync = ZoneClientSyncScript.new()
	zone_sync.attach_transport(net_transport)


func _apply_arena_theme() -> void:
	_arena_theme = ArenaThemeScript.build_theme()
	if hud_label != null and _arena_theme != null:
		hud_label.theme = _arena_theme
		hud_label.add_theme_font_size_override("font_size", 21)
		hud_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
		hud_label.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10, 0.96))
		hud_label.add_theme_constant_override("outline_size", 3)
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color(0.05, 0.08, 0.16, 0.62)
		pill.border_color = Color(0.75, 0.85, 0.98, 0.34)
		pill.set_border_width_all(1)
		pill.set_corner_radius_all(8)
		pill.content_margin_left = 10
		pill.content_margin_right = 10
		pill.content_margin_top = 4
		pill.content_margin_bottom = 4
		hud_label.add_theme_stylebox_override("normal", pill)


func _ensure_field_manager() -> void:
	if field_manager == null or not is_instance_valid(field_manager):
		field_manager = FieldCombatManagerScript.new()
		field_manager.name = "FieldCombatManager"
		add_child(field_manager)
		field_manager.setup(self)
		field_manager.player_state_changed.connect(_sync_field_pad_state)
		field_manager.pointer_changed.connect(func(_k: String) -> void:
			_sync_field_pad_state()
			if _field_overlay_node != null and is_instance_valid(_field_overlay_node):
				_field_overlay_node.queue_redraw()
		)
	if _field_ambient_flash_node == null or not is_instance_valid(_field_ambient_flash_node):
		# Dedicated area-brightening layer STRICTLY ABOVE background/terrain (-10/-20) and STRICTLY BELOW all monsters (10), heroes (20), bosses (30)!
		_field_ambient_flash_node = Node2D.new()
		_field_ambient_flash_node.name = "FieldAmbientFlashLayer"
		_field_ambient_flash_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_field_ambient_flash_node.z_index = 5
		add_child(_field_ambient_flash_node)
		_field_ambient_flash_node.draw.connect(_on_field_ambient_flash_draw)
	if _field_back_overlay_node == null or not is_instance_valid(_field_back_overlay_node):
		_field_back_overlay_node = Node2D.new()
		_field_back_overlay_node.name = "FieldBackOverlayLayer"
		_field_back_overlay_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_field_back_overlay_node.z_index = Z_LAYER_HERO - 1
		add_child(_field_back_overlay_node)
		_field_back_overlay_node.draw.connect(_on_field_back_overlay_draw)
	if _field_overlay_node == null or not is_instance_valid(_field_overlay_node):
		_field_overlay_node = Node2D.new()
		_field_overlay_node.name = "FieldOverlayLayer"
		_field_overlay_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_field_overlay_node.z_index = 65
		add_child(_field_overlay_node)
		_field_overlay_node.draw.connect(_on_field_overlay_draw)


func _on_field_ambient_flash_draw() -> void:
	if _field_ambient_flash_node == null or not is_instance_valid(_field_ambient_flash_node):
		return
	if field_mode_enabled and field_manager != null and field_manager.active and field_manager.has_method(&"draw_ambient_flash_overlays"):
		field_manager.draw_ambient_flash_overlays(_field_ambient_flash_node)


func trigger_camera_micro_shake(amp_px: float = 5.5, duration_s: float = 0.45) -> void:
	_camera_shake_amp_px = maxf(_camera_shake_amp_px, amp_px)
	_camera_shake_dur_s = maxf(0.05, duration_s)
	_camera_shake_timer_s = maxf(_camera_shake_timer_s, duration_s)


func _step_camera_micro_shake(delta: float) -> void:
	if _camera_shake_timer_s > 0.0:
		_camera_shake_timer_s = maxf(0.0, _camera_shake_timer_s - delta)
		_camera_shake_phase_s += delta
		if _arena_camera != null:
			var decay: float = clampf(_camera_shake_timer_s / maxf(0.05, _camera_shake_dur_s), 0.0, 1.0)
			var amp: float = _camera_shake_amp_px * decay
			_arena_camera.offset = Vector2(
				roundf(sin(_camera_shake_phase_s * 68.0) * amp),
				roundf(cos(_camera_shake_phase_s * 54.0) * amp * 0.72)
			)
		if _camera_shake_timer_s <= 0.0:
			_camera_shake_amp_px = 0.0
			if _arena_camera != null:
				_arena_camera.offset = Vector2.ZERO
	elif _arena_camera != null and _arena_camera.offset != Vector2.ZERO:
		_arena_camera.offset = Vector2.ZERO


func _on_field_back_overlay_draw() -> void:
	if _field_back_overlay_node == null or not is_instance_valid(_field_back_overlay_node):
		return
	if field_mode_enabled and field_manager != null and field_manager.active and field_manager.has_method(&"draw_back_overlays"):
		field_manager.draw_back_overlays(_field_back_overlay_node)


func _on_field_overlay_draw() -> void:
	if _field_overlay_node == null or not is_instance_valid(_field_overlay_node):
		return
	if field_mode_enabled and field_manager != null and field_manager.active:
		field_manager.draw_overlays(_field_overlay_node)


func _setup_touch_hud() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var hud_layer := get_node_or_null("HUDLayer")
	if hud_layer == null:
		return
	mobile_pad = MobileActionPadScript.new()
	mobile_pad.name = "MobileActionPad"
	if _arena_theme != null:
		mobile_pad.theme = _arena_theme
	hud_layer.add_child(mobile_pad)
	mobile_pad.action_triggered.connect(_on_mobile_pad_action)
	mobile_pad.target_cycle_requested.connect(_on_target_cycle_requested)
	if mobile_pad.has_signal(&"auto_battle_toggled"):
		mobile_pad.connect(&"auto_battle_toggled", _on_auto_battle_toggled)
	mobile_pad.apply_safe_area(display_layout_info)


func _collect_clip_names(fighter: Node2D) -> PackedStringArray:
	var out := PackedStringArray()
	if fighter == null:
		return out
	var spr := fighter.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr != null and spr.sprite_frames != null:
		for anim in spr.sprite_frames.get_animation_names():
			out.append(String(anim))
	return out


func _align_player_facing_to_active_move_dir() -> void:
	if player_node == null:
		return
	var dir := 0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or Input.is_action_pressed(&"move_right"):
		dir += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or Input.is_action_pressed(&"move_left"):
		dir -= 1
	if mobile_pad != null and is_instance_valid(mobile_pad) and mobile_pad.analog_dir_x != 0:
		dir = clampi(mobile_pad.analog_dir_x, -1, 1)
	if dir != 0:
		player_facing_left = dir < 0
		player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)


func _on_mobile_pad_action(_slot_id: int, action_id: String) -> void:
	if hero_auto_battle_enabled:
		set_hero_auto_battle(false)
	_on_touch_action(action_id)


func set_hero_auto_battle(enabled: bool) -> void:
	if enabled and current_map_peaceful_zone:
		_notify_peaceful_zone_blocked()
		enabled = false
	hero_auto_battle_enabled = enabled
	if not enabled and field_manager != null:
		field_manager.cancel_auto_approach()
		if field_manager.has_method(&"reset_auto_battle_ki_lock"):
			field_manager.call(&"reset_auto_battle_ki_lock")
	if mobile_pad != null and is_instance_valid(mobile_pad) and mobile_pad.has_method(&"set_auto_battle_enabled"):
		mobile_pad.call(&"set_auto_battle_enabled", enabled)


func is_peaceful_zone_active() -> bool:
	return current_map_peaceful_zone


func _notify_peaceful_zone_blocked() -> void:
	if _peaceful_notice_cooldown_s > 0.0:
		return
	_peaceful_notice_cooldown_s = 1.2
	show_portal_notice("◆ Khu vực Hòa Bình — không thể dùng kỹ năng hay bật PK!", 2.0)


func show_portal_notice(msg: String, duration_s: float = 2.8) -> void:
	if wish_notice_label != null and is_instance_valid(wish_notice_label):
		wish_notice_label.text = msg
		wish_notice_label.visible = not msg.is_empty()
		_wish_notice_timer_s = maxf(0.2, duration_s)


func _on_auto_battle_toggled(enabled: bool) -> void:
	set_hero_auto_battle(enabled)


func _trigger_songoku_auto_transform_on_hit() -> void:
	# Owner A4 rule (2026-11-28): SSJ1 is STRICTLY controlled by manual player toggle only (never auto-activated on hit/AI).
	return


func _on_target_cycle_requested() -> void:
	if field_manager != null and field_manager.active:
		field_manager.cycle_target_pointer()
		_sync_field_pad_state()


func _is_hero_songoku(node: Node) -> bool:
	return node != null and node.has_method(&"is_hero_songoku") and bool(node.call(&"is_hero_songoku"))


func _get_active_move_input_vector() -> Vector2:
	var vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or Input.is_action_pressed(&"move_right"):
		vec.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or Input.is_action_pressed(&"move_left"):
		vec.x -= 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_action_pressed(&"move_up"):
		vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_action_pressed(&"move_down"):
		vec.y += 1.0
	if mobile_pad != null and is_instance_valid(mobile_pad) and mobile_pad.analog_vector.length() > 0.12:
		vec = mobile_pad.analog_vector
	if vec.length() > 1.0:
		vec = vec.normalized()
	return vec


func _trigger_songoku_teleport(move_vec_override: Vector2 = Vector2(999.0, 999.0)) -> bool:
	if not _is_hero_songoku(player_node):
		return false
	if not bool(player_node.call(&"can_attack")):
		return false
	var mv: Vector2 = _get_active_move_input_vector() if move_vec_override.x > 500.0 else move_vec_override
	var is_moving := mv.length() > 0.12
	var sup_y := get_nearest_support_y_below(player_node.position.x, player_node.position.y)
	var is_air := bool(player_node.call(&"is_airborne_flight")) or (player_node.position.y < sup_y - 6.0)
	if is_moving:
		# Case (b): Moving + Teleport -> -25 stamina, 100px directional dash (ground row vs air row)
		if not bool(player_node.call(&"try_consume_stamina", 25.0)):
			return false
		var dash_dir := mv.normalized()
		if absf(dash_dir.x) > 0.15:
			player_facing_left = dash_dir.x < 0.0
			player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)
		player_node.set("pending_teleport_mode", "dash_air" if is_air else "dash_ground")
		player_node.set("pending_teleport_dir", dash_dir)
		player_node.set("pending_teleport_relocated", false)
		player_node.call(&"mark_combat_engaged")
		var clip_b := "teleport_dash_air" if is_air else "teleport_dash_ground"
		return _play_fighter_clip(player_node, clip_b)
	else:
		# Case (a): Standing static + Teleport -> -75 stamina, 20 left 3 frames, blink beside targeted enemy!
		if not bool(player_node.call(&"try_consume_stamina", 75.0)):
			return false
		player_node.set("pending_teleport_mode", "static")
		player_node.set("pending_teleport_dir", Vector2(-1.0 if player_facing_left else 1.0, 0.0))
		player_node.set("pending_teleport_relocated", false)
		player_node.call(&"mark_combat_engaged")
		return _play_fighter_clip(player_node, "teleport")


func _step_songoku_teleport_midclip() -> void:
	if not _is_hero_songoku(player_node):
		return
	if bool(player_node.get("pending_teleport_relocated")):
		return
	var mode := str(player_node.get("pending_teleport_mode"))
	if mode.is_empty():
		return
	var spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr == null:
		return
	var anim := String(spr.animation)
	if mode == "static" and anim == "teleport" and spr.frame >= 1:
		var origin_tele_pos := player_node.position
		player_node.set("pending_teleport_relocated", true)
		player_node.set("pending_teleport_mode", "")
		var relocated := false
		if field_manager != null and field_manager.has_method(&"get_pointed_or_nearest_enemy_pos"):
			var tinfo: Dictionary = field_manager.call(&"get_pointed_or_nearest_enemy_pos")
			if bool(tinfo.get("valid", false)):
				var tpos: Vector2 = tinfo.get("pos", player_node.position)
				var side := -1.0 if player_node.position.x <= tpos.x else 1.0
				var raw_dest_x := clampf(tpos.x + side * 62.0, walkable_min_x, walkable_max_x)
				var p_dims_tele := _get_fighter_solid_collision_dims(active_character_id, char_scale)
				var tele_res := resolve_safe_teleport_pos(
					raw_dest_x, tpos.y, p_dims_tele.x, p_dims_tele.y,
					walkable_min_x, walkable_max_x, bool(player_node.call(&"can_fly")), 36.0
				)
				var dest_x := float(tele_res["x"])
				var dest_y := float(tele_res["y"])
				if bool(tele_res["hover"]):
					player_node.set("flight_state", "hovering")
					player_node.set("hover_timer_s", 3.0)
				else:
					player_node.set("flight_state", "ground")
					player_node.set("hover_timer_s", 0.0)
					player_vy = 0.0
				player_node.position = Vector2(dest_x, dest_y)
				player_facing_left = tpos.x < dest_x
				player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)
				_spawn_ground_dust(dest_x, float(tele_res["support_y"]), 0.85)
				relocated = true
		if not relocated:
			var fallback_dir := -1.0 if player_facing_left else 1.0
			_move_player_horizontal(fallback_dir * 160.0, false)
		if player_node.has_method(&"spawn_teleport_streak_fx"):
			var is_vert_static := absf(player_node.position.y - origin_tele_pos.y) > 48.0
			player_node.call(&"spawn_teleport_streak_fx", origin_tele_pos, player_node.position, is_vert_static)
	elif (mode == "dash_ground" or mode == "dash_air") and (anim == "teleport_dash_ground" or anim == "teleport_dash_air") and spr.frame >= 1:
		var origin_dash_pos := player_node.position
		player_node.set("pending_teleport_relocated", true)
		player_node.set("pending_teleport_mode", "")
		var dvec: Vector2 = player_node.get("pending_teleport_dir")
		if dvec.length() < 0.05:
			dvec = Vector2(-1.0 if player_facing_left else 1.0, 0.0)
		else:
			dvec = dvec.normalized()
		var dash_px := 100.0
		var is_air_dash := (mode == "dash_air") or (dvec.y < -0.25)
		_move_player_horizontal(dvec.x * dash_px, is_air_dash)
		var max_y := _ground_y_at(player_node.position.x)
		if is_air_dash or absf(dvec.y) > 0.2:
			var prev_dash_y := player_node.position.y
			var raw_ny := clampf(prev_dash_y + dvec.y * dash_px, fly_min_y, max_y)
			var p_sc_d := _get_fighter_solid_collision_dims(active_character_id, char_scale)
			if raw_ny < prev_dash_y:
				var up_d := TerrainGeometryScript.resolve_solid_platforms_vertical_up(terrain_platforms, player_node.position.x, prev_dash_y, raw_ny, p_sc_d.x, p_sc_d.y)
				raw_ny = float(up_d["foot_y"])
			else:
				var dn_d := TerrainGeometryScript.resolve_solid_platforms_vertical_down(terrain_platforms, player_node.position.x, prev_dash_y, raw_ny, p_sc_d.x)
				raw_ny = float(dn_d["foot_y"])
			player_node.position.y = raw_ny
			player_node.position.x = TerrainGeometryScript.clear_solid_polygon_overlap_x(
				terrain_platforms, player_node.position.x, raw_ny, p_sc_d.x, p_sc_d.y, walkable_min_x, walkable_max_x
			)
			var dash_sup_y := get_nearest_support_y_below(player_node.position.x, raw_ny)
			if raw_ny < dash_sup_y - 8.0 and bool(player_node.call(&"can_fly")):
				player_node.set("flight_state", "hovering")
				player_node.set("hover_timer_s", 3.0)
				player_vy = 0.0
		else:
			_spawn_ground_dust(player_node.position.x, get_nearest_support_y_below(player_node.position.x, player_node.position.y), 0.78)
		if player_node.has_method(&"spawn_teleport_streak_fx"):
			var is_vert_dash := absf(dvec.y) > absf(dvec.x) and absf(dvec.y) > 0.35
			player_node.call(&"spawn_teleport_streak_fx", origin_dash_pos, player_node.position, is_vert_dash)


func is_player_grounded_for_recover() -> bool:
	if player_node == null or not is_instance_valid(player_node):
		return false
	if _is_hero_songoku(player_node) and str(player_node.get("flight_state")) != "ground":
		return false
	if absf(player_vy) > 1.0:
		return false
	var support_y: float = get_nearest_support_y_below(player_node.position.x, player_node.position.y)
	return player_node.position.y >= support_y - 2.5


func is_player_airborne_for_genki() -> bool:
	if player_node == null or not _is_hero_songoku(player_node):
		return false
	if player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion")):
		return false
	if not bool(player_node.get("is_ssj")):
		return false
	if bool(player_node.call(&"is_airborne_flight")):
		return true
	var sup_y := get_nearest_support_y_below(player_node.position.x, player_node.position.y)
	return player_node.position.y < sup_y - 24.0


func _sync_field_pad_state() -> void:
	if mobile_pad == null or not is_instance_valid(mobile_pad) or field_manager == null:
		return
	if mobile_pad.has_method(&"begin_batch_update"):
		mobile_pad.call(&"begin_batch_update")
	mobile_pad.set_mana_and_pointer_state(field_manager.player_mana, field_manager.player_max_mana, field_manager.pointer_kind)
	if _is_hero_songoku(player_node) and mobile_pad.has_method(&"set_hero_stamina_and_state"):
		mobile_pad.call(
			&"set_hero_stamina_and_state",
			float(player_node.get("stamina")),
			float(player_node.get("max_stamina")),
			bool(player_node.get("is_ssj")),
			bool(player_node.call(&"can_attack")),
			bool(player_node.call(&"is_airborne_flight")),
			int(player_node.get("combo_step")),
			float(player_node.get("atomic_cooldown_s")),
			float(player_node.get("barrier_timer_s")),
			float(player_node.get("barrier_cooldown_s")),
			float(player_node.get("recover_cooldown_s")),
			float(player_node.get("flurry_cooldown_s")),
			is_player_grounded_for_recover()
		)
		if player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion")) and mobile_pad.has_method(&"set_tapion_skill_cooldowns"):
			mobile_pad.call(
				&"set_tapion_skill_cooldowns",
				float(player_node.get("kentaima_cooldown_s")),
				float(player_node.get("mahasenko_cooldown_s")),
				float(player_node.get("antamina_cooldown_s")),
				float(player_node.get("bukadai_cooldown_s"))
			)
		elif mobile_pad.has_method(&"set_hero_genki_state"):
			mobile_pad.call(
				&"set_hero_genki_state",
				float(player_node.get("genki_cooldown_s")),
				is_player_airborne_for_genki()
			)
	if mobile_pad.has_method(&"end_batch_update"):
		mobile_pad.call(&"end_batch_update")


func _on_touch_action(action_name: String) -> void:
	if player_node == null:
		return
	if field_mode_enabled and field_manager != null and field_manager.active and field_manager.player_dead:
		return
	if budokai_tournament != null and bool(budokai_tournament.get("is_spectator_mode")):
		show_portal_notice("Khán đài Đặc biệt Hòa Bình — Chỉ có thể đi bộ trong phạm vi khán đài!", 2.2)
		_sync_field_pad_state()
		return
	if current_map_peaceful_zone and action_name not in ["jump", "fly_toggle", "pickup_items", "transform_ssj"]:
		# Allow primary button to interact with items/NPCs in peaceful zones, and allow Son Goku SSJ1 transform only,
		# while strictly blocking all combat attacks and skills!
		if action_name == "attack_light" and field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.refresh_pointer_valid()
			if field_manager.pointer_kind == "item" or field_manager.pointer_kind == "npc":
				field_manager.request_player_primary_action()
				return
		_notify_peaceful_zone_blocked()
		_sync_field_pad_state()
		return
	if current_map_peaceful_zone and action_name == "transform_ssj":
		var is_goku_ssj_allowed := _is_hero_songoku(player_node) and not (player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion")))
		if not is_goku_ssj_allowed:
			_notify_peaceful_zone_blocked()
			_sync_field_pad_state()
			return
	if action_name != "attack_light" and field_manager != null:
		field_manager.cancel_auto_approach()
	if action_name == "transform_ssj":
		if _is_hero_songoku(player_node):
			var tclip: String = str(player_node.call(&"trigger_transform_toggle"))
			_play_fighter_clip(player_node, tclip)
			_spawn_ground_dust(player_node.position.x, _ground_y_at(player_node.position.x), 1.05)
			_sync_field_pad_state()
		return
	if action_name == "fly_toggle":
		# Legacy toggle removed for Son Goku: flight enters via Jump + Hold Analog UP (SSJ1 only).
		if _is_hero_songoku(player_node) and bool(player_node.call(&"is_airborne_flight")):
			player_node.set("flight_state", "falling")
			player_node.set("hover_timer_s", 0.0)
			_sync_field_pad_state()
		return
	if action_name == "jump":
		if _is_hero_songoku(player_node) and not bool(player_node.call(&"can_jump")):
			return
		if _is_flying_entry(_find_character_entry(active_character_id)):
			step_flight_vertical(-1.0, 1.0 / 60.0)
			return
		if not _has_clip_name(player_node, &"jump"):
			return
		var sup_y := get_nearest_support_y_below(player_node.position.x, player_node.position.y)
		if not _is_flying_entry(_find_character_entry(active_character_id)) and player_node.position.y >= sup_y - 2.0 and player_vy >= 0.0:
			player_vy = -632.4555 if _is_hero_songoku(player_node) else jump_velocity_px_per_s
			if _is_hero_songoku(player_node):
				player_node.set("jump_ascend_s", 0.0)
				player_node.call(&"on_player_moved")
			_spawn_ground_dust(player_node.position.x, sup_y, 0.9)
	elif action_name == "teleport":
		if _is_hero_songoku(player_node):
			_trigger_songoku_teleport()
			_sync_field_pad_state()
		else:
			_align_player_facing_to_active_move_dir()
			_request_player_action("teleport")
	elif action_name == "pickup_items":
		pickup_dropped_items()
	elif action_name == "attack_light":
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_primary_action()
		elif _is_hero_songoku(player_node):
			if bool(player_node.call(&"can_attack")) and can_player_light_attack():
				var cinfo: Dictionary = player_node.call(&"pop_next_combo_attack")
				_request_player_action(str(cinfo.get("clip", "attack_light")))
		else:
			_request_player_action("attack_light")
	elif action_name == "power_up":
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_power_up()
		else:
			_request_player_action("power_up")
	elif action_name == "barrier":
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_barrier()
		elif _is_hero_songoku(player_node) and bool(player_node.call(&"trigger_barrier")):
			_request_player_action("barrier_cast")
		_sync_field_pad_state()
	elif action_name == "energy_recover":
		if not is_player_grounded_for_recover():
			_sync_field_pad_state()
			return
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_energy_recover()
		elif _is_hero_songoku(player_node) and bool(player_node.call(&"trigger_energy_recover", true)):
			_request_player_action("energy_recover")
		_sync_field_pad_state()
	elif action_name == "flurry_kick":
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_flurry_kick()
		elif _is_hero_songoku(player_node) and bool(player_node.call(&"trigger_flurry_kick")):
			_request_player_action("flurry_kick")
		_sync_field_pad_state()
	elif action_name == "atomic_blast":
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_atomic_blast()
		elif _is_hero_songoku(player_node) and bool(player_node.call(&"trigger_atomic_blast")):
			var air_now := bool(player_node.call(&"is_airborne_flight")) or (player_node.position.y < get_nearest_support_y_below(player_node.position.x, player_node.position.y) - 18.0)
			_request_player_action("atomic_air_down" if air_now else "atomic_ground")
		_sync_field_pad_state()
	elif action_name == "kamehameha":
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_kamehameha()
		elif _is_hero_songoku(player_node) and bool(player_node.call(&"trigger_kamehameha", 100.0)):
			_request_player_action("kame_ground_horiz")
		_sync_field_pad_state()
	elif action_name == "genki":
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_genki()
		elif is_player_airborne_for_genki() and bool(player_node.call(&"trigger_genki", 100.0, true)):
			_request_player_action("genki_cast")
		_sync_field_pad_state()
	elif action_name == "kentaima":
		if not _is_fighter_turning(player_node) and not _is_player_action_playing() and float(player_node.get("recover_timer_s")) <= 0.0:
			var tgt_k: Dictionary = {}
			if field_mode_enabled and field_manager != null and field_manager.active:
				if player_node.get("kentaima_cooldown_s") != null and float(player_node.get("kentaima_cooldown_s")) > 0.0:
					_sync_field_pad_state()
					return
				tgt_k = field_manager.resolve_skill_target()
				if tgt_k.is_empty():
					_sync_field_pad_state()
					return
				var is_tapion_k := player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion"))
				if is_tapion_k and not field_manager.is_target_in_tapion_skill_range(tgt_k):
					field_manager.start_skill_auto_approach("kentaima", tgt_k)
					_sync_field_pad_state()
					return
				field_manager.cancel_auto_approach()
			if player_node.has_method(&"trigger_kentaima") and bool(player_node.call(&"trigger_kentaima")):
				if player_node.has_method(&"set_locked_skill_target"):
					player_node.call(&"set_locked_skill_target", tgt_k)
				_face_player_toward_pointed_target_if_any()
				_request_player_action("kentaima_cast")
		_sync_field_pad_state()
	elif action_name == "mahasenko":
		if not _is_fighter_turning(player_node) and not _is_player_action_playing() and float(player_node.get("recover_timer_s")) <= 0.0:
			var tgt_m: Dictionary = {}
			if field_mode_enabled and field_manager != null and field_manager.active:
				if player_node.get("mahasenko_cooldown_s") != null and float(player_node.get("mahasenko_cooldown_s")) > 0.0:
					_sync_field_pad_state()
					return
				tgt_m = field_manager.resolve_skill_target()
				if tgt_m.is_empty():
					_sync_field_pad_state()
					return
				var is_tapion_m := player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion"))
				if is_tapion_m and not field_manager.is_target_in_tapion_skill_range(tgt_m):
					field_manager.start_skill_auto_approach("mahasenko", tgt_m)
					_sync_field_pad_state()
					return
				field_manager.cancel_auto_approach()
			if player_node.has_method(&"trigger_mahasenko") and bool(player_node.call(&"trigger_mahasenko")):
				if player_node.has_method(&"set_locked_skill_target"):
					player_node.call(&"set_locked_skill_target", tgt_m)
				_face_player_toward_pointed_target_if_any()
				var sup_m := get_nearest_support_y_below(player_node.position.x, player_node.position.y)
				var air_m := bool(player_node.call(&"is_airborne_flight")) or (player_node.position.y < sup_m - 18.0)
				_request_player_action("mahasenko_air" if air_m else "mahasenko_ground")
		_sync_field_pad_state()
	elif action_name == "antamina":
		# Antamina has UNLIMITED cast range (Owner 2026-11-26) — never requires moving closer!
		if not _is_fighter_turning(player_node) and not _is_player_action_playing() and float(player_node.get("recover_timer_s")) <= 0.0:
			var tgt_a: Dictionary = {}
			var cur_mp := 100.0
			if field_mode_enabled and field_manager != null and field_manager.active:
				tgt_a = field_manager.resolve_skill_target()
				if tgt_a.is_empty():
					_sync_field_pad_state()
					return
				cur_mp = 100.0 if bool(field_manager.player_infinite_mana) else float(field_manager.player_mana)
				if cur_mp + 0.001 < 100.0:
					_sync_field_pad_state()
					return
				field_manager.cancel_auto_approach()
			if player_node.has_method(&"trigger_antamina") and bool(player_node.call(&"trigger_antamina", cur_mp)):
				if field_mode_enabled and field_manager != null and field_manager.active:
					if not bool(field_manager.player_infinite_mana):
						field_manager.player_mana = maxf(0.0, field_manager.player_mana - 100.0)
					field_manager._local_mana_grace_s = maxf(field_manager._local_mana_grace_s, 4.4)
					field_manager.combat_action_emitted.emit("antamina_cast", "", "self", player_node.position, player_node.scale.x < 0.0, 0.0)
					field_manager.player_state_changed.emit()
				if player_node.has_method(&"set_locked_skill_target"):
					player_node.call(&"set_locked_skill_target", tgt_a)
				_face_player_toward_pointed_target_if_any()
				if player_node.has_method(&"lock_antamina_facing"):
					player_node.call(&"lock_antamina_facing")
				_request_player_action("antamina_combo")
		_sync_field_pad_state()
	elif action_name == "bukadai":
		if not _is_fighter_turning(player_node) and not _is_player_action_playing() and float(player_node.get("recover_timer_s")) <= 0.0:
			var tgt_b: Dictionary = {}
			if field_mode_enabled and field_manager != null and field_manager.active:
				if player_node.get("bukadai_cooldown_s") != null and float(player_node.get("bukadai_cooldown_s")) > 0.0:
					_sync_field_pad_state()
					return
				tgt_b = field_manager.resolve_skill_target()
				if tgt_b.is_empty():
					_sync_field_pad_state()
					return
				var is_tapion_b := player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion"))
				if is_tapion_b and not field_manager.is_target_in_tapion_skill_range(tgt_b):
					field_manager.start_skill_auto_approach("bukadai", tgt_b)
					_sync_field_pad_state()
					return
				field_manager.cancel_auto_approach()
			if player_node.has_method(&"trigger_bukadai") and bool(player_node.call(&"trigger_bukadai")):
				if player_node.has_method(&"set_locked_skill_target"):
					player_node.call(&"set_locked_skill_target", tgt_b)
				_face_player_toward_pointed_target_if_any()
				_request_player_action("bukadai_rush")
		_sync_field_pad_state()
	elif action_name in ["attack_heavy"]:
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.request_player_heavy_action()
		else:
			_request_player_action(action_name)


func _face_player_toward_pointed_target_if_any() -> void:
	if player_node == null or field_manager == null or not field_manager.active:
		return
	if field_manager.has_method(&"get_pointed_or_nearest_enemy_pos"):
		var tinfo: Dictionary = field_manager.call(&"get_pointed_or_nearest_enemy_pos")
		if bool(tinfo.get("valid", false)):
			var tpos: Vector2 = tinfo.get("pos", player_node.position)
			var dx := tpos.x - player_node.position.x
			if absf(dx) > 4.0:
				player_facing_left = dx < 0.0
				player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)


func _is_fighter_turning(fighter: Node) -> bool:
	if fighter == null:
		return false
	var pending: Variant = fighter.get("_turn_pending")
	if pending == null or not bool(pending):
		return false
	var spr := fighter.get_node_or_null("Sprite") as AnimatedSprite2D
	var tclip: Variant = fighter.get("_turn_clip")
	var tclip_sn := StringName(tclip) if tclip != null else &""
	if spr == null or not spr.is_playing() or tclip_sn == &"" or spr.animation != tclip_sn:
		fighter.set("_turn_pending", false)
		fighter.set("_turn_clip", &"")
		return false
	return true


func _is_light_attack_clip(clip_name: String) -> bool:
	return clip_name == "attack_light" or clip_name == "attack_nomal" or (clip_name.begins_with("attack_") and clip_name != "attack_heavy")


func can_player_light_attack() -> bool:
	if player_node == null:
		return false
	if player_light_cooldown_s > 0.0:
		return false
	if _is_fighter_turning(player_node) or _is_player_action_playing():
		return false
	return _has_clip_name(player_node, &"attack_light") or _has_clip_name(player_node, &"attack_nomal")


func _step_player_light_cooldown(delta: float) -> void:
	if player_node == null:
		return
	var spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
	var light_playing_now := spr != null and spr.is_playing() and _is_light_attack_clip(String(spr.animation))
	if _player_light_clip_active and not light_playing_now:
		_player_light_clip_active = false
		if player_node.has_method(&"get_combo_link_cooldown_s"):
			player_light_cooldown_s = float(player_node.call(&"get_combo_link_cooldown_s"))
		else:
			player_light_cooldown_s = 0.02 if _is_hero_songoku(player_node) else PLAYER_LIGHT_ATTACK_COOLDOWN_S
	elif not light_playing_now and player_light_cooldown_s > 0.0:
		player_light_cooldown_s = maxf(0.0, player_light_cooldown_s - delta)


func _request_player_action(clip_name: String) -> bool:
	if player_node == null:
		return false
	if current_map_peaceful_zone:
		_notify_peaceful_zone_blocked()
		return false
	if clip_name == "attack_light" and not _has_clip_name(player_node, &"attack_light") and _has_clip_name(player_node, &"attack_nomal"):
		clip_name = "attack_nomal"
	if not _has_clip_name(player_node, StringName(clip_name)):
		return false
	if _is_light_attack_clip(clip_name):
		if player_light_cooldown_s > 0.0 or _is_fighter_turning(player_node) or _is_player_action_playing():
			return false
		if _play_fighter_clip(player_node, clip_name):
			_player_light_clip_active = true
			return true
		return false
	if _is_fighter_turning(player_node) or _is_player_action_playing():
		player_node.set_meta(&"_arena_queued_action", clip_name)
		return true
	return _play_fighter_clip(player_node, clip_name)


func _setup_summon_control() -> void:
	var hud_layer := get_node("HUDLayer")
	if _shenron_world_layer == null or not is_instance_valid(_shenron_world_layer):
		_shenron_world_layer = CanvasLayer.new()
		_shenron_world_layer.name = "ShenronWorldLayer"
		# Layer 5 sits strictly above world FieldOverlayLayer (layer 0, z=65 HP/Mana bars) AND HUDLayer (layer 1 UI),
		# while following the world Camera2D 1:1 so Shenron renders cleanly above all HP/Mana bars and game UI!
		_shenron_world_layer.layer = 5
		_shenron_world_layer.follow_viewport_enabled = true
		add_child(_shenron_world_layer)
	if _shenron_ui_layer == null or not is_instance_valid(_shenron_ui_layer):
		_shenron_ui_layer = CanvasLayer.new()
		_shenron_ui_layer.name = "ShenronUILayer"
		_shenron_ui_layer.layer = 10
		add_child(_shenron_ui_layer)
	shenron_summon = ShenronSummonScript.new()
	_shenron_world_layer.add_child(shenron_summon)
	shenron_summon.z_index = 95
	shenron_summon.summon_ready.connect(_on_shenron_summon_ready)
	shenron_summon.wish_selected.connect(_on_shenron_wish_selected)
	shenron_summon.dismissed.connect(_on_shenron_dismissed)
	summon_button = Button.new()
	summon_button.anchor_left = 1.0
	summon_button.anchor_right = 1.0
	summon_button.offset_left = -320.0
	summon_button.offset_right = -40.0
	summon_button.offset_top = 78.0
	summon_button.offset_bottom = 134.0
	summon_button.text = "Gọi Shenron"
	_shenron_ui_layer.add_child(summon_button)
	summon_button.pressed.connect(_on_summon_button_pressed)
	wish_panel = PanelContainer.new()
	wish_panel.anchor_left = 1.0
	wish_panel.anchor_right = 1.0
	wish_panel.offset_left = -500.0
	wish_panel.offset_right = -40.0
	wish_panel.offset_top = 120.0
	wish_panel.custom_minimum_size = Vector2(460, 0)
	wish_panel.visible = false
	wish_panel.add_theme_stylebox_override("panel", RpgUiKitScript.make_parchment_panel_style(22, 18))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	var title_lbl := Label.new()
	title_lbl.text = "Chọn Điều Ước Shenron"
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", RpgUiKitScript.COL_INK)
	title_lbl.add_theme_constant_override("outline_size", 0)
	vbox.add_child(title_lbl)
	for wish in shenron_summon.config.get("wishes", []):
		var w_btn := Button.new()
		w_btn.text = str(wish.get("label", wish.get("id", "Wish")))
		w_btn.custom_minimum_size = Vector2(420, 44)
		RpgUiKitScript.style_button(w_btn, "gold", "", 15, 14, 8)
		var wid := str(wish.get("id", ""))
		w_btn.pressed.connect(func() -> void: _on_wish_button_pressed(wid))
		vbox.add_child(w_btn)
	wish_panel.add_child(vbox)
	_shenron_ui_layer.add_child(wish_panel)
	wish_notice_label = Label.new()
	wish_notice_label.anchor_left = 0.5
	wish_notice_label.anchor_right = 0.5
	wish_notice_label.offset_left = -490.0
	wish_notice_label.offset_right = 490.0
	wish_notice_label.offset_top = 78.0
	wish_notice_label.offset_bottom = 118.0
	wish_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wish_notice_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
	wish_notice_label.visible = false
	_shenron_ui_layer.add_child(wish_notice_label)

	# Crisp Red Center-Screen "CHIẾN ĐẤU" Banner (pop-in on Peace -> Combat transition, hides immediately after 0.55s)
	combat_banner_label = Label.new()
	combat_banner_label.name = "CombatStateBanner"
	combat_banner_label.anchor_left = 0.5
	combat_banner_label.anchor_right = 0.5
	combat_banner_label.anchor_top = 0.5
	combat_banner_label.anchor_bottom = 0.5
	combat_banner_label.offset_left = -260.0
	combat_banner_label.offset_right = 260.0
	combat_banner_label.offset_top = -52.0
	combat_banner_label.offset_bottom = 52.0
	combat_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	combat_banner_label.text = "CHIẾN ĐẤU"
	combat_banner_label.add_theme_font_size_override("font_size", 58)
	combat_banner_label.add_theme_color_override("font_color", Color(1.0, 0.14, 0.14, 1.0))
	combat_banner_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02, 0.98))
	combat_banner_label.add_theme_constant_override("outline_size", 8)
	combat_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_banner_label.visible = false
	hud_layer.add_child(combat_banner_label)


func trigger_combat_state_banner() -> void:
	_combat_banner_timer_s = COMBAT_BANNER_DURATION_S
	if combat_banner_label != null and is_instance_valid(combat_banner_label):
		combat_banner_label.visible = true
		combat_banner_label.scale = Vector2(1.12, 1.12)
		combat_banner_label.pivot_offset = combat_banner_label.size * 0.5


func _setup_item_controls() -> void:
	var hud_layer := get_node_or_null("HUDLayer")
	if hud_layer == null:
		return
	item_toggle_button = Button.new()
	item_toggle_button.anchor_left = 1.0
	item_toggle_button.anchor_right = 1.0
	item_toggle_button.offset_left = -320.0
	item_toggle_button.offset_right = -184.0
	item_toggle_button.offset_top = 142.0
	item_toggle_button.offset_bottom = 184.0
	item_toggle_button.text = "Ẩn Ngọc"
	item_toggle_button.pressed.connect(func() -> void:
		toggle_dropped_items_visible()
	)
	hud_layer.add_child(item_toggle_button)

	item_drop_test_button = Button.new()
	item_drop_test_button.anchor_left = 1.0
	item_drop_test_button.anchor_right = 1.0
	item_drop_test_button.offset_left = -178.0
	item_drop_test_button.offset_right = -40.0
	item_drop_test_button.offset_top = 142.0
	item_drop_test_button.offset_bottom = 184.0
	item_drop_test_button.text = "Quái Rơi Ngọc"
	item_drop_test_button.pressed.connect(func() -> void:
		trigger_monster_death_drop(0)
	)
	hud_layer.add_child(item_drop_test_button)

	item_pickup_button = Button.new()
	item_pickup_button.anchor_left = 1.0
	item_pickup_button.anchor_right = 1.0
	item_pickup_button.offset_left = -320.0
	item_pickup_button.offset_right = -40.0
	item_pickup_button.offset_top = 190.0
	item_pickup_button.offset_bottom = 232.0
	item_pickup_button.text = "Nhặt Ngọc Vào Người"
	item_pickup_button.pressed.connect(func() -> void:
		pickup_dropped_items()
	)
	hud_layer.add_child(item_pickup_button)
	_apply_hud_safe_area()


func _apply_hud_safe_area() -> void:
	var insets: Dictionary = display_layout_info.get("safe_insets_logic", {})
	var ins_l := float(insets.get("left", 0.0))
	var ins_t := float(insets.get("top", 0.0))
	var ins_r := float(insets.get("right", 0.0))
	if hud_label != null:
		hud_label.offset_left = 20.0 + ins_l
		hud_label.offset_top = 14.0 + ins_t

	# Left cluster: Đăng xuất + Khu + Dropdown chọn tướng + Avatar (Owner v10.6 HUD spec)
	if logout_button != null and is_instance_valid(logout_button):
		logout_button.anchor_left = 0.0
		logout_button.anchor_right = 0.0
		logout_button.offset_left = 20.0 + ins_l
		logout_button.offset_right = 132.0 + ins_l
		logout_button.offset_top = 58.0 + ins_t
		logout_button.offset_bottom = 96.0 + ins_t
	if zone_selector != null and is_instance_valid(zone_selector):
		zone_selector.anchor_left = 0.0
		zone_selector.anchor_right = 0.0
		zone_selector.offset_left = 138.0 + ins_l
		zone_selector.offset_right = 232.0 + ins_l
		zone_selector.offset_top = 58.0 + ins_t
		zone_selector.offset_bottom = 96.0 + ins_t
	if hero_selector != null and is_instance_valid(hero_selector):
		hero_selector.anchor_left = 0.0
		hero_selector.anchor_right = 0.0
		hero_selector.offset_left = 238.0 + ins_l
		hero_selector.offset_right = 432.0 + ins_l
		hero_selector.offset_top = 58.0 + ins_t
		hero_selector.offset_bottom = 96.0 + ins_t
	if hero_avatar_panel != null and is_instance_valid(hero_avatar_panel):
		hero_avatar_panel.anchor_left = 0.0
		hero_avatar_panel.anchor_right = 0.0
		hero_avatar_panel.offset_left = 20.0 + ins_l
		hero_avatar_panel.offset_right = 88.0 + ins_l
		hero_avatar_panel.offset_top = 104.0 + ins_t
		hero_avatar_panel.offset_bottom = 196.0 + ins_t
	if open_menu_button != null and is_instance_valid(open_menu_button):
		open_menu_button.anchor_left = 0.0
		open_menu_button.anchor_right = 0.0
		open_menu_button.offset_left = 18.0 + ins_l
		open_menu_button.offset_right = 114.0 + ins_l
		open_menu_button.offset_top = (62.0 + ins_t) if debug_hud_label_visible else (18.0 + ins_t)
		open_menu_button.offset_bottom = (162.0 + ins_t) if debug_hud_label_visible else (118.0 + ins_t)
	if env_debuff_badge != null and is_instance_valid(env_debuff_badge):
		env_debuff_badge.anchor_left = 0.0
		env_debuff_badge.anchor_right = 0.0
		env_debuff_badge.offset_left = 128.0 + ins_l
		env_debuff_badge.offset_right = 356.0 + ins_l
		env_debuff_badge.offset_top = (70.0 + ins_t) if debug_hud_label_visible else (26.0 + ins_t)
		env_debuff_badge.offset_bottom = (108.0 + ins_t) if debug_hud_label_visible else (64.0 + ins_t)
	if pk_toggle_button != null and is_instance_valid(pk_toggle_button):
		pk_toggle_button.anchor_left = 0.0
		pk_toggle_button.anchor_right = 0.0
		pk_toggle_button.offset_left = 96.0 + ins_l
		pk_toggle_button.offset_right = 264.0 + ins_l
		pk_toggle_button.offset_top = 104.0 + ins_t
		pk_toggle_button.offset_bottom = 144.0 + ins_t
	if map_switch_button != null and is_instance_valid(map_switch_button):
		map_switch_button.anchor_left = 0.0
		map_switch_button.anchor_right = 0.0
		map_switch_button.offset_left = 96.0 + ins_l
		map_switch_button.offset_right = 264.0 + ins_l
		map_switch_button.offset_top = 150.0 + ins_t
		map_switch_button.offset_bottom = 190.0 + ins_t
	if map_selector != null and is_instance_valid(map_selector):
		map_selector.anchor_left = 0.0
		map_selector.anchor_right = 0.0
		map_selector.offset_left = 270.0 + ins_l
		map_selector.offset_right = 468.0 + ins_l
		map_selector.offset_top = 150.0 + ins_t
		map_selector.offset_bottom = 190.0 + ins_t

	if map_transition_header != null and is_instance_valid(map_transition_header):
		map_transition_header.anchor_left = 0.5
		map_transition_header.anchor_right = 0.5
		map_transition_header.anchor_top = 0.0
		map_transition_header.anchor_bottom = 0.0
		map_transition_header.offset_left = -220.0
		map_transition_header.offset_right = 220.0
		map_transition_header.offset_top = 56.0 + ins_t
		map_transition_header.offset_bottom = 122.0 + ins_t

	# Right cluster (Column R1: Gọi Shenron + Ngọc + Phím/Ẩn UI; Column R2: Vô hạn mana + Bất tử + Tướng + Dropdown Gọi Boss)
	if summon_button != null:
		summon_button.anchor_left = 1.0
		summon_button.anchor_right = 1.0
		summon_button.offset_left = -268.0 - ins_r
		summon_button.offset_right = -16.0 - ins_r
		summon_button.offset_top = 58.0 + ins_t
		summon_button.offset_bottom = 102.0 + ins_t
	if item_toggle_button != null:
		item_toggle_button.anchor_left = 1.0
		item_toggle_button.anchor_right = 1.0
		item_toggle_button.offset_left = -268.0 - ins_r
		item_toggle_button.offset_right = -146.0 - ins_r
		item_toggle_button.offset_top = 108.0 + ins_t
		item_toggle_button.offset_bottom = 146.0 + ins_t
	if item_drop_test_button != null:
		item_drop_test_button.anchor_left = 1.0
		item_drop_test_button.anchor_right = 1.0
		item_drop_test_button.offset_left = -140.0 - ins_r
		item_drop_test_button.offset_right = -16.0 - ins_r
		item_drop_test_button.offset_top = 108.0 + ins_t
		item_drop_test_button.offset_bottom = 146.0 + ins_t
	if item_pickup_button != null:
		item_pickup_button.anchor_left = 1.0
		item_pickup_button.anchor_right = 1.0
		item_pickup_button.offset_left = -268.0 - ins_r
		item_pickup_button.offset_right = -16.0 - ins_r
		item_pickup_button.offset_top = 152.0 + ins_t
		item_pickup_button.offset_bottom = 190.0 + ins_t
	if pad_settings_button != null:
		pad_settings_button.anchor_left = 1.0
		pad_settings_button.anchor_right = 1.0
		pad_settings_button.offset_left = -268.0 - ins_r
		pad_settings_button.offset_right = -146.0 - ins_r
		pad_settings_button.offset_top = 196.0 + ins_t
		pad_settings_button.offset_bottom = 234.0 + ins_t
	if toggle_ui_button != null:
		toggle_ui_button.anchor_left = 1.0
		toggle_ui_button.anchor_right = 1.0
		toggle_ui_button.offset_left = -140.0 - ins_r
		toggle_ui_button.offset_right = -16.0 - ins_r
		toggle_ui_button.offset_top = 196.0 + ins_t
		toggle_ui_button.offset_bottom = 234.0 + ins_t

	# Column R2 (immediately left of Gọi Shenron cluster, right-anchored)
	if infinite_mana_button != null:
		infinite_mana_button.anchor_left = 1.0
		infinite_mana_button.anchor_right = 1.0
		infinite_mana_button.offset_left = -504.0 - ins_r
		infinite_mana_button.offset_right = -276.0 - ins_r
		infinite_mana_button.offset_top = 58.0 + ins_t
		infinite_mana_button.offset_bottom = 102.0 + ins_t
	if immortal_button != null:
		immortal_button.anchor_left = 1.0
		immortal_button.anchor_right = 1.0
		immortal_button.offset_left = -504.0 - ins_r
		immortal_button.offset_right = -276.0 - ins_r
		immortal_button.offset_top = 108.0 + ins_t
		immortal_button.offset_bottom = 146.0 + ins_t
	if toggle_hero_button != null:
		toggle_hero_button.anchor_left = 1.0
		toggle_hero_button.anchor_right = 1.0
		toggle_hero_button.offset_left = -504.0 - ins_r
		toggle_hero_button.offset_right = -276.0 - ins_r
		toggle_hero_button.offset_top = 152.0 + ins_t
		toggle_hero_button.offset_bottom = 190.0 + ins_t
	if boss_selector != null:
		boss_selector.anchor_left = 1.0
		boss_selector.anchor_right = 1.0
		boss_selector.offset_left = -504.0 - ins_r
		boss_selector.offset_right = -388.0 - ins_r
		boss_selector.offset_top = 196.0 + ins_t
		boss_selector.offset_bottom = 234.0 + ins_t
	if boss_spawn_button != null:
		boss_spawn_button.anchor_left = 1.0
		boss_spawn_button.anchor_right = 1.0
		boss_spawn_button.offset_left = -382.0 - ins_r
		boss_spawn_button.offset_right = -276.0 - ins_r
		boss_spawn_button.offset_top = 196.0 + ins_t
		boss_spawn_button.offset_bottom = 234.0 + ins_t
	if wish_panel != null:
		wish_panel.offset_left = -504.0 - ins_r
		wish_panel.offset_right = -16.0 - ins_r
		wish_panel.offset_top = (124.0 + ins_t) if hud_ui_hidden else (244.0 + ins_t)
	if ruler_modal != null and is_instance_valid(ruler_modal):
		ruler_modal.apply_safe_area(insets)
	if mobile_pad != null and is_instance_valid(mobile_pad):
		mobile_pad.apply_safe_area(display_layout_info)


func _setup_ruler_control() -> void:
	var hud_layer := get_node_or_null("HUDLayer")
	if hud_layer == null:
		return
	# Pixel/Ruler/MonsterRange buttons intentionally removed from Sân Tập HUD (Owner v10.6 HUD spec);
	# keep PixelRulerModal hidden for programmatic measurement APIs only.
	ruler_button = null
	ruler_modal = PixelRulerModalScript.new()
	ruler_modal.name = "PixelRulerModal"
	ruler_modal.visible = false
	hud_layer.add_child(ruler_modal)
	ruler_modal.pick_mode_changed.connect(func(enabled: bool) -> void:
		ruler_pick_mode = enabled
		_ruler_awaiting_b = false
		_ruler_dragging = false
	)
	ruler_modal.ruler_grid_toggled.connect(func(enabled: bool) -> void:
		ruler_grid_enabled = enabled
		queue_redraw()
	)
	ruler_modal.measure_pair_requested.connect(func() -> void:
		measure_player_enemy_distance()
	)
	ruler_modal.set_point_a_player_requested.connect(func() -> void:
		if player_node != null:
			ruler_point_a = player_node.position
			ruler_has_a = true
			_ruler_awaiting_b = true
			_sync_ruler_ui()
	)
	ruler_modal.snap_point_b_requested.connect(func(wx: float) -> void:
		ruler_point_b = Vector2(wx, _ground_y_at(wx))
		ruler_has_b = true
		if not ruler_has_a and player_node != null:
			ruler_point_a = player_node.position
			ruler_has_a = true
		_sync_ruler_ui()
	)
	ruler_modal.clear_points_requested.connect(func() -> void:
		ruler_has_a = false
		ruler_has_b = false
		_ruler_awaiting_b = false
		_ruler_dragging = false
		_sync_ruler_ui()
	)
	ruler_modal.modal_closed.connect(func() -> void:
		set_ruler_modal_visible(false)
	)
	ruler_modal.set_step_edges(_get_terrain_step_edges())
	_apply_hud_safe_area()


func get_playable_hero_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in roster_characters:
		if not (e is Dictionary):
			continue
		var cid := str(e.get("character_id", ""))
		var role := str(e.get("role", e.get("category", ""))).to_lower()
		if role == "hero" or cid == DEFAULT_HERO_ID:
			out.append(e)
	if out.is_empty():
		var fallback := _find_character_entry(DEFAULT_HERO_ID)
		if not fallback.is_empty():
			out.append(fallback)
	return out


func get_available_boss_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	var drum_entry := _find_character_entry("drum")
	if not drum_entry.is_empty():
		out.append(drum_entry)
		seen["drum"] = true
	for e in roster_characters:
		if not (e is Dictionary):
			continue
		var cid := str(e.get("character_id", ""))
		if seen.has(cid):
			continue
		var role := str(e.get("role", e.get("category", ""))).to_lower()
		if role == "boss":
			out.append(e)
			seen[cid] = true
	return out


func _refresh_hero_selector() -> void:
	if hero_selector == null or not is_instance_valid(hero_selector):
		return
	_hero_selector_syncing = true
	hero_selector.clear()
	var heroes := get_playable_hero_entries()
	var sel_idx := 0
	for i in range(heroes.size()):
		var h: Dictionary = heroes[i]
		var cid := str(h.get("character_id", ""))
		var lbl := str(h.get("display_name", cid))
		hero_selector.add_item(lbl, i)
		hero_selector.set_item_metadata(i, cid)
		if cid == active_character_id:
			sel_idx = i
	if heroes.size() == 1:
		sel_idx = 0
		var sole_cid := str(heroes[0].get("character_id", ""))
		if not sole_cid.is_empty() and active_character_id != sole_cid and field_mode_enabled:
			select_character(sole_cid)
	if hero_selector.item_count > 0:
		hero_selector.select(sel_idx)
	_hero_selector_syncing = false


func _refresh_boss_selector() -> void:
	if boss_selector == null or not is_instance_valid(boss_selector):
		return
	_boss_selector_syncing = true
	boss_selector.clear()
	var bosses := get_available_boss_entries()
	for i in range(bosses.size()):
		var b: Dictionary = bosses[i]
		var cid := str(b.get("character_id", ""))
		var lbl := str(b.get("display_name", cid.capitalize()))
		if cid == "drum":
			lbl = "Boss Drum"
		boss_selector.add_item(lbl, i)
		boss_selector.set_item_metadata(i, cid)
	if boss_selector.item_count > 0:
		boss_selector.select(0)
	_boss_selector_syncing = false


func _setup_field_hud_controls() -> void:
	var hud_layer := get_node_or_null("HUDLayer")
	if hud_layer == null:
		return
	# Pixel, Thước, Tâm quái removed from Sân Tập HUD (Owner v10.6 HUD spec)
	pixel_perfect_button = null
	monster_range_button = null

	# Left cluster: Đăng xuất + Khu + Dropdown chọn tướng + Avatar
	_setup_alpha_session_hud()

	if hero_selector == null:
		hero_selector = OptionButton.new()
		hero_selector.name = "HeroSelectorDropdown"
		hero_selector.tooltip_text = "Chọn tướng Sân Tập"
		hero_selector.item_selected.connect(func(idx: int) -> void:
			if _hero_selector_syncing:
				return
			var picked_cid := str(hero_selector.get_item_metadata(idx))
			if not picked_cid.is_empty():
				if field_mode_enabled:
					set_field_hero_visible(true, picked_cid)
				else:
					select_character(picked_cid)
		)
		hud_layer.add_child(hero_selector)
	_refresh_hero_selector()

	if hero_avatar_panel == null:
		hero_avatar_panel = PanelContainer.new()
		hero_avatar_panel.name = "HeroAvatarPanel"
		hero_avatar_panel.anchor_left = 0.0
		hero_avatar_panel.anchor_top = 0.0
		hero_avatar_panel.visible = false
		hero_avatar_rect = TextureRect.new()
		hero_avatar_rect.name = "HeroAvatarRect"
		hero_avatar_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero_avatar_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hero_avatar_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hero_avatar_panel.add_child(hero_avatar_rect)
		hud_layer.add_child(hero_avatar_panel)

	if pk_toggle_button == null:
		pk_toggle_button = Button.new()
		pk_toggle_button.name = "PkToggleButton"
		pk_toggle_button.tooltip_text = "Bật/Tắt chế độ PK Tàn Sát (khi bật, thanh máu player khác đổi đỏ và có thể tấn công nhau)"
		pk_toggle_button.pressed.connect(func() -> void:
			set_pk_tan_sat_enabled(not pk_tan_sat_enabled)
		)
		hud_layer.add_child(pk_toggle_button)
	_sync_pk_toggle_button()

	if map_switch_button == null:
		map_switch_button = Button.new()
		map_switch_button.name = "MapSwitchButton"
		map_switch_button.tooltip_text = "Chuyển nhanh giữa Núi Teinan và Đấu Trường Solo PvP (1-view K70E, không quái)"
		map_switch_button.pressed.connect(func() -> void:
			var next_map := "cell_arena" if current_map_id != "cell_arena" else "rocky_plateau"
			switch_map(next_map)
		)
		hud_layer.add_child(map_switch_button)
	if map_selector == null:
		map_selector = OptionButton.new()
		map_selector.name = "MapSelectorDropdown"
		map_selector.tooltip_text = "Chọn nhanh bản đồ Sân Tập"
		var reg_maps: Array[Dictionary] = WorldMapRegistryScript.get_maps()
		if reg_maps.is_empty():
			reg_maps = [{"map_id": "rocky_plateau", "dropdown_label": "◆ Núi Teinan"}]
		for mi in range(reg_maps.size()):
			var m_entry: Dictionary = reg_maps[mi]
			var m_id := str(m_entry.get("map_id", ""))
			var m_lbl := str(m_entry.get("dropdown_label", "◆ %s" % str(m_entry.get("display_name", m_id))))
			map_selector.add_item(m_lbl, mi)
			map_selector.set_item_metadata(mi, m_id)
		map_selector.item_selected.connect(func(idx: int) -> void:
			if _map_selector_syncing:
				return
			var picked_map := str(map_selector.get_item_metadata(idx))
			if not picked_map.is_empty() and picked_map != current_map_id:
				switch_map(picked_map)
		)
		hud_layer.add_child(map_selector)
	_sync_map_switch_button()
	_setup_map_transition_header(hud_layer)

	# Right cluster controls (next to Gọi Shenron)
	infinite_mana_button = Button.new()
	infinite_mana_button.name = "InfiniteManaButton"
	infinite_mana_button.pressed.connect(func() -> void:
		set_infinite_mana_enabled(not hero_infinite_mana_enabled)
	)
	hud_layer.add_child(infinite_mana_button)
	_sync_infinite_mana_button()

	toggle_hero_button = Button.new()
	toggle_hero_button.name = "ToggleHeroButton"
	toggle_hero_button.text = "👤 Hiện Tướng (Son Goku)"
	toggle_hero_button.pressed.connect(func() -> void:
		var spawned_now: bool = field_manager != null and bool(field_manager.player_spawned)
		set_field_hero_visible(not spawned_now)
	)
	hud_layer.add_child(toggle_hero_button)

	pad_settings_button = Button.new()
	pad_settings_button.name = "PadSettingsButton"
	pad_settings_button.text = "⚙️ Phím"
	pad_settings_button.pressed.connect(func() -> void:
		if mobile_pad != null and is_instance_valid(mobile_pad):
			mobile_pad.toggle_settings_modal()
	)
	hud_layer.add_child(pad_settings_button)

	toggle_ui_button = Button.new()
	toggle_ui_button.name = "ToggleUiButton"
	toggle_ui_button.text = "👁️ Ẩn UI"
	toggle_ui_button.pressed.connect(func() -> void:
		set_hud_ui_hidden(not hud_ui_hidden)
	)
	hud_layer.add_child(toggle_ui_button)

	immortal_button = Button.new()
	immortal_button.name = "ImmortalModeButton"
	immortal_button.pressed.connect(func() -> void:
		set_hero_immortal(not hero_immortal_enabled)
	)
	hud_layer.add_child(immortal_button)
	_sync_immortal_button()

	boss_selector = OptionButton.new()
	boss_selector.name = "BossSelectorDropdown"
	boss_selector.tooltip_text = "Chọn Boss để triệu hồi tại map hiện tại"
	hud_layer.add_child(boss_selector)
	_refresh_boss_selector()

	boss_spawn_button = Button.new()
	boss_spawn_button.name = "SpawnBossButton"
	boss_spawn_button.text = "⚡ Gọi Boss"
	boss_spawn_button.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35, 1.0))
	boss_spawn_button.pressed.connect(func() -> void:
		spawn_selected_boss_now()
	)
	hud_layer.add_child(boss_spawn_button)

	if _arena_theme != null:
		for c in hud_layer.get_children():
			if c is Control and c != mobile_pad and c != map_transition_header:
				(c as Control).theme = _arena_theme
		if _shenron_ui_layer != null and is_instance_valid(_shenron_ui_layer):
			for c in _shenron_ui_layer.get_children():
				if c is Control:
					(c as Control).theme = _arena_theme
	_bind_rpg_tactile_recursive(hud_layer)
	if _shenron_ui_layer != null and is_instance_valid(_shenron_ui_layer):
		_bind_rpg_tactile_recursive(_shenron_ui_layer)
	_setup_open_menu_control(hud_layer)
	_apply_minimal_gameplay_hud()
	_apply_hud_safe_area()


func _apply_minimal_gameplay_hud() -> void:
	## Owner Ultra-Minimal HUD spec (`[PIPE-UI]`):
	## Outside modals, main gameplay screen displays ONLY `Open Menu` + `Analog` + `Skill`
	## (plus contextual frosted Map Portal header & Budokai HUD when in tournament zones).
	## All test/mod/debug/zone/map/avatar clutter lives cleanly inside Open Menu -> Debuging / Map / Header!
	if hud_label != null and is_instance_valid(hud_label):
		hud_label.visible = debug_hud_label_visible and (not hud_ui_hidden)
	for clutter_ctrl in [
		logout_button, zone_selector, hero_selector, hero_avatar_panel, pk_toggle_button,
		map_switch_button, map_selector, pad_settings_button, toggle_ui_button,
		infinite_mana_button, immortal_button, toggle_hero_button, boss_selector, boss_spawn_button,
		summon_button, item_toggle_button, item_drop_test_button, item_pickup_button,
	]:
		if clutter_ctrl != null and is_instance_valid(clutter_ctrl):
			(clutter_ctrl as Control).visible = false
	if open_menu_button != null and is_instance_valid(open_menu_button):
		# NEVER hide Open Menu completely (would soft-lock touch devices unable to reopen Debuging -> Show HUD!)
		open_menu_button.visible = true
		open_menu_button.modulate = Color(1.0, 1.0, 1.0, 0.36) if hud_ui_hidden else Color.WHITE
	if mobile_pad != null and is_instance_valid(mobile_pad) and field_manager != null and bool(field_manager.player_spawned):
		mobile_pad.visible = not hud_ui_hidden
	_sync_env_debuff_hud_badge()
	if budokai_tournament != null and budokai_tournament.has_method(&"on_map_changed"):
		var bt_hud: Variant = budokai_tournament.get("_hud_panel")
		if bt_hud is Control and is_instance_valid(bt_hud):
			if hud_ui_hidden:
				(bt_hud as Control).visible = false
			else:
				budokai_tournament.call(&"on_map_changed", current_map_id)


func set_debug_hud_label_visible(enabled: bool) -> void:
	debug_hud_label_visible = enabled
	_apply_minimal_gameplay_hud()
	_apply_hud_safe_area()
	if enabled:
		_update_hud(true)


func _setup_open_menu_control(hud_layer: Node) -> void:
	if hud_layer == null or not is_instance_valid(hud_layer):
		return
	if open_menu_button == null or not is_instance_valid(open_menu_button):
		open_menu_button = Button.new()
		open_menu_button.name = "OpenMenuButton"
		open_menu_button.tooltip_text = "Open Menu — Danh mục hệ thống (15 chức năng: Map, Debuging, Balo...)"
		open_menu_button.focus_mode = Control.FOCUS_NONE
		open_menu_button.text = ""
		var empty_sb := StyleBoxEmpty.new()
		for st_k in ["normal", "hover", "pressed", "disabled", "focus"]:
			open_menu_button.add_theme_stylebox_override(st_k, empty_sb)
		var art := Control.new()
		art.name = "OpenMenuMedallionArt"
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.draw.connect(func() -> void:
			var sz := art.size
			var is_open := is_main_menu_open()
			# Canonical `image copy 12.png` painted `open_menu` icon + `image copy 11.png` timber label pill
			var ic := RpgUiKitScript.get_system_icon("open_menu")
			var ic_d := 70.0
			if ic != null:
				art.draw_texture_rect(ic, Rect2(Vector2((sz.x - ic_d) * 0.5, 2.0), Vector2(ic_d, ic_d)), false, Color(1.12, 1.08, 0.96, 1.0) if is_open else Color.WHITE)
			else:
				RpgUiKitScript.draw_hex_badge(art, Vector2(sz.x * 0.5, 36.0), 66.0, RpgUiKitScript.COL_WOOD_MID)
			var badge_rect := Rect2(4.0, 74.0, sz.x - 8.0, 23.0)
			var wood_tex := RpgUiKitScript.get_ui_texture("panel_wood")
			if wood_tex != null:
				art.draw_texture_rect(wood_tex, badge_rect, false)
			else:
				art.draw_rect(badge_rect, RpgUiKitScript.COL_WOOD_MID, true)
				art.draw_rect(badge_rect, RpgUiKitScript.COL_INK, false, 2.0)
			var font := ThemeDB.fallback_font
			if font != null:
				art.draw_string_outline(font, Vector2(4.0, 90.0), "Open Menu", HORIZONTAL_ALIGNMENT_CENTER, sz.x - 8.0, 12, 3, RpgUiKitScript.COL_INK)
				art.draw_string(font, Vector2(4.0, 90.0), "Open Menu", HORIZONTAL_ALIGNMENT_CENTER, sz.x - 8.0, 12, RpgUiKitScript.COL_GOLD_BRIGHT if is_open else RpgUiKitScript.COL_TEXT_CREAM)
		)
		open_menu_button.add_child(art)
		RpgUiKitScript.attach_tactile_feedback(open_menu_button, RpgUiKitScript.COL_HONEY_GOLD, false)
		open_menu_button.pressed.connect(func() -> void:
			toggle_main_menu()
			art.queue_redraw()
		)
		hud_layer.add_child(open_menu_button)

	if env_debuff_badge == null or not is_instance_valid(env_debuff_badge):
		env_debuff_badge = PanelContainer.new()
		env_debuff_badge.name = "EnvDebuffBadge"
		env_debuff_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		env_debuff_badge.visible = false
		var sb_deb := StyleBoxFlat.new()
		sb_deb.bg_color = Color(0.16, 0.11, 0.05, 0.78)
		sb_deb.border_color = Color(0.92, 0.72, 0.32, 0.92)
		sb_deb.set_border_width_all(2)
		sb_deb.set_corner_radius_all(10)
		sb_deb.content_margin_left = 12
		sb_deb.content_margin_right = 12
		sb_deb.content_margin_top = 5
		sb_deb.content_margin_bottom = 5
		env_debuff_badge.add_theme_stylebox_override("panel", sb_deb)
		env_debuff_label = Label.new()
		env_debuff_label.name = "EnvDebuffLabel"
		env_debuff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		env_debuff_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		env_debuff_label.add_theme_font_size_override("font_size", 14)
		env_debuff_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56, 1.0))
		env_debuff_label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.95))
		env_debuff_label.add_theme_constant_override("outline_size", 3)
		env_debuff_label.text = "Gió cát -5%"
		env_debuff_badge.add_child(env_debuff_label)
		hud_layer.add_child(env_debuff_badge)
		_sync_env_debuff_hud_badge()

	if main_menu_modal == null or not is_instance_valid(main_menu_modal):
		main_menu_modal = GameMainMenuModalScript.new()
		main_menu_modal.call(&"setup", self)
		main_menu_modal.connect(&"closed", func() -> void:
			if open_menu_button != null and is_instance_valid(open_menu_button):
				var art_n := open_menu_button.get_node_or_null("OpenMenuMedallionArt") as Control
				if art_n != null:
					art_n.queue_redraw()
		)
		main_menu_modal.connect(&"quick_action_requested", Callable(self, "_on_main_menu_quick_action"))
		hud_layer.add_child(main_menu_modal)

	if debug_mod_modal == null or not is_instance_valid(debug_mod_modal):
		debug_mod_modal = DebugModModalScript.new()
		debug_mod_modal.call(&"setup", self)
		debug_mod_modal.connect(&"back_to_menu_requested", Callable(self, "open_main_menu"))
		hud_layer.add_child(debug_mod_modal)

	if world_map_modal == null or not is_instance_valid(world_map_modal):
		world_map_modal = WorldMapModalScript.new()
		world_map_modal.call(&"setup", self)
		world_map_modal.connect(&"back_to_menu_requested", Callable(self, "open_main_menu"))
		world_map_modal.connect(&"zone_selected", func(zi: int) -> void:
			current_zone_index = zi
		)
		hud_layer.add_child(world_map_modal)


func _on_main_menu_quick_action(action_id: String) -> void:
	match action_id:
		"toggle_bag_items":
			toggle_dropped_items_visible()
		"pickup_bag_items":
			pickup_dropped_items()
		"open_pad_settings":
			if mobile_pad != null and is_instance_valid(mobile_pad) and mobile_pad.has_method(&"toggle_settings_modal"):
				mobile_pad.call(&"toggle_settings_modal")
		"open_budokai_bracket":
			if budokai_tournament != null and budokai_tournament.has_method(&"open_bracket_modal"):
				budokai_tournament.call(&"open_bracket_modal")
		"open_world_map_modal":
			open_world_map_modal()
		"open_debug_modal":
			open_debug_modal()
		"toggle_pk_mode":
			set_pk_tan_sat_enabled(not pk_tan_sat_enabled)
		"logout_session":
			logout_requested.emit()
		"cycle_playable_hero":
			var heroes := get_playable_hero_entries()
			if heroes.size() >= 2:
				var next_idx := 0
				for i in range(heroes.size()):
					if str(heroes[i].get("character_id", "")) == active_character_id:
						next_idx = (i + 1) % heroes.size()
						break
				var next_cid := str(heroes[next_idx].get("character_id", ""))
				if not next_cid.is_empty():
					if field_mode_enabled:
						set_field_hero_visible(true, next_cid)
					else:
						select_character(next_cid)


func open_debug_modal() -> void:
	_close_all_overlay_modals_except("debug")
	if debug_mod_modal != null and is_instance_valid(debug_mod_modal):
		debug_mod_modal.call(&"open_modal")


func close_debug_modal() -> void:
	if debug_mod_modal != null and is_instance_valid(debug_mod_modal):
		debug_mod_modal.call(&"close_modal")


func is_debug_modal_open() -> bool:
	return debug_mod_modal != null and is_instance_valid(debug_mod_modal) and debug_mod_modal.visible


func open_world_map_modal() -> void:
	_close_all_overlay_modals_except("world_map")
	if world_map_modal != null and is_instance_valid(world_map_modal):
		world_map_modal.call(&"open_modal")


func close_world_map_modal() -> void:
	if world_map_modal != null and is_instance_valid(world_map_modal):
		world_map_modal.call(&"close_modal")


func is_world_map_modal_open() -> bool:
	return world_map_modal != null and is_instance_valid(world_map_modal) and world_map_modal.visible


func _close_all_overlay_modals_except(keep_modal: String = "") -> void:
	if keep_modal != "main_menu":
		close_main_menu()
	if keep_modal != "debug":
		close_debug_modal()
	if keep_modal != "world_map":
		close_world_map_modal()
	if keep_modal != "ruler" and ruler_modal_visible:
		set_ruler_modal_visible(false)
	if keep_modal != "budokai" and budokai_tournament != null:
		if budokai_tournament.has_method(&"close_registration_modal"):
			budokai_tournament.call(&"close_registration_modal")
		if budokai_tournament.has_method(&"close_bracket_modal"):
			budokai_tournament.call(&"close_bracket_modal")
	if keep_modal != "pad_settings" and mobile_pad != null and is_instance_valid(mobile_pad):
		var sp: Variant = mobile_pad.get("_settings_panel")
		if sp is Control and is_instance_valid(sp):
			(sp as Control).visible = false


func is_any_blocking_modal_open() -> bool:
	if is_main_menu_open() or is_debug_modal_open() or is_world_map_modal_open():
		return true
	if ruler_modal != null and is_instance_valid(ruler_modal) and ruler_modal.visible:
		return true
	if wish_panel != null and is_instance_valid(wish_panel) and wish_panel.visible:
		return true
	if budokai_tournament != null:
		if budokai_tournament.has_method(&"is_registration_modal_open") and bool(budokai_tournament.call(&"is_registration_modal_open")):
			return true
		if budokai_tournament.has_method(&"is_bracket_modal_open") and bool(budokai_tournament.call(&"is_bracket_modal_open")):
			return true
	if mobile_pad != null and is_instance_valid(mobile_pad):
		var sp: Variant = mobile_pad.get("_settings_panel")
		if sp is Control and is_instance_valid(sp) and (sp as Control).visible:
			return true
	return false


func open_main_menu() -> void:
	_close_all_overlay_modals_except("main_menu")
	if main_menu_modal != null and is_instance_valid(main_menu_modal):
		main_menu_modal.call(&"open_modal")


func close_main_menu() -> void:
	if main_menu_modal != null and is_instance_valid(main_menu_modal):
		main_menu_modal.call(&"close_modal")


func toggle_main_menu() -> bool:
	if is_main_menu_open():
		close_main_menu()
		return false
	open_main_menu()
	return is_main_menu_open()


func is_main_menu_open() -> bool:
	return main_menu_modal != null and is_instance_valid(main_menu_modal) and main_menu_modal.visible


func get_main_menu_entries() -> Array[Dictionary]:
	if main_menu_modal != null and is_instance_valid(main_menu_modal):
		return main_menu_modal.call(&"get_menu_entries") as Array[Dictionary]
	return []


func select_main_menu_entry(item_id: String) -> Dictionary:
	if main_menu_modal != null and is_instance_valid(main_menu_modal):
		return main_menu_modal.call(&"select_item", item_id) as Dictionary
	return {}


func _bind_rpg_tactile_recursive(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node == mobile_pad or node == map_transition_header:
		return
	if node is BaseButton:
		RpgUiKitScript.attach_tactile_feedback(node as BaseButton)
	for ch in node.get_children():
		_bind_rpg_tactile_recursive(ch)


func _sync_infinite_mana_button() -> void:
	if infinite_mana_button == null or not is_instance_valid(infinite_mana_button):
		return
	if hero_infinite_mana_enabled:
		infinite_mana_button.text = "♾️ Vô hạn mana: BẬT"
		infinite_mana_button.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0, 1.0))
	else:
		infinite_mana_button.text = "♾️ Vô hạn mana: TẮT"
		infinite_mana_button.remove_theme_color_override("font_color")


func set_infinite_mana_enabled(enabled: bool) -> void:
	hero_infinite_mana_enabled = enabled
	_ensure_field_manager()
	field_manager.set_player_infinite_mana(enabled)
	_sync_infinite_mana_button()
	_sync_field_pad_state()
	_update_hud()
	queue_redraw()


func _sync_pk_toggle_button() -> void:
	if pk_toggle_button == null or not is_instance_valid(pk_toggle_button):
		return
	if current_map_peaceful_zone:
		pk_toggle_button.text = "◆ Khu Hòa Bình"
		pk_toggle_button.add_theme_color_override("font_color", Color(0.55, 0.96, 0.80, 1.0))
		return
	if pk_tan_sat_enabled:
		pk_toggle_button.text = "☠️ Tàn sát: BẬT"
		pk_toggle_button.add_theme_color_override("font_color", Color(1.0, 0.24, 0.24, 1.0))
	else:
		pk_toggle_button.text = "🛡️ PK: TẮT"
		pk_toggle_button.remove_theme_color_override("font_color")


func set_pk_tan_sat_enabled(enabled: bool) -> void:
	if enabled and current_map_peaceful_zone:
		_notify_peaceful_zone_blocked()
		enabled = false
	pk_tan_sat_enabled = enabled
	_ensure_field_manager()
	field_manager.set_pk_tan_sat_enabled(enabled)
	if alpha_session_active and zone_sync != null:
		zone_sync.send_pk_mode(enabled)
	_sync_pk_toggle_button()
	_update_hud()
	queue_redraw()


func _sync_immortal_button() -> void:
	if immortal_button == null or not is_instance_valid(immortal_button):
		return
	if hero_immortal_enabled:
		immortal_button.text = "🛡️ Bất tử: BẬT"
		immortal_button.add_theme_color_override("font_color", Color(1.0, 0.90, 0.30, 1.0))
	else:
		immortal_button.text = "🛡️ Bất tử: TẮT"
		immortal_button.remove_theme_color_override("font_color")


func _sync_monster_range_button() -> void:
	if monster_range_button == null or not is_instance_valid(monster_range_button):
		return
	if show_monster_ranges_enabled:
		monster_range_button.text = "🎯 Tầm quái: BẬT"
		monster_range_button.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62, 1.0))
	else:
		monster_range_button.text = "🎯 Tầm quái: TẮT"
		monster_range_button.remove_theme_color_override("font_color")


func set_hero_immortal(enabled: bool) -> void:
	hero_immortal_enabled = enabled
	_ensure_field_manager()
	field_manager.set_player_immortal(enabled)
	_sync_immortal_button()
	_update_hud()
	queue_redraw()


func set_show_monster_ranges(enabled: bool) -> void:
	show_monster_ranges_enabled = enabled
	show_grid_overlay = enabled
	_ensure_field_manager()
	field_manager.show_monster_ranges = enabled
	_sync_monster_range_button()
	_update_hud()
	queue_redraw()


func _setup_map_transition_header(hud_layer: Node) -> void:
	if hud_layer == null or (map_transition_header != null and is_instance_valid(map_transition_header)):
		return
	map_transition_header = PanelContainer.new()
	map_transition_header.name = "MapTransitionFrostedHeader"
	map_transition_header.visible = false
	map_transition_header.mouse_filter = Control.MOUSE_FILTER_STOP
	var glass_sb := StyleBoxFlat.new()
	glass_sb.bg_color = Color(0.08, 0.14, 0.24, 0.72)
	glass_sb.border_color = Color(0.86, 0.96, 1.0, 0.82)
	glass_sb.set_border_width_all(2)
	glass_sb.set_corner_radius_all(16)
	glass_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	glass_sb.shadow_size = 8
	glass_sb.content_margin_left = 18.0
	glass_sb.content_margin_right = 18.0
	glass_sb.content_margin_top = 8.0
	glass_sb.content_margin_bottom = 8.0
	map_transition_header.add_theme_stylebox_override("panel", glass_sb)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_transition_header.add_child(vbox)

	map_transition_title_lbl = Label.new()
	map_transition_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_transition_title_lbl.add_theme_font_size_override("font_size", 22)
	map_transition_title_lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0))
	map_transition_title_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.08, 0.16, 0.95))
	map_transition_title_lbl.add_theme_constant_override("outline_size", 4)
	map_transition_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(map_transition_title_lbl)

	map_transition_sub_lbl = Label.new()
	map_transition_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_transition_sub_lbl.add_theme_font_size_override("font_size", 13)
	map_transition_sub_lbl.add_theme_color_override("font_color", Color(0.62, 0.92, 1.0, 0.92))
	map_transition_sub_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.08, 0.16, 0.88))
	map_transition_sub_lbl.add_theme_constant_override("outline_size", 2)
	map_transition_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(map_transition_sub_lbl)

	map_transition_button = Button.new()
	map_transition_button.name = "TransitionTriggerBtn"
	map_transition_button.flat = true
	map_transition_button.text = ""
	map_transition_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var empty_sb := StyleBoxEmpty.new()
	for st_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		map_transition_button.add_theme_stylebox_override(st_name, empty_sb)
	map_transition_button.pressed.connect(func() -> void:
		trigger_active_map_transition()
	)
	map_transition_header.add_child(map_transition_button)
	hud_layer.add_child(map_transition_header)


func _setup_world_portal_layer() -> void:
	if not bool(stage_config.get("has_transition_header", false)):
		if _world_portal_layer != null and is_instance_valid(_world_portal_layer):
			_world_portal_layer.visible = false
		return
	if _world_portal_layer == null or not is_instance_valid(_world_portal_layer):
		_world_portal_layer = Node2D.new()
		_world_portal_layer.name = "WorldTransitionPortals"
		_world_portal_layer.z_index = 85
		_world_portal_layer.draw.connect(_on_world_portal_layer_draw)
		add_child(_world_portal_layer)
	_world_portal_layer.visible = true
	_world_portal_layer.queue_redraw()


func _draw_single_world_frosted_portal(canvas: CanvasItem, side: String, spec: Dictionary, is_touching: bool) -> void:
	MapPortalControllerScript.draw_single_world_frosted_portal(self, canvas, side, spec, is_touching)


func _on_world_portal_layer_draw() -> void:
	if _world_portal_layer == null or not bool(stage_config.get("has_transition_header", false)):
		return
	var trans_cfg: Variant = stage_config.get("transitions", {})
	if not (trans_cfg is Dictionary):
		return
	var tdict := trans_cfg as Dictionary
	var l_val: Variant = tdict.get("left", null)
	if l_val is Dictionary and not (l_val as Dictionary).is_empty():
		_draw_single_world_frosted_portal(_world_portal_layer, "left", l_val as Dictionary, _active_transition_side == "left")
	var r_val: Variant = tdict.get("right", null)
	if r_val is Dictionary and not (r_val as Dictionary).is_empty():
		_draw_single_world_frosted_portal(_world_portal_layer, "right", r_val as Dictionary, _active_transition_side == "right")
	var t_val: Variant = tdict.get("top", null)
	if t_val is Dictionary and not (t_val as Dictionary).is_empty():
		_draw_single_world_frosted_portal(_world_portal_layer, "top", t_val as Dictionary, _active_transition_side == "top")
	var extra_edges: Variant = tdict.get("extra_edges", [])
	if extra_edges is Array:
		for xi in range((extra_edges as Array).size()):
			var xspec_v: Variant = (extra_edges as Array)[xi]
			if xspec_v is Dictionary and not (xspec_v as Dictionary).is_empty():
				var xspec := xspec_v as Dictionary
				var xside := "edge_extra:%s" % str(xspec.get("id", str(xi)))
				_draw_single_world_frosted_portal(_world_portal_layer, xside, xspec, _active_transition_side == xside)
	var ent_val: Variant = tdict.get("entrances", [])
	if ent_val is Array:
		for ei in range((ent_val as Array).size()):
			var espec_v: Variant = (ent_val as Array)[ei]
			if espec_v is Dictionary and not (espec_v as Dictionary).is_empty():
				var espec := espec_v as Dictionary
				var eside := "entrance:%s" % str(espec.get("id", str(ei)))
				MapPortalControllerScript.draw_entrance_portal(self, _world_portal_layer, espec, _active_transition_side == eside)


func _ensure_map_loading_overlay() -> Control:
	if _map_loading_overlay != null and is_instance_valid(_map_loading_overlay):
		return _map_loading_overlay
	if _map_loading_layer == null or not is_instance_valid(_map_loading_layer):
		_map_loading_layer = CanvasLayer.new()
		_map_loading_layer.name = "MapTransitionLoadingLayer"
		_map_loading_layer.layer = 96
		add_child(_map_loading_layer)
	_map_loading_overlay = DragonBallLoadingOverlayScript.new()
	_map_loading_overlay.name = "MapTransitionLoadingOverlay"
	_map_loading_overlay.step_duration_s = 0.14
	_map_loading_layer.add_child(_map_loading_overlay)
	if not display_layout_info.is_empty() and _map_loading_overlay.has_method("apply_safe_area"):
		_map_loading_overlay.call("apply_safe_area", display_layout_info)
	return _map_loading_overlay


func _get_portal_world_rect(side: String, spec: Dictionary) -> Rect2:
	return MapPortalControllerScript.get_portal_world_rect(self, side, spec)


func get_portal_header_world_rect(side: String, spec: Dictionary) -> Rect2:
	return MapPortalControllerScript.get_header_world_rect(self, side, spec)


func is_portal_header_visible(side: String, spec: Dictionary) -> bool:
	return MapPortalControllerScript.is_portal_header_visible(self, side, spec)


func get_visible_portal_header_sides() -> Array[String]:
	return MapPortalControllerScript.get_visible_portal_header_sides(self)


func try_click_portal_header_at_world_pos(world_pos: Vector2) -> bool:
	if _map_transition_in_progress or _map_transition_cooldown_s > 0.0:
		return false
	if field_mode_enabled and field_manager != null and (not bool(field_manager.get("player_spawned")) or bool(field_manager.get("player_dead"))):
		return false
	var hit: Dictionary = MapPortalControllerScript.hit_test_portal_header(self, world_pos)
	if hit.is_empty():
		return false
	_active_transition_side = str(hit.get("side", ""))
	_active_transition_spec = (hit.get("spec", {}) as Dictionary).duplicate(true)
	_portal_click_flash_side = _active_transition_side
	_portal_click_flash_s = 0.28
	var inter_action := str(_active_transition_spec.get("interaction_action", "")).strip_edges()
	if not inter_action.is_empty():
		if budokai_tournament != null and budokai_tournament.has_method(&"handle_lobby_interaction"):
			return bool(budokai_tournament.call(&"handle_lobby_interaction", inter_action))
		return false
	if bool(_active_transition_spec.get("pending_next_map", false)) or str(_active_transition_spec.get("target_map_id", "")).strip_edges().is_empty():
		if wish_notice_label != null and is_instance_valid(wish_notice_label):
			wish_notice_label.text = str(_active_transition_spec.get("pending_notice", "◆ Khu vực tiếp theo sắp mở!"))
			wish_notice_label.visible = true
			_wish_notice_timer_s = 2.4
		return true
	return trigger_active_map_transition()


func _is_player_physically_touching_portal(side: String, spec: Dictionary) -> bool:
	return MapPortalControllerScript.is_player_physically_touching_portal(self, side, spec)


func _update_map_transition_header() -> void:
	MapPortalControllerScript.update_map_transition_header(self)


func _step_portal_character_touch(move_dir_x: int, move_up: bool = false) -> void:
	MapPortalControllerScript.step_portal_character_touch(self, move_dir_x, move_up)


func trigger_active_map_transition() -> bool:
	if _map_transition_in_progress or _active_transition_side.is_empty() or _active_transition_spec.is_empty():
		return false
	if bool(_active_transition_spec.get("pending_next_map", false)):
		if wish_notice_label != null and is_instance_valid(wish_notice_label):
			wish_notice_label.text = str(_active_transition_spec.get("pending_notice", "◆ Khu vực tiếp theo sắp mở!"))
			wish_notice_label.visible = true
			_wish_notice_timer_s = 2.4
		return false
	var target_map := str(_active_transition_spec.get("target_map_id", "")).strip_edges()
	if target_map.is_empty():
		return false
	if target_map == "budokai_lobby" and budokai_tournament != null and not bool(budokai_tournament.call(&"can_enter_budokai_lobby_via_portal")):
		return false
	var target_name := str(_active_transition_spec.get("target_display_name", target_map))
	var target_spawn_x := float(_active_transition_spec.get("spawn_x", -999999.0))
	var target_spawn_y := float(_active_transition_spec.get("spawn_y", -999999.0))
	var face_left := bool(_active_transition_spec.get("facing_left", false))
	_map_transition_cooldown_s = 0.50
	if DisplayServer.get_name() == "headless":
		return switch_map(target_map, target_spawn_x, face_left, true, target_spawn_y)
	_map_transition_in_progress = true
	var overlay := _ensure_map_loading_overlay()
	overlay.call("start_loading", "Đang di chuyển tới %s..." % target_name, 12.0)
	call_deferred("_execute_async_map_transition", target_map, target_spawn_x, face_left, target_spawn_y)
	return true


func _execute_async_map_transition(target_map: String, target_spawn_x: float, face_left: bool, target_spawn_y: float = -999999.0) -> void:
	var tree := get_tree()
	if tree != null:
		await tree.process_frame
		await tree.process_frame
	switch_map(target_map, target_spawn_x, face_left, true, target_spawn_y)
	if tree != null:
		await tree.process_frame
		await tree.create_timer(0.20).timeout
	if _map_loading_overlay != null and is_instance_valid(_map_loading_overlay):
		_map_loading_overlay.call("finish_success")
	_map_transition_in_progress = false


func get_map_transition_state() -> Dictionary:
	var has_portal := _world_portal_layer != null and is_instance_valid(_world_portal_layer) and _world_portal_layer.visible
	var vis_sides := MapPortalControllerScript.get_visible_portal_header_sides(self)
	return {
		"current_map_id": current_map_id,
		"current_display_name": str(stage_config.get("display_name", current_map_id)),
		"portal_layer_visible": has_portal,
		"portal_width_px": float(_active_transition_spec.get("portal_width_px", 26.0)),
		"header_visible": (not vis_sides.is_empty()) or (not _active_transition_side.is_empty()),
		"visible_header_sides": vis_sides,
		"portal_touching": not _active_transition_side.is_empty(),
		"pending_next_map": bool(_active_transition_spec.get("pending_next_map", false)),
		"side": _active_transition_side,
		"target_map_id": str(_active_transition_spec.get("target_map_id", "")),
		"target_display_name": str(_active_transition_spec.get("target_display_name", "")),
	}


func _sync_map_switch_button() -> void:
	if map_switch_button != null and is_instance_valid(map_switch_button):
		if current_map_id == "cell_arena":
			map_switch_button.text = "🏔️ Núi Teinan"
			map_switch_button.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0, 1.0))
		else:
			map_switch_button.text = "🏟️ Đấu Trường"
			map_switch_button.remove_theme_color_override("font_color")
	if map_selector != null and is_instance_valid(map_selector):
		_map_selector_syncing = true
		for i in range(map_selector.item_count):
			if str(map_selector.get_item_metadata(i)) == current_map_id:
				map_selector.select(i)
				break
		_map_selector_syncing = false


func _load_floor_profile_from_cfg(terrain_doc: Dictionary, stage_doc: Dictionary) -> void:
	_active_floor_profile.clear()
	var raw_prof: Variant = null
	var g_doc: Variant = terrain_doc.get("ground", {})
	if g_doc is Dictionary and g_doc.has("floor_profile"):
		raw_prof = g_doc.get("floor_profile")
	if raw_prof == null:
		var gp_doc: Variant = stage_doc.get("gameplay", {})
		if gp_doc is Dictionary and gp_doc.has("floor_profile"):
			raw_prof = gp_doc.get("floor_profile")
	if raw_prof is Array:
		for item in raw_prof:
			if item is Dictionary and item.has("x") and item.has("y"):
				var knot := {"x": float(item["x"]), "y": float(item["y"])}
				if bool(item.get("walkable", false)):
					knot["walkable"] = true
				_active_floor_profile.append(knot)
		_active_floor_profile.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["x"]) < float(b["x"])
		)


func _sample_floor_profile_y(world_x: float) -> float:
	return TerrainGeometryScript.sample_floor_profile_y(_active_floor_profile, world_x, ground_y)


func _floor_profile_slope_at(world_x: float) -> float:
	return TerrainGeometryScript.floor_profile_slope_at(_active_floor_profile, world_x)


func _resolve_map_paths(target_id: String) -> Array[String]:
	return WorldMapRegistryScript.resolve_map_paths(target_id)


func switch_map(map_id: String, override_spawn_x: float = -999999.0, override_facing_left: bool = false, has_facing_override: bool = false, override_spawn_y: float = -999999.0) -> bool:
	var target_id := map_id.strip_edges()
	if target_id.is_empty():
		target_id = "rocky_plateau"
	var paths := _resolve_map_paths(target_id)
	var stage_p := paths[0]
	var terrain_p := paths[1]
	var new_stage := _read_json_dict(stage_p)
	var new_terrain := _read_json_dict(terrain_p)
	if new_stage.is_empty() or new_terrain.is_empty():
		return false

	current_map_id = target_id
	stage_config = new_stage
	terrain_config = new_terrain
	_terrain_cache_key = 0
	_active_transition_side = ""
	_active_transition_spec.clear()
	if map_transition_header != null and is_instance_valid(map_transition_header):
		map_transition_header.visible = false
	if _foreground_trees != null and is_instance_valid(_foreground_trees):
		_foreground_trees.queue_free()
	_foreground_trees = null
	if _foreground_flora != null and is_instance_valid(_foreground_flora):
		_foreground_flora.queue_free()
	_foreground_flora = null
	_teardown_interactive_water_layers()
	_teardown_ambient_traffic_layer()
	_teardown_ambient_crowd_layer()
	_teardown_ambient_smoke_layer()
	_teardown_ambient_rain_layer()
	_teardown_ambient_electric_layer()
	_teardown_ambient_fire_layer()
	_teardown_ambient_lightning_layer()
	_teardown_ambient_sandstorm_layer()
	_teardown_ambient_ocean_layer()
	_teardown_ambient_fog_wave_layer()
	_teardown_ambient_wind_debris_layer()
	_cancel_spawn_pipe_climb_fx()
	_teardown_floating_debris_layers()
	_teardown_vip_booth_layer()
	_teardown_foreground_props_layer()
	for dust_item in _active_dust_fx:
		if dust_item is Dictionary:
			var sp_dust: Variant = (dust_item as Dictionary).get("sprite", null)
			if sp_dust is Node and is_instance_valid(sp_dust):
				(sp_dust as Node).queue_free()
	_active_dust_fx.clear()
	_camera_vertical_follow_cfg.clear()
	_interactive_water_cfg.clear()
	_ambient_traffic_cfg.clear()
	_ambient_crowd_cfg.clear()
	_ambient_smoke_cfg.clear()
	_ambient_rain_cfg.clear()
	_ambient_electric_cfg.clear()
	_ambient_fire_cfg.clear()
	_ambient_lightning_cfg.clear()
	_ambient_sandstorm_cfg.clear()
	_ambient_ocean_cfg.clear()
	_ambient_fog_wave_cfg.clear()
	_ambient_wind_debris_cfg.clear()
	_floating_debris_cfg.clear()
	_vip_booth_cfg.clear()
	_foreground_props_cfg.clear()
	_water_enabled = false
	_pending_portal_notice_shown = false
	_map_transition_cooldown_s = 0.45

	var reg_map_entry: Dictionary = WorldMapRegistryScript.get_map_entry(current_map_id)
	var is_reg_zoned := bool(reg_map_entry.get("zoned", true))
	var reg_zone_cnt := maxi(1, int(reg_map_entry.get("zone_count", 20)))
	if not is_reg_zoned:
		current_zone_index = 0
	else:
		current_zone_index = clampi(current_zone_index, 0, reg_zone_cnt - 1)
	if zone_selector != null and is_instance_valid(zone_selector):
		_zone_selector_syncing = true
		zone_selector.select(clampi(current_zone_index, 0, maxi(0, zone_selector.item_count - 1)))
		_zone_selector_syncing = false
	current_map_peaceful_zone = bool(stage_config.get("peaceful_zone", reg_map_entry.get("peaceful_zone", false)))
	if current_map_peaceful_zone:
		if hero_auto_battle_enabled:
			set_hero_auto_battle(false)
		if pk_tan_sat_enabled:
			pk_tan_sat_enabled = false
			if alpha_session_active and zone_sync != null:
				zone_sync.send_pk_mode(false)
	_sync_pk_toggle_button()

	_fixed_single_view_map = bool(stage_config.get("fixed_single_view", false))
	var gp: Dictionary = stage_config.get("gameplay", {})
	ground_y = float(gp.get("ground_y", 840.0))
	player_spawn_x = float(gp.get("player_spawn_x", 560.0))
	player_spawn_y = float(gp.get("player_spawn_y", -999999.0))
	dummy_spawn_x = float(gp.get("dummy_spawn_x", 1360.0))
	var fl_sw: Variant = gp.get("flight", {})
	if fl_sw is Dictionary:
		fly_min_y = float((fl_sw as Dictionary).get("min_y", 60.0))
		fly_default_y = float((fl_sw as Dictionary).get("default_y", 250.0))
	terrain_platforms.clear()
	var raw_plats: Variant = terrain_config.get("platforms", [])
	if raw_plats is Array:
		for p in raw_plats:
			if p is Dictionary:
				terrain_platforms.append(p)
	_load_floor_profile_from_cfg(terrain_config, stage_config)

	if _fixed_single_view_map:
		_extended_map_res_path = ""
		_extended_step_configs.clear()
		_foreground_trees_cfg = {}
		var map_cfg: Dictionary = stage_config.get("map", {})
		var wb: Dictionary = map_cfg.get("world_bounds", {})
		_map_left_x = float(wb.get("left_x", 0.0))
		_map_right_x = float(wb.get("right_x", 2460.0))
		_map_top_y = float(wb.get("top_y", 0.0))
		_map_bottom_y = float(wb.get("bottom_y", 1080.0))
		var ac_val: Variant = map_cfg.get("ambient_crowd", {})
		if ac_val is Dictionary and bool((ac_val as Dictionary).get("enabled", false)):
			_ambient_crowd_cfg = ac_val as Dictionary
		var vb_val: Variant = map_cfg.get("vip_booth", {})
		if vb_val is Dictionary and bool((vb_val as Dictionary).get("enabled", false)):
			_vip_booth_cfg = vb_val as Dictionary
	else:
		_load_extended_map_config()
		if _foreground_pillars != null and is_instance_valid(_foreground_pillars):
			_foreground_pillars.visible = false

	ai_controller.configure_from_stage(stage_config)
	_apply_stage_layout()
	_setup_foreground_pillars()
	_update_walkable_bounds()
	_sync_map_switch_button()

	_camera_shake_timer_s = 0.0
	_camera_shake_amp_px = 0.0
	_camera_vel_y = 0.0
	if _arena_camera != null and is_instance_valid(_arena_camera):
		_arena_camera.offset = Vector2.ZERO

	if field_mode_enabled and field_manager != null:
		var saved_cid := active_character_id if not active_character_id.is_empty() else DEFAULT_HERO_ID
		var had_player := bool(field_manager.player_spawned)
		var saved_goku_ssj := false
		var saved_goku_stamina := 100.0
		var saved_goku_ki := 50.0
		if had_player and player_node != null and is_instance_valid(player_node) and _is_hero_songoku(player_node) and not (player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion"))):
			saved_goku_ssj = bool(player_node.get("is_ssj"))
			saved_goku_stamina = float(player_node.get("stamina"))
			saved_goku_ki = float(player_node.get("ki"))
		var spawn_monsters := (not current_map_peaceful_zone) and bool(stage_config.get("monsters_enabled", current_map_id != "cell_arena"))
		_clear_dropped_items()
		field_manager.start_field(false, spawn_monsters)
		field_manager.set_peaceful_zone(current_map_peaceful_zone)
		field_manager.set_pk_tan_sat_enabled(pk_tan_sat_enabled)
		field_manager.set_player_infinite_mana(hero_infinite_mana_enabled)
		field_manager.set_player_immortal(hero_immortal_enabled)
		if had_player:
			var reg_entry: Dictionary = WorldMapRegistryScript.get_map_entry(current_map_id)
			var use_stage_spawn := bool(reg_entry.get("use_stage_spawn_on_switch", current_map_id != "rocky_plateau"))
			var custom_x := override_spawn_x if override_spawn_x > -900000.0 else (player_spawn_x if use_stage_spawn else -999999.0)
			var custom_y := override_spawn_y if override_spawn_y > -900000.0 else (player_spawn_y if use_stage_spawn else -999999.0)
			set_field_hero_visible(true, saved_cid, custom_x, custom_y)
			if saved_goku_ssj and player_node != null and is_instance_valid(player_node) and _is_hero_songoku(player_node):
				player_node.set("is_ssj", true)
				player_node.set("stamina", saved_goku_stamina)
				player_node.set("ki", saved_goku_ki)
				var g_spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
				if g_spr != null and g_spr.sprite_frames != null and g_spr.sprite_frames.has_animation(&"idle_ssj_aura"):
					g_spr.play(&"idle_ssj_aura")
				_sync_field_pad_state()
			if has_facing_override and player_node != null and is_instance_valid(player_node):
				player_facing_left = override_facing_left
				player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)
	elif player_node != null and is_instance_valid(player_node):
		var eff_sx := override_spawn_x if override_spawn_x > -900000.0 else player_spawn_x
		var px := clampf(eff_sx, walkable_min_x, walkable_max_x)
		var eff_sy := override_spawn_y if override_spawn_y > -900000.0 else (player_spawn_y if player_spawn_y > -900000.0 else _ground_y_at(px))
		player_node.position = Vector2(px, eff_sy)
		player_vy = 0.0
		if has_facing_override:
			player_facing_left = override_facing_left
			player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)

	if budokai_tournament != null:
		budokai_tournament.on_map_changed(current_map_id)
	var sync_target_map := zone_sync.pending_map_id if (zone_sync != null and not zone_sync.pending_map_id.is_empty()) else (zone_sync.current_map_id if zone_sync != null else "")
	if alpha_session_active and zone_sync != null and sync_target_map != current_map_id:
		var net_sx := player_node.position.x if (player_node != null and is_instance_valid(player_node)) else (override_spawn_x if override_spawn_x > -900000.0 else player_spawn_x)
		var net_sy := player_node.position.y if (player_node != null and is_instance_valid(player_node)) else (override_spawn_y if override_spawn_y > -900000.0 else (player_spawn_y if player_spawn_y > -900000.0 else _ground_y_at(net_sx)))
		zone_sync.request_zone_switch(current_map_id, current_zone_index, net_sx, net_sy, player_facing_left, has_facing_override)

	_trigger_spawn_pipe_climb_if_configured()
	_update_follow_camera()
	_update_map_transition_header()
	_update_hud(true)
	queue_redraw()
	return true


func set_sandbox_map_id(map_id: String, map_stage_override: Dictionary = {}) -> void:
	current_map_id = map_id.strip_edges()
	if current_map_id.is_empty():
		current_map_id = "rocky_plateau"
	if not map_stage_override.is_empty():
		stage_config = map_stage_override.duplicate(true)
	_sync_map_switch_button()
	_update_hud()
	queue_redraw()


func spawn_selected_boss_now(boss_cid: String = "") -> Dictionary:
	if current_map_peaceful_zone:
		_notify_peaceful_zone_blocked()
		return {}
	var cid := boss_cid.strip_edges()
	if cid.is_empty() and boss_selector != null and is_instance_valid(boss_selector) and boss_selector.selected >= 0:
		cid = str(boss_selector.get_item_metadata(boss_selector.selected))
	if cid.is_empty():
		cid = "drum"
	if not field_mode_enabled:
		enable_field_mode(true, true)
	elif field_manager != null and (not field_manager.player_spawned or player_node == null):
		set_field_hero_visible(true)
	if field_manager == null:
		return {}
	var b := field_manager.spawn_boss(cid) as Dictionary
	_update_hud()
	queue_redraw()
	return b


func spawn_boss_drum_now() -> Dictionary:
	return spawn_selected_boss_now("drum")


func set_hud_ui_hidden(hidden: bool) -> void:
	hud_ui_hidden = hidden
	_apply_minimal_gameplay_hud()
	if toggle_ui_button != null:
		toggle_ui_button.text = "👁️ Hiện UI" if hidden else "👁️ Ẩn UI"
	_apply_hud_safe_area()
	if not hidden:
		_update_hud(true)


func enable_field_mode(enabled: bool, spawn_hero: bool = false) -> void:
	field_mode_enabled = enabled
	_ensure_field_manager()
	if not enabled:
		field_manager.clear_all()
		var role_hud := get_node_or_null("ArenaRoleHud") as CanvasLayer
		if role_hud != null:
			role_hud.visible = true
		return
	utility_ai_enabled = false
	_clear_fighter(dummy_node)
	dummy_node = null
	_clear_fighter(player_node)
	player_node = null
	_clear_dropped_items()
	var role_hud := get_node_or_null("ArenaRoleHud") as CanvasLayer
	if role_hud != null:
		role_hud.visible = false
	field_manager.start_field(false, (not current_map_peaceful_zone) and bool(stage_config.get("monsters_enabled", current_map_id != "cell_arena")))
	field_manager.set_peaceful_zone(current_map_peaceful_zone)
	field_manager.set_pk_tan_sat_enabled(pk_tan_sat_enabled)
	set_field_hero_visible(spawn_hero)
	_update_follow_camera()
	_update_hud()
	queue_redraw()


func _spawn_field_hero(char_id: String) -> bool:
	var entry := _find_character_entry(char_id)
	if entry.is_empty():
		return false
	var prefab_path := _resolve_prefab_path(entry)
	if prefab_path.is_empty() or not ResourceLoader.exists(prefab_path):
		return false
	var loaded_res: Resource = ResourceLoader.load(prefab_path)
	if not (loaded_res is PackedScene):
		return false
	var packed := loaded_res as PackedScene
	_clear_fighter(player_node)
	var p_inst: Node = packed.instantiate()
	if not (p_inst is Node2D):
		return false
	player_node = p_inst as Node2D
	var parent_layer: Node = fighters_layer if fighters_layer != null else self
	parent_layer.add_child(player_node)
	player_node.name = "PlayerFighter"
	active_character_id = char_id
	player_facing_left = false
	player_vy = 0.0
	_player_drop_timer_s = 0.0
	_prev_player_on_ground = not _is_flying_entry(entry)
	_step_dust_accum_px = 0.0
	char_scale = _get_entry_default_scale(entry)
	_player_turn_boost_s = 0.0
	_player_turn_elapsed_s = 0.0
	_player_turn_duration_s = 0.0
	player_light_cooldown_s = 0.0
	_player_light_clip_active = false
	if player_node.get("external_orb_managed") != null:
		player_node.set("external_orb_managed", true)
	_update_walkable_bounds()
	var spawn_x := walkable_min_x + 24.0
	var spawn_y := _get_entry_flight_y(entry) if _is_flying_entry(entry) else _ground_y_at(spawn_x)
	_configure_fighter_instance(player_node, spawn_x, spawn_y, false, char_scale)
	player_node.z_as_relative = true
	player_node.z_index = get_fighter_layer_z(char_id, true)
	return true


func set_field_hero_visible(visible_flag: bool, hero_char_id: String = "", custom_spawn_x: float = -999999.0, custom_spawn_y: float = -999999.0) -> void:
	_ensure_field_manager()
	var wanted_cid := hero_char_id.strip_edges()
	if wanted_cid.is_empty():
		var cur_entry := _find_character_entry(active_character_id)
		var cur_role := str(cur_entry.get("role", cur_entry.get("combat_role", ""))).to_lower()
		if not active_character_id.is_empty() and (cur_role == "hero" or active_character_id == DEFAULT_HERO_ID):
			wanted_cid = active_character_id
		else:
			wanted_cid = DEFAULT_HERO_ID
	var resolved_cid := wanted_cid if not _find_character_entry(wanted_cid).is_empty() else (DEFAULT_HERO_ID if not _find_character_entry(DEFAULT_HERO_ID).is_empty() else "drum")
	active_character_id = resolved_cid
	if field_manager != null and field_manager.has_method(&"reset_hero_combat_state"):
		field_manager.reset_hero_combat_state(true)
	if visible_flag:
		if _spawn_field_hero(resolved_cid):
			if (custom_spawn_x > -900000.0 or custom_spawn_y > -900000.0 or player_spawn_y > -900000.0) and player_node != null:
				var sx := clampf(custom_spawn_x if custom_spawn_x > -900000.0 else player_node.position.x, walkable_min_x, walkable_max_x)
				var entry := _find_character_entry(resolved_cid)
				var sy := _get_entry_flight_y(entry) if _is_flying_entry(entry) else (custom_spawn_y if custom_spawn_y > -900000.0 else (player_spawn_y if player_spawn_y > -900000.0 else _ground_y_at(sx)))
				player_node.position = Vector2(sx, sy)
			field_manager.player_spawned = true
			field_manager.player_hp = field_manager.player_max_hp
			field_manager.player_mana = CombatBalanceRegistryScript.get_base_stat(resolved_cid, "initial_mana", 0.0)
			field_manager.player_dead = false
			field_manager.player_respawn_timer_s = 0.0
			field_manager.refresh_pointer_valid()
			if mobile_pad != null and is_instance_valid(mobile_pad):
				mobile_pad.visible = true
				mobile_pad.configure_for_character(resolved_cid, _collect_clip_names(player_node), false)
				_sync_field_pad_state()
			if hero_avatar_panel != null and is_instance_valid(hero_avatar_panel):
				var hentry := _find_character_entry_ro(resolved_cid)
				var av_path := str(hentry.get("avatar_path", ""))
				if not av_path.is_empty() and ResourceLoader.exists(av_path):
					hero_avatar_rect.texture = _load_texture_2d(av_path)
				# Avatar now appears prominently background-free on the System Menu Header (ultra-minimal gameplay HUD!)
				hero_avatar_panel.visible = false
	else:
		_camera_shake_timer_s = 0.0
		_camera_shake_amp_px = 0.0
		if _arena_camera != null and is_instance_valid(_arena_camera):
			_arena_camera.offset = Vector2.ZERO
		_clear_fighter(player_node)
		player_node = null
		field_manager.player_spawned = false
		field_manager.player_dead = false
		field_manager.pointer_slot_id = ""
		field_manager.pointer_item_node = null
		if hero_avatar_panel != null and is_instance_valid(hero_avatar_panel):
			hero_avatar_panel.visible = false
		if mobile_pad != null and is_instance_valid(mobile_pad):
			mobile_pad.configure_for_character("", PackedStringArray(), false)
			mobile_pad.visible = false
	if toggle_hero_button != null:
		var hero_disp := "Son Goku" if resolved_cid == DEFAULT_HERO_ID else resolved_cid.capitalize()
		toggle_hero_button.text = "👤 Ẩn Tướng (%s)" % hero_disp if (field_manager != null and field_manager.player_spawned) else "👤 Hiện Tướng (%s)" % hero_disp
	_update_follow_camera()
	_update_hud()
	queue_redraw()


func configure_alpha_session(session: Dictionary, transport: NetworkTransport, sync: ZoneClientSync) -> bool:
	alpha_session_profile = session.duplicate(true)
	alpha_session_active = true
	_net_auth_rejected = false
	_net_reconnect_backoff_s = 3.0
	_net_reconnect_attempts = 0
	if transport != null:
		net_transport = transport
		if net_transport.has_signal("auth_rejected") and not net_transport.auth_rejected.is_connected(_on_alpha_auth_rejected):
			net_transport.auth_rejected.connect(_on_alpha_auth_rejected)
	if sync != null:
		zone_sync = sync
		if net_transport != null:
			zone_sync.attach_transport(net_transport)
		if not zone_sync.snapshot_applied.is_connected(_on_zone_snapshot_applied):
			zone_sync.snapshot_applied.connect(_on_zone_snapshot_applied)
		if not zone_sync.combat_event_received.is_connected(_on_zone_combat_event):
			zone_sync.combat_event_received.connect(_on_zone_combat_event)
		if zone_sync.has_signal("budokai_event_received") and not zone_sync.budokai_event_received.is_connected(_on_zone_budokai_event):
			zone_sync.budokai_event_received.connect(_on_zone_budokai_event)
		if not zone_sync.zone_switched.is_connected(_on_zone_switched):
			zone_sync.zone_switched.connect(_on_zone_switched)
		if zone_sync.has_signal("session_rejected") and not zone_sync.session_rejected.is_connected(_on_alpha_auth_rejected):
			zone_sync.session_rejected.connect(_on_alpha_auth_rejected)

	var req_cid := str(session.get("character_id", DEFAULT_HERO_ID)).strip_edges()
	# Upgrade legacy "drum" hero to Son Goku on live runtime (keep headless legacy alpha sync tests intact).
	if DisplayServer.get_name() != "headless" and (req_cid.is_empty() or req_cid == "drum") and not _find_character_entry(DEFAULT_HERO_ID).is_empty():
		req_cid = DEFAULT_HERO_ID
	if req_cid.is_empty() or _find_character_entry(req_cid).is_empty():
		req_cid = DEFAULT_HERO_ID if not _find_character_entry(DEFAULT_HERO_ID).is_empty() else "drum"
	var spawn_x := float(session.get("spawn_x", 560.0))
	var display_name := str(session.get("display_name", "Player"))

	enable_field_mode(true, false)
	_ensure_field_manager()
	field_manager.local_display_name = display_name
	field_manager.network_authoritative = true
	if not field_manager.combat_action_emitted.is_connected(_on_local_combat_action_emitted):
		field_manager.combat_action_emitted.connect(_on_local_combat_action_emitted)
	if not field_manager.player_pve_damage_emitted.is_connected(_on_local_player_pve_damage_emitted):
		field_manager.player_pve_damage_emitted.connect(_on_local_player_pve_damage_emitted)
	if not field_manager.player_defense_state_emitted.is_connected(_on_local_player_defense_state_emitted):
		field_manager.player_defense_state_emitted.connect(_on_local_player_defense_state_emitted)
	if not field_manager.player_recover_heal_emitted.is_connected(_on_local_player_recover_heal_emitted):
		field_manager.player_recover_heal_emitted.connect(_on_local_player_recover_heal_emitted)
	set_field_hero_visible(true, req_cid, spawn_x)
	_setup_alpha_session_hud()
	if zone_sync != null and zone_sync.last_snapshot_tick >= 0:
		_on_zone_snapshot_applied(zone_sync.last_snapshot_tick, {})
	return true


func _setup_alpha_session_hud() -> void:
	var hud_layer := get_node_or_null("HUDLayer")
	if hud_layer == null:
		return
	if logout_button == null:
		logout_button = Button.new()
		logout_button.name = "AlphaLogoutButton"
		logout_button.text = "Đăng xuất"
		logout_button.anchor_left = 0.0
		logout_button.anchor_right = 0.0
		logout_button.offset_left = 20.0
		logout_button.offset_right = 152.0
		logout_button.offset_top = 60.0
		logout_button.offset_bottom = 98.0
		logout_button.pressed.connect(func() -> void: logout_requested.emit())
		hud_layer.add_child(logout_button)
	if zone_selector == null:
		zone_selector = OptionButton.new()
		zone_selector.name = "AlphaZoneSelector"
		zone_selector.anchor_left = 0.0
		zone_selector.anchor_right = 0.0
		zone_selector.offset_left = 162.0
		zone_selector.offset_right = 316.0
		zone_selector.offset_top = 60.0
		zone_selector.offset_bottom = 98.0
		for z in range(20):
			zone_selector.add_item("Khu %d" % z, z)
		zone_selector.item_selected.connect(func(idx: int) -> void:
			if _zone_selector_syncing:
				return
			current_zone_index = clampi(idx, 0, 19)
			if zone_sync != null and alpha_session_active:
				var target_m := current_map_id if not current_map_id.is_empty() else zone_sync.current_map_id
				zone_sync.request_zone_switch(target_m, idx)
			else:
				_update_hud()
		)
		hud_layer.add_child(zone_selector)
	if zone_sync != null and zone_selector != null:
		_zone_selector_syncing = true
		zone_selector.select(clampi(zone_sync.current_zone_id, 0, 19))
		_zone_selector_syncing = false
	_apply_hud_safe_area()


func _on_zone_snapshot_applied(_tick: int, _payload: Dictionary) -> void:
	if not alpha_session_active or field_manager == null or zone_sync == null:
		return
	if zone_sync.current_map_id != current_map_id:
		return
	var local_uid := str(alpha_session_profile.get("user_id", zone_sync.local_user_id))
	field_manager.sync_from_zone_snapshot(zone_sync.players_by_id, zone_sync.monsters_by_id, local_uid)
	queue_redraw()


func _on_zone_combat_event(ev: Dictionary) -> void:
	if not alpha_session_active or field_manager == null or zone_sync == null:
		return
	if zone_sync.current_map_id != current_map_id:
		return
	var local_uid := str(alpha_session_profile.get("user_id", zone_sync.local_user_id))
	field_manager.apply_network_combat_event(ev, local_uid)
	queue_redraw()


func _on_zone_switched(_map_id: String, zone_id: int) -> void:
	current_zone_index = clampi(zone_id, 0, 19)
	if field_manager != null and field_manager.has_method(&"clear_all_tapion_marks"):
		field_manager.clear_all_tapion_marks()
	if zone_selector != null:
		_zone_selector_syncing = true
		zone_selector.select(current_zone_index)
		_zone_selector_syncing = false


func _on_local_combat_action_emitted(action_kind: String, target_id: String, target_kind: String, origin_pos: Vector2, facing_left: bool, damage: float = -1.0) -> void:
	if not alpha_session_active or zone_sync == null:
		return
	zone_sync.send_combat_action(action_kind, target_id, target_kind, origin_pos, facing_left, damage)


func _on_local_player_pve_damage_emitted(damage: float, new_hp: float, alive: bool) -> void:
	if not alpha_session_active or zone_sync == null:
		return
	zone_sync.send_player_pve_state(damage, new_hp, alive)


func _on_local_player_defense_state_emitted(barrier_active: bool, invuln_active: bool) -> void:
	if not alpha_session_active or zone_sync == null:
		return
	zone_sync.send_defense_state(barrier_active, invuln_active)


func _on_local_player_recover_heal_emitted(amount: float) -> void:
	if not alpha_session_active or zone_sync == null:
		return
	zone_sync.send_recover_heal(amount)


func _on_alpha_auth_rejected(_reason: String) -> void:
	_net_auth_rejected = true
	_net_reconnect_accum_s = 0.0
	if net_transport != null:
		net_transport.close_connection("auth_rejected")


func step_alpha_network(delta: float, move_dir: int = 0) -> void:
	AlphaNetworkBridgeScript.step_network(self, delta, move_dir)


func set_ruler_modal_visible(visible_flag: bool) -> void:
	ruler_modal_visible = visible_flag
	if ruler_modal != null and is_instance_valid(ruler_modal):
		if visible_flag:
			ruler_modal.set_step_edges(_get_terrain_step_edges())
		ruler_modal.visible = visible_flag
	if visible_flag:
		_sync_ruler_ui()
	else:
		ruler_pick_mode = false
		_ruler_dragging = false
		_ruler_awaiting_b = false
		if ruler_modal != null and is_instance_valid(ruler_modal):
			ruler_modal.set_pick_mode(false)
	queue_redraw()


func screen_to_world_pos(screen_pos: Vector2) -> Vector2:
	if DisplayServer.get_name() != "headless" and get_viewport() != null:
		var xf := get_viewport().get_canvas_transform()
		if xf != Transform2D.IDENTITY:
			return xf.affine_inverse() * screen_pos
	var vis := _get_visible_logic_size()
	var cam_pos := _arena_camera.position if _arena_camera != null else Vector2(float(viewport_width) * 0.5, float(viewport_height) * 0.5)
	var cam_z := _arena_camera.zoom if _arena_camera != null else Vector2.ONE
	return cam_pos + (screen_pos - vis * 0.5) / Vector2(maxf(0.01, cam_z.x), maxf(0.01, cam_z.y))


func set_ruler_points(point_a: Vector2, point_b: Vector2) -> Dictionary:
	ruler_point_a = Vector2(roundf(point_a.x), roundf(point_a.y))
	ruler_point_b = Vector2(roundf(point_b.x), roundf(point_b.y))
	ruler_has_a = true
	ruler_has_b = true
	_sync_ruler_ui()
	return get_ruler_metrics()


func _resolve_ruler_enemy_target() -> Dictionary:
	if dummy_node != null and is_instance_valid(dummy_node):
		return {"node": dummy_node, "cid": enemy_character_id, "scale": enemy_scale}
	if field_mode_enabled and field_manager != null and field_manager.active:
		var chosen: Dictionary = {}
		if field_manager.pointer_kind == "enemy" and not str(field_manager.pointer_slot_id).is_empty():
			for s in field_manager._get_combat_slots():
				if str(s.get("id", "")) == str(field_manager.pointer_slot_id) and bool(s.get("alive", false)) and is_instance_valid(s.get("node")):
					chosen = s
					break
		if chosen.is_empty():
			var ref_x := player_node.position.x if player_node != null else player_spawn_x
			var best_d := 1e9
			for s in field_manager._get_combat_slots():
				if bool(s.get("alive", false)) and is_instance_valid(s.get("node")):
					var d := absf((s["node"] as Node2D).position.x - ref_x)
					if d < best_d:
						best_d = d
						chosen = s
		if not chosen.is_empty():
			return {"node": chosen["node"], "cid": str(chosen.get("character_id", "")), "scale": float(chosen.get("scale_val", 2.0))}
	return {}


func measure_player_enemy_distance() -> Dictionary:
	var enemy_tgt := _resolve_ruler_enemy_target()
	var enode := enemy_tgt.get("node") as Node2D
	if player_node != null and enode != null:
		ruler_point_a = Vector2(roundf(player_node.position.x), roundf(player_node.position.y))
		ruler_point_b = Vector2(roundf(enode.position.x), roundf(enode.position.y))
		ruler_has_a = true
		ruler_has_b = true
	_sync_ruler_ui()
	return get_ruler_metrics()


func get_ruler_metrics() -> Dictionary:
	var p_entry := _find_character_entry_ro(active_character_id)
	var enemy_tgt := _resolve_ruler_enemy_target()
	var enode := enemy_tgt.get("node") as Node2D
	var ecid := str(enemy_tgt.get("cid", enemy_character_id))
	var escale := float(enemy_tgt.get("scale", enemy_scale))
	var e_entry := _find_character_entry_ro(ecid)
	var p_dims := _get_body_dims(p_entry)
	var e_dims := _get_body_dims(e_entry)
	var pw := float(p_dims.x) if p_dims.x > 0 else 140.0
	var ph := float(p_dims.y) if p_dims.y > 0 else 140.0
	var ew := float(e_dims.x) if e_dims.x > 0 else 140.0
	var eh := float(e_dims.y) if e_dims.y > 0 else 140.0
	var p_pos := player_node.position if player_node != null else Vector2(player_spawn_x, ground_y)
	var e_pos := enode.position if enode != null else Vector2(dummy_spawn_x, ground_y)
	var r_a: Rect2 = UtilityAIControllerScript.compute_body_rect(p_pos.x, p_pos.y, pw, ph, char_scale)
	var r_b: Rect2 = UtilityAIControllerScript.compute_body_rect(e_pos.x, e_pos.y, ew, eh, escale)
	var edge_gap: float = UtilityAIControllerScript.compute_edge_distance(r_a, r_b)
	var dx := absf(ruler_point_b.x - ruler_point_a.x) if (ruler_has_a and ruler_has_b) else 0.0
	var dy := absf(ruler_point_b.y - ruler_point_a.y) if (ruler_has_a and ruler_has_b) else 0.0
	var dist := ruler_point_a.distance_to(ruler_point_b) if (ruler_has_a and ruler_has_b) else 0.0
	var vis := _get_visible_logic_size()
	var cam_pos := _arena_camera.position if _arena_camera != null else Vector2(float(viewport_width) * 0.5, float(viewport_height) * 0.5)
	var cam_z := _arena_camera.zoom.x if _arena_camera != null else 1.0
	return {
		"modal_visible": ruler_modal_visible,
		"pick_mode": ruler_pick_mode,
		"grid_enabled": ruler_grid_enabled,
		"has_a": ruler_has_a,
		"has_b": ruler_has_b,
		"point_a": [ruler_point_a.x, ruler_point_a.y],
		"point_b": [ruler_point_b.x, ruler_point_b.y],
		"dx_world_px": dx,
		"dy_world_px": dy,
		"dist_world_px": dist,
		"player_pos": [p_pos.x, p_pos.y],
		"enemy_pos": [e_pos.x, e_pos.y],
		"player_size_px": [pw * char_scale, ph * char_scale],
		"enemy_size_px": [ew * escale, eh * escale],
		"player_enemy_center_dx": absf(e_pos.x - p_pos.x),
		"player_enemy_dy": absf(e_pos.y - p_pos.y),
		"player_enemy_edge_gap": edge_gap,
		"effective_scale": float(display_layout_info.get("effective_scale", 1.0)),
		"camera_zoom": cam_z,
		"camera_pos": [cam_pos.x, cam_pos.y],
		"visible_logic_size": [vis.x, vis.y],
	}


func _sync_ruler_ui() -> void:
	if ruler_modal != null and is_instance_valid(ruler_modal):
		ruler_modal.update_metrics(get_ruler_metrics())
	queue_redraw()

func _on_shenron_summon_ready() -> void:
	if wish_panel != null:
		wish_panel.visible = true

func _on_wish_button_pressed(wish_id: String) -> void:
	if shenron_summon != null:
		shenron_summon.select_wish(wish_id)

func _on_shenron_wish_selected(wish: Dictionary) -> void:
	if wish_panel != null:
		wish_panel.visible = false
	if wish_notice_label != null:
		wish_notice_label.text = str(wish.get("notice", ""))
		wish_notice_label.visible = not wish_notice_label.text.is_empty()
		_wish_notice_timer_s = 2.8
	if summon_button != null and shenron_summon != null and shenron_summon.dismissing:
		summon_button.text = "Đang thu hồi..."
		summon_button.disabled = true

func _on_shenron_dismissed() -> void:
	if wish_panel != null:
		wish_panel.visible = false
	if summon_button != null:
		summon_button.text = "Gọi Shenron"
		summon_button.disabled = false

func _on_summon_button_pressed() -> void:
	if shenron_summon.active:
		if not shenron_summon.dismissing:
			if wish_panel != null:
				wish_panel.visible = false
			if shenron_summon.begin_dismiss():
				summon_button.text = "Đang thu hồi..."
				summon_button.disabled = true
	elif player_node != null:
		var entry := _find_character_entry(active_character_id)
		var dims := _get_body_dims(entry)
		var source_pos := player_node.position - Vector2(0, float(dims.y) * char_scale * 0.5)
		var camera_x := _arena_camera.position.x if _arena_camera != null else player_node.position.x
		shenron_summon.position = Vector2(camera_x - float(viewport_width) * 0.5, _ground_y_at(player_node.position.x) - ground_y)
		if wish_notice_label != null:
			wish_notice_label.visible = false
		_wish_notice_timer_s = 0.0
		if shenron_summon.start_from(source_pos - shenron_summon.position):
			_play_fighter_clip(player_node, "idle")
			player_vy = 0.0
			summon_button.text = "Thu hồi Shenron"
			summon_button.disabled = false



func load_stage_and_roster() -> void:
	stage_config = _read_json_dict(STAGE_JSON_PATH)
	var vp: Dictionary = stage_config.get("viewport", {})
	viewport_width = int(vp.get("width", 1920))
	viewport_height = int(vp.get("height", 1080))
	var gp: Dictionary = stage_config.get("gameplay", {})
	ground_y = float(gp.get("ground_y", 840.0))
	var bounds: Array = gp.get("walkable_bounds_x", [140, 1780])
	if bounds.size() >= 2:
		walkable_min_x = float(bounds[0])
		walkable_max_x = float(bounds[1])
	player_spawn_x = float(gp.get("player_spawn_x", 560.0))
	player_spawn_y = float(gp.get("player_spawn_y", -999999.0))
	dummy_spawn_x = float(gp.get("dummy_spawn_x", 1360.0))
	char_scale = float(gp.get("character_scale_default", 2.0))
	enemy_scale = char_scale
	var fl: Dictionary = gp.get("flight", {})
	fly_min_y = float(fl.get("min_y", 60.0))
	fly_default_y = float(fl.get("default_y", 250.0))
	fly_vertical_speed_px_per_s = float(fl.get("vertical_speed_px_per_s", 240.0))
	jump_velocity_px_per_s = float(gp.get("jump_velocity_px_per_s", -780.0))
	gravity_px_per_s2 = float(gp.get("gravity_px_per_s2", 2000.0))
	ai_controller.configure_from_stage(stage_config)

	terrain_config = _read_json_dict(TERRAIN_JSON_PATH)
	terrain_platforms.clear()
	var raw_plats: Variant = terrain_config.get("platforms", [])
	if raw_plats is Array:
		for p in raw_plats:
			if p is Dictionary:
				terrain_platforms.append(p)

	_load_extended_map_config()

	var roster := _read_json_dict(ROSTER_JSON_PATH)
	var chars_variant: Variant = roster.get("characters", [])
	roster_characters = chars_variant if chars_variant is Array else []
	var review_roster := _read_json_dict(REVIEW_ROSTER_JSON_PATH)
	var review_chars: Variant = review_roster.get("characters", [])
	if review_chars is Array:
		for review_entry in review_chars:
			if review_entry is Dictionary:
				roster_characters.append(review_entry)
	var sil_doc := _read_json_dict(BODY_SILHOUETTES_JSON_PATH)
	var sil_chars: Variant = sil_doc.get("characters", {})
	_body_silhouettes = sil_chars if sil_chars is Dictionary else {}
	_rebuild_roster_lookup_cache()
	_terrain_cache_key = 0
	_update_walkable_bounds()


func _read_json_dict(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var txt := FileAccess.get_file_as_string(res_path)
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}


func _load_texture_2d(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded
	if FileAccess.file_exists(res_path):
		var bytes := FileAccess.get_file_as_bytes(res_path)
		var img := Image.new()
		var lower := res_path.to_lower()
		var err := ERR_FILE_UNRECOGNIZED
		if lower.ends_with(".jpg") or lower.ends_with(".jpeg"):
			err = img.load_jpg_from_buffer(bytes)
		elif lower.ends_with(".png"):
			err = img.load_png_from_buffer(bytes)
		if err == OK:
			return ImageTexture.create_from_image(img)
	return null


func _apply_stage_layout() -> void:
	var map_cfg: Dictionary = stage_config.get("map", {})
	var bg_tex: Texture2D = null
	if _has_extended_terrain_steps() and not _extended_map_res_path.is_empty():
		bg_tex = _load_texture_2d(_extended_map_res_path)
	if bg_tex == null:
		var bg_path := str(map_cfg.get("background_res_path", "res://assets/maps/rocky_plateau/rocky-plateau-bg.jpg"))
		bg_tex = _load_texture_2d(bg_path)
	if background_sprite != null and bg_tex != null:
		background_sprite.texture = bg_tex
		background_sprite.centered = false
		_update_background_cover()
	_setup_terrain_layer()
	queue_redraw()


func _get_visible_logic_size() -> Vector2:
	var vis: Variant = display_layout_info.get("visible_logic_size", [float(viewport_width), float(viewport_height)])
	if DisplayServer.get_name() == "headless" and display_layout_info.get("window_size", []) == [64, 64]:
		return Vector2(float(viewport_width), float(viewport_height))
	if vis is Array and vis.size() >= 2:
		return Vector2(maxf(1.0, float(vis[0])), maxf(1.0, float(vis[1])))
	return Vector2(float(viewport_width), float(viewport_height))


func _load_extended_map_config() -> void:
	_extended_map_res_path = EXTENDED_MAP_PATH
	_map_left_x = MAP_LEFT_X
	_map_right_x = MAP_RIGHT_X
	_map_top_y = MAP_TOP_Y
	_map_bottom_y = MAP_BOTTOM_Y
	_extended_step_configs.clear()
	_foreground_trees_cfg = {}
	_camera_vertical_follow_cfg = {}
	_interactive_water_cfg = {}
	_ambient_traffic_cfg = {}
	_ambient_crowd_cfg = {}
	_ambient_smoke_cfg = {}
	_ambient_rain_cfg = {}
	_ambient_electric_cfg = {}
	_ambient_fire_cfg = {}
	_ambient_lightning_cfg = {}
	_ambient_sandstorm_cfg = {}
	_ambient_ocean_cfg = {}
	_ambient_fog_wave_cfg = {}
	_ambient_wind_debris_cfg = {}
	_floating_debris_cfg = {}
	_vip_booth_cfg = {}
	_foreground_props_cfg = {}
	_water_enabled = false
	_water_max_submerge_depth_px = 0.0

	var map_cfg: Variant = stage_config.get("map", {})
	var ext: Dictionary = map_cfg.get("extended_map", {}) if map_cfg is Dictionary else {}
	if not ext.is_empty():
		var bg_res := str(ext.get("background_res_path", ""))
		if not bg_res.is_empty():
			_extended_map_res_path = bg_res
		var wb: Variant = ext.get("world_bounds", {})
		if wb is Dictionary:
			_map_left_x = float(wb.get("left_x", MAP_LEFT_X))
			_map_right_x = float(wb.get("right_x", MAP_RIGHT_X))
			_map_top_y = float(wb.get("top_y", MAP_TOP_Y))
			_map_bottom_y = float(wb.get("bottom_y", MAP_BOTTOM_Y))
		var raw_steps: Variant = ext.get("steps", [])
		if raw_steps is Array:
			for st_item in raw_steps:
				if st_item is Dictionary and st_item.has("drop_x"):
					_extended_step_configs.append({
						"drop_x": float(st_item.get("drop_x", 0.0)),
						"wall_x": float(st_item.get("wall_x", st_item.get("drop_x", 0.0))),
						"drop_y": float(st_item.get("drop_y", 0.0)),
					})
		var fg_val: Variant = ext.get("foreground_trees", {})
		if fg_val is Dictionary:
			_foreground_trees_cfg = fg_val
		var cvf_val: Variant = ext.get("camera_vertical_follow", {})
		if cvf_val is Dictionary:
			_camera_vertical_follow_cfg = cvf_val
		var iw_val: Variant = ext.get("interactive_water", terrain_config.get("interactive_water", {}))
		if iw_val is Dictionary and bool((iw_val as Dictionary).get("enabled", false)):
			_interactive_water_cfg = iw_val as Dictionary
			_water_enabled = true
			_water_min_x = float(_interactive_water_cfg.get("min_world_x", 2220.0))
			_water_max_x = float(_interactive_water_cfg.get("max_world_x", 2720.0))
			_water_bed_y = float(_interactive_water_cfg.get("bed_world_y", 820.0))
			_water_wade_depth_px = float(_interactive_water_cfg.get("wade_depth_px", 6.0))
			_water_max_submerge_depth_px = maxf(0.0, float(_interactive_water_cfg.get("max_submerge_depth_px", 0.0)))
			_water_spray_min_x = float(_interactive_water_cfg.get("waterfall_spray_min_x", 2235.0))
			_water_spray_max_x = float(_interactive_water_cfg.get("waterfall_spray_max_x", 2515.0))
		var at_val: Variant = ext.get("ambient_traffic", {})
		if at_val is Dictionary and bool((at_val as Dictionary).get("enabled", false)):
			_ambient_traffic_cfg = at_val as Dictionary
		var ac_ext_val: Variant = ext.get("ambient_crowd", {})
		if ac_ext_val is Dictionary and bool((ac_ext_val as Dictionary).get("enabled", false)):
			_ambient_crowd_cfg = ac_ext_val as Dictionary
		var as_ext_val: Variant = ext.get("ambient_smoke", {})
		if as_ext_val is Dictionary and bool((as_ext_val as Dictionary).get("enabled", false)):
			_ambient_smoke_cfg = as_ext_val as Dictionary
		var ar_ext_val: Variant = ext.get("ambient_rain", {})
		if ar_ext_val is Dictionary and bool((ar_ext_val as Dictionary).get("enabled", false)):
			_ambient_rain_cfg = ar_ext_val as Dictionary
		var ae_ext_val: Variant = ext.get("ambient_electric", {})
		if ae_ext_val is Dictionary and bool((ae_ext_val as Dictionary).get("enabled", false)):
			_ambient_electric_cfg = ae_ext_val as Dictionary
		var af_ext_val: Variant = ext.get("ambient_fire", {})
		if af_ext_val is Dictionary and bool((af_ext_val as Dictionary).get("enabled", false)):
			_ambient_fire_cfg = af_ext_val as Dictionary
		var al_ext_val: Variant = ext.get("ambient_lightning", {})
		if al_ext_val is Dictionary and bool((al_ext_val as Dictionary).get("enabled", false)):
			_ambient_lightning_cfg = al_ext_val as Dictionary
		var sand_ext_val: Variant = ext.get("ambient_sandstorm", {})
		if sand_ext_val is Dictionary and bool((sand_ext_val as Dictionary).get("enabled", false)):
			_ambient_sandstorm_cfg = sand_ext_val as Dictionary
		var ocean_ext_val: Variant = ext.get("ambient_ocean", {})
		if ocean_ext_val is Dictionary and bool((ocean_ext_val as Dictionary).get("enabled", false)):
			_ambient_ocean_cfg = ocean_ext_val as Dictionary
		var fog_ext_val: Variant = ext.get("ambient_fog_wave", {})
		if fog_ext_val is Dictionary and bool((fog_ext_val as Dictionary).get("enabled", false)):
			_ambient_fog_wave_cfg = fog_ext_val as Dictionary
		var wd_ext_val: Variant = ext.get("ambient_wind_debris", {})
		if wd_ext_val is Dictionary and bool((wd_ext_val as Dictionary).get("enabled", false)):
			_ambient_wind_debris_cfg = wd_ext_val as Dictionary
		var fd_ext_val: Variant = ext.get("floating_debris", {})
		if fd_ext_val is Dictionary and bool((fd_ext_val as Dictionary).get("enabled", false)):
			_floating_debris_cfg = fd_ext_val as Dictionary
		var fp_val: Variant = ext.get("foreground_props", {})
		if fp_val is Dictionary and bool((fp_val as Dictionary).get("enabled", false)):
			_foreground_props_cfg = fp_val as Dictionary
		var vb_ext_val: Variant = ext.get("vip_booth", map_cfg.get("vip_booth", {}) if map_cfg is Dictionary else {})
		if vb_ext_val is Dictionary and bool((vb_ext_val as Dictionary).get("enabled", false)):
			_vip_booth_cfg = vb_ext_val as Dictionary
	if _extended_step_configs.is_empty() and current_map_id == "rocky_plateau" and not ext.has("steps"):
		_extended_step_configs = [
			{"drop_x": STEP_ONE_X, "wall_x": STEP_ONE_WALL_X, "drop_y": STEP_ONE_DROP_Y},
			{"drop_x": STEP_TWO_X, "wall_x": STEP_TWO_WALL_X, "drop_y": STEP_TWO_DROP_Y},
			{"drop_x": STEP_THREE_X, "wall_x": STEP_THREE_WALL_X, "drop_y": STEP_THREE_DROP_Y},
			{"drop_x": STEP_FOUR_X, "wall_x": STEP_FOUR_WALL_X, "drop_y": STEP_FOUR_DROP_Y},
		]
	_extended_step_configs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["drop_x"]) < float(b["drop_x"])
	)


func _has_extended_terrain_steps() -> bool:
	if _fixed_single_view_map or _extended_map_res_path.is_empty():
		return false
	return ResourceLoader.exists(_extended_map_res_path)


func _ensure_terrain_geometry_cache() -> void:
	var has_ext := _has_extended_terrain_steps()
	var key := TerrainGeometryScript.compute_cache_key(
		current_map_id, has_ext, _fixed_single_view_map, _map_left_x, _map_right_x, ground_y, _extended_step_configs, _active_floor_profile
	)
	if _terrain_cache_key == key and not _cached_terrain_sections.is_empty():
		return
	_terrain_cache_key = key
	var built := TerrainGeometryScript.build_sections_and_specs(
		has_ext, _map_left_x, _map_right_x, ground_y, _extended_step_configs, _active_floor_profile
	)
	_cached_terrain_sections = built["sections"]
	_cached_terrain_step_specs = built["specs"]


func _get_terrain_sections() -> Array:
	_ensure_terrain_geometry_cache()
	return _cached_terrain_sections


func _get_terrain_step_edges() -> Array[float]:
	if not _has_extended_terrain_steps():
		return []
	var edges: Array[float] = []
	for st in _extended_step_configs:
		edges.append(float(st["drop_x"]))
	return edges


func _get_fighter_walk_bounds_x(entry: Dictionary, sc: float) -> Vector2:
	var vis_w := _get_visible_logic_size().x
	var center_x := float(viewport_width) * 0.5
	var use_world := _has_extended_terrain_steps() or _fixed_single_view_map
	var view_left := _map_left_x if use_world else (center_x - vis_w * 0.5)
	var view_right := _map_right_x if use_world else (center_x + vis_w * 0.5)
	var dims := _get_body_dims(entry)
	var raw_half := (float(dims.x) * sc * 0.5) if dims.x > 0 else (70.0 * sc)
	var pad := clampf(raw_half, 16.0, maxf(16.0, vis_w * 0.45))
	if _fixed_single_view_map:
		var gp: Dictionary = stage_config.get("gameplay", {})
		var wb_x: Array = gp.get("walkable_bounds_x", [68.0, _map_right_x - 68.0])
		var lo_b := maxf(view_left + pad, float(wb_x[0]) if wb_x.size() >= 2 else (view_left + 68.0))
		var hi_b := minf(view_right - pad, float(wb_x[1]) if wb_x.size() >= 2 else (view_right - 68.0))
		if hi_b <= lo_b:
			return Vector2(view_left + 68.0, view_right - 68.0)
		return Vector2(lo_b, hi_b)
	return Vector2(view_left + pad, view_right - pad)


func _update_walkable_bounds() -> void:
	var pid := active_character_id if not active_character_id.is_empty() else default_character_id
	var p_entry := _find_character_entry_ro(pid)
	var p_bounds := _get_fighter_walk_bounds_x(p_entry, char_scale)
	walkable_min_x = p_bounds.x
	walkable_max_x = p_bounds.y
	if player_node != null:
		player_node.position.x = clampf(player_node.position.x, walkable_min_x, walkable_max_x)
	if is_instance_valid(ai_controller):
		var e_entry := _find_character_entry_ro(enemy_character_id if not enemy_character_id.is_empty() else pid)
		var e_bounds := _get_fighter_walk_bounds_x(e_entry, enemy_scale)
		if dummy_node != null:
			dummy_node.position.x = clampf(dummy_node.position.x, e_bounds.x, e_bounds.y)
		ai_controller.zone_min_x = clampf(ai_controller.zone_min_x, e_bounds.x, e_bounds.y)
		ai_controller.zone_max_x = clampf(ai_controller.zone_max_x, ai_controller.zone_min_x, e_bounds.y)


func _update_background_cover() -> void:
	if background_sprite == null or background_sprite.texture == null:
		_update_walkable_bounds()
		return
	var tex_size := background_sprite.texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		_update_walkable_bounds()
		return
	if _fixed_single_view_map:
		background_sprite.scale = Vector2.ONE
		background_sprite.position = Vector2(_map_left_x, _map_top_y)
		if _bg_left_ext != null:
			_bg_left_ext.visible = false
		if _bg_right_ext != null:
			_bg_right_ext.visible = false
		_setup_ambient_crowd_layer()
		_setup_vip_booth_layer()
		_update_walkable_bounds()
		_update_follow_camera()
		queue_redraw()
		return
	var vis := _get_visible_logic_size()
	if _has_extended_terrain_steps():
		var extension := background_sprite.texture if (background_sprite.texture != null and background_sprite.texture.resource_path == _extended_map_res_path) else _load_texture_2d(_extended_map_res_path)
		if extension != null:
			background_sprite.texture = extension
			background_sprite.scale = Vector2.ONE
			background_sprite.position = Vector2(_map_left_x, _map_top_y)
			_setup_foreground_trees()
			_setup_interactive_water_layers()
			_setup_ambient_traffic_layer()
			_setup_ambient_crowd_layer()
			_setup_ambient_smoke_layer()
			_setup_ambient_rain_layer()
			_setup_ambient_electric_layer()
			_setup_ambient_fire_layer()
			_setup_ambient_lightning_layer()
			_setup_ambient_sandstorm_layer()
			_setup_ambient_ocean_layer()
			_setup_ambient_fog_wave_layer()
			_setup_ambient_wind_debris_layer()
			_setup_floating_debris_layers()
			_setup_vip_booth_layer()
			_setup_foreground_props_layer()
			_update_walkable_bounds()
			_update_follow_camera()
			queue_redraw()
			return
	var vis_w := vis.x
	var vis_h := vis.y
	var cover := maxf(vis_w / float(viewport_width), vis_h / float(viewport_height))
	var render_w := float(viewport_width) * cover
	background_sprite.scale = Vector2(render_w / tex_size.x, float(viewport_height) * cover / tex_size.y)
	background_sprite.position = Vector2(float(viewport_width) * 0.5 - render_w * 0.5, ground_y * (1.0 - cover))
	if _bg_left_ext != null:
		_bg_left_ext.visible = false
	if _bg_right_ext != null:
		_bg_right_ext.visible = false
	_update_walkable_bounds()
	_update_follow_camera()
	queue_redraw()


func _setup_foreground_trees() -> void:
	if _foreground_trees != null and is_instance_valid(_foreground_trees):
		return
	var is_rocky_default := (current_map_id == "rocky_plateau")
	if _foreground_trees_cfg.is_empty() and not is_rocky_default:
		return
	var trees_res := str(_foreground_trees_cfg.get("res_path", FOREGROUND_PLANTED_TREES_PATH if is_rocky_default else "")).strip_edges()
	if trees_res.is_empty():
		return
	var raw_placements: Variant = _foreground_trees_cfg.get("placements", [])
	var has_explicit_placements := (raw_placements is Array and not (raw_placements as Array).is_empty())
	if not has_explicit_placements and not is_rocky_default:
		return
	var planted_texture := _load_texture_2d(trees_res)
	if planted_texture == null:
		return
	_foreground_trees = Node2D.new()
	_foreground_trees.name = "ReviewForegroundTrees"
	_foreground_trees.z_index = int(_foreground_trees_cfg.get("z_index", -20))
	add_child(_foreground_trees)
	var sc_arr: Variant = _foreground_trees_cfg.get("scale", [0.70, 0.94])
	var tree_scale := Vector2(
		float(sc_arr[0]) if (sc_arr is Array and sc_arr.size() >= 2) else 0.70,
		float(sc_arr[1]) if (sc_arr is Array and sc_arr.size() >= 2) else 0.94
	)
	var placements: Array = raw_placements if has_explicit_placements else [
		{"region": [0.0, 0.0, 598.0, 907.0], "trunk_source_x": 264.51, "root_bottom_src_y": 904.0, "trunk_world_x": 4695.0, "rear_grass_world_y": 828.0},
		{"region": [598.0, 0.0, 741.0, 1067.0], "trunk_source_x": 298.61, "root_bottom_src_y": 1064.0, "trunk_world_x": 5420.0, "rear_grass_world_y": 888.0},
		{"region": [1339.0, 0.0, 688.0, 1088.0], "trunk_source_x": 312.60, "root_bottom_src_y": 1085.0, "trunk_world_x": 6050.0, "rear_grass_world_y": 954.0},
	]
	var trees_filt_str := str(_foreground_trees_cfg.get("texture_filter", "nearest")).strip_edges().to_lower()
	var trees_tex_filter := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if trees_filt_str == "linear_mipmap" else (CanvasItem.TEXTURE_FILTER_LINEAR if trees_filt_str == "linear" else CanvasItem.TEXTURE_FILTER_NEAREST)
	for i in range(placements.size()):
		var pl: Dictionary = placements[i]
		var reg: Array = pl.get("region", [0.0, 0.0, 598.0, 907.0])
		if reg.size() < 4:
			continue
		var atlas := AtlasTexture.new()
		atlas.atlas = planted_texture
		atlas.region = Rect2(float(reg[0]), float(reg[1]), float(reg[2]), float(reg[3]))
		var tree_sprite := Sprite2D.new()
		tree_sprite.name = "ForegroundTree%d" % (i + 1)
		tree_sprite.texture = atlas
		tree_sprite.centered = false
		tree_sprite.texture_filter = trees_tex_filter
		var item_sc := tree_scale
		var pl_sc: Variant = pl.get("scale", null)
		if pl_sc is Array and pl_sc.size() >= 2:
			item_sc = Vector2(float(pl_sc[0]), float(pl_sc[1]))
		tree_sprite.scale = item_sc
		tree_sprite.flip_h = bool(pl.get("flip_x", false))
		var src_w := float(reg[2])
		var raw_trunk_x := float(pl.get("trunk_source_x", 0.0))
		var eff_trunk_x := (src_w - raw_trunk_x) if tree_sprite.flip_h else raw_trunk_x
		var tx := float(pl.get("trunk_world_x", 0.0)) - eff_trunk_x * item_sc.x
		var ty := float(pl.get("rear_grass_world_y", ground_y)) - float(pl.get("root_bottom_src_y", 0.0)) * item_sc.y
		tree_sprite.position = Vector2(tx, ty)
		_foreground_trees.add_child(tree_sprite)

	var aux_val: Variant = _foreground_trees_cfg.get("auxiliary_props", {})
	if aux_val is Dictionary and not (aux_val as Dictionary).is_empty():
		var aux_cfg := aux_val as Dictionary
		var aux_tex := _load_texture_2d(str(aux_cfg.get("res_path", "")))
		var aux_pls: Variant = aux_cfg.get("placements", [])
		if aux_tex != null and aux_pls is Array and not (aux_pls as Array).is_empty():
			if _foreground_flora == null or not is_instance_valid(_foreground_flora):
				_foreground_flora = Node2D.new()
				_foreground_flora.name = "ForegroundAuxiliaryFlora"
				_foreground_flora.z_index = int(aux_cfg.get("z_index", -19))
				add_child(_foreground_flora)
			var aux_filt_str := str(aux_cfg.get("texture_filter", "nearest")).strip_edges().to_lower()
			var aux_tex_filter := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if aux_filt_str == "linear_mipmap" else (CanvasItem.TEXTURE_FILTER_LINEAR if aux_filt_str == "linear" else CanvasItem.TEXTURE_FILTER_NEAREST)
			var a_list := aux_pls as Array
			for ai in range(a_list.size()):
				if not (a_list[ai] is Dictionary):
					continue
				var ap: Dictionary = a_list[ai]
				var areg: Array = ap.get("region", [])
				if areg.size() < 4:
					continue
				var a_atlas := AtlasTexture.new()
				a_atlas.atlas = aux_tex
				a_atlas.region = Rect2(float(areg[0]), float(areg[1]), float(areg[2]), float(areg[3]))
				var f_sp := Sprite2D.new()
				f_sp.name = "FloraProp%d" % (ai + 1)
				f_sp.texture = a_atlas
				f_sp.centered = false
				f_sp.texture_filter = aux_tex_filter
				var asc_v: Variant = ap.get("scale", [1.0, 1.0])
				var asc := Vector2(float(asc_v[0]), float(asc_v[1])) if (asc_v is Array and asc_v.size() >= 2) else Vector2.ONE
				var anc_v: Variant = ap.get("anchor_src_px", [48.0, 92.0])
				var anc := Vector2(float(anc_v[0]), float(anc_v[1])) if (anc_v is Array and anc_v.size() >= 2) else Vector2.ZERO
				f_sp.scale = asc
				f_sp.flip_h = bool(ap.get("flip_x", false))
				var eff_anc_x := (float(areg[2]) - anc.x) if f_sp.flip_h else anc.x
				f_sp.position = Vector2(float(ap.get("world_x", 0.0)) - eff_anc_x * asc.x, float(ap.get("world_y", ground_y)) - anc.y * asc.y)
				_foreground_flora.add_child(f_sp)


func _setup_foreground_pillars() -> void:
	var pil_cfg: Variant = terrain_config.get("foreground_pillars", {})
	if not (pil_cfg is Dictionary) or (pil_cfg as Dictionary).is_empty():
		if _foreground_pillars != null and is_instance_valid(_foreground_pillars):
			_foreground_pillars.visible = false
		return
	var pdict := pil_cfg as Dictionary
	var p_res := str(pdict.get("res_path", ""))
	var p_tex := _load_texture_2d(p_res)
	if p_tex == null:
		if _foreground_pillars != null and is_instance_valid(_foreground_pillars):
			_foreground_pillars.visible = false
		return
	if _foreground_pillars == null or not is_instance_valid(_foreground_pillars):
		_foreground_pillars = Sprite2D.new()
		_foreground_pillars.name = "CellArenaForegroundPillars"
		_foreground_pillars.centered = false
		add_child(_foreground_pillars)
	_foreground_pillars.texture = p_tex
	_foreground_pillars.position = Vector2(_map_left_x, _map_top_y)
	_foreground_pillars.scale = Vector2.ONE
	# Topmost world layer ABOVE characters (20), bosses (30), and skill FX (65..70) with ZERO collision!
	_foreground_pillars.z_index = int(pdict.get("z_index", 80))
	_foreground_pillars.visible = true


func _teardown_ambient_traffic_layer() -> void:
	if _ambient_traffic_layer != null and is_instance_valid(_ambient_traffic_layer):
		_ambient_traffic_layer.queue_free()
	_ambient_traffic_layer = null


func _setup_ambient_traffic_layer() -> void:
	if _ambient_traffic_cfg.is_empty() or not bool(_ambient_traffic_cfg.get("enabled", false)):
		_teardown_ambient_traffic_layer()
		return
	var atlas_res := str(_ambient_traffic_cfg.get("atlas_res_path", "")).strip_edges()
	var tex := _load_texture_2d(atlas_res)
	if tex == null:
		_teardown_ambient_traffic_layer()
		return
	if _ambient_traffic_layer == null or not is_instance_valid(_ambient_traffic_layer):
		_ambient_traffic_layer = AmbientTrafficLayerScript.new()
		_ambient_traffic_layer.name = "AmbientTrafficLayer"
		add_child(_ambient_traffic_layer)
	_ambient_traffic_layer.call(&"configure", _ambient_traffic_cfg, tex)


func step_ambient_traffic(delta: float) -> void:
	if _ambient_traffic_layer != null and is_instance_valid(_ambient_traffic_layer):
		_ambient_traffic_layer.call(&"step", delta)


func get_ambient_traffic_states() -> Array:
	if _ambient_traffic_layer != null and is_instance_valid(_ambient_traffic_layer):
		return _ambient_traffic_layer.call(&"get_active_vehicle_states") as Array
	return []


func _teardown_ambient_crowd_layer() -> void:
	if _ambient_crowd_layer != null and is_instance_valid(_ambient_crowd_layer):
		_ambient_crowd_layer.queue_free()
	_ambient_crowd_layer = null


func _setup_ambient_crowd_layer() -> void:
	if _ambient_crowd_cfg.is_empty() or not bool(_ambient_crowd_cfg.get("enabled", false)):
		_teardown_ambient_crowd_layer()
		return
	var atlas_res := str(_ambient_crowd_cfg.get("atlas_res_path", "")).strip_edges()
	var tex := _load_texture_2d(atlas_res)
	if tex == null:
		_teardown_ambient_crowd_layer()
		return
	if _ambient_crowd_layer == null or not is_instance_valid(_ambient_crowd_layer):
		_ambient_crowd_layer = AmbientCrowdLayerScript.new()
		_ambient_crowd_layer.name = "AmbientCrowdLayer"
		add_child(_ambient_crowd_layer)
	_ambient_crowd_layer.call(&"configure", _ambient_crowd_cfg, tex)


func step_ambient_crowd(delta: float) -> void:
	if _ambient_crowd_layer != null and is_instance_valid(_ambient_crowd_layer):
		_ambient_crowd_layer.call(&"step", delta)


func get_ambient_crowd_states() -> Dictionary:
	if _ambient_crowd_layer != null and is_instance_valid(_ambient_crowd_layer):
		return _ambient_crowd_layer.call(&"get_active_crowd_states") as Dictionary
	return {}


func _teardown_ambient_smoke_layer() -> void:
	if _ambient_smoke_layer != null and is_instance_valid(_ambient_smoke_layer):
		_ambient_smoke_layer.queue_free()
	_ambient_smoke_layer = null


func _setup_ambient_smoke_layer() -> void:
	if _ambient_smoke_cfg.is_empty() or not bool(_ambient_smoke_cfg.get("enabled", false)):
		_teardown_ambient_smoke_layer()
		return
	var atlas_res := str(_ambient_smoke_cfg.get("atlas_res_path", "")).strip_edges()
	var tex := _load_texture_2d(atlas_res)
	if tex == null:
		_teardown_ambient_smoke_layer()
		return
	if _ambient_smoke_layer == null or not is_instance_valid(_ambient_smoke_layer):
		_ambient_smoke_layer = AmbientSmokeLayerScript.new()
		_ambient_smoke_layer.name = "AmbientSmokeLayer"
		add_child(_ambient_smoke_layer)
	_ambient_smoke_layer.call(&"configure", _ambient_smoke_cfg, tex)


func step_ambient_smoke(delta: float) -> void:
	if _ambient_smoke_layer != null and is_instance_valid(_ambient_smoke_layer):
		_ambient_smoke_layer.call(&"step", delta)


func get_ambient_smoke_states() -> Array:
	if _ambient_smoke_layer != null and is_instance_valid(_ambient_smoke_layer):
		return _ambient_smoke_layer.call(&"get_active_plume_states") as Array
	return []


func _teardown_ambient_rain_layer() -> void:
	if _ambient_rain_layer != null and is_instance_valid(_ambient_rain_layer):
		_ambient_rain_layer.queue_free()
	_ambient_rain_layer = null
	_sync_env_debuff_hud_badge()


func _setup_ambient_rain_layer() -> void:
	if _ambient_rain_cfg.is_empty() or not bool(_ambient_rain_cfg.get("enabled", false)):
		_teardown_ambient_rain_layer()
		return
	if _ambient_rain_layer == null or not is_instance_valid(_ambient_rain_layer):
		_ambient_rain_layer = AmbientRainLayerScript.new()
		_ambient_rain_layer.name = "AmbientRainLayer"
		add_child(_ambient_rain_layer)
	_ambient_rain_layer.call(&"configure", _ambient_rain_cfg, _active_floor_profile)
	_sync_env_debuff_hud_badge()


func step_ambient_rain(delta: float) -> void:
	if _ambient_rain_layer != null and is_instance_valid(_ambient_rain_layer):
		_ambient_rain_layer.call(&"step", delta)


func get_ambient_rain_states() -> Dictionary:
	if _ambient_rain_layer != null and is_instance_valid(_ambient_rain_layer):
		return _ambient_rain_layer.call(&"get_active_rain_states") as Dictionary
	return {}


func _teardown_ambient_electric_layer() -> void:
	if _ambient_electric_layer != null and is_instance_valid(_ambient_electric_layer):
		_ambient_electric_layer.queue_free()
	_ambient_electric_layer = null


func _setup_ambient_electric_layer() -> void:
	if _ambient_electric_cfg.is_empty() or not bool(_ambient_electric_cfg.get("enabled", false)):
		_teardown_ambient_electric_layer()
		return
	var atlas_res := str(_ambient_electric_cfg.get("atlas_res_path", "")).strip_edges()
	var tex := _load_texture_2d(atlas_res)
	if tex == null:
		_teardown_ambient_electric_layer()
		return
	if _ambient_electric_layer == null or not is_instance_valid(_ambient_electric_layer):
		_ambient_electric_layer = AmbientElectricArcLayerScript.new()
		_ambient_electric_layer.name = "AmbientElectricArcLayer"
		add_child(_ambient_electric_layer)
	_ambient_electric_layer.call(&"configure", _ambient_electric_cfg, tex)


func step_ambient_electric(delta: float) -> void:
	if _ambient_electric_layer != null and is_instance_valid(_ambient_electric_layer):
		_ambient_electric_layer.call(&"step", delta)


func get_ambient_electric_states() -> Array:
	if _ambient_electric_layer != null and is_instance_valid(_ambient_electric_layer):
		return _ambient_electric_layer.call(&"get_active_arc_states") as Array
	return []


func _teardown_ambient_fire_layer() -> void:
	if _ambient_fire_layer != null and is_instance_valid(_ambient_fire_layer):
		_ambient_fire_layer.queue_free()
	_ambient_fire_layer = null


func _setup_ambient_fire_layer() -> void:
	if _ambient_fire_cfg.is_empty() or not bool(_ambient_fire_cfg.get("enabled", false)):
		_teardown_ambient_fire_layer()
		return
	var atlas_res := str(_ambient_fire_cfg.get("atlas_res_path", "")).strip_edges()
	var tex: Texture2D = _load_texture_2d(atlas_res) if not atlas_res.is_empty() else null
	if _ambient_fire_layer == null or not is_instance_valid(_ambient_fire_layer):
		_ambient_fire_layer = AmbientFireLayerScript.new()
		_ambient_fire_layer.name = "AmbientFireLayer"
		add_child(_ambient_fire_layer)
	_ambient_fire_layer.call(&"configure", _ambient_fire_cfg, tex)


func step_ambient_fire(delta: float) -> void:
	if _ambient_fire_layer != null and is_instance_valid(_ambient_fire_layer):
		_ambient_fire_layer.call(&"step", delta)


func get_ambient_fire_states() -> Dictionary:
	if _ambient_fire_layer != null and is_instance_valid(_ambient_fire_layer):
		return _ambient_fire_layer.call(&"get_active_fire_states") as Dictionary
	return {}


func _teardown_ambient_lightning_layer() -> void:
	if _ambient_lightning_layer != null and is_instance_valid(_ambient_lightning_layer):
		_ambient_lightning_layer.queue_free()
	_ambient_lightning_layer = null


func _setup_ambient_lightning_layer() -> void:
	if _ambient_lightning_cfg.is_empty() or not bool(_ambient_lightning_cfg.get("enabled", false)):
		_teardown_ambient_lightning_layer()
		return
	if _ambient_lightning_layer == null or not is_instance_valid(_ambient_lightning_layer):
		_ambient_lightning_layer = AmbientLightningLayerScript.new()
		_ambient_lightning_layer.name = "AmbientLightningLayer"
		add_child(_ambient_lightning_layer)
	_ambient_lightning_layer.call(&"configure", _ambient_lightning_cfg)


func step_ambient_lightning(delta: float) -> void:
	if _ambient_lightning_layer != null and is_instance_valid(_ambient_lightning_layer):
		_ambient_lightning_layer.call(&"step", delta)


func get_ambient_lightning_states() -> Dictionary:
	if _ambient_lightning_layer != null and is_instance_valid(_ambient_lightning_layer):
		return _ambient_lightning_layer.call(&"get_active_lightning_states") as Dictionary
	return {}


func _sync_env_debuff_hud_badge() -> void:
	if env_debuff_badge == null or not is_instance_valid(env_debuff_badge):
		return
	var active_s := _ambient_sandstorm_layer != null and is_instance_valid(_ambient_sandstorm_layer) and bool(_ambient_sandstorm_layer.call(&"is_enabled"))
	var rain_acc_pct := get_environment_accuracy_debuff_pct()
	var active_r := rain_acc_pct > 0.0
	var any_debuff := active_s or active_r
	env_debuff_badge.visible = any_debuff and not hud_ui_hidden
	if any_debuff and env_debuff_label != null and is_instance_valid(env_debuff_label):
		var parts: Array[String] = []
		if active_s:
			var slbl := str(_ambient_sandstorm_layer.call(&"get_debuff_label"))
			parts.append(slbl if not slbl.is_empty() else "Gió cát -5%")
		if active_r:
			var rlbl := str(_ambient_rain_layer.call(&"get_debuff_label")) if (_ambient_rain_layer != null and is_instance_valid(_ambient_rain_layer) and _ambient_rain_layer.has_method(&"get_debuff_label")) else ""
			parts.append(rlbl if not rlbl.is_empty() else ("Mưa lớn · Chính xác -%d%%" % int(round(rain_acc_pct))))
		env_debuff_label.text = " · ".join(parts)
		var sb := env_debuff_badge.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			if active_r and not active_s:
				sb.bg_color = Color(0.06, 0.11, 0.18, 0.82)
				sb.border_color = Color(0.45, 0.78, 0.98, 0.94)
				env_debuff_label.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0, 1.0))
			else:
				sb.bg_color = Color(0.16, 0.11, 0.05, 0.78)
				sb.border_color = Color(0.92, 0.72, 0.32, 0.92)
				env_debuff_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.66, 1.0))


func _teardown_ambient_sandstorm_layer() -> void:
	if _ambient_sandstorm_layer != null and is_instance_valid(_ambient_sandstorm_layer):
		_ambient_sandstorm_layer.queue_free()
	_ambient_sandstorm_layer = null
	_sync_env_debuff_hud_badge()


func _setup_ambient_sandstorm_layer() -> void:
	if _ambient_sandstorm_cfg.is_empty() or not bool(_ambient_sandstorm_cfg.get("enabled", false)):
		_teardown_ambient_sandstorm_layer()
		return
	if _ambient_sandstorm_layer == null or not is_instance_valid(_ambient_sandstorm_layer):
		_ambient_sandstorm_layer = AmbientSandstormLayerScript.new()
		_ambient_sandstorm_layer.name = "AmbientSandstormLayer"
		add_child(_ambient_sandstorm_layer)
	_ambient_sandstorm_layer.call(&"configure", _ambient_sandstorm_cfg)
	var cam_p := _arena_camera.position if _arena_camera != null else Vector2(float(viewport_width) * 0.5, float(viewport_height) * 0.5)
	_ambient_sandstorm_layer.call(&"step_sandstorm", 0.0, cam_p, _get_visible_logic_size())
	_sync_env_debuff_hud_badge()


func step_ambient_sandstorm(delta: float) -> void:
	if _ambient_sandstorm_layer != null and is_instance_valid(_ambient_sandstorm_layer):
		var cam_p := _arena_camera.position if _arena_camera != null else Vector2(float(viewport_width) * 0.5, float(viewport_height) * 0.5)
		_ambient_sandstorm_layer.call(&"step_sandstorm", delta, cam_p, _get_visible_logic_size())


func get_ambient_sandstorm_states() -> Dictionary:
	if _ambient_sandstorm_layer != null and is_instance_valid(_ambient_sandstorm_layer):
		return _ambient_sandstorm_layer.call(&"get_sandstorm_states") as Dictionary
	return {}


func _teardown_ambient_ocean_layer() -> void:
	if _ambient_ocean_layer != null and is_instance_valid(_ambient_ocean_layer):
		_ambient_ocean_layer.queue_free()
	_ambient_ocean_layer = null


func _teardown_ambient_fog_wave_layer() -> void:
	if _ambient_fog_wave_layer != null and is_instance_valid(_ambient_fog_wave_layer):
		_ambient_fog_wave_layer.queue_free()
	_ambient_fog_wave_layer = null


func _setup_ambient_fog_wave_layer() -> void:
	if _ambient_fog_wave_cfg.is_empty() or not bool(_ambient_fog_wave_cfg.get("enabled", false)):
		_teardown_ambient_fog_wave_layer()
		return
	var noise_res := str(_ambient_fog_wave_cfg.get("noise_res_path", "")).strip_edges()
	var noise_tex := _load_texture_2d(noise_res) if not noise_res.is_empty() else null
	if noise_tex == null:
		_teardown_ambient_fog_wave_layer()
		return
	if _ambient_fog_wave_layer == null or not is_instance_valid(_ambient_fog_wave_layer):
		_ambient_fog_wave_layer = AmbientFogWaveLayerScript.new()
		_ambient_fog_wave_layer.name = "AmbientFogWaveLayer"
		add_child(_ambient_fog_wave_layer)
	_ambient_fog_wave_layer.call(&"configure", _ambient_fog_wave_cfg, noise_tex)
	var cam_p := _arena_camera.position if _arena_camera != null else Vector2(float(viewport_width) * 0.5, float(viewport_height) * 0.5)
	_ambient_fog_wave_layer.call(&"step_fog_wave", 0.0, cam_p, _get_visible_logic_size())


func step_ambient_fog_wave(delta: float) -> void:
	if _ambient_fog_wave_layer != null and is_instance_valid(_ambient_fog_wave_layer):
		var cam_p := _arena_camera.position if _arena_camera != null else Vector2(float(viewport_width) * 0.5, float(viewport_height) * 0.5)
		_ambient_fog_wave_layer.call(&"step_fog_wave", delta, cam_p, _get_visible_logic_size())


func get_ambient_fog_wave_states() -> Dictionary:
	if _ambient_fog_wave_layer != null and is_instance_valid(_ambient_fog_wave_layer):
		return _ambient_fog_wave_layer.call(&"get_fog_wave_states") as Dictionary
	return {}


func _teardown_ambient_wind_debris_layer() -> void:
	if _ambient_wind_debris_layer != null and is_instance_valid(_ambient_wind_debris_layer):
		_ambient_wind_debris_layer.queue_free()
	_ambient_wind_debris_layer = null


func _setup_ambient_wind_debris_layer() -> void:
	if _ambient_wind_debris_cfg.is_empty() or not bool(_ambient_wind_debris_cfg.get("enabled", false)):
		_teardown_ambient_wind_debris_layer()
		return
	var atlas_res := str(_ambient_wind_debris_cfg.get("atlas_res_path", "")).strip_edges()
	var atlas_tex := _load_texture_2d(atlas_res) if not atlas_res.is_empty() else null
	if atlas_tex == null:
		_teardown_ambient_wind_debris_layer()
		return
	if _ambient_wind_debris_layer == null or not is_instance_valid(_ambient_wind_debris_layer):
		_ambient_wind_debris_layer = AmbientWindDebrisLayerScript.new()
		_ambient_wind_debris_layer.name = "AmbientWindDebrisLayer"
		add_child(_ambient_wind_debris_layer)
	_ambient_wind_debris_layer.call(&"configure", _ambient_wind_debris_cfg, atlas_tex)
	step_ambient_wind_debris(0.0)


func step_ambient_wind_debris(delta: float) -> void:
	if _ambient_wind_debris_layer != null and is_instance_valid(_ambient_wind_debris_layer):
		var fog_s := -1.0
		var sync_t := -1.0
		if _ambient_fog_wave_layer != null and is_instance_valid(_ambient_fog_wave_layer) and bool(_ambient_fog_wave_layer.call(&"is_enabled")):
			var fst: Dictionary = _ambient_fog_wave_layer.call(&"get_fog_wave_states") as Dictionary
			fog_s = float(fst.get("wave_strength", 0.0))
			sync_t = float(fst.get("time_s", -1.0))
		_ambient_wind_debris_layer.call(&"step_wind_debris", delta, fog_s, sync_t)


func get_ambient_wind_debris_states() -> Dictionary:
	if _ambient_wind_debris_layer != null and is_instance_valid(_ambient_wind_debris_layer):
		return _ambient_wind_debris_layer.call(&"get_wind_debris_states") as Dictionary
	return {}


func _cancel_spawn_pipe_climb_fx() -> void:
	if _spawn_pipe_climb_active and player_node != null and is_instance_valid(player_node):
		var spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
		if spr != null:
			spr.position = Vector2.ZERO
	_spawn_pipe_climb_active = false
	_spawn_pipe_climb_elapsed_s = 0.0
	_spawn_pipe_climb_duration_s = 0.0
	_spawn_pipe_climb_landed_dust = false


func _trigger_spawn_pipe_climb_if_configured() -> void:
	_cancel_spawn_pipe_climb_fx()
	if player_node == null or not is_instance_valid(player_node):
		return
	var gp: Variant = stage_config.get("gameplay", {})
	if not (gp is Dictionary):
		return
	var fx_v: Variant = (gp as Dictionary).get("spawn_climb_pipe_fx", {})
	if not (fx_v is Dictionary):
		return
	var fx := fx_v as Dictionary
	if not bool(fx.get("enabled", false)):
		return
	var pipe_x := float(fx.get("pipe_world_x", player_spawn_x))
	var max_dist := float(fx.get("trigger_radius_px", 180.0))
	if absf(player_node.position.x - pipe_x) > max_dist:
		return
	_spawn_pipe_climb_duration_s = clampf(float(fx.get("duration_s", 0.38)), 0.15, 0.85)
	_spawn_pipe_climb_start_offset_y = clampf(float(fx.get("start_offset_y_px", 54.0)), 16.0, 120.0)
	_spawn_pipe_climb_arc_height_px = clampf(float(fx.get("arc_height_px", 34.0)), 8.0, 80.0)
	_spawn_pipe_climb_elapsed_s = 0.0
	_spawn_pipe_climb_landed_dust = false
	_spawn_pipe_climb_active = true
	var spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr != null:
		spr.position = Vector2(0.0, _spawn_pipe_climb_start_offset_y)
		if spr.sprite_frames != null and spr.sprite_frames.has_animation(&"jump"):
			spr.play(&"jump")
	_spawn_ground_dust(player_node.position.x, player_node.position.y, 1.15)


func _step_spawn_pipe_climb_fx(delta: float) -> void:
	if not _spawn_pipe_climb_active:
		return
	if player_node == null or not is_instance_valid(player_node):
		_cancel_spawn_pipe_climb_fx()
		return
	_spawn_pipe_climb_elapsed_s += maxf(0.0, delta)
	var u := clampf(_spawn_pipe_climb_elapsed_s / maxf(0.05, _spawn_pipe_climb_duration_s), 0.0, 1.0)
	var spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr != null:
		# Smooth sewer-shaft climb & hop-out arc: starts recessed (+start_offset_y), crests above curb (-arc_height), settles cleanly at 0.0!
		var base_y := lerpf(_spawn_pipe_climb_start_offset_y, 0.0, u * u * (3.0 - 2.0 * u))
		var hop_y := -sin(u * PI) * _spawn_pipe_climb_arc_height_px
		spr.position = Vector2(0.0, base_y + hop_y)
	if u >= 1.0:
		if not _spawn_pipe_climb_landed_dust:
			_spawn_pipe_climb_landed_dust = true
			_spawn_ground_dust(player_node.position.x, player_node.position.y, 1.25)
		_cancel_spawn_pipe_climb_fx()


func get_spawn_pipe_climb_state() -> Dictionary:
	return {
		"active": _spawn_pipe_climb_active,
		"elapsed_s": _spawn_pipe_climb_elapsed_s,
		"duration_s": _spawn_pipe_climb_duration_s,
	}


func _setup_ambient_ocean_layer() -> void:
	if _ambient_ocean_cfg.is_empty() or not bool(_ambient_ocean_cfg.get("enabled", false)):
		_teardown_ambient_ocean_layer()
		return
	var base_tex := _load_texture_2d(str(_ambient_ocean_cfg.get("base_res_path", "")))
	var mask_tex := _load_texture_2d(str(_ambient_ocean_cfg.get("mask_res_path", "")))
	var noise_res := str(_ambient_ocean_cfg.get("noise_res_path", ""))
	var noise_tex: Texture2D = _load_texture_2d(noise_res) if not noise_res.is_empty() else null
	if base_tex == null or mask_tex == null:
		_teardown_ambient_ocean_layer()
		return
	if _ambient_ocean_layer == null or not is_instance_valid(_ambient_ocean_layer):
		_ambient_ocean_layer = AmbientOceanLayerScript.new()
		_ambient_ocean_layer.name = "AmbientOceanLayer"
		add_child(_ambient_ocean_layer)
	_ambient_ocean_layer.call(&"configure", _ambient_ocean_cfg, base_tex, mask_tex, noise_tex)


func step_ambient_ocean(delta: float) -> void:
	if _ambient_ocean_layer != null and is_instance_valid(_ambient_ocean_layer):
		_ambient_ocean_layer.call(&"step", delta)


func get_ambient_ocean_states() -> Dictionary:
	if _ambient_ocean_layer != null and is_instance_valid(_ambient_ocean_layer):
		return _ambient_ocean_layer.call(&"get_ocean_states") as Dictionary
	return {}


func get_environment_speed_multiplier() -> float:
	if _ambient_sandstorm_layer != null and is_instance_valid(_ambient_sandstorm_layer) and bool(_ambient_sandstorm_layer.call(&"is_enabled")):
		return float(_ambient_sandstorm_layer.call(&"get_speed_multiplier"))
	return 1.0


func get_environment_accuracy_debuff_pct() -> float:
	if _ambient_rain_layer != null and is_instance_valid(_ambient_rain_layer) and _ambient_rain_layer.has_method(&"get_accuracy_debuff_pct"):
		return float(_ambient_rain_layer.call(&"get_accuracy_debuff_pct"))
	return 0.0


func get_environment_accuracy_multiplier() -> float:
	if _ambient_rain_layer != null and is_instance_valid(_ambient_rain_layer) and _ambient_rain_layer.has_method(&"get_accuracy_multiplier"):
		return float(_ambient_rain_layer.call(&"get_accuracy_multiplier"))
	return 1.0


func _teardown_floating_debris_layers() -> void:
	if _floating_debris_back_layer != null and is_instance_valid(_floating_debris_back_layer):
		_floating_debris_back_layer.queue_free()
	_floating_debris_back_layer = null
	if _floating_debris_front_layer != null and is_instance_valid(_floating_debris_front_layer):
		_floating_debris_front_layer.queue_free()
	_floating_debris_front_layer = null


func _setup_floating_debris_layers() -> void:
	if _floating_debris_cfg.is_empty() or not bool(_floating_debris_cfg.get("enabled", false)):
		_teardown_floating_debris_layers()
		return
	var atlas_res := str(_floating_debris_cfg.get("atlas_res_path", "")).strip_edges()
	var tex := _load_texture_2d(atlas_res)
	if tex == null:
		_teardown_floating_debris_layers()
		return
	if _floating_debris_back_layer == null or not is_instance_valid(_floating_debris_back_layer):
		_floating_debris_back_layer = FloatingDebrisLayerScript.new()
		_floating_debris_back_layer.name = "FloatingDebrisBackLayer"
		add_child(_floating_debris_back_layer)
	_floating_debris_back_layer.call(&"configure", _floating_debris_cfg, tex, "back")
	if _floating_debris_front_layer == null or not is_instance_valid(_floating_debris_front_layer):
		_floating_debris_front_layer = FloatingDebrisLayerScript.new()
		_floating_debris_front_layer.name = "FloatingDebrisFrontLayer"
		add_child(_floating_debris_front_layer)
	_floating_debris_front_layer.call(&"configure", _floating_debris_cfg, tex, "front")


func step_floating_debris(delta: float) -> void:
	if _floating_debris_back_layer != null and is_instance_valid(_floating_debris_back_layer):
		_floating_debris_back_layer.call(&"step", delta)
	if _floating_debris_front_layer != null and is_instance_valid(_floating_debris_front_layer):
		_floating_debris_front_layer.call(&"step", delta)


func get_floating_debris_states() -> Array:
	var out: Array = []
	if _floating_debris_back_layer != null and is_instance_valid(_floating_debris_back_layer):
		out.append_array(_floating_debris_back_layer.call(&"get_active_debris_states") as Array)
	if _floating_debris_front_layer != null and is_instance_valid(_floating_debris_front_layer):
		out.append_array(_floating_debris_front_layer.call(&"get_active_debris_states") as Array)
	return out


func _teardown_vip_booth_layer() -> void:
	if _vip_booth_layer != null and is_instance_valid(_vip_booth_layer):
		_vip_booth_layer.queue_free()
	_vip_booth_layer = null


func _setup_vip_booth_layer() -> void:
	if _vip_booth_cfg.is_empty() or not bool(_vip_booth_cfg.get("enabled", false)):
		_teardown_vip_booth_layer()
		return
	var glass_res := str(_vip_booth_cfg.get("glass_overlay_res_path", "")).strip_edges()
	var gtex := _load_texture_2d(glass_res) if not glass_res.is_empty() else null
	if _vip_booth_layer == null or not is_instance_valid(_vip_booth_layer):
		_vip_booth_layer = BudokaiVipBoothLayerScript.new()
		_vip_booth_layer.name = "BudokaiVipBoothLayer"
		add_child(_vip_booth_layer)
	_vip_booth_layer.call(&"configure", _vip_booth_cfg, gtex)


func get_vip_booth_states() -> Dictionary:
	if _vip_booth_layer != null and is_instance_valid(_vip_booth_layer):
		return _vip_booth_layer.call(&"get_vip_booth_states") as Dictionary
	return {}


func get_budokai_tournament_state() -> Dictionary:
	if budokai_tournament != null:
		return budokai_tournament.get_state_snapshot()
	return {}


func step_budokai_tournament(delta: float) -> void:
	if budokai_tournament != null:
		budokai_tournament.step(delta)


func _on_zone_budokai_event(ev: Dictionary) -> void:
	if budokai_tournament != null:
		budokai_tournament.apply_server_budokai_event(ev)


func _teardown_foreground_props_layer() -> void:
	if _foreground_props_layer != null and is_instance_valid(_foreground_props_layer):
		_foreground_props_layer.queue_free()
	_foreground_props_layer = null


func _setup_foreground_props_layer() -> void:
	if _foreground_props_cfg.is_empty() or not bool(_foreground_props_cfg.get("enabled", false)):
		_teardown_foreground_props_layer()
		return
	var atlas_res := str(_foreground_props_cfg.get("atlas_res_path", "")).strip_edges()
	var tex := _load_texture_2d(atlas_res)
	if tex == null:
		_teardown_foreground_props_layer()
		return
	if _foreground_props_layer == null or not is_instance_valid(_foreground_props_layer):
		_foreground_props_layer = ForegroundPropsLayerScript.new()
		_foreground_props_layer.name = "ForegroundPropsLayer"
		add_child(_foreground_props_layer)
	_foreground_props_layer.call(&"configure", _foreground_props_cfg, tex)


func step_foreground_props(delta: float) -> void:
	if _foreground_props_layer != null and is_instance_valid(_foreground_props_layer):
		_foreground_props_layer.call(&"step", delta)


func get_foreground_props_states() -> Array:
	if _foreground_props_layer != null and is_instance_valid(_foreground_props_layer):
		return _foreground_props_layer.call(&"get_prop_states") as Array
	return []


func _teardown_interactive_water_layers() -> void:
	if _waterfall_river_asset != null and is_instance_valid(_waterfall_river_asset):
		_waterfall_river_asset.queue_free()
	_waterfall_river_asset = null
	if _waterfall_sprite != null and is_instance_valid(_waterfall_sprite):
		_waterfall_sprite.queue_free()
	_waterfall_sprite = null
	if _water_surface_sprite != null and is_instance_valid(_water_surface_sprite):
		_water_surface_sprite.queue_free()
	_water_surface_sprite = null
	if _water_surface_tiled_layer != null and is_instance_valid(_water_surface_tiled_layer):
		_water_surface_tiled_layer.queue_free()
	_water_surface_tiled_layer = null
	if _water_ankle_rim_sprite != null and is_instance_valid(_water_ankle_rim_sprite):
		_water_ankle_rim_sprite.queue_free()
	_water_ankle_rim_sprite = null
	if _water_ankle_tiled_layer != null and is_instance_valid(_water_ankle_tiled_layer):
		_water_ankle_tiled_layer.queue_free()
	_water_ankle_tiled_layer = null
	if _water_ripple_overlay != null and is_instance_valid(_water_ripple_overlay):
		_water_ripple_overlay.queue_free()
	_water_ripple_overlay = null
	_water_splash_tex = null
	_active_water_ripples.clear()
	_water_anim_elapsed_s = 0.0
	_water_spray_accum_s = 0.0


func _setup_interactive_water_layers() -> void:
	if not _water_enabled:
		_teardown_interactive_water_layers()
		return
	var wra_cfg: Variant = _interactive_water_cfg.get("waterfall_river_asset", {})
	if wra_cfg is Dictionary and not (wra_cfg as Dictionary).is_empty() and (_waterfall_river_asset == null or not is_instance_valid(_waterfall_river_asset)):
		var wra_d := wra_cfg as Dictionary
		var tres_p := str(wra_d.get("tres_res_path", ""))
		var sf_res := load(tres_p) as SpriteFrames if (not tres_p.is_empty() and ResourceLoader.exists(tres_p)) else null
		if sf_res != null:
			_waterfall_river_asset = AnimatedSprite2D.new()
			_waterfall_river_asset.name = "WaterfallRiverCompleteAsset"
			_waterfall_river_asset.sprite_frames = sf_res
			var anim_n := StringName(str(wra_d.get("animation", "flow")))
			if sf_res.has_animation(anim_n):
				_waterfall_river_asset.animation = anim_n
			_waterfall_river_asset.centered = false
			_waterfall_river_asset.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var wp_a: Variant = wra_d.get("world_pos", [2144.0, 180.0])
			var wra_x := float(wp_a[0]) if (wp_a is Array and wp_a.size() >= 2) else 2144.0
			var wra_y := float(wp_a[1]) if (wp_a is Array and wp_a.size() >= 2) else 180.0
			_waterfall_river_asset.position = Vector2(wra_x, wra_y)
			_waterfall_river_asset.z_index = int(wra_d.get("z_index", -16))
			add_child(_waterfall_river_asset)
			_waterfall_river_asset.play()

	var wf_cfg: Variant = _interactive_water_cfg.get("waterfall_anim", {})
	if wf_cfg is Dictionary and not (wf_cfg as Dictionary).is_empty() and (_waterfall_sprite == null or not is_instance_valid(_waterfall_sprite)):
		var wf_d := wf_cfg as Dictionary
		var wf_tex := _load_texture_2d(str(wf_d.get("res_path", "")))
		if wf_tex != null:
			_waterfall_sprite = Sprite2D.new()
			_waterfall_sprite.name = "WaterfallFlowAnim"
			_waterfall_sprite.texture = wf_tex
			_waterfall_sprite.hframes = maxi(1, int(wf_d.get("frame_count", 12)))
			_waterfall_sprite.frame = 0
			_waterfall_sprite.centered = false
			var wp_arr: Variant = wf_d.get("world_pos", [2060.0, 220.0])
			var wpx := float(wp_arr[0]) if (wp_arr is Array and wp_arr.size() >= 2) else 2060.0
			var wpy := float(wp_arr[1]) if (wp_arr is Array and wp_arr.size() >= 2) else 220.0
			_waterfall_sprite.position = Vector2(wpx, wpy)
			_waterfall_sprite.z_index = int(wf_d.get("z_index", -17))
			add_child(_waterfall_sprite)

	var surf_cfg: Variant = _interactive_water_cfg.get("river_surface_anim", {})
	if surf_cfg is Dictionary and not (surf_cfg as Dictionary).is_empty():
		var sf_d := surf_cfg as Dictionary
		var sf_tex := _load_texture_2d(str(sf_d.get("res_path", "")))
		if sf_tex != null:
			if bool(sf_d.get("tiled_horizontal", false)):
				if _water_surface_tiled_layer == null or not is_instance_valid(_water_surface_tiled_layer):
					_water_surface_tiled_layer = TiledWaterAnimLayerScript.new()
					_water_surface_tiled_layer.name = "RiverSurfaceTiledAnim"
					add_child(_water_surface_tiled_layer)
				_water_surface_tiled_layer.call(&"configure", sf_tex, sf_d)
			elif _water_surface_sprite == null or not is_instance_valid(_water_surface_sprite):
				_water_surface_sprite = Sprite2D.new()
				_water_surface_sprite.name = "RiverSurfaceWaveAnim"
				_water_surface_sprite.texture = sf_tex
				_water_surface_sprite.hframes = maxi(1, int(sf_d.get("hframes", sf_d.get("frame_count", 12))))
				_water_surface_sprite.vframes = maxi(1, int(sf_d.get("vframes", 1)))
				_water_surface_sprite.frame = 0
				_water_surface_sprite.centered = false
				var sp_arr: Variant = sf_d.get("world_pos", [2060.0, 660.0])
				var spx := float(sp_arr[0]) if (sp_arr is Array and sp_arr.size() >= 2) else 2060.0
				var spy := float(sp_arr[1]) if (sp_arr is Array and sp_arr.size() >= 2) else 660.0
				_water_surface_sprite.position = Vector2(spx, spy)
				_water_surface_sprite.z_index = int(sf_d.get("z_index", -16))
				add_child(_water_surface_sprite)

	var rim_cfg: Variant = _interactive_water_cfg.get("ankle_rim_anim", {})
	if rim_cfg is Dictionary and not (rim_cfg as Dictionary).is_empty():
		var rim_d := rim_cfg as Dictionary
		var rim_tex := _load_texture_2d(str(rim_d.get("res_path", "")))
		if rim_tex != null:
			if bool(rim_d.get("tiled_horizontal", false)):
				if _water_ankle_tiled_layer == null or not is_instance_valid(_water_ankle_tiled_layer):
					_water_ankle_tiled_layer = TiledWaterAnimLayerScript.new()
					_water_ankle_tiled_layer.name = "WaterAnkleRimTiledAnim"
					add_child(_water_ankle_tiled_layer)
				_water_ankle_tiled_layer.call(&"configure", rim_tex, rim_d)
				_water_ankle_tiled_layer.z_index = maxi(31, int(rim_d.get("z_index", 31)))
			elif _water_ankle_rim_sprite == null or not is_instance_valid(_water_ankle_rim_sprite):
				_water_ankle_rim_sprite = Sprite2D.new()
				_water_ankle_rim_sprite.name = "WaterAnkleRimAnim"
				_water_ankle_rim_sprite.texture = rim_tex
				_water_ankle_rim_sprite.hframes = maxi(1, int(rim_d.get("hframes", rim_d.get("frame_count", 12))))
				_water_ankle_rim_sprite.vframes = maxi(1, int(rim_d.get("vframes", 1)))
				_water_ankle_rim_sprite.frame = 0
				_water_ankle_rim_sprite.centered = false
				_water_ankle_rim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var rp_arr: Variant = rim_d.get("world_pos", [2235.0, 886.0])
				var rpx := float(rp_arr[0]) if (rp_arr is Array and rp_arr.size() >= 2) else 2235.0
				var rpy := float(rp_arr[1]) if (rp_arr is Array and rp_arr.size() >= 2) else 886.0
				_water_ankle_rim_sprite.position = Vector2(rpx, rpy)
				_water_ankle_rim_sprite.z_index = maxi(31, int(rim_d.get("z_index", 31)))
				add_child(_water_ankle_rim_sprite)

	if _water_ripple_overlay == null or not is_instance_valid(_water_ripple_overlay):
		_water_ripple_overlay = Node2D.new()
		_water_ripple_overlay.name = "WaterRippleOverlay"
		_water_ripple_overlay.z_index = 32
		_water_ripple_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_water_ripple_overlay.draw.connect(_on_water_ripple_overlay_draw)
		add_child(_water_ripple_overlay)

	var sp_cfg: Variant = _interactive_water_cfg.get("splash_fx", {})
	if sp_cfg is Dictionary:
		_water_splash_tex = _load_texture_2d(str((sp_cfg as Dictionary).get("res_path", "")))


func is_x_in_interactive_water(world_x: float) -> bool:
	return _water_enabled and world_x >= _water_min_x and world_x <= _water_max_x


func is_point_in_interactive_water(world_x: float, world_y: float, y_tol_px: float = 24.0) -> bool:
	if not is_x_in_interactive_water(world_x):
		return false
	var bot_tol := maxf(y_tol_px, _water_max_submerge_depth_px + 12.0)
	return world_y >= (_water_bed_y - y_tol_px) and world_y <= (_water_bed_y + bot_tol)


func get_water_wade_sink_px(world_x: float, world_y: float) -> float:
	if not _water_enabled or world_x <= _water_min_x or world_x >= _water_max_x:
		return 0.0
	if world_y < _water_bed_y - 3.5:
		return 0.0
	var edge_d := minf(world_x - _water_min_x, _water_max_x - world_x)
	var ramp := clampf(edge_d / 20.0, 0.0, 1.0)
	return snappedf(_water_wade_depth_px * ramp, 0.1)


func get_water_speed_multiplier(world_x: float, world_y: float) -> float:
	if is_point_in_interactive_water(world_x, world_y, 24.0):
		return clampf(float(_interactive_water_cfg.get("speed_multiplier", 1.0)), 0.5, 1.5)
	return 1.0


func spawn_water_splash(world_x: float, surface_y: float = -999999.0, scale_mult: float = 1.0, add_ripple: bool = true) -> bool:
	if not is_x_in_interactive_water(world_x):
		return false
	var sy := _water_bed_y if surface_y < -900000.0 else surface_y
	if _water_splash_tex == null:
		var sp_cfg0: Variant = _interactive_water_cfg.get("splash_fx", {})
		if sp_cfg0 is Dictionary:
			_water_splash_tex = _load_texture_2d(str((sp_cfg0 as Dictionary).get("res_path", "")))
	if _dust_fx_layer == null or not is_instance_valid(_dust_fx_layer):
		_dust_fx_layer = Node2D.new()
		_dust_fx_layer.name = "GroundDustLayer"
		_dust_fx_layer.z_index = 9
		_dust_fx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_dust_fx_layer)
	var sp_cfg: Dictionary = _interactive_water_cfg.get("splash_fx", {}) if _interactive_water_cfg.get("splash_fx", {}) is Dictionary else {}
	var fcount := maxi(1, int(sp_cfg.get("frame_count", 13)))
	var tpf := maxi(1, int(sp_cfg.get("ticks_per_frame", 3)))
	var base_sc := float(sp_cfg.get("scale", 1.35)) * clampf(scale_mult, 0.65, 1.65)
	var seq: Array = []
	if fcount >= 13:
		seq = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12] if scale_mult >= 0.85 else [0, 1, 2, 7, 8, 9, 10, 11, 12]
	if _water_splash_tex != null:
		var sp := Sprite2D.new()
		sp.texture = _water_splash_tex
		sp.hframes = fcount
		sp.frame = int(seq[0]) if not seq.is_empty() else 0
		sp.centered = true
		var fsz: Variant = sp_cfg.get("frame_size_1x_px", [160, 80])
		var fh_1x := float(fsz[1]) if (fsz is Array and fsz.size() >= 2) else 80.0
		sp.offset = Vector2(0.0, -(fh_1x * 0.5 - 8.0))
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(base_sc, base_sc)
		sp.position = Vector2(clampf(world_x, _water_min_x + 8.0, _water_max_x - 8.0), sy)
		sp.z_index = 25
		_dust_fx_layer.add_child(sp)
		_active_dust_fx.append({
			"sprite": sp,
			"elapsed_s": 0.0,
			"frame_count": seq.size() if not seq.is_empty() else fcount,
			"frames_seq": seq,
			"ticks_per_frame": tpf,
			"kind": "water_splash",
		})
		while _active_dust_fx.size() > 24:
			var old_d: Dictionary = _active_dust_fx[0]
			var old_sp = old_d.get("sprite")
			if old_sp != null and is_instance_valid(old_sp):
				(old_sp as Node).queue_free()
			_active_dust_fx.remove_at(0)
	if add_ripple:
		_active_water_ripples.append({
			"x": clampf(world_x, _water_min_x + 12.0, _water_max_x - 12.0),
			"y": sy,
			"age_s": 0.0,
			"dur_s": 0.44,
			"max_hw": 36.0 * clampf(scale_mult, 0.75, 1.65),
		})
		while _active_water_ripples.size() > 28:
			_active_water_ripples.remove_at(0)
		if _water_ripple_overlay != null and is_instance_valid(_water_ripple_overlay):
			_water_ripple_overlay.queue_redraw()
	return true


func notify_projectile_terrain_impact(impact_pos: Vector2, scale_mult: float = 1.15) -> bool:
	if not _water_enabled:
		return false
	if impact_pos.x < _water_min_x or impact_pos.x > _water_max_x or impact_pos.y < _water_bed_y - 42.0:
		return false
	var ok := spawn_water_splash(impact_pos.x, _water_bed_y, scale_mult, true)
	if ok and scale_mult >= 1.18:
		spawn_water_splash(clampf(impact_pos.x - 28.0, _water_min_x + 8.0, _water_max_x - 8.0), _water_bed_y, scale_mult * 0.78, false)
		spawn_water_splash(clampf(impact_pos.x + 28.0, _water_min_x + 8.0, _water_max_x - 8.0), _water_bed_y, scale_mult * 0.78, false)
	return ok


func _apply_entity_water_wade_visual(node: Node2D, scale_val: float) -> float:
	if node == null or not is_instance_valid(node):
		return 0.0
	var spr := node.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr == null:
		return 0.0
	var sink_px := get_water_wade_sink_px(node.position.x, node.position.y)
	spr.position.y = roundf(sink_px / maxf(0.1, absf(scale_val)))
	return sink_px


func step_interactive_water(delta: float) -> void:
	if not _water_enabled:
		return
	var dt := maxf(0.0, delta)
	_water_anim_elapsed_s += dt
	var wra_cfg: Dictionary = _interactive_water_cfg.get("waterfall_river_asset", {}) if _interactive_water_cfg.get("waterfall_river_asset", {}) is Dictionary else {}
	var wra_fc := maxi(1, int(wra_cfg.get("frame_count", 12)))
	var wra_tpf := maxf(1.0, float(wra_cfg.get("ticks_per_frame", 5.88)))
	if _waterfall_river_asset != null and is_instance_valid(_waterfall_river_asset):
		_waterfall_river_asset.pause()
		_waterfall_river_asset.frame = int(floor(_water_anim_elapsed_s * 60.0 / wra_tpf)) % wra_fc
	var wf_cfg: Dictionary = _interactive_water_cfg.get("waterfall_anim", {}) if _interactive_water_cfg.get("waterfall_anim", {}) is Dictionary else {}
	var wf_fc := maxi(1, int(wf_cfg.get("frame_count", 12)))
	var wf_tpf := maxf(1.0, float(wf_cfg.get("ticks_per_frame", 5.88)))
	if _waterfall_sprite != null and is_instance_valid(_waterfall_sprite):
		_waterfall_sprite.frame = int(floor(_water_anim_elapsed_s * 60.0 / wf_tpf)) % wf_fc
	var sf_cfg: Dictionary = _interactive_water_cfg.get("river_surface_anim", {}) if _interactive_water_cfg.get("river_surface_anim", {}) is Dictionary else {}
	var sf_fc := maxi(1, int(sf_cfg.get("frame_count", 12)))
	var sf_tpf := maxf(1.0, float(sf_cfg.get("ticks_per_frame", 5.88)))
	var sf_frame_idx := int(floor(_water_anim_elapsed_s * 60.0 / sf_tpf)) % sf_fc
	if _water_surface_sprite != null and is_instance_valid(_water_surface_sprite):
		_water_surface_sprite.frame = sf_frame_idx
	if _water_surface_tiled_layer != null and is_instance_valid(_water_surface_tiled_layer):
		_water_surface_tiled_layer.call(&"set_anim_frame", sf_frame_idx)
	var rim_cfg: Dictionary = _interactive_water_cfg.get("ankle_rim_anim", {}) if _interactive_water_cfg.get("ankle_rim_anim", {}) is Dictionary else {}
	var rim_fc := maxi(1, int(rim_cfg.get("frame_count", 12)))
	var rim_tpf := maxf(1.0, float(rim_cfg.get("ticks_per_frame", 5.88)))
	var rim_frame_idx := int(floor(_water_anim_elapsed_s * 60.0 / rim_tpf)) % rim_fc
	if _water_ankle_rim_sprite != null and is_instance_valid(_water_ankle_rim_sprite):
		_water_ankle_rim_sprite.frame = rim_frame_idx
	if _water_ankle_tiled_layer != null and is_instance_valid(_water_ankle_tiled_layer):
		_water_ankle_tiled_layer.call(&"set_anim_frame", rim_frame_idx)

	for ri in range(_active_water_ripples.size() - 1, -1, -1):
		var rp: Dictionary = _active_water_ripples[ri]
		rp["age_s"] = float(rp.get("age_s", 0.0)) + dt
		if float(rp["age_s"]) >= float(rp.get("dur_s", 0.44)):
			_active_water_ripples.remove_at(ri)

	var any_wader := false
	var spray_wader_x := -999999.0
	if player_node != null and is_instance_valid(player_node) and player_node.visible:
		var psink := get_water_wade_sink_px(player_node.position.x, player_node.position.y)
		var p_in_water := psink > 0.0 or is_point_in_interactive_water(player_node.position.x, player_node.position.y, 12.0)
		var pspr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
		if p_in_water:
			any_wader = true
			if player_node.position.x >= _water_spray_min_x and player_node.position.x <= _water_spray_max_x:
				spray_wader_x = player_node.position.x
			# Keep idle/action sprites sunk cleanly (or level 0px when wade_depth_px == 0) when not in Goku combat_move hover
			if pspr != null and String(pspr.animation) != "combat_move":
				pspr.position.y = roundf(psink / maxf(0.1, char_scale))
		elif pspr != null and String(pspr.animation) != "combat_move" and pspr.position.y != 0.0:
			pspr.position.y = 0.0
	if dummy_node != null and is_instance_valid(dummy_node) and dummy_node.visible:
		var dsink := _apply_entity_water_wade_visual(dummy_node, enemy_scale)
		if dsink > 0.0 or is_point_in_interactive_water(dummy_node.position.x, dummy_node.position.y, 12.0):
			any_wader = true
			if spray_wader_x < -900000.0 and dummy_node.position.x >= _water_spray_min_x and dummy_node.position.x <= _water_spray_max_x:
				spray_wader_x = dummy_node.position.x
	if field_mode_enabled and field_manager != null and field_manager.active:
		for slot in field_manager._get_combat_slots():
			if bool(slot.get("alive", false)) and not bool(slot.get("is_flying", false)):
				var mnode := slot.get("node") as Node2D
				if mnode != null and is_instance_valid(mnode) and mnode.visible:
					var msink := _apply_entity_water_wade_visual(mnode, float(slot.get("scale_val", 2.0)))
					if msink > 0.0 or is_point_in_interactive_water(mnode.position.x, mnode.position.y, 12.0):
						any_wader = true
						if spray_wader_x < -900000.0 and mnode.position.x >= _water_spray_min_x and mnode.position.x <= _water_spray_max_x:
							spray_wader_x = mnode.position.x

	if spray_wader_x > -900000.0:
		_water_spray_accum_s += dt
		if _water_spray_accum_s >= 0.28:
			_water_spray_accum_s = 0.0
			spawn_water_splash(spray_wader_x, _water_bed_y, 0.70, true)
	else:
		_water_spray_accum_s = 0.0

	if _water_ripple_overlay != null and is_instance_valid(_water_ripple_overlay):
		var need_draw := any_wader or not _active_water_ripples.is_empty()
		if _water_ripple_overlay.visible != need_draw:
			_water_ripple_overlay.visible = need_draw
		if need_draw:
			_water_ripple_overlay.queue_redraw()


func _draw_single_ankle_ripple_ring(canvas: CanvasItem, wx: float, wy: float, hw: float, alpha_val: float) -> void:
	var rx0 := maxf(_water_min_x + 4.0, wx - hw)
	var rx1 := minf(_water_max_x - 4.0, wx + hw)
	if rx1 <= rx0 + 4.0:
		return
	var foam_col := Color(0.88, 0.99, 1.0, clampf(alpha_val, 0.0, 0.92))
	var aqua_col := Color(0.22, 0.82, 0.92, clampf(alpha_val * 0.72, 0.0, 0.75))
	var f_cfg: Variant = _interactive_water_cfg.get("ripple_foam_rgba", [])
	if f_cfg is Array and (f_cfg as Array).size() >= 3:
		foam_col = Color(float(f_cfg[0]) / 255.0, float(f_cfg[1]) / 255.0, float(f_cfg[2]) / 255.0, clampf(alpha_val, 0.0, 0.92))
	var r_cfg: Variant = _interactive_water_cfg.get("ripple_ring_rgba", [])
	if r_cfg is Array and (r_cfg as Array).size() >= 3:
		aqua_col = Color(float(r_cfg[0]) / 255.0, float(r_cfg[1]) / 255.0, float(r_cfg[2]) / 255.0, clampf(alpha_val * 0.78, 0.0, 0.82))
	canvas.draw_rect(Rect2(rx0, wy - 2.0, rx1 - rx0, 2.0), aqua_col)
	var tip_w := minf(10.0, (rx1 - rx0) * 0.26)
	canvas.draw_rect(Rect2(rx0, wy - 3.0, tip_w, 3.0), foam_col)
	canvas.draw_rect(Rect2(rx1 - tip_w, wy - 3.0, tip_w, 3.0), foam_col)


func _draw_entity_water_simulation_ripple(canvas: CanvasItem, wx: float, wy: float, pulse: float) -> void:
	var sp_cfg: Dictionary = _interactive_water_cfg.get("splash_fx", {}) if _interactive_water_cfg.get("splash_fx", {}) is Dictionary else {}
	var fcount := int(sp_cfg.get("frame_count", 0))
	var use_ring_only := bool(_interactive_water_cfg.get("standing_ripple_ring_only", false))
	if not use_ring_only and _water_splash_tex != null and fcount >= 13:
		var fsz: Variant = sp_cfg.get("frame_size_1x_px", [160, 80])
		var fw_1x := float(fsz[0]) if (fsz is Array and fsz.size() >= 2) else 160.0
		var fh_1x := float(fsz[1]) if (fsz is Array and fsz.size() >= 2) else 80.0
		var r_idx := 10 + (int(floor(_water_anim_elapsed_s * 10.0)) % 3)
		var src_rect := Rect2(float(r_idx) * fw_1x, 0.0, fw_1x, fh_1x)
		var r_scale := float(sp_cfg.get("standing_ripple_scale", 1.15))
		var r_alpha := clampf(float(sp_cfg.get("standing_ripple_alpha", 0.88)), 0.1, 1.0)
		var r_y_off := float(sp_cfg.get("standing_ripple_y_offset_px", 10.0))
		var dst_w := fw_1x * r_scale
		var dst_h := fh_1x * r_scale
		canvas.draw_texture_rect_region(
			_water_splash_tex,
			Rect2(wx - dst_w * 0.5, wy - dst_h + r_y_off, dst_w, dst_h),
			src_rect,
			Color(1.0, 1.0, 1.0, r_alpha)
		)
	else:
		_draw_single_ankle_ripple_ring(canvas, wx, wy, lerpf(16.0, 34.0, pulse), (1.0 - pulse) * 0.62)


func _on_water_ripple_overlay_draw() -> void:
	if not _water_enabled or _water_ripple_overlay == null:
		return
	# 1. Ambient rhythmic surface ripple simulation around every grounded entity in water (works even when wade_depth_px == 0!)
	var pulse := fposmod(_water_anim_elapsed_s * 1.8, 1.0)
	if player_node != null and is_instance_valid(player_node) and player_node.visible:
		if get_water_wade_sink_px(player_node.position.x, player_node.position.y) > 0.0 or is_point_in_interactive_water(player_node.position.x, player_node.position.y, 12.0):
			_draw_entity_water_simulation_ripple(_water_ripple_overlay, player_node.position.x, _water_bed_y + 2.0, pulse)
	if dummy_node != null and is_instance_valid(dummy_node) and dummy_node.visible:
		if get_water_wade_sink_px(dummy_node.position.x, dummy_node.position.y) > 0.0 or is_point_in_interactive_water(dummy_node.position.x, dummy_node.position.y, 12.0):
			_draw_entity_water_simulation_ripple(_water_ripple_overlay, dummy_node.position.x, _water_bed_y + 2.0, pulse)
	if field_mode_enabled and field_manager != null and field_manager.active:
		for slot in field_manager._get_combat_slots():
			if bool(slot.get("alive", false)) and not bool(slot.get("is_flying", false)):
				var mnode := slot.get("node") as Node2D
				if mnode != null and is_instance_valid(mnode) and mnode.visible:
					if get_water_wade_sink_px(mnode.position.x, mnode.position.y) > 0.0 or is_point_in_interactive_water(mnode.position.x, mnode.position.y, 12.0):
						_draw_entity_water_simulation_ripple(_water_ripple_overlay, mnode.position.x, _water_bed_y + 2.0, pulse)
	# 2. Expanding impact/footstep/skill concentric pixel ripples
	for rp in _active_water_ripples:
		var prog := clampf(float(rp.get("age_s", 0.0)) / maxf(0.05, float(rp.get("dur_s", 0.44))), 0.0, 1.0)
		var hw := lerpf(12.0, float(rp.get("max_hw", 36.0)), prog)
		var a := (1.0 - prog) * 0.85
		_draw_single_ankle_ripple_ring(_water_ripple_overlay, float(rp["x"]), float(rp["y"]) + 2.0, hw, a)


func get_interactive_water_metrics() -> Dictionary:
	var splash_cnt := 0
	for d in _active_dust_fx:
		if d is Dictionary and str(d.get("kind", "")) == "water_splash":
			splash_cnt += 1
	var has_wra := _waterfall_river_asset != null and is_instance_valid(_waterfall_river_asset)
	var has_wf := has_wra or (_waterfall_sprite != null and is_instance_valid(_waterfall_sprite))
	var wf_fr := _waterfall_river_asset.frame if has_wra else (_waterfall_sprite.frame if (_waterfall_sprite != null and is_instance_valid(_waterfall_sprite)) else -1)
	var wf_z := _waterfall_river_asset.z_index if has_wra else (_waterfall_sprite.z_index if (_waterfall_sprite != null and is_instance_valid(_waterfall_sprite)) else 0)
	var has_surf_tiled := _water_surface_tiled_layer != null and is_instance_valid(_water_surface_tiled_layer)
	var has_surf_spr := _water_surface_sprite != null and is_instance_valid(_water_surface_sprite)
	var has_rim_tiled := _water_ankle_tiled_layer != null and is_instance_valid(_water_ankle_tiled_layer)
	var has_rim_spr := _water_ankle_rim_sprite != null and is_instance_valid(_water_ankle_rim_sprite)
	return {
		"enabled": _water_enabled,
		"min_world_x": _water_min_x,
		"max_world_x": _water_max_x,
		"width_px": (_water_max_x - _water_min_x) if _water_enabled else 0.0,
		"bed_world_y": _water_bed_y,
		"wade_depth_px": _water_wade_depth_px,
		"speed_multiplier": float(_interactive_water_cfg.get("speed_multiplier", 1.0)) if _water_enabled else 1.0,
		"standalone_tres_mounted": has_wra,
		"waterfall_mounted": has_wf,
		"waterfall_frame": wf_fr,
		"waterfall_z_index": wf_z,
		"river_surface_mounted": has_wra or has_surf_spr or has_surf_tiled,
		"river_surface_frame": wf_fr if has_wra else (int(_water_surface_tiled_layer.call(&"get_anim_frame")) if has_surf_tiled else (_water_surface_sprite.frame if has_surf_spr else -1)),
		"river_surface_z_index": wf_z if has_wra else (_water_surface_tiled_layer.z_index if has_surf_tiled else (_water_surface_sprite.z_index if has_surf_spr else 0)),
		"ankle_rim_mounted": has_rim_spr or has_rim_tiled,
		"ankle_rim_frame": int(_water_ankle_tiled_layer.call(&"get_anim_frame")) if has_rim_tiled else (_water_ankle_rim_sprite.frame if has_rim_spr else -1),
		"ankle_rim_z_index": _water_ankle_tiled_layer.z_index if has_rim_tiled else (_water_ankle_rim_sprite.z_index if has_rim_spr else 0),
		"active_splash_count": splash_cnt,
		"active_ripple_count": _active_water_ripples.size(),
	}


func _update_follow_camera(delta: float = -1.0) -> void:
	CameraFollowControllerScript.update_follow_camera(self, delta)


func get_visible_world_x_bounds(margin_px: float = 240.0) -> Vector2:
	return CameraFollowControllerScript.get_visible_world_x_bounds(self, margin_px)


func _get_terrain_step_specs() -> Array[Dictionary]:
	_ensure_terrain_geometry_cache()
	return _cached_terrain_step_specs


static func _step_wall_x_at_y(spec: Dictionary, y: float) -> float:
	return TerrainGeometryScript.step_wall_x_at_y(spec, y)


func _ground_y_at(world_x: float) -> float:
	return TerrainGeometryScript.ground_y_at(world_x, _active_floor_profile, _has_extended_terrain_steps(), _extended_step_configs, ground_y)


func _terrain_surface_y_at(world_x: float) -> float:
	return TerrainGeometryScript.terrain_surface_y_at(world_x, _active_floor_profile, _has_extended_terrain_steps(), _extended_step_configs, ground_y)


func terrain_blocks_segment(from_pos: Vector2, to_pos: Vector2) -> bool:
	return TerrainGeometryScript.terrain_blocks_segment(
		from_pos, to_pos, _active_floor_profile, _get_terrain_step_specs(), _has_extended_terrain_steps(), _extended_step_configs, ground_y, terrain_platforms
	)


func _can_cross_terrain_step(from_x: float, to_x: float, foot_y: float, flying: bool = false) -> bool:
	return TerrainGeometryScript.can_cross_terrain_step(_get_terrain_step_specs(), from_x, to_x, foot_y, flying)


func _get_fighter_half_width_px(char_id: String, sc: float) -> float:
	var entry := _find_character_entry_ro(char_id)
	var dims := _get_body_dims(entry)
	return (float(dims.x) * sc * 0.5) if dims.x > 0 else (56.0 * sc)


func _get_fighter_solid_collision_dims(char_id: String, sc: float) -> Vector2:
	var entry := _find_character_entry_ro(char_id)
	var dims := _get_body_dims(entry)
	var hw := clampf(float(dims.x) * sc * 0.34, 22.0, 44.0) if dims.x > 0 else clampf(28.0 * sc * 0.5, 22.0, 44.0)
	var bh := clampf(float(dims.y) * sc, 80.0, 180.0) if dims.y > 0 else clampf(62.0 * sc, 80.0, 180.0)
	return Vector2(hw, bh)


func _resolve_terrain_horizontal_move(from_x: float, raw_target_x: float, foot_y: float, flying: bool, min_bound: float, max_bound: float, body_half_w: float = 0.0, body_h: float = 120.0) -> float:
	var res_x := TerrainGeometryScript.resolve_terrain_horizontal_move(
		_get_terrain_step_specs(), from_x, raw_target_x, foot_y, flying, min_bound, max_bound, body_half_w
	)
	if not terrain_platforms.is_empty():
		var solid_hw := clampf(body_half_w * 0.68, 22.0, 44.0) if body_half_w > 0.0 else 28.0
		res_x = TerrainGeometryScript.resolve_solid_platforms_horizontal(
			terrain_platforms, from_x, res_x, foot_y, solid_hw, body_h, min_bound, max_bound
		)
	return res_x


func _move_node_horizontal(node: Node2D, distance: float, flying: bool, min_bound: float, max_bound: float, body_half_w: float = 0.0, body_h: float = 120.0) -> float:
	if node == null:
		return 0.0
	var from_x := node.position.x
	var resolved_x := _resolve_terrain_horizontal_move(from_x, from_x + distance, node.position.y, flying, min_bound, max_bound, body_half_w, body_h)
	node.position.x = resolved_x
	return resolved_x - from_x


func _move_player_horizontal(distance: float, flying: bool = false) -> void:
	if player_node == null:
		return
	var half_w := _get_fighter_half_width_px(active_character_id, char_scale)
	var solid_dims := _get_fighter_solid_collision_dims(active_character_id, char_scale)
	_move_node_horizontal(player_node, distance, flying, walkable_min_x, walkable_max_x, half_w, solid_dims.y)


func _setup_terrain_layer() -> void:
	if _terrain_root != null and is_instance_valid(_terrain_root):
		_terrain_root.queue_free()
	_parallax_nodes.clear()
	_ground_tilemap = null
	if terrain_config.is_empty():
		return

	_terrain_root = Node2D.new()
	_terrain_root.name = "TerrainLayer"
	_terrain_root.z_index = -10
	_terrain_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_terrain_root.visible = show_pixel_terrain
	add_child(_terrain_root)

	var bd_mode := str((terrain_config.get("backdrop", {}) as Dictionary).get("mode", ""))
	var keep_orig_bg := (bd_mode == "original_jpg" or bd_mode == "fixed_1view_k70e")
	if background_sprite != null:
		var bg_parent := background_sprite.get_parent() as Node2D
		if bg_parent != null:
			bg_parent.z_index = -30
			bg_parent.visible = true if keep_orig_bg else (not show_pixel_terrain)

	var p_dict: Dictionary = terrain_config.get("parallax", {})
	for lid in ["sky_clouds", "far_canyon_river", "mid_cliffs"]:
		if not p_dict.has(lid):
			continue
		var pinfo: Dictionary = p_dict[lid]
		var tex := _load_texture_2d(str(pinfo.get("res_path", "")))
		if tex == null:
			continue
		var p_sc := float(pinfo.get("render_scale", 2.0))
		var top_y := float(pinfo.get("top_y_world_px", 0.0))
		var scroll := float(pinfo.get("scroll_factor", 0.2))
		var span_w := tex.get_size().x * p_sc
		var base_x := (float(viewport_width) - span_w) * 0.5
		var copies: Array[Sprite2D] = []
		for off_i in [-1, 0, 1]:
			var sp := Sprite2D.new()
			sp.name = "Parallax_%s_%d" % [lid, off_i]
			sp.texture = tex
			sp.centered = false
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.scale = Vector2(p_sc, p_sc)
			sp.position = Vector2(base_x + float(off_i) * span_w, top_y)
			_terrain_root.add_child(sp)
			copies.append(sp)
		_parallax_nodes.append({"base_x": base_x, "span_w": span_w, "top_y": top_y, "scroll": scroll, "sprites": copies})

	# Ground TileMapLayer + TileSet (32x32 @ 2x = 64x64)
	var ts_cfg: Dictionary = terrain_config.get("tileset", {})
	var g_cfg: Dictionary = terrain_config.get("ground", {})
	var ts_tex := _load_texture_2d(str(ts_cfg.get("res_path", "")))
	if ts_tex != null:
		var tile_px := int(ts_cfg.get("tile_px", 32))
		var cols := maxi(1, int(ts_cfg.get("columns", 10)))
		var g_scale := float(g_cfg.get("render_scale", 2.0))
		var surf_top_y := float(g_cfg.get("surface_top_y", ground_y - 16.0))
		var tset := TileSet.new()
		tset.tile_size = Vector2i(tile_px, tile_px)
		var atlas_src := TileSetAtlasSource.new()
		atlas_src.texture = ts_tex
		atlas_src.texture_region_size = Vector2i(tile_px, tile_px)
		var rows := maxi(1, int(ts_cfg.get("rows", 3)))
		for r in range(rows):
			for c in range(cols):
				atlas_src.create_tile(Vector2i(c, r))
		tset.add_source(atlas_src, 0)

		_ground_tilemap = TileMapLayer.new()
		_ground_tilemap.name = "GroundTileMap"
		_ground_tilemap.tile_set = tset
		_ground_tilemap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ground_tilemap.scale = Vector2(g_scale, g_scale)
		_ground_tilemap.position = Vector2(0.0, surf_top_y)
		# The review panorama and Cell Arena 1-view background contain their faithful original floor art; keep TileMapLayer backing solid logic.
		_ground_tilemap.visible = (not _fixed_single_view_map) and (not ResourceLoader.exists(EXTENDED_MAP_PATH))
		for gx in range(-16, 56):
			var c_idx := posmod(gx, cols)
			for gy in range(12):
				_ground_tilemap.set_cell(Vector2i(gx, gy), 0, Vector2i(c_idx, mini(gy, rows - 1)))
		_terrain_root.add_child(_ground_tilemap)

	# Solid stepped terrain or exact piecewise-linear red-line floor polygon (+ boundary walls on fixed 1-view maps).
	var ground_body := StaticBody2D.new()
	ground_body.name = "GroundFloorCollider"
	var floor_skirt_y := maxf(1400.0, _map_bottom_y + 260.0)
	var wall_span_h := maxf(2000.0, (_map_bottom_y - _map_top_y) + 400.0)
	var wall_mid_y := (_map_top_y + _map_bottom_y) * 0.5
	if not _active_floor_profile.is_empty():
		var poly := CollisionPolygon2D.new()
		poly.name = "FloorProfilePolygon"
		var pts := PackedVector2Array()
		for knot in _active_floor_profile:
			pts.append(Vector2(float(knot["x"]), float(knot["y"])))
		pts.append(Vector2(float(_active_floor_profile[_active_floor_profile.size() - 1]["x"]), floor_skirt_y))
		pts.append(Vector2(float(_active_floor_profile[0]["x"]), floor_skirt_y))
		poly.polygon = pts
		ground_body.add_child(poly)
		# Solid left & right world boundary walls so no actor/skill clips out of the arena!
		for side_x in [_map_left_x - 32.0, _map_right_x + 32.0]:
			var w_shape := CollisionShape2D.new()
			var w_rect := RectangleShape2D.new()
			w_rect.size = Vector2(64.0, wall_span_h)
			w_shape.shape = w_rect
			w_shape.position = Vector2(side_x, wall_mid_y)
			ground_body.add_child(w_shape)
	else:
		for section in _get_terrain_sections():
			var left_x := float(section["left_x"])
			var right_x := float(section["right_x"])
			var top_y := float(section["ground_y"])
			var ground_shape := CollisionShape2D.new()
			var ground_rect := RectangleShape2D.new()
			ground_rect.size = Vector2(right_x - left_x, floor_skirt_y - top_y)
			ground_shape.shape = ground_rect
			ground_shape.position = Vector2((left_x + right_x) * 0.5, (top_y + floor_skirt_y) * 0.5)
			ground_body.add_child(ground_shape)
	_terrain_root.add_child(ground_body)

	# One-Way Platforms (Modular 1-Draw-Call Steel Grating OR Legacy Sprite2D + StaticBody2D collider)
	var ps_cfg: Dictionary = terrain_config.get("platforms_sheet", {})
	var ps_tex := _load_texture_2d(str(ps_cfg.get("res_path", "")))
	var pieces: Dictionary = ps_cfg.get("pieces", {})
	var modular_mode := str(ps_cfg.get("mode", "")) == "modular_9slice_1x"
	if modular_mode and ps_tex != null and not terrain_platforms.is_empty():
		_modular_platform_layer = ModularPlatformLayerScript.new()
		_modular_platform_layer.name = "ModularPlatformLayer"
		_terrain_root.add_child(_modular_platform_layer)
		_modular_platform_layer.call(&"configure", ps_tex, ps_cfg, terrain_platforms)
	else:
		_modular_platform_layer = null
	for plat in terrain_platforms:
		var px := float(plat.get("x", 0.0))
		var py := float(plat.get("y", ground_y))
		var pw := float(plat.get("w", 256.0))
		var pkey := str(plat.get("tile_key", ""))
		if (not modular_mode) and ps_tex != null and pieces.has(pkey):
			var pm: Dictionary = pieces[pkey]
			var rect_arr: Array = pm.get("rect_px", [0, 0, 160, 50])
			var off_y_2x := float(pm.get("surface_offset_y_2x", 10.0))
			var sp := Sprite2D.new()
			sp.name = "Platform_%s" % str(plat.get("id", pkey))
			sp.texture = ps_tex
			sp.region_enabled = true
			sp.region_rect = Rect2(float(rect_arr[0]), float(rect_arr[1]), float(rect_arr[2]), float(rect_arr[3]))
			sp.centered = false
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.scale = Vector2(2.0, 2.0)
			sp.position = Vector2(px, py - off_y_2x)
			_terrain_root.add_child(sp)
		var body := StaticBody2D.new()
		body.name = "PlatformBody_%s" % str(plat.get("id", pkey))
		var is_ow := bool(plat.get("one_way", true))
		var plat_thick := 16.0 if is_ow else TerrainGeometryScript.get_platform_thickness(plat)
		var walk_span := TerrainGeometryScript.get_platform_walk_span(plat)
		if TerrainGeometryScript.has_solid_polygon(plat):
			var cpoly_full := CollisionPolygon2D.new()
			cpoly_full.polygon = TerrainGeometryScript.get_solid_polygon(plat)
			cpoly_full.one_way_collision = is_ow
			body.add_child(cpoly_full)
		elif TerrainGeometryScript.is_sloped_platform(plat):
			var cpoly := CollisionPolygon2D.new()
			var yl := float(plat.get("y_left", py))
			var yr := float(plat.get("y_right", py))
			cpoly.polygon = PackedVector2Array([
				Vector2(walk_span.x, yl),
				Vector2(walk_span.y, yr),
				Vector2(walk_span.y, yr + plat_thick),
				Vector2(walk_span.x, yl + plat_thick),
			])
			cpoly.one_way_collision = is_ow
			body.add_child(cpoly)
		else:
			var cs := CollisionShape2D.new()
			var rect_shape := RectangleShape2D.new()
			var col_w := maxf(8.0, walk_span.y - walk_span.x)
			rect_shape.size = Vector2(col_w, plat_thick)
			cs.shape = rect_shape
			cs.one_way_collision = is_ow
			cs.position = Vector2(walk_span.x + col_w * 0.5, py + plat_thick * 0.5)
			body.add_child(cs)
		_terrain_root.add_child(body)

	var dust_cfg: Dictionary = terrain_config.get("dust_fx", {})
	_dust_fx_tex = _load_texture_2d(str(dust_cfg.get("res_path", "")))
	if _dust_fx_layer == null or not is_instance_valid(_dust_fx_layer):
		_dust_fx_layer = Node2D.new()
		_dust_fx_layer.name = "GroundDustLayer"
		_dust_fx_layer.z_index = 9
		_dust_fx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_dust_fx_layer)


func get_nearest_support_y_below(pos_x: float, pos_y: float) -> float:
	var best_y := _ground_y_at(pos_x)
	for plat in terrain_platforms:
		if not (plat is Dictionary):
			continue
		var pd := plat as Dictionary
		var is_ow := bool(pd.get("one_way", true))
		var pad_x := 10.0 if is_ow else 4.0
		var span := TerrainGeometryScript.get_platform_walk_span(pd)
		var py := TerrainGeometryScript.get_platform_top_y_at(pd, pos_x)
		var tol_y := 18.0 if TerrainGeometryScript.is_sloped_platform(pd) else 8.0
		if pos_x >= span.x - pad_x and pos_x <= span.y + pad_x and pos_y <= py + tol_y and py < best_y:
			best_y = py
	return best_y


func get_item_support_y(world_x: float, from_y: float = -999999.0) -> float:
	var sup_y := get_nearest_support_y_below(world_x, from_y) if from_y > -900000.0 else _ground_y_at(world_x)
	if terrain_platforms.is_empty():
		return sup_y
	for plat in terrain_platforms:
		if not (plat is Dictionary):
			continue
		var pd := plat as Dictionary
		if bool(pd.get("one_way", true)):
			continue
		if TerrainGeometryScript.has_solid_polygon(pd):
			var poly := TerrainGeometryScript.get_solid_polygon(pd)
			var band := TerrainGeometryScript.get_solid_polygon_x_band(poly, sup_y - 28.0, sup_y - 2.0)
			if band.x <= band.y and world_x >= band.x and world_x <= band.y:
				var walk_span := TerrainGeometryScript.get_solid_polygon_walk_span(poly)
				if walk_span.y > walk_span.x:
					var wt := TerrainGeometryScript.get_solid_polygon_walk_top_y_at(poly, clampf(world_x, walk_span.x, walk_span.y))
					if wt < sup_y:
						sup_y = wt
		elif (not bool(pd.get("elevated_beam", false))) and (not TerrainGeometryScript.is_sloped_platform(pd)):
			var span := TerrainGeometryScript.get_platform_walk_span(pd)
			if span.y > span.x and world_x >= span.x and world_x <= span.y:
				var top_y := TerrainGeometryScript.get_platform_top_y_at(pd, world_x)
				var bot_y := top_y + TerrainGeometryScript.get_platform_thickness(pd)
				if sup_y > top_y and sup_y <= bot_y + 12.0:
					sup_y = top_y
	return sup_y


func resolve_safe_teleport_pos(
	raw_dest_x: float,
	ref_y: float,
	body_half_w: float,
	body_h: float,
	min_x: float,
	max_x: float,
	allow_hover: bool = false,
	hover_threshold_px: float = 36.0
) -> Dictionary:
	var x := clampf(raw_dest_x, min_x, max_x)
	var sup_y := get_nearest_support_y_below(x, ref_y - 16.0)
	var hover := allow_hover and (ref_y < sup_y - hover_threshold_px)
	var y := clampf(ref_y, fly_min_y, sup_y) if hover else sup_y
	if not terrain_platforms.is_empty():
		var cleared_x := TerrainGeometryScript.clear_solid_polygon_overlap_x(
			terrain_platforms, x, y, body_half_w, body_h, min_x, max_x
		)
		if absf(cleared_x - x) > 0.5:
			x = cleared_x
			sup_y = get_nearest_support_y_below(x, ref_y - 16.0)
			hover = allow_hover and (ref_y < sup_y - hover_threshold_px)
			y = clampf(ref_y, fly_min_y, sup_y) if hover else sup_y
	return {
		"x": x,
		"y": y,
		"support_y": sup_y,
		"hover": hover,
	}


func _try_start_player_jump(jump_pressed: bool, drop_pressed: bool) -> bool:
	if player_node == null:
		return false
	var px := player_node.position.x
	var prev_y := player_node.position.y
	if drop_pressed and not terrain_platforms.is_empty() and prev_y < _ground_y_at(px) - 4.0 and TerrainGeometryScript.is_standing_on_one_way_platform(terrain_platforms, px, prev_y):
		_player_drop_timer_s = 0.22
		player_node.position.y = prev_y + 2.0
		return false
	var pre_sup_y := get_nearest_support_y_below(px, prev_y)
	if jump_pressed and prev_y >= pre_sup_y - 2.0 and player_vy >= 0.0:
		player_vy = -632.4555 if _is_hero_songoku(player_node) else jump_velocity_px_per_s
		if _is_hero_songoku(player_node):
			player_node.set("jump_ascend_s", 0.0)
			player_node.call(&"on_player_moved")
		_spawn_ground_dust(px, pre_sup_y, 0.9)
		return true
	return false


func _integrate_player_vertical(delta: float, jumped: bool = false) -> Dictionary:
	if player_node == null:
		return {"y": ground_y, "vy": 0.0, "support_y": ground_y, "on_ground": true, "landed": false, "jumped": false}
	var px := player_node.position.x
	var prev_y := player_node.position.y
	if _player_drop_timer_s > 0.0:
		_player_drop_timer_s = maxf(0.0, _player_drop_timer_s - delta)

	var sup_y := _ground_y_at(px)
	# Smooth downhill foot adhesion on sloped/elevated solid beams when walking without jumping!
	if (not terrain_platforms.is_empty()) and (not jumped) and _prev_player_on_ground and player_vy >= 0.0:
		var best_beam_y := 1e9
		for plat in terrain_platforms:
			if not (plat is Dictionary):
				continue
			var pd := plat as Dictionary
			if bool(pd.get("one_way", true)) and _player_drop_timer_s > 0.0:
				continue
			var span := TerrainGeometryScript.get_platform_walk_span(pd)
			var pad_x := 10.0 if bool(pd.get("one_way", true)) else 4.0
			if px >= span.x - pad_x and px <= span.y + pad_x:
				var by := TerrainGeometryScript.get_platform_top_y_at(pd, px)
				if prev_y <= by + 18.0 and (by - prev_y) >= -18.0 and (by - prev_y) <= 22.0 and by < best_beam_y:
					best_beam_y = by
		if best_beam_y < 1e8 and best_beam_y < sup_y:
			player_node.position.y = best_beam_y
			player_vy = 0.0
			_prev_player_on_ground = true
			return {"y": best_beam_y, "vy": 0.0, "support_y": best_beam_y, "on_ground": true, "landed": false, "jumped": false}
	# Smoothly adhere to gentle downward ramps (slope <= 0.65) or explicitly walkable bowl contours (e.g. blast crater);
	# steep boulder cliff drop-offs (slope > 0.65, non-walkable) fall naturally by gravity on frame 1 (AGENTS.md Điều 7.8)!
	var is_walkable_slope := TerrainGeometryScript.is_floor_profile_walkable_at(_active_floor_profile, px)
	var max_adhere_dy := 32.0 if is_walkable_slope else 18.0
	var adhere_slope_ok := is_walkable_slope or (_floor_profile_slope_at(px) <= 0.65)
	if (not _active_floor_profile.is_empty()) and (not jumped) and _prev_player_on_ground and player_vy >= 0.0 and prev_y < sup_y and (sup_y - prev_y) <= max_adhere_dy and adhere_slope_ok:
		player_node.position.y = sup_y
		player_vy = 0.0
		_prev_player_on_ground = true
		return {"y": sup_y, "vy": 0.0, "support_y": sup_y, "on_ground": true, "landed": false, "jumped": false}
	if not jumped and prev_y < sup_y - 0.5 and player_vy == 0.0:
		player_vy = gravity_px_per_s2 * delta
	var step_dy := player_vy * delta
	if not jumped and prev_y < sup_y - 0.5 and player_vy >= 0.0 and step_dy < 2.0:
		step_dy = minf(2.0, sup_y - prev_y)
	var next_y := prev_y + step_dy
	var landed := false
	var p_sdims := _get_fighter_solid_collision_dims(active_character_id, char_scale)
	# Solid platform underside ceiling collision (NEVER jump up through a solid platform!)
	if next_y < prev_y and not terrain_platforms.is_empty():
		var up_res := TerrainGeometryScript.resolve_solid_platforms_vertical_up(
			terrain_platforms, px, prev_y, next_y, p_sdims.x, p_sdims.y
		)
		if bool(up_res["hit_ceiling"]):
			next_y = float(up_res["foot_y"])
			player_vy = 0.0
	if player_vy >= 0.0:
		for plat in terrain_platforms:
			if not (plat is Dictionary):
				continue
			var pd := plat as Dictionary
			var is_ow := bool(pd.get("one_way", true))
			if is_ow and _player_drop_timer_s > 0.0:
				continue
			var span := TerrainGeometryScript.get_platform_walk_span(pd)
			var plat_y := TerrainGeometryScript.get_platform_top_y_at(pd, px)
			var pad_x := 10.0 if is_ow else 4.0
			var prev_tol := 18.0 if TerrainGeometryScript.is_sloped_platform(pd) else 10.0
			if px >= span.x - pad_x and px <= span.y + pad_x and prev_y <= plat_y + prev_tol and next_y >= plat_y and plat_y < sup_y:
				sup_y = plat_y

	if next_y >= sup_y:
		if not _prev_player_on_ground and player_vy >= 160.0:
			landed = true
			_spawn_ground_dust(px, sup_y, clampf(player_vy / 780.0, 0.65, 1.3))
		player_node.position.y = sup_y
		player_vy = 0.0
		_prev_player_on_ground = true
	else:
		player_node.position.y = next_y
		player_vy += gravity_px_per_s2 * delta
		_prev_player_on_ground = false

	# Keep descending fighters clear of painted cliff faces and solid closed building polygons.
	var post_y := player_node.position.y
	if not jumped and player_vy >= 0.0:
		player_node.position.x = TerrainGeometryScript.clear_descending_cliff_x(
			_get_terrain_step_specs(), player_node.position.x, post_y, walkable_min_x, walkable_max_x
		)
	if not terrain_platforms.is_empty():
		player_node.position.x = TerrainGeometryScript.clear_solid_polygon_overlap_x(
			terrain_platforms, player_node.position.x, post_y, p_sdims.x, p_sdims.y, walkable_min_x, walkable_max_x
		)

	return {
		"y": player_node.position.y,
		"vy": player_vy,
		"support_y": sup_y,
		"on_ground": _prev_player_on_ground,
		"landed": landed,
		"jumped": jumped,
	}


func step_player_vertical_physics(delta: float, jump_pressed: bool, drop_pressed: bool) -> Dictionary:
	if player_node == null:
		return {"y": ground_y, "vy": 0.0, "support_y": ground_y, "on_ground": true, "landed": false, "jumped": false}
	var jumped := _try_start_player_jump(jump_pressed, drop_pressed)
	return _integrate_player_vertical(delta, jumped)


func _spawn_ground_dust(world_x: float, surface_y: float, scale_mult: float = 1.0) -> void:
	if is_point_in_interactive_water(world_x, surface_y, 26.0):
		spawn_water_splash(world_x, _water_bed_y, scale_mult, true)
		return
	if _dust_fx_tex == null:
		var dust_cfg: Dictionary = terrain_config.get("dust_fx", {})
		_dust_fx_tex = _load_texture_2d(str(dust_cfg.get("res_path", "")))
	if _dust_fx_tex == null:
		return
	if _dust_fx_layer == null or not is_instance_valid(_dust_fx_layer):
		_dust_fx_layer = Node2D.new()
		_dust_fx_layer.name = "GroundDustLayer"
		_dust_fx_layer.z_index = 9
		_dust_fx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_dust_fx_layer)
	var dust_cfg2: Dictionary = terrain_config.get("dust_fx", {})
	var fcount := maxi(1, int(dust_cfg2.get("frame_count", 6)))
	var tpf := maxi(1, int(dust_cfg2.get("ticks_per_frame", 3)))
	var base_scale := float(dust_cfg2.get("scale", 2.0)) * clampf(scale_mult, 0.7, 1.5)
	var sp := Sprite2D.new()
	sp.texture = _dust_fx_tex
	sp.hframes = fcount
	sp.frame = 0
	sp.centered = true
	sp.offset = Vector2(0.0, -7.0)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2(base_scale, base_scale)
	sp.position = Vector2(world_x, surface_y)
	_dust_fx_layer.add_child(sp)
	_active_dust_fx.append({"sprite": sp, "elapsed_s": 0.0, "frame_count": fcount, "ticks_per_frame": tpf})


func _step_ground_dust(delta: float) -> void:
	for i in range(_active_dust_fx.size() - 1, -1, -1):
		var d: Dictionary = _active_dust_fx[i]
		var sp := d.get("sprite") as Sprite2D
		if sp == null or not is_instance_valid(sp):
			_active_dust_fx.remove_at(i)
			continue
		var elapsed := float(d["elapsed_s"]) + maxf(0.0, delta)
		d["elapsed_s"] = elapsed
		var fcount := int(d["frame_count"])
		var tpf := int(d["ticks_per_frame"])
		var fidx := int(floor(elapsed * 60.0 / float(tpf)))
		if fidx >= fcount:
			sp.queue_free()
			_active_dust_fx.remove_at(i)
		else:
			var seq_v: Variant = d.get("frames_seq", [])
			if seq_v is Array and fidx < (seq_v as Array).size():
				sp.frame = int((seq_v as Array)[fidx])
			else:
				sp.frame = fidx


func compute_contact_shadow_params(pos_x: float, pos_y: float, base_half_w: float = 56.0, visible_flag: bool = true) -> Dictionary:
	if not visible_flag:
		return {"visible": false, "support_y": ground_y, "half_w": 0.0, "alpha": 0.0}
	var sup_y := get_nearest_support_y_below(pos_x, pos_y)
	# Suppress dry-ground dark shadow oval when entity stands submerged underwater on a sloped seabed
	if _water_enabled and _water_max_submerge_depth_px > 0.5 and is_x_in_interactive_water(pos_x) and sup_y > _water_bed_y + 4.0 and pos_y >= _water_bed_y - 4.0:
		return {"visible": false, "support_y": sup_y, "half_w": 0.0, "alpha": 0.0}
	var h := maxf(0.0, sup_y - pos_y)
	var max_h := float(terrain_config.get("contact_shadow", {}).get("max_height_px", 320.0))
	var ratio := clampf(1.0 - (h / maxf(1.0, max_h)), 0.25, 1.0)
	var min_hw := float(terrain_config.get("contact_shadow", {}).get("min_half_w_px", 18.0))
	var hw := roundf(lerpf(min_hw, maxf(min_hw, base_half_w), ratio))
	return {"visible": true, "support_y": sup_y, "half_w": hw, "alpha": ratio}


func _is_fighter_surface_visible(fighter: Node2D, char_id: String) -> bool:
	if fighter == null or not is_instance_valid(fighter) or not fighter.visible:
		return false
	if char_id == "chilopoda":
		var spr := fighter.get_node_or_null("Sprite") as AnimatedSprite2D
		if spr != null and String(spr.animation) == "attack_light":
			if spr.frame >= 6 and spr.frame <= 9:
				return false
	return true


func _update_parallax_scroll() -> void:
	if player_node == null:
		return
	var offset_from_center := player_node.position.x - float(viewport_width) * 0.5
	for p in _parallax_nodes:
		var base_x := float(p["base_x"])
		var span_w := float(p["span_w"])
		var scroll := float(p["scroll"])
		var shift := fmod(-offset_from_center * scroll, span_w)
		var sprites: Array = p["sprites"]
		for idx in range(sprites.size()):
			var sp := sprites[idx] as Sprite2D
			if sp != null and is_instance_valid(sp):
				sp.position.x = base_x + shift + float(idx - 1) * span_w


func _find_character_entry(char_id: String) -> Dictionary:
	for idx in range(roster_characters.size()):
		var entry: Variant = roster_characters[idx]
		if entry is Dictionary and str(entry.get("character_id", "")) == char_id:
			_char_index = idx
			return entry
	return {}


func _resolve_prefab_path(entry: Dictionary) -> String:
	var modes: Dictionary = entry.get("modes", {})
	var comb: Dictionary = modes.get("combined_1layer", {})
	return str(comb.get("godot_prefab", ""))


func select_character(char_id: String) -> bool:
	var entry := _find_character_entry(char_id)
	if entry.is_empty():
		return false
	var prefab_path := _resolve_prefab_path(entry)
	if prefab_path.is_empty() or not ResourceLoader.exists(prefab_path):
		return false
	var loaded_res: Resource = ResourceLoader.load(prefab_path)
	if not (loaded_res is PackedScene):
		return false
	var packed := loaded_res as PackedScene

	if shenron_summon != null and shenron_summon.active:
		shenron_summon.dismiss()
	_clear_fighter(player_node)

	active_character_id = char_id
	player_facing_left = false
	player_vy = 0.0
	_player_drop_timer_s = 0.0
	_prev_player_on_ground = not _is_flying_entry(entry)
	_step_dust_accum_px = 0.0
	char_scale = _get_entry_default_scale(entry)
	_player_turn_boost_s = 0.0
	_player_turn_elapsed_s = 0.0
	_player_turn_duration_s = 0.0
	player_light_cooldown_s = 0.0
	_player_light_clip_active = false

	var p_inst: Node = packed.instantiate()
	if not (p_inst is Node2D):
		return false

	player_node = p_inst as Node2D
	var parent_layer: Node = fighters_layer if fighters_layer != null else self
	parent_layer.add_child(player_node)
	player_node.name = "PlayerFighter"
	var spawn_y := _get_entry_flight_y(entry) if _is_flying_entry(entry) else ground_y
	_configure_fighter_instance(player_node, player_spawn_x, spawn_y, false, char_scale)

	var target_enemy := enemy_character_id if (_enemy_pinned and not enemy_character_id.is_empty()) else char_id
	if not select_enemy_character(target_enemy, false):
		_clear_fighter(dummy_node)
		dummy_node = null
		return false
	_update_walkable_bounds()
	_sync_role_hud(entry, _find_character_entry_ro(enemy_character_id))
	_update_hud()
	return true


func select_enemy_character(char_id: String, pin_enemy: bool = true) -> bool:
	var entry := _find_character_entry(char_id)
	if entry.is_empty():
		return false
	var prefab_path := _resolve_prefab_path(entry)
	if prefab_path.is_empty() or not ResourceLoader.exists(prefab_path):
		return false
	var loaded_res: Resource = ResourceLoader.load(prefab_path)
	if not (loaded_res is PackedScene):
		return false
	var packed := loaded_res as PackedScene

	_clear_fighter(dummy_node)
	var d_inst: Node = packed.instantiate()
	if not (d_inst is Node2D):
		return false

	enemy_character_id = char_id
	_enemy_pinned = pin_enemy
	enemy_facing_left = true
	enemy_scale = _get_entry_default_scale(entry)
	_ai_action_clip = ""
	_ai_action_timer_s = 0.0
	_ai_turn_boost_s = 0.0
	_ai_turn_elapsed_s = 0.0
	_ai_turn_duration_s = 0.0
	dummy_node = d_inst as Node2D
	var parent_layer: Node = fighters_layer if fighters_layer != null else self
	parent_layer.add_child(dummy_node)
	if player_node != null and dummy_node.get_index() > player_node.get_index():
		parent_layer.move_child(dummy_node, player_node.get_index())
	dummy_node.name = "SparringDummy"
	if char_id == "drum" and "external_orb_managed" in dummy_node:
		dummy_node.set("external_orb_managed", true)
	var enemy_spawn_y := _get_entry_flight_y(entry) if _is_flying_entry(entry) else ground_y
	_configure_fighter_instance(dummy_node, dummy_spawn_x, enemy_spawn_y, true, enemy_scale)
	enemy_facing_left = dummy_node.scale.x < 0.0
	var enemy_bounds := _get_fighter_walk_bounds_x(entry, enemy_scale)
	ai_controller.reset_zone(dummy_spawn_x, enemy_bounds.x, enemy_bounds.y)
	ai_last_decision = {}
	_sync_role_hud(_find_character_entry_ro(active_character_id), entry)
	_update_hud()
	queue_redraw()
	return true


func _clear_fighter(node: Node2D) -> void:
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()


func _configure_fighter_instance(fighter: Node2D, pos_x: float, pos_y: float, facing_left: bool, scale_override: float = -1.0) -> void:
	var sc := scale_override if scale_override > 0.0 else char_scale
	fighter.position = Vector2(pos_x, pos_y)
	fighter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fighter.scale = Vector2(-sc if facing_left else sc, sc)
	if fighter.has_method(&"spawn_with_facing"):
		fighter.call(&"spawn_with_facing", "left" if facing_left else "right")
	var spr := fighter.get_node_or_null("Sprite")
	if spr is AnimatedSprite2D:
		(spr as AnimatedSprite2D).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		(spr as AnimatedSprite2D).centered = false
		(spr as AnimatedSprite2D).play(&"idle")


func set_character_scale(new_scale: float) -> void:
	char_scale = clampf(snappedf(new_scale, 0.05), 0.5, 3.5)
	enemy_scale = char_scale
	if player_node != null:
		player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)
	if dummy_node != null:
		var dummy_left := dummy_node.scale.x < 0.0
		dummy_node.scale = Vector2(-enemy_scale if dummy_left else enemy_scale, enemy_scale)
	_update_walkable_bounds()
	_update_hud()
	queue_redraw()


func set_utility_ai_enabled(enabled: bool) -> void:
	utility_ai_enabled = enabled
	_ai_drum_teleport_relocated = false
	_enemy_orb_spawned_for_cast = false
	_enemy_orb_active = false
	if is_instance_valid(_enemy_orb_sprite):
		_enemy_orb_sprite.visible = false
	if is_instance_valid(ai_controller) and ai_controller.has_method("reset_drum_state"):
		ai_controller.reset_drum_state()
	_ai_action_clip = ""
	_ai_action_timer_s = 0.0
	ai_last_decision = {}
	if dummy_node != null:
		var enemy_bounds := _get_fighter_walk_bounds_x(_find_character_entry_ro(enemy_character_id), enemy_scale)
		ai_controller.reset_zone(dummy_spawn_x, enemy_bounds.x, enemy_bounds.y)
		if not enabled:
			_play_fighter_clip(dummy_node, "idle")
	_update_hud()
	queue_redraw()


func _resolve_enemy_capabilities(entry: Dictionary, fighter: Node2D) -> Dictionary:
	var spr := fighter.get_node_or_null("Sprite") as AnimatedSprite2D
	var frames := spr.sprite_frames if spr != null else null
	var has_heavy := frames != null and frames.has_animation(&"attack_heavy")
	var has_power_up := frames != null and frames.has_animation(&"power_up")
	var light_clip := "attack_light"
	if frames != null and not frames.has_animation(&"attack_light") and frames.has_animation(&"attack_nomal"):
		light_clip = "attack_nomal"
	var loco_clip := "fly" if (frames != null and frames.has_animation(&"fly")) else "walk"
	return {
		"character_id": str(entry.get("character_id", enemy_character_id)),
		"is_stationary": _is_stationary_entry(entry),
		"is_flying": _is_flying_entry(entry),
		"sideways_locked": _is_sideways_locked(entry),
		"has_heavy": has_heavy,
		"has_power_up": has_power_up,
		"preserve_idle_walk_phase": _should_preserve_idle_walk_phase(entry),
		"light_clip": light_clip,
		"locomotion_clip": loco_clip,
	}


func _get_clip_duration_s(fighter: Node2D, clip_name: String) -> float:
	var spr := fighter.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr == null or spr.sprite_frames == null:
		return 0.5
	var sname := StringName(clip_name)
	if not spr.sprite_frames.has_animation(sname):
		return 0.5
	var count := spr.sprite_frames.get_frame_count(sname)
	var ticks := 0.0
	for i in range(count):
		ticks += spr.sprite_frames.get_frame_duration(sname, i)
	var fps := maxf(1.0, spr.sprite_frames.get_animation_speed(sname))
	return maxf(0.1, ticks / fps)


func _play_fighter_clip(fighter: Node2D, clip_name: String) -> bool:
	if fighter == player_node:
		_player_drum_teleport_relocated = false
	var sname := StringName(clip_name)
	if fighter.has_method(&"play_clip"):
		return bool(fighter.call(&"play_clip", sname))
	var spr := fighter.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(sname):
		spr.play(sname)
		return true
	return false


func _should_preserve_idle_walk_phase(entry: Dictionary) -> bool:
	var loc: Dictionary = entry.get("render_contract", {}).get("locomotion", {})
	return bool(loc.get("preserve_phase_on_idle_walk", false))


func _play_locomotion_preserving_phase(spr: AnimatedSprite2D, target_clip: StringName, preserve_phase: bool, fighter: Node2D = null) -> void:
	if spr == null:
		return
	var cur_anim := spr.animation
	var keep_phase := preserve_phase and spr.sprite_frames != null and ((cur_anim == &"idle" and target_clip == &"walk") or (cur_anim == &"walk" and target_clip == &"idle"))
	var prev_frame := spr.frame
	var prev_prog := spr.frame_progress
	if fighter != null:
		_play_fighter_clip(fighter, String(target_clip))
	else:
		spr.play(target_clip)
	if keep_phase and spr.sprite_frames.has_animation(target_clip) and spr.sprite_frames.get_frame_count(target_clip) > 0:
		var clamped := clampi(prev_frame, 0, spr.sprite_frames.get_frame_count(target_clip) - 1)
		spr.set_frame_and_progress(clamped, prev_prog)


func _ensure_fighter_locomotion(fighter: Node2D, clip_name: String, preserve_phase: bool = false) -> void:
	var spr := fighter.get_node_or_null("Sprite") as AnimatedSprite2D
	var sname := StringName(clip_name)
	if spr != null and (spr.animation != sname or not spr.is_playing()):
		_play_locomotion_preserving_phase(spr, sname, preserve_phase, fighter)


func _rebuild_roster_lookup_cache() -> void:
	_roster_by_id.clear()
	for entry in roster_characters:
		if entry is Dictionary:
			var cid := str(entry.get("character_id", ""))
			if not cid.is_empty():
				_roster_by_id[cid] = entry
	_roster_cache_len = roster_characters.size()


func _find_character_entry_ro(char_id: String) -> Dictionary:
	if char_id.is_empty():
		return {}
	if _roster_cache_len != roster_characters.size():
		_rebuild_roster_lookup_cache()
	var hit: Variant = _roster_by_id.get(char_id, null)
	if hit is Dictionary:
		return hit
	for entry in roster_characters:
		if entry is Dictionary and str(entry.get("character_id", "")) == char_id:
			_roster_by_id[char_id] = entry
			return entry
	return {}


func step_utility_ai(delta: float) -> Dictionary:
	if player_node == null or dummy_node == null:
		return {}
	if not (enemy_character_id == "drum" and not _ai_action_clip.is_empty()):
		ai_controller.tick_cooldown(delta)
	_ai_turn_boost_s = maxf(0.0, _ai_turn_boost_s - maxf(0.0, delta))
	if _ai_action_timer_s > 0.0:
		_ai_action_timer_s = maxf(0.0, _ai_action_timer_s - maxf(0.0, delta))
	var turn_pending := _is_fighter_turning(dummy_node)
	var spr := dummy_node.get_node_or_null("Sprite") as AnimatedSprite2D
	if not turn_pending and not _ai_action_clip.is_empty():
		var clip_finished_early := spr != null and String(spr.animation) == _ai_action_clip and not spr.is_playing()
		if _ai_action_timer_s <= 0.0 or clip_finished_early:
			_ai_action_clip = ""
			_ai_action_timer_s = 0.0
	var is_busy := turn_pending or not _ai_action_clip.is_empty()

	var p_entry := _find_character_entry_ro(active_character_id)
	var e_entry := _find_character_entry_ro(enemy_character_id)
	if e_entry.is_empty():
		e_entry = p_entry
	var caps := _resolve_enemy_capabilities(e_entry, dummy_node)
	var p_dims := _get_body_dims(p_entry)
	var e_dims := _get_body_dims(e_entry)
	var pw := float(p_dims.x) if p_dims.x > 0 else 140.0
	var ph := float(p_dims.y) if p_dims.y > 0 else 140.0
	var ew := float(e_dims.x) if e_dims.x > 0 else 140.0
	var eh := float(e_dims.y) if e_dims.y > 0 else 140.0
	_step_enemy_orb_projectile(delta, pw, ph)
	_sync_role_hud(p_entry, e_entry)
	if str(caps["character_id"]) == "drum" and not _ai_action_clip.is_empty():
		_step_drum_midclip(spr, pw, ew)
		is_busy = turn_pending or not _ai_action_clip.is_empty()

	if turn_pending and str(caps["character_id"]) != "chilopoda" and _ai_turn_duration_s > 0.0:
		_ai_turn_elapsed_s += maxf(0.0, delta)
		var turn_mom := _turn_momentum_factor(_ai_turn_elapsed_s, _ai_turn_duration_s, _ai_turn_prev_dir, -1 if _ai_turn_target_left else 1)
		var turn_spd := _get_walk_speed_px_per_s(e_entry, enemy_scale) * turn_mom
		_move_node_horizontal(dummy_node, turn_spd * maxf(0.0, delta), bool(caps["is_flying"]), ai_controller.zone_min_x, ai_controller.zone_max_x, ew * enemy_scale * 0.5)

	var target_rect: Rect2 = UtilityAIControllerScript.compute_body_rect(player_node.position.x, player_node.position.y, pw, ph, char_scale)
	var self_rect: Rect2 = UtilityAIControllerScript.compute_body_rect(dummy_node.position.x, dummy_node.position.y, ew, eh, enemy_scale)

	var res := ai_controller.evaluate({
		"character_id": caps["character_id"],
		"is_stationary": caps["is_stationary"],
		"facing_left": enemy_facing_left,
		"is_flying": caps["is_flying"],
		"has_heavy": caps["has_heavy"],
		"has_power_up": caps["has_power_up"],
		"light_clip": caps["light_clip"],
		"self_rect": self_rect,
		"target_rect": target_rect,
		"self_x": dummy_node.position.x,
		"target_x": player_node.position.x,
		"is_busy": is_busy,
	})

	if res.get("intent", "") == "busy":
		ai_last_decision = res
		return res

	var desired_left := bool(res.get("desired_face_left", enemy_facing_left))
	if not bool(caps["sideways_locked"]):
		var cur_left := dummy_node.scale.x < 0.0
		if cur_left != desired_left:
			var started_turn := false
			if dummy_node.has_method(&"set_facing_left") and _has_turn_clip(e_entry):
				dummy_node.set_meta("_arena_turn_resume_clip", str(caps["locomotion_clip"]))
				started_turn = bool(dummy_node.call(&"set_facing_left", desired_left))
			if started_turn and _is_fighter_turning(dummy_node):
				_ai_turn_prev_dir = -1 if cur_left else 1
				_ai_turn_target_left = desired_left
				_ai_turn_elapsed_s = 0.0
				_ai_turn_duration_s = _get_clip_duration_s(dummy_node, "turn")
				_ai_action_clip = "turn"
				_ai_action_timer_s = _ai_turn_duration_s
				ai_last_decision = res
				queue_redraw()
				return res
			# Prefabs without a perspective turn clip (e.g. Pteranodon, King Crab) reorient horizontally cleanly + burst boost
			enemy_facing_left = desired_left
			dummy_node.scale = Vector2(-enemy_scale if enemy_facing_left else enemy_scale, enemy_scale)
			_ai_turn_boost_s = 0.26

	var intent := str(res.get("intent", "idle"))
	if intent == "attack":
		var clip := str(res.get("attack_clip", caps["light_clip"]))
		if str(caps["character_id"]) == "chilopoda" and dummy_node.has_method(&"set_combat_target_global"):
			var clamped_tx := clampf(player_node.position.x, walkable_min_x, walkable_max_x)
			dummy_node.call(&"set_combat_target_global", Vector2(clamped_tx, _ground_y_at(clamped_tx)))
		elif str(caps["character_id"]) == "dilophosaurus" and dummy_node.has_method(&"set_slash_target_global"):
			dummy_node.call(&"set_slash_target_global", player_node.position)
		if _play_fighter_clip(dummy_node, clip):
			_ai_action_clip = clip
			_ai_action_timer_s = _get_clip_duration_s(dummy_node, clip)
			if clip == "teleport":
				_ai_drum_teleport_relocated = false
			elif clip == "power_up":
				_enemy_orb_spawned_for_cast = false
	elif intent == "patrol" or intent == "chase":
		var move_dir := int(res.get("move_dir", 0))
		if move_dir != 0:
			var boost := _get_turn_speed_multiplier(e_entry) if _ai_turn_boost_s > 0.0 else 1.0
			var spd := _get_walk_speed_px_per_s(e_entry, enemy_scale) * boost
			_move_node_horizontal(dummy_node, float(move_dir) * spd * delta, bool(caps["is_flying"]), ai_controller.zone_min_x, ai_controller.zone_max_x, ew * enemy_scale * 0.5)
			if bool(caps["is_flying"]):
				dummy_node.position.y = clampf(dummy_node.position.y, fly_min_y, _ground_y_at(dummy_node.position.x))
			_ensure_fighter_locomotion(dummy_node, str(caps["locomotion_clip"]), bool(caps["preserve_idle_walk_phase"]))
		else:
			_ensure_fighter_locomotion(dummy_node, "idle", bool(caps["preserve_idle_walk_phase"]))
	elif intent == "wait_cooldown":
		_ensure_fighter_locomotion(dummy_node, "idle", bool(caps["preserve_idle_walk_phase"]))
	elif intent == "idle":
		_ensure_fighter_locomotion(dummy_node, "idle", bool(caps["preserve_idle_walk_phase"]))
		if str(caps["character_id"]) == "drum" and ai_controller.has_method("reset_drum_state"):
			ai_controller.reset_drum_state()

	_reconcile_chilopoda_terrain(dummy_node, str(caps["character_id"]), ai_controller.zone_min_x, ai_controller.zone_max_x, enemy_scale)
	enemy_facing_left = dummy_node.scale.x < 0.0
	if not bool(caps["is_flying"]) and not bool(caps["is_stationary"]):
		var enemy_floor := _ground_y_at(dummy_node.position.x)
		if dummy_node.position.y < enemy_floor - 0.5:
			if enemy_vy == 0.0:
				enemy_vy = gravity_px_per_s2 * delta
			else:
				enemy_vy += gravity_px_per_s2 * delta
			var dy_enemy := maxf(2.0, enemy_vy * delta)
			dummy_node.position.y = minf(enemy_floor, dummy_node.position.y + dy_enemy)
		else:
			dummy_node.position.y = enemy_floor
			enemy_vy = 0.0
	ai_last_decision = res
	queue_redraw()
	return res


func _step_drum_midclip(spr: AnimatedSprite2D, pw: float, ew: float) -> void:
	if _ai_action_clip == "teleport" and not _ai_drum_teleport_relocated:
		var mid_reached := _ai_action_timer_s <= 0.17 or (spr != null and String(spr.animation) == "teleport" and spr.frame >= 2)
		if mid_reached:
			var target_dist: float = (pw * float(char_scale) + ew * float(enemy_scale)) * 0.5 + float(ai_controller.close_edge_px)
			var side: float = -1.0 if dummy_node.position.x <= player_node.position.x else 1.0
			var enemy_bounds := _get_fighter_walk_bounds_x(_find_character_entry_ro(enemy_character_id), enemy_scale)
			var min_b: float = maxf(enemy_bounds.x, float(ai_controller.zone_min_x))
			var max_b: float = minf(enemy_bounds.y, float(ai_controller.zone_max_x))
			var cand_x: float = player_node.position.x + side * target_dist
			if cand_x < min_b or cand_x > max_b or not _can_cross_terrain_step(dummy_node.position.x, cand_x, dummy_node.position.y, false):
				var alt_x: float = player_node.position.x - side * target_dist
				if alt_x >= min_b and alt_x <= max_b and _can_cross_terrain_step(dummy_node.position.x, alt_x, dummy_node.position.y, false):
					cand_x = alt_x
			dummy_node.position.x = _resolve_terrain_horizontal_move(dummy_node.position.x, cand_x, dummy_node.position.y, false, min_b, max_b, ew * enemy_scale * 0.5)
			enemy_facing_left = player_node.position.x < dummy_node.position.x
			dummy_node.scale = Vector2(-enemy_scale if enemy_facing_left else enemy_scale, enemy_scale)
			_ai_drum_teleport_relocated = true
	elif _ai_action_clip == "power_up" and not _enemy_orb_spawned_for_cast:
		var cast_reached := _ai_action_timer_s <= 0.14 or (spr != null and String(spr.animation) == "power_up" and spr.frame >= 10)
		if cast_reached:
			_enemy_orb_spawned_for_cast = true
			_spawn_drum_enemy_orb()


func _spawn_drum_enemy_orb() -> void:
	var spr := dummy_node.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation(&"electric_orb_fx"):
		return
	if not is_instance_valid(_enemy_orb_sprite):
		_enemy_orb_sprite = AnimatedSprite2D.new()
		_enemy_orb_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_enemy_orb_sprite.centered = false
		_enemy_orb_sprite.offset = Vector2(-64.0, -48.0)
		add_child(_enemy_orb_sprite)
	_enemy_orb_sprite.sprite_frames = spr.sprite_frames
	_enemy_orb_dir = -1.0 if enemy_facing_left else 1.0
	_enemy_orb_elapsed_s = 0.0
	_enemy_orb_active = true
	_enemy_orb_sprite.flip_h = enemy_facing_left
	_enemy_orb_sprite.scale = Vector2(enemy_scale, enemy_scale)
	_enemy_orb_sprite.position = dummy_node.position + Vector2(42.0 * _enemy_orb_dir * enemy_scale, -28.0 * enemy_scale)
	_enemy_orb_sprite.visible = true
	_enemy_orb_sprite.play(&"electric_orb_fx")


func _step_enemy_orb_projectile(delta: float, pw: float, ph: float) -> void:
	if not _enemy_orb_active or not is_instance_valid(_enemy_orb_sprite):
		return
	_enemy_orb_elapsed_s += maxf(0.0, delta)
	var prev_pos := _enemy_orb_sprite.position
	_enemy_orb_sprite.position.x += _enemy_orb_dir * (18.0 * 60.0 * enemy_scale) * maxf(0.0, delta)
	var terrain_hit := terrain_blocks_segment(prev_pos, _enemy_orb_sprite.position)
	var hit_x := absf(_enemy_orb_sprite.position.x - player_node.position.x) <= maxf(24.0, pw * char_scale * 0.45)
	var body_h := maxf(32.0, ph * char_scale)
	var player_mid_y := player_node.position.y - body_h * 0.5
	var hit_y := absf(_enemy_orb_sprite.position.y - player_mid_y) <= body_h * 0.55 + 24.0
	if terrain_hit or (hit_x and hit_y) or _enemy_orb_elapsed_s >= 0.65:
		_enemy_orb_active = false
		_enemy_orb_sprite.visible = false
		_enemy_orb_sprite.stop()


func _sync_role_hud(p_entry: Dictionary, e_entry: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if field_mode_enabled:
		var existing_hud := get_node_or_null("ArenaRoleHud") as CanvasLayer
		if existing_hud != null:
			existing_hud.visible = false
		return
	var p_id := str(p_entry.get("character_id", ""))
	var role := str(p_entry.get("combat_role", "sandbox"))
	var e_role := str(e_entry.get("combat_role", "sandbox"))
	var is_npc := role == "npc" or p_id == "shenron"
	if _hero_skill_bar == null and get_viewport() != null:
		var hud := get_node_or_null("ArenaRoleHud") as CanvasLayer
		if hud == null:
			hud = CanvasLayer.new()
			hud.name = "ArenaRoleHud"
			add_child(hud)
		var bar := HBoxContainer.new()
		bar.name = "HeroSkillBar"
		bar.anchor_left = 0.5
		bar.anchor_right = 0.5
		bar.anchor_top = 1.0
		bar.anchor_bottom = 1.0
		bar.offset_left = -260.0
		bar.offset_right = 260.0
		bar.offset_top = -86.0
		bar.offset_bottom = -44.0
		_hero_skill_bar = bar
		for spec in [
			{"label": "Đánh nhẹ (Light)", "clip": "attack_light"},
			{"label": "Tốc biến (Teleport)", "clip": "teleport"},
			{"label": "Đánh nặng (Heavy)", "clip": "attack_heavy"},
			{"label": "Power Up", "clip": "power_up"},
		]:
			var btn := Button.new()
			btn.text = str(spec["label"])
			var clip_name := str(spec["clip"])
			btn.set_meta(&"clip_name", clip_name)
			btn.pressed.connect(func() -> void:
				_request_player_action(clip_name)
			)
			bar.add_child(btn)
		hud.add_child(bar)

		var switch_bar := HBoxContainer.new()
		switch_bar.name = "ArenaSwitcherBar"
		switch_bar.anchor_left = 0.5
		switch_bar.anchor_right = 0.5
		switch_bar.anchor_top = 1.0
		switch_bar.anchor_bottom = 1.0
		switch_bar.offset_left = -330.0
		switch_bar.offset_right = 330.0
		switch_bar.offset_top = -40.0
		switch_bar.offset_bottom = -8.0
		var p_lbl := Label.new()
		p_lbl.text = "Thao tác:"
		switch_bar.add_child(p_lbl)
		_player_select_opt = OptionButton.new()
		_player_select_opt.custom_minimum_size = Vector2(200.0, 32.0)
		switch_bar.add_child(_player_select_opt)
		var e_lbl := Label.new()
		e_lbl.text = "AI Tự thao tác:"
		switch_bar.add_child(e_lbl)
		_enemy_select_opt = OptionButton.new()
		_enemy_select_opt.custom_minimum_size = Vector2(200.0, 32.0)
		switch_bar.add_child(_enemy_select_opt)
		for idx in range(roster_characters.size()):
			var ch: Variant = roster_characters[idx]
			if not (ch is Dictionary):
				continue
			var cid_item := str(ch.get("character_id", ""))
			var label_item := str(ch.get("display_name", cid_item))
			_player_select_opt.add_item(label_item, idx)
			_player_select_opt.set_item_metadata(idx, cid_item)
			_enemy_select_opt.add_item(label_item, idx)
			_enemy_select_opt.set_item_metadata(idx, cid_item)
		_player_select_opt.item_selected.connect(func(sel_idx: int) -> void:
			if _hud_syncing:
				return
			var picked_id := str(_player_select_opt.get_item_metadata(sel_idx))
			if not picked_id.is_empty():
				select_character(picked_id)
		)
		_enemy_select_opt.item_selected.connect(func(sel_idx: int) -> void:
			if _hud_syncing:
				return
			var picked_id := str(_enemy_select_opt.get_item_metadata(sel_idx))
			if not picked_id.is_empty():
				select_enemy_character(picked_id, true)
		)
		hud.add_child(switch_bar)

		_role_mode_label = Label.new()
		_role_mode_label.name = "RoleModeLabel"
		_role_mode_label.anchor_left = 0.5
		_role_mode_label.anchor_right = 0.5
		_role_mode_label.anchor_top = 1.0
		_role_mode_label.anchor_bottom = 1.0
		_role_mode_label.offset_left = -280.0
		_role_mode_label.offset_right = 280.0
		_role_mode_label.offset_top = -114.0
		_role_mode_label.offset_bottom = -90.0
		_role_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hud.add_child(_role_mode_label)
	if is_instance_valid(_hero_skill_bar):
		_hero_skill_bar.visible = not is_npc
		var pspr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D if player_node != null else null
		for child in _hero_skill_bar.get_children():
			if child is Button:
				var c_clip := str(child.get_meta(&"clip_name", ""))
				var has_c := pspr != null and pspr.sprite_frames != null and (pspr.sprite_frames.has_animation(StringName(c_clip)) or (c_clip == "attack_light" and pspr.sprite_frames.has_animation(&"attack_nomal")))
				(child as Button).visible = has_c
	_hud_syncing = true
	if is_instance_valid(_player_select_opt):
		for i in range(_player_select_opt.item_count):
			if str(_player_select_opt.get_item_metadata(i)) == active_character_id:
				_player_select_opt.select(i)
				break
	if is_instance_valid(_enemy_select_opt):
		for i in range(_enemy_select_opt.item_count):
			if str(_enemy_select_opt.get_item_metadata(i)) == enemy_character_id:
				_enemy_select_opt.select(i)
				break
	_hud_syncing = false
	if is_instance_valid(_role_mode_label):
		if e_role in ["monster", "boss"] or utility_ai_enabled:
			_role_mode_label.text = "Test Sân Tập (%s) | AI[%s]: %s" % [str(p_entry.get("display_name", "")), str(e_entry.get("display_name", "")), ai_controller.last_reason]
		else:
			_role_mode_label.text = "Test Sân Tập (%s): Nút Skill Vật Lý" % str(p_entry.get("display_name", ""))


func _get_entry_default_scale(entry: Dictionary) -> float:
	var rc: Dictionary = entry.get("render_contract", {})
	var loc: Dictionary = rc.get("locomotion", {})
	if loc.has("default_scale") and float(loc.get("default_scale", 0.0)) > 0.0:
		return float(loc.get("default_scale", 2.0))
	var gp: Dictionary = stage_config.get("gameplay", {})
	return float(gp.get("character_scale_default", 2.0))


func _get_entry_flight_y(entry: Dictionary) -> float:
	var loc: Dictionary = entry.get("render_contract", {}).get("locomotion", {})
	return float(loc.get("flight_default_y", fly_default_y))


func _get_turn_speed_multiplier(entry: Dictionary) -> float:
	var rc: Dictionary = entry.get("render_contract", {})
	var turning: Variant = rc.get("turning", {})
	if turning is Dictionary and turning.has("turn_speed_multiplier"):
		return maxf(1.0, float(turning.get("turn_speed_multiplier", 1.0)))
	return 1.0


func _has_turn_clip(entry: Dictionary) -> bool:
	var rc: Dictionary = entry.get("render_contract", {})
	var turning: Variant = rc.get("turning", {})
	if turning is Dictionary:
		var clip_val: Variant = turning.get("clip", null)
		return clip_val != null and not str(clip_val).is_empty()
	return false


func _turn_momentum_factor(elapsed_s: float, duration_s: float, prev_dir: int, target_dir: int) -> float:
	if duration_s <= 0.0:
		return float(target_dir)
	var p := clampf(elapsed_s / duration_s, 0.0, 1.0)
	if p < 0.38:
		return float(prev_dir) * (1.0 - p / 0.38) * 0.45
	return float(target_dir) * ((p - 0.38) / 0.62)


func _has_clip_name(fighter: Node2D, clip_name: StringName) -> bool:
	var spr := fighter.get_node_or_null("Sprite") as AnimatedSprite2D
	return spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(clip_name)


func _is_player_action_playing() -> bool:
	if player_node == null:
		return false
	var spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
	return spr != null and spr.is_playing() and String(spr.animation) not in ["idle", "walk", "run", "fly", "jump", "turn", "idle_ssj_aura", "idle_combat", "walk_ssj", "combat_move", "fly_prep", "fly_aura"]


func _is_sideways_locked(entry: Dictionary) -> bool:
	var rc: Dictionary = entry.get("render_contract", {})
	var loc: Dictionary = rc.get("locomotion", {})
	return bool(loc.get("sideways_strafe", false) or loc.get("lock_spawn_facing", false) or not loc.get("allow_turn_or_flip", true))


func _is_flying_entry(entry: Dictionary) -> bool:
	var rc: Dictionary = entry.get("render_contract", {})
	var loc: Dictionary = rc.get("locomotion", {})
	return str(loc.get("kind", "ground")) == "flight"


func _is_stationary_entry(entry: Dictionary) -> bool:
	return str(entry.get("render_contract", {}).get("locomotion", {}).get("kind", "")) == "stationary"


func _get_body_dims(entry: Dictionary) -> Vector2i:
	var m: Dictionary = entry.get("map_sync_metrics", {})
	var bbox: Variant = m.get("body_only_bbox_px", null)
	if bbox is Dictionary:
		return Vector2i(int(bbox.get("w", 0)), int(bbox.get("h", 0)))
	if bbox is Array and bbox.size() >= 2:
		return Vector2i(int(bbox[0]), int(bbox[1]))
	return Vector2i.ZERO


func get_fighter_body_rect(node: Node2D, char_id: String, scale_val: float) -> Rect2:
	if node == null or not is_instance_valid(node):
		return Rect2()
	var sc := maxf(0.1, scale_val)
	var entry := _find_character_entry_ro(char_id)
	var m: Dictionary = entry.get("map_sync_metrics", {})
	var bbox: Variant = m.get("body_only_bbox_px", null)
	var anchor: Variant = m.get("foot_anchor_px", null)
	if bbox is Dictionary and anchor is Array and (anchor as Array).size() >= 2:
		var bx := float(bbox.get("x", 0.0))
		var by := float(bbox.get("y", 0.0))
		var bw := float(bbox.get("w", 0.0))
		var bh := float(bbox.get("h", 0.0))
		var ax := float(anchor[0])
		var ay := float(anchor[1])
		if bw > 0.0 and bh > 0.0:
			var facing_left := node.scale.x < 0.0
			var local_l := (ax - (bx + bw)) if facing_left else (bx - ax)
			var local_r := (ax - bx) if facing_left else (bx + bw - ax)
			var local_t := by - ay
			var local_b := by + bh - ay
			return Rect2(
				node.position.x + local_l * sc,
				node.position.y + local_t * sc,
				maxf(16.0, (local_r - local_l) * sc),
				maxf(16.0, (local_b - local_t) * sc)
			)
	var dims := _get_body_dims(entry)
	var fw := float(dims.x) if dims.x > 0 else 140.0
	var fh := float(dims.y) if dims.y > 0 else 140.0
	return UtilityAIControllerScript.compute_body_rect(node.position.x, node.position.y, fw, fh, sc)


func get_fighter_layer_z(char_id: String, is_hero: bool) -> int:
	var entry := _find_character_entry_ro(char_id)
	var role := str(entry.get("combat_role", ""))
	if role == "boss":
		return Z_LAYER_BOSS
	return Z_LAYER_HERO if is_hero else Z_LAYER_MONSTER


func get_fighter_core_world_pos(node: Node2D, char_id: String, scale_val: float) -> Vector2:
	if node == null or not is_instance_valid(node):
		return Vector2.ZERO
	var sc := maxf(0.1, scale_val)
	var sil: Variant = _body_silhouettes.get(char_id, {})
	if sil is Dictionary and sil.has("core_offset_px"):
		var co: Array = sil.get("core_offset_px", [0.0, -40.0])
		if co.size() >= 2:
			var facing_left := node.scale.x < 0.0
			var cx := -float(co[0]) if facing_left else float(co[0])
			var cy := float(co[1])
			return node.position + Vector2(cx * sc, cy * sc)
	return get_fighter_body_rect(node, char_id, sc).get_center()


func get_fighter_silhouette_rects(node: Node2D, char_id: String, scale_val: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if node == null or not is_instance_valid(node):
		return out
	var sc := maxf(0.1, scale_val)
	var sil: Variant = _body_silhouettes.get(char_id, {})
	if sil is Dictionary and sil.has("bands"):
		var bands: Variant = sil.get("bands", [])
		if bands is Array and not (bands as Array).is_empty():
			var facing_left := node.scale.x < 0.0
			var px := node.position.x
			var py := node.position.y
			for b in (bands as Array):
				if not (b is Array) or (b as Array).size() < 4:
					continue
				var y0 := float(b[0]) * sc
				var y1 := float(b[1]) * sc
				var x0 := float(b[2]) * sc
				var x1 := float(b[3]) * sc
				var lx := -x1 if facing_left else x0
				var rx := -x0 if facing_left else x1
				out.append(Rect2(px + lx, py + y0, maxf(2.0, rx - lx), maxf(2.0, y1 - y0)))
			if not out.is_empty():
				return out
	out.append(get_fighter_body_rect(node, char_id, sc))
	return out


func silhouette_contains_point(node: Node2D, char_id: String, scale_val: float, world_pos: Vector2, pad_px: float = 0.0) -> bool:
	var rects := get_fighter_silhouette_rects(node, char_id, scale_val)
	for r in rects:
		if r.grow(pad_px).has_point(world_pos):
			return true
	return false


func silhouette_intersects_rect(node: Node2D, char_id: String, scale_val: float, q_rect: Rect2) -> bool:
	var rects := get_fighter_silhouette_rects(node, char_id, scale_val)
	for r in rects:
		if r.intersects(q_rect):
			return true
	return false


func compute_silhouette_edge_gap(node_a: Node2D, cid_a: String, sc_a: float, node_b: Node2D, cid_b: String, sc_b: float) -> float:
	var rects_a := get_fighter_silhouette_rects(node_a, cid_a, sc_a)
	var rects_b := get_fighter_silhouette_rects(node_b, cid_b, sc_b)
	if rects_a.is_empty() or rects_b.is_empty():
		return 99999.0
	var best := 99999.0
	for ra in rects_a:
		for rb in rects_b:
			var d := UtilityAIControllerScript.compute_edge_distance(ra, rb)
			if d < best:
				best = d
				if best <= 0.0:
					return 0.0
	return best


func compute_nearest_silhouette_point(node: Node2D, char_id: String, scale_val: float, from_pos: Vector2) -> Vector2:
	var rects := get_fighter_silhouette_rects(node, char_id, scale_val)
	if rects.is_empty():
		return get_fighter_core_world_pos(node, char_id, scale_val)
	var best_pt := get_fighter_core_world_pos(node, char_id, scale_val)
	var best_d2 := 999999999.0
	for r in rects:
		var cx := clampf(from_pos.x, r.position.x, r.end.x)
		var cy := clampf(from_pos.y, r.position.y, r.end.y)
		var pt := Vector2(cx, cy)
		var d2 := pt.distance_squared_to(from_pos)
		if d2 < best_d2:
			best_d2 = d2
			best_pt = pt
	return best_pt


func _get_walk_speed_px_per_s(entry: Dictionary, scale_override: float = -1.0) -> float:
	if _is_stationary_entry(entry):
		return 0.0
	var sc := scale_override if scale_override > 0.0 else char_scale
	var rc: Dictionary = entry.get("render_contract", {})
	var loc: Dictionary = rc.get("locomotion", {})
	if loc.has("speed_px_per_second") and float(loc.get("speed_px_per_second", 0.0)) > 0.0:
		return float(loc.get("speed_px_per_second", 135.0)) * sc
	var patrol: Variant = loc.get("patrol", {})
	if patrol is Dictionary and patrol.has("speed_px_per_second"):
		return float(patrol.get("speed_px_per_second", 135.0)) * sc
	return 270.0 * (sc / 2.0)


func step_flight_vertical(fly_dir_y: float, delta: float) -> float:
	if player_node == null:
		return fly_default_y
	var prev_y := player_node.position.y
	var max_y := _ground_y_at(player_node.position.x)
	var next_y := clampf(
		prev_y + fly_dir_y * fly_vertical_speed_px_per_s * (char_scale / 2.0) * delta,
		fly_min_y,
		max_y
	)
	if not terrain_platforms.is_empty():
		var p_sdims := _get_fighter_solid_collision_dims(active_character_id, char_scale)
		if next_y < prev_y:
			var up_f := TerrainGeometryScript.resolve_solid_platforms_vertical_up(terrain_platforms, player_node.position.x, prev_y, next_y, p_sdims.x, p_sdims.y)
			next_y = float(up_f["foot_y"])
		elif next_y > prev_y:
			var dn_f := TerrainGeometryScript.resolve_solid_platforms_vertical_down(terrain_platforms, player_node.position.x, prev_y, next_y, p_sdims.x)
			next_y = float(dn_f["foot_y"])
		player_node.position.x = TerrainGeometryScript.clear_solid_polygon_overlap_x(
			terrain_platforms, player_node.position.x, next_y, p_sdims.x, p_sdims.y, walkable_min_x, walkable_max_x
		)
	player_node.position.y = next_y
	player_vy = 0.0
	return player_node.position.y


func _flush_player_queued_action() -> void:
	if player_node == null:
		return
	if not _is_fighter_turning(player_node) and not _is_player_action_playing() and player_node.has_meta(&"_arena_queued_action"):
		var queued_action := String(player_node.get_meta(&"_arena_queued_action"))
		player_node.remove_meta(&"_arena_queued_action")
		if field_mode_enabled and field_manager != null and field_manager.active:
			if queued_action == "power_up":
				field_manager.request_player_power_up()
				return
			elif queued_action == "attack_heavy":
				field_manager.request_player_heavy_action()
				return
		_request_player_action(queued_action)


func _step_player_drum_midclip() -> void:
	if player_node == null or active_character_id != "drum" or _player_drum_teleport_relocated:
		return
	var spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr != null and spr.is_playing() and spr.animation == &"teleport" and spr.frame >= 2:
		var move_dir := -1.0 if player_node.scale.x < 0.0 else 1.0
		_move_player_horizontal(move_dir * 120.0 * char_scale, false)
		_player_drum_teleport_relocated = true


func _reconcile_chilopoda_terrain(node: Node2D, char_id: String, min_b: float, max_b: float, sc: float = -1.0) -> void:
	if node == null or char_id != "chilopoda":
		return
	var spr := node.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr != null and spr.is_playing() and spr.animation == &"attack_light":
		var orig: Variant = node.get("action_origin_global")
		var origin_x: float = orig.x if orig is Vector2 else node.position.x
		var use_sc := sc if sc > 0.0 else char_scale
		var resolved_x := _resolve_terrain_horizontal_move(origin_x, node.position.x, _ground_y_at(origin_x), false, min_b, max_b, _get_fighter_half_width_px(char_id, use_sc))
		node.position.x = resolved_x
		node.position.y = _ground_y_at(resolved_x)


func _step_budokai_spectator_walk(delta: float, move_dir: int, analog_vec: Vector2) -> void:
	if player_node == null or budokai_tournament == null:
		return
	var min_x := float(budokai_tournament.get("spectator_balcony_min_x"))
	var max_x := float(budokai_tournament.get("spectator_balcony_max_x"))
	var floor_y := float(budokai_tournament.get("spectator_floor_y"))
	var spec_sc := float(budokai_tournament.get("spectator_scale"))
	if spec_sc <= 0.1:
		spec_sc = 0.56
	var dir := clampi(move_dir, -1, 1)
	if dir == 0 and absf(analog_vec.x) > 0.18:
		dir = -1 if analog_vec.x < 0.0 else 1
	player_vy = 0.0
	_flight_vel = Vector2.ZERO
	if _is_hero_songoku(player_node):
		player_node.set("flight_state", "ground")
		player_node.set("hover_timer_s", 0.0)
	if dir != 0:
		player_facing_left = (dir < 0)
	var prev_x := player_node.position.x
	var walk_speed := 155.0
	var next_x := clampf(prev_x + float(dir) * walk_speed * delta, min_x, max_x)
	var next_y := float(budokai_tournament.call(&"get_spectator_floor_y_at", next_x)) if budokai_tournament.has_method(&"get_spectator_floor_y_at") else floor_y
	player_node.position = Vector2(next_x, next_y)
	player_node.scale = Vector2(-spec_sc if player_facing_left else spec_sc, spec_sc)
	player_node.z_as_relative = false
	player_node.z_index = -16
	var spr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
	if spr != null and spr.sprite_frames != null:
		spr.position.y = 0.0
		var moved := absf(next_x - prev_x) > 0.05
		var want_clip: StringName = &"walk" if (moved and spr.sprite_frames.has_animation(&"walk")) else &"idle"
		if not spr.sprite_frames.has_animation(want_clip):
			want_clip = StringName(spr.sprite_frames.get_animation_names()[0])
		if spr.animation != want_clip or not spr.is_playing():
			spr.play(want_clip)


func step_player_movement(delta: float, move_dir: int, fly_dir_y: int = 0, jump_req: bool = false, drop_req: bool = false, is_run: bool = false, analog_vec: Vector2 = Vector2.ZERO) -> void:
	if DisplayServer.get_name() == "headless":
		_step_camera_micro_shake(delta)
	if player_node == null or delta <= 0.0:
		return
	_step_player_light_cooldown(delta)
	_flush_player_queued_action()
	if budokai_tournament != null and bool(budokai_tournament.get("is_spectator_mode")):
		_step_budokai_spectator_walk(delta, move_dir, analog_vec)
		return

	var entry := _find_character_entry(active_character_id)
	var is_goku := _is_hero_songoku(player_node)
	var goku_genki_casting := is_goku and bool(player_node.get("genki_casting"))
	if goku_genki_casting:
		player_node.set("flight_state", "hovering")
		player_node.set("hover_timer_s", 3.0)
		player_vy = 0.0
		move_dir = 0
		fly_dir_y = 0
		jump_req = false
		drop_req = false
		analog_vec = Vector2.ZERO
	var goku_recovering := is_goku and float(player_node.get("recover_timer_s")) > 0.0
	if goku_recovering:
		player_node.set("flight_state", "ground")
		player_node.set("hover_timer_s", 0.0)
		player_vy = 0.0
		var rec_gy := get_nearest_support_y_below(player_node.position.x, player_node.position.y)
		if player_node.position.y < rec_gy:
			player_node.position.y = rec_gy
		move_dir = 0
		fly_dir_y = 0
		jump_req = false
		drop_req = false
		analog_vec = Vector2.ZERO
	var goku_air_flight := is_goku and bool(player_node.call(&"is_airborne_flight"))
	var is_flying := _is_flying_entry(entry) or goku_air_flight
	var is_stationary := _is_stationary_entry(entry) or goku_recovering or goku_genki_casting
	var action_playing := _is_player_action_playing()
	var dir := 0 if (is_stationary or action_playing) else clampi(move_dir, -1, 1)
	var eff_fly_dir_y := 0 if action_playing else clampi(fly_dir_y, -1, 1)
	var has_move_inp := (dir != 0) or (eff_fly_dir_y != 0) or (analog_vec.length() > 0.12)
	var sup_pre := get_nearest_support_y_below(player_node.position.x, player_node.position.y)
	var pre_on_ground := player_node.position.y >= sup_pre - 2.5
	var pre_alt_px := maxf(0.0, sup_pre - player_node.position.y)
	var holding_up := (eff_fly_dir_y < 0) or (analog_vec.y < -0.45) or jump_req
	var holding_down := (eff_fly_dir_y > 0) or (analog_vec.y > 0.45) or drop_req
	if is_goku:
		# 360° Analog UP (including diagonal up-left / up-right!) triggers jump on ground in SSJ1!
		if (not goku_air_flight) and pre_on_ground and analog_vec.y < -0.45 and bool(player_node.call(&"can_jump")):
			jump_req = true
		var prev_goku_fstate := str(player_node.get("flight_state"))
		# Pulling straight DOWN during active flying also triggers immediate fast descent!
		var strong_down_cancel := (prev_goku_fstate == "flying") and (not action_playing) and ((analog_vec.y > 0.72 and absf(analog_vec.x) < 0.35) or (drop_req and dir == 0))
		if strong_down_cancel:
			player_node.call(&"trigger_fast_drop_from_flight")
		player_node.call(&"step_hero_timers", delta, has_move_inp, pre_on_ground, holding_up, pre_alt_px, holding_down, action_playing)
		var new_goku_fstate := str(player_node.get("flight_state"))
		if (prev_goku_fstate == "hovering" or prev_goku_fstate == "flying") and new_goku_fstate == "falling" and holding_down:
			# Immediate fast drop without waiting 3s!
			player_vy = maxf(player_vy, 520.0)
		goku_air_flight = bool(player_node.call(&"is_airborne_flight"))
		is_flying = _is_flying_entry(entry) or goku_air_flight
	var fly_input_vec := Vector2.ZERO
	if is_flying and not is_stationary and not action_playing:
		if analog_vec.length() > 0.12:
			fly_input_vec = analog_vec.limit_length(1.0)
			if absf(fly_input_vec.x) > 0.18:
				dir = -1 if fly_input_vec.x < 0.0 else 1
			else:
				dir = 0
		elif dir != 0 or eff_fly_dir_y != 0:
			fly_input_vec = Vector2(float(dir), float(eff_fly_dir_y)).normalized()

	var jumped_now := false
	if not is_flying and not is_stationary:
		_flight_vel = Vector2.ZERO
		var allow_jump := (not is_goku) or bool(player_node.call(&"can_jump"))
		jumped_now = _try_start_player_jump(jump_req and allow_jump, drop_req)

	var prev_px := player_node.position.x
	_step_player_drum_midclip()
	_step_songoku_teleport_midclip()

	var sideways_locked := _is_sideways_locked(entry)
	var walk_speed := _get_walk_speed_px_per_s(entry)
	var goku_combat_rel_dir := 0
	var goku_locked_facing := false
	var goku_combat_move_active := false
	var goku_cm_frame := 2
	var goku_cm_hop_y := 0.0
	if is_goku:
		var g_fstate := str(player_node.get("flight_state"))
		if g_fstate == "flying":
			walk_speed = float(player_node.call(&"get_flight_speed_px_s")) if player_node.has_method(&"get_flight_speed_px_s") else 400.0
		elif bool(player_node.get("is_ssj")) and bool(player_node.call(&"is_in_combat")):
			# In Combat mode (`combat_move`), face nearby targeted enemy so:
			# - Pulling analog AWAY >= 0.55 -> #0 continuous back dash (400 px/s, no aura, no hop)
			# - Pushing analog TOWARD >= 0.55 -> #3 continuous forward dash (500 px/s, no aura, no hop)
			# - Pulling analog near center (0.08..0.55) or releasing to center -> #1 (back) / #2 (fwd) brake cushion!
			if (not is_flying) and (not action_playing):
				if field_manager != null and field_manager.has_method(&"get_pointed_or_nearest_enemy_pos"):
					var tinfo: Dictionary = field_manager.call(&"get_pointed_or_nearest_enemy_pos")
					if bool(tinfo.get("valid", false)):
						var tpos: Vector2 = tinfo.get("pos", player_node.position)
						if absf(tpos.x - player_node.position.x) <= 520.0:
							var face_left_t := tpos.x < player_node.position.x
							player_facing_left = face_left_t
							player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)
							goku_locked_facing = true
				var face_sign := -1 if player_facing_left else 1
				var goku_analog_mag_x := 0.0
				var goku_eff_dir := dir
				if analog_vec.length() > 0.08:
					goku_analog_mag_x = absf(analog_vec.x)
					if goku_eff_dir == 0 and goku_analog_mag_x >= 0.08:
						goku_eff_dir = -1 if analog_vec.x < 0.0 else 1
				elif dir != 0:
					goku_analog_mag_x = 1.0
				goku_combat_rel_dir = goku_eff_dir * face_sign if goku_eff_dir != 0 else 0
				if pre_on_ground and (not jumped_now) and g_fstate == "ground":
					goku_cm_frame = int(player_node.call(&"step_combat_move_frame", delta, goku_combat_rel_dir, goku_analog_mag_x))
					var cm_braking := bool(player_node.call(&"is_combat_move_braking"))
					if goku_eff_dir != 0 or cm_braking:
						goku_combat_move_active = true
						walk_speed = float(player_node.call(&"get_combat_move_speed_px_s"))
						goku_cm_hop_y = float(player_node.call(&"get_combat_move_hop_height_px"))
						if dir == 0 and goku_eff_dir != 0:
							dir = goku_eff_dir
						elif dir == 0 and cm_braking:
							dir = int(player_node.call(&"get_combat_move_brake_rel_dir")) * face_sign
					else:
						walk_speed = 400.0
				else:
					player_node.call(&"reset_combat_move")
					walk_speed = 400.0
			else:
				player_node.call(&"reset_combat_move")
				walk_speed = 400.0
		else:
			player_node.call(&"reset_combat_move")
			walk_speed = 200.0
	var base_speed := (walk_speed * 1.6 if is_run else walk_speed) * get_water_speed_multiplier(player_node.position.x, player_node.position.y) * get_environment_speed_multiplier()
	_player_turn_boost_s = maxf(0.0, _player_turn_boost_s - delta)
	var turning_now := _is_fighter_turning(player_node)

	if not sideways_locked and not turning_now and not action_playing and not goku_locked_facing and dir != 0:
		var want_left := dir < 0
		if want_left != player_facing_left:
			if _has_turn_clip(entry) and player_node.has_method(&"set_facing_left"):
				var resume_name := "run" if is_run else ("fly" if (is_flying and _has_clip_name(player_node, &"fly")) else "walk")
				player_node.set_meta("_arena_turn_resume_clip", resume_name)
				var turn_clip_name := str(entry.get("render_contract", {}).get("turning", {}).get("clip", "turn"))
				var prev_dir_val := -1 if player_facing_left else 1
				if bool(player_node.call(&"set_facing_left", want_left)) and _is_fighter_turning(player_node):
					_player_turn_prev_dir = prev_dir_val
					_player_turn_elapsed_s = 0.0
					_player_turn_duration_s = _get_clip_duration_s(player_node, turn_clip_name)
					turning_now = true
			if not turning_now:
				player_facing_left = want_left
				player_node.scale = Vector2(-char_scale if player_facing_left else char_scale, char_scale)
				_player_turn_boost_s = 0.26

	if turning_now:
		if active_character_id != "chilopoda" and _player_turn_duration_s > 0.0:
			_player_turn_elapsed_s += delta
			var tgt_left_v: Variant = player_node.get("_turn_target_left")
			var tgt_dir := -1 if (bool(tgt_left_v) if tgt_left_v != null else (dir < 0)) else 1
			var mom := _turn_momentum_factor(_player_turn_elapsed_s, _player_turn_duration_s, _player_turn_prev_dir, tgt_dir)
			_move_player_horizontal(base_speed * mom * delta, is_flying)
	else:
		player_facing_left = player_node.scale.x < 0.0
		var p_boost := _get_turn_speed_multiplier(entry) if _player_turn_boost_s > 0.0 else 1.0
		if is_flying:
			var target_fvel := fly_input_vec * (base_speed * p_boost)
			_flight_vel = _flight_vel.lerp(target_fvel, minf(1.0, delta * 12.0))
			if _flight_vel.length() < 2.0 and fly_input_vec == Vector2.ZERO:
				_flight_vel = Vector2.ZERO
			_move_player_horizontal(_flight_vel.x * delta, true)
		else:
			_move_player_horizontal(float(dir) * base_speed * p_boost * delta, is_flying)

	_reconcile_chilopoda_terrain(player_node, active_character_id, walkable_min_x, walkable_max_x)

	if is_flying:
		var max_fly_y := _ground_y_at(player_node.position.x)
		if is_goku and str(player_node.get("flight_state")) == "hovering":
			# Hold altitude cleanly during 3s hover window (`fly_prep`)
			pass
		else:
			var prev_fly_y := player_node.position.y
			var raw_fly_y := clampf(prev_fly_y + _flight_vel.y * delta, fly_min_y, max_fly_y)
			var hit_solid_floor := false
			if not terrain_platforms.is_empty():
				var p_fdims := _get_fighter_solid_collision_dims(active_character_id, char_scale)
				if raw_fly_y < prev_fly_y:
					var up_res := TerrainGeometryScript.resolve_solid_platforms_vertical_up(
						terrain_platforms, player_node.position.x, prev_fly_y, raw_fly_y, p_fdims.x, p_fdims.y
					)
					raw_fly_y = float(up_res["foot_y"])
					if bool(up_res["hit_ceiling"]) and _flight_vel.y < 0.0:
						_flight_vel.y = 0.0
				elif raw_fly_y > prev_fly_y:
					var dn_res := TerrainGeometryScript.resolve_solid_platforms_vertical_down(
						terrain_platforms, player_node.position.x, prev_fly_y, raw_fly_y, p_fdims.x
					)
					raw_fly_y = float(dn_res["foot_y"])
					if bool(dn_res["hit_floor"]):
						hit_solid_floor = true
						if _flight_vel.y > 0.0:
							_flight_vel.y = 0.0
				player_node.position.x = TerrainGeometryScript.clear_solid_polygon_overlap_x(
					terrain_platforms, player_node.position.x, raw_fly_y, p_fdims.x, p_fdims.y, walkable_min_x, walkable_max_x
				)
			player_node.position.y = raw_fly_y
			var touched_floor := (player_node.position.y >= max_fly_y - 1.5) or hit_solid_floor
			if is_goku and touched_floor and (_flight_vel.y > 15.0 or eff_fly_dir_y > 0 or holding_down or hit_solid_floor):
				player_node.set("flight_state", "ground")
				player_node.set("hover_timer_s", 0.0)
				is_flying = false
				player_node.position.x = TerrainGeometryScript.clear_descending_cliff_x(
					_get_terrain_step_specs(), player_node.position.x, player_node.position.y, walkable_min_x, walkable_max_x
				)
		player_vy = 0.0
	elif is_stationary:
		player_vy = 0.0
	else:
		var vres := _integrate_player_vertical(delta, jumped_now)
		if is_goku and bool(vres.get("landed", false)):
			player_node.set("jump_land_hold_s", 0.09)

	var sup_now := get_nearest_support_y_below(player_node.position.x, player_node.position.y)
	_update_map_transition_header()
	var prev_map_before_touch := current_map_id
	_step_portal_character_touch(dir, (eff_fly_dir_y < 0) or (analog_vec.y < -0.55))
	if current_map_id != prev_map_before_touch or player_node == null or not is_instance_valid(player_node):
		return
	if not is_flying and not is_stationary and player_node.position.y >= sup_now - 2.0 and dir != 0 and not turning_now:
		_step_dust_accum_px += absf(player_node.position.x - prev_px)
		if _step_dust_accum_px >= 96.0:
			_step_dust_accum_px = 0.0
			_spawn_ground_dust(player_node.position.x, sup_now, 0.72)
	elif dir == 0:
		_step_dust_accum_px = 64.0

	var p_wade_sink_px := get_water_wade_sink_px(player_node.position.x, player_node.position.y) if (not is_flying) else 0.0
	var p_wade_off_local := roundf(p_wade_sink_px / maxf(0.1, char_scale))
	if not turning_now:
		var spr := player_node.get_node_or_null("Sprite")
		if spr is AnimatedSprite2D and action_playing:
			(spr as AnimatedSprite2D).position.y = p_wade_off_local
		if spr is AnimatedSprite2D and not action_playing:
			var aspr := spr as AnimatedSprite2D
			var target_clip := &"idle"
			var moving_fly := is_flying and fly_input_vec.length() > 0.12
			if is_goku:
				var g_moving := (dir != 0 or eff_fly_dir_y != 0 or moving_fly or goku_combat_move_active)
				var g_airborne := (not is_flying) and (player_node.position.y < sup_now - 3.0)
				target_clip = player_node.call(&"resolve_locomotion_clip", g_moving, g_airborne)
				if target_clip == &"jump" and aspr.sprite_frames != null and aspr.sprite_frames.has_animation(&"jump"):
					aspr.position.y = p_wade_off_local
					var jframe: int = int(player_node.call(&"resolve_jump_pose_frame", player_vy, not g_airborne))
					if aspr.animation != &"jump":
						aspr.animation = &"jump"
					aspr.pause()
					aspr.frame = clampi(jframe, 0, maxi(0, aspr.sprite_frames.get_frame_count(&"jump") - 1))
					return
				elif target_clip == &"combat_move" and aspr.sprite_frames != null and aspr.sprite_frames.has_animation(&"combat_move"):
					# Exact Owner v10 combat_move continuous dash + analog brake (NO aura):
					# #0 = back dash (400 px/s) / #3 = fwd dash (500 px/s) with low dynamic hover (~10 +/- 2.5px) + front/rear wind streaks!
					# #1 = back brake / #2 = fwd brake drop smoothly to floor (0px).
					aspr.position.y = -roundf((goku_cm_hop_y - p_wade_sink_px) / maxf(0.1, char_scale))
					if bool(player_node.call(&"consume_combat_move_just_landed")):
						_spawn_ground_dust(player_node.position.x, sup_now, 0.58)
					if aspr.animation != &"combat_move":
						aspr.animation = &"combat_move"
					aspr.pause()
					aspr.frame = clampi(goku_cm_frame, 0, maxi(0, aspr.sprite_frames.get_frame_count(&"combat_move") - 1))
					return
				else:
					aspr.position.y = p_wade_off_local
			elif not is_flying and player_node.position.y < sup_now - 3.0 and aspr.sprite_frames != null and aspr.sprite_frames.has_animation(&"jump"):
				aspr.position.y = 0.0
				target_clip = &"jump"
			elif (dir != 0 or eff_fly_dir_y != 0 or moving_fly) and aspr.sprite_frames != null:
				aspr.position.y = p_wade_off_local
				if is_run and aspr.sprite_frames.has_animation(&"run"):
					target_clip = &"run"
				elif aspr.sprite_frames.has_animation(&"walk"):
					target_clip = &"walk"
				elif aspr.sprite_frames.has_animation(&"fly"):
					target_clip = &"fly"
			else:
				aspr.position.y = p_wade_off_local
			if aspr.animation != target_clip or not aspr.is_playing():
				_play_locomotion_preserving_phase(aspr, target_clip, _should_preserve_idle_walk_phase(entry))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	_step_camera_micro_shake(delta)
	if _map_transition_cooldown_s > 0.0:
		_map_transition_cooldown_s = maxf(0.0, _map_transition_cooldown_s - delta)
	_portal_anim_time_s += maxf(0.0, delta)
	if _portal_click_flash_s > 0.0:
		_portal_click_flash_s = maxf(0.0, _portal_click_flash_s - maxf(0.0, delta))
	if _world_portal_layer != null and is_instance_valid(_world_portal_layer) and _world_portal_layer.visible:
		_world_portal_layer.queue_redraw()

	if _wish_notice_timer_s > 0.0:
		_wish_notice_timer_s = maxf(0.0, _wish_notice_timer_s - delta)
		if _wish_notice_timer_s == 0.0 and wish_notice_label != null:
			wish_notice_label.visible = false
	if _combat_banner_timer_s > 0.0:
		_combat_banner_timer_s = maxf(0.0, _combat_banner_timer_s - delta)
		if combat_banner_label != null and is_instance_valid(combat_banner_label):
			if _combat_banner_timer_s <= 0.0:
				combat_banner_label.visible = false
			else:
				# Crisp 2-phase pop-in (frame 0..1 scale 1.12 -> 1.0, holds vivid red, then instant hide!)
				combat_banner_label.scale = Vector2(1.0, 1.0)
	if shenron_summon != null and shenron_summon.is_casting():
		player_vy = 0.0
		return

	var t_down := Input.is_key_pressed(KEY_T)
	var tab_down := Input.is_key_pressed(KEY_TAB)
	var v_down := Input.is_key_pressed(KEY_V)
	var f_down := Input.is_key_pressed(KEY_F)
	var k1_down := Input.is_key_pressed(KEY_1)
	var k2_down := Input.is_key_pressed(KEY_2)
	var k3_down := Input.is_key_pressed(KEY_3)
	var k4_down := Input.is_key_pressed(KEY_4) or Input.is_key_pressed(KEY_Q)
	var k5_down := Input.is_key_pressed(KEY_5) or Input.is_key_pressed(KEY_E)
	var t_just := t_down and not _t_key_was_down
	var tab_just := tab_down and not _tab_key_was_down
	var v_just := v_down and not _v_key_was_down
	var f_just := f_down and not _f_key_was_down
	var k1_just := k1_down and not _k1_was_down
	var k2_just := k2_down and not _k2_was_down
	var k3_just := k3_down and not _k3_was_down
	var k4_just := k4_down and not _k4_was_down
	var k5_just := k5_down and not _k5_was_down
	_t_key_was_down = t_down
	_tab_key_was_down = tab_down
	_v_key_was_down = v_down
	_f_key_was_down = f_down
	_k1_was_down = k1_down
	_k2_was_down = k2_down
	_k3_was_down = k3_down
	_k4_was_down = k4_down
	_k5_was_down = k5_down
	var enter_down := Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)
	var enter_just := enter_down and not _enter_key_was_down
	_enter_key_was_down = enter_down
	var modal_blocking := is_any_blocking_modal_open()
	if (not modal_blocking) and enter_just and _map_transition_cooldown_s <= 0.0 and not _active_transition_side.is_empty() and not _active_transition_side.begins_with("entrance:") and not bool(_active_transition_spec.get("click_only", false)):
		if trigger_active_map_transition():
			return

	if _peaceful_notice_cooldown_s > 0.0:
		_peaceful_notice_cooldown_s = maxf(0.0, _peaceful_notice_cooldown_s - delta)
	if player_node == null:
		if field_mode_enabled and field_manager != null and field_manager.active:
			field_manager.step(delta)
			_update_follow_camera(delta)
			_step_ground_dust(delta)
			step_interactive_water(delta)
			step_ambient_traffic(delta)
			step_ambient_crowd(delta)
			step_ambient_smoke(delta)
			step_ambient_rain(delta)
			step_ambient_electric(delta)
			step_ambient_fire(delta)
			step_ambient_lightning(delta)
			step_ambient_sandstorm(delta)
			step_ambient_ocean(delta)
			step_ambient_fog_wave(delta)
			step_ambient_wind_debris(delta)
			step_floating_debris(delta)
			step_foreground_props(delta)
			_update_parallax_scroll()
			_update_hud()
			queue_redraw()
		return

	var field_dead: bool = field_mode_enabled and field_manager != null and bool(field_manager.active) and bool(field_manager.player_dead)
	if not field_dead:
		if modal_blocking:
			# While a blocking overlay modal is open, ignore gameplay hotkeys & manual movement while keeping world/auto ticks alive.
			if hero_auto_battle_enabled and field_mode_enabled and field_manager != null and field_manager.active:
				field_manager.step_hero_auto_battle(delta)
			elif not (field_mode_enabled and field_manager != null and field_manager.active and bool(field_manager.auto_approach_active)):
				step_player_movement(delta, 0, 0, false, false, false, Vector2.ZERO)
		else:
			if tab_just and field_mode_enabled and field_manager != null and field_manager.active:
				field_manager.cycle_target_pointer()
				_sync_field_pad_state()
			var is_tap_kb := player_node != null and player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion"))
			if v_just:
				_on_touch_action("bukadai" if is_tap_kb else "transform_ssj")
			if f_just:
				_on_touch_action("fly_toggle")
			if t_just:
				_on_touch_action("teleport")
			if k1_just:
				_on_touch_action("barrier")
			if k2_just:
				_on_touch_action("energy_recover")
			if k3_just:
				_on_touch_action("kentaima" if is_tap_kb else "flurry_kick")
			if k4_just:
				_on_touch_action("mahasenko" if is_tap_kb else "atomic_blast")
			if k5_just:
				_on_touch_action("antamina" if is_tap_kb else "kamehameha")
			for action_name in [&"attack_light", &"attack_heavy", &"power_up"]:
				if Input.is_action_just_pressed(action_name):
					var aname := String(action_name)
					if current_map_peaceful_zone:
						if aname == "attack_light" and field_mode_enabled and field_manager != null and field_manager.active:
							field_manager.refresh_pointer_valid()
							if field_manager.pointer_kind == "item" or field_manager.pointer_kind == "npc":
								field_manager.request_player_primary_action()
								continue
						_notify_peaceful_zone_blocked()
						continue
					if aname != "attack_light" and field_manager != null:
						field_manager.cancel_auto_approach()
					if field_mode_enabled and field_manager != null and field_manager.active:
						if aname == "attack_light":
							field_manager.request_player_primary_action()
						elif aname == "attack_heavy":
							field_manager.request_player_heavy_action()
						elif aname == "power_up":
							field_manager.request_player_power_up()
						else:
							_request_player_action(aname)
					else:
						_request_player_action(aname)

			var dir := 0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or Input.is_action_pressed(&"move_right"):
				dir += 1
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or Input.is_action_pressed(&"move_left"):
				dir -= 1
			if mobile_pad != null and is_instance_valid(mobile_pad) and mobile_pad.analog_dir_x != 0:
				dir = clampi(mobile_pad.analog_dir_x, -1, 1)
			var is_run := Input.is_key_pressed(KEY_SHIFT)

			var fly_dir_y := 0
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_action_pressed(&"move_up"):
				fly_dir_y -= 1
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_action_pressed(&"move_down"):
				fly_dir_y += 1
			if mobile_pad != null and is_instance_valid(mobile_pad) and (_is_flying_entry(_find_character_entry_ro(active_character_id)) or (_is_hero_songoku(player_node) and bool(player_node.call(&"is_airborne_flight")))) and mobile_pad.analog_dir_y != 0:
				fly_dir_y = clampi(mobile_pad.analog_dir_y, -1, 1)

			var jump_req := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP) or Input.is_action_pressed(&"jump")
			var pad_vec: Vector2 = mobile_pad.analog_vector if (mobile_pad != null and is_instance_valid(mobile_pad)) else Vector2.ZERO
			var mobile_plat_drop := (not terrain_platforms.is_empty()) and pad_vec.y > 0.68 and absf(pad_vec.x) < 0.42
			var drop_req := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_action_pressed(&"move_down") or mobile_plat_drop
			var has_manual_move := dir != 0 or fly_dir_y != 0 or jump_req or drop_req or pad_vec.length() > 0.12
			if has_manual_move:
				if _spawn_pipe_climb_active:
					_cancel_spawn_pipe_climb_fx()
				if hero_auto_battle_enabled:
					set_hero_auto_battle(false)
				if field_manager != null:
					field_manager.cancel_auto_approach()
			if hero_auto_battle_enabled and field_mode_enabled and field_manager != null and field_manager.active:
				field_manager.step_hero_auto_battle(delta)
			elif not (field_mode_enabled and field_manager != null and field_manager.active and bool(field_manager.auto_approach_active)):
				step_player_movement(delta, dir, fly_dir_y, jump_req, drop_req, is_run, pad_vec)
	else:
		# KO'd player MUST settle to the ground via gravity instead of freezing in mid-air or keeping combat_move hover!
		var dspr := player_node.get_node_or_null("Sprite") as AnimatedSprite2D
		if dspr != null:
			dspr.position.y = 0.0
		var dead_sup_y := get_nearest_support_y_below(player_node.position.x, player_node.position.y)
		if player_node.position.y < dead_sup_y - 0.5:
			_integrate_player_vertical(delta, false)
		else:
			player_node.position.y = dead_sup_y
			player_vy = 0.0

	if field_mode_enabled and field_manager != null and field_manager.active:
		field_manager.step(delta)
		_sync_field_pad_state()
	elif utility_ai_enabled:
		step_utility_ai(delta)

	_update_follow_camera(delta)
	_update_map_transition_header()

	if alpha_session_active:
		step_alpha_network(delta, 0)

	_step_spawn_pipe_climb_fx(delta)
	_step_ground_dust(delta)
	step_interactive_water(delta)
	step_ambient_traffic(delta)
	step_ambient_crowd(delta)
	step_ambient_smoke(delta)
	step_ambient_rain(delta)
	step_ambient_electric(delta)
	step_ambient_fire(delta)
	step_ambient_lightning(delta)
	step_ambient_sandstorm(delta)
	step_ambient_ocean(delta)
	step_ambient_fog_wave(delta)
	step_ambient_wind_debris(delta)
	step_floating_debris(delta)
	step_budokai_tournament(delta)
	step_foreground_props(delta)
	_update_parallax_scroll()
	_update_hud()
	queue_redraw()


func _is_ruler_ui_hit(screen_pos: Vector2) -> bool:
	if ruler_button != null and is_instance_valid(ruler_button) and ruler_button.get_global_rect().has_point(screen_pos):
		return true
	if ruler_modal != null and is_instance_valid(ruler_modal) and ruler_modal.is_screen_point_inside(screen_pos):
		return true
	return false


func _input(event: InputEvent) -> void:
	if not ruler_pick_mode:
		return
	var is_press := false
	var is_release := false
	var is_drag := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		pos = mb.position
		is_press = mb.pressed
		is_release = not mb.pressed
	elif event is InputEventMouseMotion:
		if not _ruler_dragging:
			return
		pos = (event as InputEventMouseMotion).position
		is_drag = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.index != 0:
			return
		pos = st.position
		is_press = st.pressed
		is_release = not st.pressed
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index != 0 or not _ruler_dragging:
			return
		pos = sd.position
		is_drag = true
	else:
		return

	if is_press:
		if _is_ruler_ui_hit(pos):
			return
		var wp := screen_to_world_pos(pos)
		var snapped := Vector2(roundf(wp.x), roundf(wp.y))
		_ruler_dragging = true
		_ruler_drag_start_screen = pos
		if _ruler_awaiting_b and ruler_has_a:
			ruler_point_b = snapped
			ruler_has_b = true
		else:
			ruler_point_a = snapped
			ruler_has_a = true
			ruler_point_b = snapped
			ruler_has_b = false
		_sync_ruler_ui()
		get_viewport().set_input_as_handled()
	elif is_drag and _ruler_dragging:
		var wp := screen_to_world_pos(pos)
		ruler_point_b = Vector2(roundf(wp.x), roundf(wp.y))
		ruler_has_b = true
		_sync_ruler_ui()
		get_viewport().set_input_as_handled()
	elif is_release and _ruler_dragging:
		var wp := screen_to_world_pos(pos)
		var snapped := Vector2(roundf(wp.x), roundf(wp.y))
		var moved_px := pos.distance_to(_ruler_drag_start_screen)
		_ruler_dragging = false
		if moved_px >= 8.0:
			ruler_point_b = snapped
			ruler_has_b = true
			_ruler_awaiting_b = false
		elif _ruler_awaiting_b:
			ruler_point_b = snapped
			ruler_has_b = true
			_ruler_awaiting_b = false
		else:
			ruler_point_a = snapped
			ruler_has_a = true
			ruler_has_b = false
			_ruler_awaiting_b = true
		_sync_ruler_ui()
		get_viewport().set_input_as_handled()


func _is_point_over_hud_controls(screen_pos: Vector2) -> bool:
	if _is_ruler_ui_hit(screen_pos):
		return true
	if is_main_menu_open() or is_debug_modal_open() or is_world_map_modal_open():
		return true
	if budokai_tournament != null and bool(budokai_tournament.is_hud_point_hit(screen_pos)):
		return true
	if mobile_pad != null and is_instance_valid(mobile_pad) and bool(mobile_pad.call("is_screen_point_over_pad", screen_pos)):
		return true
	for ctrl in [open_menu_button, map_transition_header, logout_button, zone_selector, hero_selector, summon_button, wish_panel, item_toggle_button, item_drop_test_button, item_pickup_button, infinite_mana_button, toggle_hero_button, pad_settings_button, toggle_ui_button, immortal_button, boss_selector, boss_spawn_button, pk_toggle_button, map_switch_button, map_selector, hero_avatar_panel]:
		if ctrl != null and is_instance_valid(ctrl) and (ctrl as Control).visible:
			if (ctrl as Control).get_global_rect().has_point(screen_pos):
				return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not ruler_pick_mode:
		var tap_pos := Vector2.ZERO
		var is_tap := false
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_last_touch_tap_msec = Time.get_ticks_msec()
				tap_pos = st.position
				is_tap = true
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				if Time.get_ticks_msec() - _last_touch_tap_msec < 60:
					return
				tap_pos = mb.position
				is_tap = true
		if is_tap:
			if _is_point_over_hud_controls(tap_pos):
				return
			var wp := screen_to_world_pos(tap_pos)
			if try_click_portal_header_at_world_pos(wp):
				get_viewport().set_input_as_handled()
				return
			if budokai_tournament != null and budokai_tournament.has_method(&"try_click_registration_npc_at_world_pos") and bool(budokai_tournament.call(&"try_click_registration_npc_at_world_pos", wp)):
				get_viewport().set_input_as_handled()
				return
			if field_mode_enabled and field_manager != null and field_manager.active:
				var picked: Dictionary = field_manager.select_target_at_world_pos(wp)
				if bool(picked.get("selected", false)):
					_sync_field_pad_state()
					get_viewport().set_input_as_handled()
			return
	if not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_ESCAPE and ruler_modal != null and is_instance_valid(ruler_modal) and ruler_modal.visible:
		set_ruler_modal_visible(false)
		get_viewport().set_input_as_handled()
		return
	if kev.keycode == KEY_ESCAPE and mobile_pad != null and is_instance_valid(mobile_pad):
		var sp_esc: Variant = mobile_pad.get("_settings_panel")
		if sp_esc is Control and is_instance_valid(sp_esc) and (sp_esc as Control).visible:
			(sp_esc as Control).visible = false
			get_viewport().set_input_as_handled()
			return
	if kev.keycode == KEY_ESCAPE and is_debug_modal_open():
		close_debug_modal()
		get_viewport().set_input_as_handled()
		return
	if kev.keycode == KEY_ESCAPE and is_world_map_modal_open():
		close_world_map_modal()
		get_viewport().set_input_as_handled()
		return
	if kev.keycode == KEY_ESCAPE and is_main_menu_open():
		close_main_menu()
		get_viewport().set_input_as_handled()
		return
	if kev.keycode == KEY_ESCAPE and budokai_tournament != null:
		if bool(budokai_tournament.call(&"is_registration_modal_open")):
			budokai_tournament.call(&"close_registration_modal")
			get_viewport().set_input_as_handled()
			return
		if bool(budokai_tournament.call(&"is_bracket_modal_open")):
			budokai_tournament.call(&"close_bracket_modal")
			get_viewport().set_input_as_handled()
			return
	if field_mode_enabled:
		return
	if kev.keycode == KEY_1:
		set_character_scale(1.0)
	elif kev.keycode == KEY_2:
		set_character_scale(2.0)
	elif kev.keycode == KEY_3:
		set_character_scale(3.0)
	elif kev.keycode == KEY_MINUS or kev.keycode == KEY_BRACKETLEFT:
		set_character_scale(char_scale - 0.05)
	elif kev.keycode == KEY_EQUAL or kev.keycode == KEY_BRACKETRIGHT:
		set_character_scale(char_scale + 0.05)
	elif kev.keycode == KEY_G:
		show_grid_overlay = not show_grid_overlay
		queue_redraw()
	elif kev.keycode == KEY_Q or (kev.keycode == KEY_TAB and not field_mode_enabled):
		if not roster_characters.is_empty():
			_char_index = (_char_index + 1) % roster_characters.size()
			var next_id := str(roster_characters[_char_index].get("character_id", ""))
			if not next_id.is_empty():
				select_character(next_id)


func _draw_pixel_contact_shadow(pos_x: float, pos_y: float, body_w: float, scale_val: float, visible_flag: bool) -> void:
	var half_w := clampf(body_w * scale_val * 0.36, 22.0, 88.0) if body_w > 0.0 else 52.0
	var sp := compute_contact_shadow_params(pos_x, pos_y, half_w, visible_flag)
	if not bool(sp["visible"]):
		return
	var hw := float(sp["half_w"])
	var sy := float(sp["support_y"])
	var alpha := float(sp["alpha"])
	var cfg: Dictionary = terrain_config.get("contact_shadow", {})
	var in_water := is_point_in_interactive_water(pos_x, sy, 18.0)
	var outer: Array = cfg.get("water_outer_rgba", [14, 78, 104, 72]) if in_water else cfg.get("outer_rgba", [35, 22, 16, 60])
	var inner: Array = cfg.get("water_inner_rgba", [8, 52, 76, 98]) if in_water else cfg.get("inner_rgba", [24, 14, 10, 85])
	var sec_left := _map_left_x
	var sec_right := _map_right_x
	var on_plat := false
	if not terrain_platforms.is_empty() and sy < _ground_y_at(pos_x) - 1.0:
		for plat in terrain_platforms:
			if plat is Dictionary:
				var span_p := TerrainGeometryScript.get_platform_walk_span(plat as Dictionary)
				var py_p := TerrainGeometryScript.get_platform_top_y_at(plat as Dictionary, pos_x)
				if absf(sy - py_p) <= 2.0 and pos_x >= span_p.x - 6.0 and pos_x <= span_p.y + 6.0:
					sec_left = span_p.x
					sec_right = span_p.y
					on_plat = true
					break
	if not on_plat:
		for sec in _get_terrain_sections():
			var sl := float(sec["left_x"])
			var sr := float(sec["right_x"])
			if pos_x >= sl and pos_x < sr:
				sec_left = sl
				sec_right = sr
				break
	var ox0 := maxf(pos_x - hw, sec_left) if pos_y <= sy + 24.0 else (pos_x - hw)
	var ox1 := minf(pos_x + hw, sec_right) if pos_y <= sy + 24.0 else (pos_x + hw)
	if ox1 > ox0:
		draw_rect(Rect2(ox0, sy - 4.0, ox1 - ox0, 8.0), Color8(int(outer[0]), int(outer[1]), int(outer[2]), int(round(float(outer[3]) * alpha))))
	var ix0 := maxf(pos_x - hw * 0.68, sec_left) if pos_y <= sy + 24.0 else (pos_x - hw * 0.68)
	var ix1 := minf(pos_x + hw * 0.68, sec_right) if pos_y <= sy + 24.0 else (pos_x + hw * 0.68)
	if ix1 > ix0:
		draw_rect(Rect2(ix0, sy - 6.0, ix1 - ix0, 10.0), Color8(int(inner[0]), int(inner[1]), int(inner[2]), int(round(float(inner[3]) * alpha))))


func _draw_ruler_overlay() -> void:
	var font := ThemeDB.fallback_font
	if ruler_grid_enabled:
		var start_x := int(_map_left_x)
		var end_x := int(_map_right_x)
		for wx in range(start_x, end_x + 1, 100):
			var fx := float(wx)
			var major := (wx % 200 == 0)
			var gy := _ground_y_at(fx)
			draw_line(Vector2(fx, gy - (16.0 if major else 8.0)), Vector2(fx, gy + (12.0 if major else 6.0)), Color(0.22, 0.74, 0.97, 0.75 if major else 0.45), 1.5 if major else 1.0)
			if major and font != null:
				draw_string(font, Vector2(fx + 3.0, gy + 24.0), "%d" % wx, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.72, 0.92, 1.0, 0.9))
		for edge_x in _get_terrain_step_edges():
			draw_line(Vector2(edge_x, _map_top_y), Vector2(edge_x, _map_bottom_y), Color(0.98, 0.45, 0.09, 0.7), 2.0)
			if font != null:
				draw_string(font, Vector2(edge_x + 6.0, _ground_y_at(edge_x - 1.0) - 24.0), "STEP %d" % int(round(edge_x)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.78, 0.45, 0.95))
	if ruler_has_a:
		draw_line(ruler_point_a - Vector2(14.0, 0.0), ruler_point_a + Vector2(14.0, 0.0), Color(0.13, 0.83, 0.93, 0.95), 2.5)
		draw_line(ruler_point_a - Vector2(0.0, 14.0), ruler_point_a + Vector2(0.0, 14.0), Color(0.13, 0.83, 0.93, 0.95), 2.5)
		if font != null:
			draw_string(font, ruler_point_a + Vector2(8.0, -10.0), "A(%d,%d)" % [int(round(ruler_point_a.x)), int(round(ruler_point_a.y))], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.56, 0.95, 1.0, 1.0))
	if ruler_has_a and ruler_has_b:
		draw_line(ruler_point_b - Vector2(14.0, 0.0), ruler_point_b + Vector2(14.0, 0.0), Color(0.98, 0.80, 0.08, 0.95), 2.5)
		draw_line(ruler_point_b - Vector2(0.0, 14.0), ruler_point_b + Vector2(0.0, 14.0), Color(0.98, 0.80, 0.08, 0.95), 2.5)
		var corner := Vector2(ruler_point_b.x, ruler_point_a.y)
		draw_line(ruler_point_a, corner, Color(0.22, 0.74, 0.97, 0.7), 2.0)
		draw_line(corner, ruler_point_b, Color(0.98, 0.80, 0.08, 0.7), 2.0)
		draw_line(ruler_point_a, ruler_point_b, Color(0.35, 0.95, 0.62, 0.95), 3.0)
		if font != null:
			draw_string(font, ruler_point_b + Vector2(8.0, -10.0), "B(%d,%d)" % [int(round(ruler_point_b.x)), int(round(ruler_point_b.y))], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.92, 0.45, 1.0))
			var mid := (ruler_point_a + ruler_point_b) * 0.5
			var dx := absf(ruler_point_b.x - ruler_point_a.x)
			var dy := absf(ruler_point_b.y - ruler_point_a.y)
			var dist := ruler_point_a.distance_to(ruler_point_b)
			var txt := "dX=%.0fpx | dY=%.0fpx | D=%.1fpx" % [dx, dy, dist]
			draw_rect(Rect2(mid.x - 115.0, mid.y - 28.0, 230.0, 22.0), Color(0.04, 0.07, 0.14, 0.86))
			draw_string(font, Vector2(mid.x - 108.0, mid.y - 12.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.55, 0.98, 0.72, 1.0))


func _draw() -> void:
	# Dynamic Pixel Contact Shadows on exact surface below each fighter/item (zero ellipse)
	var is_budokai_spectator := budokai_tournament != null and bool(budokai_tournament.get("is_spectator_mode"))
	if player_node != null and not is_budokai_spectator:
		var p_dims := _get_body_dims(_find_character_entry_ro(active_character_id))
		var p_shadow_y := player_node.position.y
		var p_cm_hover := 0.0
		if _is_hero_songoku(player_node) and player_node.has_method(&"get_combat_move_hop_height_px"):
			p_cm_hover = float(player_node.call(&"get_combat_move_hop_height_px"))
			p_shadow_y -= p_cm_hover
		_draw_pixel_contact_shadow(player_node.position.x, p_shadow_y, float(p_dims.x), char_scale, _is_fighter_surface_visible(player_node, active_character_id))
		if _is_hero_songoku(player_node) and player_node.has_method(&"is_combat_move_dashing") and bool(player_node.call(&"is_combat_move_dashing")):
			var face_s := -1 if player_facing_left else 1
			var dash_world_dir := int(player_node.call(&"get_combat_move_dash_rel_dir")) * face_s
			var dash_t := float(player_node.call(&"get_combat_move_dash_time_s"))
			OverheadBarsDraw.draw_dash_wind_streaks(self, Vector2(player_node.position.x, player_node.position.y - p_cm_hover), float(p_dims.y) * char_scale, dash_world_dir, dash_t)
	if dummy_node != null:
		var e_dims := _get_body_dims(_find_character_entry_ro(enemy_character_id))
		_draw_pixel_contact_shadow(dummy_node.position.x, dummy_node.position.y, float(e_dims.x), enemy_scale, _is_fighter_surface_visible(dummy_node, enemy_character_id))
	var vis_x_bounds := get_visible_world_x_bounds(260.0)
	if field_mode_enabled and field_manager != null and field_manager.active:
		for slot in field_manager._get_combat_slots():
			if bool(slot.get("alive", false)):
				var mnode := slot.get("node") as Node2D
				if mnode != null and is_instance_valid(mnode):
					if mnode.position.x < vis_x_bounds.x or mnode.position.x > vis_x_bounds.y:
						continue
					var cid := str(slot.get("character_id", ""))
					var m_dims := _get_body_dims(_find_character_entry_ro(cid))
					_draw_pixel_contact_shadow(mnode.position.x, mnode.position.y, float(m_dims.x), float(slot.get("scale_val", 2.0)), _is_fighter_surface_visible(mnode, cid))
	if item_drop_enabled:
		for item_n in _dropped_item_nodes:
			if is_instance_valid(item_n) and item_n.visible:
				if item_n.position.x >= vis_x_bounds.x and item_n.position.x <= vis_x_bounds.y:
					_draw_pixel_contact_shadow(item_n.position.x, item_n.position.y, 28.0, item_n.scale.x, true)

	var fm_active: bool = field_mode_enabled and field_manager != null and field_manager.active
	if _field_ambient_flash_node != null and is_instance_valid(_field_ambient_flash_node):
		var show_flash: bool = fm_active and bool(field_manager.call(&"has_active_ambient_flash"))
		if _field_ambient_flash_node.visible != show_flash:
			_field_ambient_flash_node.visible = show_flash
		if show_flash:
			_field_ambient_flash_node.queue_redraw()
	if _field_back_overlay_node != null and is_instance_valid(_field_back_overlay_node):
		var show_back: bool = fm_active and bool(field_manager.call(&"has_active_back_overlays"))
		if _field_back_overlay_node.visible != show_back:
			_field_back_overlay_node.visible = show_back
		if show_back:
			_field_back_overlay_node.queue_redraw()
	if _field_overlay_node != null and is_instance_valid(_field_overlay_node):
		if _field_overlay_node.visible != fm_active:
			_field_overlay_node.visible = fm_active
		if fm_active:
			_field_overlay_node.queue_redraw()

	_draw_ruler_overlay()

	if not show_grid_overlay:
		return
	for plat in terrain_platforms:
		if plat is Dictionary:
			var pd := plat as Dictionary
			if TerrainGeometryScript.has_solid_polygon(pd) and not bool(pd.get("one_way", true)):
				var spoly := TerrainGeometryScript.get_solid_polygon(pd)
				if spoly.size() >= 3:
					draw_colored_polygon(spoly, Color(0.22, 0.90, 0.55, 0.24))
					var pn := spoly.size()
					for pi in range(pn):
						var va := spoly[pi]
						var vb := spoly[(pi + 1) % pn]
						var edx := vb.x - va.x
						var edy := vb.y - va.y
						if edx > 0.01 and absf(edy) / edx <= TerrainGeometryScript.MAX_SOLID_POLY_WALK_SLOPE:
							draw_line(va, vb, Color(0.98, 0.92, 0.25, 0.95), 3.0)
						elif edx < -0.01:
							draw_line(va, vb, Color(0.98, 0.32, 0.28, 0.90), 2.5)
						else:
							draw_line(va, vb, Color(0.22, 0.95, 0.55, 0.92), 2.5)
				continue
			var span_g := TerrainGeometryScript.get_platform_walk_span(pd)
			var yl := float(pd.get("y_left", pd.get("y", ground_y)))
			var yr := float(pd.get("y_right", pd.get("y", yl)))
			if not bool(pd.get("one_way", true)):
				var th := TerrainGeometryScript.get_platform_thickness(pd)
				var poly := PackedVector2Array([
					Vector2(span_g.x, yl),
					Vector2(span_g.y, yr),
					Vector2(span_g.y, yr + th),
					Vector2(span_g.x, yl + th),
				])
				draw_colored_polygon(poly, Color(0.22, 0.90, 0.55, 0.22))
				draw_line(Vector2(span_g.x, yl), Vector2(span_g.y, yr), Color(0.98, 0.92, 0.25, 0.92), 2.5)
				draw_line(Vector2(span_g.x, yl + th), Vector2(span_g.y, yr + th), Color(0.98, 0.32, 0.28, 0.90), 2.0)
				draw_line(Vector2(span_g.x, yl), Vector2(span_g.x, yl + th), Color(0.22, 0.90, 0.55, 0.85), 2.0)
				draw_line(Vector2(span_g.y, yr), Vector2(span_g.y, yr + th), Color(0.22, 0.90, 0.55, 0.85), 2.0)
			else:
				draw_line(Vector2(span_g.x, yl), Vector2(span_g.y, yr), Color(0.22, 0.90, 0.55, 0.72), 2.0)
	if utility_ai_enabled:
		var zy := ground_y + 12.0
		draw_line(Vector2(ai_controller.zone_min_x, zy), Vector2(ai_controller.zone_max_x, zy), Color(0.96, 0.62, 0.04, 0.90), 3.0)
		draw_line(Vector2(ai_controller.zone_min_x, zy - 16.0), Vector2(ai_controller.zone_min_x, zy + 8.0), Color(0.96, 0.62, 0.04, 0.90), 2.0)
		draw_line(Vector2(ai_controller.zone_max_x, zy - 16.0), Vector2(ai_controller.zone_max_x, zy + 8.0), Color(0.96, 0.62, 0.04, 0.90), 2.0)


func _update_hud(force: bool = false) -> void:
	if hud_label == null:
		return
	if hud_ui_hidden and not force:
		if ruler_modal_visible and ruler_modal != null and is_instance_valid(ruler_modal):
			ruler_modal.update_metrics(get_ruler_metrics())
		return
	var alive_cnt := 0
	var boss_alive := false
	if field_mode_enabled and field_manager != null and field_manager.active:
		for s in field_manager.slots:
			if bool(s.get("alive", false)):
				alive_cnt += 1
		var bslot_chk: Dictionary = field_manager.boss_slot
		boss_alive = not bslot_chk.is_empty() and bool(bslot_chk.get("alive", false))
	var struct_hash: int = (
		(1 if field_mode_enabled else 0)
		^ hash(active_character_id)
		^ hash(char_scale)
		^ (alive_cnt * 31)
		^ (256 if boss_alive else 0)
		^ (512 if (field_manager != null and field_manager.player_spawned) else 0)
		^ (1024 if (field_manager != null and field_manager.player_dead) else 0)
		^ (2048 if (field_manager != null and field_manager.player_immortal) else 0)
		^ (collected_bag_balls.size() * 4099)
		^ (8192 if utility_ai_enabled else 0)
	)
	if player_node != null and _is_hero_songoku(player_node):
		struct_hash ^= (16384 if bool(player_node.get("is_ssj")) else 0) ^ hash(str(player_node.get("flight_state")))
	_hud_tick_div = (_hud_tick_div + 1) % 6
	if not force and struct_hash == _last_hud_struct_hash and _hud_tick_div != 0:
		if ruler_modal_visible and ruler_modal != null and is_instance_valid(ruler_modal):
			ruler_modal.update_metrics(get_ruler_metrics())
		return
	_last_hud_struct_hash = struct_hash
	var entry := _find_character_entry_ro(active_character_id)
	var dims := _get_body_dims(entry)
	var scaled_w := int(round(float(dims.x) * char_scale))
	var scaled_h := int(round(float(dims.y) * char_scale))
	var pct_h := (float(scaled_h) / float(viewport_height) * 100.0) if viewport_height > 0 else 0.0
	var spd := int(round(_get_walk_speed_px_per_s(entry)))
	var px := int(round(player_node.position.x)) if player_node != null else int(player_spawn_x)
	var py := int(round(player_node.position.y)) if player_node != null else int(ground_y)
	var ai_txt := ""
	if utility_ai_enabled:
		var edge_d := int(round(float(ai_last_decision.get("edge_dist", -1.0))))
		ai_txt = " | AI[%s]: %s gap=%dpx chain=%d/%d zone=[%d..%d]" % [
			enemy_character_id,
			str(ai_controller.last_reason),
			edge_d,
			ai_controller.light_chain_count,
			ai_controller.light_hits_before_heavy,
			int(round(ai_controller.zone_min_x)),
			int(round(ai_controller.zone_max_x)),
		]
	var vis := _get_visible_logic_size()
	if field_mode_enabled and field_manager != null and field_manager.active:
		var hero_txt := "Ẩn (bấm Hiện Tướng)"
		if field_manager.player_spawned and player_node != null:
			var is_tapion_hero := player_node.has_method(&"is_hero_tapion") and bool(player_node.call(&"is_hero_tapion"))
			var h_name := "Tapion" if is_tapion_hero else ("Son Goku" if _is_hero_songoku(player_node) else active_character_id.capitalize())
			if field_manager.player_dead:
				hero_txt = "%s KO (%.1fs)" % [h_name, field_manager.player_respawn_timer_s]
			else:
				var imm_tag := " [BẤT TỬ]" if field_manager.player_immortal else ""
				var extra_goku := ""
				if _is_hero_songoku(player_node):
					var f_tag := "HERO" if is_tapion_hero else ("SSJ1" if bool(player_node.get("is_ssj")) else "BASE")
					var combo_total := 10 if is_tapion_hero else 7
					var fl_st := str(player_node.get("flight_state"))
					var fl_tag := " | BAY:%s" % fl_st.to_upper() if fl_st != "ground" else ""
					var ki_v := int(floor(float(player_node.get("ki"))))
					var ki_m := int(round(float(player_node.get("max_ki"))))
					extra_goku = " [%s · Đòn %d/%d · TL %d/100 · KI %d/%d%s]" % [f_tag, (int(player_node.get("combo_step")) % combo_total) + 1, combo_total, int(floor(float(player_node.get("stamina")))), ki_v, ki_m, fl_tag]
				hero_txt = "%s%s %d/%d HP%s (%d,%d)" % [h_name, extra_goku, int(round(field_manager.player_hp)), int(round(field_manager.player_max_hp)), imm_tag, px, py]
		var boss_txt := ""
		var bslot: Dictionary = field_manager.boss_slot
		if not bslot.is_empty() and bool(bslot.get("alive", false)):
			boss_txt = " | Boss Drum: %d/%d HP" % [int(round(float(bslot.get("hp", 0.0)))), int(round(float(bslot.get("max_hp", 5000.0))))]
		elif field_manager.boss_has_spawned_once:
			boss_txt = " | Boss hồi: %.0fs" % field_manager.boss_respawn_timer_s
		elif field_manager.player_spawned:
			boss_txt = " | Boss: %.0fs" % field_manager.boss_spawn_timer_s
		else:
			boss_txt = " | Boss: Chờ Tướng (5')"
		var map_disp := str(stage_config.get("display_name", current_map_id))
		var monsters_on := bool(stage_config.get("monsters_enabled", current_map_id != "cell_arena"))
		if not monsters_on:
			boss_txt = ""
		hud_label.text = "%s | %dx%d | FPS %d/60 | Quái: %d/%d | %s%s | Ngọc: %d" % [
			map_disp, int(round(vis.x)), int(round(vis.y)), Engine.get_frames_per_second(), alive_cnt, field_manager.slots.size(), hero_txt, boss_txt, collected_bag_balls.size()
		]
	else:
		hud_label.text = "%dx%d | %s | %.2fx Nearest (%dx%dpx, %.1f%% 1080p) | FPS: %d/60 | Speed: %d px/s | Pos: (%d, %d) | [1/2/3/-/+] Scale%s" % [
			int(round(vis.x)), int(round(vis.y)), active_character_id, char_scale, scaled_w, scaled_h, pct_h, Engine.get_frames_per_second(), spd, px, py, ai_txt
		]
	if ruler_modal_visible and ruler_modal != null and is_instance_valid(ruler_modal):
		ruler_modal.update_metrics(get_ruler_metrics())


func set_item_drop_preview(enabled: bool, ball_number: int = 0, item_scale: float = 1.0) -> void:
	item_drop_enabled = enabled
	item_drop_ball = clampi(ball_number, 0, 7)
	item_drop_scale = clampf(item_scale, 0.5, 4.0)
	_sync_item_toggle_button()
	_refresh_dropped_items()


func toggle_dropped_items_visible() -> bool:
	item_drop_enabled = not item_drop_enabled
	if _item_drop_layer != null and is_instance_valid(_item_drop_layer):
		_item_drop_layer.visible = item_drop_enabled
	if item_drop_enabled and _dropped_item_nodes.is_empty():
		_refresh_dropped_items()
	_sync_item_toggle_button()
	return item_drop_enabled


func _sync_item_toggle_button() -> void:
	if item_toggle_button != null:
		item_toggle_button.text = "Ẩn Ngọc" if item_drop_enabled else "Hiện Ngọc"


func _ensure_item_drop_layer() -> Node2D:
	if _item_drop_layer == null or not is_instance_valid(_item_drop_layer):
		_item_drop_layer = Node2D.new()
		_item_drop_layer.name = "ItemDropsLayer"
		_item_drop_layer.z_index = 45
		_item_drop_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_item_drop_layer)
	else:
		_item_drop_layer.z_index = 45
	_item_drop_layer.visible = item_drop_enabled
	return _item_drop_layer


func _clear_dropped_items() -> void:
	for node in _dropped_item_nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_dropped_item_nodes.clear()


func _refresh_dropped_items() -> void:
	_clear_dropped_items()
	if not item_drop_enabled:
		if _item_drop_layer != null and is_instance_valid(_item_drop_layer):
			_item_drop_layer.visible = false
		return
	var layer := _ensure_item_drop_layer()
	var center_x := float(viewport_width) * 0.5
	if item_drop_ball == 0:
		var step_x := roundf(44.0 * maxf(1.0, item_drop_scale))
		var start_x := center_x - 3.0 * step_x
		for i in range(7):
			var item := DragonBallItemScene.instantiate() as Node2D
			item.set("display_mode", "map")
			item.set("ball_number", i + 1)
			var ix := start_x + float(i) * step_x
			item.position = Vector2(ix, get_item_support_y(ix, -999999.0))
			item.scale = Vector2(item_drop_scale, item_drop_scale)
			if item.has_signal("collected"):
				item.connect("collected", _on_dropped_item_collected)
			layer.add_child(item)
			_dropped_item_nodes.append(item)
	else:
		var item := DragonBallItemScene.instantiate() as Node2D
		item.set("display_mode", "map")
		item.set("ball_number", item_drop_ball)
		item.position = Vector2(center_x, get_item_support_y(center_x, -999999.0))
		item.scale = Vector2(item_drop_scale, item_drop_scale)
		if item.has_signal("collected"):
			item.connect("collected", _on_dropped_item_collected)
		layer.add_child(item)
		_dropped_item_nodes.append(item)


func trigger_monster_death_drop(ball_num: int = 0) -> Node2D:
	item_drop_enabled = true
	_sync_item_toggle_button()
	var layer := _ensure_item_drop_layer()
	var n := clampi(ball_num, 1, 7) if ball_num > 0 else _next_monster_drop_ball
	if ball_num <= 0:
		_next_monster_drop_ball = (_next_monster_drop_ball % 7) + 1
	if dummy_node != null:
		_play_fighter_clip(dummy_node, "ko")
	var spawn_pos := dummy_node.position if dummy_node != null else Vector2(dummy_spawn_x, get_item_support_y(dummy_spawn_x, -999999.0))
	var drop_ref_y := spawn_pos.y - 24.0
	var drop_floor_y := get_item_support_y(spawn_pos.x, drop_ref_y)
	var px := player_node.position.x if player_node != null else player_spawn_x
	var roll_dir := -1.0 if px <= spawn_pos.x else 1.0
	var item := DragonBallItemScene.instantiate() as Node2D
	item.set("ball_number", n)
	item.set("ground_y_resolver", func(rx: float) -> float: return get_item_support_y(rx, drop_ref_y))
	if item.has_signal("collected"):
		item.connect("collected", _on_dropped_item_collected)
	layer.add_child(item)
	item.call("start_drop_from", spawn_pos, drop_floor_y, roll_dir, item_drop_scale)
	_dropped_item_nodes.append(item)
	return item


func pickup_dropped_items() -> int:
	if player_node == null:
		return 0
	var p_entry := _find_character_entry(active_character_id)
	var dims := _get_body_dims(p_entry)
	var center_off_y := -maxf(28.0, float(dims.y) * char_scale * 0.5)
	var started := 0
	for node in _dropped_item_nodes:
		if is_instance_valid(node) and node.has_method("start_collect"):
			if bool(node.call("start_collect", player_node, center_off_y, player_node.position + Vector2(0.0, center_off_y))):
				started += 1
	return started


func step_dropped_items(delta: float) -> void:
	for node in _dropped_item_nodes:
		if is_instance_valid(node) and node.has_method("step_lifecycle"):
			node.call("step_lifecycle", delta)


func _on_dropped_item_collected(ball_num: int) -> void:
	if not collected_bag_balls.has(ball_num):
		collected_bag_balls.append(ball_num)


func get_item_drop_metrics() -> Dictionary:
	var nodes_info: Array = []
	for node in _dropped_item_nodes:
		if is_instance_valid(node) and node.has_method("get_item_metrics"):
			var info: Dictionary = node.call("get_item_metrics")
			info["position"] = [node.position.x, node.position.y]
			info["scale"] = [node.scale.x, node.scale.y]
			nodes_info.append(info)
	return {
		"enabled": item_drop_enabled,
		"ball_number": item_drop_ball,
		"item_scale": item_drop_scale,
		"count": nodes_info.size(),
		"collected_bag_balls": collected_bag_balls.duplicate(),
		"items": nodes_info,
	}


func get_stage_metrics() -> Dictionary:
	return {
		"viewport_width": viewport_width,
		"viewport_height": viewport_height,
		"stretch_mode": str(ProjectSettings.get_setting("display/window/stretch/mode", "canvas_items")),
		"stretch_aspect": str(ProjectSettings.get_setting("display/window/stretch/aspect", "expand")),
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility")),
		"display_layout": display_layout_info.duplicate(true),
		"map_id": current_map_id,
		"fixed_single_view": _fixed_single_view_map,
		"foreground_pillars_z_index": (_foreground_pillars.z_index if (_foreground_pillars != null and is_instance_valid(_foreground_pillars) and _foreground_pillars.visible) else -1),
		"ground_y": ground_y,
		"terrain_loaded": not terrain_config.is_empty(),
		"platforms_count": terrain_platforms.size(),
		"active_dust_fx_count": _active_dust_fx.size(),
		"fly_min_y": fly_min_y,
		"fly_default_y": fly_default_y,
		"walkable_min_x": walkable_min_x,
		"walkable_max_x": walkable_max_x,
		"player_spawn_x": player_spawn_x,
		"dummy_spawn_x": dummy_spawn_x,
		"char_scale": char_scale,
		"enemy_scale": enemy_scale,
		"active_character_id": active_character_id,
		"enemy_character_id": enemy_character_id,
		"player_position": [player_node.position.x, player_node.position.y] if player_node != null else [0.0, 0.0],
		"dummy_position": [dummy_node.position.x, dummy_node.position.y] if dummy_node != null else [0.0, 0.0],
		"utility_ai": {
			"enabled": utility_ai_enabled,
			"enemy_character_id": enemy_character_id,
			"zone_min_x": ai_controller.zone_min_x,
			"zone_max_x": ai_controller.zone_max_x,
			"light_chain_count": ai_controller.light_chain_count,
			"cooldown_remaining": ai_controller.cooldown_remaining,
			"last_intent": ai_controller.last_intent,
			"last_reason": ai_controller.last_reason,
			"last_attack_clip": str(ai_last_decision.get("attack_clip", "")),
			"last_edge_dist": float(ai_last_decision.get("edge_dist", -1.0)),
		},
	}
