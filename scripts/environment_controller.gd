class_name EnvironmentController
extends Node

## 층의 바이옴(실내 던전 / 야외 숲 등)에 따라 WorldEnvironment(하늘·환경광·안개·HDR Glow),
## DirectionalLight3D(태양광), PlayerController/TorchLight(횃불)를 자동 전환한다.
## 전투 2D 무대 진입 시에는 단일 WorldEnvironment를 BG_CANVAS 모드로 전환해 VFX 레이어만 HDR Glow가 적용되도록 관리하며,
## 전투 종료/탐험 복귀 시 3D 바이옴(BG_SKY / BG_COLOR)을 원복한다.

const COMBAT_VFX_GLOW_MAX_LAYER: int = 2
const DEFAULT_GLOW_HDR_THRESHOLD: float = 1.05
const DEFAULT_GLOW_INTENSITY: float = 0.8
const DEFAULT_GLOW_BLOOM: float = 0.20

@export var game_state: GameState
@export var dungeon_builder: DungeonBuilder
@export var combat_manager: CombatManager
@export var world_environment: WorldEnvironment
@export var directional_light: DirectionalLight3D
@export var torch_light: OmniLight3D
@export var main_camera: Camera3D

var current_biome_id: String = ""
var current_floor_id: int = -1
var _combat_canvas_glow_active: bool = false
var _saved_camera_cull_mask: int = -1
var _default_sun_shadow_max_distance: float = -1.0


func _ready() -> void:
	if combat_manager == null:
		combat_manager = get_node_or_null("../CombatManager") as CombatManager
	if main_camera == null:
		main_camera = get_node_or_null("../PlayerController/Camera3D") as Camera3D

	if game_state != null:
		if not game_state.floor_changed.is_connected(_on_floor_changed):
			game_state.floor_changed.connect(_on_floor_changed)
		if not game_state.mode_changed.is_connected(_on_mode_changed):
			game_state.mode_changed.connect(_on_mode_changed)

	if dungeon_builder != null and not dungeon_builder.floor_built.is_connected(_on_floor_built):
		dungeon_builder.floor_built.connect(_on_floor_built)

	if combat_manager != null:
		if not combat_manager.combat_started.is_connected(_on_combat_started):
			combat_manager.combat_started.connect(_on_combat_started)
		if not combat_manager.combat_ended.is_connected(_on_combat_ended):
			combat_manager.combat_ended.connect(_on_combat_ended)

	var initial_floor: int = game_state.current_floor if game_state != null else MapData.START_FLOOR
	apply_floor(initial_floor)


func is_combat_canvas_glow_active() -> bool:
	return _combat_canvas_glow_active


func set_combat_canvas_glow_active(active: bool) -> void:
	if _combat_canvas_glow_active == active:
		return
	_combat_canvas_glow_active = active
	_sync_combat_camera_cull_mask()
	if not current_biome_id.is_empty():
		apply_biome(current_biome_id)
	else:
		var floor_id: int = current_floor_id if current_floor_id >= 0 else MapData.START_FLOOR
		apply_floor(floor_id)


func _sync_combat_camera_cull_mask() -> void:
	var cam: Camera3D = main_camera
	if cam == null and is_inside_tree():
		cam = get_viewport().get_camera_3d()
	if cam == null:
		return

	if _combat_canvas_glow_active:
		if _saved_camera_cull_mask < 0:
			_saved_camera_cull_mask = cam.cull_mask
		# 2D 전투 무대가 BG_CANVAS 배경으로 그려지는 동안 3D 메시가 위를 덮지 않도록 컬링 마스크를 임시 비활성화
		cam.cull_mask = 0
	elif _saved_camera_cull_mask >= 0:
		cam.cull_mask = _saved_camera_cull_mask
		_saved_camera_cull_mask = -1


func _on_mode_changed(new_mode: GameState.Mode) -> void:
	if new_mode != GameState.Mode.COMBAT and _combat_canvas_glow_active:
		set_combat_canvas_glow_active(false)


func _on_combat_started(_enemies: Array) -> void:
	set_combat_canvas_glow_active(true)


func _on_combat_ended(_result: String) -> void:
	set_combat_canvas_glow_active(false)


func _on_floor_changed(new_floor: int) -> void:
	apply_floor(new_floor)


func _on_floor_built(floor_id: int, biome_id: String) -> void:
	current_floor_id = floor_id
	apply_biome(biome_id)


func apply_floor(floor_id: int) -> void:
	current_floor_id = floor_id
	var biome_id: String = MapData.get_floor_biome(floor_id)
	apply_biome(biome_id)


func apply_biome(biome_id: String) -> void:
	var biome: Dictionary = BiomeConfig.get_biome(biome_id)
	var resolved_id: String = String(biome.get("id", BiomeConfig.DEFAULT_BIOME_ID))
	var is_outdoor: bool = bool(biome.get("is_outdoor", false))
	current_biome_id = resolved_id

	_apply_world_environment(biome, is_outdoor)
	_apply_sun_light(biome)
	_apply_torch_light(biome, is_outdoor)


