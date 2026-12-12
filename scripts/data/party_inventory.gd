class_name PartyInventory
extends RefCounted

## 파티 전체가 공유하는 단일 인벤토리 컨테이너 (SPEC-08 + SPEC-13 I08 확장).
## - 장비류(stackable == false): 고유 instance_id를 가진 독립 인스턴스로 관리
##   (is_identified, is_cursed_active, forged_mods, ap_remaining 상태 보유)
## - 소모품/재료류(stackable == true): item_id + 감정 여부 기준 quantity 합산 스택 관리
## - 기존 SPEC-08 API(add_item/remove_item/get_item/identified/meta) 100% 하위 호환 유지

signal inventory_changed()

const DEFAULT_MAX_CAPACITY: int = 100

var max_capacity: int = DEFAULT_MAX_CAPACITY
var items: Array[Dictionary] = []

var _next_instance_seq: int = 1


## 레거시/직접 삽입 API (SPEC-08 호환: 항상 새 슬롯으로 추가하고 instance_id 반환)
func add_item(
	item_id: String,
	quantity: int = 1,
	identified: bool = true,
	meta: Dictionary = {}
) -> String:
	if item_id.strip_edges().is_empty() or quantity <= 0:
		return ""
	if not has_space(1):
		return ""

	var instance_id: String = _generate_instance_id()
	var entry: Dictionary = _make_entry(instance_id, item_id, quantity, identified, false, {}, 0, meta)
	items.append(entry)
	inventory_changed.emit()
	return instance_id


## SPEC-13 I08: 마스터 DB 기준 독립 장비 인스턴스 / 스택형 소모품 통합 추가 API.
func add_item_instance(
	item_id: String,
	data_db: DataDB,
	quantity: int = 1,
	is_identified: bool = true,
	meta: Dictionary = {}
) -> Dictionary:
	var clean_id: String = item_id.strip_edges()
	if clean_id.is_empty() or quantity <= 0:
		return {}

	var item_def: Dictionary = {}
	if data_db != null and data_db.is_loaded() and data_db.has_item(clean_id):
		item_def = data_db.get_item(clean_id)

	var stackable: bool = bool(item_def.get("stackable", false))
	var max_ap: int = maxi(0, int(item_def.get("max_ap", 0)))

	if stackable:
		for existing: Dictionary in items:
			if String(existing.get("item_id", "")) == clean_id and bool(existing.get("is_identified", existing.get("identified", true))) == is_identified:
				existing["quantity"] = maxi(1, int(existing.get("quantity", 1))) + quantity
				inventory_changed.emit()
				return existing
		if not has_space(1):
			return {}
		var stack_inst_id: String = _generate_instance_id()
		var stack_entry: Dictionary = _make_entry(stack_inst_id, clean_id, quantity, is_identified, false, {}, max_ap, meta)
		items.append(stack_entry)
		inventory_changed.emit()
		return stack_entry

	# 비스택형 장비: 수량만큼 고유 instance_id 독립 인스턴스 생성
	if not has_space(quantity):
		return {}

	var first_entry: Dictionary = {}
	for _i: int in range(quantity):
		var eq_inst_id: String = _generate_instance_id()
		var eq_entry: Dictionary = _make_entry(eq_inst_id, clean_id, 1, is_identified, false, {}, max_ap, meta)
		items.append(eq_entry)
		if first_entry.is_empty():
			first_entry = eq_entry

	inventory_changed.emit()
	return first_entry


## 기존 독립 인스턴스(해제된 장비 등)를 상태(forged_mods/ap_remaining/is_identified) 그대로 인벤토리에 반환.
func add_existing_instance(instance: Dictionary) -> bool:
	if instance.is_empty():
		return false
	var item_id: String = String(instance.get("item_id", "")).strip_edges()
	if item_id.is_empty():
		return false
	if not has_space(1):
		return false

	var inst_id: String = String(instance.get("instance_id", ""))
	if inst_id.is_empty() or not get_instance(inst_id).is_empty():
		inst_id = _generate_instance_id()
	else:
		var parsed_seq: int = _extract_seq_number(inst_id)
		if parsed_seq >= _next_instance_seq:
			_next_instance_seq = parsed_seq + 1

	var ident: bool = bool(instance.get("is_identified", instance.get("identified", true)))
	var forged_copy: Variant = clone_forged_mods(instance.get("forged_mods", null))
	var ap_rem: int = maxi(0, int(instance.get("ap_remaining", 0)))
	var meta_raw: Variant = instance.get("meta", {})
	var meta_copy: Dictionary = (meta_raw as Dictionary).duplicate(true) if meta_raw is Dictionary else {}
	var qty: int = maxi(1, int(instance.get("quantity", 1)))

	items.append(_make_entry(inst_id, item_id, qty, ident, false, forged_copy, ap_rem, meta_copy))
	inventory_changed.emit()
	return true


