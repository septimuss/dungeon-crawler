class_name PartyManager
extends Node

## 고정 6슬롯 파티 관리(null 허용, 이탈 시 앞당김 없음), 대기 보관함(reserve_members),
## 파티 공유 인벤토리(PartyInventory), 골드 관리, 전열(0..2)/후열(3..5) 판정,
## 생존/전멸 판정, 회복/부활 분리, 레벨업 및 직렬화를 담당한다.

signal party_updated()
signal gold_changed(new_gold: int)

const MIN_PARTY_SIZE: int = 1
const MAX_PARTY_SIZE: int = 6
const FRONT_ROW_MAX_SIZE: int = 3
const STARTING_GOLD: int = 100

var gold: int = STARTING_GOLD
var party_slots: Array = [null, null, null, null, null, null] # 고정 길이 6 (CharacterData 또는 null)
var reserve_members: Array[CharacterData] = []
var party_inventory: PartyInventory = PartyInventory.new()
var camp_auto_heal_rule: Dictionary = {
	"hp_threshold_pct": 80,
	"priority_mode": "low_tier_first",
	"preferred_spell_ids": [],
	"reserve_slots_by_tier": {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0},
}

## 하위 호환 프로퍼티 (기존 party_manager.party_members / .members 참조 지원)
## 읽기 시 비어 있지 않은 활성 멤버 배열 반환, 쓰기 시 슬롯 0..N-1에 순서대로 배치하고 나머지는 null 패딩
var party_members: Array[CharacterData]:
	get:
		return get_active_members()
	set(value):
		_reset_empty_slots()
		var idx: int = 0
		for ch: CharacterData in value:
			if idx >= MAX_PARTY_SIZE:
				break
			party_slots[idx] = ch
			idx += 1

var members: Array[CharacterData]:
	get:
		return get_active_members()
	set(value):
		party_members = value


func _ready() -> void:
	if get_party_size() == 0:
		init_default_party()


func _reset_empty_slots() -> void:
	party_slots = [null, null, null, null, null, null]


func clear_party() -> void:
	_reset_empty_slots()
	party_updated.emit()


func init_default_party(data_db: DataDB = null) -> void:
	gold = STARTING_GOLD
	_reset_empty_slots()
	party_slots[0] = _create_member("fighter_1", "전사1", 42, 10, 9)
	party_slots[1] = _create_member("fighter_2", "전사2", 38, 9, 11)
	party_slots[2] = _create_member("paladin", "성기사", 48, 8, 7)
	party_slots[3] = _create_member("rogue", "도적", 30, 9, 15)
	party_slots[4] = _create_member("mage", "마법사", 24, 11, 10)
	(party_slots[4] as CharacterData).class_id = "class_03"
	(party_slots[4] as CharacterData).stats["int"] = 13
	(party_slots[4] as CharacterData).set_spell_slot("school_a", 1, 3, 3)
	(party_slots[4] as CharacterData).learn_spell("spell_fire_bolt")
	(party_slots[4] as CharacterData).learn_spell("spell_sleep_mist")
	party_slots[5] = _create_member("priest", "승려", 32, 6, 8)
	(party_slots[5] as CharacterData).stats["pie"] = 13
	(party_slots[5] as CharacterData).set_spell_slot("school_b", 1, 3, 3)
	(party_slots[5] as CharacterData).learn_spell("spell_minor_heal")
	(party_slots[5] as CharacterData).learn_spell("spell_iron_ward")
	_init_default_reserve_members(data_db)
	party_inventory.clear()
	_equip_starter_gear(data_db)
	camp_auto_heal_rule = _make_default_auto_heal_rule()
	gold_changed.emit(gold)
	party_updated.emit()


