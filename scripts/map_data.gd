class_name MapData
extends RefCounted

## 다층 20x20 그리드 기반 던전 맵 데이터, 층별 이벤트 및 좌표 유틸리티.
## 타일 값: 0 = 통로(이동 가능), 1 = 벽(이동 불가), 2 = 문(이동 가능)

const MAP_WIDTH: int = 20
const MAP_HEIGHT: int = 20

const TILE_FLOOR: int = 0
const TILE_WALL: int = 1
const TILE_DOOR: int = 2

const START_FLOOR: int = 1
const FOREST_FLOOR: int = 3
const ARENA_GPT_FLOOR: int = 4
const START_GRID_POS: Vector2i = Vector2i(1, 1)
const START_FACING: int = 1

## 방향 인덱스(0:N, 1:E, 2:S, 3:W)에 대응하는 그리드 오프셋
const DIR_VECTORS: Array[Vector2i] = [
	Vector2i(0, -1), # 0: 북 (-Z)
	Vector2i(1, 0),  # 1: 동 (+X)
	Vector2i(0, 1),  # 2: 남 (+Z)
	Vector2i(-1, 0), # 3: 서 (-X)
]

const DIR_NAMES: Array[String] = ["N", "E", "S", "W"]

static var _floor_events_overrides: Dictionary = {}
static var _floor_extra_reserved_overrides: Dictionary = {}
static var _floor_decor_props_overrides: Dictionary = {}
static var _floor_surface_tags_overrides: Dictionary = {}
static var _floor_wall_overrides: Dictionary = {}

