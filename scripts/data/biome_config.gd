class_name BiomeConfig
extends Resource

## 바이옴별 시각 설정(실내/야외 여부, 텍스처 경로, 폴백 색상, 하늘/안개/조명 파라미터, 모듈형 3D 경계 슬롯) 정의 및 조회.
## 새 바이옴(예: 사막, 폐허 등)은 BIOMES 딕셔너리에 항목을 추가하는 것만으로 확장할 수 있다.

@export var use_modular_edges: bool = false
@export var edge_region_size: int = 5
@export var enable_modular_walls: bool = true
@export var enable_modular_corners: bool = true
@export var enable_modular_trees: bool = false
@export var enable_procedural_tree_fallback: bool = false
@export var enable_procedural_canopy: bool = false
@export var enable_modular_edge_props: bool = true
@export var indoor_ceiling_height: float = 2.2
@export var enable_arched_ceiling: bool = false
@export var arched_ceiling_spring_y: float = 1.90
@export_range(4, 32) var arched_ceiling_segments: int = 16
@export var enable_modular_vault_ribs: bool = false
@export var modular_vault_rib_paths: PackedStringArray = PackedStringArray()
@export_range(1, 8) var vault_rib_stride: int = 2
@export var lantern_lights_enabled: bool = false
@export var lantern_light_color: Color = Color(1.0, 0.580392, 0.188235, 1.0)
@export var lantern_light_energy: float = 1.15
@export var lantern_light_range: float = 3.2
@export_range(1, 8) var lantern_light_stride: int = 2
@export_range(0, 64) var lantern_light_max_count: int = 24
@export var lantern_light_height: float = 1.44
@export var lantern_light_corridor_inset: float = 0.32
@export var lantern_light_entrance_energy: float = 0.0
@export var lantern_light_entrance_range: float = 4.2
@export var fog_depth_curve: float = 1.0
@export var modular_wall_paths: PackedStringArray = PackedStringArray()
@export var modular_grate_wall_path: String = ""
@export var modular_tree_paths: PackedStringArray = PackedStringArray()
@export_range(0, 100) var modular_tree_density_pct: int = 52
@export var modular_tree_min_spacing: float = 1.2
@export var keep_procedural_canopy_with_modular_trees: bool = true
@export var modular_outer_corner_paths: PackedStringArray = PackedStringArray()
@export var modular_canopy_paths: PackedStringArray = PackedStringArray()
@export var modular_canopy_height_offset: float = 2.85
@export_range(1, 16) var modular_canopy_cards_per_tree: int = 8
@export var modular_canopy_scale_multiplier: float = 1.45
@export var modular_canopy_corridor_inward_offset: float = 0.45
@export var modular_bank_foliage_enabled: bool = false
@export_range(0, 100) var modular_bank_foliage_density_pct: int = 65
@export var modular_base_prop_paths: PackedStringArray = PackedStringArray()
@export_range(0, 100) var modular_base_prop_density_pct: int = 38
@export var modular_edge_prop_height_offset: float = 0.0
@export var swamp_floor_color: Color = Color(0.301961, 0.419608, 0.321569, 1.0)
@export_range(0.0, 1.0, 0.01) var swamp_floor_roughness: float = 0.22
@export var water_floor_color: Color = Color(0.121569, 0.619608, 0.619608, 1.0)
@export_range(0.0, 1.0, 0.01) var water_floor_roughness: float = 0.06
@export var water_floor_emission_color: Color = Color(0.086275, 0.478431, 0.509804, 1.0)
@export_range(0.0, 4.0, 0.01) var water_floor_emission_energy: float = 0.35
@export var ssao_enabled: bool = true
@export var ssao_radius: float = 0.85
@export var ssao_intensity: float = 1.6
@export var pbr_floor_base_path: String = ""
@export var pbr_wall_rock_base_path: String = ""
@export var pbr_wall_use_triplanar: bool = true
@export var pbr_ceiling_base_path: String = ""
@export var pbr_trim_base_path: String = ""
@export var pbr_grate_base_path: String = ""
@export var pbr_sand_base_path: String = ""
@export var pbr_tree_bark_base_path: String = ""
@export var pbr_normal_scale: float = 0.80
@export var pbr_wall_rock_scale: float = 1.8
@export var pbr_rock_triplanar_scale: float = 1.8
@export var pbr_rock_triplanar_sharpness: float = 4.0
@export var pbr_bark_uv_scale: Vector2 = Vector2(1.0, 2.2)
@export var sun_rotation_degrees: Vector3 = Vector3(-42.0, -32.0, 0.0)
@export var sun_shadow_max_distance: float = 0.0