## SPEC-13.1: 초기 파티원 6명에게 직업별 기본 무기·갑옷을 감정 완료(is_identified=true) 상태로 장착한다.
func _equip_starter_gear(data_db: DataDB = null) -> void:
	var db: DataDB = _resolve_data_db(data_db)
	if db == null or not db.is_loaded():
		return
	var eq_sys: EquipmentSystem = EquipmentSystem.new()
	var sk_eng: SkillModifierEngine = SkillModifierEngine.new()
	var loadouts: Dictionary = {
		"fighter_1": {"main_hand": "eq_wpn_001", "body": "eq_arm_250"},
		"fighter_2": {"main_hand": "eq_wpn_001", "body": "eq_arm_250"},
		"paladin": {"main_hand": "eq_wpn_001", "body": "eq_arm_250"},
		"rogue": {"main_hand": "eq_wpn_033", "body": "eq_arm_250"},
		"mage": {"main_hand": "eq_wpn_116", "body": "eq_arm_233"},
		"priest": {"main_hand": "eq_wpn_081", "body": "eq_arm_233"},
	}
	for entry: Variant in party_slots:
		if not (entry is CharacterData):
			continue
		var ch: CharacterData = entry as CharacterData
		if not loadouts.has(ch.id):
			continue
		var gear: Dictionary = loadouts[ch.id] as Dictionary
		for slot_key: String in ["main_hand", "body"]:
			var item_id: String = String(gear.get(slot_key, ""))
			if item_id.is_empty() or not db.has_item(item_id):
				continue
			var inst: Dictionary = party_inventory.add_item_instance(item_id, db, 1, true)
			if not inst.is_empty():
				eq_sys.equip_from_inventory(ch, party_inventory, String(inst["instance_id"]), slot_key, sk_eng, db)


func _init_default_reserve_members(data_db: DataDB = null) -> void:
	reserve_members.clear()
	var db: DataDB = _resolve_data_db(data_db)
	if db == null or not db.is_loaded():
		return

	var growth_sys: GrowthSystem = GrowthSystem.new()
	var specs: Array[Dictionary] = [
		{"id": "reserve_1", "name": "알렉스", "race": "origin_01", "cls": "class_01", "align": "lawful", "gender": "male"},
		{"id": "reserve_2", "name": "엘라", "race": "origin_02", "cls": "class_01", "align": "neutral", "gender": "female"},
		{"id": "reserve_3", "name": "카인", "race": "origin_01", "cls": "class_01", "align": "evil", "gender": "male"},
	]
	for spec: Dictionary in specs:
		var ch: CharacterData = growth_sys.create_character(
			String(spec["name"]),
			String(spec["race"]),
			String(spec["cls"]),
			String(spec["align"]),
			String(spec["gender"]),
			db
		)
		if ch != null:
			ch.id = String(spec["id"])
			ch.standing_texture_path = ch.get_default_standing_path()
			ch.face_texture_path = ch.get_default_face_path()
			reserve_members.append(ch)


func _resolve_data_db(explicit_db: DataDB = null) -> DataDB:
	if explicit_db != null and explicit_db.is_loaded():
		return explicit_db
	var parent_node: Node = get_parent()
	if parent_node != null:
		var gs_node: Node = parent_node.get_node_or_null("GameState")
		if gs_node != null and gs_node is GameState:
			var gs_ref: GameState = gs_node as GameState
			if gs_ref.data_db != null and gs_ref.data_db.is_loaded():
				return gs_ref.data_db
	var fallback_db: DataDB = DataDB.new()
	if fallback_db.load_all() == OK:
		return fallback_db
	return null


func get_slots() -> Array:
	return party_slots


func get_member_at(slot_index: int) -> CharacterData:
	if slot_index < 0 or slot_index >= party_slots.size():
		return null
	var entry: Variant = party_slots[slot_index]
	return entry as CharacterData if entry is CharacterData else null


func get_active_members() -> Array[CharacterData]:
	var active: Array[CharacterData] = []
	for entry: Variant in party_slots:
		if entry is CharacterData:
			active.append(entry as CharacterData)
	return active


func get_members() -> Array[CharacterData]:
	return get_active_members()


func get_occupied_slot_indices() -> Array[int]:
	var indices: Array[int] = []
	for i: int in range(party_slots.size()):
		if party_slots[i] is CharacterData:
			indices.append(i)
	return indices


func get_empty_slot_indices() -> Array[int]:
	var indices: Array[int] = []
	for i: int in range(party_slots.size()):
		if party_slots[i] == null:
			indices.append(i)
	return indices


func get_first_empty_slot() -> int:
	for i: int in range(party_slots.size()):
		if party_slots[i] == null:
			return i
	return -1


func get_reserve_members() -> Array[CharacterData]:
	return reserve_members


func get_party_size() -> int:
	var count: int = 0
	for entry: Variant in party_slots:
		if entry is CharacterData:
			count += 1
	return count


func get_reserve_size() -> int:
	return reserve_members.size()


