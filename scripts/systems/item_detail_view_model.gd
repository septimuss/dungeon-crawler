class_name ItemDetailViewModel
extends RefCounted

## SPEC-18: 순수 RefCounted 장비 상세(2페이지) 및 Before/After 비교 바 뷰모델 (SceneTree 비의존).
## - Before / After 2행 비교 스냅샷(무기 vs 방어구·장신구 모드, 위저드리 역방향 AC 판정, 해제/양손 점유 처리)
## - Page 1: 시안 B 하이브리드 요약 칩(DataDB 동적 순회, 전체 가능 압축, MAX_INLINE_CHIPS 초과 배지) + 연금 제약 해제 인라인 직접 갱신 + 기본 성능
## - Page 2: CombatAffinityPanelUI 100% 공용 스키마(5대 속성, 학파 내성, StatusSystem.DISPLAY_STATUS_IDS 기반 상태이상, 16종족 배율)

const MAX_INLINE_CHIPS: int = 5

const RANGE_RANK: Dictionary = {
	"": 0,
	"-": 0,
	"S": 1,
	"M": 2,
	"L": 3,
}


## 장비 관리 하단 Before / After 2행 비교 바용 스냅샷을 계산한다.
static func build_compare_snapshot(
	slot_id: String,
	before_item: Dictionary,
	after_item: Dictionary,
	db: DataDB,
	before_def_override: Dictionary = {},
	after_def_override: Dictionary = {}
) -> Dictionary:
	var before_side: Dictionary = _build_compare_side(slot_id, before_item, db, before_def_override)
	var after_side: Dictionary = _build_compare_side(slot_id, after_item, db, after_def_override)

	var before_is_weapon: bool = bool(before_side.get("is_weapon", false))
	var after_is_weapon: bool = bool(after_side.get("is_weapon", false))
	var mode: String = "armor"
	if slot_id == "main_hand":
		mode = "weapon"
	elif slot_id == "sub_hand":
		if before_is_weapon or after_is_weapon:
			mode = "weapon"
		elif bool(before_side.get("is_two_handed_occupied", false)) and bool(after_side.get("is_empty", false)):
			mode = "weapon"
		else:
			mode = "armor"
	elif before_is_weapon or after_is_weapon:
		mode = "weapon"

	var can_compare: bool = (
		bool(before_side.get("is_identified", true))
		and bool(after_side.get("is_identified", true))
		and not bool(after_side.get("is_empty", false))
	)
	var verdicts: Dictionary = _compute_compare_verdicts(before_side, after_side, can_compare)

	return {
		"slot_id": slot_id,
		"mode": mode,
		"is_weapon_mode": mode == "weapon",
		"before": before_side,
		"after": after_side,
		"verdicts": verdicts,
	}


