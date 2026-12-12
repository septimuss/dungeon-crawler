class_name SpellSystem
extends RefCounted

## 세계관 비의존 데이터 주도 마법 시스템 (SPEC-12: M01~M06, 순수 RefCounted).
## - spell_schools.json / spells.json 마스터 테이블 기반 계통·주문 해석 (코드 Enum 고정 금지)
## - M02: 레벨업 시 직업별 습득 곡선에 따른 주문 자동 습득 및 슬롯 성장(상한 9, 주스탯 보정)
## - M03: 전직 시 learned_spells 전부 유지 + 타 계통 슬롯 압축 min(old_max, 3, learned_count_in_school_tier)
## - M04~M06: 9종 핵심 효과 카테고리 시전, 위력·저항 공식(100% 무효 / >100% 흡수), forgets_on_use 영구 슬롯 -1

const INHERITED_MAX_SLOT_CAP: int = 3


## M02: 레벨업(및 초기 생성) 시 직업 spell_schools / spell_growth 기반 주문 자동 습득 및 슬롯 성장.
func apply_level_up_spells(character: CharacterData, data_db: DataDB) -> Dictionary:
	var newly_learned: Array[String] = []
	var updated_schools: Array[String] = []
	if character == null or data_db == null or not data_db.is_loaded():
		return {"newly_learned": newly_learned, "updated_schools": updated_schools}

	var cls_def: Dictionary = data_db.get_class_def(character.class_id)
	if cls_def.is_empty():
		return {"newly_learned": newly_learned, "updated_schools": updated_schools}

	var schools_raw: Variant = cls_def.get("spell_schools", [])
	if not (schools_raw is Array) or (schools_raw as Array).is_empty():
		return {"newly_learned": newly_learned, "updated_schools": updated_schools}

	var growth_map: Dictionary = cls_def.get("spell_growth", {}) as Dictionary if cls_def.get("spell_growth", null) is Dictionary else {}
	var lv: int = maxi(1, character.level)

	for raw_school: Variant in (schools_raw as Array):
		var school_id: String = String(raw_school)
		if school_id.is_empty():
			continue
		var school_def: Dictionary = data_db.get_spell_school(school_id)
		var primary_stat: String = String(school_def.get("primary_stat", "int")) if not school_def.is_empty() else "int"

		var cfg: Dictionary = growth_map.get(school_id, {}) as Dictionary if growth_map.get(school_id, null) is Dictionary else {}
		var unlock_step: int = maxi(1, int(cfg.get("unlock_lv_step", 2)))
		var slots_per_lv: int = maxi(1, int(cfg.get("slots_per_level", 1)))
		var start_lv: int = maxi(1, int(cfg.get("start_lv", 1)))
		if lv < start_lv:
			continue

		var max_tier: int = clampi(
			1 + int((lv - start_lv) / unlock_step),
			1,
			CharacterData.MAX_SPELL_TIER
		)
		var stat_val: int = character.get_stat(primary_stat)
		var stat_bonus: int = maxi(0, int((stat_val - 10) / 3))

		for tier: int in range(1, max_tier + 1):
			# 해당 계통·티어 주문 자동 습득
			var tier_spells: Array[Dictionary] = data_db.get_spells_by_school_tier(school_id, tier)
			for sp: Dictionary in tier_spells:
				var sp_id: String = String(sp.get("id", ""))
				if character.learn_spell(sp_id):
					newly_learned.append(sp_id)

			# 티어 슬롯 최대치 성장 (상한 9 클램프, 단조 증가, current = max 동기화)
			var tier_unlock_lv: int = start_lv + (tier - 1) * unlock_step
			var lv_above: int = maxi(0, lv - tier_unlock_lv)
			var desired_max: int = clampi(
				2 + lv_above * slots_per_lv + stat_bonus,
				1,
				CharacterData.MAX_SPELL_SLOTS_PER_TIER
			)
			var old_slot: Dictionary = character.get_spell_slot(school_id, tier)
			var new_max: int = clampi(
				maxi(int(old_slot.get("max", 0)), desired_max),
				0,
				CharacterData.MAX_SPELL_SLOTS_PER_TIER
			)
			character.set_spell_slot(school_id, tier, new_max, new_max)

		if not updated_schools.has(school_id):
			updated_schools.append(school_id)

	return {
		"newly_learned": newly_learned,
		"updated_schools": updated_schools,
	}


