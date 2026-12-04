class_name CombatUnit
extends RefCounted

## 전투 코어 엔진의 단일 유닛 래퍼 (SPEC-10, 순수 RefCounted).
## - 아군 파티원(1~6인, 고정 6슬롯), 전투 한정 소환수(+1 슬롯), 적(최대 4그룹)을 공통 인터페이스로 표현
## - 역방향 AC(음수 허용), 사거리 S/M/L, 상태이상/버프/방어 장벽/2단계 훔치기 상태를 관리

enum Side {
	ALLY,
	ENEMY,
}

enum UnitKind {
	PARTY_MEMBER,
	SUMMON,
	ENEMY_MONSTER,
}

const DEAD_STATUS_KEY: int = 8 # StatusSystem.StatusId.DEAD 와 일치

const STATUS_NAME_TO_ID: Dictionary = {
	"sleep": 0,
	"poison": 1,
	"paralyze": 2,
	"silence": 3,
	"confuse": 4,
	"charm": 5,
	"petrify": 6,
	"fear": 7,
	"dead": 8,
}

const RANGE_RANK: Dictionary = {
	"S": 0,
	"M": 1,
	"L": 2,
}

var unit_id: String = ""
var display_name: String = ""
var side: CombatUnit.Side = CombatUnit.Side.ALLY
var kind: CombatUnit.UnitKind = CombatUnit.UnitKind.PARTY_MEMBER
var slot_index: int = 0
var group_index: int = 0
var is_front_row: bool = true

var source_character: CharacterData = null
var monster_def: Dictionary = {}

var hp: int = 1
var mhp: int = 1
var ac: int = 10 # 역방향 AC (낮을수록 회피 유리, 음수 허용)
var agi: int = 10
var luc: int = 10
var level: int = 1
var base_hits: int = 1
var hit_bonus: int = 0
var base_dmg_min: int = 2
var base_dmg_max: int = 6
var weapon_range: String = "S" # "S", "M", "L"
var attack_element: String = "physical"

var element_attack_pct: Dictionary = {} # element_id -> float (%)
var element_resists: Dictionary = {}    # element_id -> float (%, 100=무효, >100=흡수)
var spell_resists: Dictionary = {}      # school.resist_key | "all" -> float (%, 100=무효, >100=흡수)
var status_resists: Dictionary = {}     # status_key -> float (%)
var special_resists: Dictionary = {}    # "instant_death"|"behead"|"level_drain"|"breath" -> float (%)
var race_tags: Array[String] = []
var race_multiplier_tiers: Dictionary = {} # race_tag -> "×"|"△"|"-"|"○"|"☆"|"S"|"!"

var is_hidden: bool = false
var is_guarding: bool = false
var is_unsummoned: bool = false

var status_effects: Dictionary = {} # int(StatusId) -> Dictionary
var buffs: Dictionary = {}          # buff_id -> { "stacks": int, "value": float }
var barriers: Dictionary = {
	"drain": 0,
	"breath": 0,
}

var stealable_items: Array[Dictionary] = []
var equipment_unlocked: bool = false

# SPEC-11: 스킬 모디파이어 엔진 연동 상태 및 on_stat_calc 파생 보정치
var skill_ids: Array[String] = []
var skill_battle_uses: Dictionary = {} # skill_id -> int (전투 종료 시 초기화)
var unlocked_commands: Array[String] = []
var mod_ac_add: int = 0
var mod_hits_add: int = 0
var mod_hit_rate_add: int = 0
var mod_resist_add: Dictionary = {}      # status_or_special_id | "all" -> float
var mod_element_atk_add: Dictionary = {} # element_id -> float
var mod_element_def_add: Dictionary = {} # element_id -> float
var mod_race_mult_step: Dictionary = {}  # race_tag | "all" -> int
var mod_range_override: String = ""

# SPEC-13: 장착 장비 합산 태그 및 공격 시 상태/특수 부여 확률
var equipped_tags: Array[String] = []
var equip_status_inflict: Dictionary = {}  # status_key -> float (%)
var equip_special_inflict: Dictionary = {} # special_key -> float (%)


