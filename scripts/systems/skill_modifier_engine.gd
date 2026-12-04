class_name SkillModifierEngine
extends RefCounted

## 데이터 주도(Data-Driven) 추상 스킬 모디파이어 해석·집계·실행 엔진 (SPEC-11: S01~S07).
## - 개별 스킬의 고유명사나 하드코딩 분기 없이 skills.json의 kind / trigger_phase / conditions / cost / modifiers만 해석한다.
## - SceneTree 및 Autoload에 의존하지 않는 순수 RefCounted 클래스로 헤드리스 단위 테스트가 가능하다.

const MAX_EXTRA_ATTACKS: int = 3

const RACE_TIER_ORDER: Array[String] = ["×", "△", "-", "○", "☆", "S", "!"]
const RANGE_RANK: Dictionary = {
	"S": 0,
	"M": 1,
	"L": 2,
}

const SCALAR_OPS: Array[String] = [
	"ac_add",
	"hits_add",
	"hit_rate_add",
	"phys_dmg_mult_pct",
	"spell_dmg_mult_pct",
	"dmg_taken_mult_pct",
	"extra_attack_chance",
	"counter_attack_chance",
	"turn_hp_regen",
]

const PCT_STACK_OPS: Array[String] = [
	"phys_dmg_mult_pct",
	"spell_dmg_mult_pct",
	"dmg_taken_mult_pct",
]

const DEFAULT_STACK_MODES: Dictionary = {
	"ac_add": "add",
	"hits_add": "add",
	"hit_rate_add": "add",
	"resist_add": "add",
	"element_atk_add": "add",
	"element_def_add": "add",
	"race_mult_step": "add",
	"phys_dmg_mult_pct": "add",
	"spell_dmg_mult_pct": "add",
	"dmg_taken_mult_pct": "add",
	"extra_attack_chance": "add",
	"counter_attack_chance": "max",
	"barrier_stack_grant": "add",
	"status_inflict_add": "add",
	"range_override": "override",
	"unlock_command": "override",
	"turn_hp_regen": "add",
	"allow_dual_wield": "override",
	"ignore_curse_penalty": "override",
}

var _growth_system: GrowthSystem = GrowthSystem.new()


## 유닛이 현재 레벨/종족/직업 기준으로 보유한 스킬 ID 수집 (종족 passive + 직업 base + 해금 mastery + 몬스터 skill_ids).
func collect_unit_skills(unit: CombatUnit, data_db: DataDB) -> Array[String]:
	var collected: Array[String] = []
	if unit == null or data_db == null or not data_db.is_loaded():
		return collected

	var lv: int = maxi(1, unit.level)
	if unit.source_character != null:
		var ch: CharacterData = unit.source_character
		lv = maxi(1, ch.level)

		var race_def: Dictionary = data_db.get_race(ch.race_id)
		if not race_def.is_empty():
			var race_passives: Variant = race_def.get("passive_skill_ids", [])
			if race_passives is Array:
				for raw_id: Variant in (race_passives as Array):
					_try_append_unlocked_skill(collected, String(raw_id), lv, 1, data_db)

		var cls_def: Dictionary = data_db.get_class_def(ch.class_id)
		if not cls_def.is_empty():
			var base_skills: Variant = cls_def.get("base_skill_ids", [])
			if base_skills is Array:
				for raw_id: Variant in (base_skills as Array):
					_try_append_unlocked_skill(collected, String(raw_id), lv, 1, data_db)

			var mastery_unlock_lv: int = maxi(1, int(cls_def.get("mastery_unlock_lv", 10)))
			var mastery_skills: Variant = cls_def.get("mastery_skill_ids", [])
			if mastery_skills is Array:
				for raw_id: Variant in (mastery_skills as Array):
					_try_append_unlocked_skill(collected, String(raw_id), lv, mastery_unlock_lv, data_db)

		# SPEC-13 I03: 장착 장비의 부여 스킬(granted_skill_ids) 수집
		for inst_raw: Variant in ch.equipped_items.values():
			if inst_raw is Dictionary:
				var eq_item_id: String = String((inst_raw as Dictionary).get("item_id", ""))
				if not eq_item_id.is_empty() and data_db.has_item(eq_item_id):
					var eq_def: Dictionary = data_db.get_item(eq_item_id)
					var g_skills: Variant = eq_def.get("granted_skill_ids", [])
					if g_skills is Array:
						for raw_gsk: Variant in (g_skills as Array):
							_try_append_unlocked_skill(collected, String(raw_gsk), lv, 1, data_db)
	elif not unit.monster_def.is_empty():
		var mon_skills: Variant = unit.monster_def.get("skill_ids", [])
		if mon_skills is Array:
			for raw_id: Variant in (mon_skills as Array):
				_try_append_unlocked_skill(collected, String(raw_id), lv, 1, data_db)

	return collected