## M03: 전직 시 습득 주문 전부 유지 + 타 계통 슬롯 압축: min(old_max, 3, 해당 단계 습득 주문 수).
func apply_class_change_inheritance(
	character: CharacterData,
	new_class_id: String,
	data_db: DataDB
) -> Dictionary:
	var compressed: Dictionary = {}
	if character == null or data_db == null or not data_db.is_loaded():
		return compressed

	var new_cls_def: Dictionary = data_db.get_class_def(new_class_id)
	var new_schools: Array[String] = []
	var raw_schools: Variant = new_cls_def.get("spell_schools", [])
	if raw_schools is Array:
		for raw_s: Variant in (raw_schools as Array):
			new_schools.append(String(raw_s))

	# 기존 보유 계통 중 신규 직업에 포함되지 않은 타 계통만 압축
	var existing_schools: Array = character.spell_slots.keys()
	for raw_sc: Variant in existing_schools:
		var school_id: String = String(raw_sc)
		if new_schools.has(school_id):
			continue

		var school_summary: Dictionary = {}
		for tier: int in range(1, CharacterData.MAX_SPELL_TIER + 1):
			var old_slot: Dictionary = character.get_spell_slot(school_id, tier)
			var old_max: int = int(old_slot.get("max", 0))
			var old_cur: int = int(old_slot.get("current", 0))
			if old_max <= 0 and old_cur <= 0:
				continue
			var learned_cnt: int = count_learned_spells_in_school_tier(character, school_id, tier, data_db)
			var new_max: int = mini(old_max, mini(INHERITED_MAX_SLOT_CAP, learned_cnt))
			var new_cur: int = mini(old_cur, new_max)
			character.set_spell_slot(school_id, tier, new_max, new_cur)
			school_summary[tier] = {"old_max": old_max, "new_max": new_max, "new_current": new_cur, "learned_count": learned_cnt}
		if not school_summary.is_empty():
			compressed[school_id] = school_summary

	# 신규 직업의 자체 주문 계통이 있다면 Lv 1 기준 초기 습득/슬롯 동기화
	if not new_schools.is_empty():
		apply_level_up_spells(character, data_db)

	return compressed


func count_learned_spells_in_school_tier(
	character: CharacterData,
	school_id: String,
	tier: int,
	data_db: DataDB
) -> int:
	if character == null or data_db == null or not data_db.is_loaded():
		return 0
	var count: int = 0
	for sp_id: String in character.learned_spells:
		var sp_def: Dictionary = data_db.get_spell(sp_id)
		if sp_def.is_empty():
			continue
		if String(sp_def.get("school_id", "")) == school_id and int(sp_def.get("tier", 0)) == tier:
			count += 1
	return count


## M06: 전투 주문 위력 공식 (base_power + 주스탯*stat_scale + 레벨*lv_scale + spell_dmg_mult_pct).
func calc_spell_power(
	caster: CombatUnit,
	spell_def: Dictionary,
	data_db: DataDB,
	skill_engine: SkillModifierEngine = null,
	target: CombatUnit = null
) -> float:
	if spell_def.is_empty():
		return 0.0
	var school_id: String = String(spell_def.get("school_id", ""))
	var primary_stat: String = "int"
	if data_db != null and data_db.is_loaded() and not school_id.is_empty():
		var school_def: Dictionary = data_db.get_spell_school(school_id)
		if not school_def.is_empty():
			primary_stat = String(school_def.get("primary_stat", "int"))

	var base_power: float = float(spell_def.get("base_power", 0.0))
	var stat_scale: float = float(spell_def.get("stat_scale", 0.0))
	var lv_scale: float = float(spell_def.get("lv_scale", 0.0))
	var stat_val: int = caster.get_stat(primary_stat) if caster != null else 0
	var lv_val: int = caster.level if caster != null else 1

	var raw: float = base_power + float(stat_val) * stat_scale + float(lv_val) * lv_scale
	if skill_engine != null and caster != null:
		var eval_res: Dictionary = skill_engine.evaluate_phase(
			caster,
			"on_damage_calc",
			data_db,
			{"target": target, "data_db": data_db}
		)
		var scalars: Dictionary = eval_res.get("scalars", {}) as Dictionary
		var mult_pct: float = float(scalars.get("spell_dmg_mult_pct", 0.0))
		raw *= maxf(0.0, 1.0 + mult_pct / 100.0)
	return maxf(0.0, raw)


