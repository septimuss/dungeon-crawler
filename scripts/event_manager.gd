class_name EventManager
extends Node

## 범용 던전 이벤트 디스패처.
## MapData의 층별 events 딕셔너리에서 이벤트를 조회하고 type별 핸들러를 실행한다.

const COLOR_MESSAGE: Color = Color(0.95, 0.95, 0.88)
const COLOR_STAIRS: Color = Color(0.62, 0.88, 1.0)
const COLOR_STUB: Color = Color(1.0, 0.84, 0.45)
const COLOR_REWARD: Color = Color(0.76, 0.96, 0.68)
const COLOR_LOCKED: Color = Color(0.98, 0.72, 0.56)

@export var game_state: GameState
@export var party_manager: PartyManager
@export var message_log: MessageLogUI
@export var dungeon_builder: DungeonBuilder
@export var player_controller: PlayerController
@export var combat_manager: CombatManager
@export var screen_transition: ScreenTransitionManager
@export var dialog_manager: DialogManager


## SPEC-29: 이동 가능 여부 판정 (잠긴 문/통로가 해금되지 않았다면 진입 차단)
func can_enter_tile(floor_id: int, grid_pos: Vector2i) -> bool:
	var event: Dictionary = MapData.get_event(floor_id, grid_pos)
	if event.is_empty():
		return true
	if String(event.get("type", "")) != "locked_door":
		return true
	var event_id: String = String(event.get("id", ""))
	if game_state != null and game_state.get_event_state(event_id) == "unlocked":
		return true
	return false


func try_trigger(floor_id: int, pos: Vector2i, trigger_type: String) -> bool:
	if game_state != null and game_state.is_transitioning:
		return false

	var event: Dictionary = MapData.get_event(floor_id, pos)
	if event.is_empty():
		return false

	var event_type: String = String(event.get("type", ""))
	if not _matches_trigger(event, event_type, trigger_type):
		return false

	var event_id: String = String(event.get("id", ""))
	var is_once: bool = bool(event.get("once", false))

	if event_type == "locked_door" and game_state != null and game_state.get_event_state(event_id) == "unlocked":
		return false

	if is_once and game_state != null and game_state.has_triggered_event(event_id):
		return false

	var data: Dictionary = event.get("data", {}) if event.get("data", null) is Dictionary else {}

	# SPEC-29: 타입 분기 이전 공통 선행 조건 검사 (이미 개봉된 상자·고갈된 샘은 전용 안내 메시지 경로로 통과)
	var conditions_raw: Variant = event.get("conditions", null)
	if conditions_raw is Dictionary and not (conditions_raw as Dictionary).is_empty():
		var skip_conditions: bool = (
			(event_type == "chest" and game_state != null and game_state.get_event_state(event_id) == "opened")
			or (event_type == "healing_spring" and _is_healing_spring_depleted(event_id, data))
		)
		if not skip_conditions:
			var pm: PartyManager = _resolve_party_manager()
			var inv: PartyInventory = pm.party_inventory if pm != null else null
			var cond_dict: Dictionary = conditions_raw as Dictionary
			var cond_res: Dictionary = EventConditionEvaluator.evaluate(cond_dict, game_state, inv)
			if not bool(cond_res.get("passed", true)):
				var explicit_fail_key: String = String(cond_dict.get("fail_text_key", "")).strip_edges()
				var fail_key: String = explicit_fail_key
				if fail_key.is_empty():
					if event_type == "locked_door":
						fail_key = String(data.get("locked_text_key", "EVENT_DOOR_LOCKED")).strip_edges()
						if fail_key.is_empty():
							fail_key = "EVENT_DOOR_LOCKED"
					else:
						fail_key = String(cond_res.get("fail_text_key", "EVENT_CONDITION_LOCKED"))
				_log_localized(fail_key, COLOR_LOCKED)
				return true

	if event_type == "dialog":
		return _handle_dialog(event_id, is_once, event, data)
	if event_type == "chest":
		return _handle_chest(event_id, event, data)
	if event_type == "locked_door":
		return _handle_locked_door(event_id, event, data)
	if event_type == "healing_spring":
		return _handle_healing_spring(event_id, event, data)

	if is_once and not event_id.is_empty():
		if game_state != null:
			game_state.mark_event_triggered(event_id)
		_hide_event_prop_if_configured(event_id, event)

	match event_type:
		"message":
			_handle_message(data)
		"stairs":
			_handle_stairs(floor_id, data)
		"town_exit":
			_handle_town_exit(floor_id, data)
		"encounter":
			_handle_encounter(data)
		"npc", "trap":
			_handle_unimplemented(event_id, event_type)
		_:
			_handle_unimplemented(event_id, event_type)

	return true