static func from_character(
	ch: CharacterData,
	slot_idx: int,
	data_db: DataDB = null,
	apply_equipment: bool = true
) -> CombatUnit:
	var u: CombatUnit = CombatUnit.new()
	u.side = CombatUnit.Side.ALLY
	u.kind = CombatUnit.UnitKind.PARTY_MEMBER
	u.slot_index = slot_idx
	u.group_index = 0
	u.is_front_row = slot_idx < PartyManager.FRONT_ROW_MAX_SIZE
	u.source_character = ch

	if ch == null:
		u.unit_id = "ally_%d" % slot_idx
		return u

	u.sync_from_character(data_db, null, apply_equipment)
	return u


## SPEC-13 I03: CharacterData 기본 능력치 + 장착 장비 스탯을 CombatUnit에 실시간 동기화.
func sync_from_character(
	data_db: DataDB = null,
	skill_engine: SkillModifierEngine = null,
	apply_equipment: bool = true
) -> void:
	if source_character == null:
		return
	var ch: CharacterData = source_character
	unit_id = ch.id if not ch.id.is_empty() else ("ally_%d" % slot_index)
	display_name = ch.display_name
	mhp = maxi(1, ch.mhp)
	hp = clampi(ch.chp, 0, mhp)
	level = maxi(1, ch.level)
	agi = maxi(1, ch.get_stat("agi") if ch.stats.has("agi") else ch.dex)
	luc = maxi(1, ch.get_stat("luc") if ch.stats.has("luc") else 8)

	var base_ac: int = 10
	var attack_step_lv: int = 5
	var str_val: int = ch.get_stat("str")
	var base_atk: int = maxi(ch.atk, str_val)
	base_dmg_min = maxi(1, int(floor(float(base_atk) * 0.75)))
	base_dmg_max = maxi(base_dmg_min, int(ceil(float(base_atk) * 1.25)))
	hit_bonus = 0
	weapon_range = "S" if is_front_row else "M"
	element_attack_pct.clear()
	element_resists.clear()
	spell_resists.clear()
	status_resists.clear()
	special_resists.clear()
	race_tags.clear()
	race_multiplier_tiers.clear()
	equipped_tags.clear()
	equip_status_inflict.clear()
	equip_special_inflict.clear()

	for t: String in ch.tags:
		if not t.is_empty() and not race_tags.has(t):
			race_tags.append(t)

	if data_db != null and data_db.is_loaded():
		var race_def: Dictionary = data_db.get_race(ch.race_id)
		if not race_def.is_empty():
			base_ac = int(race_def.get("base_ac", 10))
			var base_spell_res: float = float(race_def.get("spell_resist", 0.0))
			if not is_zero_approx(base_spell_res):
				spell_resists["all"] = base_spell_res
			var base_status_res: float = float(race_def.get("status_resist_base_pct", 0.0))
			if base_status_res > 0.0:
				for sk: String in ["sleep", "poison", "paralyze", "silence", "confuse", "charm", "petrify", "fear"]:
					status_resists[sk] = base_status_res
			var r_tags: Variant = race_def.get("tags", [])
			if r_tags is Array:
				for rt: Variant in (r_tags as Array):
					var rt_s: String = String(rt)
					if not rt_s.is_empty() and not race_tags.has(rt_s):
						race_tags.append(rt_s)
		var cls_def: Dictionary = data_db.get_class_def(ch.class_id)
		if not cls_def.is_empty():
			attack_step_lv = maxi(1, int(cls_def.get("attack_step_lv", 5)))
			var schools: Variant = cls_def.get("spell_schools", [])
			if schools is Array and not (schools as Array).is_empty() and not is_front_row:
				weapon_range = "L"

	ac = base_ac
	base_hits = maxi(1, 1 + int((level - 1) / attack_step_lv))

	if apply_equipment and data_db != null and data_db.is_loaded():
		var eq_sys: EquipmentSystem = EquipmentSystem.new()
		var sk_eng: SkillModifierEngine = skill_engine if skill_engine != null else SkillModifierEngine.new()
		eq_sys.apply_to_combat_unit(self, data_db, sk_eng)

	if not ch.is_alive():
		hp = 0
		status_effects[DEAD_STATUS_KEY] = {"turns": 0}
	else:
		status_effects.erase(DEAD_STATUS_KEY)