## 캠프(비전투) 주문 회복량 계산 (CharacterData 직접 기반).
func calc_camp_spell_power(character: CharacterData, spell_def: Dictionary, data_db: DataDB) -> int:
	if character == null or spell_def.is_empty():
		return 0
	var school_id: String = String(spell_def.get("school_id", ""))
	var primary_stat: String = "pie"
	if data_db != null and data_db.is_loaded() and not school_id.is_empty():
		var school_def: Dictionary = data_db.get_spell_school(school_id)
		if not school_def.is_empty():
			primary_stat = String(school_def.get("primary_stat", "pie"))

	var base_power: float = float(spell_def.get("base_power", 0.0))
	var stat_scale: float = float(spell_def.get("stat_scale", 0.0))
	var lv_scale: float = float(spell_def.get("lv_scale", 0.0))
	var raw: float = base_power + float(character.get_stat(primary_stat)) * stat_scale + float(character.level) * lv_scale
	return maxi(1, int(round(raw)))


## 시전 가능 여부 검증 (생존, 침묵, usable_in, 습득 여부, 잔여 슬롯).
func can_cast_spell(caster: CombatUnit, spell_def: Dictionary, context: String = "combat") -> Dictionary:
	if caster == null or not caster.is_alive() or spell_def.is_empty():
		return {"ok": false, "reason": "invalid_caster"}

	var usable_raw: Variant = spell_def.get("usable_in", [])
	if not (usable_raw is Array) or not (usable_raw as Array).has(context):
		return {"ok": false, "reason": "invalid_context"}

	if context == "combat" and caster.has_status("silence"):
		return {"ok": false, "reason": "silenced"}

	var sp_id: String = String(spell_def.get("id", ""))
	var school_id: String = String(spell_def.get("school_id", ""))
	var tier: int = int(spell_def.get("tier", 1))
	if caster.source_character != null:
		if not caster.source_character.has_learned_spell(sp_id):
			return {"ok": false, "reason": "not_learned"}
		var slot: Dictionary = caster.source_character.get_spell_slot(school_id, tier)
		if int(slot.get("current", 0)) <= 0:
			return {"ok": false, "reason": "no_slot"}

	return {"ok": true, "reason": ""}


## SPEC-19: spells.json usable_in_camp 안전 해석 (필드 미기재 시 회복/치유/부활/탐색 지원 폴백).
static func is_spell_usable_in_camp(spell_def: Dictionary) -> bool:
	if spell_def.is_empty():
		return false
	if spell_def.has("usable_in_camp") and spell_def["usable_in_camp"] is bool:
		return bool(spell_def["usable_in_camp"])
	var usable_raw: Variant = spell_def.get("usable_in", [])
	if usable_raw is Array and (usable_raw as Array).has("camp"):
		return true
	var eff: String = String(spell_def.get("effect_type", ""))
	return eff in ["hp_heal", "status_cure", "revive", "warp", "teleport", "explore_support"]


## SPEC-19: spells.json usable_in_town 안전 해석 (필드 미기재 시 거점 허용 치유형 폴백).
static func is_spell_usable_in_town(spell_def: Dictionary) -> bool:
	if spell_def.is_empty():
		return false
	if spell_def.has("usable_in_town") and spell_def["usable_in_town"] is bool:
		return bool(spell_def["usable_in_town"])
	var eff: String = String(spell_def.get("effect_type", ""))
	return eff in ["hp_heal", "status_cure", "revive"]


