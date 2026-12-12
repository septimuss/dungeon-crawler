class_name StatusViewModel
extends RefCounted

## SPEC-17: 순수 RefCounted 캐릭터 STATUS 2-페이지 집계 ViewModel (SceneTree 비의존).
## - 기본 프로필(비약어 종족/직업/성향/성별, 처치/사망·AGE·개인 GP 완전 제외), 6축 스탯(기본+장비),
##   계열별 1~7티어 스펠 스톡, 보유 스킬(직업/장비), 자연 회복률/턴당 HP 회복,
##   5대 속성 공방 대칭, 학파별 스펠 내성, 9대 상태이상 공방 대칭, 16종족 공격 배율을 단일 스냅샷으로 정규화한다.

const STAT_SPECS: Array[Dictionary] = [
	{"id": "str", "label_key": "UI_STAT_STR"},
	{"id": "int", "label_key": "UI_STAT_INT"},
	{"id": "pie", "label_key": "UI_STAT_PIE"},
	{"id": "vit", "label_key": "UI_STAT_VIT"},
	{"id": "agi", "label_key": "UI_STAT_AGI"},
	{"id": "luc", "label_key": "UI_STAT_LUK"},
]

const ELEMENT_SPECS: Array[Dictionary] = [
	{"id": "fire", "name_key": "UI_ELEM_FIRE", "aliases": ["fire"]},
	{"id": "water", "name_key": "UI_ELEM_WATER", "aliases": ["water", "ice"]},
	{"id": "thunder", "name_key": "UI_ELEM_THUNDER", "aliases": ["thunder", "lightning"]},
	{"id": "holy", "name_key": "UI_ELEM_HOLY", "aliases": ["holy", "light"]},
	{"id": "dark", "name_key": "UI_ELEM_DARK", "aliases": ["dark"]},
]

const STATUS_SPECS: Array[Dictionary] = [
	{"id": "sleep", "name_key": "UI_STATUS_AIL_SLEEP", "aliases": ["sleep"], "is_special": false},
	{"id": "poison", "name_key": "UI_STATUS_AIL_POISON", "aliases": ["poison"], "is_special": false},
	{"id": "paralyze", "name_key": "UI_STATUS_AIL_PARALYZE", "aliases": ["paralyze", "paralysis"], "is_special": false},
	{"id": "silence", "name_key": "UI_STATUS_AIL_SILENCE", "aliases": ["silence"], "is_special": false},
	{"id": "confuse", "name_key": "UI_STATUS_AIL_CONFUSE", "aliases": ["confuse", "confusion"], "is_special": false},
	{"id": "charm", "name_key": "UI_STATUS_AIL_CHARM", "aliases": ["charm"], "is_special": false},
	{"id": "petrify", "name_key": "UI_STATUS_AIL_PETRIFY", "aliases": ["petrify"], "is_special": false},
	{"id": "behead", "name_key": "UI_STATUS_AIL_BEHEAD", "aliases": ["behead"], "is_special": true},
	{"id": "drain", "name_key": "UI_STATUS_AIL_DRAIN", "aliases": ["drain", "level_drain"], "is_special": true},
]

const MONSTER_RACE_SPECS: Array[Dictionary] = [
	{"id": "fighter", "name_key": "UI_MONSTER_RACE_FIGHTER"},
	{"id": "mage", "name_key": "UI_MONSTER_RACE_MAGE"},
	{"id": "cleric", "name_key": "UI_MONSTER_RACE_CLERIC"},
	{"id": "thief", "name_key": "UI_MONSTER_RACE_THIEF"},
	{"id": "undead", "name_key": "UI_MONSTER_RACE_UNDEAD"},
	{"id": "ghost", "name_key": "UI_MONSTER_RACE_GHOST"},
	{"id": "devil", "name_key": "UI_MONSTER_RACE_DEVIL"},
	{"id": "dragon", "name_key": "UI_MONSTER_RACE_DRAGON"},
	{"id": "beast", "name_key": "UI_MONSTER_RACE_BEAST"},
	{"id": "animal", "name_key": "UI_MONSTER_RACE_ANIMAL"},
	{"id": "insect", "name_key": "UI_MONSTER_RACE_INSECT"},
	{"id": "giant", "name_key": "UI_MONSTER_RACE_GIANT"},
	{"id": "elemental", "name_key": "UI_MONSTER_RACE_ELEMENTAL"},
	{"id": "chimeric", "name_key": "UI_MONSTER_RACE_CHIMERIC"},
	{"id": "mythical", "name_key": "UI_MONSTER_RACE_MYTHICAL"},
	{"id": "god", "name_key": "UI_MONSTER_RACE_GOD"},
]

