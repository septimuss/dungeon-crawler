class_name StatusSystem
extends RefCounted

## 상태이상 8종 + DEAD, 버프/디버프 중첩·초기화, 특수공격 및 방어 장벽 시스템 (SPEC-10: C05, C06, C07).

enum StatusId {
	SLEEP = 0,
	POISON = 1,
	PARALYZE = 2,
	SILENCE = 3,
	CONFUSE = 4,
	CHARM = 5,
	PETRIFY = 6,
	FEAR = 7,
	DEAD = 8,
}

const STATUS_KEYS: Dictionary = {
	StatusId.SLEEP: "sleep",
	StatusId.POISON: "poison",
	StatusId.PARALYZE: "paralyze",
	StatusId.SILENCE: "silence",
	StatusId.CONFUSE: "confuse",
	StatusId.CHARM: "charm",
	StatusId.PETRIFY: "petrify",
	StatusId.FEAR: "fear",
	StatusId.DEAD: "dead",
}

const STEAL_BYPASS_STATUSES: Array[int] = [
	StatusId.SLEEP,
	StatusId.PARALYZE,
	StatusId.CONFUSE,
	StatusId.CHARM,
	StatusId.PETRIFY,
	StatusId.FEAR,
]

## SPEC-18: UI 표시용 상태이상 정렬 순서 단일 진실 공급원 (StatusPanelUI & EquipmentDetailPanelUI 공용).
const DISPLAY_STATUS_IDS: Array[String] = [
	"sleep",
	"poison",
	"paralyze",
	"silence",
	"confuse",
	"charm",
	"petrify",
	"behead",
	"drain",
]

const DISPLAY_STATUS_META: Dictionary = {
	"sleep": {"name_key": "UI_STATUS_AIL_SLEEP", "aliases": ["sleep"], "is_special": false},
	"poison": {"name_key": "UI_STATUS_AIL_POISON", "aliases": ["poison"], "is_special": false},
	"paralyze": {"name_key": "UI_STATUS_AIL_PARALYZE", "aliases": ["paralyze", "paralysis"], "is_special": false},
	"silence": {"name_key": "UI_STATUS_AIL_SILENCE", "aliases": ["silence"], "is_special": false},
	"confuse": {"name_key": "UI_STATUS_AIL_CONFUSE", "aliases": ["confuse", "confusion"], "is_special": false},
	"charm": {"name_key": "UI_STATUS_AIL_CHARM", "aliases": ["charm"], "is_special": false},
	"petrify": {"name_key": "UI_STATUS_AIL_PETRIFY", "aliases": ["petrify"], "is_special": false},
	"behead": {"name_key": "UI_STATUS_AIL_BEHEAD", "aliases": ["behead"], "is_special": true},
	"drain": {"name_key": "UI_STATUS_AIL_DRAIN", "aliases": ["drain", "level_drain"], "is_special": true},
}


static func get_display_status_name_key(status_id: String) -> String:
	var clean_id: String = status_id.strip_edges().to_lower()
	if DISPLAY_STATUS_META.has(clean_id):
		return String((DISPLAY_STATUS_META[clean_id] as Dictionary).get("name_key", clean_id))
	return "UI_STATUS_AIL_%s" % clean_id.to_upper()


static func get_display_status_specs(status_ids: Array[String] = DISPLAY_STATUS_IDS) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	for raw_id: String in status_ids:
		var clean_id: String = raw_id.strip_edges().to_lower()
		if clean_id.is_empty():
			continue
		if DISPLAY_STATUS_META.has(clean_id):
			var meta: Dictionary = DISPLAY_STATUS_META[clean_id] as Dictionary
			specs.append({
				"id": clean_id,
				"name_key": String(meta["name_key"]),
				"aliases": (meta["aliases"] as Array).duplicate(),
				"is_special": bool(meta["is_special"]),
			})
		else:
			specs.append({
				"id": clean_id,
				"name_key": "UI_STATUS_AIL_%s" % clean_id.to_upper(),
				"aliases": [clean_id],
				"is_special": false,
			})
	return specs


static func get_status_key(status: StatusId) -> String:
	return String(STATUS_KEYS.get(status, "unknown"))