## 다층 맵 정의 (B1F, B2F, F1 야외 숲)
## 각 층은 dungeon_id, dungeon_name_key, name_key, short_name, biome, start_pos, start_facing, grid(20x20), events를 가진다.
const FLOORS: Dictionary = {
	1: {
		"dungeon_id": "crypt",
		"dungeon_name_key": "DUNGEON_CRYPT_NAME",
		"name_key": "DUNGEON_CRYPT_B1F_NAME",
		"short_name": "B1F",
		"biome": "dungeon",
		"bgm_id": "bgm_dungeon_crypt_f1",
		"start_pos": Vector2i(1, 1),
		"start_facing": 1,
		"grid": [
			#0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 19
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 0
			[1, 0, 0, 0, 2, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1], # 1
			[1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 0, 1], # 2
			[1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1], # 3
			[1, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 0, 1, 0, 1], # 4
			[1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 1], # 5
			[1, 1, 1, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1, 1, 2, 1, 1, 1, 1], # 6
			[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1], # 7
			[1, 0, 1, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 0, 1], # 8
			[1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1], # 9
			[1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 0, 1, 1, 0, 1, 0, 1], # 10
			[1, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 2, 0, 1, 0, 0, 0, 0, 1], # 11
			[1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 0, 0, 1, 0, 1, 0, 1, 1, 1, 1], # 12
			[1, 0, 1, 0, 0, 0, 0, 0, 1, 1, 2, 1, 1, 0, 1, 0, 0, 0, 0, 1], # 13
			[1, 0, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1], # 14
			[1, 0, 0, 0, 1, 0, 0, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 0, 1], # 15
			[1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1], # 16
			[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1], # 17
			[1, 0, 1, 1, 1, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1, 0, 1], # 18
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 19
		],
		"events": {
			Vector2i(1, 1): {
				"id": "b1f_town_exit_01",
				"type": "town_exit",
				"trigger": "on_interact",
				"once": false,
				"data": {
					"target_town_key": "TOWN_TREBOR_NAME",
				},
			},
			Vector2i(1, 2): {
				"id": "b1f_encounter_test_01",
				"type": "encounter",
				"trigger": "on_interact",
				"once": false,
				"data": {
					"enemies": ["slime", "goblin", "slime"],
				},
			},
			Vector2i(2, 1): {
				"id": "b1f_guide_dialog_01",
				"type": "dialog",
				"trigger": "on_enter",
				"once": true,
				"data": {
					"dialog_id": "sample_floor1_guide",
				},
			},
			Vector2i(3, 1): {
				"id": "b1f_plaque_01",
				"type": "message",
				"trigger": "on_interact",
				"once": false,
				"prop_scene": "res://assets/models/dungeon/event_plaque_stone.glb",
				"prop_offset": Vector3(0.0, 0.0, -0.62),
				"prop_rotation_degrees": Vector3(0.0, 180.0, 0.0),
				"data": {
					"text": "EVENT_CRYPT_B1F_PLAQUE",
				},
			},
			Vector2i(1, 3): {
				"id": "b1f_chest_01",
				"type": "chest",
				"trigger": "on_interact",
				"once": false,
				"state_scenes": {
					"default": {
						"prop_scene": "res://assets/models/dungeon/event_chest_closed.glb",
						"prop_offset": Vector3(0.0, 0.0, 0.0),
						"prop_rotation_degrees": Vector3(0.0, 0.0, 0.0),
					},
					"opened": {
						"prop_scene": "res://assets/models/dungeon/event_chest_open.glb",
						"prop_offset": Vector3(0.0, 0.0, 0.0),
						"prop_rotation_degrees": Vector3(0.0, 0.0, 0.0),
					},
				},
				"data": {
					"gold": 50,
					"items": [
						{"item_id": "item_rusty_key", "quantity": 1, "identified": true},
					],
				},
			},
			Vector2i(3, 3): {
				"id": "b1f_healing_spring_01",
				"type": "healing_spring",
				"trigger": "on_interact",
				"once": false,
				"state_scenes": {
					"default": {
						"prop_scene": "res://assets/models/dungeon/event_spring_basin.glb",
						"prop_offset": Vector3(0.0, 0.0, 0.0),
						"prop_light_color": Color(0.24, 0.84, 0.90, 1.0),
						"prop_light_energy": 0.75,
						"prop_light_range": 3.4,
					},
				},
				"data": {
					"heal_mode": "alive_full",
					"max_uses": 0,
				},
			},
			Vector2i(12, 5): {
				"id": "b1f_locked_door_01",
				"type": "locked_door",
				"trigger": "on_interact",
				"once": false,
				"conditions": {
					"required_item_id": "item_rusty_key",
				},
				"state_scenes": {
					"default": {
						"prop_scene": "res://assets/models/dungeon/event_lock_seal.glb",
						"prop_offset": Vector3(0.0, 0.75, 0.0),
						"prop_rotation_degrees": Vector3(0.0, 90.0, 0.0),
					},
					"unlocked": "",
				},
				"data": {
					"consume_key": false,
				},
			},
			Vector2i(5, 1): {
				"id": "b1f_enter_notice_01",
				"type": "message",
				"trigger": "on_enter",
				"once": true,
				"data": {
					"text": "EVENT_CRYPT_B1F_NOTICE",
				},
			},
			Vector2i(5, 3): {
				"id": "b1f_stairs_down_01",
				"type": "stairs",
				"trigger": "on_interact",
				"once": false,
				"data": {
					"direction": "down",
					"target_floor": 2,
					"target_pos": Vector2i(5, 3),
					"target_facing": 2,
				},
			},
		},
		"decor_props": [
			{
				"id": "b1f_decor_medallion_01",
				"pos": Vector2i(2, 1),
				"anchor": "north_wall",
				"prop_scene": "res://assets/models/dungeon/decor_wall_medallion.glb",
				"prop_offset": Vector3(0.0, 1.35, 0.0),
			},
			{
				"id": "b1f_decor_urns_01",
				"pos": Vector2i(1, 1),
				"anchor": "nw_corner",
				"prop_scene": "res://assets/models/dungeon/decor_urn_cluster.glb",
				"prop_offset": Vector3.ZERO,
			},
			{
				"id": "b1f_decor_urns_02",
				"pos": Vector2i(5, 1),
				"anchor": "ne_corner",
				"prop_scene": "res://assets/models/dungeon/decor_urn_cluster.glb",
				"prop_offset": Vector3.ZERO,
			},
		],
		"surface_tags": {
			Vector2i(6, 3): "water",
			Vector2i(7, 3): "water",
			Vector2i(7, 4): "water",
			Vector2i(7, 5): "water",
		},
	},
	2: {
		"dungeon_id": "crypt",
		"dungeon_name_key": "DUNGEON_CRYPT_NAME",
		"name_key": "DUNGEON_CRYPT_B2F_NAME",
		"short_name": "B2F",
		"biome": "dungeon",
		"bgm_id": "bgm_dungeon_crypt_f2",
		"start_pos": Vector2i(5, 3),
		"start_facing": 2,
		"grid": [
			#0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 19
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 0
			[1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 1], # 1
			[1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 1, 1, 0, 1, 1, 0, 1], # 2
			[1, 0, 1, 0, 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1], # 3
			[1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 1, 1, 1, 0, 1], # 4
			[1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 0, 1, 0, 1], # 5
			[1, 1, 1, 0, 1, 2, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 0, 1, 0, 1], # 6
			[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1], # 7
			[1, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1, 0, 1, 1, 1, 0, 1], # 8
			[1, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1], # 9
			[1, 0, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 2, 0, 1, 0, 1, 0, 1], # 10
			[1, 0, 2, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 1], # 11
			[1, 0, 1, 1, 1, 0, 1, 1, 1, 2, 1, 1, 1, 1, 0, 1, 1, 1, 0, 1], # 12
			[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1], # 13
			[1, 1, 1, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1, 0, 1, 1, 0, 1, 0, 1], # 14
			[1, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 1], # 15
			[1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 1], # 16
			[1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1], # 17
			[1, 0, 0, 0, 1, 1, 1, 1, 1, 0, 1, 1, 1, 0, 0, 0, 1, 1, 0, 1], # 18
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 19
		],
		"events": {
			Vector2i(5, 1): {
				"id": "b2f_healing_spring_01",
				"type": "healing_spring",
				"trigger": "on_interact",
				"once": false,
				"state_scenes": {
					"default": {
						"prop_scene": "res://assets/models/dungeon/event_spring_basin.glb",
						"prop_offset": Vector3(0.0, 0.0, 0.0),
						"prop_light_color": Color(0.24, 0.84, 0.90, 1.0),
						"prop_light_energy": 0.75,
						"prop_light_range": 3.4,
					},
					"depleted": {
						"prop_scene": "res://assets/models/dungeon/event_spring_dry.glb",
						"prop_offset": Vector3(0.0, 0.0, 0.0),
						"prop_light_energy": 0.0,
					},
				},
				"data": {
					"heal_mode": "hp_only",
					"max_uses": 2,
				},
			},
			Vector2i(5, 3): {
				"id": "b2f_stairs_up_01",
				"type": "stairs",
				"trigger": "on_interact",
				"once": false,
				"data": {
					"direction": "up",
					"target_floor": 1,
					"target_pos": Vector2i(5, 3),
					"target_facing": 0,
				},
			},
			Vector2i(5, 5): {
				"id": "b2f_npc_dummy_01",
				"type": "npc",
				"trigger": "on_interact",
				"once": false,
				"data": {},
			},
		},
		"decor_props": [
			{
				"id": "b2f_decor_medallion_01",
				"pos": Vector2i(5, 2),
				"anchor": "east_wall",
				"prop_scene": "res://assets/models/dungeon/decor_wall_medallion.glb",
				"prop_offset": Vector3(0.0, 1.35, 0.0),
			},
		],
	},
	3: {
		"dungeon_id": "emerald_forest",
		"dungeon_name_key": "DUNGEON_EMERALD_FOREST_NAME",
		"name_key": "DUNGEON_EMERALD_FOREST_F1_NAME",
		"short_name": "F1",
		"biome": "forest",
		"bgm_id": "bgm_dungeon_forest_f3",
		"start_pos": Vector2i(1, 1),
		"start_facing": 1,
		"grid": [
			#0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 19
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 0
			[1, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1], # 1
			[1, 0, 1, 1, 1, 0, 0, 0, 1, 0, 1, 1, 0, 1, 0, 1, 1, 1, 0, 1], # 2
			[1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 1], # 3
			[1, 1, 1, 0, 1, 1, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1], # 4
			[1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1], # 5
			[1, 0, 1, 1, 0, 1, 1, 1, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1], # 6
			[1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1], # 7
			[1, 0, 1, 0, 0, 0, 0, 1, 1, 1, 0, 2, 0, 0, 0, 1, 1, 1, 0, 1], # 8
			[1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 1], # 9
			[1, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 1, 1, 0, 1, 1, 0, 1, 0, 1], # 10
			[1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1], # 11
			[1, 0, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 0, 1, 1, 0, 1, 1, 1, 1], # 12
			[1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1], # 13
			[1, 1, 1, 1, 0, 1, 0, 1, 1, 2, 1, 1, 1, 1, 0, 1, 1, 1, 0, 1], # 14
			[1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1], # 15
			[1, 0, 1, 1, 1, 1, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 1, 0, 1], # 16
			[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1], # 17
			[1, 0, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 0, 1, 1, 1, 0, 1], # 18
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 19
		],
		"events": {
			Vector2i(1, 1): {
				"id": "f1_town_exit_01",
				"type": "town_exit",
				"trigger": "on_interact",
				"once": false,
				"data": {
					"target_town_key": "TOWN_TREBOR_NAME",
				},
			},
			Vector2i(1, 2): {
				"id": "f1_encounter_test_01",
				"type": "encounter",
				"trigger": "on_interact",
				"once": false,
				"data": {
					"enemies": ["slime", "goblin"],
				},
			},
			Vector2i(3, 1): {
				"id": "f1_plaque_01",
				"type": "message",
				"trigger": "on_interact",
				"once": false,
				"prop_scene": "res://assets/models/forest/event_flower.glb",
				"prop_fallback": "glow_flower",
				"prop_offset": Vector3(0.42, 0.0, -0.38),
				"prop_light_color": Color(0.360784, 0.882353, 0.901961, 1.0),
				"prop_light_energy": 0.85,
				"prop_light_range": 3.2,
				"data": {
					"text": "EVENT_EMERALD_FOREST_F1_PLAQUE",
				},
			},
		},
		"surface_tags": {
			Vector2i(8, 3): "swamp",
			Vector2i(9, 3): "swamp",
			Vector2i(10, 3): "swamp",
			Vector2i(10, 4): "swamp",
		},
	},
	4: {
		"dungeon_id": "arena_gpt",
		"dungeon_name_key": "DUNGEON_ARENA_GPT_NAME",
		"name_key": "DUNGEON_ARENA_GPT_F1_NAME",
		"short_name": "F1",
		"biome": "dungeon_arena",
		"bgm_id": "bgm_dungeon_crypt_f1",
		"start_pos": Vector2i(9, 17),
		"start_facing": 0,
		"grid": [
			#0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 19
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 0
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 1
			[1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1], # 2
			[1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1], # 3
			[1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1], # 4
			[1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1], # 5
			[1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1], # 6
			[1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1], # 7
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 8
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 9
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 10
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 11
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 12
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 13
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 14
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 15
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 16
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 17
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 18
			[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 19
		],
		"events": {
			Vector2i(9, 17): {
				"id": "arena_gpt_town_exit_01",
				"type": "town_exit",
				"trigger": "on_interact",
				"once": false,
				"data": {
					"target_town_key": "TOWN_TREBOR_NAME",
				},
			},
		},
		"decor_props": [],
		"surface_tags": {
			Vector2i(7, 3): "arena_sand",
			Vector2i(8, 3): "arena_sand",
			Vector2i(9, 3): "arena_sand",
			Vector2i(10, 3): "arena_sand",
			Vector2i(11, 3): "arena_sand",
			Vector2i(7, 4): "arena_sand",
			Vector2i(8, 4): "arena_sand",
			Vector2i(9, 4): "arena_sand",
			Vector2i(10, 4): "arena_sand",
			Vector2i(11, 4): "arena_sand",
			Vector2i(7, 5): "arena_sand",
			Vector2i(8, 5): "arena_sand",
			Vector2i(9, 5): "arena_sand",
			Vector2i(10, 5): "arena_sand",
			Vector2i(11, 5): "arena_sand",
			Vector2i(7, 6): "arena_sand",
			Vector2i(8, 6): "arena_sand",
			Vector2i(9, 6): "arena_sand",
			Vector2i(10, 6): "arena_sand",
			Vector2i(11, 6): "arena_sand",
		},
		"wall_overrides": {
			Vector3i(9, 11, 1): "grate",
			Vector3i(9, 11, 3): "grate",
			Vector3i(9, 13, 1): "grate",
			Vector3i(9, 13, 3): "grate",
			Vector3i(9, 15, 1): "grate",
			Vector3i(9, 15, 3): "grate",
		},
	},
}


static func has_floor(floor_id: int) -> bool:
	return FLOORS.has(floor_id)


static func get_floor_data(floor_id: int) -> Dictionary:
	if FLOORS.has(floor_id):
		return FLOORS[floor_id]
	return {}


static func get_floor_name_key(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("name_key", "B%dF" % floor_id))


static func get_floor_name(floor_id: int) -> String:
	return TranslationServer.translate(get_floor_name_key(floor_id))


static func get_dungeon_id(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("dungeon_id", ""))


static func get_dungeon_name_key(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("dungeon_name_key", ""))


static func get_dungeon_name(floor_id: int) -> String:
	var key: String = get_dungeon_name_key(floor_id)
	if key.is_empty():
		return get_floor_name(floor_id)
	return TranslationServer.translate(key)


static func get_floor_short_name(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("short_name", "B%dF" % floor_id))


static func get_floor_biome(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("biome", BiomeConfig.DEFAULT_BIOME_ID))


static func get_floor_bgm_id(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("bgm_id", "")).strip_edges()


static func get_floor_start_pos(floor_id: int) -> Vector2i:
	var data: Dictionary = get_floor_data(floor_id)
	return data.get("start_pos", START_GRID_POS)


static func get_floor_start_facing(floor_id: int) -> int:
	var data: Dictionary = get_floor_data(floor_id)
	return int(data.get("start_facing", START_FACING))


static func get_floor_events(floor_id: int) -> Dictionary:
	if _floor_events_overrides.has(floor_id):
		var ov: Variant = _floor_events_overrides[floor_id]
		if ov is Dictionary:
			return ov as Dictionary
	var data: Dictionary = get_floor_data(floor_id)
	return data.get("events", {})


static func set_floor_events_override(floor_id: int, events: Dictionary) -> void:
	_floor_events_overrides[floor_id] = events.duplicate(true)


static func clear_floor_events_overrides() -> void:
	_floor_events_overrides.clear()


static func get_event(floor_id: int, grid_pos: Vector2i) -> Dictionary:
	var events: Dictionary = get_floor_events(floor_id)
	if events.has(grid_pos):
		return events[grid_pos]
	return {}


static func get_floor_extra_reserved_cells(floor_id: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var seen: Dictionary = {}
	var data: Dictionary = get_floor_data(floor_id)
	var raw: Variant = data.get("extra_reserved_cells", [])
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Vector2i and not seen.has(item):
				seen[item] = true
				result.append(item as Vector2i)
	if _floor_extra_reserved_overrides.has(floor_id):
		var ov: Variant = _floor_extra_reserved_overrides[floor_id]
		if ov is Array:
			for item: Variant in (ov as Array):
				if item is Vector2i and not seen.has(item):
					seen[item] = true
					result.append(item as Vector2i)
	return result


static func set_floor_extra_reserved_cells_override(floor_id: int, cells: Array[Vector2i]) -> void:
	_floor_extra_reserved_overrides[floor_id] = cells.duplicate()


static func clear_floor_extra_reserved_cells_overrides() -> void:
	_floor_extra_reserved_overrides.clear()


static func get_floor_decor_props(floor_id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw: Variant = null
	if _floor_decor_props_overrides.has(floor_id):
		raw = _floor_decor_props_overrides[floor_id]
	else:
		var data: Dictionary = get_floor_data(floor_id)
		raw = data.get("decor_props", [])
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Dictionary:
				result.append(item as Dictionary)
	return result


static func set_floor_decor_props_override(floor_id: int, decor_props: Array) -> void:
	_floor_decor_props_overrides[floor_id] = decor_props.duplicate(true)


static func clear_floor_decor_props_override(floor_id: int) -> void:
	_floor_decor_props_overrides.erase(floor_id)


static func clear_floor_decor_props_overrides() -> void:
	_floor_decor_props_overrides.clear()


static func get_floor_surface_tags(floor_id: int) -> Dictionary:
	if _floor_surface_tags_overrides.has(floor_id):
		var ov: Variant = _floor_surface_tags_overrides[floor_id]
		if ov is Dictionary:
			return ov as Dictionary
	var data: Dictionary = get_floor_data(floor_id)
	var raw: Variant = data.get("surface_tags", {})
	return raw as Dictionary if raw is Dictionary else {}


static func set_floor_surface_tags_override(floor_id: int, tags: Dictionary) -> void:
	_floor_surface_tags_overrides[floor_id] = tags.duplicate(true)


static func clear_floor_surface_tags_overrides() -> void:
	_floor_surface_tags_overrides.clear()


static func get_floor_wall_overrides(floor_id: int) -> Dictionary:
	if _floor_wall_overrides.has(floor_id):
		var ov: Variant = _floor_wall_overrides[floor_id]
		if ov is Dictionary:
			return ov as Dictionary
	var data: Dictionary = get_floor_data(floor_id)
	var raw: Variant = data.get("wall_overrides", {})
	return raw as Dictionary if raw is Dictionary else {}


static func set_floor_wall_overrides_override(floor_id: int, overrides: Dictionary) -> void:
	_floor_wall_overrides[floor_id] = overrides.duplicate(true)


static func clear_floor_wall_overrides_overrides() -> void:
	_floor_wall_overrides.clear()


static func get_surface_tags_at(grid_pos: Vector2i, floor_id: int = START_FLOOR) -> Array[String]:
	var result: Array[String] = []
	var tags: Dictionary = get_floor_surface_tags(floor_id)
	if not tags.has(grid_pos):
		return result
	var raw: Variant = tags[grid_pos]
	if raw is String:
		var s: String = (raw as String).strip_edges()
		if not s.is_empty():
			result.append(s)
	elif raw is Array:
		for item: Variant in (raw as Array):
			var s: String = String(item).strip_edges()
			if not s.is_empty() and not result.has(s):
				result.append(s)
	return result


static func get_surface_tag(grid_pos: Vector2i, floor_id: int = START_FLOOR) -> String:
	var normalized: Array[String] = get_surface_tags_at(grid_pos, floor_id)
	if not normalized.is_empty():
		return normalized[0]
	return "default"


static func is_in_bounds(grid_pos: Vector2i) -> bool:
	return (
		grid_pos.x >= 0
		and grid_pos.x < MAP_WIDTH
		and grid_pos.y >= 0
		and grid_pos.y < MAP_HEIGHT
	)


static func get_tile(grid_pos: Vector2i, floor_id: int = START_FLOOR) -> int:
	if not is_in_bounds(grid_pos):
		return TILE_WALL
	var floor_data: Dictionary = get_floor_data(floor_id)
	if floor_data.is_empty():
		return TILE_WALL
	var grid: Array = floor_data.get("grid", [])
	if grid_pos.y >= grid.size():
		return TILE_WALL
	var row: Array = grid[grid_pos.y]
	if grid_pos.x >= row.size():
		return TILE_WALL
	return int(row[grid_pos.x])


static func is_wall(grid_pos: Vector2i, floor_id: int = START_FLOOR) -> bool:
	return get_tile(grid_pos, floor_id) == TILE_WALL


static func is_door(grid_pos: Vector2i, floor_id: int = START_FLOOR) -> bool:
	return get_tile(grid_pos, floor_id) == TILE_DOOR


static func is_walkable(grid_pos: Vector2i, floor_id: int = START_FLOOR) -> bool:
	var tile: int = get_tile(grid_pos, floor_id)
	return tile == TILE_FLOOR or tile == TILE_DOOR


static func grid_to_world(grid_pos: Vector2i, tile_size: float, y: float = 0.0) -> Vector3:
	return Vector3(float(grid_pos.x) * tile_size, y, float(grid_pos.y) * tile_size)


static func get_direction_vector(facing: int) -> Vector2i:
	return DIR_VECTORS[posmod(facing, 4)]


static func get_direction_name(facing: int) -> String:
	return DIR_NAMES[posmod(facing, 4)]
