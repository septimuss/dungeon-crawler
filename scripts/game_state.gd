class_name GameState
extends Node

## 게임 전역/씬 상태 관리 뼈대.
## 향후 전투·대화·마을 화면 전환 시 입력 충돌을 막고, 층별 탐험/이벤트 완료 기록을 보존한다.

enum Mode {
	EXPLORE,
	EVENT,
	COMBAT,
	TOWN,
}

signal mode_changed(new_mode: Mode)
signal floor_changed(new_floor: int)
signal map_updated()

var current_mode: Mode = Mode.EXPLORE
var current_floor: int = MapData.START_FLOOR

## { floor_id: { Vector2i: true } }
var explored_tiles: Dictionary = {}

## { event_id: true }
var triggered_events: Dictionary = {}


func _ready() -> void:
	_ensure_floor_bucket(current_floor)


func is_exploring() -> bool:
	return current_mode == Mode.EXPLORE


func set_mode(new_mode: Mode) -> void:
	if current_mode == new_mode:
		return
	current_mode = new_mode
	mode_changed.emit(current_mode)


func set_floor(new_floor: int) -> void:
	_ensure_floor_bucket(new_floor)
	if current_floor == new_floor:
		return
	current_floor = new_floor
	floor_changed.emit(current_floor)
	map_updated.emit()


func mark_explored(floor_id: int, grid_pos: Vector2i) -> void:
	var bucket: Dictionary = _ensure_floor_bucket(floor_id)
	bucket[grid_pos] = true
	map_updated.emit()


func is_explored(floor_id: int, grid_pos: Vector2i) -> bool:
	if not explored_tiles.has(floor_id):
		return false
	var bucket: Dictionary = explored_tiles[floor_id]
	return bucket.has(grid_pos)


func is_revealed(floor_id: int, grid_pos: Vector2i) -> bool:
	if is_explored(floor_id, grid_pos):
		return true
	for dir: Vector2i in MapData.DIR_VECTORS:
		if is_explored(floor_id, grid_pos + dir):
			return true
	return false


func has_triggered_event(event_id: String) -> bool:
	return triggered_events.has(event_id)


func mark_event_triggered(event_id: String) -> void:
	if event_id.is_empty():
		return
	triggered_events[event_id] = true
	map_updated.emit()


func _ensure_floor_bucket(floor_id: int) -> Dictionary:
	if not explored_tiles.has(floor_id):
		explored_tiles[floor_id] = {}
	return explored_tiles[floor_id]