const NULLIFY_TOKENS: Array[String] = ["nullify", "null", "none", "x", "✕", "0", "0.0"]


## 캐릭터 STATUS 2-페이지 정규화 스냅샷 생성 (순수 함수, 캐릭터/DB 변이 없음).
static func build(
	character: CharacterData,
	data_db: DataDB = null,
	equipment_system: EquipmentSystem = null,
	skill_engine: SkillModifierEngine = null,
	_spell_system: SpellSystem = null
) -> Dictionary:
	var db_loaded: bool = data_db != null and data_db.is_loaded()
	var eq_sys: EquipmentSystem = equipment_system if equipment_system != null else EquipmentSystem.new()
	var sk_eng: SkillModifierEngine = skill_engine if skill_engine != null else SkillModifierEngine.new()
	var dmg_calc: DamageCalculator = DamageCalculator.new()

	var schools: Array[Dictionary] = _collect_school_specs(character, data_db)

	if character == null:
		return _build_empty_snapshot(schools)

	# 1. 임시 CombatUnit + 장비 + 패시브/리액션 모디파이어 평가
	var unit: CombatUnit = CombatUnit.from_character(character, 0, data_db if db_loaded else null, false)
	if db_loaded:
		eq_sys.apply_to_combat_unit(unit, data_db, sk_eng)
		sk_eng.sync_unit_skills(unit, data_db)

	var eval_ctx: Dictionary = {"data_db": data_db} if db_loaded else {}
	var stat_calc_mods: Dictionary = (
		sk_eng.evaluate_phase(unit, "on_stat_calc", data_db, eval_ctx)
		if db_loaded
		else _empty_phase_result()
	)
	var dmg_calc_mods: Dictionary = (
		sk_eng.evaluate_phase(unit, "on_damage_calc", data_db, eval_ctx)
		if db_loaded
		else _empty_phase_result()
	)
	var turn_end_mods: Dictionary = (
		sk_eng.evaluate_phase(unit, "on_turn_end", data_db, eval_ctx)
		if db_loaded
		else _empty_phase_result()
	)

	var sc_scalars: Dictionary = stat_calc_mods.get("scalars", {}) as Dictionary
	unit.mod_ac_add = int(round(float(sc_scalars.get("ac_add", 0.0))))
	unit.mod_resist_add = (stat_calc_mods.get("resist_add", {}) as Dictionary).duplicate(true)
	unit.mod_element_atk_add = (stat_calc_mods.get("element_atk_add", {}) as Dictionary).duplicate(true)
	unit.mod_element_def_add = (stat_calc_mods.get("element_def_add", {}) as Dictionary).duplicate(true)
	unit.mod_race_mult_step = (stat_calc_mods.get("race_mult_step", {}) as Dictionary).duplicate(true)

	# 2. 장비 세부 집계 (6축 스탯 보너스, 주/보조손 상태부여, 학파 내성, 회복, 종족 배율 원시값)
	var eq_extra: Dictionary = _collect_equipment_extras(character, data_db if db_loaded else null)

	# 3. 기본 프로필 (비약어 full name_key, 처치/사망/AGE/GP 배제)
	var condition_info: Dictionary = _resolve_condition(character)
	var identity: Dictionary = {
		"name": character.display_name,
		"level": maxi(1, character.level),
		"exp": maxi(0, character.exp),
		"hp": character.chp if character.is_alive() else 0,
		"max_hp": maxi(1, character.mhp),
		"ac": unit.get_effective_ac(),
		"race_key": _resolve_race_key(character.race_id, data_db if db_loaded else null),
		"class_key": _resolve_class_key(character.class_id, data_db if db_loaded else null),
		"alignment_key": _resolve_alignment_key(character.alignment_id, data_db if db_loaded else null),
		"gender_key": _resolve_gender_key(character.gender_id, data_db if db_loaded else null),
		"condition_key": String(condition_info["condition_key"]),
		"is_healthy": bool(condition_info["is_healthy"]),
	}

	# 4. 6축 스탯 (기본 + 장비 보너스)
	var stat_bonuses: Dictionary = eq_extra["stat_bonuses"] as Dictionary
	var stats_out: Array[Dictionary] = []
	for spec: Dictionary in STAT_SPECS:
		var sid: String = String(spec["id"])
		var base_val: int = character.get_stat(sid)
		var bonus_val: int = int(stat_bonuses.get(sid, 0))
		stats_out.append({
			"id": sid,
			"label_key": String(spec["label_key"]),
			"total": base_val + bonus_val,
			"base": base_val,
			"bonus": bonus_val,
			"cap": character.get_stat_cap(sid, data_db if db_loaded else null),
		})

	# 5. 계열별 1~7티어 스펠 스톡
	var spell_stocks_out: Array[Dictionary] = []
	for sc: Dictionary in schools:
		var sc_id: String = String(sc["school_id"])
		var tiers: Array[int] = []
		var max_tiers: Array[int] = []
		var has_any: bool = false
		for t: int in range(1, CharacterData.MAX_SPELL_TIER + 1):
			var sl: Dictionary = character.get_spell_slot(sc_id, t)
			var cur_v: int = maxi(0, int(sl.get("current", 0)))
			var max_v: int = maxi(0, int(sl.get("max", 0)))
			tiers.append(cur_v)
			max_tiers.append(max_v)
			if cur_v > 0:
				has_any = true
		spell_stocks_out.append({
			"school_id": sc_id,
			"name_key": String(sc["name_key"]),
			"tiers": tiers,
			"max_tiers": max_tiers,
			"has_any": has_any,
		})

	# 6. 보유 스킬 (종족/직업 = CLASS, 장비 부여 = EQUIP)
	var skills_out: Array[Dictionary] = _collect_skills(character, data_db if db_loaded else null)

	# 7. 자연 회복 지표 (StatusSystem 공식 + on_turn_end/on_stat_calc/장비 HP 재생)
	var status_recovery_pct: float = _calc_status_recovery_pct(
		character,
		data_db if db_loaded else null,
		float(eq_extra["status_recovery_pct"])
	)
	var te_scalars: Dictionary = turn_end_mods.get("scalars", {}) as Dictionary
	var turn_hp_regen: int = maxi(
		0,
		int(round(float(te_scalars.get("turn_hp_regen", 0.0))))
		+ int(round(float(sc_scalars.get("turn_hp_regen", 0.0))))
		+ int(eq_extra["turn_hp_regen"])
	)
	var recovery_out: Dictionary = {
		"status_recovery_pct": status_recovery_pct,
		"turn_hp_regen": turn_hp_regen,
		"status_recovery_muted": is_zero_approx(status_recovery_pct),
		"turn_hp_regen_muted": turn_hp_regen <= 0,
	}

	# 8. 5대 속성 공방 대칭 (장비 + on_stat_calc + on_damage_calc 패시브)
	var dmg_elem_atk: Dictionary = dmg_calc_mods.get("element_atk_add", {}) as Dictionary
	var dmg_elem_def: Dictionary = dmg_calc_mods.get("element_def_add", {}) as Dictionary
	var elements_out: Array[Dictionary] = []
	for espec: Dictionary in ELEMENT_SPECS:
		var aliases: Array = espec["aliases"] as Array
		var atk_pct: float = (
			_sum_aliases(unit.element_attack_pct, aliases)
			+ _sum_aliases(unit.mod_element_atk_add, aliases)
			+ _sum_aliases(dmg_elem_atk, aliases)
		)
		var def_pct: float = (
			_sum_aliases(unit.element_resists, aliases)
			+ _sum_aliases(unit.mod_element_def_add, aliases)
			+ _sum_aliases(dmg_elem_def, aliases)
		)
		elements_out.append({
			"id": String(espec["id"]),
			"name_key": String(espec["name_key"]),
			"atk_pct": atk_pct,
			"def_pct": def_pct,
			"atk_muted": is_zero_approx(atk_pct),
			"def_muted": is_zero_approx(def_pct),
		})

	# 9. 학파별 스펠 내성
	var eq_spell_res: Dictionary = eq_extra["spell_resists"] as Dictionary
	var spell_resists_out: Array[Dictionary] = []
	for sc: Dictionary in schools:
		var sc_id: String = String(sc["school_id"])
		var r_key: String = String(sc["resist_key"]).to_lower()
		var res_pct: float = (
			unit.get_effective_spell_resist(r_key)
			+ float(unit.mod_resist_add.get(r_key, 0.0))
			+ float(eq_spell_res.get(r_key, 0.0))
			+ float(eq_spell_res.get("all", 0.0))
		)
		spell_resists_out.append({
			"school_id": sc_id,
			"name_key": String(sc["name_key"]),
			"resist_pct": res_pct,
			"is_muted": is_zero_approx(res_pct),
		})

	# 10. 9대 상태이상 공방 대칭 (부여 주/보 <-> 저항) — StatusSystem.DISPLAY_STATUS_IDS 단일 진실 공급원
	var main_inflict_map: Dictionary = eq_extra["main_inflict"] as Dictionary
	var sub_inflict_map: Dictionary = eq_extra["sub_inflict"] as Dictionary
	var sc_inflict: Dictionary = stat_calc_mods.get("status_inflict_add", {}) as Dictionary
	var dmg_inflict: Dictionary = dmg_calc_mods.get("status_inflict_add", {}) as Dictionary
	var statuses_out: Array[Dictionary] = []
	var display_status_specs: Array[Dictionary] = StatusSystem.get_display_status_specs(StatusSystem.DISPLAY_STATUS_IDS)
	for st_spec: Dictionary in display_status_specs:
		var st_id: String = String(st_spec["id"])
		var aliases: Array = st_spec["aliases"] as Array
		var is_special: bool = bool(st_spec["is_special"])
		var main_pct: float = (
			_sum_aliases(main_inflict_map, aliases)
			+ _sum_aliases(sc_inflict, aliases)
			+ _sum_aliases(dmg_inflict, aliases)
		)
		var sub_pct: float = _sum_aliases(sub_inflict_map, aliases)
		var resist_pct: float = _calc_status_resist(unit, aliases, is_special)
		statuses_out.append({
			"id": st_id,
			"name_key": String(st_spec["name_key"]),
			"main_pct": main_pct,
			"sub_pct": sub_pct,
			"resist_pct": resist_pct,
			"values": [main_pct, sub_pct, resist_pct],
			"main_muted": is_zero_approx(main_pct),
			"sub_muted": is_zero_approx(sub_pct),
			"resist_muted": is_zero_approx(resist_pct),
		})

	# 11. 16종족 공격 배율 (SLAYER / NULLIFY / NORMAL)
	var dmg_race_steps: Dictionary = dmg_calc_mods.get("race_mult_step", {}) as Dictionary
	var eq_race_raw: Dictionary = eq_extra["race_mult_raw"] as Dictionary
	var race_mults_out: Array[Dictionary] = []
	for r_spec: Dictionary in MONSTER_RACE_SPECS:
		var r_id: String = String(r_spec["id"])
		var total_steps: int = (
			int(unit.mod_race_mult_step.get("all", 0))
			+ int(unit.mod_race_mult_step.get(r_id, 0))
			+ int(dmg_race_steps.get("all", 0))
			+ int(dmg_race_steps.get(r_id, 0))
		)
		var resolved: Dictionary = _resolve_race_multiplier(
			eq_race_raw.get(r_id, null),
			total_steps,
			dmg_calc
		)
		var mult_val: float = float(resolved["mult"])
		var state_val: String = String(resolved["state"])
		race_mults_out.append({
			"id": r_id,
			"name_key": String(r_spec["name_key"]),
			"mult": mult_val,
			"state": state_val,
			"is_muted": state_val == "NORMAL",
		})

	return {
		"identity": identity,
		"stats": stats_out,
		"spell_stocks": spell_stocks_out,
		"skills": skills_out,
		"recovery": recovery_out,
		"elements": elements_out,
		"spell_resists": spell_resists_out,
		"statuses": statuses_out,
		"race_multipliers": race_mults_out,
	}