func remove_item(instance_id: String, quantity: int = 1) -> bool:
	if instance_id.is_empty() or quantity <= 0:
		return false

	for i: int in range(items.size()):
		var entry: Dictionary = items[i]
		if String(entry.get("instance_id", "")) == instance_id:
			var current_qty: int = int(entry.get("quantity", 0))
			if current_qty < quantity:
				return false
			var remaining: int = current_qty - quantity
			if remaining <= 0:
				items.remove_at(i)
			else:
				entry["quantity"] = remaining
			inventory_changed.emit()
			return true

	return false


## SPEC-13: 고유 instance_id 엔트리를 통째로 제거하고 반환.
func remove_instance(instance_id: String) -> Dictionary:
	if instance_id.is_empty():
		return {}
	for i: int in range(items.size()):
		var entry: Dictionary = items[i]
		if String(entry.get("instance_id", "")) == instance_id:
			items.remove_at(i)
			inventory_changed.emit()
			return entry
	return {}


## SPEC-13: 스택형 아이템을 item_id 기준으로 amount만큼 차감 (총 보유량 부족 시 false).
func consume_stackable(item_id: String, amount: int = 1) -> bool:
	if item_id.is_empty() or amount <= 0:
		return false
	var total_owned: int = 0
	for entry: Dictionary in items:
		if String(entry.get("item_id", "")) == item_id:
			total_owned += maxi(0, int(entry.get("quantity", 0)))
	if total_owned < amount:
		return false

	var left: int = amount
	var idx: int = 0
	while idx < items.size() and left > 0:
		var entry: Dictionary = items[idx]
		if String(entry.get("item_id", "")) == item_id:
			var qty: int = maxi(0, int(entry.get("quantity", 0)))
			if qty <= left:
				left -= qty
				items.remove_at(idx)
				continue
			else:
				entry["quantity"] = qty - left
				left = 0
		idx += 1

	inventory_changed.emit()
	return true


func get_item(instance_id: String) -> Dictionary:
	if instance_id.is_empty():
		return {}
	for entry: Dictionary in items:
		if String(entry.get("instance_id", "")) == instance_id:
			return entry
	return {}


func get_instance(instance_id: String) -> Dictionary:
	return get_item(instance_id)


func find_items_by_id(item_id: String) -> Array[Dictionary]:
	var matched: Array[Dictionary] = []
	if item_id.is_empty():
		return matched
	for entry: Dictionary in items:
		if String(entry.get("item_id", "")) == item_id:
			matched.append(entry)
	return matched


func get_unidentified_instances() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in items:
		if not bool(entry.get("is_identified", entry.get("identified", true))):
			result.append(entry)
	return result


func set_identified(instance_id: String, identified_val: bool = true) -> bool:
	var entry: Dictionary = get_instance(instance_id)
	if entry.is_empty():
		return false
	entry["is_identified"] = identified_val
	entry["identified"] = identified_val
	inventory_changed.emit()
	return true


func get_used_slots() -> int:
	return items.size()


func has_space(slots_needed: int = 1) -> bool:
	return items.size() + maxi(0, slots_needed) <= max_capacity


func clear() -> void:
	items.clear()
	_next_instance_seq = 1
	inventory_changed.emit()


func to_dict() -> Dictionary:
	var serialized: Array[Dictionary] = []
	for entry: Dictionary in items:
		var ident: bool = bool(entry.get("is_identified", entry.get("identified", true)))
		var forged_copy: Variant = clone_forged_mods(entry.get("forged_mods", null))
		var meta_raw: Variant = entry.get("meta", {})
		var meta_copy: Dictionary = (meta_raw as Dictionary).duplicate(true) if meta_raw is Dictionary else {}
		serialized.append({
			"instance_id": String(entry.get("instance_id", "")),
			"item_id": String(entry.get("item_id", "")),
			"quantity": maxi(1, int(entry.get("quantity", 1))),
			"identified": ident,
			"is_identified": ident,
			"is_cursed_active": bool(entry.get("is_cursed_active", false)),
			"forged_mods": forged_copy,
			"ap_remaining": maxi(0, int(entry.get("ap_remaining", 0))),
			"meta": meta_copy,
		})

	return {
		"max_capacity": max_capacity,
		"next_seq": _next_instance_seq,
		"items": serialized,
	}