## 지정 슬롯 캐릭터를 대기 보관함으로 이동 (앞당기지 않고 해당 슬롯만 null 유지)
func move_to_reserve(slot_index: int) -> bool:
	if get_party_size() <= MIN_PARTY_SIZE:
		return false
	if slot_index < 0 or slot_index >= MAX_PARTY_SIZE:
		return false
	var ch: CharacterData = get_member_at(slot_index)
	if ch == null:
		return false
	party_slots[slot_index] = null
	reserve_members.append(ch)
	party_updated.emit()
	return true


## 대기 보관함 캐릭터를 지정 빈 슬롯(또는 target_slot == -1 시 첫 번째 빈 슬롯)에 편입
func add_from_reserve(reserve_index: int, target_slot: int = -1) -> bool:
	if get_party_size() >= MAX_PARTY_SIZE:
		return false
	if reserve_index < 0 or reserve_index >= reserve_members.size():
		return false

	var dest_slot: int = -1
	if target_slot == -1:
		dest_slot = get_first_empty_slot()
	elif target_slot >= 0 and target_slot < MAX_PARTY_SIZE and party_slots[target_slot] == null:
		dest_slot = target_slot
	if dest_slot < 0:
		return false

	var ch: CharacterData = reserve_members[reserve_index]
	reserve_members.remove_at(reserve_index)
	if ch == null:
		return false
	party_slots[dest_slot] = ch
	party_updated.emit()
	return true


func add_member(member: CharacterData, target_slot: int = -1) -> bool:
	if member == null:
		return false
	if get_party_size() >= MAX_PARTY_SIZE:
		return false

	var dest_slot: int = -1
	if target_slot == -1:
		dest_slot = get_first_empty_slot()
	elif target_slot >= 0 and target_slot < MAX_PARTY_SIZE and party_slots[target_slot] == null:
		dest_slot = target_slot
	if dest_slot < 0:
		return false

	party_slots[dest_slot] = member
	party_updated.emit()
	return true


func remove_member(slot_index: int, allow_empty: bool = false) -> bool:
	if slot_index < 0 or slot_index >= MAX_PARTY_SIZE:
		return false
	if party_slots[slot_index] == null:
		return false
	if not allow_empty and get_party_size() <= MIN_PARTY_SIZE:
		return false
	party_slots[slot_index] = null
	party_updated.emit()
	return true


## 고정 6슬롯 간 위치 교환 (빈 슬롯 null과의 교환도 허용해 전열/후열 자유 배치 지원)
func swap_members(slot_a: int, slot_b: int) -> bool:
	if slot_a < 0 or slot_a >= MAX_PARTY_SIZE:
		return false
	if slot_b < 0 or slot_b >= MAX_PARTY_SIZE:
		return false
	if slot_a == slot_b:
		return true
	var tmp: Variant = party_slots[slot_a]
	party_slots[slot_a] = party_slots[slot_b]
	party_slots[slot_b] = tmp
	party_updated.emit()
	return true


## 전열(슬롯 인덱스 0..2) 판정 — 빈 슬롯 여부와 무관하게 슬롯 기준 유지
func is_front_row(slot_index: int) -> bool:
	return slot_index >= 0 and slot_index < FRONT_ROW_MAX_SIZE


## 후열(슬롯 인덱스 3..5) 판정 — 빈 슬롯 여부와 무관하게 슬롯 기준 유지
func is_back_row(slot_index: int) -> bool:
	return slot_index >= FRONT_ROW_MAX_SIZE and slot_index < MAX_PARTY_SIZE


func get_alive_members() -> Array[CharacterData]:
	var alive: Array[CharacterData] = []
	for entry: Variant in party_slots:
		if entry is CharacterData and (entry as CharacterData).is_alive():
			alive.append(entry as CharacterData)
	return alive


## 생존 파티원의 고정 슬롯 인덱스(0..5) 목록 반환
func get_alive_indices() -> Array[int]:
	var indices: Array[int] = []
	for i: int in range(party_slots.size()):
		var ch: CharacterData = get_member_at(i)
		if ch != null and ch.is_alive():
			indices.append(i)
	return indices


func is_party_wiped() -> bool:
	for entry: Variant in party_slots:
		if entry is CharacterData and (entry as CharacterData).is_alive():
			return false
	return true


func is_wiped_out() -> bool:
	return is_party_wiped()


func has_dead_members() -> bool:
	for entry: Variant in party_slots:
		if entry is CharacterData and not (entry as CharacterData).is_alive():
			return true
	return false


func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	gold_changed.emit(gold)
	party_updated.emit()


func spend_gold(amount: int) -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	party_updated.emit()
	return true