## 2페이지 공용 장비 상세 패널(EquipmentDetailPanelUI)용 정규화 뷰모델을 생성한다.
static func build_detail_model(
	item_entry: Dictionary,
	db: DataDB,
	item_def_override: Dictionary = {}
) -> Dictionary:
	var item_def: Dictionary = _resolve_item_def(item_entry, db, item_def_override)
	var item_id: String = String(item_entry.get("item_id", item_def.get("id", "")))
	var is_identified: bool = bool(item_entry.get("is_identified", item_entry.get("identified", true)))
	var is_cursed: bool = bool(item_entry.get("is_cursed_active", false)) or bool(item_def.get("is_cursed", false))
	var removed: Dictionary = PartyInventory.get_removed_restrictions(item_entry)
	var has_removed: bool = not removed.is_empty()

	var name_key: String = String(item_def.get("name_key", item_id))
	var unid_name_key: String = String(item_def.get("unidentified_name_key", name_key))
	var display_name_key: String = name_key if is_identified else unid_name_key

	var req_raw: Variant = item_def.get("equip_requirements", {})
	var req: Dictionary = req_raw as Dictionary if req_raw is Dictionary else {}
	var cs_raw: Variant = item_def.get("combat_stats", {})
	var cs: Dictionary = cs_raw as Dictionary if cs_raw is Dictionary else {}

	# Page 1: 장착 조건 (DataDB 동적 순회 + 시안 B 하이브리드 요약 칩 + 연금 인라인 해제)
	var conditions: Dictionary = {
		"classes": _build_condition_group(
			"classes",
			_get_sorted_db_entries(db, "classes"),
			req.get("allowed_classes", []),
			bool(removed.get("class", false))
		),
		"races": _build_condition_group(
			"races",
			_get_sorted_db_entries(db, "races"),
			req.get("allowed_races", []),
			bool(removed.get("race", false))
		),
		"genders": _build_condition_group(
			"genders",
			_get_sorted_db_entries(db, "genders"),
			req.get("allowed_genders", []),
			bool(removed.get("gender", false))
		),
		"alignments": _build_condition_group(
			"alignments",
			_get_sorted_db_entries(db, "alignments"),
			req.get("allowed_alignments", []),
			bool(removed.get("alignment", false))
		),
	}

	# Page 1: 기본 성능 및 연금 인라인 해제(main/sub -> type, range -> L)
	var type_unlocked: bool = bool(removed.get("main", false)) or bool(removed.get("sub", false))
	var type_key: String = (
		"UI_EQUIP_TYPE_MAIN_SUB_UNLOCKED"
		if type_unlocked
		else _resolve_type_key(item_def)
	)
	var range_unlocked: bool = bool(removed.get("range", false))
	var raw_range: String = String(cs.get("weapon_range", "")).strip_edges().to_upper()
	var range_text: String = "L" if range_unlocked else (raw_range if not raw_range.is_empty() else "-")
	var is_weapon: bool = _is_weapon_item(item_def)
	var dmg_min: int = maxi(0, int(cs.get("dmg_min", 0)))
	var dmg_max: int = maxi(0, int(cs.get("dmg_max", 0)))
	var accuracy: int = int(cs.get("hit_bonus", 0))
	var attack_rate: int = _resolve_attack_rate(item_def, cs, is_weapon)
	var ac_val: int = int(cs.get("ac_delta", 0))
	var lowered_ac: bool = bool(item_def.get("lowered_ac_ability", cs.get("lowered_ac_ability", false)))
	var status_rec_rate: float = float(
		item_def.get(
			"status_recovery_rate",
			cs.get("status_recovery_rate", cs.get("status_recovery_pct", 0.0))
		)
	)
	var turn_rec: int = int(
		item_def.get(
			"turn_recovery",
			cs.get("turn_recovery", cs.get("turn_hp_regen", 0))
		)
	)

	var use_spell_id: String = String(item_def.get("use_spell_id", "")).strip_edges()
	var use_spell_name_key: String = ""
	if not use_spell_id.is_empty():
		if db != null and db.is_loaded():
			var sp_def: Dictionary = db.get_spell(use_spell_id)
			use_spell_name_key = String(sp_def.get("name_key", use_spell_id))
		else:
			use_spell_name_key = use_spell_id

	var granted_skill_ids: Array[String] = []
	var granted_skill_name_keys: Array[String] = []
	var raw_skills: Variant = item_def.get("granted_skill_ids", [])
	if raw_skills is Array:
		for sk_raw: Variant in (raw_skills as Array):
			var sk_id: String = String(sk_raw).strip_edges()
			if sk_id.is_empty():
				continue
			granted_skill_ids.append(sk_id)
			if db != null and db.is_loaded():
				var sk_def: Dictionary = db.get_skill(sk_id)
				granted_skill_name_keys.append(String(sk_def.get("name_key", sk_id)))
			else:
				granted_skill_name_keys.append(sk_id)

	var page1_basic: Dictionary = {
		"conditions": conditions,
		"stats": {
			"type_key": type_key,
			"type_unlocked": type_unlocked,
			"range_text": range_text,
			"range_unlocked": range_unlocked,
			"is_weapon": is_weapon,
			"is_two_handed": bool(item_def.get("is_two_handed", false)),
			"accuracy": accuracy,
			"damage_min": dmg_min,
			"damage_max": dmg_max,
			"attack_rate": attack_rate,
			"ac": ac_val,
			"lowered_ac_ability": lowered_ac,
			"status_recovery_rate": status_rec_rate,
			"turn_recovery": turn_rec,
			"use_spell_id": use_spell_id,
			"use_spell_name_key": use_spell_name_key,
			"granted_skill_ids": granted_skill_ids,
			"granted_skill_name_keys": granted_skill_name_keys,
		},
	}

	# Page 2: CombatAffinityPanelUI 공용 포맷 (5대 속성, 학파 내성, DISPLAY_STATUS_IDS 상태이상, 16종족 배율)
	var page2_affinity: Dictionary = _build_page2_affinity(item_def, cs, db)

	return {
		"item_id": item_id,
		"instance_id": String(item_entry.get("instance_id", "")),
		"is_identified": is_identified,
		"is_cursed": is_cursed,
		"has_removed_restrictions": has_removed,
		"removed_restrictions": removed.duplicate(true),
		"display_name_key": display_name_key,
		"unidentified_name_key": unid_name_key,
		"page1_basic": page1_basic,
		"page2_affinity": page2_affinity,
	}