## 유닛의 skill_ids를 마스터 DB 기준으로 동기화한다.
func sync_unit_skills(unit: CombatUnit, data_db: DataDB) -> Array[String]:
	var ids: Array[String] = collect_unit_skills(unit, data_db)
	if unit != null:
		unit.skill_ids = ids
	return ids


## 유닛이 보유한 ACTIVE 스킬 정의 목록 반환.
func get_unit_active_skills(unit: CombatUnit, data_db: DataDB) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if unit == null or data_db == null or not data_db.is_loaded():
		return result
	for sk_id: String in unit.skill_ids:
		var sk_def: Dictionary = data_db.get_skill(sk_id)
		if sk_def.is_empty():
			continue
		if String(sk_def.get("kind", "")) == "ACTIVE":
			result.append(sk_def)
	return result


## S06: conditions 배열 전체 AND 평가 (빈 배열이면 true).
func evaluate_conditions(conditions: Array, unit: CombatUnit, context: Dictionary = {}) -> bool:
	if conditions.is_empty():
		return true
	for raw_cond: Variant in conditions:
		if not (raw_cond is Dictionary):
			return false
		if not evaluate_single_condition(raw_cond as Dictionary, unit, context):
			return false
	return true


func evaluate_single_condition(cond: Dictionary, unit: CombatUnit, context: Dictionary = {}) -> bool:
	if unit == null:
		return false
	var cond_type: String = String(cond.get("type", ""))
	var params: Dictionary = cond.get("params", {}) as Dictionary if cond.get("params", null) is Dictionary else {}

	match cond_type:
		"is_innocent":
			return unit.source_character != null and unit.source_character.is_innocent()
		"has_tag":
			var tag: String = String(params.get("tag", cond.get("tag", "")))
			if tag.is_empty():
				return false
			if unit.race_tags.has(tag):
				return true
			if unit.source_character != null and unit.source_character.tags.has(tag):
				return true
			var db: DataDB = context.get("data_db", null) as DataDB
			if db != null and db.is_loaded() and unit.source_character != null:
				var rdef: Dictionary = db.get_race(unit.source_character.race_id)
				var rtags: Variant = rdef.get("tags", [])
				if rtags is Array and (rtags as Array).has(tag):
					return true
			return false
		"is_front_row":
			return unit.is_front_row == true
		"is_back_row":
			return unit.is_front_row == false
		"hp_below_pct":
			var threshold_pct: float = float(params.get("pct", cond.get("pct", 100.0)))
			var cur_pct: float = float(unit.hp) / float(maxi(1, unit.mhp)) * 100.0
			return cur_pct <= threshold_pct
		"is_hidden":
			return unit.is_hidden == true
		"target_has_status":
			var target: CombatUnit = context.get("target", null) as CombatUnit
			if target == null:
				return false
			var st_val: Variant = params.get("status_id", cond.get("status_id", "any"))
			return target.has_status(st_val)
		"equip_tag":
			var eq_tag: String = String(params.get("tag", cond.get("tag", "")))
			if eq_tag.is_empty():
				return false
			# SPEC-13: CombatUnit 합산 equipped_tags 우선 확인
			if unit.equipped_tags.has(eq_tag):
				return true
			if unit.source_character == null:
				return false
			# 장착 독립 인스턴스(equipped_items) -> DataDB 마스터 태그 확인
			var db_eq: DataDB = context.get("data_db", null) as DataDB
			if db_eq != null and db_eq.is_loaded():
				for inst_raw: Variant in unit.source_character.equipped_items.values():
					if inst_raw is Dictionary:
						var eq_item_id: String = String((inst_raw as Dictionary).get("item_id", ""))
						if not eq_item_id.is_empty() and db_eq.has_item(eq_item_id):
							var eq_tags_raw: Variant = db_eq.get_item(eq_item_id).get("tags", [])
							if eq_tags_raw is Array and (eq_tags_raw as Array).has(eq_tag):
								return true
			# 레거시 딕셔너리 태그 주입 호환 (SPEC-11 테스트 유지)
			for slot_val: Variant in unit.source_character.equipped_slots.values():
				if slot_val is Dictionary:
					var s_tags: Variant = (slot_val as Dictionary).get("tags", [])
					if s_tags is Array and (s_tags as Array).has(eq_tag):
						return true
			return false
		_:
			return false


