class_name DataDB
extends RefCounted

## 세계관 비의존 추상 마스터 데이터 DB.
## res://data/master/*.json 7개 테이블을 로드하여 O(1) ID 조회 및 참조 무결성 검증을 제공한다.
## SceneTree에 의존하지 않는 순수 RefCounted 클래스로, 헤드리스 단위 테스트에서 독립 실행 가능하다.

const DEFAULT_BASE_DIR: String = "res://data/master"
const STAT_KEYS: Array[String] = ["str", "int", "pie", "vit", "agi", "luc"]
const VALID_TIER_TAGS: Array[String] = ["basic", "advanced"]
const VALID_SKILL_KINDS: Array[String] = ["PASSIVE", "ACTIVE", "REACTION"]
const VALID_TRIGGER_PHASES: Array[String] = [
	"on_stat_calc",
	"on_battle_start",
	"on_command_select",
	"on_before_attack",
	"on_damage_calc",
	"on_after_hit",
	"on_receive_hit",
	"on_turn_end",
]
const VALID_PRIORITY_TIERS: Array[String] = ["QUICK", "BARRIER", "NORMAL", "SLOW"]
const VALID_TARGET_SCOPES: Array[String] = [
	"self",
	"ally_single",
	"ally_all",
	"enemy_single",
	"enemy_all",
	"enemy_group",
]
const VALID_COST_TYPES: Array[String] = [
	"none",
	"hp_flat",
	"hp_pct",
	"level_drain",
	"uses_per_battle",
	"spell_slot",
]
const VALID_CONDITION_TYPES: Array[String] = [
	"is_innocent",
	"has_tag",
	"is_front_row",
	"is_back_row",
	"hp_below_pct",
	"is_hidden",
	"target_has_status",
	"equip_tag",
]
const VALID_MODIFIER_OPS: Array[String] = [
	"ac_add",
	"hits_add",
	"hit_rate_add",
	"resist_add",
	"element_atk_add",
	"element_def_add",
	"race_mult_step",
	"phys_dmg_mult_pct",
	"spell_dmg_mult_pct",
	"dmg_taken_mult_pct",
	"extra_attack_chance",
	"counter_attack_chance",
	"barrier_stack_grant",
	"status_inflict_add",
	"range_override",
	"unlock_command",
	"turn_hp_regen",
	"allow_dual_wield",
	"ignore_curse_penalty",
]
const VALID_FORMULAS: Array[String] = ["flat", "linear_lv", "sqrt_lv", "stat_ratio"]
const VALID_STACK_MODES: Array[String] = ["add", "mult", "max", "override"]
const VALID_SPELL_USABLE_IN: Array[String] = ["combat", "camp"]
const VALID_SPELL_TARGET_SCOPES: Array[String] = [
	"self",
	"single_ally",
	"all_allies",
	"single_enemy",
	"all_enemies",
	"enemy_group",
]
const VALID_SPELL_EFFECT_TYPES: Array[String] = [
	"element_damage",
	"hp_heal",
	"status_inflict",
	"status_cure",
	"revive",
	"buff_debuff",
	"barrier_grant",
	"summon",
	"guaranteed_flee",
]
const VALID_ITEM_CATEGORIES: Array[String] = ["equipment", "consumable", "material", "key_item"]
const VALID_ITEM_SLOT_TYPES: Array[String] = [
	"main_hand",
	"sub_hand",
	"head",
	"body",
	"arms",
	"feet",
	"accessory",
]
const VALID_WEAPON_RANGES: Array[String] = ["S", "M", "L"]

var _races: Dictionary = {}
var _classes: Dictionary = {}
var _skills: Dictionary = {}
var _spell_schools: Dictionary = {}
var _spells: Dictionary = {}
var _items: Dictionary = {}
var _alignments: Dictionary = {}
var _genders: Dictionary = {}
var _growth_weights: Dictionary = {}
var _monsters_combat: Dictionary = {}
var _audio: Dictionary = {}
var _vfx: Dictionary = {}
var _vfx_duplicate_ids: Array[String] = []
var _is_loaded: bool = false


func is_loaded() -> bool:
	return _is_loaded


func clear() -> void:
	_races.clear()
	_classes.clear()
	_skills.clear()
	_spell_schools.clear()
	_spells.clear()
	_items.clear()
	_alignments.clear()
	_genders.clear()
	_growth_weights.clear()
	_monsters_combat.clear()
	_audio.clear()
	_vfx.clear()
	_vfx_duplicate_ids.clear()
	_is_loaded = false