static func format_signed_int(val: int) -> String:
	if val > 0:
		return "+%d" % val
	return str(val)


static func format_damage_range(dmin: int, dmax: int) -> String:
	if dmin <= 0 and dmax <= 0:
		return "-"
	return "%d ~ %d" % [dmin, dmax]


## =========================================================
## 내부 비교 스냅샷 헬퍼
## =========================================================

static func _build_compare_side(
	slot_id: String,
	item_entry: Dictionary,
	db: DataDB,
	def_override: Dictionary
) -> Dictionary:
	var is_2h_occ: bool = _is_occupied_by_main_entry(item_entry)
	if is_2h_occ:
		return {
			"is_empty": false,
			"is_two_handed_occupied": true,
			"is_identified": true,
			"is_weapon": false,
			"type_key": "UI_EQUIP_COMPARE_2H_OCCUPIED",
			"type_unlocked": false,
			"range": "-",
			"range_unlocked": false,
			"accuracy": 0,
			"damage_min": 0,
			"damage_max": 0,
			"attack_rate": 0,
			"ac": 0,
			"turn_recovery": 0,
		}

	var item_def: Dictionary = _resolve_item_def(item_entry, db, def_override)
	if item_entry.is_empty() and item_def.is_empty():
		return {
			"is_empty": true,
			"is_two_handed_occupied": false,
			"is_identified": true,
			"is_weapon": false,
			"type_key": "UI_EQUIP_COMPARE_NONE",
			"type_unlocked": false,
			"range": "-",
			"range_unlocked": false,
			"accuracy": 0,
			"damage_min": 0,
			"damage_max": 0,
			"attack_rate": 0,
			"ac": 0,
			"turn_recovery": 0,
		}

	if item_def.is_empty():
		return {
			"is_empty": true,
			"is_two_handed_occupied": false,
			"is_identified": true,
			"is_weapon": false,
			"type_key": "UI_EQUIP_COMPARE_NONE",
			"type_unlocked": false,
			"range": "-",
			"range_unlocked": false,
			"accuracy": 0,
			"damage_min": 0,
			"damage_max": 0,
			"attack_rate": 0,
			"ac": 0,
			"turn_recovery": 0,
		}

	var is_identified: bool = bool(item_entry.get("is_identified", item_entry.get("identified", true)))
	var removed: Dictionary = PartyInventory.get_removed_restrictions(item_entry)
	var cs_raw: Variant = item_def.get("combat_stats", {})
	var cs: Dictionary = cs_raw as Dictionary if cs_raw is Dictionary else {}
	var is_weapon: bool = _is_weapon_item(item_def)
	var type_unlocked: bool = bool(removed.get("main", false)) or bool(removed.get("sub", false))
	var type_key: String = (
		"UI_EQUIP_TYPE_MAIN_SUB_UNLOCKED"
		if (type_unlocked and is_identified)
		else _resolve_type_key(item_def, slot_id)
	)
	var range_unlocked: bool = bool(removed.get("range", false))
	var raw_range: String = String(cs.get("weapon_range", "")).strip_edges().to_upper()
	var range_text: String = "L" if (range_unlocked and is_identified) else (raw_range if not raw_range.is_empty() else "-")
	var dmin: int = maxi(0, int(cs.get("dmg_min", 0)))
	var dmax: int = maxi(0, int(cs.get("dmg_max", 0)))
	var acc: int = int(cs.get("hit_bonus", 0))
	var rate: int = _resolve_attack_rate(item_def, cs, is_weapon)
	var ac_val: int = int(cs.get("ac_delta", 0))
	var turn_rec: int = int(
		item_def.get(
			"turn_recovery",
			cs.get("turn_recovery", cs.get("turn_hp_regen", 0))
		)
	)

	return {
		"is_empty": false,
		"is_two_handed_occupied": false,
		"is_identified": is_identified,
		"is_weapon": is_weapon,
		"type_key": type_key,
		"type_unlocked": type_unlocked and is_identified,
		"range": range_text,
		"range_unlocked": range_unlocked and is_identified,
		"accuracy": acc,
		"damage_min": dmin,
		"damage_max": dmax,
		"attack_rate": rate,
		"ac": ac_val,
		"turn_recovery": turn_rec,
	}