## 유효(비기본 ×1.0) 종족 공격 배율 항목만 필터링 반환 (Summary 모드용).
static func get_active_race_multipliers(snapshot: Dictionary) -> Array[Dictionary]:
	var active: Array[Dictionary] = []
	var raw: Variant = snapshot.get("race_multipliers", [])
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Dictionary:
				var entry: Dictionary = item as Dictionary
				if String(entry.get("state", "NORMAL")) != "NORMAL":
					active.append(entry)
	return active


## 1~7티어 스펠 스톡 배열을 "4 / 3 / 2 / 1 / 0 / 0 / 0" 형식으로 포매팅한다.
static func format_spell_stock_tiers(tiers: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for i: int in range(CharacterData.MAX_SPELL_TIER):
		var v: int = int(tiers[i]) if i < tiers.size() else 0
		parts.append(str(maxi(0, v)))
	return " / ".join(parts)


static func format_number(val: float) -> String:
	var rounded: float = round(val)
	if is_equal_approx(val, rounded):
		return str(int(rounded))
	return "%.1f" % val


static func format_percent(val: float) -> String:
	return "%s%%" % format_number(val)


static func format_multiplier(mult: float) -> String:
	return "%.1f" % mult


## =========================================================
## 내부 집계 헬퍼
## =========================================================

static func _build_empty_snapshot(schools: Array[Dictionary]) -> Dictionary:
	var stats_out: Array[Dictionary] = []
	for spec: Dictionary in STAT_SPECS:
		stats_out.append({
			"id": String(spec["id"]),
			"label_key": String(spec["label_key"]),
			"total": 0,
			"base": 0,
			"bonus": 0,
			"cap": 20,
		})

	var spell_stocks_out: Array[Dictionary] = []
	var spell_resists_out: Array[Dictionary] = []
	for sc: Dictionary in schools:
		var zero_tiers: Array[int] = [0, 0, 0, 0, 0, 0, 0]
		spell_stocks_out.append({
			"school_id": String(sc["school_id"]),
			"name_key": String(sc["name_key"]),
			"tiers": zero_tiers,
			"max_tiers": [0, 0, 0, 0, 0, 0, 0] as Array[int],
			"has_any": false,
		})
		spell_resists_out.append({
			"school_id": String(sc["school_id"]),
			"name_key": String(sc["name_key"]),
			"resist_pct": 0.0,
			"is_muted": true,
		})

	var elements_out: Array[Dictionary] = []
	for espec: Dictionary in ELEMENT_SPECS:
		elements_out.append({
			"id": String(espec["id"]),
			"name_key": String(espec["name_key"]),
			"atk_pct": 0.0,
			"def_pct": 0.0,
			"atk_muted": true,
			"def_muted": true,
		})

	var statuses_out: Array[Dictionary] = []
	var empty_status_specs: Array[Dictionary] = StatusSystem.get_display_status_specs(StatusSystem.DISPLAY_STATUS_IDS)
	for st_spec: Dictionary in empty_status_specs:
		statuses_out.append({
			"id": String(st_spec["id"]),
			"name_key": String(st_spec["name_key"]),
			"main_pct": 0.0,
			"sub_pct": 0.0,
			"resist_pct": 0.0,
			"values": [0.0, 0.0, 0.0],
			"main_muted": true,
			"sub_muted": true,
			"resist_muted": true,
		})

	var race_mults_out: Array[Dictionary] = []
	for r_spec: Dictionary in MONSTER_RACE_SPECS:
		race_mults_out.append({
			"id": String(r_spec["id"]),
			"name_key": String(r_spec["name_key"]),
			"mult": 1.0,
			"state": "NORMAL",
			"is_muted": true,
		})

	var empty_skills: Array[Dictionary] = []
	return {
		"identity": {
			"name": "",
			"level": 1,
			"exp": 0,
			"hp": 0,
			"max_hp": 1,
			"ac": 10,
			"race_key": "",
			"class_key": "",
			"alignment_key": "",
			"gender_key": "",
			"condition_key": "UI_STATUS_COND_HEALTHY",
			"is_healthy": true,
		},
		"stats": stats_out,
		"spell_stocks": spell_stocks_out,
		"skills": empty_skills,
		"recovery": {
			"status_recovery_pct": 0.0,
			"turn_hp_regen": 0,
			"status_recovery_muted": true,
			"turn_hp_regen_muted": true,
		},
		"elements": elements_out,
		"spell_resists": spell_resists_out,
		"statuses": statuses_out,
		"race_multipliers": race_mults_out,
	}


static func _empty_phase_result() -> Dictionary:
	return {
		"scalars": {},
		"resist_add": {},
		"element_atk_add": {},
		"element_def_add": {},
		"race_mult_step": {},
		"status_inflict_add": {},
	}


static func _collect_school_specs(character: CharacterData, data_db: DataDB) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	var seen: Dictionary = {}

	if data_db != null and data_db.is_loaded():
		var all_schools: Array[Dictionary] = data_db.get_all_spell_schools()
		all_schools.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return String(a.get("id", "")) < String(b.get("id", ""))
		)
		for sc_def: Dictionary in all_schools:
			var sc_id: String = String(sc_def.get("id", ""))
			if sc_id.is_empty() or seen.has(sc_id):
				continue
			seen[sc_id] = true
			specs.append({
				"school_id": sc_id,
				"name_key": String(sc_def.get("name_key", sc_id)),
				"resist_key": String(sc_def.get("resist_key", sc_id)),
			})

	if character != null:
		var extra_keys: Array = character.spell_slots.keys()
		extra_keys.sort()
		for raw_k: Variant in extra_keys:
			var sc_id: String = String(raw_k)
			if sc_id.is_empty() or seen.has(sc_id):
				continue
			seen[sc_id] = true
			specs.append({
				"school_id": sc_id,
				"name_key": sc_id.to_upper(),
				"resist_key": sc_id,
			})

	return specs