func load_all(base_dir: String = DEFAULT_BASE_DIR) -> Error:
	clear()
	var dir_prefix: String = base_dir.trim_suffix("/")

	var err: Error = _load_items_table("%s/alignments.json" % dir_prefix, _alignments)
	if err != OK:
		return err

	err = _load_items_table("%s/genders.json" % dir_prefix, _genders)
	if err != OK:
		return err

	err = _load_items_table("%s/skills.json" % dir_prefix, _skills)
	if err != OK:
		return err

	err = _load_items_table("%s/spell_schools.json" % dir_prefix, _spell_schools)
	if err != OK:
		return err

	err = _load_items_table("%s/spells.json" % dir_prefix, _spells)
	if err != OK:
		return err

	err = _load_items_table("%s/races.json" % dir_prefix, _races)
	if err != OK:
		return err

	err = _load_items_table("%s/classes.json" % dir_prefix, _classes)
	if err != OK:
		return err

	err = _load_items_table("%s/monsters_combat.json" % dir_prefix, _monsters_combat)
	if err != OK:
		return err

	err = _load_items_table("%s/items.json" % dir_prefix, _items)
	if err != OK:
		return err

	var gw_doc: Variant = _parse_json_file("%s/growth_weights.json" % dir_prefix)
	if not (gw_doc is Dictionary):
		return ERR_PARSE_ERROR
	_growth_weights = (gw_doc as Dictionary).duplicate(true)

	var audio_doc: Variant = _parse_json_file("%s/audio.json" % dir_prefix)
	if not (audio_doc is Dictionary):
		return ERR_PARSE_ERROR
	_audio = (audio_doc as Dictionary).duplicate(true)

	err = _load_vfx_table("%s/vfx.json" % dir_prefix)
	if err != OK:
		return err

	_is_loaded = true
	return OK


## 인메모리 테이블 직접 주입 (단위 테스트 및 동적 검증용).
func load_from_dicts(tables: Dictionary) -> void:
	clear()
	_index_raw_table(tables.get("alignments", []), _alignments)
	_index_raw_table(tables.get("genders", []), _genders)
	_index_raw_table(tables.get("skills", []), _skills)
	_index_raw_table(tables.get("spell_schools", []), _spell_schools)
	_index_raw_table(tables.get("spells", []), _spells)
	_index_raw_table(tables.get("races", []), _races)
	_index_raw_table(tables.get("classes", []), _classes)
	_index_raw_table(tables.get("monsters_combat", []), _monsters_combat)
	_index_raw_table(tables.get("items", []), _items)
	var gw_raw: Variant = tables.get("growth_weights", {})
	if gw_raw is Dictionary:
		_growth_weights = (gw_raw as Dictionary).duplicate(true)
	var audio_raw: Variant = tables.get("audio", {})
	if audio_raw is Dictionary:
		_audio = (audio_raw as Dictionary).duplicate(true)
	_index_vfx_entries(tables.get("vfx", []))
	_is_loaded = true


func get_race(id: String) -> Dictionary:
	return _lookup(_races, "races", id)


func get_class_def(id: String) -> Dictionary:
	return _lookup(_classes, "classes", id)


func get_skill(id: String) -> Dictionary:
	return _lookup(_skills, "skills", id)


func get_spell_school(id: String) -> Dictionary:
	return _lookup(_spell_schools, "spell_schools", id)


func get_spell(id: String) -> Dictionary:
	return _lookup(_spells, "spells", id)