static func _compute_compare_verdicts(before: Dictionary, after: Dictionary, can_compare: bool) -> Dictionary:
	if not can_compare:
		return {
			"range": "same",
			"accuracy": "same",
			"damage": "same",
			"attack_rate": "same",
			"ac": "same",
			"turn_recovery": "same",
		}

	var b_range: int = int(RANGE_RANK.get(String(before.get("range", "-")), 0))
	var a_range: int = int(RANGE_RANK.get(String(after.get("range", "-")), 0))

	var b_dmg_avg: float = (float(before.get("damage_min", 0)) + float(before.get("damage_max", 0))) * 0.5
	var a_dmg_avg: float = (float(after.get("damage_min", 0)) + float(after.get("damage_max", 0))) * 0.5
	var dmg_verdict: String = "same"
	if a_dmg_avg > b_dmg_avg + 0.0001:
		dmg_verdict = "better"
	elif a_dmg_avg < b_dmg_avg - 0.0001:
		dmg_verdict = "worse"
	else:
		var b_dmax: int = int(before.get("damage_max", 0))
		var a_dmax: int = int(after.get("damage_max", 0))
		if a_dmax > b_dmax:
			dmg_verdict = "better"
		elif a_dmax < b_dmax:
			dmg_verdict = "worse"

	return {
		"range": _verdict_higher_better(b_range, a_range),
		"accuracy": _verdict_higher_better(int(before.get("accuracy", 0)), int(after.get("accuracy", 0))),
		"damage": dmg_verdict,
		"attack_rate": _verdict_higher_better(int(before.get("attack_rate", 0)), int(after.get("attack_rate", 0))),
		# 위저드리 역방향 AC: 수치가 낮을수록 방어력 향상 (better)
		"ac": _verdict_lower_better(int(before.get("ac", 0)), int(after.get("ac", 0))),
		"turn_recovery": _verdict_higher_better(int(before.get("turn_recovery", 0)), int(after.get("turn_recovery", 0))),
	}


static func _verdict_higher_better(before_v: int, after_v: int) -> String:
	if after_v > before_v:
		return "better"
	if after_v < before_v:
		return "worse"
	return "same"


static func _verdict_lower_better(before_v: int, after_v: int) -> String:
	if after_v < before_v:
		return "better"
	if after_v > before_v:
		return "worse"
	return "same"


static func _is_occupied_by_main_entry(entry: Dictionary) -> bool:
	if entry.is_empty():
		return false
	if bool(entry.get("is_two_handed_occupied", false)) or bool(entry.get("occupied_by_main", false)):
		return true
	return String(entry.get("instance_id", "")) == CharacterData.OCCUPIED_BY_MAIN_TOKEN


