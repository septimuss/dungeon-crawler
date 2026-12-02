class_name BiomeConfig
extends RefCounted

## 바이옴별 시각 설정(실내/야외 여부, 텍스처 경로, 폴백 색상, 하늘/안개/조명 파라미터) 정의 및 조회.
## 새 바이옴(예: 사막, 폐허 등)은 BIOMES 딕셔너리에 항목을 추가하는 것만으로 확장할 수 있다.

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
		"background_color": Color(0.02, 0.02, 0.03, 1.0),
		"ambient_light_color": Color(0.28, 0.30, 0.36, 1.0),
		"ambient_light_energy": 0.25,
		"ambient_sky_contribution": 0.0,
		"fog_enabled": true,
		"fog_color": Color(0.03, 0.03, 0.045, 1.0),
		"fog_light_energy": 1.0,
		"fog_density": 1.0,
		"fog_depth_begin": 3.0,
		"fog_depth_end": 13.0,
		"fog_sky_affect": 1.0,
		"sun_enabled": false,
		"sun_color": Color(1.0, 0.95, 0.85, 1.0),
		"sun_energy": 0.0,
		"sun_rotation_degrees": Vector3(-45.0, -30.0, 0.0),
		"sun_shadow_enabled": false,
		"torch_enabled": true,
		"torch_energy": 1.8,
		"god_ray_color": Color(1.0, 0.94, 0.72, 0.12),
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
		"ambient_light_energy": 0.55,
		"ambient_sky_contribution": 0.6,
		"fog_enabled": true,
		"fog_color": Color(0.55, 0.68, 0.66, 1.0),
		"fog_light_energy": 0.9,
		"fog_density": 0.85,
		"fog_depth_begin": 8.0,
		"fog_depth_end": 28.0,
		"fog_sky_affect": 0.2,
		"sun_enabled": true,
		"sun_color": Color(1.0, 0.94, 0.80, 1.0),
		"sun_energy": 1.35,
		"sun_rotation_degrees": Vector3(-42.0, -32.0, 0.0),
		"sun_shadow_enabled": true,
		"torch_enabled": false,
		"torch_energy": 0.0,
		"god_ray_color": Color(1.0, 0.94, 0.72, 0.12),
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
