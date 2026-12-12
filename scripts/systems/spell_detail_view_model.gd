class_name SpellDetailViewModel
extends RefCounted

## SPEC-19: 순수 RefCounted 공용 스펠 상세/사용 뷰모델 (SceneTree 비의존).
## - MAX 4 주문 계통, 1~7티어 잔여 횟수 심플 숫자 포맷("4 / 2 / 0 / 0 / 0 / 0 / 0")
## - 티어별 MAX 4 습득 주문 목록 및 컨텍스트(town / camp)별 활성·비활성 판정
## - 향후 {power}/{status}/{hits} 변수명 토큰 치환 확장을 위한 format_spell_description() 단일 진입점 훅

const MAX_SPELL_SCHOOLS: int = 4
const MAX_SPELL_TIERS: int = CharacterData.MAX_SPELL_TIER
const MAX_SPELLS_PER_TIER: int = 4


## 향후 변수명 토큰 치환({power}, {status}, {hits} 등)을 단일 지점에서 확장하기 위한 설명 포맷 훅.
## 현재 단계에서는 CSV 테이블의 desc_key 번역 문자열을 그대로 반환한다 (SPEC-19 Section 1.3 / 4.4).
static func format_spell_description(
	spell_def: Dictionary,
	_caster: CharacterData = null,
	tr_callable: Callable = Callable()
) -> String:
	if spell_def.is_empty():
		return ""
	var desc_key: String = String(spell_def.get("desc_key", "")).strip_edges()
	if desc_key.is_empty():
		return ""
	var raw_text: String
	if tr_callable.is_valid():
		raw_text = String(tr_callable.call(desc_key))
	else:
		raw_text = TranslationServer.translate(desc_key)
	return raw_text.replace("\\n", "\n")