## =========================================================
## 내부 장착 조건 (시안 B: 하이브리드 요약 칩 + 동적 DataDB 순회)
## =========================================================

static func _get_sorted_db_entries(db: DataDB, category: String) -> Array[Dictionary]:
	var raw_list: Array[Dictionary] = []
	if db == null or not db.is_loaded():
		return raw_list
	match category:
		"classes":
			raw_list = db.get_all_classes()
		"races":
			raw_list = db.get_all_races()
		"genders":
			raw_list = db.get_all_genders()
		"alignments":
			raw_list = db.get_all_alignments()
	raw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	return raw_list


static func _build_condition_group(
	category: String,
	db_entries: Array[Dictionary],
	raw_allowed: Variant,
	is_unlocked: bool
) -> Dictionary:
	var req_ids: Array[String] = []
	var has_all_token: bool = false
	if raw_allowed is Array:
		for raw_v: Variant in (raw_allowed as Array):
			var s: String = String(raw_v).strip_edges()
			if s.is_empty():
				continue
			if s.to_lower() == "all":
				has_all_token = true
			elif not req_ids.has(s):
				req_ids.append(s)

	var total_count: int = db_entries.size()
	var unrestricted: bool = is_unlocked or req_ids.is_empty() or has_all_token
	var allowed_ids: Array[String] = []
	var allowed_entries: Array[Dictionary] = []
	var all_entries: Array[Dictionary] = []

	for def: Dictionary in db_entries:
		var eid: String = String(def.get("id", ""))
		var name_key: String = String(def.get("name_key", eid))
		var is_ok: bool = unrestricted or req_ids.has(eid)
		var entry_info: Dictionary = {
			"id": eid,
			"name_key": name_key,
			"allowed": is_ok,
			"unlocked": is_unlocked,
		}
		all_entries.append(entry_info)
		if is_ok:
			allowed_ids.append(eid)
			allowed_entries.append(entry_info)

	# DB가 비어 있는 엣지 케이스에서도 req_ids 손실 방지
	if total_count == 0 and not req_ids.is_empty():
		for rid: String in req_ids:
			var fallback_info: Dictionary = {
				"id": rid,
				"name_key": rid,
				"allowed": true,
				"unlocked": is_unlocked,
			}
			all_entries.append(fallback_info)
			allowed_ids.append(rid)
			allowed_entries.append(fallback_info)

	var mode: String = "all"
	if is_unlocked:
		mode = "unlocked_all"
	elif unrestricted or (total_count > 0 and allowed_ids.size() >= total_count):
		mode = "all"
	else:
		mode = "subset"

	var inline_entries: Array[Dictionary] = []
	var overflow_count: int = 0
	if mode == "subset":
		var cap: int = mini(MAX_INLINE_CHIPS, allowed_entries.size())
		for i: int in range(cap):
			inline_entries.append(allowed_entries[i])
		overflow_count = maxi(0, allowed_entries.size() - MAX_INLINE_CHIPS)

	return {
		"category": category,
		"mode": mode,
		"total_count": total_count,
		"allowed_ids": allowed_ids,
		"inline_entries": inline_entries,
		"overflow_count": overflow_count,
		"all_entries": all_entries,
	}


## =========================================================
## 내부 Page 2 공방·상성 스냅샷 생성 (CombatAffinityPanelUI 공용 스키마)
## =========================================================