static func _collect_equipment_extras(character: CharacterData, data_db: DataDB) -> Dictionary:
	var stat_bonuses: Dictionary = {}
	var main_inflict: Dictionary = {}
	var sub_inflict: Dictionary = {}
	var spell_resists: Dictionary = {}
	var race_mult_raw: Dictionary = {}
	var status_recovery_pct: float = 0.0
	var turn_hp_regen: int = 0

	if character == null or data_db == null or not data_db.is_loaded():
		return {
			"stat_bonuses": stat_bonuses,
			"main_inflict": main_inflict,
			"sub_inflict": sub_inflict,
			"spell_resists": spell_resists,
			"race_mult_raw": race_mult_raw,
			"status_recovery_pct": status_recovery_pct,
			"turn_hp_regen": turn_hp_regen,
		}

	for slot_key: String in EquipmentSystem.SLOT_KEYS:
		var inst: Dictionary = character.get_equipped_instance(slot_key)
		if inst.is_empty():
			continue
		var item_id: String = String(inst.get("item_id", ""))
		if item_id.is_empty() or not data_db.has_item(item_id):
			continue
		var item_def: Dictionary = data_db.get_item(item_id)
		var cs_raw: Variant = item_def.get("combat_stats", {})
		if not (cs_raw is Dictionary):
			continue
		var cs: Dictionary = cs_raw as Dictionary

		# 선택적 6축 스탯 보너스 (stat_bonuses 또는 stats)
		var sb_raw: Variant = cs.get("stat_bonuses", cs.get("stats", null))
		if sb_raw is Dictionary:
			var sb_dict: Dictionary = sb_raw as Dictionary
			for k_raw: Variant in sb_dict.keys():
				var sk: String = String(k_raw).to_lower()
				if sk == "luk":
					sk = "luc"
				stat_bonuses[sk] = int(stat_bonuses.get(sk, 0)) + int(sb_dict[k_raw])

		# 선택적 자연 회복 / 턴당 HP 재생
		status_recovery_pct += float(cs.get("status_recovery_pct", 0.0))
		turn_hp_regen += int(cs.get("turn_hp_regen", 0))

		# 선택적 학파 주문 내성
		var sp_res_raw: Variant = cs.get("spell_resist", cs.get("spell_resists", null))
		if sp_res_raw is Dictionary:
			_add_float_map(spell_resists, sp_res_raw as Dictionary)

		# 상태이상 / 특수 부여 (주무기·방어구·장신구 -> main, 보조손 -> sub)
		var target_inflict: Dictionary = sub_inflict if slot_key == "sub_hand" else main_inflict
		var st_inf_raw: Variant = cs.get("status_inflict", null)
		if st_inf_raw is Dictionary:
			_add_float_map(target_inflict, st_inf_raw as Dictionary)
		var sp_inf_raw: Variant = cs.get("special_inflict", null)
		if sp_inf_raw is Dictionary:
			_add_float_map(target_inflict, sp_inf_raw as Dictionary)

		# 종족 공격 배율 원시값 병합 (더 높은 특효 우선, NULLIFY/숫자/티어 모두 보존)
		var rm_raw: Variant = cs.get("race_mult", null)
		if rm_raw is Dictionary:
			for rk_raw: Variant in (rm_raw as Dictionary).keys():
				var r_id: String = String(rk_raw).to_lower()
				var val: Variant = (rm_raw as Dictionary)[rk_raw]
				if not race_mult_raw.has(r_id):
					race_mult_raw[r_id] = val
				else:
					race_mult_raw[r_id] = _pick_stronger_race_raw(race_mult_raw[r_id], val)

	return {
		"stat_bonuses": stat_bonuses,
		"main_inflict": main_inflict,
		"sub_inflict": sub_inflict,
		"spell_resists": spell_resists,
		"race_mult_raw": race_mult_raw,
		"status_recovery_pct": status_recovery_pct,
		"turn_hp_regen": turn_hp_regen,
	}


