class_name SaveManager
extends Node

## user://save.json 기반 JSON 저장/불러오기/삭제 관리자.
## 파티 상태, 골드, 층별 오토맵 탐험 타일, 1회성 이벤트 완료 기록을 직렬화한다.

const DEFAULT_SAVE_PATH: String = "user://save.json"
const SAVE_VERSION: int = 1

@export var save_path: String = DEFAULT_SAVE_PATH
@export var party_manager: PartyManager
@export var game_state: GameState


func has_save_file() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	if party_manager == null or game_state == null:
		push_warning("SaveManager: PartyManager 또는 GameState가 연결되지 않았습니다.")
		return false

	var party_data: Dictionary = party_manager.to_dict()
	var state_data: Dictionary = game_state.to_dict()

	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"gold": party_data.get("gold", PartyManager.STARTING_GOLD),
		"party": party_data.get("party", []),
		"explored_tiles": state_data.get("explored_tiles", {}),
		"triggered_events": state_data.get("triggered_events", []),
	}

	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: 세이브 파일을 열 수 없습니다 (%s, err=%d)" % [save_path, FileAccess.get_open_error()])
		return false

	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


func load_game() -> bool:
	if party_manager == null or game_state == null:
		push_warning("SaveManager: PartyManager 또는 GameState가 연결되지 않았습니다.")
		return false

	if not has_save_file():
		return false

	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		push_warning("SaveManager: 세이브 파일을 읽을 수 없습니다 (%s)" % save_path)
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(raw_text)
	if parse_err != OK:
		push_warning("SaveManager: 손상된 세이브 JSON입니다 (%s: %s)" % [save_path, json.get_error_message()])
		return false

	var parsed: Variant = json.data
	if not (parsed is Dictionary):
		push_warning("SaveManager: 세이브 루트 형식이 Dictionary가 아닙니다.")
		return false

	var data: Dictionary = parsed as Dictionary
	var version: int = int(data.get("version", -1))
	if version != SAVE_VERSION:
		push_warning("SaveManager: 지원하지 않는 세이브 버전입니다 (expected=%d, got=%d)" % [SAVE_VERSION, version])
		return false

	if not data.has("party") or not (data["party"] is Array) or (data["party"] as Array).is_empty():
		push_warning("SaveManager: 세이브 파일의 파티 데이터가 유효하지 않습니다.")
		return false

	if not party_manager.from_dict(data):
		push_warning("SaveManager: 파티 데이터 복원에 실패했습니다.")
		return false

	game_state.from_dict(data)
	return true


func delete_save() -> bool:
	if not has_save_file():
		return false
	var abs_path: String = ProjectSettings.globalize_path(save_path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	if err != OK:
		push_warning("SaveManager: 세이브 파일 삭제 실패 (err=%d)" % err)
		return false
	return true