static func from_monster_def(
	mon_def: Dictionary,
	uid: String,
	u_side: CombatUnit.Side,
	u_kind: CombatUnit.UnitKind,
	slot_idx: int,
	grp_idx: int = 0,
	rng: RandomNumberGenerator = null
) -> CombatUnit:
	var u: CombatUnit = CombatUnit.new()
	u.unit_id = uid
	u.side = u_side
	u.kind = u_kind
	u.slot_index = slot_idx
	u.group_index = grp_idx
	u.monster_def = mon_def.duplicate(true)
	u.is_front_row = (u_kind == UnitKind.SUMMON) or (grp_idx <= 1)
	if mon_def.has("is_front_row"):
		u.is_front_row = bool(mon_def["is_front_row"])

	var name_key: String = String(mon_def.get("name_key", ""))
	if not name_key.is_empty():
		var translated: String = TranslationServer.translate(name_key)
		u.display_name = translated if not translated.is_empty() else name_key
	else:
		u.display_name = String(mon_def.get("display_name", uid))

	var hp_range: Variant = mon_def.get("hp_range", [20, 20])
	var min_hp: int = 20
	var max_hp: int = 20
	if hp_range is Array and (hp_range as Array).size() >= 2:
		min_hp = maxi(1, int((hp_range as Array)[0]))
		max_hp = maxi(min_hp, int((hp_range as Array)[1]))
	elif mon_def.has("mhp"):
		min_hp = maxi(1, int(mon_def["mhp"]))
		max_hp = min_hp

	var rolled_hp: int = rng.randi_range(min_hp, max_hp) if rng != null else int((min_hp + max_hp) / 2)
	u.mhp = rolled_hp
	u.hp = rolled_hp
	u.ac = int(mon_def.get("ac", 10))
	u.agi = maxi(1, int(mon_def.get("agi", 8)))
	u.luc = maxi(1, int(mon_def.get("luc", 8)))
	u.level = maxi(1, int(mon_def.get("level", 1)))
	u.weapon_range = String(mon_def.get("weapon_range", "S"))

	var attacks_raw: Variant = mon_def.get("attacks", [])
	if attacks_raw is Array and not (attacks_raw as Array).is_empty() and (attacks_raw as Array)[0] is Dictionary:
		var atk0: Dictionary = (attacks_raw as Array)[0] as Dictionary
		u.base_hits = maxi(1, int(atk0.get("count", 1)))
		u.base_dmg_min = maxi(1, int(atk0.get("min_dmg", 2)))
		u.base_dmg_max = maxi(u.base_dmg_min, int(atk0.get("max_dmg", 5)))
		u.attack_element = String(atk0.get("element", "physical"))

	var elem_res: Variant = mon_def.get("element_resists", {})
	if elem_res is Dictionary:
		u.element_resists = (elem_res as Dictionary).duplicate(true)

	var sp_res_map: Variant = mon_def.get("spell_resists", {})
	if sp_res_map is Dictionary:
		u.spell_resists = (sp_res_map as Dictionary).duplicate(true)
	if mon_def.has("spell_resist"):
		u.spell_resists["all"] = float(mon_def["spell_resist"])

	var stat_res: Variant = mon_def.get("status_resists", {})
	if stat_res is Dictionary:
		u.status_resists = (stat_res as Dictionary).duplicate(true)

	var spec_res: Variant = mon_def.get("special_resists", {})
	if spec_res is Dictionary:
		u.special_resists = (spec_res as Dictionary).duplicate(true)

	var r_tags: Variant = mon_def.get("race_tags", [])
	if r_tags is Array:
		for rt: Variant in (r_tags as Array):
			u.race_tags.append(String(rt))

	var steal_raw: Variant = mon_def.get("stealable_items", [])
	if steal_raw is Array:
		for s_item: Variant in (steal_raw as Array):
			if s_item is Dictionary:
				u.stealable_items.append((s_item as Dictionary).duplicate(true))

	return u


func is_alive() -> bool:
	return (not is_unsummoned) and hp > 0 and not status_effects.has(DEAD_STATUS_KEY)


func can_act() -> bool:
	if not is_alive():
		return false
	# SLEEP(0), PARALYZE(2), PETRIFY(6), DEAD(8) 시 행동 불가
	for block_id: int in [0, 2, 6, DEAD_STATUS_KEY]:
		if status_effects.has(block_id):
			return false
	return true


func get_stat(stat_id: String) -> int:
	if source_character != null:
		return source_character.get_stat(stat_id)
	var m_stats: Variant = monster_def.get("stats", null)
	if m_stats is Dictionary and (m_stats as Dictionary).has(stat_id):
		return int((m_stats as Dictionary)[stat_id])
	match stat_id:
		"agi":
			return agi
		"luc":
			return luc
		"str":
			return base_dmg_max
		"vit":
			return maxi(1, int(mhp / 4))
		_:
			return 0