## S04: 스케일링 formula 4종(flat / linear_lv / sqrt_lv / stat_ratio) + optional cap 계산.
func eval_formula(mod: Dictionary, unit: CombatUnit) -> float:
	var formula: String = String(mod.get("formula", "flat"))
	var coeff: float = float(mod.get("coeff", 0.0))
	var lv_offset: int = int(mod.get("lv_offset", 0))
	var stat_id: String = String(mod.get("stat_id", ""))
	var cap: Variant = mod.get("cap", null)
	var lv: int = unit.level if unit != null else 1

	var value: float = 0.0
	match formula:
		"flat":
			value = coeff
		"linear_lv":
			value = float(maxi(0, lv - lv_offset)) * coeff
		"sqrt_lv":
			# GrowthSystem.calc_mastery_bonus() 재사용
			if cap != null and coeff < 0.0 and float(cap) < 0.0:
				var raw_neg: float = _growth_system.calc_mastery_bonus(lv, lv_offset, coeff, null)
				return maxf(raw_neg, float(cap))
			return _growth_system.calc_mastery_bonus(lv, lv_offset, coeff, cap)
		"stat_ratio":
			var stat_val: int = unit.get_stat(stat_id) if unit != null else 0
			value = float(stat_val) * coeff
		_:
			value = coeff

	if cap != null:
		var cap_f: float = float(cap)
		if value < 0.0 and cap_f < 0.0:
			value = maxf(value, cap_f)
		else:
			value = minf(value, cap_f)
	return value


## S05: stack_mode 4종(add / mult / max / override) 집계.
func combine_numeric_modifiers(entries: Array[Dictionary], is_pct_op: bool = false) -> float:
	var acc: float = 0.0
	var initialized: bool = false

	for entry: Dictionary in entries:
		var mode: String = String(entry.get("stack_mode", "add"))
		var v: float = float(entry.get("value", 0.0))
		match mode:
			"add":
				acc += v
				initialized = true
			"mult":
				if is_pct_op:
					acc = ((1.0 + acc / 100.0) * (1.0 + v / 100.0) - 1.0) * 100.0
				else:
					acc = (acc * (1.0 + v / 100.0)) if initialized else v
				initialized = true
			"max":
				acc = maxf(acc, v) if initialized else v
				initialized = true
			"override":
				acc = v
				initialized = true
			_:
				acc += v
				initialized = true

	return acc