const DEFAULT_BIOME_ID: String = "dungeon"

const BIOMES: Dictionary = {
	"dungeon": {
		"id": "dungeon",
		"display_name": "지하 던전",
		"is_outdoor": false,
		"texture_dir": "res://assets/textures",
		"wall_height_scale": 1.0,
		"textures": {
			"floor": ["res://assets/textures/floor.png"],
			"wall": ["res://assets/textures/wall.png"],
			"ceiling": ["res://assets/textures/ceiling.png", "res://assets/textures/floor.png"],
			"door": ["res://assets/textures/door.png"],
		},
		"fallback_colors": {
			"floor": Color(0.22, 0.20, 0.18, 1.0),
			"wall": Color(0.35, 0.37, 0.42, 1.0),
			"ceiling": Color(0.14, 0.14, 0.17, 1.0),
			"door": Color(0.32, 0.22, 0.14, 1.0),
		},
		"background_color": Color(0.11, 0.24, 0.29, 1.0),
		"ambient_light_color": Color(0.274510, 0.431373, 0.521569, 1.0),
		"ambient_light_energy": 0.62,
		"ambient_sky_contribution": 0.0,
		"fog_enabled": true,
		"fog_color": Color(0.176471, 0.388235, 0.458824, 1.0),
		"fog_light_energy": 1.0,
		"fog_density": 1.0,
		"fog_depth_begin": 3.5,
		"fog_depth_end": 15.0,
		"fog_sky_affect": 1.0,
		"sun_enabled": false,
		"sun_color": Color(1.0, 0.95, 0.85, 1.0),
		"sun_energy": 0.0,
		"sun_rotation_degrees": Vector3(-45.0, -30.0, 0.0),
		"sun_shadow_max_distance": 0.0,
		"sun_shadow_enabled": false,
		"torch_enabled": true,
		"torch_color": Color(1.0, 0.886275, 0.768627, 1.0),
		"torch_energy": 0.62,
		"torch_range": 5.5,
		"god_ray_color": Color(1.0, 0.94, 0.72, 0.12),
		"use_modular_edges": true,
		"edge_region_size": 5,
		"enable_modular_walls": true,
		"enable_modular_corners": true,
		"enable_modular_trees": false,
		"enable_procedural_tree_fallback": false,
		"enable_procedural_canopy": false,
		"enable_modular_edge_props": true,
		"indoor_ceiling_height": 2.55,
		"enable_modular_vault_ribs": true,
		"modular_vault_rib_paths": [
			"res://assets/models/dungeon/vault_rib.glb",
		],
		"vault_rib_stride": 2,
		"lantern_lights_enabled": true,
		"lantern_light_color": Color(1.0, 0.580392, 0.188235, 1.0),
		"lantern_light_energy": 1.15,
		"lantern_light_range": 3.2,
		"lantern_light_stride": 2,
		"lantern_light_max_count": 24,
		"modular_wall_paths": [
			"res://assets/models/dungeon/bank_a.glb",
			"res://assets/models/dungeon/bank_b.glb",
			"res://assets/models/dungeon/bank_c.glb",
		],
		"modular_tree_paths": [],
		"modular_tree_density_pct": 52,
		"modular_tree_min_spacing": 1.2,
		"keep_procedural_canopy_with_modular_trees": true,
		"modular_outer_corner_paths": [
			"res://assets/models/dungeon/corner_outer.glb",
		],
		"modular_canopy_paths": [],
		"modular_canopy_height_offset": 2.85,
		"modular_canopy_cards_per_tree": 8,
		"modular_canopy_scale_multiplier": 1.45,
		"modular_canopy_corridor_inward_offset": 0.45,
		"modular_bank_foliage_enabled": false,
		"modular_bank_foliage_density_pct": 65,
		"modular_base_prop_paths": [
			"res://assets/models/dungeon/prop_lantern_a.glb",
		],
		"modular_base_prop_density_pct": 26,
		"modular_edge_prop_height_offset": 1.42,
		"swamp_floor_color": Color(0.301961, 0.419608, 0.321569, 1.0),
		"swamp_floor_roughness": 0.22,
		"water_floor_color": Color(0.121569, 0.619608, 0.619608, 1.0),
		"water_floor_roughness": 0.06,
		"water_floor_emission_color": Color(0.086275, 0.478431, 0.509804, 1.0),
		"water_floor_emission_energy": 0.35,
		"ssao_enabled": true,
		"ssao_radius": 0.72,
		"ssao_intensity": 1.35,
		"ssao_power": 1.4,
		"ssao_detail": 0.35,
		"ssao_horizon": 0.06,
		"pbr_floor_base_path": "res://assets/textures/dungeon/pbr_2k/floor",
		"pbr_wall_rock_base_path": "res://assets/textures/dungeon/pbr_2k/rock",
		"pbr_wall_use_triplanar": false,
		"pbr_ceiling_base_path": "res://assets/textures/dungeon/pbr_2k/ceiling",
		"pbr_trim_base_path": "res://assets/textures/dungeon/pbr_2k/trim",
		"pbr_tree_bark_base_path": "",
		"pbr_normal_scale": 0.80,
		"pbr_wall_rock_scale": 1.4,
		"pbr_rock_triplanar_scale": 1.4,
		"pbr_rock_triplanar_sharpness": 4.0,
		"pbr_bark_uv_scale": Vector2(1.0, 2.2),
	},
	"forest": {
		"id": "forest",
		"display_name": "에메랄드 숲",
		"is_outdoor": true,
		"texture_dir": "res://assets/textures/forest",
		"wall_height_scale": 0.85,
		"textures": {
			"floor": ["res://assets/textures/forest/floor.png"],
			"wall": ["res://assets/textures/forest/wall.png"],
			"trunk": ["res://assets/textures/forest/trunk.png"],
			"foliage": ["res://assets/textures/forest/foliage.png"],
			"door": ["res://assets/textures/forest/door.png"],
		},
		"fallback_colors": {
			"floor": Color(0.24, 0.30, 0.18, 1.0),
			"wall": Color(0.14, 0.24, 0.14, 1.0),
			"trunk": Color(0.28, 0.20, 0.14, 1.0),
			"foliage": Color(0.18, 0.34, 0.16, 1.0),
			"door": Color(0.34, 0.24, 0.15, 1.0),
		},
		"background_color": Color(0.45, 0.68, 0.84, 1.0),
		"sky_top_color": Color(0.22, 0.54, 0.86, 1.0),
		"sky_horizon_color": Color(0.68, 0.84, 0.85, 1.0),
		"ground_bottom_color": Color(0.14, 0.22, 0.14, 1.0),
		"ground_horizon_color": Color(0.55, 0.68, 0.66, 1.0),
		"sky_curve": 0.18,
		"ambient_light_color": Color(0.58, 0.72, 0.64, 1.0),
		"ambient_light_energy": 0.50,
		"ambient_sky_contribution": 0.6,
		"fog_enabled": true,
		"fog_color": Color(0.55, 0.68, 0.66, 1.0),
		"fog_light_energy": 0.9,
		"fog_density": 0.85,
		"fog_depth_begin": 8.0,
		"fog_depth_end": 28.0,
		"fog_sky_affect": 0.2,
		"sun_enabled": true,
		"sun_color": Color(1.0, 0.941176, 0.811765, 1.0),
		"sun_energy": 1.45,
		"sun_rotation_degrees": Vector3(-60.0, -32.0, 0.0),
		"sun_shadow_max_distance": 0.0,
		"sun_shadow_enabled": true,
		"sun_shadow_blur": 1.4,
		"torch_enabled": false,
		"torch_energy": 0.0,
		"god_ray_color": Color(1.0, 0.94, 0.72, 0.12),
		"use_modular_edges": true,
		"edge_region_size": 5,
		"enable_modular_walls": true,
		"enable_modular_corners": true,
		"enable_modular_trees": true,
		"enable_procedural_tree_fallback": true,
		"enable_procedural_canopy": true,
		"enable_modular_edge_props": true,
		"indoor_ceiling_height": 2.2,
		"enable_modular_vault_ribs": false,
		"modular_vault_rib_paths": [],
		"vault_rib_stride": 2,
		"lantern_lights_enabled": false,
		"modular_wall_paths": [
			"res://assets/models/forest/bank_a.glb",
			"res://assets/models/forest/bank_b.glb",
			"res://assets/models/forest/bank_c.glb",
		],
		"modular_tree_paths": [
			"res://assets/models/forest/tree_a.glb",
			"res://assets/models/forest/tree_b.glb",
		],
		"modular_tree_density_pct": 52,
		"modular_tree_min_spacing": 1.2,
		"keep_procedural_canopy_with_modular_trees": true,
		"modular_outer_corner_paths": ["res://assets/models/forest/corner_outer.glb"],
		"modular_canopy_paths": ["res://assets/models/forest/canopy.glb"],
		"modular_canopy_height_offset": 2.85,
		"modular_canopy_cards_per_tree": 8,
		"modular_canopy_scale_multiplier": 1.45,
		"modular_canopy_corridor_inward_offset": 0.45,
		"modular_bank_foliage_enabled": true,
		"modular_bank_foliage_density_pct": 65,
		"modular_base_prop_paths": ["res://assets/models/forest/prop_tuft_a.glb"],
		"modular_base_prop_density_pct": 38,
		"modular_edge_prop_height_offset": 0.0,
		"swamp_floor_color": Color(0.301961, 0.419608, 0.321569, 1.0),
		"swamp_floor_roughness": 0.22,
		"water_floor_color": Color(0.168627, 0.541176, 0.556863, 1.0),
		"water_floor_roughness": 0.12,
		"ssao_enabled": true,
		"ssao_radius": 0.85,
		"ssao_intensity": 1.6,
		"ssao_power": 1.5,
		"ssao_detail": 0.4,
		"ssao_horizon": 0.06,
		"pbr_floor_base_path": "res://assets/textures/forest/pbr_2k/floor",
		"pbr_wall_rock_base_path": "res://assets/textures/forest/pbr_2k/rock",
		"pbr_wall_use_triplanar": true,
		"pbr_ceiling_base_path": "",
		"pbr_trim_base_path": "",
		"pbr_tree_bark_base_path": "res://assets/textures/forest/pbr_2k/bark",
		"pbr_normal_scale": 0.80,
		"pbr_wall_rock_scale": 1.8,
		"pbr_rock_triplanar_scale": 1.8,
		"pbr_rock_triplanar_sharpness": 4.0,
		"pbr_bark_uv_scale": Vector2(1.0, 2.2),
	},
	"dungeon_arena": {
		"id": "dungeon_arena",
		"display_name": "Arena_GPT",
		"is_outdoor": false,
		"texture_dir": "res://assets/textures/dungeon_arena",
		"wall_height_scale": 1.0,
		"textures": {
			"floor": ["res://assets/textures/dungeon_arena/pbr_2k/floor_diff.jpg"],
			"wall": ["res://assets/textures/dungeon_arena/pbr_2k/rock_diff.jpg"],
			"ceiling": ["res://assets/textures/dungeon_arena/pbr_2k/ceiling_diff.jpg"],
			"door": ["res://assets/textures/door.png"],
		},
		"fallback_colors": {
			"floor": Color(0.54, 0.49, 0.45, 1.0),
			"wall": Color(0.52, 0.47, 0.43, 1.0),
			"ceiling": Color(0.39, 0.36, 0.37, 1.0),
			"door": Color(0.32, 0.22, 0.14, 1.0),
		},
		"background_color": Color("#4A485B"),
		"ambient_light_color": Color("#969FC5"),
		"ambient_light_energy": 0.48,
		"ambient_sky_contribution": 0.0,
		"fog_enabled": true,
		"fog_color": Color("#726F89"),
		"fog_light_energy": 0.62,
		"fog_density": 1.0,
		"fog_depth_begin": 3.5,
		"fog_depth_end": 16.0,
		"fog_depth_curve": 1.25,
		"fog_sky_affect": 1.0,
		"sun_enabled": false,
		"sun_energy": 0.0,
		"sun_shadow_enabled": false,
		"torch_enabled": false,
		"torch_energy": 0.0,
		"use_modular_edges": true,
		"edge_region_size": 5,
		"enable_modular_walls": true,
		"enable_modular_corners": true,
		"enable_modular_trees": false,
		"enable_procedural_tree_fallback": false,
		"enable_procedural_canopy": false,
		"enable_modular_edge_props": false,
		"indoor_ceiling_height": 2.56,
		"enable_arched_ceiling": true,
		"arched_ceiling_spring_y": 1.90,
		"arched_ceiling_segments": 16,
		"enable_modular_vault_ribs": true,
		"modular_vault_rib_paths": [
			"res://assets/models/dungeon_arena/vault_rib.glb",
		],
		"vault_rib_stride": 2,
		"lantern_lights_enabled": true,
		"lantern_light_color": Color("#FFAE60"),
		"lantern_light_energy": 2.15,
		"lantern_light_range": 3.8,
		"lantern_light_stride": 2,
		"lantern_light_max_count": 24,
		"lantern_light_height": 1.68,
		"lantern_light_corridor_inset": 0.32,
		"lantern_light_entrance_energy": 2.65,
		"lantern_light_entrance_range": 4.2,
		"modular_wall_paths": [
			"res://assets/models/dungeon_arena/bank_a.glb",
			"res://assets/models/dungeon_arena/bank_b.glb",
			"res://assets/models/dungeon_arena/bank_c.glb",
		],
		"modular_grate_wall_path": "res://assets/models/dungeon_arena/bank_grate.glb",
		"modular_outer_corner_paths": [
			"res://assets/models/dungeon_arena/corner_outer.glb",
		],
		"modular_base_prop_paths": [],
		"ssao_enabled": true,
		"ssao_radius": 0.72,
		"ssao_intensity": 1.35,
		"ssao_power": 1.4,
		"ssao_detail": 0.35,
		"ssao_horizon": 0.06,
		"pbr_floor_base_path": "res://assets/textures/dungeon_arena/pbr_2k/floor",
		"pbr_wall_rock_base_path": "res://assets/textures/dungeon_arena/pbr_2k/rock",
		"pbr_wall_use_triplanar": false,
		"pbr_ceiling_base_path": "res://assets/textures/dungeon_arena/pbr_2k/ceiling",
		"pbr_trim_base_path": "res://assets/textures/dungeon_arena/pbr_2k/trim",
		"pbr_grate_base_path": "res://assets/textures/dungeon_arena/pbr_2k/forged_iron",
		"pbr_sand_base_path": "res://assets/textures/dungeon_arena/pbr_2k/arena_sand",
		"pbr_tree_bark_base_path": "",
		"pbr_normal_scale": 0.80,
		"pbr_wall_rock_scale": 1.0,
	},
}


