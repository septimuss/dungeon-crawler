class_name IdentifyService
extends RefCounted

## 아이템 감정 서비스 (SPEC-13: I04 B안, 순수 RefCounted).
## - 1차 구현: 던전 귀환(마을 복귀) 시 미감정 아이템 일괄 자동 감정(identify_all_on_town_return)
## - 확장 예약: 추후 감정 스킬 보유 캐릭터 전용 커맨드 및 캐릭터별 감정 포인트 소모로 확장 가능하도록
##   can_identify_in_field() / identify_item() 인터페이스 분리.


## 인스턴스의 감정 상태에 따라 표시할 로컬라이제이션 이름 키 반환.
func get_display_name_key(instance: Dictionary, data_db: DataDB) -> String:
	if instance.is_empty():
		return ""
	var item_id: String = String(instance.get("item_id", ""))
	if item_id.is_empty():
		return ""
	if data_db == null or not data_db.is_loaded() or not data_db.has_item(item_id):
		return item_id

	var item_def: Dictionary = data_db.get_item(item_id)
	if is_instance_identified(instance):
		return String(item_def.get("name_key", item_id))

	var unid_key: String = String(item_def.get("unidentified_name_key", ""))
	if not unid_key.is_empty():
		return unid_key
	return String(item_def.get("name_key", item_id))


func is_instance_identified(instance: Dictionary) -> bool:
	return bool(instance.get("is_identified", instance.get("identified", true)))


## 단일 아이템 인스턴스를 감정 완료 상태로 전환 (미감정 -> 감정 전환 시 true).
func identify_item(instance: Dictionary) -> bool:
	if instance.is_empty():
		return false
	if is_instance_identified(instance):
		return false
	instance["is_identified"] = true
	instance["identified"] = true
	return true


## 던전 탐색/전투에서 마을로 귀환할 때 인벤토리 및 장착 중 미감정 아이템을 일괄 자동 감정한다.
func identify_all_on_town_return(party_inventory: PartyInventory, party_slots: Array = []) -> int:
	var identified_count: int = 0
	var inv_changed: bool = false

	if party_inventory != null:
		for entry: Dictionary in party_inventory.items:
			if identify_item(entry):
				identified_count += 1
				inv_changed = true
		if inv_changed:
			party_inventory.inventory_changed.emit()

	for raw_ch: Variant in party_slots:
		if raw_ch is CharacterData:
			var ch: CharacterData = raw_ch as CharacterData
			for slot_raw: Variant in ch.equipped_items.keys():
				var inst_raw: Variant = ch.equipped_items[slot_raw]
				if inst_raw is Dictionary and identify_item(inst_raw as Dictionary):
					identified_count += 1

	return identified_count


## 확장 예약 인터페이스: 1차 구현에서는 항상 false 반환 (추후 감정 스킬·감정 포인트 연동 시 교체).
func can_identify_in_field(_character: CharacterData, _skill_engine: SkillModifierEngine = null) -> bool:
	return false