## S02/S03/S05: 특정 trigger_phase에 해당하는 유닛 패시브·반응형 스킬(+추가 액티브 스킬)을 일괄 평가·집계한다.
func evaluate_phase(
	unit: CombatUnit,
	phase: String,
	data_db: DataDB,
	context: Dictionary = {},
	extra_skill_defs: Array[Dictionary] = [],
	include_kinds: Array[String] = []
) -> Dictionary:
	var result: Dictionary = _create_empty_eval_result(phase)
	if unit == null:
		return result

	var allowed_kinds: Array[String] = include_kinds
	if allowed_kinds.is_empty():
		allowed_kinds = ["PASSIVE", "REACTION"]

	var eval_ctx: Dictionary = context.duplicate(false)
	if not eval_ctx.has("data_db") and data_db != null:
		eval_ctx["data_db"] = data_db
	eval_ctx["phase"] = phase

	var matched_defs: Array[Dictionary] = []
	if data_db != null and data_db.is_loaded():
		for sk_id: String in unit.skill_ids:
			var sk_def: Dictionary = data_db.get_skill(sk_id)
			if sk_def.is_empty():
				continue
			if not allowed_kinds.has(String(sk_def.get("kind", ""))):
				continue
			if String(sk_def.get("trigger_phase", "")) != phase:
				continue
			if unit.level < int(sk_def.get("unlock_lv", 1)):
				continue
			matched_defs.append(sk_def)

	for extra_def: Dictionary in extra_skill_defs:
		if not extra_def.is_empty():
			matched_defs.append(extra_def)

	_aggregate_skill_defs_into(matched_defs, unit, eval_ctx, result)
	return result


## 단일 스킬 정의(주로 ACTIVE 스킬 실행 시)의 modifiers를 조건 평가 후 집계 반환한다.
func evaluate_skill_modifiers(unit: CombatUnit, skill_def: Dictionary, context: Dictionary = {}) -> Dictionary:
	var phase: String = String(skill_def.get("trigger_phase", "on_damage_calc"))
	var result: Dictionary = _create_empty_eval_result(phase)
	if unit == null or skill_def.is_empty():
		return result
	_aggregate_skill_defs_into([skill_def], unit, context, result)
	return result


## S03/S02: on_stat_calc 및 on_command_select 기반 unlock_command 해금 목록 수집.
func get_unlocked_commands(unit: CombatUnit, data_db: DataDB, context: Dictionary = {}) -> Array[String]:
	var unlocked: Array[String] = []
	if unit == null or data_db == null or not data_db.is_loaded():
		return unlocked
	for phase_name: String in ["on_stat_calc", "on_command_select"]:
		var eval_res: Dictionary = evaluate_phase(unit, phase_name, data_db, context)
		var cmds: Variant = eval_res.get("unlock_commands", [])
		if cmds is Array:
			for raw_cmd: Variant in (cmds as Array):
				var cmd_s: String = String(raw_cmd)
				if not cmd_s.is_empty() and not unlocked.has(cmd_s):
					unlocked.append(cmd_s)
	return unlocked


## SPEC-13: on_stat_calc / on_command_select 페이즈에서 불리언 기능 플래그(allow_dual_wield, ignore_curse_penalty) 보유 여부 확인.
func has_modifier_flag(unit: CombatUnit, flag_op: String, data_db: DataDB, context: Dictionary = {}) -> bool:
	if unit == null or flag_op.is_empty() or data_db == null or not data_db.is_loaded():
		return false
	for phase_name: String in ["on_stat_calc", "on_command_select"]:
		var eval_res: Dictionary = evaluate_phase(unit, phase_name, data_db, context)
		var flags: Dictionary = eval_res.get("flags", {}) as Dictionary
		if bool(flags.get(flag_op, false)):
			return true
	return false


## S07: 액티브 스킬 비용 수치 계산.
func get_cost_amount(unit: CombatUnit, skill_def: Dictionary) -> int:
	var cost: Dictionary = skill_def.get("cost", {"type": "none", "value": 0}) as Dictionary if skill_def.get("cost", null) is Dictionary else {}
	var cost_type: String = String(cost.get("type", "none"))
	var val: float = float(cost.get("value", 0))
	match cost_type:
		"hp_flat":
			return maxi(0, int(val))
		"hp_pct":
			if unit == null:
				return 0
			return maxi(1, int(ceil(float(unit.mhp) * val / 100.0))) if val > 0.0 else 0
		"level_drain", "uses_per_battle", "spell_slot":
			return maxi(0, int(val))
		_:
			return 0