func grant_exp_to_alive(total_exp: int) -> int:
	var alive: Array[CharacterData] = get_alive_members()
	if alive.is_empty() or total_exp <= 0:
		return 0

	var per_member: int = maxi(1, int(total_exp / alive.size()))
	for member: CharacterData in alive:
		member.exp += per_member

	party_updated.emit()
	return per_member


## 생존 파티원 HP·주문 슬롯 전액 회복
func heal_alive_members() -> int:
	var count: int = 0
	for entry: Variant in party_slots:
		if entry is CharacterData:
			var member: CharacterData = entry as CharacterData
			if member.is_alive() and (member.chp < member.mhp or member.has_spent_spell_slots()):
				member.heal_full()
				count += 1
	if count > 0:
		party_updated.emit()
	return count


## 사망 파티원 부활 및 HP 전액 회복
func revive_dead_members() -> int:
	var count: int = 0
	for entry: Variant in party_slots:
		if entry is CharacterData:
			var member: CharacterData = entry as CharacterData
			if not member.is_alive():
				member.heal_full()
				count += 1
	if count > 0:
		party_updated.emit()
	return count


func heal_all() -> void:
	heal_alive_members()
	revive_dead_members()
	party_updated.emit()


## 여관 숙박 시 호출: 조건 충족 캐릭터 다중 레벨업 판정 및 결과 반환
func try_level_up_all(data_db: DataDB = null) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var growth_sys: GrowthSystem = GrowthSystem.new() if (data_db != null and data_db.is_loaded()) else null

	for entry: Variant in party_slots:
		if not (entry is CharacterData):
			continue
		var member: CharacterData = entry as CharacterData
		if not member.is_alive():
			continue

		if growth_sys != null:
			var res: Dictionary = growth_sys.process_inn_level_up(member, data_db)
			if bool(res.get("leveled_up", false)):
				results.append({
					"id": member.id,
					"display_name": member.display_name,
					"levels_gained": int(res.get("levels_gained", 0)),
					"new_level": int(res.get("new_level", member.level)),
					"mhp_gain": int(res.get("mhp_gained", 0)),
					"atk_gain": 0,
					"dex_gain": 0,
					"bp_gain": int(res.get("bp_gained", 0)),
				})
		else:
			var levels_gained: int = 0
			var total_mhp: int = 0
			var total_atk: int = 0
			var total_dex: int = 0
			while member.can_level_up():
				var gain: Dictionary = member.apply_level_up()
				levels_gained += 1
				total_mhp += int(gain.get("mhp_gain", 0))
				total_atk += int(gain.get("atk_gain", 0))
				total_dex += int(gain.get("dex_gain", 0))
			if levels_gained > 0:
				results.append({
					"id": member.id,
					"display_name": member.display_name,
					"levels_gained": levels_gained,
					"new_level": member.level,
					"mhp_gain": total_mhp,
					"atk_gain": total_atk,
					"dex_gain": total_dex,
					"bp_gain": 0,
				})

	if not results.is_empty():
		party_updated.emit()
	return results


func to_dict() -> Dictionary:
	# 고정 6슬롯 직렬화 (빈 슬롯은 null로 유지)
	var party_arr: Array = []
	for i: int in range(MAX_PARTY_SIZE):
		var member: CharacterData = get_member_at(i)
		party_arr.append(member.to_dict() if member != null else null)

	var reserve_arr: Array[Dictionary] = []
	for reserve_ch: CharacterData in reserve_members:
		if reserve_ch != null:
			reserve_arr.append(reserve_ch.to_dict())

	var reserve_slots_out: Dictionary = {}
	var raw_res_map: Variant = camp_auto_heal_rule.get("reserve_slots_by_tier", {})
	if raw_res_map is Dictionary:
		for t: int in range(1, CharacterData.MAX_SPELL_TIER + 1):
			var v: Variant = (raw_res_map as Dictionary).get(t, (raw_res_map as Dictionary).get(str(t), 0))
			reserve_slots_out[str(t)] = maxi(0, int(v))
	else:
		for t: int in range(1, CharacterData.MAX_SPELL_TIER + 1):
			reserve_slots_out[str(t)] = 0

	var rule_out: Dictionary = {
		"hp_threshold_pct": clampi(int(camp_auto_heal_rule.get("hp_threshold_pct", 80)), 1, 100),
		"priority_mode": String(camp_auto_heal_rule.get("priority_mode", "low_tier_first")),
		"preferred_spell_ids": (camp_auto_heal_rule.get("preferred_spell_ids", []) as Array).duplicate() if camp_auto_heal_rule.get("preferred_spell_ids", null) is Array else [],
		"reserve_slots_by_tier": reserve_slots_out,
	}

	return {
		"gold": gold,
		"party": party_arr,
		"reserve_members": reserve_arr,
		"party_inventory": party_inventory.to_dict(),
		"camp_auto_heal_rule": rule_out,
	}


