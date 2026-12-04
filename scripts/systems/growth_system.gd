class_name GrowthSystem
extends RefCounted

## 세계관 비의존 캐릭터 생성, 고정 BP 적립·배분, 누적 MHP 가산,
## 초고레벨(Lv 1000+) EXP/마스터리 스케일링 및 레벨 하락(Level Drain) 시스템.
## 순수 RefCounted 클래스로, DataDB 인스턴스만 주입하면 씬 트리 없이 헤드리스 실행 가능하다.

const MAX_SAFE_EXP: int = 9000000000000000000
const DEFAULT_EXP_BASE: float = 100.0
const DEFAULT_EXP_GROWTH: float = 1.5
const DEFAULT_BASE_MHP_STEP: float = 4.0
const VIT_MHP_SCALE: float = 0.45


func create_character(
	char_name: String,
	race_id: String,
	class_id: String,
	alignment_id: String,
	gender_id: String,
	data_db: DataDB
) -> CharacterData:
	if data_db == null or not data_db.is_loaded():
		push_warning("GrowthSystem: DataDB가 로드되지 않았습니다.")
		return null

	var race_def: Dictionary = data_db.get_race(race_id)
	if race_def.is_empty():
		push_warning("GrowthSystem: 존재하지 않는 종족 ID입니다: '%s'" % race_id)
		return null

	var class_def: Dictionary = data_db.get_class_def(class_id)
	if class_def.is_empty():
		push_warning("GrowthSystem: 존재하지 않는 직업 ID입니다: '%s'" % class_id)
		return null

	if data_db.get_alignment(alignment_id).is_empty():
		push_warning("GrowthSystem: 존재하지 않는 성향 ID입니다: '%s'" % alignment_id)
		return null

	if data_db.get_gender(gender_id).is_empty():
		push_warning("GrowthSystem: 존재하지 않는 성별 ID입니다: '%s'" % gender_id)
		return null

	# 성향·성별 허용 검사
	var allowed_alignments: Array = class_def.get("allowed_alignments", ["all"]) as Array
	if not allowed_alignments.has("all") and not allowed_alignments.has(alignment_id):
		push_warning("GrowthSystem: 직업 '%s'은(는) 성향 '%s'을(를) 허용하지 않습니다." % [class_id, alignment_id])
		return null

	var allowed_genders: Array = class_def.get("allowed_genders", ["all"]) as Array
	if not allowed_genders.has("all") and not allowed_genders.has(gender_id):
		push_warning("GrowthSystem: 직업 '%s'은(는) 성별 '%s'을(를) 허용하지 않습니다." % [class_id, gender_id])
		return null

	# 종족 base_stats 복사 (생성 시 BP 배분 없음)
	var base_stats_raw: Variant = race_def.get("base_stats", {})
	var initial_stats: Dictionary = CharacterData.DEFAULT_BASE_STATS.duplicate(true)
	if base_stats_raw is Dictionary:
		var bs: Dictionary = base_stats_raw as Dictionary
		for stat_key: String in CharacterData.STAT_KEYS:
			if bs.has(stat_key):
				initial_stats[stat_key] = maxi(1, int(bs[stat_key]))

	var race_tags: Array[String] = []
	var raw_tags: Variant = race_def.get("tags", [])
	if raw_tags is Array:
		for t: Variant in (raw_tags as Array):
			race_tags.append(String(t))

	# 태그 요구 조건 검사
	var req_tags_raw: Variant = class_def.get("required_tags", [])
	if req_tags_raw is Array:
		for req_tag: Variant in (req_tags_raw as Array):
			if not race_tags.has(String(req_tag)):
				push_warning("GrowthSystem: 종족 '%s'에 직업 '%s' 요구 태그 '%s'가 없습니다." % [race_id, class_id, String(req_tag)])
				return null

	# advanced 직업은 종족 초기 스탯으로 요구 스탯을 충족해야 생성 가능
	var tier_tag: String = String(class_def.get("tier_tag", "basic"))
	if tier_tag == "advanced":
		var req_stats_raw: Variant = class_def.get("req_stats", {})
		if req_stats_raw is Dictionary:
			var req_stats: Dictionary = req_stats_raw as Dictionary
			for stat_key: Variant in req_stats.keys():
				var sk: String = String(stat_key)
				if int(initial_stats.get(sk, 0)) < int(req_stats[stat_key]):
					push_warning(
						"GrowthSystem: 종족 '%s' 초기 스탯(%s=%d)이 상위 직업 '%s' 요구치(%d)에 미달합니다."
						% [race_id, sk, int(initial_stats.get(sk, 0)), class_id, int(req_stats[stat_key])]
					)
					return null

	var ch: CharacterData = CharacterData.new()
	ch.id = char_name.to_lower().replace(" ", "_")
	ch.display_name = char_name
	ch.race_id = race_id
	ch.class_id = class_id
	ch.alignment_id = alignment_id
	ch.gender_id = gender_id
	ch.tags = race_tags
	ch.stats = initial_stats
	ch.unspent_bp = 0
	ch.class_change_count = 0
	ch.level = 1
	ch.exp = 0
	ch.life_state = CharacterData.LifeState.ALIVE

	var vit: int = ch.get_stat("vit")
	var init_mhp: int = maxi(10, calc_mhp_gain(race_id, class_id, vit, data_db) * 3)
	ch.mhp = init_mhp
	ch.chp = init_mhp
	ch.atk = maxi(1, ch.get_stat("str"))
	ch.dex = maxi(1, ch.get_stat("agi"))

	# 마법 계통 보유 시 SPEC-12 SpellSystem 기반 1레벨 초기 주문 습득 및 슬롯 초기화
	var spell_schools_raw: Variant = class_def.get("spell_schools", [])
	if spell_schools_raw is Array and not (spell_schools_raw as Array).is_empty():
		var sp_sys: SpellSystem = SpellSystem.new()
		var init_sp: Dictionary = sp_sys.apply_level_up_spells(ch, data_db)
		if (init_sp.get("updated_schools", []) as Array).is_empty():
			for school: Variant in (spell_schools_raw as Array):
				var school_id: String = String(school)
				if not school_id.is_empty():
					ch.set_spell_slot(school_id, 1, 2, 2)

	return ch