static func _build_page2_affinity(item_def: Dictionary, cs: Dictionary, db: DataDB) -> Dictionary:
	var dmg_calc: DamageCalculator = DamageCalculator.new()

	# 1. 5대 속성 공방 대칭 (top-level 또는 combat_stats 병합 지원)
	var elem_atk_map: Dictionary = _merge_float_maps(item_def.get("element_atk", null), cs.get("element_atk", null))
	var elem_def_map: Dictionary = _merge_float_maps(item_def.get("element_def", null), cs.get("element_def", null))
	var elements_out: Array[Dictionary] = []
	for espec: Dictionary in StatusViewModel.ELEMENT_SPECS:
		var aliases: Array = espec["aliases"] as Array
		var atk_val: float = _sum_aliases(elem_atk_map, aliases)
		var def_val: float = _sum_aliases(elem_def_map, aliases)
		elements_out.append({
			"id": String(espec["id"]),
			"name_key": String(espec["name_key"]),
			"atk": atk_val,
			"def": def_val,
			"atk_pct": atk_val,
			"def_pct": def_val,
			"atk_muted": is_zero_approx(atk_val),
			"def_muted": is_zero_approx(def_val),
		})

	# 2. 스펠 학파 내성 (db.spell_schools 순서)
	var sp_res_map: Dictionary = _merge_float_maps(
		item_def.get("spell_resist", item_def.get("spell_resists", null)),
		cs.get("spell_resist", cs.get("spell_resists", null))
	)
	var spell_resists_out: Array[Dictionary] = []
	var school_defs: Array[Dictionary] = []
	if db != null and db.is_loaded():
		school_defs = db.get_all_spell_schools()
		school_defs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return String(a.get("id", "")) < String(b.get("id", ""))
		)
	for sc_def: Dictionary in school_defs:
		var sc_id: String = String(sc_def.get("id", ""))
		var r_key: String = String(sc_def.get("resist_key", sc_id)).to_lower()
		var val: float = float(sp_res_map.get(sc_id.to_lower(), 0.0))
		if r_key != sc_id.to_lower():
			val += float(sp_res_map.get(r_key, 0.0))
		val += float(sp_res_map.get("all", 0.0))
		spell_resists_out.append({
			"id": sc_id,
			"school_id": sc_id,
			"name_key": String(sc_def.get("name_key", sc_id)),
			"value": val,
			"resist_pct": val,
			"is_muted": is_zero_approx(val),
		})

	# 3. 9대 상태이상 공방 대칭 (StatusSystem.DISPLAY_STATUS_IDS 단일 진실 공급원)
	var st_inf_map: Dictionary = _merge_float_maps(item_def.get("status_inflict", null), cs.get("status_inflict", null))
	var sp_inf_map: Dictionary = _merge_float_maps(item_def.get("special_inflict", null), cs.get("special_inflict", null))
	var st_res_map: Dictionary = _merge_float_maps(item_def.get("status_resist", null), cs.get("status_resist", null))
	var sp_res_status_map: Dictionary = _merge_float_maps(item_def.get("special_resist", null), cs.get("special_resist", null))
	var status_rows_out: Array[Dictionary] = []
	for st_spec: Dictionary in StatusSystem.get_display_status_specs(StatusSystem.DISPLAY_STATUS_IDS):
		var st_id: String = String(st_spec["id"])
		var aliases: Array = st_spec["aliases"] as Array
		var inf_val: float = _sum_aliases(st_inf_map, aliases) + _sum_aliases(sp_inf_map, aliases)
		var res_val: float = _sum_aliases(st_res_map, aliases) + _sum_aliases(sp_res_status_map, aliases) + float(st_res_map.get("all", 0.0))
		status_rows_out.append({
			"id": st_id,
			"name_key": String(st_spec["name_key"]),
			"values": [inf_val, res_val],
			"inflict_pct": inf_val,
			"resist_pct": res_val,
			"inflict_muted": is_zero_approx(inf_val),
			"resist_muted": is_zero_approx(res_val),
		})

	# 4. 16종족 공격 배율 (top-level race_multipliers 또는 combat_stats.race_mult 지원)
	var race_raw_map: Dictionary = {}
	for candidate_raw: Variant in [cs.get("race_mult", null), cs.get("race_multipliers", null), item_def.get("race_mult", null), item_def.get("race_multipliers", null)]:
		if candidate_raw is Dictionary:
			for rk: Variant in (candidate_raw as Dictionary).keys():
				race_raw_map[String(rk).to_lower()] = (candidate_raw as Dictionary)[rk]

	var race_mults_out: Array[Dictionary] = []
	for r_spec: Dictionary in StatusViewModel.MONSTER_RACE_SPECS:
		var r_id: String = String(r_spec["id"])
		var resolved: Dictionary = StatusViewModel._resolve_race_multiplier(
			race_raw_map.get(r_id, null),
			0,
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
		"elements": elements_out,
		"spell_resists": spell_resists_out,
		"status_rows": status_rows_out,
		"race_multipliers": race_mults_out,
	}