func from_dict(data: Dictionary) -> bool:
	if not data.has("party") or not (data["party"] is Array):
		return false

	var raw_party: Array = data["party"]
	if raw_party.is_empty():
		return false

	# 고정 6슬롯 복원 (구버전 압축 배열 1~6은 0..N-1에 채우고 나머지를 null 패딩)
	var loaded_slots: Array = [null, null, null, null, null, null]
	var occupied_count: int = 0
	var limit: int = mini(raw_party.size(), MAX_PARTY_SIZE)
	for i: int in range(limit):
		var item: Variant = raw_party[i]
		if item == null:
			loaded_slots[i] = null
		elif item is Dictionary:
			loaded_slots[i] = CharacterData.from_dict(item as Dictionary)
			occupied_count += 1
		else:
			return false

	if occupied_count <= 0:
		return false

	party_slots = loaded_slots
	gold = maxi(0, int(data.get("gold", STARTING_GOLD)))

	var loaded_reserves: Array[CharacterData] = []
	if data.has("reserve_members") and data["reserve_members"] is Array:
		for r_item: Variant in (data["reserve_members"] as Array):
			if r_item is Dictionary:
				loaded_reserves.append(CharacterData.from_dict(r_item as Dictionary))
	reserve_members = loaded_reserves

	if data.has("party_inventory") and data["party_inventory"] is Dictionary:
		party_inventory.from_dict(data["party_inventory"] as Dictionary)
	else:
		party_inventory.clear()

	# SPEC-12: camp_auto_heal_rule 복원 (구버전 세이브 누락 시 안전 기본값 초기화)
	camp_auto_heal_rule = _normalize_auto_heal_rule(data.get("camp_auto_heal_rule", null))

	gold_changed.emit(gold)
	party_updated.emit()
	return true


static func _make_default_auto_heal_rule() -> Dictionary:
	return {
		"hp_threshold_pct": 80,
		"priority_mode": "low_tier_first",
		"preferred_spell_ids": [],
		"reserve_slots_by_tier": {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0},
	}


static func _normalize_auto_heal_rule(raw_rule: Variant) -> Dictionary:
	var out: Dictionary = _make_default_auto_heal_rule()
	if not (raw_rule is Dictionary):
		return out
	var src: Dictionary = raw_rule as Dictionary
	out["hp_threshold_pct"] = clampi(int(src.get("hp_threshold_pct", 80)), 1, 100)
	var mode_str: String = String(src.get("priority_mode", "low_tier_first"))
	if mode_str in ["low_tier_first", "high_tier_first", "preferred_ids"]:
		out["priority_mode"] = mode_str
	var pref_out: Array[String] = []
	var pref_raw: Variant = src.get("preferred_spell_ids", [])
	if pref_raw is Array:
		for item: Variant in (pref_raw as Array):
			var sp_s: String = String(item).strip_edges()
			if not sp_s.is_empty():
				pref_out.append(sp_s)
	out["preferred_spell_ids"] = pref_out
	var res_out: Dictionary = {}
	var res_raw: Variant = src.get("reserve_slots_by_tier", {})
	for t: int in range(1, CharacterData.MAX_SPELL_TIER + 1):
		var val: int = 0
		if res_raw is Dictionary:
			var rd: Dictionary = res_raw as Dictionary
			if rd.has(t):
				val = int(rd[t])
			elif rd.has(str(t)):
				val = int(rd[str(t)])
		res_out[t] = maxi(0, val)
	out["reserve_slots_by_tier"] = res_out
	return out


func _create_member(
	id_val: String,
	name_val: String,
	mhp_val: int,
	atk_val: int,
	dex_val: int
) -> CharacterData:
	var ch: CharacterData = CharacterData.new()
	ch.id = id_val
	ch.display_name = name_val
	ch.level = 1
	ch.exp = 0
	ch.mhp = mhp_val
	ch.chp = mhp_val
	ch.atk = atk_val
	ch.dex = dex_val
	ch.standing_texture_path = ch.get_default_standing_path()
	ch.face_texture_path = ch.get_default_face_path()
	return ch