func get_spells_by_school_tier(school_id: String, tier: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Variant in _spells.values():
		if value is Dictionary:
			var sp: Dictionary = value as Dictionary
			if String(sp.get("school_id", "")) == school_id and int(sp.get("tier", 0)) == tier:
				result.append(sp)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	return result


func get_alignment(id: String) -> Dictionary:
	return _lookup(_alignments, "alignments", id)


func get_gender(id: String) -> Dictionary:
	return _lookup(_genders, "genders", id)


func get_monster_combat(id: String) -> Dictionary:
	return _lookup(_monsters_combat, "monsters_combat", id)


func get_item(id: String) -> Dictionary:
	return _lookup(_items, "items", id)


func has_item(id: String) -> bool:
	return _items.has(id)


func get_growth_weights() -> Dictionary:
	return _growth_weights


func get_audio_config() -> Dictionary:
	return _audio


func get_audio_default(key: String) -> String:
	var defs: Variant = _audio.get("defaults", {})
	if defs is Dictionary and (defs as Dictionary).has(key):
		return String((defs as Dictionary)[key]).strip_edges()
	return ""


func get_bgm_path(bgm_id: String) -> String:
	var bgm_tbl: Variant = _audio.get("bgm", {})
	if bgm_tbl is Dictionary and (bgm_tbl as Dictionary).has(bgm_id):
		return String((bgm_tbl as Dictionary)[bgm_id]).strip_edges()
	return ""


func get_sfx_path(sfx_id: String) -> String:
	var sfx_tbl: Variant = _audio.get("sfx", {})
	if sfx_tbl is Dictionary and (sfx_tbl as Dictionary).has(sfx_id):
		return String((sfx_tbl as Dictionary)[sfx_id]).strip_edges()
	return ""


func has_bgm(bgm_id: String) -> bool:
	var bgm_tbl: Variant = _audio.get("bgm", {})
	return bgm_tbl is Dictionary and (bgm_tbl as Dictionary).has(bgm_id)


func has_sfx(sfx_id: String) -> bool:
	var sfx_tbl: Variant = _audio.get("sfx", {})
	return sfx_tbl is Dictionary and (sfx_tbl as Dictionary).has(sfx_id)


func get_vfx(vfx_id: String) -> Dictionary:
	return _lookup(_vfx, "vfx", vfx_id)


func has_vfx(vfx_id: String) -> bool:
	return _vfx.has(vfx_id)


func get_all_vfx() -> Array[Dictionary]:
	return _values_as_array(_vfx)


func get_exp_table(table_id: String) -> Dictionary:
	var exp_tables: Variant = _growth_weights.get("exp_tables", {})
	if exp_tables is Dictionary and (exp_tables as Dictionary).has(table_id):
		var entry: Variant = (exp_tables as Dictionary)[table_id]
		if entry is Dictionary:
			return entry as Dictionary
	push_warning("DataDB: 존재하지 않는 EXP 테이블 ID입니다: '%s'" % table_id)
	return {}


func get_hp_weight_modifier(race_id: String, class_id: String) -> float:
	var modifiers: Variant = _growth_weights.get("race_class_hp_modifiers", {})
	if modifiers is Dictionary:
		var combo_key: String = "%s:%s" % [race_id, class_id]
		if (modifiers as Dictionary).has(combo_key):
			return float((modifiers as Dictionary)[combo_key])
	return 1.0


func get_all_races() -> Array[Dictionary]:
	return _values_as_array(_races)


func get_all_classes() -> Array[Dictionary]:
	return _values_as_array(_classes)


func get_all_skills() -> Array[Dictionary]:
	return _values_as_array(_skills)


func get_all_spell_schools() -> Array[Dictionary]:
	return _values_as_array(_spell_schools)


func get_all_spells() -> Array[Dictionary]:
	return _values_as_array(_spells)


func get_all_alignments() -> Array[Dictionary]:
	return _values_as_array(_alignments)


func get_all_genders() -> Array[Dictionary]:
	return _values_as_array(_genders)


func get_all_monsters_combat() -> Array[Dictionary]:
	return _values_as_array(_monsters_combat)


func get_all_items() -> Array[Dictionary]:
	return _values_as_array(_items)


## 전체 마스터 테이블의 스키마 필수 키 및 참조 무결성을 검증하고 에러 목록을 반환한다 (0건이면 정상).
func validate_all() -> Array[String]:
	var errors: Array[String] = []

	_validate_alignments(errors)
	_validate_genders(errors)
	_validate_skills(errors)
	_validate_spell_schools(errors)
	_validate_spells(errors)
	_validate_races(errors)
	_validate_classes(errors)
	_validate_monsters_combat(errors)
	_validate_items(errors)
	_validate_growth_weights(errors)
	_validate_audio(errors)
	_validate_vfx(errors)

	return errors


func _validate_alignments(errors: Array[String]) -> void:
	for id: Variant in _alignments.keys():
		var entry: Dictionary = _alignments[id] as Dictionary
		_require_non_empty_string(entry, "id", "alignments[%s]" % str(id), errors)
		_require_non_empty_string(entry, "name_key", "alignments[%s]" % str(id), errors)
		_require_non_empty_string(entry, "short_key", "alignments[%s]" % str(id), errors)


func _validate_genders(errors: Array[String]) -> void:
	for id: Variant in _genders.keys():
		var entry: Dictionary = _genders[id] as Dictionary
		_require_non_empty_string(entry, "id", "genders[%s]" % str(id), errors)
		_require_non_empty_string(entry, "name_key", "genders[%s]" % str(id), errors)


func _validate_skills(errors: Array[String]) -> void:
	for id: Variant in _skills.keys():
		var ctx: String = "skills[%s]" % str(id)
		var entry: Dictionary = _skills[id] as Dictionary
		_require_non_empty_string(entry, "id", ctx, errors)
		_require_non_empty_string(entry, "name_key", ctx, errors)
		_require_non_empty_string(entry, "desc_key", ctx, errors)
		_require_non_empty_string(entry, "kind", ctx, errors)
		_require_non_empty_string(entry, "trigger_phase", ctx, errors)

		var kind_val: String = String(entry.get("kind", ""))
		if not kind_val.is_empty() and not VALID_SKILL_KINDS.has(kind_val):
			errors.append("%s: invalid kind '%s' (expected %s)." % [ctx, kind_val, str(VALID_SKILL_KINDS)])

		var phase_val: String = String(entry.get("trigger_phase", ""))
		if not phase_val.is_empty() and not VALID_TRIGGER_PHASES.has(phase_val):
			errors.append("%s: invalid trigger_phase '%s' (expected %s)." % [ctx, phase_val, str(VALID_TRIGGER_PHASES)])

		if entry.has("priority_tier") and not String(entry.get("priority_tier", "")).is_empty():
			var pt_val: String = String(entry.get("priority_tier", ""))
			if not VALID_PRIORITY_TIERS.has(pt_val):
				errors.append("%s: invalid priority_tier '%s'." % [ctx, pt_val])

		if entry.has("target_scope") and not String(entry.get("target_scope", "")).is_empty():
			var ts_val: String = String(entry.get("target_scope", ""))
			if not VALID_TARGET_SCOPES.has(ts_val):
				errors.append("%s: invalid target_scope '%s'." % [ctx, ts_val])

		if not entry.has("unlock_lv"):
			errors.append("%s: missing required key 'unlock_lv'." % ctx)

		# cost 검증 (S07)
		var cost_raw: Variant = entry.get("cost", null)
		if not (cost_raw is Dictionary):
			errors.append("%s: missing or invalid 'cost' dictionary." % ctx)
		else:
			var cost_dict: Dictionary = cost_raw as Dictionary
			var cost_type: String = String(cost_dict.get("type", ""))
			if cost_type.is_empty() or not VALID_COST_TYPES.has(cost_type):
				errors.append("%s.cost: invalid cost.type '%s' (expected %s)." % [ctx, cost_type, str(VALID_COST_TYPES)])

		# conditions 검증 (S06)
		var conds_raw: Variant = entry.get("conditions", null)
		if not (conds_raw is Array):
			errors.append("%s: missing or invalid 'conditions' array." % ctx)
		else:
			var c_idx: int = 0
			for raw_cond: Variant in (conds_raw as Array):
				var c_ctx: String = "%s.conditions[%d]" % [ctx, c_idx]
				if not (raw_cond is Dictionary):
					errors.append("%s: condition must be a Dictionary." % c_ctx)
				else:
					var cond_type: String = String((raw_cond as Dictionary).get("type", ""))
					if cond_type.is_empty() or not VALID_CONDITION_TYPES.has(cond_type):
						errors.append("%s: invalid condition type '%s'." % [c_ctx, cond_type])
				c_idx += 1

		# modifiers 검증 (S03, S04, S05)
		if not entry.has("modifiers") or not (entry["modifiers"] is Array):
			errors.append("%s: missing or invalid 'modifiers' array." % ctx)
		else:
			var m_idx: int = 0
			for raw_mod: Variant in (entry["modifiers"] as Array):
				var m_ctx: String = "%s.modifiers[%d]" % [ctx, m_idx]
				if not (raw_mod is Dictionary):
					errors.append("%s: modifier must be a Dictionary." % m_ctx)
				else:
					var mod: Dictionary = raw_mod as Dictionary
					var op_val: String = String(mod.get("op", ""))
					if op_val.is_empty() or not VALID_MODIFIER_OPS.has(op_val):
						errors.append("%s: invalid modifier op '%s'." % [m_ctx, op_val])
					var formula_val: String = String(mod.get("formula", ""))
					if formula_val.is_empty() or not VALID_FORMULAS.has(formula_val):
						errors.append("%s: invalid modifier formula '%s'." % [m_ctx, formula_val])
					if formula_val == "stat_ratio":
						var st_id: String = String(mod.get("stat_id", ""))
						if not STAT_KEYS.has(st_id):
							errors.append("%s: formula 'stat_ratio' requires valid stat_id (got '%s')." % [m_ctx, st_id])
					var stack_val: String = String(mod.get("stack_mode", ""))
					if stack_val.is_empty() or not VALID_STACK_MODES.has(stack_val):
						errors.append("%s: invalid modifier stack_mode '%s'." % [m_ctx, stack_val])
				m_idx += 1


func _validate_races(errors: Array[String]) -> void:
	var exp_tables: Dictionary = _get_exp_tables_dict()

	for id: Variant in _races.keys():
		var ctx: String = "races[%s]" % str(id)
		var entry: Dictionary = _races[id] as Dictionary
		_require_non_empty_string(entry, "id", ctx, errors)
		_require_non_empty_string(entry, "name_key", ctx, errors)
		_require_non_empty_string(entry, "exp_table_id", ctx, errors)

		if not entry.has("base_ac"):
			errors.append("%s: missing required key 'base_ac'." % ctx)
		if not entry.has("hp_weight"):
			errors.append("%s: missing required key 'hp_weight'." % ctx)

		_validate_stat_block(entry.get("base_stats", null), "%s.base_stats" % ctx, errors)
		_validate_stat_block(entry.get("max_increase_stats", null), "%s.max_increase_stats" % ctx, errors)

		if not entry.has("tags") or not (entry["tags"] is Array):
			errors.append("%s: missing or invalid 'tags' array." % ctx)

		if not entry.has("passive_skill_ids") or not (entry["passive_skill_ids"] is Array):
			errors.append("%s: missing or invalid 'passive_skill_ids' array." % ctx)
		else:
			for raw_skill_id: Variant in (entry["passive_skill_ids"] as Array):
				var sk_id: String = String(raw_skill_id)
				if not _skills.has(sk_id):
					errors.append("%s: passive_skill_ids references unknown skill '%s'." % [ctx, sk_id])

		var exp_id: String = String(entry.get("exp_table_id", ""))
		if not exp_id.is_empty() and not exp_tables.is_empty() and not exp_tables.has(exp_id):
			errors.append("%s: exp_table_id '%s' not found in growth_weights.exp_tables." % [ctx, exp_id])


func _validate_classes(errors: Array[String]) -> void:
	var exp_tables: Dictionary = _get_exp_tables_dict()

	for id: Variant in _classes.keys():
		var ctx: String = "classes[%s]" % str(id)
		var entry: Dictionary = _classes[id] as Dictionary
		_require_non_empty_string(entry, "id", ctx, errors)
		_require_non_empty_string(entry, "name_key", ctx, errors)
		_require_non_empty_string(entry, "tier_tag", ctx, errors)
		_require_non_empty_string(entry, "exp_table_id", ctx, errors)

		var tier_tag: String = String(entry.get("tier_tag", ""))
		if not tier_tag.is_empty() and not VALID_TIER_TAGS.has(tier_tag):
			errors.append("%s: invalid tier_tag '%s' (expected 'basic' or 'advanced')." % [ctx, tier_tag])

		var req_stats_raw: Variant = entry.get("req_stats", null)
		if not (req_stats_raw is Dictionary):
			errors.append("%s: missing or invalid 'req_stats' dictionary." % ctx)
		else:
			var req_stats: Dictionary = req_stats_raw as Dictionary
			if tier_tag == "basic" and not req_stats.is_empty():
				errors.append("%s: basic tier class must have empty 'req_stats' (got %s)." % [ctx, str(req_stats)])
			for stat_key: Variant in req_stats.keys():
				if not STAT_KEYS.has(String(stat_key)):
					errors.append("%s.req_stats: unknown stat key '%s'." % [ctx, String(stat_key)])

		# allowed_alignments
		if not entry.has("allowed_alignments") or not (entry["allowed_alignments"] is Array):
			errors.append("%s: missing or invalid 'allowed_alignments' array." % ctx)
		else:
			for raw_align: Variant in (entry["allowed_alignments"] as Array):
				var align_id: String = String(raw_align)
				if align_id != "all" and not _alignments.has(align_id):
					errors.append("%s: allowed_alignments references unknown alignment '%s'." % [ctx, align_id])

		# allowed_genders
		if not entry.has("allowed_genders") or not (entry["allowed_genders"] is Array):
			errors.append("%s: missing or invalid 'allowed_genders' array." % ctx)
		else:
			for raw_gender: Variant in (entry["allowed_genders"] as Array):
				var gender_id: String = String(raw_gender)
				if gender_id != "all" and not _genders.has(gender_id):
					errors.append("%s: allowed_genders references unknown gender '%s'." % [ctx, gender_id])

		# base_skill_ids & mastery_skill_ids
		for field_name: String in ["base_skill_ids", "mastery_skill_ids"]:
			if not entry.has(field_name) or not (entry[field_name] is Array):
				errors.append("%s: missing or invalid '%s' array." % [ctx, field_name])
			else:
				for raw_sk: Variant in (entry[field_name] as Array):
					var sk_id: String = String(raw_sk)
					if not _skills.has(sk_id):
						errors.append("%s: %s references unknown skill '%s'." % [ctx, field_name, sk_id])

		var exp_id: String = String(entry.get("exp_table_id", ""))
		if not exp_id.is_empty() and not exp_tables.is_empty() and not exp_tables.has(exp_id):
			errors.append("%s: exp_table_id '%s' not found in growth_weights.exp_tables." % [ctx, exp_id])

		# spell_schools 참조 무결성 (spell_schools 테이블 로드 시)
		if entry.has("spell_schools") and entry["spell_schools"] is Array and not _spell_schools.is_empty():
			for raw_sc: Variant in (entry["spell_schools"] as Array):
				var sc_id: String = String(raw_sc)
				if not sc_id.is_empty() and not _spell_schools.has(sc_id):
					errors.append("%s: spell_schools references unknown spell_school '%s'." % [ctx, sc_id])


func _validate_spell_schools(errors: Array[String]) -> void:
	for id: Variant in _spell_schools.keys():
		var ctx: String = "spell_schools[%s]" % str(id)
		var entry: Dictionary = _spell_schools[id] as Dictionary
		_require_non_empty_string(entry, "id", ctx, errors)
		_require_non_empty_string(entry, "name_key", ctx, errors)
		_require_non_empty_string(entry, "primary_stat", ctx, errors)
		_require_non_empty_string(entry, "resist_key", ctx, errors)
		var ps: String = String(entry.get("primary_stat", ""))
		if not ps.is_empty() and not STAT_KEYS.has(ps):
			errors.append("%s: invalid primary_stat '%s' (expected one of %s)." % [ctx, ps, str(STAT_KEYS)])


func _validate_spells(errors: Array[String]) -> void:
	for id: Variant in _spells.keys():
		var ctx: String = "spells[%s]" % str(id)
		var entry: Dictionary = _spells[id] as Dictionary
		_require_non_empty_string(entry, "id", ctx, errors)
		_require_non_empty_string(entry, "name_key", ctx, errors)
		_require_non_empty_string(entry, "desc_key", ctx, errors)
		_require_non_empty_string(entry, "school_id", ctx, errors)
		_require_non_empty_string(entry, "target_scope", ctx, errors)
		_require_non_empty_string(entry, "effect_type", ctx, errors)

		var sc_id: String = String(entry.get("school_id", ""))
		if not sc_id.is_empty() and not _spell_schools.has(sc_id):
			errors.append("%s: school_id references unknown spell_school '%s'." % [ctx, sc_id])

		var tier: int = int(entry.get("tier", 0))
		if tier < 1 or tier > 7:
			errors.append("%s: invalid tier %d (expected 1..7)." % [ctx, tier])

		var usable_raw: Variant = entry.get("usable_in", null)
		if not (usable_raw is Array) or (usable_raw as Array).is_empty():
			errors.append("%s: missing or empty 'usable_in' array." % ctx)
		else:
			for raw_u: Variant in (usable_raw as Array):
				var u_val: String = String(raw_u)
				if not VALID_SPELL_USABLE_IN.has(u_val):
					errors.append("%s: invalid usable_in value '%s'." % [ctx, u_val])

		var scope_val: String = String(entry.get("target_scope", ""))
		if not scope_val.is_empty() and not VALID_SPELL_TARGET_SCOPES.has(scope_val):
			errors.append("%s: invalid target_scope '%s'." % [ctx, scope_val])

		if entry.has("priority_tier") and not String(entry.get("priority_tier", "")).is_empty():
			var pt_val: String = String(entry.get("priority_tier", ""))
			if not VALID_PRIORITY_TIERS.has(pt_val):
				errors.append("%s: invalid priority_tier '%s'." % [ctx, pt_val])

		var vfx_id_val: String = String(entry.get("vfx_id", "")).strip_edges()
		if not vfx_id_val.is_empty() and not has_vfx(vfx_id_val):
			errors.append("%s: vfx_id references unknown vfx '%s'." % [ctx, vfx_id_val])

		var eff_val: String = String(entry.get("effect_type", ""))
		if not eff_val.is_empty() and not VALID_SPELL_EFFECT_TYPES.has(eff_val):
			errors.append("%s: invalid effect_type '%s' (expected %s)." % [ctx, eff_val, str(VALID_SPELL_EFFECT_TYPES)])

		# SPEC-19: 선택적 거점/캠프 발동 플래그 Boolean 타입 검증
		if entry.has("usable_in_camp") and not (entry["usable_in_camp"] is bool):
			errors.append("%s: 'usable_in_camp' must be a bool." % ctx)
		if entry.has("usable_in_town") and not (entry["usable_in_town"] is bool):
			errors.append("%s: 'usable_in_town' must be a bool." % ctx)


func _validate_monsters_combat(errors: Array[String]) -> void:
	for id: Variant in _monsters_combat.keys():
		var ctx: String = "monsters_combat[%s]" % str(id)
		var entry: Dictionary = _monsters_combat[id] as Dictionary
		_require_non_empty_string(entry, "id", ctx, errors)
		_require_non_empty_string(entry, "name_key", ctx, errors)
		if not entry.has("race_tags") or not (entry["race_tags"] is Array):
			errors.append("%s: missing or invalid 'race_tags' array." % ctx)
		if not entry.has("ac"):
			errors.append("%s: missing required key 'ac'." % ctx)
		if not entry.has("agi"):
			errors.append("%s: missing required key 'agi'." % ctx)
		if not entry.has("attacks") or not (entry["attacks"] is Array) or (entry["attacks"] as Array).is_empty():
			errors.append("%s: missing or empty 'attacks' array." % ctx)
		var hp_range_raw: Variant = entry.get("hp_range", null)
		if not (hp_range_raw is Array) or (hp_range_raw as Array).size() < 2:
			errors.append("%s: 'hp_range' must be a 2-element [min, max] array." % ctx)
		else:
			var hr: Array = hp_range_raw as Array
			if int(hr[0]) <= 0 or int(hr[0]) > int(hr[1]):
				errors.append("%s: invalid hp_range %s." % [ctx, str(hr)])


func _validate_items(errors: Array[String]) -> void:
	for id: Variant in _items.keys():
		var ctx: String = "items[%s]" % str(id)
		var entry: Dictionary = _items[id] as Dictionary
		_require_non_empty_string(entry, "id", ctx, errors)
		_require_non_empty_string(entry, "name_key", ctx, errors)
		_require_non_empty_string(entry, "desc_key", ctx, errors)
		_require_non_empty_string(entry, "category", ctx, errors)

		var cat: String = String(entry.get("category", ""))
		if not cat.is_empty() and not VALID_ITEM_CATEGORIES.has(cat):
			errors.append("%s: invalid category '%s' (expected %s)." % [ctx, cat, str(VALID_ITEM_CATEGORIES)])

		var slot_type: String = String(entry.get("slot_type", ""))
		if cat == "equipment":
			_require_non_empty_string(entry, "unidentified_name_key", ctx, errors)
			if not VALID_ITEM_SLOT_TYPES.has(slot_type):
				errors.append("%s: equipment has invalid slot_type '%s' (expected %s)." % [ctx, slot_type, str(VALID_ITEM_SLOT_TYPES)])
		elif not slot_type.is_empty() and not VALID_ITEM_SLOT_TYPES.has(slot_type):
			errors.append("%s: invalid slot_type '%s'." % [ctx, slot_type])

		var use_sp: String = String(entry.get("use_spell_id", ""))
		if not use_sp.is_empty() and not _spells.has(use_sp):
			errors.append("%s: use_spell_id references unknown spell '%s'." % [ctx, use_sp])

		var usable_raw: Variant = entry.get("usable_in", [])
		if usable_raw is Array:
			for raw_u: Variant in (usable_raw as Array):
				var u_s: String = String(raw_u)
				if not VALID_SPELL_USABLE_IN.has(u_s):
					errors.append("%s: invalid usable_in value '%s'." % [ctx, u_s])

		var granted_raw: Variant = entry.get("granted_skill_ids", [])
		if not (granted_raw is Array):
			errors.append("%s: 'granted_skill_ids' must be an Array." % ctx)
		else:
			for raw_sk: Variant in (granted_raw as Array):
				var sk_id: String = String(raw_sk)
				if not sk_id.is_empty() and not _skills.has(sk_id):
					errors.append("%s: granted_skill_ids references unknown skill '%s'." % [ctx, sk_id])

		var req_raw: Variant = entry.get("equip_requirements", null)
		if req_raw is Dictionary:
			var req: Dictionary = req_raw as Dictionary
			for raw_c: Variant in (req.get("allowed_classes", []) as Array if req.get("allowed_classes", null) is Array else []):
				var c_id: String = String(raw_c)
				if not c_id.is_empty() and not _classes.has(c_id):
					errors.append("%s: equip_requirements.allowed_classes references unknown class '%s'." % [ctx, c_id])
			for raw_r: Variant in (req.get("allowed_races", []) as Array if req.get("allowed_races", null) is Array else []):
				var r_id: String = String(raw_r)
				if not r_id.is_empty() and not _races.has(r_id):
					errors.append("%s: equip_requirements.allowed_races references unknown race '%s'." % [ctx, r_id])
			for raw_a: Variant in (req.get("allowed_alignments", []) as Array if req.get("allowed_alignments", null) is Array else []):
				var a_id: String = String(raw_a)
				if not a_id.is_empty() and a_id != "all" and not _alignments.has(a_id):
					errors.append("%s: equip_requirements.allowed_alignments references unknown alignment '%s'." % [ctx, a_id])
			for raw_g: Variant in (req.get("allowed_genders", []) as Array if req.get("allowed_genders", null) is Array else []):
				var g_id: String = String(raw_g)
				if not g_id.is_empty() and g_id != "all" and not _genders.has(g_id):
					errors.append("%s: equip_requirements.allowed_genders references unknown gender '%s'." % [ctx, g_id])

		var stats_raw: Variant = entry.get("combat_stats", null)
		if stats_raw is Dictionary:
			var w_range: String = String((stats_raw as Dictionary).get("weapon_range", ""))
			if not w_range.is_empty() and not VALID_WEAPON_RANGES.has(w_range):
				errors.append("%s: combat_stats.weapon_range invalid '%s' (expected S/M/L)." % [ctx, w_range])


func _validate_growth_weights(errors: Array[String]) -> void:
	if _growth_weights.is_empty():
		return
	var exp_tables: Variant = _growth_weights.get("exp_tables", null)
	if exp_tables != null and not (exp_tables is Dictionary):
		errors.append("growth_weights: 'exp_tables' must be a Dictionary.")
	var hp_mods: Variant = _growth_weights.get("race_class_hp_modifiers", null)
	if hp_mods != null and not (hp_mods is Dictionary):
		errors.append("growth_weights: 'race_class_hp_modifiers' must be a Dictionary.")


func _validate_audio(errors: Array[String]) -> void:
	if _audio.is_empty():
		return

	var defaults_raw: Variant = _audio.get("defaults", null)
	var bgm_raw: Variant = _audio.get("bgm", null)
	var sfx_raw: Variant = _audio.get("sfx", null)

	if not (defaults_raw is Dictionary):
		errors.append("audio: 'defaults' must be a Dictionary.")
	if not (bgm_raw is Dictionary):
		errors.append("audio: 'bgm' must be a Dictionary.")
	if not (sfx_raw is Dictionary):
		errors.append("audio: 'sfx' must be a Dictionary.")
	if not (defaults_raw is Dictionary and bgm_raw is Dictionary and sfx_raw is Dictionary):
		return

	var defaults: Dictionary = defaults_raw as Dictionary
	var bgm_tbl: Dictionary = bgm_raw as Dictionary
	var sfx_tbl: Dictionary = sfx_raw as Dictionary

	for bgm_key: Variant in bgm_tbl.keys():
		var path_s: String = String(bgm_tbl[bgm_key]).strip_edges()
		if path_s.is_empty():
			errors.append("audio.bgm[%s]: empty path." % str(bgm_key))
	for sfx_key: Variant in sfx_tbl.keys():
		var path_s: String = String(sfx_tbl[sfx_key]).strip_edges()
		if path_s.is_empty():
			errors.append("audio.sfx[%s]: empty path." % str(sfx_key))

	for req_bgm_k: String in ["town_bgm_id", "battle_bgm_id"]:
		var val: String = String(defaults.get(req_bgm_k, "")).strip_edges()
		if val.is_empty() or not bgm_tbl.has(val):
			errors.append("audio.defaults.%s: unknown or empty BGM id '%s'." % [req_bgm_k, val])
	for req_sfx_k: String in ["attack_cast_sfx_id", "attack_hit_sfx_id"]:
		var val: String = String(defaults.get(req_sfx_k, "")).strip_edges()
		if val.is_empty() or not sfx_tbl.has(val):
			errors.append("audio.defaults.%s: unknown or empty SFX id '%s'." % [req_sfx_k, val])

	# 선택 오디오 필드가 지정된 마스터 테이블 엔트리의 SFX ID 참조 무결성 검증
	for sk_id: Variant in _skills.keys():
		var sk: Dictionary = _skills[sk_id] as Dictionary
		for f: String in ["cast_sfx_id", "hit_sfx_id"]:
			var sid: String = String(sk.get(f, "")).strip_edges()
			if not sid.is_empty() and not sfx_tbl.has(sid):
				errors.append("skills[%s].%s: unknown SFX id '%s'." % [str(sk_id), f, sid])

	for sp_id: Variant in _spells.keys():
		var sp: Dictionary = _spells[sp_id] as Dictionary
		for f: String in ["cast_sfx_id", "hit_sfx_id"]:
			var sid: String = String(sp.get(f, "")).strip_edges()
			if not sid.is_empty() and not sfx_tbl.has(sid):
				errors.append("spells[%s].%s: unknown SFX id '%s'." % [str(sp_id), f, sid])

	for it_id: Variant in _items.keys():
		var it: Dictionary = _items[it_id] as Dictionary
		for f: String in ["attack_cast_sfx_id", "attack_hit_sfx_id"]:
			var sid: String = String(it.get(f, "")).strip_edges()
			if not sid.is_empty() and not sfx_tbl.has(sid):
				errors.append("items[%s].%s: unknown SFX id '%s'." % [str(it_id), f, sid])

	for m_id: Variant in _monsters_combat.keys():
		var mon: Dictionary = _monsters_combat[m_id] as Dictionary
		for f: String in ["attack_cast_sfx_id", "attack_hit_sfx_id"]:
			var sid: String = String(mon.get(f, "")).strip_edges()
			if not sid.is_empty() and not sfx_tbl.has(sid):
				errors.append("monsters_combat[%s].%s: unknown SFX id '%s'." % [str(m_id), f, sid])


func _validate_vfx(errors: Array[String]) -> void:
	for dup_id: String in _vfx_duplicate_ids:
		errors.append("vfx[%s]: duplicate vfx id '%s'." % [dup_id, dup_id])
	for id: Variant in _vfx.keys():
		var ctx: String = "vfx[%s]" % str(id)
		var entry: Dictionary = _vfx[id] as Dictionary
		_require_non_empty_string(entry, "id", ctx, errors)
		_require_non_empty_string(entry, "scene_path", ctx, errors)


func _load_vfx_table(path: String) -> Error:
	var parsed: Variant = _parse_json_file(path)
	if parsed == null:
		return ERR_FILE_NOT_FOUND
	if not (parsed is Dictionary):
		push_warning("DataDB: JSON 루트가 Dictionary가 아닙니다: %s" % path)
		return ERR_PARSE_ERROR
	var doc: Dictionary = parsed as Dictionary
	var items_raw: Variant = doc.get("items", null)
	if not (items_raw is Array):
		push_warning("DataDB: JSON에 'items' 배열이 없습니다: %s" % path)
		return ERR_INVALID_DATA
	_index_vfx_entries(items_raw)
	return OK


func _index_vfx_entries(raw_entries: Variant) -> void:
	_vfx.clear()
	_vfx_duplicate_ids.clear()
	if raw_entries is Array:
		var idx: int = 0
		for item: Variant in (raw_entries as Array):
			if item is Dictionary:
				var entry: Dictionary = (item as Dictionary).duplicate(true)
				var entry_id: String = String(entry.get("id", "")).strip_edges()
				if not entry_id.is_empty() and _vfx.has(entry_id):
					_vfx_duplicate_ids.append(entry_id)
				var key: String = entry_id if not entry_id.is_empty() else "__missing_vfx_id_%d" % idx
				_vfx[key] = entry
			idx += 1
	elif raw_entries is Dictionary:
		for k: Variant in (raw_entries as Dictionary).keys():
			var item: Variant = (raw_entries as Dictionary)[k]
			if item is Dictionary:
				_vfx[String(k)] = (item as Dictionary).duplicate(true)


func _validate_stat_block(raw_block: Variant, ctx: String, errors: Array[String]) -> void:
	if not (raw_block is Dictionary):
		errors.append("%s: must be a Dictionary containing 6 stat keys." % ctx)
		return
	var block: Dictionary = raw_block as Dictionary
	for stat_key: String in STAT_KEYS:
		if not block.has(stat_key):
			errors.append("%s: missing stat axis '%s'." % [ctx, stat_key])


func _require_non_empty_string(entry: Dictionary, key: String, ctx: String, errors: Array[String]) -> void:
	if not entry.has(key) or not (entry[key] is String) or String(entry[key]).strip_edges().is_empty():
		errors.append("%s: missing or empty required string key '%s'." % [ctx, key])


func _get_exp_tables_dict() -> Dictionary:
	var raw: Variant = _growth_weights.get("exp_tables", {})
	return raw as Dictionary if raw is Dictionary else {}


func _lookup(table: Dictionary, table_name: String, id: String) -> Dictionary:
	if table.has(id):
		return table[id] as Dictionary
	push_warning("DataDB: '%s' 테이블에서 ID '%s'를 찾을 수 없습니다." % [table_name, id])
	return {}


func _values_as_array(table: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Variant in table.values():
		if value is Dictionary:
			result.append(value as Dictionary)
	return result


func _load_items_table(path: String, target: Dictionary) -> Error:
	var parsed: Variant = _parse_json_file(path)
	if parsed == null:
		return ERR_FILE_NOT_FOUND
	if not (parsed is Dictionary):
		push_warning("DataDB: JSON 루트가 Dictionary가 아닙니다: %s" % path)
		return ERR_PARSE_ERROR

	var doc: Dictionary = parsed as Dictionary
	var items_raw: Variant = doc.get("items", null)
	if not (items_raw is Array):
		push_warning("DataDB: JSON에 'items' 배열이 없습니다: %s" % path)
		return ERR_INVALID_DATA

	_index_raw_table(items_raw as Array, target)
	return OK


func _index_raw_table(raw_entries: Variant, target: Dictionary) -> void:
	target.clear()
	if raw_entries is Array:
		var idx: int = 0
		for item: Variant in (raw_entries as Array):
			if item is Dictionary:
				var entry: Dictionary = (item as Dictionary).duplicate(true)
				var entry_id: String = String(entry.get("id", ""))
				var key: String = entry_id if not entry_id.is_empty() else "__missing_id_%d" % idx
				target[key] = entry
			idx += 1
	elif raw_entries is Dictionary:
		for k: Variant in (raw_entries as Dictionary).keys():
			var item: Variant = (raw_entries as Dictionary)[k]
			if item is Dictionary:
				target[String(k)] = (item as Dictionary).duplicate(true)


func _parse_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("DataDB: 마스터 JSON 파일을 찾을 수 없습니다: %s" % path)
		return null

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("DataDB: 마스터 JSON 파일을 열 수 없습니다: %s" % path)
		return null

	var raw_text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(raw_text) != OK:
		push_warning("DataDB: JSON 파싱 실패 (%s): %s" % [path, json.get_error_message()])
		return null

	return json.data