static func get_status_id_from_key(status_key: String) -> int:
	var k: String = status_key.to_lower()
	for sid: Variant in STATUS_KEYS.keys():
		if String(STATUS_KEYS[sid]) == k:
			return int(sid)
	return -1


static func is_incapacitated_for_steal(unit: CombatUnit) -> bool:
	if unit == null or not unit.is_alive():
		return false
	for st_id: int in STEAL_BYPASS_STATUSES:
		if unit.status_effects.has(st_id):
			return true
	return false


func has_status(unit: CombatUnit, status: StatusId) -> bool:
	return unit != null and unit.status_effects.has(int(status))


func remove_status(unit: CombatUnit, status: StatusId) -> bool:
	if unit == null or not unit.status_effects.has(int(status)):
		return false
	unit.status_effects.erase(int(status))
	return true


## C05: 상태이상 적용 (대상 내성 % 차감 후 확률 판정)
func apply_status(
	target: CombatUnit,
	status: StatusId,
	base_chance_pct: float,
	rng: RandomNumberGenerator = null
) -> bool:
	if target == null:
		return false

	if status == StatusId.DEAD:
		target.take_damage(target.hp)
		return true

	if not target.is_alive():
		return false

	var r: RandomNumberGenerator = rng if rng != null else _make_default_rng()
	var st_key: String = get_status_key(status)
	var resist_pct: float = target.get_effective_status_resist(st_key)
	var eff_chance: float = clampf(base_chance_pct - resist_pct, 0.0, 100.0)

	if eff_chance <= 0.0:
		return false
	if eff_chance < 100.0 and (r.randf() * 100.0) >= eff_chance:
		return false

	target.status_effects[int(status)] = {"turns": 0}
	return true


## C05: 턴 종료 시 종족·스탯 기반 자연 회복 판정 (DEAD 제외)
func process_turn_end_recovery(
	unit: CombatUnit,
	data_db: DataDB = null,
	rng: RandomNumberGenerator = null
) -> Array[int]:
	var recovered: Array[int] = []
	if unit == null or not unit.is_alive() or unit.status_effects.is_empty():
		return recovered

	var r: RandomNumberGenerator = rng if rng != null else _make_default_rng()
	var base_rec_pct: float = 15.0
	var stat_bonus_pct: float = float(unit.luc) * 0.5

	if unit.source_character != null:
		var ch: CharacterData = unit.source_character
		stat_bonus_pct = float(ch.get_stat("vit") + ch.get_stat("luc")) * 0.5
		if data_db != null and data_db.is_loaded():
			var race_def: Dictionary = data_db.get_race(ch.race_id)
			if not race_def.is_empty():
				base_rec_pct = float(race_def.get("status_recovery_pct", base_rec_pct))
	elif unit.monster_def.has("status_recovery_pct"):
		base_rec_pct = float(unit.monster_def["status_recovery_pct"])

	var keys: Array = unit.status_effects.keys()
	for raw_k: Variant in keys:
		var st_id: int = int(raw_k)
		if st_id == int(StatusId.DEAD):
			continue
		var entry: Dictionary = unit.status_effects[st_id] as Dictionary if unit.status_effects[st_id] is Dictionary else {"turns": 0}
		var turns: int = int(entry.get("turns", 0)) + 1
		entry["turns"] = turns
		var rec_pct: float = clampf(base_rec_pct + stat_bonus_pct + float(turns) * 5.0, 0.0, 100.0)
		if rec_pct >= 100.0 or (r.randf() * 100.0) < rec_pct:
			unit.status_effects.erase(st_id)
			recovered.append(st_id)
		else:
			unit.status_effects[st_id] = entry

	return recovered


func process_turn_end_poison(unit: CombatUnit) -> int:
	if unit == null or not unit.is_alive() or not has_status(unit, StatusId.POISON):
		return 0
	var dmg: int = maxi(1, int(round(float(unit.mhp) * 0.10)))
	return unit.take_damage(dmg)


