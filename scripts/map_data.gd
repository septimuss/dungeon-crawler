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

## 다층 맵 정의 (B1F, B2F, F1 야외 숲)
## 각 층은 name, short_name, biome, start_pos, start_facing, grid(20x20), events(Vector2i -> Dictionary)를 가진다.
const FLOORS: Dictionary = {
	1: {
		"name": "지하 1층 (B1F)",
		"short_name": "B1F",
		"biome": "dungeon",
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
					"text": "지상의 트레보르의 마을로 귀환했습니다.",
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
				"id": "b1f_enter_notice_01",
				"type": "message",
				"trigger": "on_enter",
				"once": true,
				"data": {
					"text": "[테스트 1회성 알림] B1F 입구 복도에 진입했습니다."
				},
			},
			Vector2i(3, 1): {
				"id": "b1f_plaque_01",
				"type": "message",
				"trigger": "on_interact",
				"once": false,
				"data": {
					"text": "[테스트 석판] 앞의 문을 지나 남쪽으로 내려가면 B2F로 이어지는 계단이 있습니다."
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
	},
	2: {
		"name": "지하 2층 (B2F)",
		"short_name": "B2F",
		"biome": "dungeon",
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
	},
	3: {
		"name": "에메랄드 숲 외곽 (F1)",
		"short_name": "F1",
		"biome": "forest",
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
					"text": "에메랄드 숲 외곽을 벗어나 트레보르의 마을로 귀환했습니다.",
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
				"data": {
					"text": "[숲의 이정표] 동쪽 나무문을 지나면 햇살이 내리쬐는 에메랄드 숲의 빈터로 이어집니다.",
				},
			},
		},
	},
}


static func has_floor(floor_id: int) -> bool:
	return FLOORS.has(floor_id)


static func get_floor_data(floor_id: int) -> Dictionary:
	if FLOORS.has(floor_id):
		return FLOORS[floor_id]
	return {}


static func get_floor_name(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("name", "B%dF" % floor_id))


static func get_floor_short_name(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("short_name", "B%dF" % floor_id))


static func get_floor_biome(floor_id: int) -> String:
	var data: Dictionary = get_floor_data(floor_id)
	return String(data.get("biome", BiomeConfig.DEFAULT_BIOME_ID))


static func get_floor_start_pos(floor_id: int) -> Vector2i:
	var data: Dictionary = get_floor_data(floor_id)
	return data.get("start_pos", START_GRID_POS)


static func get_floor_start_facing(floor_id: int) -> int:
	var data: Dictionary = get_floor_data(floor_id)
	return int(data.get("start_facing", START_FACING))


static func get_floor_events(floor_id: int) -> Dictionary:
	var data: Dictionary = get_floor_data(floor_id)
	return data.get("events", {})


static func get_event(floor_id: int, grid_pos: Vector2i) -> Dictionary:
	var events: Dictionary = get_floor_events(floor_id)
	if events.has(grid_pos):
		return events[grid_pos]
	return {}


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