## S07: uses_per_battle 잔여 횟수 조회 (해당 비용이 아니면 -1).
func get_remaining_uses(unit: CombatUnit, skill_def: Dictionary) -> int:
	if unit == null or skill_def.is_empty():
		return -1
	var cost: Dictionary = skill_def.get("cost", {}) as Dictionary if skill_def.get("cost", null) is Dictionary else {}
	if String(cost.get("type", "none")) != "uses_per_battle":
		return -1
	var max_uses: int = maxi(0, int(cost.get("value", 0)))
	var sk_id: String = String(skill_def.get("id", ""))
	var used: int = int(unit.skill_battle_uses.get(sk_id, 0))
	return maxi(0, max_uses - used)


## S07: 액티브 스킬 비용 지불 가능 여부 검증.
func can_pay_cost(unit: CombatUnit, skill_def: Dictionary) -> bool:
	if unit == null or not unit.is_alive() or skill_def.is_empty():
		return false
	var cost: Dictionary = skill_def.get("cost", {"type": "none", "value": 0}) as Dictionary if skill_def.get("cost", null) is Dictionary else {}
	var cost_type: String = String(cost.get("type", "none"))
	var val: float = float(cost.get("value", 0))

	match cost_type:
		"none":
			return true
		"hp_flat":
			# 자결 방지: 최소 1 HP 잔류 필요
			return unit.hp > maxi(0, int(val))
		"hp_pct":
			var amt: int = get_cost_amount(unit, skill_def)
			return unit.hp > amt
		"level_drain":
			var drain_lv: int = maxi(1, int(val))
			return unit.source_character != null and unit.source_character.level > drain_lv
		"uses_per_battle":
			var max_uses: int = maxi(0, int(val))
			var sk_id: String = String(skill_def.get("id", ""))
			var used: int = int(unit.skill_battle_uses.get(sk_id, 0))
			return used < max_uses
		"spell_slot":
			if unit.source_character == null:
				return false
			var params: Dictionary = cost.get("params", {}) as Dictionary if cost.get("params", null) is Dictionary else {}
			var school: String = String(params.get("school", cost.get("school", "")))
			var tier: int = int(params.get("tier", cost.get("tier", 1)))
			if school.is_empty():
				return false
			var slot: Dictionary = unit.source_character.get_spell_slot(school, tier)
			var needed: int = maxi(1, int(val) if int(val) > 0 else 1)
			return int(slot.get("current", 0)) >= needed
		_:
			return false


## S07: 액티브 스킬 비용 차감 실행.
func pay_cost(unit: CombatUnit, skill_def: Dictionary, data_db: DataDB = null) -> bool:
	if not can_pay_cost(unit, skill_def):
		return false
	var cost: Dictionary = skill_def.get("cost", {"type": "none", "value": 0}) as Dictionary if skill_def.get("cost", null) is Dictionary else {}
	var cost_type: String = String(cost.get("type", "none"))
	var val: float = float(cost.get("value", 0))

	match cost_type:
		"none":
			return true
		"hp_flat":
			var amt_flat: int = maxi(0, int(val))
			unit.hp = maxi(1, unit.hp - amt_flat)
			if unit.source_character != null:
				unit.source_character.chp = unit.hp
			return true
		"hp_pct":
			var amt_pct: int = get_cost_amount(unit, skill_def)
			unit.hp = maxi(1, unit.hp - amt_pct)
			if unit.source_character != null:
				unit.source_character.chp = unit.hp
			return true
		"level_drain":
			var drain_lv: int = maxi(1, int(val))
			_growth_system.apply_level_drain(unit.source_character, drain_lv, data_db)
			unit.level = unit.source_character.level
			return true
		"uses_per_battle":
			var sk_id: String = String(skill_def.get("id", ""))
			var used: int = int(unit.skill_battle_uses.get(sk_id, 0))
			unit.skill_battle_uses[sk_id] = used + 1
			return true
		"spell_slot":
			var params: Dictionary = cost.get("params", {}) as Dictionary if cost.get("params", null) is Dictionary else {}
			var school: String = String(params.get("school", cost.get("school", "")))
			var tier: int = int(params.get("tier", cost.get("tier", 1)))
			var forgets: bool = bool(params.get("forgets_on_use", false))
			return unit.source_character.consume_spell_slot(school, tier, forgets)
		_:
			return false


