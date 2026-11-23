class_name CharacterData
extends Resource

## 아군 파티원 1명의 기본 스탯 및 전투 상태 데이터 리소스.

@export var id: String = ""
@export var display_name: String = ""
@export var level: int = 1
@export var exp: int = 0
@export var mhp: int = 30
@export var chp: int = 30
@export var atk: int = 8
@export var dex: int = 10


func is_alive() -> bool:
	return chp > 0


func take_damage(amount: int) -> int:
	var dmg: int = maxi(0, amount)
	chp = maxi(0, chp - dmg)
	return dmg


func heal_full() -> void:
	chp = mhp