func has_status(status_key_or_id: Variant) -> bool:
	if status_key_or_id is int:
		return status_effects.has(int(status_key_or_id))
	var key_str: String = String(status_key_or_id).to_lower()
	if key_str == "any":
		for raw_k: Variant in status_effects.keys():
			if int(raw_k) != DEAD_STATUS_KEY:
				return true
		return false
	if STATUS_NAME_TO_ID.has(key_str):
		return status_effects.has(int(STATUS_NAME_TO_ID[key_str]))
	return false


func get_buff_value(buff_id: String) -> float:
	if not buffs.has(buff_id):
		return 0.0
	var b: Variant = buffs[buff_id]
	if b is Dictionary:
		return float((b as Dictionary).get("value", 0.0))
	return 0.0


func get_effective_ac() -> int:
	return ac + mod_ac_add + int(round(get_buff_value("ac")))


func get_effective_agi() -> int:
	return maxi(1, agi + int(round(get_buff_value("agi"))))


func get_effective_hits() -> int:
	return maxi(1, base_hits + mod_hits_add)


func get_effective_hit_bonus() -> int:
	return hit_bonus + mod_hit_rate_add


func get_effective_range(extra_override: String = "") -> String:
	var best: String = weapon_range.to_upper()
	if not RANGE_RANK.has(best):
		best = "S"
	for cand_raw: String in [mod_range_override, extra_override]:
		var cand: String = cand_raw.to_upper()
		if RANGE_RANK.has(cand) and int(RANGE_RANK[cand]) > int(RANGE_RANK[best]):
			best = cand
	return best


func get_effective_status_resist(status_key: String) -> float:
	var k: String = status_key.to_lower()
	return (
		float(status_resists.get(k, 0.0))
		+ float(mod_resist_add.get(k, 0.0))
		+ float(mod_resist_add.get("all", 0.0))
		+ get_buff_value("status_resist")
	)


func get_effective_special_resist(special_type: String) -> float:
	var k: String = special_type.to_lower()
	return (
		float(special_resists.get(k, 0.0))
		+ float(mod_resist_add.get(k, 0.0))
		+ float(mod_resist_add.get("all", 0.0))
	)


func get_effective_spell_resist(resist_key: String) -> float:
	var k: String = resist_key.to_lower()
	return float(spell_resists.get(k, 0.0)) + float(spell_resists.get("all", 0.0))


func reset_battle_skill_state() -> void:
	skill_battle_uses.clear()
	unlocked_commands.clear()
	mod_ac_add = 0
	mod_hits_add = 0
	mod_hit_rate_add = 0
	mod_resist_add.clear()
	mod_element_atk_add.clear()
	mod_element_def_add.clear()
	mod_race_mult_step.clear()
	mod_range_override = ""


func get_allowed_commands() -> Array[String]:
	if kind == UnitKind.SUMMON:
		# C09: 전투 한정 소환수는 아이템/도주 제외
		return ["attack", "skill", "defend"]
	return ["attack", "skill", "defend", "hide", "ambush", "disarm", "steal", "item", "flee"]


func take_damage(amount: int) -> int:
	var dmg: int = maxi(0, amount)
	hp = maxi(0, hp - dmg)
	if hp <= 0:
		if kind == UnitKind.SUMMON:
			# C09: 소환수 HP 0 도달 시 DEAD를 남기지 않고 즉시 unsummon
			is_unsummoned = true
			status_effects.clear()
		else:
			status_effects[DEAD_STATUS_KEY] = {"turns": 0}
			is_hidden = false
			if source_character != null:
				source_character.set_dead()
	else:
		if source_character != null:
			source_character.chp = hp
	return dmg


func heal(amount: int) -> int:
	if not is_alive() or amount <= 0:
		return 0
	var before: int = hp
	hp = mini(mhp, hp + amount)
	if source_character != null:
		source_character.chp = hp
	return hp - before


func sync_to_character() -> void:
	if source_character == null:
		return
	if not is_alive():
		source_character.set_dead()
	else:
		source_character.life_state = CharacterData.LifeState.ALIVE
		source_character.chp = clampi(hp, 1, maxi(1, source_character.mhp))