static func _collect_skills(character: CharacterData, data_db: DataDB) -> Array[Dictionary]:
	var skills_out: Array[Dictionary] = []
	if character == null or data_db == null or not data_db.is_loaded():
		return skills_out

	var seen: Dictionary = {}
	var lv: int = maxi(1, character.level)

	var race_def: Dictionary = data_db.get_race(character.race_id)
	if not race_def.is_empty():
		var r_passives: Variant = race_def.get("passive_skill_ids", [])
		if r_passives is Array:
			for raw_id: Variant in (r_passives as Array):
				_try_append_skill_entry(skills_out, seen, String(raw_id), lv, 1, "CLASS", data_db)

	var cls_def: Dictionary = data_db.get_class_def(character.class_id)
	if not cls_def.is_empty():
		var b_skills: Variant = cls_def.get("base_skill_ids", [])
		if b_skills is Array:
			for raw_id: Variant in (b_skills as Array):
				_try_append_skill_entry(skills_out, seen, String(raw_id), lv, 1, "CLASS", data_db)
		var mastery_lv: int = maxi(1, int(cls_def.get("mastery_unlock_lv", 10)))
		var m_skills: Variant = cls_def.get("mastery_skill_ids", [])
		if m_skills is Array:
			for raw_id: Variant in (m_skills as Array):
				_try_append_skill_entry(skills_out, seen, String(raw_id), lv, mastery_lv, "CLASS", data_db)

	for slot_key: String in EquipmentSystem.SLOT_KEYS:
		var inst: Dictionary = character.get_equipped_instance(slot_key)
		if inst.is_empty():
			continue
		var item_id: String = String(inst.get("item_id", ""))
		if item_id.is_empty() or not data_db.has_item(item_id):
			continue
		var item_def: Dictionary = data_db.get_item(item_id)
		var g_skills: Variant = item_def.get("granted_skill_ids", [])
		if g_skills is Array:
			for raw_gsk: Variant in (g_skills as Array):
				_try_append_skill_entry(skills_out, seen, String(raw_gsk), lv, 1, "EQUIP", data_db)

	return skills_out