static func has_biome(biome_id: String) -> bool:
	return BIOMES.has(biome_id)


static func get_biome(biome_id: String) -> Dictionary:
	if BIOMES.has(biome_id):
		return BIOMES[biome_id]
	return BIOMES[DEFAULT_BIOME_ID]


static func get_biome_for_floor(floor_id: int) -> Dictionary:
	return get_biome(MapData.get_floor_biome(floor_id))


static func is_outdoor(biome_id: String) -> bool:
	var biome: Dictionary = get_biome(biome_id)
	return bool(biome.get("is_outdoor", false))


static func get_texture_paths(biome_id: String, slot: String) -> Array[String]:
	var biome: Dictionary = get_biome(biome_id)
	var textures: Dictionary = biome.get("textures", {})
	var result: Array[String] = []
	if textures.has(slot):
		var raw: Variant = textures[slot]
		if raw is Array:
			for item: Variant in (raw as Array):
				result.append(String(item))
		elif raw is String:
			result.append(String(raw))
	return result


static func get_fallback_color(biome_id: String, slot: String) -> Color:
	var biome: Dictionary = get_biome(biome_id)
	var colors: Dictionary = biome.get("fallback_colors", {})
	if colors.has(slot):
		return colors[slot] as Color
	var default_colors: Dictionary = BIOMES[DEFAULT_BIOME_ID].get("fallback_colors", {})
	if default_colors.has(slot):
		return default_colors[slot] as Color
	return Color(0.5, 0.5, 0.5, 1.0)