## 종족 배가 등급(×/△/-/○/☆/S/!)을 steps만큼 상향/하향 이동한다.
static func step_race_tier(base_tier: String, steps: int) -> String:
	var idx: int = RACE_TIER_ORDER.find(base_tier)
	if idx < 0:
		idx = 2 # "-" 기본 1.0배
	var next_idx: int = clampi(idx + steps, 0, RACE_TIER_ORDER.size() - 1)
	return RACE_TIER_ORDER[next_idx]


## 사거리 상향 비교 ("S" < "M" < "L").
static func pick_higher_range(range_a: String, range_b: String) -> String:
	var a_up: String = range_a.to_upper()
	var b_up: String = range_b.to_upper()
	if not RANGE_RANK.has(b_up):
		return a_up
	if not RANGE_RANK.has(a_up):
		return b_up
	return b_up if int(RANGE_RANK[b_up]) > int(RANGE_RANK[a_up]) else a_up


## priority_tier 문자열을 CombatEngine.PriorityTier 정수로 변환.
static func priority_tier_from_string(tier_str: String) -> int:
	match tier_str.to_upper():
		"QUICK":
			return 0
		"BARRIER":
			return 1
		"SLOW":
			return 3
		_:
			return 2


func _try_append_unlocked_skill(
	target_list: Array[String],
	skill_id: String,
	unit_lv: int,
	min_required_lv: int,
	data_db: DataDB
) -> void:
	if skill_id.is_empty() or target_list.has(skill_id):
		return
	var sk_def: Dictionary = data_db.get_skill(skill_id)
	if sk_def.is_empty():
		return
	var req_lv: int = maxi(min_required_lv, int(sk_def.get("unlock_lv", 1)))
	if unit_lv >= req_lv:
		target_list.append(skill_id)


func _create_empty_eval_result(phase: String) -> Dictionary:
	var applied: Array[String] = []
	var unlocks: Array[String] = []
	return {
		"phase": phase,
		"applied_skill_ids": applied,
		"scalars": {},
		"resist_add": {},
		"element_atk_add": {},
		"element_def_add": {},
		"race_mult_step": {},
		"barrier_stack_grant": {},
		"status_inflict_add": {},
		"range_override": "",
		"unlock_commands": unlocks,
		"flags": {},
	}


