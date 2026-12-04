class_name EquipmentSystem
extends RefCounted

## 데이터 주도 장비·아이템 시스템 (SPEC-13: I01~I03, I05, I06, 순수 RefCounted).
## - 8부위 고정 슬롯(main_hand, sub_hand, head, body, arms, feet, accessory_1, accessory_2)
## - 양손무기 sub_hand 점유(__OCCUPIED_BY_MAIN__) 및 스킬 모디파이어(allow_dual_wield) 기반 이도류
## - 직업·종족·성향·성별·태그(required/forbidden)·이노센트 복합 장착 조건 필터
## - 원작식 저주(일반 해제 불가, 저주 해제 시 장비 파기) + curse_immune 태그 / ignore_curse_penalty 면제 훅
## - 장착 장비의 전투 스탯(역방향 AC, 공격력, 명중, 타수, 사거리, 속성 공/방, 종족 배가, 저항/부여, 부여 스킬, equip_tag) 합산
## - 소모품 및 장비 특수 사용(use_spell_id)의 SpellSystem 파이프라인 재사용

const SLOT_KEYS: Array[String] = [
	"main_hand",
	"sub_hand",
	"head",
	"body",
	"arms",
	"feet",
	"accessory_1",
	"accessory_2",
]
const OCCUPIED_BY_MAIN: String = CharacterData.OCCUPIED_BY_MAIN_TOKEN

const SLOT_NAME_KEYS: Dictionary = {
	"main_hand": "UI_EQUIP_SLOT_MAIN_HAND",
	"sub_hand": "UI_EQUIP_SLOT_SUB_HAND",
	"head": "UI_EQUIP_SLOT_HEAD",
	"body": "UI_EQUIP_SLOT_BODY",
	"arms": "UI_EQUIP_SLOT_ARMS",
	"feet": "UI_EQUIP_SLOT_FEET",
	"accessory_1": "UI_EQUIP_SLOT_ACC_1",
	"accessory_2": "UI_EQUIP_SLOT_ACC_2",
}


static func get_slot_name_key(slot_key: String) -> String:
	return String(SLOT_NAME_KEYS.get(slot_key, slot_key))


## 지정 슬롯에 아이템 타입을 장착할 수 있는지(이도류 포함) 확인.
func is_slot_compatible(slot_key: String, item_def: Dictionary, allow_dual_wield: bool = false) -> bool:
	if not SLOT_KEYS.has(slot_key) or item_def.is_empty():
		return false
	if String(item_def.get("category", "")) != "equipment":
		return false
	var stype: String = String(item_def.get("slot_type", ""))
	if stype == "accessory":
		return slot_key == "accessory_1" or slot_key == "accessory_2"
	if slot_key == "sub_hand":
		if stype == "sub_hand":
			return true
		if allow_dual_wield and stype == "main_hand" and not bool(item_def.get("is_two_handed", false)):
			return true
		return false
	return slot_key == stype


## 스킬 모디파이어(allow_dual_wield) 또는 태그 기반 이도류 허용 여부 판정.
func has_dual_wield(
	character: CharacterData,
	skill_engine: SkillModifierEngine,
	data_db: DataDB
) -> bool:
	if character == null:
		return false
	var tags: Array[String] = _collect_character_tags(character, data_db)
	if tags.has("dual_wield"):
		return true
	if skill_engine == null or data_db == null or not data_db.is_loaded():
		return false
	var temp_u: CombatUnit = _make_eval_unit(character, skill_engine, data_db)
	return skill_engine.has_modifier_flag(temp_u, "allow_dual_wield", data_db)


## 저주 패널티·파기 면제 여부 판정 (curse_immune 태그 또는 ignore_curse_penalty 스킬 모디파이어).
func is_curse_immune(
	character: CharacterData,
	skill_engine: SkillModifierEngine,
	data_db: DataDB
) -> bool:
	if character == null:
		return false
	var tags: Array[String] = _collect_character_tags(character, data_db)
	if tags.has("curse_immune"):
		return true
	if skill_engine == null or data_db == null or not data_db.is_loaded():
		return false
	var temp_u: CombatUnit = _make_eval_unit(character, skill_engine, data_db)
	return skill_engine.has_modifier_flag(temp_u, "ignore_curse_penalty", data_db)


