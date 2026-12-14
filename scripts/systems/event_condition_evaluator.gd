class_name EventConditionEvaluator
extends RefCounted

## SPEC-29: 순수 RefCounted 이벤트 선행 조건 판정기.
## SceneTree에 의존하지 않으며 EventManager와 헤드리스 단위 테스트가 동일 로직을 공유한다.

const DEFAULT_FAIL_KEY_MISSING_ITEM: String = "EVENT_CONDITION_MISSING_ITEM"
const DEFAULT_FAIL_KEY_LOCKED: String = "EVENT_CONDITION_LOCKED"


static func evaluate(
	conditions: Dictionary,
	game_state: GameState,
	party_inventory: PartyInventory
) -> Dictionary:
	if conditions.is_empty():
		return _make_result(true, "", "", "")

	var custom_fail_key: String = String(conditions.get("fail_text_key", "")).strip_edges()

	# 1. 필수 보유 아이템 검사
	var req_item_id: String = String(conditions.get("required_item_id", "")).strip_edges()
	if not req_item_id.is_empty():
		var req_qty: int = maxi(1, int(conditions.get("required_item_qty", 1)))
		var owned_qty: int = 0
		if party_inventory != null:
			var matched: Array[Dictionary] = party_inventory.find_items_by_id(req_item_id)
			for entry: Dictionary in matched:
				owned_qty += maxi(1, int(entry.get("quantity", 1)))
		if owned_qty < req_qty:
			var fail_key: String = custom_fail_key if not custom_fail_key.is_empty() else DEFAULT_FAIL_KEY_MISSING_ITEM
			return _make_result(false, "missing_item", fail_key, req_item_id)

	# 2. 선행 트리거 이벤트 검사
	var req_event_id: String = String(conditions.get("required_event_id", "")).strip_edges()
	if not req_event_id.is_empty():
		var triggered: bool = game_state != null and game_state.has_triggered_event(req_event_id)
		if not triggered:
			var fail_key: String = custom_fail_key if not custom_fail_key.is_empty() else DEFAULT_FAIL_KEY_LOCKED
			return _make_result(false, "missing_event", fail_key, "")

	# 3. 선행 이벤트 다단계 상태 일치 검사
	var req_state_raw: Variant = conditions.get("required_event_state", null)
	if req_state_raw is Dictionary:
		var req_state: Dictionary = req_state_raw as Dictionary
		var target_ev_id: String = String(req_state.get("event_id", "")).strip_edges()
		if not target_ev_id.is_empty():
			var expected_state: String = String(req_state.get("state", "default")).strip_edges()
			if expected_state.is_empty():
				expected_state = "default"
			var actual_state: String = game_state.get_event_state(target_ev_id) if game_state != null else "default"
			if actual_state != expected_state:
				var fail_key: String = custom_fail_key if not custom_fail_key.is_empty() else DEFAULT_FAIL_KEY_LOCKED
				return _make_result(false, "wrong_state", fail_key, "")

	# 4. 금지 이벤트(이미 발동 시 차단) 검사
	var forbidden_event_id: String = String(conditions.get("forbidden_event_id", "")).strip_edges()
	if not forbidden_event_id.is_empty():
		if game_state != null and game_state.has_triggered_event(forbidden_event_id):
			var fail_key: String = custom_fail_key if not custom_fail_key.is_empty() else DEFAULT_FAIL_KEY_LOCKED
			return _make_result(false, "forbidden_event", fail_key, "")

	return _make_result(true, "", "", "")


static func _make_result(
	passed: bool,
	reason: String,
	fail_text_key: String,
	missing_item_id: String
) -> Dictionary:
	return {
		"passed": passed,
		"reason": reason,
		"fail_text_key": fail_text_key,
		"missing_item_id": missing_item_id,
	}
