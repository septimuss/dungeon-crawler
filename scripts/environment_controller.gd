class_name EnvironmentController
extends Node

## 층의 바이옴(실내 던전 / 야외 숲 등)에 따라 WorldEnvironment(하늘·환경광·안개),
## DirectionalLight3D(태양광), PlayerController/TorchLight(횃불)를 자동 전환한다.

@export var game_state: GameState
@export var dungeon_builder: DungeonBuilder
@export var world_environment: WorldEnvironment
@export var directional_light: DirectionalLight3D
@export var torch_light: OmniLight3D

var current_biome_id: String = ""
var current_floor_id: int = -1


func _ready() -> void:
	if game_state != null and not game_state.floor_changed.is_connected(_on_floor_changed):
		game_state.floor_changed.connect(_on_floor_changed)

	if dungeon_builder != null and not dungeon_builder.floor_built.is_connected(_on_floor_built):
		dungeon_builder.floor_built.connect(_on_floor_built)

	var initial_floor: int = game_state.current_floor if game_state != null else MapData.START_FLOOR
	apply_floor(initial_floor)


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
	env.fog_sky_affect = float(biome.get("fog_sky_affect", 0.25 if is_outdoor else 1.0))


func _apply_sun_light(biome: Dictionary) -> void:
	if directional_light == null:
		return

	var sun_enabled: bool = bool(biome.get("sun_enabled", false))
	directional_light.visible = sun_enabled
	if sun_enabled:
		directional_light.light_color = biome.get("sun_color", Color(1.0, 0.94, 0.80, 1.0))
		directional_light.light_energy = float(biome.get("sun_energy", 1.35))
		directional_light.shadow_enabled = bool(biome.get("sun_shadow_enabled", true))
		directional_light.rotation_degrees = biome.get("sun_rotation_degrees", Vector3(-42.0, -32.0, 0.0))


func _apply_torch_light(biome: Dictionary, is_outdoor: bool) -> void:
	if torch_light == null:
		return

	var torch_enabled: bool = bool(biome.get("torch_enabled", not is_outdoor))
	torch_light.visible = torch_enabled
	if torch_enabled:
		torch_light.light_energy = float(biome.get("torch_energy", 1.8))
