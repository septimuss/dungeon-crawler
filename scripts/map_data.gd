class_name MapData
extends RefCounted

## 20x20 그리드 기반 던전 맵 데이터 및 좌표 유틸리티.
## 타일 값: 0 = 통로(이동 가능), 1 = 벽(이동 불가)

const MAP_WIDTH: int = 20
const MAP_HEIGHT: int = 20

const TILE_FLOOR: int = 0
const TILE_WALL: int = 1

## 플레이어 초기 스폰 위치 (반드시 통로 타일 0)
const START_GRID_POS: Vector2i = Vector2i(1, 1)
## 플레이어 초기 시선 방향 (0: 북 -Z, 1: 동 +X, 2: 남 +Z, 3: 서 -X)
const START_FACING: int = 1

## 방향 인덱스(0:N, 1:E, 2:S, 3:W)에 대응하는 그리드 오프셋
const DIR_VECTORS: Array[Vector2i] = [
	Vector2i(0, -1), # 0: 북 (-Z)
	Vector2i(1, 0),  # 1: 동 (+X)
	Vector2i(0, 1),  # 2: 남 (+Z)
	Vector2i(-1, 0), # 3: 서 (-X)
]

const DIR_NAMES: Array[String] = ["N", "E", "S", "W"]

## 20x20 테스트 미로 데이터
## 외곽 테두리(0행, 19행, 0열, 19열)는 모두 벽(1)이며,
## 내부는 직선 복도, 교차로, 막다른 길, 작은 방으로 구성됨.
const GRID: Array = [
	#0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 19
	[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 0
	[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1], # 1
	[1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 0, 1], # 2
	[1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1], # 3
	[1, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 0, 1, 0, 1], # 4
	[1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1], # 5
	[1, 1, 1, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1], # 6
	[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1], # 7
	[1, 0, 1, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 0, 1], # 8
	[1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1], # 9
	[1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 0, 1, 1, 0, 1, 0, 1], # 10
	[1, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1], # 11
	[1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 0, 0, 1, 0, 1, 0, 1, 1, 1, 1], # 12
	[1, 0, 1, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0, 1], # 13
	[1, 0, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1], # 14
	[1, 0, 0, 0, 1, 0, 0, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 0, 1], # 15
	[1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1], # 16
	[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1], # 17
	[1, 0, 1, 1, 1, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1, 0, 1], # 18
	[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], # 19
]


static func is_in_bounds(grid_pos: Vector2i) -> bool:
	return (
		grid_pos.x >= 0
		and grid_pos.x < MAP_WIDTH
		and grid_pos.y >= 0
		and grid_pos.y < MAP_HEIGHT
	)


static func get_tile(grid_pos: Vector2i) -> int:
	if not is_in_bounds(grid_pos):
		return TILE_WALL
	var row: Array = GRID[grid_pos.y]
	return int(row[grid_pos.x])


static func is_wall(grid_pos: Vector2i) -> bool:
	return get_tile(grid_pos) != TILE_FLOOR


static func is_walkable(grid_pos: Vector2i) -> bool:
	return get_tile(grid_pos) == TILE_FLOOR


static func grid_to_world(grid_pos: Vector2i, tile_size: float, y: float = 0.0) -> Vector3:
	return Vector3(float(grid_pos.x) * tile_size, y, float(grid_pos.y) * tile_size)


static func get_direction_vector(facing: int) -> Vector2i:
	return DIR_VECTORS[posmod(facing, 4)]


static func get_direction_name(facing: int) -> String:
	return DIR_NAMES[posmod(facing, 4)]