static func get_normal_map_path(albedo_path: String) -> String:
	if albedo_path.is_empty():
		return ""
	var ext: String = albedo_path.get_extension()
	var base: String = albedo_path.get_basename()
	if ext.is_empty():
		return base + "_normal"
	return "%s_normal.%s" % [base, ext]


static func from_biome_dict(biome: Dictionary) -> BiomeConfig:
	var cfg: BiomeConfig = BiomeConfig.new()
	cfg.use_modular_edges = bool(biome.get("use_modular_edges", false))
	cfg.edge_region_size = maxi(int(biome.get("edge_region_size", DungeonEdgePlanner.DEFAULT_REGION_SIZE)), 1)
	cfg.enable_modular_walls = bool(biome.get("enable_modular_walls", true))
	cfg.enable_modular_corners = bool(biome.get("enable_modular_corners", true))
	cfg.enable_modular_trees = bool(biome.get("enable_modular_trees", false))
	cfg.enable_procedural_tree_fallback = bool(biome.get("enable_procedural_tree_fallback", false))
	cfg.enable_procedural_canopy = bool(biome.get("enable_procedural_canopy", false))
	cfg.enable_modular_edge_props = bool(biome.get("enable_modular_edge_props", true))
	cfg.indoor_ceiling_height = maxf(float(biome.get("indoor_ceiling_height", 2.2)), 1.0)
	cfg.enable_arched_ceiling = bool(biome.get("enable_arched_ceiling", false))
	cfg.arched_ceiling_spring_y = maxf(float(biome.get("arched_ceiling_spring_y", 1.90)), 1.0)
	cfg.arched_ceiling_segments = clampi(int(biome.get("arched_ceiling_segments", 16)), 4, 32)
	cfg.enable_modular_vault_ribs = bool(biome.get("enable_modular_vault_ribs", false))
	cfg.modular_vault_rib_paths = _to_packed_string_array(biome.get("modular_vault_rib_paths", PackedStringArray()))
	cfg.vault_rib_stride = clampi(int(biome.get("vault_rib_stride", 2)), 1, 8)
	cfg.lantern_lights_enabled = bool(biome.get("lantern_lights_enabled", false))
	var raw_lantern_col: Variant = biome.get("lantern_light_color", Color(1.0, 0.580392, 0.188235, 1.0))
	cfg.lantern_light_color = raw_lantern_col as Color if raw_lantern_col is Color else Color(1.0, 0.580392, 0.188235, 1.0)
	cfg.lantern_light_energy = maxf(float(biome.get("lantern_light_energy", 1.15)), 0.0)
	cfg.lantern_light_range = maxf(float(biome.get("lantern_light_range", 3.2)), 0.1)
	cfg.lantern_light_stride = clampi(int(biome.get("lantern_light_stride", 2)), 1, 8)
	cfg.lantern_light_max_count = clampi(int(biome.get("lantern_light_max_count", 24)), 0, 64)
	cfg.lantern_light_height = maxf(float(biome.get("lantern_light_height", 1.44)), 0.1)
	cfg.lantern_light_corridor_inset = clampf(float(biome.get("lantern_light_corridor_inset", 0.32)), 0.05, 0.95)
	cfg.lantern_light_entrance_energy = maxf(float(biome.get("lantern_light_entrance_energy", 0.0)), 0.0)
	cfg.lantern_light_entrance_range = maxf(float(biome.get("lantern_light_entrance_range", 4.2)), 0.1)
	cfg.fog_depth_curve = maxf(float(biome.get("fog_depth_curve", 1.0)), 0.01)
	cfg.modular_wall_paths = _to_packed_string_array(biome.get("modular_wall_paths", PackedStringArray()))
	cfg.modular_grate_wall_path = String(biome.get("modular_grate_wall_path", "")).strip_edges()
	cfg.modular_tree_paths = _to_packed_string_array(biome.get("modular_tree_paths", PackedStringArray()))
	cfg.modular_tree_density_pct = clampi(int(biome.get("modular_tree_density_pct", DungeonEdgePlanner.DEFAULT_TREE_DENSITY_PCT)), 0, 100)
	cfg.modular_tree_min_spacing = maxf(float(biome.get("modular_tree_min_spacing", DungeonEdgePlanner.DEFAULT_MIN_TREE_SPACING)), 0.0)
	cfg.keep_procedural_canopy_with_modular_trees = bool(biome.get("keep_procedural_canopy_with_modular_trees", true))
	cfg.modular_outer_corner_paths = _to_packed_string_array(biome.get("modular_outer_corner_paths", PackedStringArray()))
	cfg.modular_canopy_paths = _to_packed_string_array(biome.get("modular_canopy_paths", PackedStringArray()))
	cfg.modular_canopy_height_offset = float(biome.get("modular_canopy_height_offset", 2.85))
	cfg.modular_canopy_cards_per_tree = clampi(int(biome.get("modular_canopy_cards_per_tree", 8)), 1, 16)
	cfg.modular_canopy_scale_multiplier = maxf(float(biome.get("modular_canopy_scale_multiplier", 1.45)), 0.25)
	cfg.modular_canopy_corridor_inward_offset = maxf(float(biome.get("modular_canopy_corridor_inward_offset", 0.45)), 0.0)
	cfg.modular_bank_foliage_enabled = bool(biome.get("modular_bank_foliage_enabled", false))
	cfg.modular_bank_foliage_density_pct = clampi(int(biome.get("modular_bank_foliage_density_pct", 65)), 0, 100)
	cfg.modular_base_prop_paths = _to_packed_string_array(biome.get("modular_base_prop_paths", PackedStringArray()))
	cfg.modular_base_prop_density_pct = clampi(int(biome.get("modular_base_prop_density_pct", DungeonEdgePlanner.DEFAULT_BASE_PROP_DENSITY_PCT)), 0, 100)
	cfg.modular_edge_prop_height_offset = maxf(float(biome.get("modular_edge_prop_height_offset", 0.0)), 0.0)
	var raw_swamp_col: Variant = biome.get("swamp_floor_color", Color(0.301961, 0.419608, 0.321569, 1.0))
	cfg.swamp_floor_color = raw_swamp_col as Color if raw_swamp_col is Color else Color(0.301961, 0.419608, 0.321569, 1.0)
	cfg.swamp_floor_roughness = clampf(float(biome.get("swamp_floor_roughness", 0.22)), 0.0, 1.0)
	var raw_water_col: Variant = biome.get("water_floor_color", Color(0.121569, 0.619608, 0.619608, 1.0))
	cfg.water_floor_color = raw_water_col as Color if raw_water_col is Color else Color(0.121569, 0.619608, 0.619608, 1.0)
	cfg.water_floor_roughness = clampf(float(biome.get("water_floor_roughness", 0.06)), 0.0, 1.0)
	var raw_water_emit: Variant = biome.get("water_floor_emission_color", Color(0.086275, 0.478431, 0.509804, 1.0))
	cfg.water_floor_emission_color = raw_water_emit as Color if raw_water_emit is Color else Color(0.086275, 0.478431, 0.509804, 1.0)
	cfg.water_floor_emission_energy = maxf(float(biome.get("water_floor_emission_energy", 0.0)), 0.0)
	cfg.ssao_enabled = bool(biome.get("ssao_enabled", true))
	cfg.ssao_radius = maxf(float(biome.get("ssao_radius", 0.85)), 0.05)
	cfg.ssao_intensity = maxf(float(biome.get("ssao_intensity", 1.6)), 0.0)
	cfg.pbr_floor_base_path = String(biome.get("pbr_floor_base_path", "")).strip_edges()
	cfg.pbr_wall_rock_base_path = String(biome.get("pbr_wall_rock_base_path", "")).strip_edges()
	cfg.pbr_wall_use_triplanar = bool(biome.get("pbr_wall_use_triplanar", true))
	cfg.pbr_ceiling_base_path = String(biome.get("pbr_ceiling_base_path", "")).strip_edges()
	cfg.pbr_trim_base_path = String(biome.get("pbr_trim_base_path", "")).strip_edges()
	cfg.pbr_grate_base_path = String(biome.get("pbr_grate_base_path", "")).strip_edges()
	cfg.pbr_sand_base_path = String(biome.get("pbr_sand_base_path", "")).strip_edges()
	cfg.pbr_tree_bark_base_path = String(biome.get("pbr_tree_bark_base_path", "")).strip_edges()
	cfg.pbr_normal_scale = float(biome.get("pbr_normal_scale", 0.80))
	var wall_rock_scale_raw: float = float(
		biome.get("pbr_wall_rock_scale", biome.get("pbr_rock_triplanar_scale", 1.8))
	)
	cfg.pbr_wall_rock_scale = maxf(wall_rock_scale_raw, 0.05)
	cfg.pbr_rock_triplanar_scale = maxf(float(biome.get("pbr_rock_triplanar_scale", cfg.pbr_wall_rock_scale)), 0.05)
	cfg.pbr_rock_triplanar_sharpness = maxf(float(biome.get("pbr_rock_triplanar_sharpness", 4.0)), 0.01)
	var raw_bark_uv: Variant = biome.get("pbr_bark_uv_scale", Vector2(1.0, 2.2))
	cfg.pbr_bark_uv_scale = raw_bark_uv as Vector2 if raw_bark_uv is Vector2 else Vector2(1.0, 2.2)
	var raw_sun_rot: Variant = biome.get("sun_rotation_degrees", Vector3(-42.0, -32.0, 0.0))
	cfg.sun_rotation_degrees = raw_sun_rot as Vector3 if raw_sun_rot is Vector3 else Vector3(-42.0, -32.0, 0.0)
	cfg.sun_shadow_max_distance = maxf(float(biome.get("sun_shadow_max_distance", 0.0)), 0.0)
	return cfg


static func get_modular_config(biome_id: String) -> BiomeConfig:
	return from_biome_dict(get_biome(biome_id))


static func _to_packed_string_array(raw: Variant) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if raw is PackedStringArray:
		for item: String in (raw as PackedStringArray):
			out.append(item)
	elif raw is Array:
		for item: Variant in (raw as Array):
			out.append(String(item))
	elif raw is String:
		var s: String = (raw as String).strip_edges()
		if not s.is_empty():
			out.append(s)
	return out