func from_dict(data: Dictionary) -> void:
	items.clear()
	max_capacity = maxi(1, int(data.get("max_capacity", DEFAULT_MAX_CAPACITY)))
	var max_seen_seq: int = maxi(1, int(data.get("next_seq", 1)))

	var raw_items: Variant = data.get("items", [])
	if raw_items is Array:
		for raw_entry: Variant in (raw_items as Array):
			if not (raw_entry is Dictionary):
				continue
			var src: Dictionary = raw_entry as Dictionary
			var item_id: String = String(src.get("item_id", ""))
			if item_id.is_empty():
				continue
			var inst_id: String = String(src.get("instance_id", ""))
			if inst_id.is_empty():
				inst_id = "inst_%04d" % max_seen_seq
				max_seen_seq += 1
			else:
				var parsed_seq: int = _extract_seq_number(inst_id)
				if parsed_seq >= max_seen_seq:
					max_seen_seq = parsed_seq + 1

			var ident: bool = bool(src.get("is_identified", src.get("identified", true)))
			var cursed_act: bool = bool(src.get("is_cursed_active", false))
			var forged_copy: Variant = clone_forged_mods(src.get("forged_mods", null))
			var ap_rem: int = maxi(0, int(src.get("ap_remaining", 0)))
			var meta_raw: Variant = src.get("meta", {})
			var meta_copy: Dictionary = (meta_raw as Dictionary).duplicate(true) if meta_raw is Dictionary else {}
			items.append(_make_entry(
				inst_id,
				item_id,
				maxi(1, int(src.get("quantity", 1))),
				ident,
				cursed_act,
				forged_copy,
				ap_rem,
				meta_copy
			))

	_next_instance_seq = max_seen_seq
	inventory_changed.emit()


## SPEC-18: 장비 인스턴스의 forged_mods(Dictionary: removed_restrictions 포함, 또는 SPEC-13 레거시 Array) 안전 복제.
static func clone_forged_mods(raw: Variant) -> Variant:
	if raw is Dictionary:
		var src_dict: Dictionary = (raw as Dictionary).duplicate(true)
		if src_dict.has("removed_restrictions"):
			var rr_raw: Variant = src_dict["removed_restrictions"]
			var rr_clean: Dictionary = {}
			if rr_raw is Dictionary:
				for rk: Variant in (rr_raw as Dictionary).keys():
					var clean_k: String = String(rk).strip_edges().to_lower()
					if not clean_k.is_empty():
						rr_clean[clean_k] = bool((rr_raw as Dictionary)[rk])
			src_dict["removed_restrictions"] = rr_clean
		return src_dict
	if raw is Array:
		return (raw as Array).duplicate(true)
	return {}


## SPEC-18: 장비 인스턴스에서 연금 제약 해제(removed_restrictions) 플래그 딕셔너리 추출.
static func get_removed_restrictions(instance: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	if instance.is_empty():
		return result
	var fm_raw: Variant = instance.get("forged_mods", null)
	if fm_raw is Dictionary:
		var rr_raw: Variant = (fm_raw as Dictionary).get("removed_restrictions", null)
		if rr_raw is Dictionary:
			for rk: Variant in (rr_raw as Dictionary).keys():
				var clean_k: String = String(rk).strip_edges().to_lower()
				if not clean_k.is_empty() and bool((rr_raw as Dictionary)[rk]):
					result[clean_k] = true
	return result


static func has_removed_restrictions(instance: Dictionary) -> bool:
	return not get_removed_restrictions(instance).is_empty()


func _make_entry(
	instance_id: String,
	item_id: String,
	quantity: int,
	is_identified: bool,
	is_cursed_active: bool,
	forged_mods: Variant,
	ap_remaining: int,
	meta: Dictionary
) -> Dictionary:
	return {
		"instance_id": instance_id,
		"item_id": item_id,
		"quantity": maxi(1, quantity),
		"identified": is_identified,
		"is_identified": is_identified,
		"is_cursed_active": is_cursed_active,
		"forged_mods": clone_forged_mods(forged_mods),
		"ap_remaining": maxi(0, ap_remaining),
		"meta": meta.duplicate(true),
	}


func _generate_instance_id() -> String:
	var id_str: String = "inst_%04d" % _next_instance_seq
	_next_instance_seq += 1
	return id_str


func _extract_seq_number(instance_id: String) -> int:
	for prefix: String in ["inst_", "inv_"]:
		if instance_id.begins_with(prefix):
			var num_part: String = instance_id.substr(prefix.length())
			if num_part.is_valid_int():
				return int(num_part)
	return 0
