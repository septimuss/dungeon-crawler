class_name PartyManager
extends Node

## 초기 6인 파티 생성·보관, 생존/전멸 판정, 경험치 지급, 전멸 시 회복 처리.

signal party_updated()

var members: Array[CharacterData] = []


func _ready() -> void:
	if members.is_empty():
		init_default_party()


func init_default_party() -> void:
	members.clear()
	members.append(_create_member("fighter_1", "전사1", 42, 10, 9))
	members.append(_create_member("fighter_2", "전사2", 38, 9, 11))
	members.append(_create_member("paladin", "성기사", 48, 8, 7))
	members.append(_create_member("rogue", "도적", 30, 9, 15))
	members.append(_create_member("mage", "마법사", 24, 11, 10))
	members.append(_create_member("priest", "승려", 32, 6, 8))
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


func grant_exp_to_alive(total_exp: int) -> int:
	var alive: Array[CharacterData] = get_alive_members()
	if alive.is_empty() or total_exp <= 0:
		return 0

	var per_member: int = maxi(1, int(total_exp / alive.size()))
	for member: CharacterData in alive:
		member.exp += per_member

	party_updated.emit()
	return per_member


func heal_all() -> void:
	for member: CharacterData in members:
		member.heal_full()
	party_updated.emit()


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
	return ch
