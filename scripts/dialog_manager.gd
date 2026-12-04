class_name DialogManager
extends Node

## 하이브리드 대사 시스템 매니저.
## 대사 흐름·화자·표정·선택지·액션은 res://data/dialogs/<group_id>.json에서 로드하고,
## 실제 표시 텍스트는 LocalizationManager(dialog_strings.csv / ui_strings.csv)로 번역한다.

signal dialog_started(group_id: String)
signal dialog_node_changed(node_data: Dictionary)
signal dialog_finished(group_id: String, end_action: Dictionary)

const DEFAULT_DIALOG_DIR: String = "res://data/dialogs"
const COLOR_GOLD_LOG: Color = Color(1.0, 0.86, 0.34)

@export var game_state: GameState
@export var party_manager: PartyManager
@export var combat_manager: CombatManager
@export var message_log: MessageLogUI
@export var dialog_dir: String = DEFAULT_DIALOG_DIR

var _active: bool = false
var _group_id: String = ""
var _nodes: Dictionary = {}
var _current_node_id: String = ""
var _current_node: Dictionary = {}
var _pending_end_action: Dictionary = {}


func is_dialog_active() -> bool:
	return _active


func get_current_group_id() -> String:
	return _group_id


func get_current_node() -> Dictionary:
	return _current_node


func get_available_choices() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _active:
		return result

	var raw_choices: Variant = _current_node.get("choices", [])
	if not (raw_choices is Array):
		return result

	for item: Variant in (raw_choices as Array):
		if not (item is Dictionary):
			continue
		var choice: Dictionary = item as Dictionary
		var cond_flag: String = String(choice.get("condition_flag", ""))
		if not cond_flag.is_empty():
			if game_state == null or not game_state.has_triggered_event(cond_flag):
				continue
		result.append(choice)
	return result


func start_dialog(group_id: String, start_node: String = "start") -> bool:
	if _active:
		push_warning("DialogManager: 이미 대사가 진행 중입니다 ('%s')." % _group_id)
		return false
	if game_state != null and game_state.is_transitioning:
		return false
	if group_id.is_empty():
		push_warning("DialogManager: group_id가 비어 있습니다.")
		return false

	var path: String = "%s/%s.json" % [dialog_dir, group_id]
	if not FileAccess.file_exists(path):
		push_warning("DialogManager: 대사 JSON 파일을 찾을 수 없습니다: %s" % path)
		return false

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("DialogManager: 대사 JSON 파일을 열 수 없습니다: %s" % path)
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(raw_text) != OK or not (json.data is Dictionary):
		push_warning("DialogManager: 대사 JSON 파싱 실패: %s (%s)" % [path, json.get_error_message()])
		return false

	var doc: Dictionary = json.data as Dictionary
	var nodes_raw: Variant = doc.get("nodes", null)
	if not (nodes_raw is Dictionary):
		push_warning("DialogManager: 대사 JSON에 'nodes' 딕셔너리가 없습니다: %s" % path)
		return false

	var nodes_dict: Dictionary = nodes_raw as Dictionary
	if not nodes_dict.has(start_node):
		push_warning("DialogManager: 시작 노드 '%s'를 찾을 수 없습니다: %s" % [start_node, path])
		return false

	_active = true
	_group_id = group_id
	_nodes = nodes_dict
	_pending_end_action = {}

	dialog_started.emit(group_id)
	_enter_node(start_node)
	return true


func advance() -> void:
	if not _active:
		return
	if not get_available_choices().is_empty():
		return

	_execute_actions(_current_node.get("actions", []))

	var next_val: Variant = _current_node.get("next", null)
	if next_val == null or String(next_val).is_empty():
		_finish_dialog()
	else:
		_enter_node(String(next_val))


func select_choice(choice_index: int) -> void:
	if not _active:
		return

	var choices: Array[Dictionary] = get_available_choices()
	if choice_index < 0 or choice_index >= choices.size():
		return

	var choice: Dictionary = choices[choice_index]
	_execute_actions(_current_node.get("actions", []))
	_execute_actions(choice.get("actions", []))

	var next_val: Variant = choice.get("next", null)
	if next_val == null or String(next_val).is_empty():
		_finish_dialog()
	else:
		_enter_node(String(next_val))


func _enter_node(node_id: String) -> void:
	if not _nodes.has(node_id):
		push_warning("DialogManager: 존재하지 않는 노드 '%s' (group=%s) — 대사를 종료합니다." % [node_id, _group_id])
		_finish_dialog()
		return

	var raw_node: Variant = _nodes[node_id]
	if not (raw_node is Dictionary):
		push_warning("DialogManager: 노드 '%s' 형식이 잘못되었습니다 (group=%s)." % [node_id, _group_id])
		_finish_dialog()
		return

	_current_node_id = node_id
	_current_node = raw_node as Dictionary
	dialog_node_changed.emit(_current_node)


func _execute_actions(actions_raw: Variant) -> void:
	if not (actions_raw is Array):
		return

	for item: Variant in (actions_raw as Array):
		if not (item is Dictionary):
			continue
		var act: Dictionary = item as Dictionary
		var act_type: String = String(act.get("type", ""))
		match act_type:
			"set_flag":
				var flag_id: String = String(act.get("flag", ""))
				if game_state != null and not flag_id.is_empty():
					game_state.mark_event_triggered(flag_id)
			"give_gold":
				var amount: int = int(act.get("amount", 0))
				if party_manager != null and amount > 0:
					party_manager.add_gold(amount)
					if message_log != null:
						message_log.add_message(
							LocalizationManager.t("EVENT_GOLD_GAINED", {"gold": amount}),
							COLOR_GOLD_LOG
						)
			"start_encounter":
				_pending_end_action = act.duplicate(true)
			_:
				push_warning("DialogManager: 알 수 없는 대사 액션 타입입니다: '%s'" % act_type)


func _finish_dialog() -> void:
	var finished_group: String = _group_id
	var end_action: Dictionary = _pending_end_action.duplicate(true)

	_active = false
	_group_id = ""
	_nodes = {}
	_current_node_id = ""
	_current_node = {}
	_pending_end_action = {}

	# start_encounter 액션이 예약되어 있으면 dialog_finished 전에 전투 모드로 진입시켜
	# EventManager가 Mode.EXPLORE로 덮어쓰지 않도록 보장한다.
	if String(end_action.get("type", "")) == "start_encounter" and combat_manager != null:
		var enemies_raw: Variant = end_action.get("enemies", [])
		var enemies_arr: Array = enemies_raw as Array if enemies_raw is Array else []
		combat_manager.start_combat(enemies_arr)

	dialog_finished.emit(finished_group, end_action)