func _apply_world_environment(biome: Dictionary, is_outdoor: bool) -> void:
	if world_environment == null:
		return

	var env: Environment = world_environment.environment
	if env == null:
		env = Environment.new()
		world_environment.environment = env

	if is_outdoor:
		var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = biome.get("sky_top_color", Color(0.22, 0.54, 0.86, 1.0))
		sky_mat.sky_horizon_color = biome.get("sky_horizon_color", Color(0.68, 0.84, 0.85, 1.0))
		sky_mat.ground_bottom_color = biome.get("ground_bottom_color", Color(0.14, 0.22, 0.14, 1.0))
		sky_mat.ground_horizon_color = biome.get("ground_horizon_color", Color(0.55, 0.68, 0.66, 1.0))
		sky_mat.sky_curve = float(biome.get("sky_curve", 0.18))

		var sky: Sky = Sky.new()
		sky.sky_material = sky_mat
		env.sky = sky
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_color = biome.get("ambient_light_color", Color(0.58, 0.72, 0.64, 1.0))
		env.ambient_light_energy = float(biome.get("ambient_light_energy", 0.55))
		env.ambient_light_sky_contribution = float(biome.get("ambient_sky_contribution", 0.6))
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = biome.get("background_color", Color(0.02, 0.02, 0.03, 1.0))
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = biome.get("ambient_light_color", Color(0.28, 0.30, 0.36, 1.0))
		env.ambient_light_energy = float(biome.get("ambient_light_energy", 0.25))
		env.ambient_light_sky_contribution = float(biome.get("ambient_sky_contribution", 0.0))

	env.fog_enabled = bool(biome.get("fog_enabled", true))
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = biome.get("fog_color", Color(0.03, 0.03, 0.045, 1.0))
	env.fog_light_energy = float(biome.get("fog_light_energy", 1.0))
	env.fog_density = float(biome.get("fog_density", 1.0))
	env.fog_depth_begin = float(biome.get("fog_depth_begin", 3.0))
	env.fog_depth_end = float(biome.get("fog_depth_end", 13.0))
	env.fog_depth_curve = float(biome.get("fog_depth_curve", 1.0))
	env.fog_sky_affect = float(biome.get("fog_sky_affect", 0.25 if is_outdoor else 1.0))

	# 단일 WorldEnvironment SSAO 설정 (Forward+ 벽 굴곡·뿌리·바닥 이음새 입체 음영)
	var ssao_on: bool = bool(biome.get("ssao_enabled", false))
	env.ssao_enabled = ssao_on
	if ssao_on:
		env.ssao_radius = float(biome.get("ssao_radius", 0.85 if is_outdoor else 0.70))
		env.ssao_intensity = float(biome.get("ssao_intensity", 1.6 if is_outdoor else 1.2))
		env.ssao_power = float(biome.get("ssao_power", 1.5 if is_outdoor else 1.4))
		env.ssao_detail = float(biome.get("ssao_detail", 0.4 if is_outdoor else 0.35))
		env.ssao_horizon = float(biome.get("ssao_horizon", 0.06))

	# 단일 WorldEnvironment HDR Glow 설정 (UI 텍스트 번짐 방지 임계값 1.05, background_canvas_max_layer = 2 불변)
	env.glow_enabled = true
	env.glow_hdr_threshold = DEFAULT_GLOW_HDR_THRESHOLD
	env.glow_intensity = DEFAULT_GLOW_INTENSITY
	env.glow_bloom = DEFAULT_GLOW_BLOOM
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.background_canvas_max_layer = COMBAT_VFX_GLOW_MAX_LAYER

	# 2D 전투 무대가 전체 화면을 덮는 동안에만 BG_CANVAS로 전환해 VfxCanvasLayer(layer=2)에 HDR Glow 적용
	if _combat_canvas_glow_active:
		env.background_mode = Environment.BG_CANVAS


func _apply_sun_light(biome: Dictionary) -> void:
	if directional_light == null:
		return

	if _default_sun_shadow_max_distance < 0.0:
		_default_sun_shadow_max_distance = directional_light.directional_shadow_max_distance

	var sun_enabled: bool = bool(biome.get("sun_enabled", false))
	directional_light.visible = sun_enabled
	if sun_enabled:
		var cfg: BiomeConfig = BiomeConfig.from_biome_dict(biome)
		directional_light.light_color = biome.get("sun_color", Color(1.0, 0.941176, 0.811765, 1.0))
		directional_light.light_energy = float(biome.get("sun_energy", 1.45))
		directional_light.shadow_enabled = bool(biome.get("sun_shadow_enabled", true))
		directional_light.shadow_blur = float(biome.get("sun_shadow_blur", 1.4))
		directional_light.rotation_degrees = cfg.sun_rotation_degrees
		if cfg.sun_shadow_max_distance > 0.0:
			directional_light.directional_shadow_max_distance = cfg.sun_shadow_max_distance
		elif _default_sun_shadow_max_distance > 0.0:
			directional_light.directional_shadow_max_distance = _default_sun_shadow_max_distance


func _apply_torch_light(biome: Dictionary, is_outdoor: bool) -> void:
	if torch_light == null:
		return

	var torch_enabled: bool = bool(biome.get("torch_enabled", not is_outdoor))
	torch_light.visible = torch_enabled
	if torch_enabled:
		var raw_torch_col: Variant = biome.get("torch_color", Color(1.0, 0.886275, 0.768627, 1.0))
		torch_light.light_color = raw_torch_col as Color if raw_torch_col is Color else Color(1.0, 0.886275, 0.768627, 1.0)
		torch_light.light_energy = float(biome.get("torch_energy", 0.62))
		torch_light.omni_range = float(biome.get("torch_range", 7.0))