## 해당 슬롯의 장비가 현재 저주 잠금(일반 해제 불가) 상태인지 판정.
func is_slot_cursed_locked(
	character: CharacterData,
	slot_key: String,
	skill_engine: SkillModifierEngine,
	data_db: DataDB
) -> bool:
	if character == null or not SLOT_KEYS.has(slot_key):
		return false
	var inst: Dictionary = character.get_equipped_instance(slot_key)
	if inst.is_empty():
		return false
	if not bool(inst.get("is_cursed_active", false)):
		return false
	return not is_curse_immune(character, skill_engine, data_db)


## I02: 복합 장착 조건 필터(직업/종족/성향/성별/태그/이노센트/슬롯/이도류/저주 교체 차단).
func can_equip(
	character: CharacterData,
	item_def: Dictionary,
	skill_engine: SkillModifierEngine,
	data_db: DataDB,
	target_slot: String = ""
) -> Dictionary:
	if character == null or item_def.is_empty():
		return {"ok": false, "reason_key": "ERR_EQUIP_INVALID"}
	if String(item_def.get("category", "")) != "equipment":
		return {"ok": false, "reason_key": "ERR_EQUIP_NOT_EQUIPMENT"}

	var dual_ok: bool = has_dual_wield(character, skill_engine, data_db)
	if not target_slot.is_empty():
		if not SLOT_KEYS.has(target_slot):
			return {"ok": false, "reason_key": "ERR_EQUIP_SLOT_MISMATCH"}
		var stype: String = String(item_def.get("slot_type", ""))
		if target_slot == "sub_hand" and stype == "main_hand" and not bool(item_def.get("is_two_handed", false)) and not dual_ok:
			return {"ok": false, "reason_key": "ERR_EQUIP_NEED_DUAL_WIELD"}
		if not is_slot_compatible(target_slot, item_def, dual_ok):
			return {"ok": false, "reason_key": "ERR_EQUIP_SLOT_MISMATCH"}

	var req_raw: Variant = item_def.get("equip_requirements", {})
	var req: Dictionary = req_raw as Dictionary if req_raw is Dictionary else {}

	var allowed_classes: Array = req.get("allowed_classes", []) as Array if req.get("allowed_classes", null) is Array else []
	if not allowed_classes.is_empty() and not allowed_classes.has(character.class_id):
		return {"ok": false, "reason_key": "ERR_EQUIP_CLASS"}

	var allowed_races: Array = req.get("allowed_races", []) as Array if req.get("allowed_races", null) is Array else []
	if not allowed_races.is_empty() and not allowed_races.has(character.race_id):
		return {"ok": false, "reason_key": "ERR_EQUIP_RACE"}

	var allowed_aligns: Array = req.get("allowed_alignments", []) as Array if req.get("allowed_alignments", null) is Array else []
	if not allowed_aligns.is_empty() and not allowed_aligns.has("all") and not allowed_aligns.has(character.alignment_id):
		return {"ok": false, "reason_key": "ERR_EQUIP_ALIGNMENT"}

	var allowed_genders: Array = req.get("allowed_genders", []) as Array if req.get("allowed_genders", null) is Array else []
	if not allowed_genders.is_empty() and not allowed_genders.has("all") and not allowed_genders.has(character.gender_id):
		return {"ok": false, "reason_key": "ERR_EQUIP_GENDER"}

	var char_tags: Array[String] = _collect_character_tags(character, data_db)
	var req_tags: Array = req.get("required_tags", []) as Array if req.get("required_tags", null) is Array else []
	for raw_rt: Variant in req_tags:
		var rt: String = String(raw_rt)
		if not rt.is_empty() and not char_tags.has(rt):
			return {"ok": false, "reason_key": "ERR_EQUIP_REQ_TAG"}

	var forb_tags: Array = req.get("forbidden_tags", []) as Array if req.get("forbidden_tags", null) is Array else []
	for raw_ft: Variant in forb_tags:
		var ft: String = String(raw_ft)
		if not ft.is_empty() and char_tags.has(ft):
			return {"ok": false, "reason_key": "ERR_EQUIP_FORBIDDEN_TAG"}

	if bool(req.get("requires_innocent", false)) and not character.is_innocent():
		return {"ok": false, "reason_key": "ERR_EQUIP_INNOCENT"}

	# 교체 대상 슬롯(또는 양손무기 장착 시 sub_hand / sub_hand 장착 시 양손 main_hand)에 저주 잠금 장비가 있으면 차단
	if not target_slot.is_empty():
		if is_slot_cursed_locked(character, target_slot, skill_engine, data_db):
			return {"ok": false, "reason_key": "ERR_EQUIP_CURSED"}
		if target_slot == "main_hand" and bool(item_def.get("is_two_handed", false)):
			if is_slot_cursed_locked(character, "sub_hand", skill_engine, data_db):
				return {"ok": false, "reason_key": "ERR_EQUIP_CURSED"}
		if target_slot == "sub_hand" and String(character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
			if is_slot_cursed_locked(character, "main_hand", skill_engine, data_db):
				return {"ok": false, "reason_key": "ERR_EQUIP_CURSED"}

	return {"ok": true, "reason_key": ""}


## 인벤토리의 독립 장비 인스턴스를 지정 슬롯에 장착 (기존 장비 자동 해제, 양손무기 sub_hand 점유 처리).
func equip_from_inventory(
	character: CharacterData,
	party_inventory: PartyInventory,
	instance_id: String,
	target_slot: String,
	skill_engine: SkillModifierEngine,
	data_db: DataDB
) -> Dictionary:
	if character == null or party_inventory == null or data_db == null or not data_db.is_loaded():
		return {"ok": false, "reason_key": "ERR_EQUIP_INVALID"}

	var inst: Dictionary = party_inventory.get_instance(instance_id)
	if inst.is_empty():
		return {"ok": false, "reason_key": "ERR_EQUIP_NOT_FOUND"}

	var item_id: String = String(inst.get("item_id", ""))
	if not data_db.has_item(item_id):
		return {"ok": false, "reason_key": "ERR_EQUIP_NOT_FOUND"}
	var item_def: Dictionary = data_db.get_item(item_id)

	var resolved_slot: String = target_slot
	if resolved_slot.is_empty():
		var st: String = String(item_def.get("slot_type", ""))
		resolved_slot = "accessory_1" if st == "accessory" else st

	var check: Dictionary = can_equip(character, item_def, skill_engine, data_db, resolved_slot)
	if not bool(check.get("ok", false)):
		return check

	var is_two_handed: bool = bool(item_def.get("is_two_handed", false))

	# 교체로 인해 인벤토리로 돌아갈 기존 장비 목록 사전 계산 (용량 검증: 새 아이템 1칸 제거되므로 반환-1칸 여유 필요)
	var slots_to_release: Array[String] = []
	if not character.get_equipped_instance(resolved_slot).is_empty():
		slots_to_release.append(resolved_slot)
	if resolved_slot == "main_hand" and is_two_handed and not character.get_equipped_instance("sub_hand").is_empty():
		if not slots_to_release.has("sub_hand"):
			slots_to_release.append("sub_hand")
	if resolved_slot == "sub_hand" and String(character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
		if not character.get_equipped_instance("main_hand").is_empty() and not slots_to_release.has("main_hand"):
			slots_to_release.append("main_hand")

	var extra_slots_needed: int = maxi(0, slots_to_release.size() - 1)
	if extra_slots_needed > 0 and not party_inventory.has_space(extra_slots_needed):
		return {"ok": false, "reason_key": "ERR_EQUIP_INVENTORY_FULL"}

	# 1) 인벤토리에서 새 인스턴스 인출
	var removed_inst: Dictionary = party_inventory.remove_instance(instance_id)
	if removed_inst.is_empty():
		return {"ok": false, "reason_key": "ERR_EQUIP_NOT_FOUND"}

	# 2) 기존 점유 장비 인벤토리로 반환
	for rel_slot: String in slots_to_release:
		var old_inst: Dictionary = character.get_equipped_instance(rel_slot)
		if not old_inst.is_empty():
			old_inst["is_cursed_active"] = false
			party_inventory.add_existing_instance(old_inst)
			character.equipped_items.erase(rel_slot)
			character.equipped_slots[rel_slot] = ""
			if rel_slot == "main_hand" and String(character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
				character.equipped_slots["sub_hand"] = ""

	# sub_hand가 양손무기에 점유되어 있었다면 점유 토큰 제거
	if resolved_slot == "sub_hand" and String(character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
		character.equipped_slots["sub_hand"] = ""

	# 3) 저주 잠금 판정 (I05: is_cursed == true 이면서 curse_immune == false 이면 잠금)
	var cursed_locked: bool = bool(item_def.get("is_cursed", false)) and not is_curse_immune(character, skill_engine, data_db)
	removed_inst["is_cursed_active"] = cursed_locked

	# 4) 슬롯 등록 및 양손무기 sub_hand 점유 토큰 설정
	character.equipped_slots[resolved_slot] = String(removed_inst.get("instance_id", ""))
	character.equipped_items[resolved_slot] = removed_inst
	if resolved_slot == "main_hand" and is_two_handed:
		character.equipped_slots["sub_hand"] = OCCUPIED_BY_MAIN
		character.equipped_items.erase("sub_hand")
	elif resolved_slot == "main_hand" and String(character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
		character.equipped_slots["sub_hand"] = ""

	return {
		"ok": true,
		"slot": resolved_slot,
		"instance_id": String(removed_inst.get("instance_id", "")),
		"item_id": item_id,
		"cursed_locked": cursed_locked,
		"reason_key": "",
	}


## 장착 중인 장비를 일반 해제하여 인벤토리로 반환 (저주 잠금 시 차단).
func unequip_to_inventory(
	character: CharacterData,
	party_inventory: PartyInventory,
	slot_key: String,
	skill_engine: SkillModifierEngine,
	data_db: DataDB
) -> Dictionary:
	if character == null or not SLOT_KEYS.has(slot_key):
		return {"ok": false, "reason_key": "ERR_EQUIP_INVALID"}
	if slot_key == "sub_hand" and String(character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
		return {"ok": false, "reason_key": "ERR_EQUIP_OCCUPIED_BY_MAIN"}

	var inst: Dictionary = character.get_equipped_instance(slot_key)
	if inst.is_empty():
		return {"ok": false, "reason_key": "ERR_EQUIP_SLOT_EMPTY"}

	if is_slot_cursed_locked(character, slot_key, skill_engine, data_db):
		return {"ok": false, "reason_key": "ERR_EQUIP_CURSED"}

	if party_inventory != null and not party_inventory.has_space(1):
		return {"ok": false, "reason_key": "ERR_EQUIP_INVENTORY_FULL"}

	inst["is_cursed_active"] = false
	if party_inventory != null:
		party_inventory.add_existing_instance(inst)

	character.equipped_items.erase(slot_key)
	character.equipped_slots[slot_key] = ""
	if slot_key == "main_hand" and String(character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
		character.equipped_slots["sub_hand"] = ""

	return {
		"ok": true,
		"slot": slot_key,
		"item_id": String(inst.get("item_id", "")),
		"instance_id": String(inst.get("instance_id", "")),
		"reason_key": "",
	}


## I05 B안: 원작식 저주 해제(장비 영구 파기). 단, curse_immune 보유 시 파기 없이 일반 해제.
func uncurse_and_destroy(
	character: CharacterData,
	slot_key: String,
	skill_engine: SkillModifierEngine = null,
	data_db: DataDB = null,
	party_inventory: PartyInventory = null
) -> Dictionary:
	if character == null or not SLOT_KEYS.has(slot_key):
		return {"ok": false, "destroyed": false, "reason_key": "ERR_EQUIP_INVALID"}

	var inst: Dictionary = character.get_equipped_instance(slot_key)
	if inst.is_empty():
		return {"ok": false, "destroyed": false, "reason_key": "ERR_EQUIP_SLOT_EMPTY"}

	var item_id: String = String(inst.get("item_id", ""))
	if is_curse_immune(character, skill_engine, data_db):
		var un_res: Dictionary = unequip_to_inventory(character, party_inventory, slot_key, skill_engine, data_db)
		un_res["destroyed"] = false
		un_res["immune_saved"] = true
		return un_res

	character.equipped_items.erase(slot_key)
	character.equipped_slots[slot_key] = ""
	if slot_key == "main_hand" and String(character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
		character.equipped_slots["sub_hand"] = ""

	return {
		"ok": true,
		"destroyed": true,
		"immune_saved": false,
		"slot": slot_key,
		"destroyed_item_id": item_id,
		"reason_key": "",
	}


## I03: 장착 중인 모든 장비의 전투 스탯·속성·종족 배가·상태저항/부여·부여 스킬·equip_tag 합산.
func aggregate_equipment_stats(
	character: CharacterData,
	data_db: DataDB,
	skill_engine: SkillModifierEngine = null
) -> Dictionary:
	var agg: Dictionary = {
		"ac_delta": 0,
		"dmg_min": 0,
		"dmg_max": 0,
		"hit_bonus": 0,
		"hits_add": 0,
		"weapon_range": "",
		"has_weapon": false,
		"element_atk": {},
		"element_def": {},
		"race_mult": {},
		"status_resist": {},
		"status_inflict": {},
		"special_inflict": {},
		"granted_skill_ids": [] as Array[String],
		"equip_tags": [] as Array[String],
	}
	if character == null or data_db == null or not data_db.is_loaded():
		return agg

	var immune_curse: bool = is_curse_immune(character, skill_engine, data_db)
	var granted_skills: Array[String] = agg["granted_skill_ids"] as Array[String]
	var equip_tags: Array[String] = agg["equip_tags"] as Array[String]

	for slot_key: String in SLOT_KEYS:
		var inst: Dictionary = character.get_equipped_instance(slot_key)
		if inst.is_empty():
			continue
		var item_id: String = String(inst.get("item_id", ""))
		if item_id.is_empty() or not data_db.has_item(item_id):
			continue
		var item_def: Dictionary = data_db.get_item(item_id)
		var is_cursed_item: bool = bool(item_def.get("is_cursed", false))

		# equip_tag 수집
		var raw_tags: Variant = item_def.get("tags", [])
		if raw_tags is Array:
			for rt: Variant in (raw_tags as Array):
				var t_s: String = String(rt)
				if not t_s.is_empty() and not equip_tags.has(t_s):
					equip_tags.append(t_s)

		# 부여 스킬 수집
		var raw_gskills: Variant = item_def.get("granted_skill_ids", [])
		if raw_gskills is Array:
			for raw_sk: Variant in (raw_gskills as Array):
				var sk_id: String = String(raw_sk)
				if not sk_id.is_empty() and not granted_skills.has(sk_id):
					granted_skills.append(sk_id)

		# combat_stats 합산
		var cs_raw: Variant = item_def.get("combat_stats", {})
		if not (cs_raw is Dictionary):
			continue
		var cs: Dictionary = cs_raw as Dictionary

		var ac_d: int = int(cs.get("ac_delta", 0))
		if is_cursed_item and immune_curse and ac_d > 0:
			# 저주 면제 시 역방향 AC 패널티(+AC) 무시
			ac_d = 0
		agg["ac_delta"] = int(agg["ac_delta"]) + ac_d

		var d_min: int = maxi(0, int(cs.get("dmg_min", 0)))
		var d_max: int = maxi(0, int(cs.get("dmg_max", 0)))
		if d_min > 0 or d_max > 0:
			agg["has_weapon"] = true
			agg["dmg_min"] = int(agg["dmg_min"]) + d_min
			agg["dmg_max"] = int(agg["dmg_max"]) + d_max

		agg["hit_bonus"] = int(agg["hit_bonus"]) + int(cs.get("hit_bonus", 0))
		agg["hits_add"] = int(agg["hits_add"]) + int(cs.get("hits_add", 0))

		var w_range: String = String(cs.get("weapon_range", "")).to_upper()
		if not w_range.is_empty() and SkillModifierEngine.RANGE_RANK.has(w_range):
			var cur_r: String = String(agg["weapon_range"])
			if cur_r.is_empty():
				agg["weapon_range"] = w_range
			else:
				agg["weapon_range"] = SkillModifierEngine.pick_higher_range(cur_r, w_range)

		_accumulate_float_dict(agg["element_atk"] as Dictionary, cs.get("element_atk", {}))
		_accumulate_float_dict(agg["element_def"] as Dictionary, cs.get("element_def", {}))
		_accumulate_float_dict(agg["status_resist"] as Dictionary, cs.get("status_resist", {}))
		_accumulate_float_dict(agg["status_inflict"] as Dictionary, cs.get("status_inflict", {}))
		_accumulate_float_dict(agg["special_inflict"] as Dictionary, cs.get("special_inflict", {}))

		var rm_raw: Variant = cs.get("race_mult", {})
		if rm_raw is Dictionary:
			var rm_out: Dictionary = agg["race_mult"] as Dictionary
			for rk: Variant in (rm_raw as Dictionary).keys():
				var r_tag: String = String(rk)
				var new_tier: String = String((rm_raw as Dictionary)[rk])
				if not rm_out.has(r_tag):
					rm_out[r_tag] = new_tier
				else:
					var old_idx: int = SkillModifierEngine.RACE_TIER_ORDER.find(String(rm_out[r_tag]))
					var new_idx: int = SkillModifierEngine.RACE_TIER_ORDER.find(new_tier)
					if new_idx > old_idx:
						rm_out[r_tag] = new_tier

	return agg


## 주점 [장비] 화면용 스탯 변화 미리보기 (candidate_instance가 빈 Dictionary이면 해제 미리보기).
func preview_equip_deltas(
	character: CharacterData,
	candidate_instance: Dictionary,
	target_slot: String,
	data_db: DataDB,
	skill_engine: SkillModifierEngine = null
) -> Dictionary:
	if character == null or data_db == null or not data_db.is_loaded():
		return {"ac_delta": 0, "dmg_min_delta": 0, "dmg_max_delta": 0, "hit_delta": 0, "hits_delta": 0}

	var before: Dictionary = aggregate_equipment_stats(character, data_db, skill_engine)

	# 비파괴 시뮬레이션용 복제본 생성
	var sim_ch: CharacterData = CharacterData.from_dict(character.to_dict())
	if candidate_instance.is_empty():
		sim_ch.equipped_items.erase(target_slot)
		sim_ch.equipped_slots[target_slot] = ""
	else:
		var cand_id: String = String(candidate_instance.get("item_id", ""))
		var cand_def: Dictionary = data_db.get_item(cand_id) if data_db.has_item(cand_id) else {}
		if target_slot == "main_hand" and bool(cand_def.get("is_two_handed", false)):
			sim_ch.equipped_items.erase("sub_hand")
			sim_ch.equipped_slots["sub_hand"] = OCCUPIED_BY_MAIN
		elif target_slot == "sub_hand" and String(sim_ch.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
			sim_ch.equipped_items.erase("main_hand")
			sim_ch.equipped_slots["main_hand"] = ""
		sim_ch.equipped_items[target_slot] = candidate_instance.duplicate(true)
		sim_ch.equipped_slots[target_slot] = String(candidate_instance.get("instance_id", "preview"))

	var after: Dictionary = aggregate_equipment_stats(sim_ch, data_db, skill_engine)
	return {
		"ac_delta": int(after["ac_delta"]) - int(before["ac_delta"]),
		"dmg_min_delta": int(after["dmg_min"]) - int(before["dmg_min"]),
		"dmg_max_delta": int(after["dmg_max"]) - int(before["dmg_max"]),
		"hit_delta": int(after["hit_bonus"]) - int(before["hit_bonus"]),
		"hits_delta": int(after["hits_add"]) - int(before["hits_add"]),
	}


## I03: 합산된 장비 스탯 및 부여 태그를 CombatUnit에 반영.
func apply_to_combat_unit(
	unit: CombatUnit,
	data_db: DataDB,
	skill_engine: SkillModifierEngine = null
) -> Dictionary:
	if unit == null or unit.source_character == null or data_db == null or not data_db.is_loaded():
		return {}

	var agg: Dictionary = aggregate_equipment_stats(unit.source_character, data_db, skill_engine)
	unit.ac += int(agg["ac_delta"])
	if bool(agg["has_weapon"]):
		unit.base_dmg_min = maxi(1, unit.base_dmg_min + int(agg["dmg_min"]))
		unit.base_dmg_max = maxi(unit.base_dmg_min, unit.base_dmg_max + int(agg["dmg_max"]))
	unit.hit_bonus += int(agg["hit_bonus"])
	unit.base_hits = maxi(1, unit.base_hits + int(agg["hits_add"]))

	var w_range: String = String(agg["weapon_range"])
	if not w_range.is_empty():
		unit.weapon_range = w_range

	_accumulate_float_dict(unit.element_attack_pct, agg["element_atk"])
	_accumulate_float_dict(unit.element_resists, agg["element_def"])
	_accumulate_float_dict(unit.status_resists, agg["status_resist"])

	var rm_map: Dictionary = agg["race_mult"] as Dictionary
	for rk: Variant in rm_map.keys():
		var r_tag: String = String(rk)
		var new_tier: String = String(rm_map[rk])
		if not unit.race_multiplier_tiers.has(r_tag):
			unit.race_multiplier_tiers[r_tag] = new_tier
		else:
			var old_idx: int = SkillModifierEngine.RACE_TIER_ORDER.find(String(unit.race_multiplier_tiers[r_tag]))
			var new_idx: int = SkillModifierEngine.RACE_TIER_ORDER.find(new_tier)
			if new_idx > old_idx:
				unit.race_multiplier_tiers[r_tag] = new_tier

	unit.equipped_tags = (agg["equip_tags"] as Array[String]).duplicate()
	unit.equip_status_inflict = (agg["status_inflict"] as Dictionary).duplicate(true)
	unit.equip_special_inflict = (agg["special_inflict"] as Dictionary).duplicate(true)
	return agg


## I06: 전투/캠프 공용 소모품 및 장비 특수 사용(use_spell_id -> SpellSystem 재사용).
func use_item_effect(
	user: CombatUnit,
	targets: Array[CombatUnit],
	instance: Dictionary,
	engine: CombatEngine,
	spell_sys: SpellSystem,
	party_inventory: PartyInventory,
	data_db: DataDB,
	rng: RandomNumberGenerator = null,
	slot_key: String = "",
	mode: String = "combat"
) -> Dictionary:
	if user == null or not user.is_alive() or instance.is_empty() or data_db == null or not data_db.is_loaded():
		return {"success": false, "reason": "invalid_args"}
	if user.kind == CombatUnit.UnitKind.SUMMON:
		return {"success": false, "reason": "summon_item_forbidden", "actor_id": user.unit_id}

	var item_id: String = String(instance.get("item_id", ""))
	if item_id.is_empty() or not data_db.has_item(item_id):
		return {"success": false, "reason": "unknown_item", "item_id": item_id}
	var item_def: Dictionary = data_db.get_item(item_id)

	var use_spell_id: String = String(item_def.get("use_spell_id", ""))
	if use_spell_id.is_empty():
		return {"success": false, "reason": "no_use_effect", "item_id": item_id}

	var usable_raw: Variant = item_def.get("usable_in", [])
	if not (usable_raw is Array) or not (usable_raw as Array).has(mode):
		return {"success": false, "reason": "invalid_context", "item_id": item_id}

	var sp_sys: SpellSystem = spell_sys if spell_sys != null else SpellSystem.new()
	var r: RandomNumberGenerator = rng if rng != null else (engine.rng if engine != null else _make_default_rng())

	var sp_res: Dictionary = sp_sys.cast_spell_from_item(user, targets, use_spell_id, engine, data_db, r)
	if not bool(sp_res.get("success", false)):
		sp_res["item_id"] = item_id
		return sp_res

	sp_res["action"] = "item"
	sp_res["item_id"] = item_id
	sp_res["instance_id"] = String(instance.get("instance_id", ""))
	sp_res["item_consumed"] = false
	sp_res["item_broken"] = false

	# 소모품 차감
	if bool(item_def.get("consume_on_use", false)) and party_inventory != null:
		if bool(item_def.get("stackable", false)):
			sp_res["item_consumed"] = party_inventory.consume_stackable(item_id, 1)
		else:
			var rem: Dictionary = party_inventory.remove_instance(String(instance.get("instance_id", "")))
			sp_res["item_consumed"] = not rem.is_empty()

	# 장비 특수 사용 시 파손 확률 판정
	var break_pct: float = float(item_def.get("break_chance_pct", 0.0))
	if String(item_def.get("category", "")) == "equipment" and break_pct > 0.0:
		if (r.randf() * 100.0) < break_pct:
			sp_res["item_broken"] = true
			if not slot_key.is_empty() and user.source_character != null:
				user.source_character.equipped_items.erase(slot_key)
				user.source_character.equipped_slots[slot_key] = ""
				if slot_key == "main_hand" and String(user.source_character.equipped_slots.get("sub_hand", "")) == OCCUPIED_BY_MAIN:
					user.source_character.equipped_slots["sub_hand"] = ""
			elif party_inventory != null:
				party_inventory.remove_instance(String(instance.get("instance_id", "")))

	return sp_res


## 캠프/비전투 소모품 사용 래퍼 (usable_in에 "camp" 포함된 아이템을 대상 캐릭터에 적용).
func use_camp_item(
	target_character: CharacterData,
	instance: Dictionary,
	party_inventory: PartyInventory,
	data_db: DataDB,
	spell_sys: SpellSystem = null,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if target_character == null or instance.is_empty() or data_db == null or not data_db.is_loaded():
		return {"success": false, "reason": "invalid_args"}

	var item_id: String = String(instance.get("item_id", ""))
	if not data_db.has_item(item_id):
		return {"success": false, "reason": "unknown_item"}
	var item_def: Dictionary = data_db.get_item(item_id)
	var sp_id: String = String(item_def.get("use_spell_id", ""))
	var sp_def: Dictionary = data_db.get_spell(sp_id) if not sp_id.is_empty() else {}
	var eff_type: String = String(sp_def.get("effect_type", ""))

	# 생존 대상 필요 효과에 사망 캐릭터 지정 시 거부 (revive 예외)
	if eff_type != "revive" and not target_character.is_alive():
		return {"success": false, "reason": "target_dead", "item_id": item_id}

	var u_target: CombatUnit = CombatUnit.from_character(target_character, 0, data_db, false)
	var u_actor: CombatUnit = u_target
	if not u_actor.is_alive():
		# 부활 아이템 사용 시 가상의 생존 사용자 래퍼 사용
		u_actor = CombatUnit.new()
		u_actor.unit_id = "camp_user"
		u_actor.hp = 10
		u_actor.mhp = 10

	var res: Dictionary = use_item_effect(
		u_actor,
		[u_target],
		instance,
		null,
		spell_sys,
		party_inventory,
		data_db,
		rng,
		"",
		"camp"
	)
	if bool(res.get("success", false)):
		u_target.sync_to_character()
	return res


func _collect_character_tags(character: CharacterData, data_db: DataDB) -> Array[String]:
	var tags: Array[String] = []
	for t: String in character.tags:
		if not t.is_empty() and not tags.has(t):
			tags.append(t)
	if data_db != null and data_db.is_loaded():
		var r_def: Dictionary = data_db.get_race(character.race_id)
		var r_tags: Variant = r_def.get("tags", [])
		if r_tags is Array:
			for rt: Variant in (r_tags as Array):
				var rt_s: String = String(rt)
				if not rt_s.is_empty() and not tags.has(rt_s):
					tags.append(rt_s)
	return tags


func _make_eval_unit(
	character: CharacterData,
	skill_engine: SkillModifierEngine,
	data_db: DataDB
) -> CombatUnit:
	var u: CombatUnit = CombatUnit.from_character(character, 0, data_db, false)
	skill_engine.sync_unit_skills(u, data_db)
	return u


func _accumulate_float_dict(target: Dictionary, raw_src: Variant) -> void:
	if not (raw_src is Dictionary):
		return
	var src: Dictionary = raw_src as Dictionary
	for k: Variant in src.keys():
		var ks: String = String(k).to_lower()
		target[ks] = float(target.get(ks, 0.0)) + float(src[k])


func _make_default_rng() -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.randomize()
	return r