## SPEC-19: 거점("town") / 캠프("camp") 비전투 컨텍스트 발동 가능 여부 판정.
func can_cast_in_context(caster: CharacterData, spell_def: Dictionary, context: String) -> bool:
	if caster == null or not caster.is_alive() or spell_def.is_empty():
		return false
	var ctx_low: String = context.strip_edges().to_lower()
	var ctx_allowed: bool = false
	if ctx_low == "town":
		ctx_allowed = is_spell_usable_in_town(spell_def)
	elif ctx_low == "camp":
		ctx_allowed = is_spell_usable_in_camp(spell_def)
	else:
		return false
	if not ctx_allowed:
		return false

	var sp_id: String = String(spell_def.get("id", ""))
	if sp_id.is_empty() or not caster.has_learned_spell(sp_id):
		return false

	var school_id: String = String(spell_def.get("school_id", ""))
	var tier: int = int(spell_def.get("tier", 1))
	var slot: Dictionary = caster.get_spell_slot(school_id, tier)
	return int(slot.get("current", 0)) >= 1


## SPEC-19: 거점/캠프 비전투 회복·치유·부활·탐색 지원 주문 직접 시전.
func cast_out_of_combat(
	caster: CharacterData,
	targets: Array[CharacterData],
	spell_id: String,
	data_db: DataDB,
	context: String = "camp"
) -> Dictionary:
	if data_db == null or not data_db.is_loaded():
		return {"success": false, "reason": "data_db_not_loaded", "spell_id": spell_id}
	var spell_def: Dictionary = data_db.get_spell(spell_id)
	if spell_def.is_empty():
		return {"success": false, "reason": "unknown_spell", "spell_id": spell_id}
	if not can_cast_in_context(caster, spell_def, context):
		return {"success": false, "reason": "cannot_cast_in_context", "spell_id": spell_id}

	var school_id: String = String(spell_def.get("school_id", ""))
	var tier: int = int(spell_def.get("tier", 1))
	var forgets: bool = bool(spell_def.get("forgets_on_use", false))
	var effect_type: String = String(spell_def.get("effect_type", ""))
	var params: Dictionary = spell_def.get("params", {}) as Dictionary if spell_def.get("params", null) is Dictionary else {}

	# 대상 유효성 사전 검증 (무효 대상 시 슬롯 소모 방지)
	var valid_targets: Array[CharacterData] = []
	match effect_type:
		"hp_heal", "status_cure":
			for t: CharacterData in targets:
				if t != null and t.is_alive():
					valid_targets.append(t)
			if valid_targets.is_empty():
				return {"success": false, "reason": "no_valid_target", "spell_id": spell_id}
		"revive":
			for t: CharacterData in targets:
				if t != null and not t.is_alive():
					valid_targets.append(t)
			if valid_targets.is_empty():
				return {"success": false, "reason": "no_dead_target", "spell_id": spell_id}
		_:
			for t: CharacterData in targets:
				if t != null:
					valid_targets.append(t)

	if not caster.consume_spell_slot(school_id, tier, forgets):
		return {"success": false, "reason": "no_slot", "spell_id": spell_id}

	var total_healed: int = 0
	var revived_count: int = 0
	var cured_count: int = 0
	var target_results: Array[Dictionary] = []

	match effect_type:
		"hp_heal":
			var heal_power: int = calc_camp_spell_power(caster, spell_def, data_db)
			for t: CharacterData in valid_targets:
				var healed: int = t.heal_hp(heal_power)
				total_healed += healed
				target_results.append({
					"target_id": t.id,
					"target_name": t.display_name,
					"heal": healed,
					"hp": t.chp,
					"mhp": t.mhp,
				})
		"status_cure":
			for t: CharacterData in valid_targets:
				var had_status: bool = t.has_meta("active_status")
				if had_status:
					t.remove_meta("active_status")
					cured_count += 1
				target_results.append({
					"target_id": t.id,
					"target_name": t.display_name,
					"cured": had_status,
				})
		"revive":
			var hp_pct: float = clampf(float(params.get("hp_pct", 50.0)), 1.0, 100.0)
			for t: CharacterData in valid_targets:
				var restore_hp: int = maxi(1, int(round(float(t.mhp) * hp_pct / 100.0)))
				t.revive(restore_hp)
				revived_count += 1
				total_healed += t.chp
				target_results.append({
					"target_id": t.id,
					"target_name": t.display_name,
					"revived": true,
					"hp": t.chp,
					"mhp": t.mhp,
				})
		_:
			# 탐색 지원 / 워프 등 향후 확장 비전투 효과 안전 훅
			target_results.append({
				"effect_type": effect_type,
				"hook_triggered": true,
			})

	var rem_slot: Dictionary = caster.get_spell_slot(school_id, tier)
	return {
		"success": true,
		"reason": "",
		"spell_id": spell_id,
		"school_id": school_id,
		"tier": tier,
		"effect_type": effect_type,
		"forgets_on_use": forgets,
		"total_healed": total_healed,
		"revived_count": revived_count,
		"cured_count": cured_count,
		"remaining_slots": int(rem_slot.get("current", 0)),
		"cast_sfx_id": String(spell_def.get("cast_sfx_id", "")).strip_edges(),
		"hit_sfx_id": String(spell_def.get("hit_sfx_id", "")).strip_edges(),
		"target_results": target_results,
	}


