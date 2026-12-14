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

## SPEC-29: { event_id (String): state_name (String) }, 예: "opened", "unlocked", "depleted"
var event_states: Dictionary = {}

## SPEC-29: { event_id (String): count (int) }, 예: 회복 샘 사용 횟수
var event_counters: Dictionary = {}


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


func get_event_state(event_id: String, default_state: String = "default") -> String:
	if event_id.is_empty():
		return default_state
	if event_states.has(event_id):
		var st: String = String(event_states[event_id]).strip_edges()
		if not st.is_empty():
			return st
	return default_state


func set_event_state(event_id: String, state_name: String) -> void:
	if event_id.is_empty():
		return
	var clean_state: String = state_name.strip_edges()
	if clean_state.is_empty():
		clean_state = "default"
	event_states[event_id] = clean_state
	map_updated.emit()


func has_event_state(event_id: String) -> bool:
	return not event_id.is_empty() and event_states.has(event_id)


func get_event_counter(event_id: String) -> int:
	if event_id.is_empty() or not event_counters.has(event_id):
		return 0
	return int(event_counters[event_id])


func increment_event_counter(event_id: String, delta: int = 1) -> int:
	if event_id.is_empty():
		return 0
	var next_val: int = get_event_counter(event_id) + delta
	event_counters[event_id] = next_val
	map_updated.emit()
	return next_val


func reset_progress() -> void:
	explored_tiles.clear()
	triggered_events.clear()
	event_states.clear()
	event_counters.clear()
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

	var serialized_states: Dictionary = {}
	for st_key: Variant in event_states.keys():
		var k_str: String = String(st_key).strip_edges()
		var v_str: String = String(event_states[st_key]).strip_edges()
		if not k_str.is_empty() and not v_str.is_empty():
			serialized_states[k_str] = v_str

	var serialized_counters: Dictionary = {}
	for cnt_key: Variant in event_counters.keys():
		var k_str: String = String(cnt_key).strip_edges()
		if not k_str.is_empty():
			serialized_counters[k_str] = int(event_counters[cnt_key])

	return {
		"explored_tiles": serialized_explored,
		"triggered_events": serialized_events,
		"event_states": serialized_states,
		"event_counters": serialized_counters,
	}


func from_dict(data: Dictionary) -> void:
	explored_tiles.clear()
	triggered_events.clear()
	event_states.clear()
	event_counters.clear()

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

	var raw_states: Variant = data.get("event_states", null)
	if raw_states is Dictionary:
		var st_dict: Dictionary = raw_states as Dictionary
		for st_key: Variant in st_dict.keys():
			var k_str: String = String(st_key).strip_edges()
			var v_str: String = String(st_dict[st_key]).strip_edges()
			if not k_str.is_empty() and not v_str.is_empty():
				event_states[k_str] = v_str

	var raw_counters: Variant = data.get("event_counters", null)
	if raw_counters is Dictionary:
		var cnt_dict: Dictionary = raw_counters as Dictionary
		for cnt_key: Variant in cnt_dict.keys():
			var k_str: String = String(cnt_key).strip_edges()
			var raw_v: Variant = cnt_dict[cnt_key]
			if not k_str.is_empty() and (raw_v is int or raw_v is float):
				event_counters[k_str] = int(raw_v)

	_ensure_floor_bucket(current_floor)
	map_updated.emit()


func _ensure_floor_bucket(floor_id: int) -> Dictionary:
	if not explored_tiles.has(floor_id):
		explored_tiles[floor_id] = {}
	return explored_tiles[floor_id]