static func _try_append_skill_entry(
	out_list: Array[Dictionary],
	seen: Dictionary,
	skill_id: String,
	unit_lv: int,
	min_lv: int,
	source_tag: String,
	data_db: DataDB
) -> void:
	if skill_id.is_empty() or seen.has(skill_id):
		return
	var sk_def: Dictionary = data_db.get_skill(skill_id)
	if sk_def.is_empty():
		return
	var req_lv: int = maxi(min_lv, int(sk_def.get("unlock_lv", 1)))
	if unit_lv < req_lv:
		return
	seen[skill_id] = true
	out_list.append({
		"id": skill_id,
		"name_key": String(sk_def.get("name_key", skill_id)),
		"type": String(sk_def.get("kind", "PASSIVE")).to_upper(),
		"source": source_tag,
	})


static func _resolve_condition(character: CharacterData) -> Dictionary:
	if character == null:
		return {"condition_key": "UI_STATUS_COND_HEALTHY", "is_healthy": true}
	if not character.is_alive():
		return {"condition_key": "UI_STATUS_COND_DEAD", "is_healthy": false}

	# 선택적 활성 상태이상 메타 지원 (확장 훅)
	if character.has_meta("active_status"):
		var raw_st: String = String(character.get_meta("active_status")).strip_edges().to_lower()
		for st_spec: Dictionary in StatusSystem.get_display_status_specs(StatusSystem.DISPLAY_STATUS_IDS):
			var aliases: Array = st_spec["aliases"] as Array
			if aliases.has(raw_st):
				return {"condition_key": String(st_spec["name_key"]), "is_healthy": false}

	return {"condition_key": "UI_STATUS_COND_HEALTHY", "is_healthy": true}