func _matches_trigger(event: Dictionary, event_type: String, trigger_type: String) -> bool:
	var primary_trigger: String = String(event.get("trigger", "")).strip_edges()
	if primary_trigger == trigger_type:
		return true
	var multi_raw: Variant = event.get("triggers", null)
	if multi_raw is Array:
		for item: Variant in (multi_raw as Array):
			if String(item).strip_edges() == trigger_type:
				return true
	if event_type == "locked_door" and trigger_type in ["on_interact", "on_bump"]:
		if primary_trigger.is_empty() or primary_trigger in ["on_interact", "on_bump"]:
			return true
	return false


func _resolve_party_manager() -> PartyManager:
	if party_manager != null:
		return party_manager
	var parent_node: Node = get_parent()
	if parent_node != null:
		var pm_node: Node = parent_node.get_node_or_null("PartyManager")
		if pm_node is PartyManager:
			return pm_node as PartyManager
	return null


func _resolve_data_db() -> DataDB:
	if game_state != null and game_state.data_db != null:
		if not game_state.data_db.is_loaded():
			game_state.data_db.load_all()
		if game_state.data_db.is_loaded():
			return game_state.data_db
	var fallback_db: DataDB = DataDB.new()
	if fallback_db.load_all() == OK:
		return fallback_db
	return null


func _translate(key: String, params: Dictionary = {}) -> String:
	if key.is_empty():
		return ""
	if LocalizationManager != null:
		return LocalizationManager.t(key, params)
	return key


func _log_localized(key: String, color: Color, params: Dictionary = {}) -> void:
	if message_log == null or key.is_empty():
		return
	message_log.add_message(_translate(key, params), color)


func _compute_needed_inventory_slots(items_list: Array, inv: PartyInventory, db: DataDB) -> int:
	var needed: int = 0
	var planned_stacks: Dictionary = {}
	for raw_item: Variant in items_list:
		if not (raw_item is Dictionary):
			continue
		var spec: Dictionary = raw_item as Dictionary
		var item_id: String = String(spec.get("item_id", "")).strip_edges()
		var qty: int = maxi(1, int(spec.get("quantity", 1)))
		if item_id.is_empty() or qty <= 0:
			continue
		var ident: bool = bool(spec.get("identified", spec.get("is_identified", true)))
		var stackable: bool = false
		if db != null and db.is_loaded() and db.has_item(item_id):
			var item_def: Dictionary = db.get_item(item_id)
			stackable = bool(item_def.get("stackable", false))
		if stackable:
			var stack_key: String = "%s|%s" % [item_id, str(ident)]
			if planned_stacks.has(stack_key):
				continue
			var has_existing_stack: bool = false
			if inv != null:
				for existing: Dictionary in inv.find_items_by_id(item_id):
					if bool(existing.get("is_identified", existing.get("identified", true))) == ident:
						has_existing_stack = true
						break
			if not has_existing_stack:
				needed += 1
				planned_stacks[stack_key] = true
		else:
			needed += qty
	return needed