## =========================================================
## 공용 내부 헬퍼
## =========================================================

static func _resolve_item_def(item_entry: Dictionary, db: DataDB, override_def: Dictionary) -> Dictionary:
	if not override_def.is_empty():
		return override_def
	var item_id: String = String(item_entry.get("item_id", "")).strip_edges()
	if not item_id.is_empty() and db != null and db.is_loaded() and db.has_item(item_id):
		return db.get_item(item_id)
	return {}


static func _is_weapon_item(item_def: Dictionary) -> bool:
	if item_def.is_empty():
		return false
	var raw_tags: Variant = item_def.get("tags", [])
	if raw_tags is Array:
		var tags_arr: Array = raw_tags as Array
		if tags_arr.has("weapon"):
			return true
		if tags_arr.has("shield"):
			return false
	var cs_raw: Variant = item_def.get("combat_stats", {})
	if cs_raw is Dictionary:
		var cs: Dictionary = cs_raw as Dictionary
		if int(cs.get("dmg_max", 0)) > 0 or int(cs.get("dmg_min", 0)) > 0:
			return true
	return String(item_def.get("slot_type", "")) == "main_hand"


static func _resolve_attack_rate(item_def: Dictionary, cs: Dictionary, is_weapon: bool) -> int:
	if cs.has("attack_rate"):
		return maxi(0, int(cs["attack_rate"]))
	if item_def.has("attack_rate"):
		return maxi(0, int(item_def["attack_rate"]))
	var hits_add: int = int(cs.get("hits_add", 0))
	if is_weapon:
		return maxi(1, 1 + hits_add)
	return maxi(0, hits_add)


static func _resolve_type_key(item_def: Dictionary, fallback_slot: String = "") -> String:
	if item_def.is_empty():
		return "UI_EQUIP_COMPARE_NONE"
	if bool(item_def.get("is_two_handed", false)):
		return "UI_EQUIP_TYPE_TWO_HANDED"
	var slot_type: String = String(item_def.get("slot_type", fallback_slot))
	match slot_type:
		"main_hand":
			return "UI_EQUIP_TYPE_MAIN_WEAPON"
		"sub_hand":
			var raw_tags: Variant = item_def.get("tags", [])
			if raw_tags is Array and (raw_tags as Array).has("shield"):
				return "UI_EQUIP_TYPE_SHIELD"
			if not _is_weapon_item(item_def):
				return "UI_EQUIP_TYPE_SHIELD"
			return "UI_EQUIP_TYPE_SUB_WEAPON"
		"head":
			return "UI_EQUIP_TYPE_HEAD"
		"body":
			return "UI_EQUIP_TYPE_BODY"
		"arms":
			return "UI_EQUIP_TYPE_ARMS"
		"feet":
			return "UI_EQUIP_TYPE_FEET"
		"accessory", "accessory_1", "accessory_2":
			return "UI_EQUIP_TYPE_ACCESSORY"
	return EquipmentSystem.get_slot_name_key(slot_type)


static func _merge_float_maps(primary: Variant, secondary: Variant) -> Dictionary:
	var out: Dictionary = {}
	for src_raw: Variant in [secondary, primary]:
		if src_raw is Dictionary:
			var src: Dictionary = src_raw as Dictionary
			for k: Variant in src.keys():
				var ks: String = String(k).strip_edges().to_lower()
				if not ks.is_empty():
					out[ks] = float(out.get(ks, 0.0)) + float(src[k])
	return out


static func _sum_aliases(src: Dictionary, aliases: Array) -> float:
	var total: float = 0.0
	for a_raw: Variant in aliases:
		var k: String = String(a_raw).to_lower()
		if src.has(k):
			total += float(src[k])
	return total