## M04~M06: 전투 주문 실행기 (9종 effect_type + forgets_on_use 영구 슬롯 -1 + 침묵/슬롯 검증).
func cast_combat_spell(
	caster: CombatUnit,
	targets: Array[CombatUnit],
	spell_id: String,
	engine: CombatEngine,
	data_db: DataDB,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if data_db == null or not data_db.is_loaded():
		return {"success": false, "reason": "data_db_not_loaded", "spell_id": spell_id}

	var spell_def: Dictionary = data_db.get_spell(spell_id)
	if spell_def.is_empty():
		return {"success": false, "reason": "unknown_spell", "spell_id": spell_id}

	var check: Dictionary = can_cast_spell(caster, spell_def, "combat")
	if not bool(check.get("ok", false)):
		return {
			"success": false,
			"reason": String(check.get("reason", "cannot_cast")),
			"actor_id": caster.unit_id if caster != null else "",
			"spell_id": spell_id,
		}

	var school_id: String = String(spell_def.get("school_id", ""))
	var tier: int = int(spell_def.get("tier", 1))
	var forgets: bool = bool(spell_def.get("forgets_on_use", false))

	# M05: 슬롯 소비 (forgets_on_use == true이면 max 영구 -1)
	if caster.source_character != null:
		var consumed: bool = caster.source_character.consume_spell_slot(school_id, tier, forgets)
		if not consumed:
			return {"success": false, "reason": "no_slot", "actor_id": caster.unit_id, "spell_id": spell_id}

	return _execute_spell_effect(caster, targets, spell_def, engine, data_db, rng)


## SPEC-13 I06: 소모품 / 장비 특수 사용(use_spell_id)용 주문 효과 실행기 (슬롯 미소비·습득 불필요).
func cast_spell_from_item(
	caster: CombatUnit,
	targets: Array[CombatUnit],
	spell_id: String,
	engine: CombatEngine,
	data_db: DataDB,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if data_db == null or not data_db.is_loaded():
		return {"success": false, "reason": "data_db_not_loaded", "spell_id": spell_id}
	if caster == null or not caster.is_alive():
		return {"success": false, "reason": "actor_cannot_act", "spell_id": spell_id}
	var spell_def: Dictionary = data_db.get_spell(spell_id)
	if spell_def.is_empty():
		return {"success": false, "reason": "unknown_spell", "spell_id": spell_id}
	return _execute_spell_effect(caster, targets, spell_def, engine, data_db, rng)


func _execute_spell_effect(
	caster: CombatUnit,
	targets: Array[CombatUnit],
	spell_def: Dictionary,
	engine: CombatEngine,
	data_db: DataDB,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var spell_id: String = String(spell_def.get("id", ""))
	var school_id: String = String(spell_def.get("school_id", ""))
	var tier: int = int(spell_def.get("tier", 1))
	var forgets: bool = bool(spell_def.get("forgets_on_use", false))
	var effect_type: String = String(spell_def.get("effect_type", ""))
	var element_id: String = String(spell_def.get("element_id", ""))
	var params: Dictionary = spell_def.get("params", {}) as Dictionary if spell_def.get("params", null) is Dictionary else {}
	var school_def: Dictionary = data_db.get_spell_school(school_id)
	var resist_key: String = String(school_def.get("resist_key", school_id))
	var primary_stat: String = String(school_def.get("primary_stat", "int"))

	var r: RandomNumberGenerator = rng if rng != null else (engine.rng if engine != null else _make_default_rng())
	var dmg_calc: DamageCalculator = engine.damage_calc if engine != null else DamageCalculator.new()
	var st_sys: StatusSystem = engine.status_sys if engine != null else StatusSystem.new()
	var sk_eng: SkillModifierEngine = engine.skill_engine if engine != null else SkillModifierEngine.new()

	var result: Dictionary = {
		"success": true,
		"actor_id": caster.unit_id,
		"action": "spell",
		"spell_id": spell_id,
		"school_id": school_id,
		"tier": tier,
		"effect_type": effect_type,
		"forgets_on_use": forgets,
		"damage": 0,
		"heal": 0,
		"absorbed": false,
		"immune": false,
		"target_results": [],
	}

	var target_results: Array[Dictionary] = []

	match effect_type:
		"element_damage":
			var total_dmg: int = 0
			for tgt: CombatUnit in targets:
				if tgt == null or not tgt.is_alive():
					continue
				var power: float = calc_spell_power(caster, spell_def, data_db, sk_eng, tgt)
				var atk_mods: Dictionary = sk_eng.evaluate_phase(caster, "on_damage_calc", data_db, {"target": tgt, "data_db": data_db})
				var def_mods: Dictionary = sk_eng.evaluate_phase(tgt, "on_damage_calc", data_db, {"target": caster, "data_db": data_db})
				var def_scalars: Dictionary = def_mods.get("scalars", {}) as Dictionary
				var dmg_taken_pct: float = float(def_scalars.get("dmg_taken_mult_pct", 0.0))

				var elem_key: String = element_id if not element_id.is_empty() else "physical"
				var atk_elem_pct: float = (
					float(caster.element_attack_pct.get(elem_key, 0.0))
					+ float(caster.mod_element_atk_add.get(elem_key, 0.0))
					+ float((atk_mods.get("element_atk_add", {}) as Dictionary).get(elem_key, 0.0))
				)
				var tgt_elem_res: float = (
					float(tgt.element_resists.get(elem_key, 0.0))
					+ float(tgt.mod_element_def_add.get(elem_key, 0.0))
					+ float((def_mods.get("element_def_add", {}) as Dictionary).get(elem_key, 0.0))
				)
				var race_tier: String = _resolve_race_tier(caster, tgt, dmg_calc, atk_mods.get("race_mult_step", {}) as Dictionary)
				var scaled_power: float = power * maxf(0.0, 1.0 + dmg_taken_pct / 100.0)
				var mult_res: Dictionary = dmg_calc.apply_element_and_race_multipliers(
					scaled_power,
					elem_key,
					atk_elem_pct,
					tgt_elem_res,
					race_tier
				)

				var dmg_val: int = int(mult_res["damage"])
				var is_absorbed: bool = bool(mult_res["absorbed"])
				var is_immune: bool = bool(mult_res["immune"])

				# 대상 계통별 주문 저항 spell_resist[school.resist_key] 반영 (100% 무효 / >100% 흡수)
				if not is_immune and not is_absorbed:
					var sp_res_pct: float = tgt.get_effective_spell_resist(resist_key)
					if is_equal_approx(sp_res_pct, 100.0):
						dmg_val = 0
						is_immune = true
					elif sp_res_pct > 100.0:
						var abs_ratio: float = (sp_res_pct - 100.0) / 100.0
						var abs_heal: int = maxi(1, int(round(float(dmg_val) * abs_ratio))) if dmg_val > 0 else 0
						dmg_val = -abs_heal
						is_absorbed = true
					elif not is_zero_approx(sp_res_pct):
						dmg_val = maxi(0, int(round(float(dmg_val) * (100.0 - sp_res_pct) / 100.0)))

				if is_absorbed and dmg_val < 0:
					tgt.heal(-dmg_val)
					result["absorbed"] = true
				elif dmg_val > 0:
					tgt.take_damage(dmg_val)
					total_dmg += dmg_val
				if is_immune:
					result["immune"] = true

				target_results.append({
					"target_id": tgt.unit_id,
					"damage": dmg_val,
					"absorbed": is_absorbed,
					"immune": is_immune,
					"target_alive": tgt.is_alive(),
				})
			result["damage"] = total_dmg

		"hp_heal":
			var total_heal: int = 0
			for tgt: CombatUnit in targets:
				if tgt == null or not tgt.is_alive():
					continue
				var heal_power: int = maxi(1, int(round(calc_spell_power(caster, spell_def, data_db, sk_eng, tgt))))
				var healed: int = tgt.heal(heal_power)
				total_heal += healed
				target_results.append({
					"target_id": tgt.unit_id,
					"heal": healed,
				})
			result["heal"] = total_heal

		"status_inflict":
			var st_key: String = String(params.get("status_id", "sleep")).to_lower()
			var st_id: int = StatusSystem.get_status_id_from_key(st_key)
			var base_ch: float = float(params.get("base_chance_pct", 75.0))
			var bonus_ch: float = float(caster.get_stat(primary_stat)) * float(spell_def.get("stat_scale", 0.0))
			for tgt: CombatUnit in targets:
				if tgt == null or not tgt.is_alive() or st_id < 0:
					continue
				var sp_res: float = tgt.get_effective_spell_resist(resist_key)
				var applied: bool = st_sys.apply_status(tgt, st_id as StatusSystem.StatusId, base_ch + bonus_ch - sp_res, r)
				target_results.append({
					"target_id": tgt.unit_id,
					"status_id": st_key,
					"applied": applied,
				})

		"status_cure":
			var raw_list: Variant = params.get("status_ids", ["all"])
			var cure_ids: Array[String] = []
			if raw_list is Array:
				for item: Variant in (raw_list as Array):
					cure_ids.append(String(item).to_lower())
			if cure_ids.is_empty():
				cure_ids.append("all")
			for tgt: CombatUnit in targets:
				if tgt == null or not tgt.is_alive():
					continue
				var cured: Array[String] = []
				if cure_ids.has("all"):
					var existing: Array = tgt.status_effects.keys()
					for raw_k: Variant in existing:
						var sid: int = int(raw_k)
						if sid != CombatUnit.DEAD_STATUS_KEY:
							tgt.status_effects.erase(sid)
							cured.append(StatusSystem.get_status_key(sid as StatusSystem.StatusId))
				else:
					for sk: String in cure_ids:
						var sid: int = StatusSystem.get_status_id_from_key(sk)
						if sid >= 0 and sid != CombatUnit.DEAD_STATUS_KEY and st_sys.remove_status(tgt, sid as StatusSystem.StatusId):
							cured.append(sk)
				target_results.append({
					"target_id": tgt.unit_id,
					"cured": cured,
				})

		"revive":
			# 확정 부활 (실패·스탯/레벨 패널티 없음, DEAD -> ALIVE)
			var hp_pct: float = clampf(float(params.get("hp_pct", 50.0)), 1.0, 100.0)
			for tgt: CombatUnit in targets:
				if tgt == null or tgt.kind == CombatUnit.UnitKind.SUMMON or tgt.is_alive():
					continue
				var restore_hp: int = maxi(1, int(round(float(tgt.mhp) * hp_pct / 100.0)))
				tgt.status_effects.erase(CombatUnit.DEAD_STATUS_KEY)
				tgt.hp = clampi(restore_hp, 1, maxi(1, tgt.mhp))
				if tgt.source_character != null:
					tgt.source_character.revive(tgt.hp)
				result["heal"] = int(result["heal"]) + tgt.hp
				target_results.append({
					"target_id": tgt.unit_id,
					"revived": true,
					"hp": tgt.hp,
				})

		"buff_debuff":
			var mode: String = String(params.get("mode", "apply"))
			for tgt: CombatUnit in targets:
				if tgt == null or not tgt.is_alive():
					continue
				if mode == "clear_all":
					st_sys.clear_all_buffs(tgt)
					target_results.append({"target_id": tgt.unit_id, "mode": "clear_all", "cleared": true})
				else:
					var buff_id: String = String(params.get("buff_id", "ac"))
					var delta_val: float = float(params.get("delta", -2.0))
					var max_cap: float = float(params.get("max_cap", -10.0))
					st_sys.apply_buff(tgt, buff_id, delta_val, max_cap)
					target_results.append({
						"target_id": tgt.unit_id,
						"mode": "apply",
						"buff_id": buff_id,
						"value": tgt.get_buff_value(buff_id),
					})

		"barrier_grant":
			var b_type: String = String(params.get("barrier_type", "breath"))
			var stacks: int = maxi(1, int(params.get("stacks", 1)))
			for tgt: CombatUnit in targets:
				if tgt == null or not tgt.is_alive():
					continue
				var total_stacks: int = st_sys.add_barrier(tgt, b_type, stacks)
				target_results.append({
					"target_id": tgt.unit_id,
					"barrier_type": b_type,
					"stacks": total_stacks,
				})

		"summon":
			var mon_id: String = String(params.get("monster_id", "slime"))
			var summoned: CombatUnit = engine.summon_ally(mon_id, data_db) if engine != null else null
			result["summoned"] = summoned != null
			result["summon_unit_id"] = summoned.unit_id if summoned != null else ""
			target_results.append({
				"monster_id": mon_id,
				"summoned": summoned != null,
				"unit_id": summoned.unit_id if summoned != null else "",
			})

		"guaranteed_flee":
			var fled: bool = engine.attempt_flee(true) if engine != null else true
			result["fled"] = fled
			target_results.append({"fled": fled})

	result["target_results"] = target_results
	if not target_results.is_empty() and target_results[0].has("target_id"):
		result["target_id"] = String(target_results[0]["target_id"])
	return result


func _resolve_race_tier(
	caster: CombatUnit,
	target: CombatUnit,
	dmg_calc: DamageCalculator,
	phase_steps: Dictionary
) -> String:
	var best_tier: String = "-"
	var best_mult: float = 1.0
	for tag: String in target.race_tags:
		if caster.race_multiplier_tiers.has(tag):
			var tier: String = String(caster.race_multiplier_tiers[tag])
			var mult: float = dmg_calc.get_race_multiplier(tier)
			if mult > best_mult:
				best_mult = mult
				best_tier = tier

	var total_steps: int = int(caster.mod_race_mult_step.get("all", 0)) + int(phase_steps.get("all", 0))
	var max_tag_step: int = 0
	for tag: String in target.race_tags:
		var t_key: String = tag.to_lower()
		var s: int = int(caster.mod_race_mult_step.get(t_key, 0)) + int(phase_steps.get(t_key, 0))
		if s > max_tag_step:
			max_tag_step = s
	total_steps += max_tag_step
	if total_steps == 0:
		return best_tier
	return SkillModifierEngine.step_race_tier(best_tier, total_steps)


func _make_default_rng() -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.randomize()
	return r