func _handle_chest(event_id: String, event: Dictionary, data: Dictionary) -> bool:
	if game_state != null and game_state.get_event_state(event_id) == "opened":
		var empty_key: String = String(data.get("empty_text_key", "EVENT_CHEST_ALREADY_OPENED")).strip_edges()
		if empty_key.is_empty():
			empty_key = "EVENT_CHEST_ALREADY_OPENED"
		_log_localized(empty_key, COLOR_MESSAGE)
		return true

	var pm: PartyManager = _resolve_party_manager()
	var inv: PartyInventory = pm.party_inventory if pm != null else null
	var db: DataDB = _resolve_data_db()
	var raw_items: Variant = data.get("items", [])
	var items_list: Array = raw_items as Array if raw_items is Array else []

	if not items_list.is_empty():
		var needed_slots: int = _compute_needed_inventory_slots(items_list, inv, db)
		if inv == null or (needed_slots > 0 and not inv.has_space(needed_slots)):
			_log_localized("EVENT_CHEST_INVENTORY_FULL", COLOR_LOCKED)
			return true

	var gold: int = maxi(0, int(data.get("gold", 0)))
	if gold > 0 and pm != null:
		pm.add_gold(gold)

	var obtained_names: Array[String] = []
	for raw_item: Variant in items_list:
		if not (raw_item is Dictionary):
			continue
		var spec: Dictionary = raw_item as Dictionary
		var item_id: String = String(spec.get("item_id", "")).strip_edges()
		var qty: int = maxi(1, int(spec.get("quantity", 1)))
		if item_id.is_empty() or qty <= 0 or inv == null:
			continue
		var ident: bool = bool(spec.get("identified", spec.get("is_identified", true)))
		var added: Dictionary = inv.add_item_instance(item_id, db, qty, ident)
		if not added.is_empty():
			var display_name: String = item_id
			if db != null and db.is_loaded() and db.has_item(item_id):
				var item_def: Dictionary = db.get_item(item_id)
				var name_key: String = (
					String(item_def.get("name_key", ""))
					if ident
					else String(item_def.get("unidentified_name_key", item_def.get("name_key", "")))
				)
				if not name_key.is_empty():
					display_name = _translate(name_key)
			if qty > 1:
				display_name = "%s x%d" % [display_name, qty]
			obtained_names.append(display_name)

	if game_state != null and not event_id.is_empty():
		game_state.set_event_state(event_id, "opened")
		game_state.mark_event_triggered(event_id)
	if dungeon_builder != null and not event_id.is_empty():
		dungeon_builder.set_event_prop_state(event_id, "opened")
	_hide_event_prop_if_configured(event_id, event)

	var open_text_key: String = String(data.get("open_text_key", "")).strip_edges()
	if not open_text_key.is_empty():
		_log_localized(open_text_key, COLOR_REWARD)
	elif gold <= 0 and obtained_names.is_empty():
		_log_localized("EVENT_CHEST_OPENED_EMPTY", COLOR_MESSAGE)
	else:
		if gold > 0:
			_log_localized("EVENT_CHEST_OPENED_GOLD", COLOR_REWARD, {"gold": gold})
		for item_label: String in obtained_names:
			_log_localized("EVENT_CHEST_OPENED_ITEM", COLOR_REWARD, {"item": item_label})

	return true


func _handle_locked_door(event_id: String, event: Dictionary, data: Dictionary) -> bool:
	var conditions_raw: Variant = event.get("conditions", {})
	var conditions: Dictionary = conditions_raw as Dictionary if conditions_raw is Dictionary else {}
	var key_item_id: String = String(conditions.get("required_item_id", data.get("key_item_id", ""))).strip_edges()
	var key_qty: int = maxi(1, int(conditions.get("required_item_qty", 1)))

	if bool(data.get("consume_key", false)) and not key_item_id.is_empty():
		var pm: PartyManager = _resolve_party_manager()
		if pm != null and pm.party_inventory != null:
			pm.party_inventory.consume_stackable(key_item_id, key_qty)

	if game_state != null and not event_id.is_empty():
		game_state.set_event_state(event_id, "unlocked")
		game_state.mark_event_triggered(event_id)
	if dungeon_builder != null and not event_id.is_empty():
		dungeon_builder.set_event_prop_state(event_id, "unlocked")
	_hide_event_prop_if_configured(event_id, event)

	var unlock_key: String = String(data.get("unlock_text_key", "EVENT_DOOR_UNLOCKED")).strip_edges()
	if unlock_key.is_empty():
		unlock_key = "EVENT_DOOR_UNLOCKED"
	_log_localized(unlock_key, COLOR_REWARD)
	return true


func _is_healing_spring_depleted(event_id: String, data: Dictionary) -> bool:
	var max_uses: int = int(data.get("max_uses", 0))
	if max_uses <= 0 or game_state == null or event_id.is_empty():
		return false
	if game_state.get_event_state(event_id) == "depleted":
		return true
	return game_state.get_event_counter(event_id) >= max_uses


