class_name StealSystem
extends RefCounted

## 2단계 훔치기 시스템: 1단계 장비해제(Disarm) -> 2단계 훔치기(Steal) (SPEC-10: C10).
## - 대상이 행동 불가 상태이상(수면·마비·석화·혼란·매료·공포)이면 저항 무시(확정 성공)
## - 탈취한 아이템은 대상 stealable_items에서 제거 후 PartyInventory.add_item()으로 직행

const BASE_DISARM_CHANCE_PCT: float = 45.0
const BASE_STEAL_CHANCE_PCT: float = 40.0
const MIN_CHANCE_PCT: float = 10.0
const MAX_CHANCE_PCT: float = 90.0


## 1단계: 장비해제 (성공 시 target.equipment_unlocked = true)
func attempt_disarm(
	thief: CombatUnit,
	target: CombatUnit,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if thief == null or target == null or not target.is_alive():
		return {
			"success": false,
			"already_unlocked": false,
			"bypassed_resist": false,
			"reason": "invalid_target",
		}

	if target.equipment_unlocked:
		return {
			"success": true,
			"already_unlocked": true,
			"bypassed_resist": false,
		}

	var bypassed: bool = StatusSystem.is_incapacitated_for_steal(target)
	var succeeded: bool = bypassed
	if not bypassed:
		var r: RandomNumberGenerator = rng if rng != null else _make_default_rng()
		var stat_diff: int = (thief.get_effective_agi() + thief.luc) - target.get_effective_agi()
		var chance: float = clampf(BASE_DISARM_CHANCE_PCT + float(stat_diff) * 2.0, MIN_CHANCE_PCT, MAX_CHANCE_PCT)
		succeeded = (r.randf() * 100.0) < chance

	if succeeded:
		target.equipment_unlocked = true

	return {
		"success": succeeded,
		"already_unlocked": false,
		"bypassed_resist": bypassed,
	}


## 2단계: 훔치기 (equipment_unlocked == true 필요, 성공 시 PartyInventory 직행)
func attempt_steal(
	thief: CombatUnit,
	target: CombatUnit,
	party_inventory: PartyInventory,
	rng: RandomNumberGenerator = null,
	data_db: DataDB = null
) -> Dictionary:
	if thief == null or target == null or not target.is_alive():
		return {
			"success": false,
			"bypassed_resist": false,
			"reason": "invalid_target",
		}

	if not target.equipment_unlocked:
		return {
			"success": false,
			"bypassed_resist": false,
			"reason": "equipment_locked",
		}

	if target.stealable_items.is_empty():
		return {
			"success": false,
			"bypassed_resist": false,
			"reason": "nothing_to_steal",
		}

	if party_inventory == null or not party_inventory.has_space(1):
		return {
			"success": false,
			"bypassed_resist": false,
			"reason": "inventory_full",
		}

	var bypassed: bool = StatusSystem.is_incapacitated_for_steal(target)
	var succeeded: bool = bypassed
	if not bypassed:
		var r: RandomNumberGenerator = rng if rng != null else _make_default_rng()
		var stat_diff: int = (thief.get_effective_agi() + thief.luc) - target.get_effective_agi()
		var chance: float = clampf(BASE_STEAL_CHANCE_PCT + float(stat_diff) * 2.0, MIN_CHANCE_PCT, MAX_CHANCE_PCT)
		succeeded = (r.randf() * 100.0) < chance

	if not succeeded:
		return {
			"success": false,
			"bypassed_resist": false,
			"reason": "resisted",
		}

	var stolen: Dictionary = target.stealable_items.pop_front() as Dictionary
	var item_id: String = String(stolen.get("item_id", ""))
	var qty: int = maxi(1, int(stolen.get("quantity", 1)))
	var identified: bool = bool(stolen.get("identified", false))
	var meta_raw: Variant = stolen.get("meta", {})
	var meta: Dictionary = (meta_raw as Dictionary).duplicate(true) if meta_raw is Dictionary else {}
	meta["stolen_from"] = target.unit_id

	var inst_id: String = ""
	if data_db != null and data_db.is_loaded() and data_db.has_item(item_id):
		var added_entry: Dictionary = party_inventory.add_item_instance(item_id, data_db, qty, identified, meta)
		inst_id = String(added_entry.get("instance_id", ""))
	else:
		inst_id = party_inventory.add_item(item_id, qty, identified, meta)
	if inst_id.is_empty():
		# 인벤토리 삽입 실패 시 원복
		target.stealable_items.push_front(stolen)
		return {
			"success": false,
			"bypassed_resist": bypassed,
			"reason": "inventory_add_failed",
		}

	return {
		"success": true,
		"item_id": item_id,
		"quantity": qty,
		"instance_id": inst_id,
		"bypassed_resist": bypassed,
	}


func _make_default_rng() -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.randomize()
	return r
