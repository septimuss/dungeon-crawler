class_name PartyManager
extends Node

## 초기 6인 파티 생성·보관, 골드 관리, 생존/전멸 판정, 회복/부활 분리, 레벨업, 직렬화.

signal party_updated()
signal gold_changed(new_gold: int)

const STARTING_GOLD: int = 100

var gold: int = STARTING_GOLD
var members: Array[CharacterData] = []


func _ready() -> void:
	if members.is_empty():
		init_default_party()


func init_default_party() -> void:
	gold = STARTING_GOLD
	members.clear()
	members.append(_create_member("fighter_1", "전사1", 42, 6, 10, 9, ["power_strike"]))
	members.append(_create_member("fighter_2", "전사2", 38, 6, 9, 11, ["power_strike"]))
	members.append(_create_member("paladin", "성기사", 48, 10, 8, 7, ["power_strike", "heal"]))
	members.append(_create_member("rogue", "도적", 30, 6, 9, 15, ["power_strike"]))
	members.append(_create_member("mage", "마법사", 24, 16, 11, 10, ["fireball"]))
	members.append(_create_member("priest", "승려", 32, 16, 6, 8, ["heal", "party_heal"]))
	gold_changed.emit(gold)
	party_updated.emit()


func get_members() -> Array[CharacterData]:
	return members


func get_alive_members() -> Array[CharacterData]:
	var alive: Array[CharacterData] = []
	for member: CharacterData in members:
		if member.is_alive():
			alive.append(member)
	return alive


func get_alive_indices() -> Array[int]:
	var indices: Array[int] = []
	for i: int in range(members.size()):
		if members[i].is_alive():
			indices.append(i)
	return indices


func is_wiped_out() -> bool:
	return get_alive_members().is_empty()


func has_dead_members() -> bool:
	for member: CharacterData in members:
		if not member.is_alive():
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


## 생존 파티원 HP·MP 전액 회복 (추후 여관/사원 분리 대비)
func heal_alive_members() -> int:
	var count: int = 0
	for member: CharacterData in members:
		if member.is_alive() and (member.chp < member.mhp or member.cmp < member.mmp):
			member.heal_full()
			count += 1
	if count > 0:
		party_updated.emit()
	return count


## 사망 파티원 부활 및 HP 전액 회복 (추후 사원 시설로 분리하기 쉽도록 별도 메서드 제공)
func revive_dead_members() -> int:
	var count: int = 0
	for member: CharacterData in members:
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
func try_level_up_all() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for member: CharacterData in members:
		if not member.is_alive():
			continue
		var levels_gained: int = 0
		var total_mhp: int = 0
		var total_mmp: int = 0
		var total_atk: int = 0
		var total_dex: int = 0
		while member.can_level_up():
			var gain: Dictionary = member.apply_level_up()
			levels_gained += 1
			total_mhp += int(gain.get("mhp_gain", 0))
			total_mmp += int(gain.get("mmp_gain", 0))
			total_atk += int(gain.get("atk_gain", 0))
			total_dex += int(gain.get("dex_gain", 0))
		if levels_gained > 0:
			results.append({
				"id": member.id,
				"display_name": member.display_name,
				"levels_gained": levels_gained,
				"new_level": member.level,
				"mhp_gain": total_mhp,
				"mmp_gain": total_mmp,
				"atk_gain": total_atk,
				"dex_gain": total_dex,
			})

	if not results.is_empty():
		party_updated.emit()
	return results


func to_dict() -> Dictionary:
	var party_arr: Array[Dictionary] = []
	for member: CharacterData in members:
		party_arr.append(member.to_dict())
	return {
		"gold": gold,
		"party": party_arr,
	}


func from_dict(data: Dictionary) -> bool:
	if not data.has("party") or not (data["party"] is Array):
		return false

	var raw_party: Array = data["party"]
	if raw_party.is_empty():
		return false

	var loaded_members: Array[CharacterData] = []
	for item: Variant in raw_party:
		if not (item is Dictionary):
			return false
		loaded_members.append(CharacterData.from_dict(item as Dictionary))

	members = loaded_members
	gold = maxi(0, int(data.get("gold", STARTING_GOLD)))
	gold_changed.emit(gold)
	party_updated.emit()
	return true


func _create_member(
	id_val: String,
	name_val: String,
	mhp_val: int,
	mmp_val: int,
	atk_val: int,
	dex_val: int,
	skill_ids: Array[String] = []
) -> CharacterData:
	var ch: CharacterData = CharacterData.new()
	ch.id = id_val
	ch.display_name = name_val
	ch.level = 1
	ch.exp = 0
	ch.mhp = mhp_val
	ch.chp = mhp_val
	ch.mmp = mmp_val
	ch.cmp = mmp_val
	ch.atk = atk_val
	ch.dex = dex_val
	ch.skills = CharacterData.load_skills_by_ids(skill_ids)
	ch.standing_texture_path = ch.get_default_standing_path()
	ch.face_texture_path = ch.get_default_face_path()
	return ch