func _handle_healing_spring(event_id: String, event: Dictionary, data: Dictionary) -> bool:
	if _is_healing_spring_depleted(event_id, data):
		var dep_key: String = String(data.get("depleted_text_key", "EVENT_SPRING_DEPLETED")).strip_edges()
		if dep_key.is_empty():
			dep_key = "EVENT_SPRING_DEPLETED"
		_log_localized(dep_key, COLOR_MESSAGE)
		return true

	var pm: PartyManager = _resolve_party_manager()
	if pm != null:
		var heal_mode: String = String(data.get("heal_mode", "alive_full")).strip_edges().to_lower()
		match heal_mode:
			"hp_only":
				for member: CharacterData in pm.get_alive_members():
					member.chp = member.mhp
				pm.party_updated.emit()
			"all_with_revive":
				pm.heal_all()
			_:
				pm.heal_alive_members()
				pm.party_updated.emit()

	var max_uses: int = int(data.get("max_uses", 0))
	if max_uses > 0 and game_state != null and not event_id.is_empty():
		var new_count: int = game_state.increment_event_counter(event_id, 1)
		if new_count >= max_uses:
			game_state.set_event_state(event_id, "depleted")
			game_state.mark_event_triggered(event_id)
			if dungeon_builder != null:
				dungeon_builder.set_event_prop_state(event_id, "depleted")
			_hide_event_prop_if_configured(event_id, event)

	var heal_key: String = String(data.get("heal_text_key", "EVENT_SPRING_HEALED")).strip_edges()
	if heal_key.is_empty():
		heal_key = "EVENT_SPRING_HEALED"
	_log_localized(heal_key, COLOR_REWARD)
	return true


func _handle_dialog(event_id: String, is_once: bool, event: Dictionary, data: Dictionary) -> bool:
	if dialog_manager == null:
		push_warning("EventManager: DialogManager가 연결되지 않았습니다.")
		return false

	var dialog_id: String = String(data.get("dialog_id", event.get("dialog_id", "")))
	if not dialog_manager.start_dialog(dialog_id):
		return false

	if game_state != null:
		game_state.set_mode(GameState.Mode.EVENT)

	_await_dialog_completion(event_id, is_once, event)
	return true


func _await_dialog_completion(event_id: String, is_once: bool, event: Dictionary) -> void:
	if dialog_manager == null:
		return
	await dialog_manager.dialog_finished
	if not is_inside_tree():
		return
	if is_once and not event_id.is_empty():
		if game_state != null:
			game_state.mark_event_triggered(event_id)
		_hide_event_prop_if_configured(event_id, event)
	# 대사 액션이 COMBAT/TOWN 또는 화면 전환으로 넘어가지 않았다면 EXPLORE 복귀
	if game_state != null and game_state.current_mode == GameState.Mode.EVENT and not game_state.is_transitioning:
		game_state.set_mode(GameState.Mode.EXPLORE)


func _hide_event_prop_if_configured(event_id: String, event: Dictionary) -> void:
	if dungeon_builder == null or event_id.is_empty():
		return
	if bool(event.get("hide_when_triggered", false)):
		dungeon_builder.set_event_prop_visible(event_id, false)


func _handle_message(data: Dictionary) -> void:
	var text_key: String = String(data.get("text", ""))
	if message_log != null and not text_key.is_empty():
		message_log.add_message(LocalizationManager.t(text_key), COLOR_MESSAGE)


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
			message_log.add_message(
				LocalizationManager.t("EVENT_STAIRS_MOVE", {"floor": floor_name}),
				COLOR_STAIRS
			)

	if screen_transition != null:
		screen_transition.play(&"dungeon_floor_change", do_floor_change)
	else:
		do_floor_change.call()


func _handle_town_exit(floor_id: int, data: Dictionary) -> void:
	var target_town_key: String = String(data.get("target_town_key", "TOWN_TREBOR_NAME"))
	var custom_text_key: String = String(data.get("text", ""))
	var do_exit: Callable = func() -> void:
		if message_log != null:
			if not custom_text_key.is_empty():
				message_log.add_message(LocalizationManager.t(custom_text_key), COLOR_STAIRS)
			else:
				var dungeon_name: String = LocalizationManager.t(MapData.get_dungeon_name_key(floor_id))
				var town_name: String = LocalizationManager.t(target_town_key)
				message_log.add_message(
					LocalizationManager.t("EVENT_DUNGEON_RETURN", {
						"dungeon": dungeon_name,
						"town": town_name,
					}),
					COLOR_STAIRS
				)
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
	var msg: String = LocalizationManager.t("EVENT_UNIMPLEMENTED", {"id": event_id, "type": event_type})
	if message_log != null:
		message_log.add_message(msg, COLOR_STUB)
