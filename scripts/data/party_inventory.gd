class_name PartyInventory
extends RefCounted

## 파티 전체가 공유하는 단일 인벤토리 컨테이너.
## 개별 캐릭터 소지품 대신 파티 공통 슬롯으로 아이템 인스턴스를 관리하며, SaveManager 직렬화를 지원한다.

signal inventory_changed()

const DEFAULT_MAX_CAPACITY: int = 100

var max_capacity: int = DEFAULT_MAX_CAPACITY
var items: Array[Dictionary] = []

var _next_instance_seq: int = 1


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
	var entry: Dictionary = {
		"instance_id": instance_id,
		"item_id": item_id,
		"quantity": quantity,
		"identified": identified,
		"meta": meta.duplicate(true),
	}
	items.append(entry)
	inventory_changed.emit()
	return instance_id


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


func get_item(instance_id: String) -> Dictionary:
	if instance_id.is_empty():
		return {}
	for entry: Dictionary in items:
		if String(entry.get("instance_id", "")) == instance_id:
			return entry
	return {}


func find_items_by_id(item_id: String) -> Array[Dictionary]:
	var matched: Array[Dictionary] = []
	if item_id.is_empty():
		return matched
	for entry: Dictionary in items:
		if String(entry.get("item_id", "")) == item_id:
			matched.append(entry)
	return matched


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
		var meta_raw: Variant = entry.get("meta", {})
		var meta_copy: Dictionary = (meta_raw as Dictionary).duplicate(true) if meta_raw is Dictionary else {}
		serialized.append({
			"instance_id": String(entry.get("instance_id", "")),
			"item_id": String(entry.get("item_id", "")),
			"quantity": maxi(1, int(entry.get("quantity", 1))),
			"identified": bool(entry.get("identified", true)),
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
				inst_id = "inv_%06d" % max_seen_seq
				max_seen_seq += 1
			else:
				var parsed_seq: int = _extract_seq_number(inst_id)
				if parsed_seq >= max_seen_seq:
					max_seen_seq = parsed_seq + 1

			var meta_raw: Variant = src.get("meta", {})
			var meta_copy: Dictionary = (meta_raw as Dictionary).duplicate(true) if meta_raw is Dictionary else {}
			items.append({
				"instance_id": inst_id,
				"item_id": item_id,
				"quantity": maxi(1, int(src.get("quantity", 1))),
				"identified": bool(src.get("identified", true)),
				"meta": meta_copy,
			})

	_next_instance_seq = max_seen_seq
	inventory_changed.emit()


func _generate_instance_id() -> String:
	var id_str: String = "inv_%06d" % _next_instance_seq
	_next_instance_seq += 1
	return id_str


func _extract_seq_number(instance_id: String) -> int:
	if not instance_id.begins_with("inv_"):
		return 0
	var num_part: String = instance_id.substr(4)
	return int(num_part) if num_part.is_valid_int() else 0