func _aggregate_skill_defs_into(
	skill_defs: Array[Dictionary],
	unit: CombatUnit,
	context: Dictionary,
	result: Dictionary
) -> void:
	var applied_ids: Array[String] = result["applied_skill_ids"] as Array[String]
	var scalar_buckets: Dictionary = {} # op -> Array[Dictionary]
	var keyed_buckets: Dictionary = {
		"resist_add": {},
		"element_atk_add": {},
		"element_def_add": {},
		"race_mult_step": {},
		"barrier_stack_grant": {},
		"status_inflict_add": {},
	}
	var range_best: String = String(result.get("range_override", ""))
	var unlocked_cmds: Array[String] = result["unlock_commands"] as Array[String]

	for sk_def: Dictionary in skill_defs:
		var conds_raw: Variant = sk_def.get("conditions", [])
		var conds: Array = conds_raw as Array if conds_raw is Array else []
		if not evaluate_conditions(conds, unit, context):
			continue

		var sk_id: String = String(sk_def.get("id", ""))
		if not sk_id.is_empty() and not applied_ids.has(sk_id):
			applied_ids.append(sk_id)

		var mods_raw: Variant = sk_def.get("modifiers", [])
		if not (mods_raw is Array):
			continue

		for raw_mod: Variant in (mods_raw as Array):
			if not (raw_mod is Dictionary):
				continue
			var mod: Dictionary = raw_mod as Dictionary
			var op: String = String(mod.get("op", ""))
			if op.is_empty():
				continue
			var mode: String = String(mod.get("stack_mode", DEFAULT_STACK_MODES.get(op, "add")))
			var params: Dictionary = mod.get("params", {}) as Dictionary if mod.get("params", null) is Dictionary else {}
			var val: float = eval_formula(mod, unit)

			if SCALAR_OPS.has(op):
				if not scalar_buckets.has(op):
					var arr: Array[Dictionary] = []
					scalar_buckets[op] = arr
				(scalar_buckets[op] as Array[Dictionary]).append({
					"value": val,
					"stack_mode": mode,
				})
			elif op == "resist_add":
				var st_key: String = String(params.get("status_id", "all")).to_lower()
				_push_keyed_bucket(keyed_buckets["resist_add"] as Dictionary, st_key, val, mode)
			elif op == "element_atk_add":
				var elem_a: String = String(params.get("element_id", "physical")).to_lower()
				_push_keyed_bucket(keyed_buckets["element_atk_add"] as Dictionary, elem_a, val, mode)
			elif op == "element_def_add":
				var elem_d: String = String(params.get("element_id", "physical")).to_lower()
				_push_keyed_bucket(keyed_buckets["element_def_add"] as Dictionary, elem_d, val, mode)
			elif op == "race_mult_step":
				var r_tag: String = String(params.get("race_tag", "all")).to_lower()
				_push_keyed_bucket(keyed_buckets["race_mult_step"] as Dictionary, r_tag, val, mode)
			elif op == "barrier_stack_grant":
				var b_type: String = String(params.get("barrier_type", "drain")).to_lower()
				_push_keyed_bucket(keyed_buckets["barrier_stack_grant"] as Dictionary, b_type, val, mode)
			elif op == "status_inflict_add":
				var eff_id: String = String(params.get("effect_id", "")).to_lower()
				if not eff_id.is_empty():
					_push_keyed_bucket(keyed_buckets["status_inflict_add"] as Dictionary, eff_id, val, mode)
			elif op == "range_override":
				var r_str: String = String(params.get("range", "")).to_upper()
				if RANGE_RANK.has(r_str):
					range_best = pick_higher_range(range_best, r_str)
			elif op == "unlock_command":
				var cmd_name: String = String(params.get("command", "")).to_lower()
				if not cmd_name.is_empty() and not unlocked_cmds.has(cmd_name):
					unlocked_cmds.append(cmd_name)
			elif op in ["allow_dual_wield", "ignore_curse_penalty"]:
				if val > 0.0:
					(result["flags"] as Dictionary)[op] = true

	var scalars_out: Dictionary = result["scalars"] as Dictionary
	for op_key: Variant in scalar_buckets.keys():
		var op_s: String = String(op_key)
		var entries: Array[Dictionary] = scalar_buckets[op_s] as Array[Dictionary]
		scalars_out[op_s] = combine_numeric_modifiers(entries, PCT_STACK_OPS.has(op_s))

	for dict_op: String in ["resist_add", "element_atk_add", "element_def_add", "status_inflict_add"]:
		var out_map: Dictionary = result[dict_op] as Dictionary
		var sub_buckets: Dictionary = keyed_buckets[dict_op] as Dictionary
		for sub_k: Variant in sub_buckets.keys():
			var sk_s: String = String(sub_k)
			out_map[sk_s] = combine_numeric_modifiers(sub_buckets[sk_s] as Array[Dictionary], false)

	for int_op: String in ["race_mult_step", "barrier_stack_grant"]:
		var out_int_map: Dictionary = result[int_op] as Dictionary
		var sub_int_buckets: Dictionary = keyed_buckets[int_op] as Dictionary
		for sub_k: Variant in sub_int_buckets.keys():
			var sk_s: String = String(sub_k)
			out_int_map[sk_s] = int(round(combine_numeric_modifiers(sub_int_buckets[sk_s] as Array[Dictionary], false)))

	result["range_override"] = range_best


func _push_keyed_bucket(bucket_map: Dictionary, key: String, value: float, stack_mode: String) -> void:
	if not bucket_map.has(key):
		var arr: Array[Dictionary] = []
		bucket_map[key] = arr
	(bucket_map[key] as Array[Dictionary]).append({
		"value": value,
		"stack_mode": stack_mode,
	})
