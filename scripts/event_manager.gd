class_name EventManager
extends Node

## 범용 던전 이벤트 디스패처.
## MapData의 층별 events 딕셔너리에서 이벤트를 조회하고 type별 핸들러를 실행한다.

const COLOR_MESSAGE: Color = Color(0.95, 0.95, 0.88)
const COLOR_STAIRS: Color = Color(0.62, 0.88, 1.0)
const COLOR_STUB: Color = Color(1.0, 0.84, 0.45)

@export var game_state: GameState
@export var message_log: MessageLogUI
@export var dungeon_builder: DungeonBuilder
@export var player_controller: PlayerController
@export var combat_manager: CombatManager
@export var screen_transition: ScreenTransitionManager


func try_trigger(floor_id: int, pos: Vector2i, trigger_type: String) -> bool:
	if game_state != null and game_state.is_transitioning:
		return false

	var event: Dictionary = MapData.get_event(floor_id, pos)
	if event.is_empty():
		return false

	if String(event.get("trigger", "")) != trigger_type:
		return false

	var event_id: String = String(event.get("id", ""))
	var is_once: bool = bool(event.get("once", false))

	if is_once and game_state != null and game_state.has_triggered_event(event_id):
		return false

	if is_once and game_state != null and not event_id.is_empty():
		game_state.mark_event_triggered(event_id)

	var event_type: String = String(event.get("type", ""))
	var data: Dictionary = event.get("data", {})

	match event_type:
		"message":
			_handle_message(data)
		"stairs":
			_handle_stairs(floor_id, data)
		"town_exit":
			_handle_town_exit(data)
		"encounter":
			_handle_encounter(data)
		"npc", "trap":
			_handle_unimplemented(event_id, event_type)
		_:
			_handle_unimplemented(event_id, event_type)

	return true


func _handle_message(data: Dictionary) -> void:
	var text: String = String(data.get("text", ""))
	if message_log != null and not text.is_empty():
		message_log.add_message(text, COLOR_MESSAGE)


func _handle_stairs(current_floor_id: int, data: Dictionary) -> void:
	var target_floor: int = int(data.get("target_floor", current_floor_id))
	if not MapData.has_floor(target_floor):
		push_warning("EventManager: 이동할 수 없는 층 ID입니다: %d" % target_floor)
		return

	var target_pos: Vector2i = data.get("target_pos", MapData.get_floor_start_pos(target_floor))
	var target_facing: int = int(data.get("target_facing", MapData.get_floor_start_facing(target_floor)))

	var do_floor_change: Callable = func() -> void:
		if game_state != null:
			game_state.set_floor(target_floor)

		if dungeon_builder != null:
			dungeon_builder.build_floor(target_floor)

		if player_controller != null:
			player_controller.teleport_to(target_pos, target_facing)

		if message_log != null:
			var floor_name: String = MapData.get_floor_name(target_floor)
			message_log.add_message("계단을 이용해 %s(으)로 이동했습니다." % floor_name, COLOR_STAIRS)

	if screen_transition != null:
		screen_transition.play(&"dungeon_floor_change", do_floor_change)
	else:
		do_floor_change.call()


func _handle_town_exit(data: Dictionary) -> void:
	var text: String = String(data.get("text", "지상의 트레보르의 마을로 귀환했습니다."))
	var do_exit: Callable = func() -> void:
		if message_log != null:
			message_log.add_message(text, COLOR_STAIRS)
		if game_state != null:
			game_state.set_mode(GameState.Mode.TOWN)

	if screen_transition != null:
		screen_transition.play(&"dungeon_to_town", do_exit)
	else:
		do_exit.call()


func _handle_encounter(data: Dictionary) -> void:
	if combat_manager == null:
		push_warning("EventManager: CombatManager가 연결되지 않았습니다.")
		return
	var enemies: Array = data.get("enemies", [])
	combat_manager.start_combat(enemies)


func _handle_unimplemented(event_id: String, event_type: String) -> void:
	var msg: String = "[미구현 이벤트] id=%s, type=%s" % [event_id, event_type]
	if message_log != null:
		message_log.add_message(msg, COLOR_STUB)
