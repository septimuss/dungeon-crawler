class_name SaveManager
extends Node

## user://save.json 기반 JSON 저장/불러오기/삭제 관리자 (v2).
## - 파티 상태(1~6인, 6축 스탯/BP/전직/주문 슬롯/생사), 파티 공유 인벤토리, 골드, 오토맵, 이벤트 기록 직렬화
## - 구버전(v1) 세이브 무손실 마이그레이션 지원
## - SPEC-10 전멸 처리용 필드 진입 스냅샷 훅(save_field_entry_snapshot / restore_field_entry_snapshot) 제공

const DEFAULT_SAVE_PATH: String = "user://save.json"
const DEFAULT_SNAPSHOT_PATH: String = "user://field_snapshot.json"
const SAVE_VERSION: int = 2
const MIN_SUPPORTED_VERSION: int = 1

@export var save_path: String = DEFAULT_SAVE_PATH
@export var snapshot_path: String = DEFAULT_SNAPSHOT_PATH
@export var party_manager: PartyManager
@export var game_state: GameState
@export var audio_manager: AudioManager

var _field_entry_snapshot: Dictionary = {}
var _last_loaded_audio_settings: Dictionary = AudioConfig.make_default_audio_settings()


func has_save_file() -> bool:
	return FileAccess.file_exists(save_path)


func to_dict() -> Dictionary:
	if party_manager == null or game_state == null:
		push_warning("SaveManager: PartyManager 또는 GameState가 연결되지 않았습니다.")
		return {}

	var party_data: Dictionary = party_manager.to_dict()
	var state_data: Dictionary = game_state.to_dict()
	var am: AudioManager = _resolve_audio_manager()
	var audio_data: Dictionary = am.to_dict() if am != null else _last_loaded_audio_settings.duplicate(true)

	return {
		"version": SAVE_VERSION,
		"gold": party_data.get("gold", PartyManager.STARTING_GOLD),
		"party": party_data.get("party", []),
		"reserve_members": party_data.get("reserve_members", []),
		"party_inventory": party_data.get("party_inventory", {}),
		"camp_auto_heal_rule": party_data.get("camp_auto_heal_rule", {}),
		"explored_tiles": state_data.get("explored_tiles", {}),
		"triggered_events": state_data.get("triggered_events", []),
		"event_states": state_data.get("event_states", {}),
		"event_counters": state_data.get("event_counters", {}),
		"audio_settings": audio_data,
	}


func from_dict(data: Dictionary) -> bool:
	if party_manager == null or game_state == null:
		push_warning("SaveManager: PartyManager 또는 GameState가 연결되지 않았습니다.")
		return false

	var version: int = int(data.get("version", -1))
	if version < MIN_SUPPORTED_VERSION or version > SAVE_VERSION:
		push_warning(
			"SaveManager: 지원하지 않는 세이브 버전입니다 (supported=%d..%d, got=%d)"
			% [MIN_SUPPORTED_VERSION, SAVE_VERSION, version]
		)
		return false

	var has_valid_member: bool = false
	if data.has("party") and data["party"] is Array:
		for entry: Variant in (data["party"] as Array):
			if entry is Dictionary:
				has_valid_member = true
				break
	if not has_valid_member:
		push_warning("SaveManager: 세이브 파일의 파티 데이터가 유효하지 않습니다.")
		return false

	# v1 -> v2 마이그레이션: CharacterData.from_dict() 및 PartyManager.from_dict()가 누락 필드를 안전 기본값으로 채움
	if not party_manager.from_dict(data):
		push_warning("SaveManager: 파티 데이터 복원에 실패했습니다.")
		return false

	game_state.from_dict(data)

	# SPEC-14: audio_settings 복원 (구버전 세이브 누락 시 기본값 8, 8 안전 폴백)
	_last_loaded_audio_settings = AudioConfig.normalize_audio_settings(data.get("audio_settings", null))
	var am: AudioManager = _resolve_audio_manager()
	if am != null:
		am.apply_volumes(
			int(_last_loaded_audio_settings["bgm_volume"]),
			int(_last_loaded_audio_settings["sfx_volume"])
		)
	return true


func get_last_loaded_audio_settings() -> Dictionary:
	return _last_loaded_audio_settings.duplicate(true)


func _resolve_audio_manager() -> AudioManager:
	if audio_manager != null:
		return audio_manager
	var parent_node: Node = get_parent()
	if parent_node != null:
		var found: Node = parent_node.get_node_or_null("AudioManager")
		if found is AudioManager:
			return found as AudioManager
	return null


func save_game() -> bool:
	var payload: Dictionary = to_dict()
	if payload.is_empty():
		return false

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

	return from_dict(parsed as Dictionary)


func delete_save() -> bool:
	if not has_save_file():
		return false
	var abs_path: String = ProjectSettings.globalize_path(save_path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	if err != OK:
		push_warning("SaveManager: 세이브 파일 삭제 실패 (err=%d)" % err)
		return false
	return true


## SPEC-10 전멸 복귀용 필드 진입 스냅샷 저장 (메모리 깊은 복사 + 선택적 디스크 저장)
func save_field_entry_snapshot(persist_to_disk: bool = false) -> void:
	var payload: Dictionary = to_dict()
	if payload.is_empty():
		return
	_field_entry_snapshot = payload.duplicate(true)

	if persist_to_disk and not snapshot_path.is_empty():
		var file: FileAccess = FileAccess.open(snapshot_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(_field_entry_snapshot, "\t"))
			file.close()


func has_field_entry_snapshot() -> bool:
	if not _field_entry_snapshot.is_empty():
		return true
	return not snapshot_path.is_empty() and FileAccess.file_exists(snapshot_path)


func restore_field_entry_snapshot() -> bool:
	if not _field_entry_snapshot.is_empty():
		return from_dict(_field_entry_snapshot.duplicate(true))

	if not snapshot_path.is_empty() and FileAccess.file_exists(snapshot_path):
		var file: FileAccess = FileAccess.open(snapshot_path, FileAccess.READ)
		if file != null:
			var raw_text: String = file.get_as_text()
			file.close()
			var json: JSON = JSON.new()
			if json.parse(raw_text) == OK and json.data is Dictionary:
				_field_entry_snapshot = (json.data as Dictionary).duplicate(true)
				return from_dict(_field_entry_snapshot.duplicate(true))

	return false


func clear_field_entry_snapshot(delete_disk_file: bool = false) -> void:
	_field_entry_snapshot.clear()
	if delete_disk_file and not snapshot_path.is_empty() and FileAccess.file_exists(snapshot_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(snapshot_path))