static func _calc_status_recovery_pct(
	character: CharacterData,
	data_db: DataDB,
	equip_bonus_pct: float
) -> float:
	var base_rec_pct: float = 15.0
	if data_db != null and data_db.is_loaded():
		var race_def: Dictionary = data_db.get_race(character.race_id)
		if not race_def.is_empty():
			base_rec_pct = float(race_def.get("status_recovery_pct", base_rec_pct))
	var stat_bonus_pct: float = float(character.get_stat("vit") + character.get_stat("luc")) * 0.5
	return clampf(base_rec_pct + stat_bonus_pct + equip_bonus_pct, 0.0, 100.0)


static func _calc_status_resist(unit: CombatUnit, aliases: Array, is_special: bool) -> float:
	var total: float = float(unit.mod_resist_add.get("all", 0.0))
	if not is_special:
		total += unit.get_buff_value("status_resist")
	for alias_raw: Variant in aliases:
		var k: String = String(alias_raw).to_lower()
		total += float(unit.status_resists.get(k, 0.0))
		total += float(unit.special_resists.get(k, 0.0))
		total += float(unit.mod_resist_add.get(k, 0.0))
	return total


static func _resolve_race_multiplier(
	raw_val: Variant,
	skill_steps: int,
	dmg_calc: DamageCalculator
) -> Dictionary:
	var mult: float = 1.0
	var is_nullify_token: bool = false

	if raw_val != null:
		if raw_val is String:
			var s: String = String(raw_val).strip_edges()
			var s_low: String = s.to_lower()
			if NULLIFY_TOKENS.has(s_low):
				is_nullify_token = true
				mult = 0.0
			elif DamageCalculator.RACE_MULTIPLIER_TABLE.has(s):
				var final_tier: String = (
					SkillModifierEngine.step_race_tier(s, skill_steps)
					if skill_steps != 0
					else s
				)
				mult = dmg_calc.get_race_multiplier(final_tier)
				return _classify_race_mult(mult, final_tier == "×")
			elif s.is_valid_float():
				mult = float(s)
		elif raw_val is int or raw_val is float:
			mult = float(raw_val)
	elif skill_steps != 0:
		var stepped_tier: String = SkillModifierEngine.step_race_tier("-", skill_steps)
		mult = dmg_calc.get_race_multiplier(stepped_tier)
		return _classify_race_mult(mult, stepped_tier == "×")

	if is_nullify_token and skill_steps == 0:
		return {"mult": 0.0, "state": "NULLIFY"}

	if skill_steps != 0 and raw_val != null:
		var approx_tier: String = _float_to_nearest_tier(mult)
		var stepped: String = SkillModifierEngine.step_race_tier(approx_tier, skill_steps)
		mult = dmg_calc.get_race_multiplier(stepped)

	return _classify_race_mult(mult, is_nullify_token)