## 1~7티어 잔여 횟수 배열을 "4 / 2 / 0 / 0 / 0 / 0 / 0" 심플 숫자 문자열로 포매팅한다.
static func format_tier_counts_line(tiers: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for i: int in range(MAX_SPELL_TIERS):
		var v: int = maxi(0, int(tiers[i])) if i < tiers.size() else 0
		parts.append(str(v))
	return " / ".join(parts)


## 주문의 거점/캠프 발동 가능 조합에 따른 UI 컨텍스트 태그 키 및 유형을 반환한다.
static func get_context_tag_info(spell_def: Dictionary) -> Dictionary:
	var in_town: bool = SpellSystem.is_spell_usable_in_town(spell_def)
	var in_camp: bool = SpellSystem.is_spell_usable_in_camp(spell_def)
	if in_town and in_camp:
		return {"key": "UI_SPELL_TAG_TOWN_CAMP", "tag_type": "town_camp"}
	if in_camp:
		return {"key": "UI_SPELL_TAG_CAMP_ONLY", "tag_type": "camp_only"}
	if in_town:
		return {"key": "UI_SPELL_TAG_TOWN_ONLY", "tag_type": "town_only"}
	return {"key": "UI_SPELL_TAG_COMBAT_ONLY", "tag_type": "combat_only"}


## 캐릭터의 MAX 4 계통 · 1~7티어 잔여 횟수 · 티어별 MAX 4 습득 주문 스냅샷을 생성한다.
static func build(
	caster: CharacterData,
	db: DataDB,
	context: String = "town",
	spell_sys: SpellSystem = null
) -> Dictionary:
	var ctx_norm: String = "camp" if context.strip_edges().to_lower() == "camp" else "town"
	var sp_sys: SpellSystem = spell_sys if spell_sys != null else SpellSystem.new()
	var school_specs: Array[Dictionary] = _collect_school_specs(caster, db)

	var schools_out: Array[Dictionary] = []
	for sc: Dictionary in school_specs:
		var sc_id: String = String(sc["school_id"])
		var sc_name_key: String = String(sc["name_key"])
		var tiers: Array[int] = []
		var tier_spells: Array = []
		var has_any: bool = false

		for tier_num: int in range(1, MAX_SPELL_TIERS + 1):
			var cur_val: int = 0
			if caster != null:
				var sl: Dictionary = caster.get_spell_slot(sc_id, tier_num)
				cur_val = maxi(0, int(sl.get("current", 0)))
			tiers.append(cur_val)
			if cur_val > 0:
				has_any = true

			var learned_list: Array[Dictionary] = _collect_learned_spells_for_tier(
				caster,
				sc_id,
				tier_num,
				db,
				ctx_norm,
				sp_sys
			)
			tier_spells.append(learned_list)

		schools_out.append({
			"school_id": sc_id,
			"name_key": sc_name_key,
			"tiers": tiers,
			"formatted_line": format_tier_counts_line(tiers),
			"has_any": has_any,
			"tier_spells": tier_spells,
		})

	return {
		"caster_name": caster.display_name if caster != null else "",
		"caster_alive": caster.is_alive() if caster != null else false,
		"context": ctx_norm,
		"schools": schools_out,
	}


## =========================================================
## 내부 수집 헬퍼
## =========================================================

static func _collect_school_specs(caster: CharacterData, db: DataDB) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	var seen: Dictionary = {}

	if db != null and db.is_loaded():
		var all_schools: Array[Dictionary] = db.get_all_spell_schools()
		all_schools.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return String(a.get("id", "")) < String(b.get("id", ""))
		)
		for sc_def: Dictionary in all_schools:
			if specs.size() >= MAX_SPELL_SCHOOLS:
				break
			var sc_id: String = String(sc_def.get("id", ""))
			if sc_id.is_empty() or seen.has(sc_id):
				continue
			seen[sc_id] = true
			specs.append({
				"school_id": sc_id,
				"name_key": String(sc_def.get("name_key", sc_id)),
			})

	if caster != null and specs.size() < MAX_SPELL_SCHOOLS:
		var extra_keys: Array = caster.spell_slots.keys()
		extra_keys.sort()
		for raw_k: Variant in extra_keys:
			if specs.size() >= MAX_SPELL_SCHOOLS:
				break
			var sc_id: String = String(raw_k)
			if sc_id.is_empty() or seen.has(sc_id):
				continue
			seen[sc_id] = true
			specs.append({
				"school_id": sc_id,
				"name_key": sc_id.to_upper(),
			})

	return specs


static func _collect_learned_spells_for_tier(
	caster: CharacterData,
	school_id: String,
	tier_num: int,
	db: DataDB,
	context: String,
	sp_sys: SpellSystem
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if caster == null or db == null or not db.is_loaded():
		return out

	var tier_defs: Array[Dictionary] = db.get_spells_by_school_tier(school_id, tier_num)
	for sp_def: Dictionary in tier_defs:
		if out.size() >= MAX_SPELLS_PER_TIER:
			break
		var sp_id: String = String(sp_def.get("id", ""))
		if sp_id.is_empty() or not caster.has_learned_spell(sp_id):
			continue
		var scope: String = String(sp_def.get("target_scope", "single_ally"))
		var tag_info: Dictionary = get_context_tag_info(sp_def)
		var can_cast: bool = sp_sys.can_cast_in_context(caster, sp_def, context)
		out.append({
			"id": sp_id,
			"name_key": String(sp_def.get("name_key", sp_id)),
			"desc_key": String(sp_def.get("desc_key", "")),
			"school_id": school_id,
			"tier": tier_num,
			"target_scope": scope,
			"effect_type": String(sp_def.get("effect_type", "")),
			"forgets_on_use": bool(sp_def.get("forgets_on_use", false)),
			"usable_in_town": SpellSystem.is_spell_usable_in_town(sp_def),
			"usable_in_camp": SpellSystem.is_spell_usable_in_camp(sp_def),
			"can_cast": can_cast,
			"requires_target_select": scope in ["single_ally", "ally_single", "ally_dead"],
			"context_tag_key": String(tag_info["key"]),
			"context_tag_type": String(tag_info["tag_type"]),
			"spell_def": sp_def.duplicate(true),
		})

	return out
