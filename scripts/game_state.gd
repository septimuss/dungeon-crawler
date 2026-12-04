class_name GameState
extends Node

## 게임 전역/씬 상태 관리 뼈대.
## 초기 모드는 Mode.TOWN(마을 허브)이며, 층별 탐험/이벤트 완료 기록 보존 및 직렬화를 제공한다.

enum Mode {
	EXPLORE,
	EVENT,
	COMBAT,
	TOWN,
	CAMP,
}

signal mode_changed(new_mode: Mode)
signal floor_changed(new_floor: int)
signal map_updated()
signal transition_state_changed(active: bool)

var current_mode: Mode = Mode.TOWN
var current_floor: int = MapData.START_FLOOR
var is_transitioning: bool = false

## Autoload 없이 런타임에서 공유되는 마스터 데이터 DB 및 에셋 레지스트리 인스턴스
var data_db: DataDB = DataDB.new()
var asset_registry: AssetRegistry = AssetRegistry.new()

## { floor_id: { Vector2i: true } }
var explored_tiles: Dictionary = {}

## { event_id: true }
var triggered_events: Dictionary = {}


func _ready() -> void:
	_ensure_floor_bucket(current_floor)
	_init_master_data()


func _exit_tree() -> void:
	if asset_registry != null:
		asset_registry.clear_cache()


func _init_master_data() -> void:
	var err: Error = data_db.load_all()
	if err != OK:
		push_warning("GameState: DataDB 마스터 JSON 로드 실패 (err=%d)" % err)
		return
	var validation_errors: Array[String] = data_db.validate_all()
	if not validation_errors.is_empty():
		for msg: String in validation_errors:
			push_warning("GameState/DataDB 검증 경고: %s" % msg)


func is_exploring() -> bool:
	return current_mode == Mode.EXPLORE


func is_in_town() -> bool:
	return current_mode == Mode.TOWN


func is_in_camp() -> bool:
	return current_mode == Mode.CAMP


func set_transitioning(active: bool) -> void:
	if is_transitioning == active:
		return
	is_transitioning = active
	transition_state_changed.emit(is_transitioning)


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


func reset_progress() -> void:
	explored_tiles.clear()
	triggered_events.clear()
	current_floor = MapData.START_FLOOR
	_ensure_floor_bucket(current_floor)
	floor_changed.emit(current_floor)
	map_updated.emit()


func to_dict() -> Dictionary:
	var serialized_explored: Dictionary = {}
	for floor_key: Variant in explored_tiles.keys():
		var bucket: Dictionary = explored_tiles[floor_key]
		var coords: Array = []
		for pos_key: Variant in bucket.keys():
			if pos_key is Vector2i:
				var p: Vector2i = pos_key as Vector2i
				coords.append([p.x, p.y])
		serialized_explored[str(floor_key)] = coords

	var serialized_events: Array[String] = []
	for ev_id: Variant in triggered_events.keys():
		serialized_events.append(String(ev_id))
	serialized_events.sort()

	return {
		"explored_tiles": serialized_explored,
		"triggered_events": serialized_events,
	}


func from_dict(data: Dictionary) -> void:
	explored_tiles.clear()
	triggered_events.clear()

	var raw_explored: Variant = data.get("explored_tiles", {})
	if raw_explored is Dictionary:
		var exp_dict: Dictionary = raw_explored as Dictionary
		for floor_str: Variant in exp_dict.keys():
			var floor_id: int = int(str(floor_str))
			var bucket: Dictionary = _ensure_floor_bucket(floor_id)
			var coords: Variant = exp_dict[floor_str]
			if coords is Array:
				for pair: Variant in (coords as Array):
					if pair is Array and (pair as Array).size() >= 2:
						var arr: Array = pair as Array
						bucket[Vector2i(int(arr[0]), int(arr[1]))] = true

	var raw_events: Variant = data.get("triggered_events", [])
	if raw_events is Array:
		for ev_id: Variant in (raw_events as Array):
			var id_str: String = String(ev_id)
			if not id_str.is_empty():
				triggered_events[id_str] = true

	_ensure_floor_bucket(current_floor)
	map_updated.emit()


func _ensure_floor_bucket(floor_id: int) -> Dictionary:
	if not explored_tiles.has(floor_id):
		explored_tiles[floor_id] = {}
	return explored_tiles[floor_id]