static func _classify_race_mult(mult: float, force_nullify: bool = false) -> Dictionary:
	if force_nullify or mult <= 0.0 or mult < 1.0 - 0.001:
		return {"mult": maxf(0.0, mult), "state": "NULLIFY"}
	if mult > 1.0 + 0.001:
		return {"mult": mult, "state": "SLAYER"}
	return {"mult": 1.0, "state": "NORMAL"}


static func _pick_stronger_race_raw(old_val: Variant, new_val: Variant) -> Variant:
	var old_score: float = _race_raw_rank(old_val)
	var new_score: float = _race_raw_rank(new_val)
	return new_val if new_score > old_score else old_val


static func _race_raw_rank(val: Variant) -> float:
	if val is String:
		var s: String = String(val).strip_edges()
		if NULLIFY_TOKENS.has(s.to_lower()):
			return 0.0
		if DamageCalculator.RACE_MULTIPLIER_TABLE.has(s):
			return float(DamageCalculator.RACE_MULTIPLIER_TABLE[s])
		if s.is_valid_float():
			return float(s)
		return 1.0
	if val is int or val is float:
		return float(val)
	return 1.0


static func _float_to_nearest_tier(mult: float) -> String:
	if mult <= 0.55:
		return "×"
	if mult <= 0.85:
		return "△"
	if mult <= 1.25:
		return "-"
	if mult <= 1.75:
		return "○"
	if mult <= 2.25:
		return "☆"
	if mult <= 2.75:
		return "S"
	return "!"


static func _sum_aliases(src: Dictionary, aliases: Array) -> float:
	var total: float = 0.0
	for a_raw: Variant in aliases:
		var k: String = String(a_raw).to_lower()
		if src.has(k):
			total += float(src[k])
	return total


static func _add_float_map(dst: Dictionary, src: Dictionary) -> void:
	for k_raw: Variant in src.keys():
		var k: String = String(k_raw).to_lower()
		dst[k] = float(dst.get(k, 0.0)) + float(src[k_raw])


static func _resolve_race_key(race_id: String, data_db: DataDB) -> String:
	if data_db != null and data_db.is_loaded():
		var d: Dictionary = data_db.get_race(race_id)
		var nk: String = String(d.get("name_key", ""))
		if not nk.is_empty():
			return nk
	return race_id


static func _resolve_class_key(class_id: String, data_db: DataDB) -> String:
	if data_db != null and data_db.is_loaded():
		var d: Dictionary = data_db.get_class_def(class_id)
		var nk: String = String(d.get("name_key", ""))
		if not nk.is_empty():
			return nk
	return class_id


static func _resolve_alignment_key(alignment_id: String, data_db: DataDB) -> String:
	if data_db != null and data_db.is_loaded():
		var d: Dictionary = data_db.get_alignment(alignment_id)
		var nk: String = String(d.get("name_key", ""))
		if not nk.is_empty():
			return nk
	return alignment_id


static func _resolve_gender_key(gender_id: String, data_db: DataDB) -> String:
	if data_db != null and data_db.is_loaded():
		var d: Dictionary = data_db.get_gender(gender_id)
		var nk: String = String(d.get("name_key", ""))
		if not nk.is_empty():
			return nk
	return gender_id