func get_required_exp_for_level(
	level: int,
	race_id: String,
	class_id: String,
	data_db: DataDB
) -> int:
	if level <= 1:
		return 0

	var base_exp: float = DEFAULT_EXP_BASE
	var growth_factor: float = DEFAULT_EXP_GROWTH

	if data_db != null and data_db.is_loaded():
		var table_id: String = ""
		var class_def: Dictionary = data_db.get_class_def(class_id)
		if not class_def.is_empty():
			table_id = String(class_def.get("exp_table_id", ""))
		if table_id.is_empty():
			var race_def: Dictionary = data_db.get_race(race_id)
			if not race_def.is_empty():
				table_id = String(race_def.get("exp_table_id", ""))

		if not table_id.is_empty():
			var gw: Dictionary = data_db.get_growth_weights()
			var exp_tables_raw: Variant = gw.get("exp_tables", {})
			if exp_tables_raw is Dictionary and (exp_tables_raw as Dictionary).has(table_id):
				var tbl: Dictionary = (exp_tables_raw as Dictionary)[table_id] as Dictionary
				base_exp = maxf(1.0, float(tbl.get("base", DEFAULT_EXP_BASE)))
				growth_factor = maxf(0.1, float(tbl.get("growth_factor", DEFAULT_EXP_GROWTH)))

	# Lv 1000+ 초고레벨에서도 int64 오버플로우 없이 단조 증가하는 누적 이차 곡선
	var n: float = float(level - 1)
	var required_f: float = base_exp * n * (1.0 + (n - 1.0) * 0.5 * growth_factor)
	if required_f >= float(MAX_SAFE_EXP):
		return MAX_SAFE_EXP
	return maxi(level - 1, int(round(required_f)))


func calc_mhp_gain(
	race_id: String,
	class_id: String,
	vit: int,
	data_db: DataDB
) -> int:
	var race_weight: float = 1.0
	var class_weight: float = 1.0
	var combo_mod: float = 1.0

	if data_db != null and data_db.is_loaded():
		var race_def: Dictionary = data_db.get_race(race_id)
		if not race_def.is_empty():
			race_weight = maxf(0.1, float(race_def.get("hp_weight", 1.0)))
		var class_def: Dictionary = data_db.get_class_def(class_id)
		if not class_def.is_empty():
			class_weight = maxf(0.1, float(class_def.get("hp_weight", 1.0)))
		combo_mod = maxf(0.1, data_db.get_hp_weight_modifier(race_id, class_id))

	var raw_gain: float = (DEFAULT_BASE_MHP_STEP + float(maxi(1, vit)) * VIT_MHP_SCALE) * race_weight * class_weight * combo_mod
	return maxi(1, int(round(raw_gain)))


func can_level_up(character: CharacterData, data_db: DataDB) -> bool:
	if character == null or not character.is_alive():
		return false
	var next_req: int = get_required_exp_for_level(
		character.level + 1,
		character.race_id,
		character.class_id,
		data_db
	)
	return character.exp >= next_req