## C06: 전투 종료까지 지속되는 버프/디버프 중첩 및 상한 클램프
func apply_buff(target: CombatUnit, buff_id: String, delta_value: float, max_cap: float) -> void:
	if target == null or buff_id.strip_edges().is_empty():
		return

	var cur_stacks: int = 0
	var cur_val: float = 0.0
	if target.buffs.has(buff_id) and target.buffs[buff_id] is Dictionary:
		var existing: Dictionary = target.buffs[buff_id] as Dictionary
		cur_stacks = int(existing.get("stacks", 0))
		cur_val = float(existing.get("value", 0.0))

	var next_val: float = cur_val + delta_value
	if max_cap > 0.0 and delta_value >= 0.0:
		next_val = minf(next_val, max_cap)
	elif max_cap < 0.0 and delta_value <= 0.0:
		next_val = maxf(next_val, max_cap)
	elif is_zero_approx(max_cap):
		next_val = 0.0

	target.buffs[buff_id] = {
		"stacks": cur_stacks + 1,
		"value": next_val,
	}


## C06: 버프/디버프 일괄 초기화 (초기화 주문 훅)
func clear_all_buffs(target: CombatUnit) -> void:
	if target == null:
		return
	target.buffs.clear()


func add_barrier(target: CombatUnit, barrier_type: String, stacks: int = 1) -> int:
	if target == null or stacks <= 0:
		return 0
	var cur: int = int(target.barriers.get(barrier_type, 0))
	var next_val: int = cur + stacks
	target.barriers[barrier_type] = next_val
	return next_val


## C07: 특수공격(즉사, 목베기, 레벨 드레인, 브레스) 및 방어 장벽 스택 무효화 판정
func resolve_special_attack(
	attacker: CombatUnit,
	target: CombatUnit,
	special_type: String,
	base_chance_pct: float,
	data_db: DataDB = null,
	rng: RandomNumberGenerator = null,
	levels_to_drain: int = 1
) -> Dictionary:
	if target == null or not target.is_alive():
		return {
			"triggered": false,
			"blocked_by_barrier": false,
			"special_type": special_type,
		}

	# 방어 장벽 스택 검사 (드레인 / 브레스 무효 스택 1 소모)
	if special_type == "level_drain" and int(target.barriers.get("drain", 0)) > 0:
		var rem_drain: int = int(target.barriers["drain"]) - 1
		target.barriers["drain"] = rem_drain
		return {
			"triggered": false,
			"blocked_by_barrier": true,
			"barrier_type": "drain",
			"remaining_stacks": rem_drain,
			"special_type": special_type,
		}
	if special_type == "breath" and int(target.barriers.get("breath", 0)) > 0:
		var rem_breath: int = int(target.barriers["breath"]) - 1
		target.barriers["breath"] = rem_breath
		return {
			"triggered": false,
			"blocked_by_barrier": true,
			"barrier_type": "breath",
			"remaining_stacks": rem_breath,
			"special_type": special_type,
		}

	var r: RandomNumberGenerator = rng if rng != null else _make_default_rng()
	var resist_pct: float = target.get_effective_special_resist(special_type)
	var eff_chance: float = clampf(base_chance_pct - resist_pct, 0.0, 100.0)
	if eff_chance <= 0.0 or (eff_chance < 100.0 and (r.randf() * 100.0) >= eff_chance):
		return {
			"triggered": false,
			"blocked_by_barrier": false,
			"special_type": special_type,
			"attacker_id": attacker.unit_id if attacker != null else "",
		}

	var result: Dictionary = {
		"triggered": true,
		"blocked_by_barrier": false,
		"special_type": special_type,
		"attacker_id": attacker.unit_id if attacker != null else "",
		"target_id": target.unit_id,
	}

	match special_type:
		"instant_death", "behead":
			apply_status(target, StatusId.DEAD, 100.0, r)
			result["killed"] = not target.is_alive()
		"level_drain":
			if target.source_character != null:
				var gs: GrowthSystem = GrowthSystem.new()
				var drain_info: Dictionary = gs.apply_level_drain(target.source_character, levels_to_drain, data_db)
				target.level = target.source_character.level
				result["drain_result"] = drain_info
			else:
				var old_lv: int = target.level
				target.level = maxi(1, target.level - maxi(1, levels_to_drain))
				result["drain_result"] = {
					"changed": target.level != old_lv,
					"old_level": old_lv,
					"new_level": target.level,
					"levels_actually_lost": old_lv - target.level,
				}
		"breath":
			result["breath_hit"] = true

	return result


func _make_default_rng() -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.randomize()
	return r