func process_inn_level_up(character: CharacterData, data_db: DataDB) -> Dictionary:
	if character == null or not character.is_alive():
		return {
			"leveled_up": false,
			"levels_gained": 0,
			"bp_gained": 0,
			"mhp_gained": 0,
			"new_level": character.level if character != null else 1,
		}

	var bp_per_level: int = 1
	if data_db != null and data_db.is_loaded():
		var class_def: Dictionary = data_db.get_class_def(character.class_id)
		if not class_def.is_empty():
			bp_per_level = maxi(1, int(class_def.get("bp_per_level", 1)))

	var levels_gained: int = 0
	var bp_gained: int = 0
	var mhp_gained: int = 0

	while true:
		var next_req: int = get_required_exp_for_level(
			character.level + 1,
			character.race_id,
			character.class_id,
			data_db
		)
		if character.exp < next_req:
			break

		character.level += 1
		character.unspent_bp += bp_per_level
		var mhp_step: int = calc_mhp_gain(
			character.race_id,
			character.class_id,
			character.get_stat("vit"),
			data_db
		)
		character.mhp += mhp_step
		character.chp = character.mhp

		levels_gained += 1
		bp_gained += bp_per_level
		mhp_gained += mhp_step

	var newly_learned_spells: Array[String] = []
	if levels_gained > 0 and data_db != null and data_db.is_loaded():
		var sp_sys: SpellSystem = SpellSystem.new()
		var sp_res: Dictionary = sp_sys.apply_level_up_spells(character, data_db)
		newly_learned_spells = sp_res.get("newly_learned", []) as Array[String]

	return {
		"leveled_up": levels_gained > 0,
		"levels_gained": levels_gained,
		"bp_gained": bp_gained,
		"mhp_gained": mhp_gained,
		"new_level": character.level,
		"learned_spells": newly_learned_spells,
	}


func allocate_bp(
	character: CharacterData,
	stat_id: String,
	amount: int,
	data_db: DataDB
) -> bool:
	if character == null or amount <= 0:
		return false
	if not CharacterData.STAT_KEYS.has(stat_id):
		return false
	if character.unspent_bp < amount:
		return false

	var current_val: int = character.get_stat(stat_id)
	var cap_val: int = character.get_stat_cap(stat_id, data_db)
	if current_val + amount > cap_val:
		return false

	var new_val: int = current_val + amount
	character.stats[stat_id] = new_val
	character.unspent_bp -= amount

	# 레거시 전투 파생 스탯 동기화
	if stat_id == "str":
		character.atk = maxi(character.atk, new_val)
	elif stat_id == "agi":
		character.dex = maxi(character.dex, new_val)

	return true


func calc_mastery_bonus(
	level: int,
	unlock_lv: int,
	coeff: float,
	cap: Variant = null
) -> float:
	if level < unlock_lv:
		return 0.0
	var raw_val: float = sqrt(float(level - unlock_lv)) * coeff
	if cap != null:
		return minf(raw_val, float(cap))
	return raw_val


func apply_level_drain(
	character: CharacterData,
	levels_lost: int,
	data_db: DataDB
) -> Dictionary:
	if character == null:
		return {
			"changed": false,
			"old_level": 1,
			"new_level": 1,
			"levels_actually_lost": 0,
			"new_exp": 0,
			"mastery_unlocked": false,
			"mastery_bonus": 0.0,
		}

	var old_level: int = character.level
	var lost: int = maxi(0, levels_lost)
	var new_level: int = maxi(1, old_level - lost)
	character.level = new_level

	var min_exp: int = get_required_exp_for_level(
		new_level,
		character.race_id,
		character.class_id,
		data_db
	)
	character.exp = min_exp

	var mastery_eval: Dictionary = evaluate_class_mastery(character, data_db)
	return {
		"changed": new_level != old_level,
		"old_level": old_level,
		"new_level": new_level,
		"levels_actually_lost": old_level - new_level,
		"new_exp": character.exp,
		"mastery_unlocked": bool(mastery_eval.get("unlocked", false)),
		"mastery_bonus": float(mastery_eval.get("bonus", 0.0)),
	}


func evaluate_class_mastery(character: CharacterData, data_db: DataDB) -> Dictionary:
	var unlock_lv: int = 10
	var coeff: float = 2.5
	var cap: Variant = null

	if character != null and data_db != null and data_db.is_loaded():
		var class_def: Dictionary = data_db.get_class_def(character.class_id)
		if not class_def.is_empty():
			unlock_lv = int(class_def.get("mastery_unlock_lv", unlock_lv))
			var mastery_ids: Variant = class_def.get("mastery_skill_ids", [])
			if mastery_ids is Array and not (mastery_ids as Array).is_empty():
				var first_sk_id: String = String((mastery_ids as Array)[0])
				var sk_def: Dictionary = data_db.get_skill(first_sk_id)
				var mods: Variant = sk_def.get("modifiers", [])
				if mods is Array and not (mods as Array).is_empty() and (mods as Array)[0] is Dictionary:
					var m0: Dictionary = (mods as Array)[0] as Dictionary
					coeff = float(m0.get("coeff", coeff))
					if m0.has("cap") and m0["cap"] != null:
						cap = float(m0["cap"])

	var lv: int = character.level if character != null else 1
	var unlocked: bool = lv >= unlock_lv
	var bonus: float = calc_mastery_bonus(lv, unlock_lv, coeff, cap)
	return {
		"unlock_lv": unlock_lv,
		"unlocked": unlocked,
		"bonus": bonus,
	}
