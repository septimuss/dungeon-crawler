class_name CombatLogFormatter
extends RefCounted

## SPEC-16.1 / SPEC-06 4.4: 행동자별 순차 멀티라인 전투 로그 포매터 (순수 RefCounted, SceneTree 비의존).
## 출력 라인 순서 (1요소 1줄):
##   1. actor_name
##   2. action_name
##   3. "{hits} HIT" — has_hit_roll == true인 경우에만 포함 (회복/버프/방어/은신/도주/단일 상태이상 등 완전 생략)
##   4. result_text (피해/MISS/회복/부활/버프/디버프/효과 없음/상태이상/즉사/방어/은신/훔치기/도주 등)
##   5. "{targets} 사망" — died_targets가 비어있지 않을 때만 포함
## - format_entry()는 하위 호환을 위해 "\n".join(format_lines(...)) 반환

const FALLBACK_KO: Dictionary = {
	"COMBAT_LOG_HIT_SEG": "{hits} HIT",
	"COMBAT_LOG_RES_MISS": "MISS",
	"COMBAT_LOG_RES_HEAL": "HP +{amount}",
	"COMBAT_LOG_RES_REVIVE": "부활 (HP +{amount})",
	"COMBAT_LOG_RES_BUFF": "{stat} 상승",
	"COMBAT_LOG_RES_DEBUFF": "{stat} 감소",
	"COMBAT_LOG_RES_NO_EFFECT": "효과 없음",
	"COMBAT_LOG_RES_STATUS_APPLIED": "{status} 부여",
	"COMBAT_LOG_RES_STATUS_RESISTED": "{status} 저항",
	"COMBAT_LOG_RES_STATUS_CURED": "{status} 해제",
	"COMBAT_LOG_RES_INSTANT_DEATH": "즉사",
	"COMBAT_LOG_RES_DEFEND": "방어 태세",
	"COMBAT_LOG_RES_HIDE_OK": "은신 성공",
	"COMBAT_LOG_RES_HIDE_FAIL": "은신 실패",
	"COMBAT_LOG_RES_STEAL_OK": "훔치기 성공 ({item})",
	"COMBAT_LOG_RES_STEAL_FAIL": "훔치기 실패",
	"COMBAT_LOG_RES_FLEE_OK": "도주 성공",
	"COMBAT_LOG_RES_FLEE_FAIL": "도주 실패",
	"COMBAT_LOG_DEATH_SUFFIX": "{targets} 사망",
	"COMBAT_LOG_ABSORB": "{heal} 흡수",
	"COMBAT_LOG_IMMUNE": "무효",
	"COMBAT_LOG_DISARM_OK": "{target}의 장비 잠금을 해제했습니다!",
	"COMBAT_LOG_DISARM_FAIL": "{target}의 장비 해제 실패.",
	"COMBAT_LOG_BUFF_CLEARED": "{target}의 모든 버프/디버프가 해제되었습니다!",
	"COMBAT_LOG_SUMMON_JOIN": "소환수 {name}이(가) 전장에 합류했습니다!",
	"COMBAT_STATUS_SLEEP": "수면",
	"COMBAT_STATUS_POISON": "맹독",
	"COMBAT_STATUS_PARALYZE": "마비",
	"COMBAT_STATUS_SILENCE": "침묵",
	"COMBAT_STATUS_CONFUSE": "혼란",
	"COMBAT_STATUS_CHARM": "매료",
	"COMBAT_STATUS_PETRIFY": "석화",
	"COMBAT_STATUS_FEAR": "공포",
}

const FALLBACK_EN: Dictionary = {
	"COMBAT_LOG_HIT_SEG": "{hits} HIT",
	"COMBAT_LOG_RES_MISS": "MISS",
	"COMBAT_LOG_RES_HEAL": "HP +{amount}",
	"COMBAT_LOG_RES_REVIVE": "Revived (HP +{amount})",
	"COMBAT_LOG_RES_BUFF": "{stat} Up",
	"COMBAT_LOG_RES_DEBUFF": "{stat} Down",
	"COMBAT_LOG_RES_NO_EFFECT": "No Effect",
	"COMBAT_LOG_RES_STATUS_APPLIED": "{status} Applied",
	"COMBAT_LOG_RES_STATUS_RESISTED": "{status} Resisted",
	"COMBAT_LOG_RES_STATUS_CURED": "{status} Cured",
	"COMBAT_LOG_RES_INSTANT_DEATH": "Instant Death",
	"COMBAT_LOG_RES_DEFEND": "Guarding",
	"COMBAT_LOG_RES_HIDE_OK": "Hidden",
	"COMBAT_LOG_RES_HIDE_FAIL": "Hide Failed",
	"COMBAT_LOG_RES_STEAL_OK": "Stole {item}",
	"COMBAT_LOG_RES_STEAL_FAIL": "Steal Failed",
	"COMBAT_LOG_RES_FLEE_OK": "Escaped",
	"COMBAT_LOG_RES_FLEE_FAIL": "Escape Failed",
	"COMBAT_LOG_DEATH_SUFFIX": "{targets} Defeated",
	"COMBAT_LOG_ABSORB": "Absorbed {heal}",
	"COMBAT_LOG_IMMUNE": "Immune",
	"COMBAT_LOG_DISARM_OK": "Disarmed {target}'s equipment!",
	"COMBAT_LOG_DISARM_FAIL": "Failed to disarm {target}.",
	"COMBAT_LOG_BUFF_CLEARED": "All buffs and debuffs cleared from {target}!",
	"COMBAT_LOG_SUMMON_JOIN": "Summoned {name} joined the battle!",
	"COMBAT_STATUS_SLEEP": "Sleep",
	"COMBAT_STATUS_POISON": "Poison",
	"COMBAT_STATUS_PARALYZE": "Paralyze",
	"COMBAT_STATUS_SILENCE": "Silence",
	"COMBAT_STATUS_CONFUSE": "Confuse",
	"COMBAT_STATUS_CHARM": "Charm",
	"COMBAT_STATUS_PETRIFY": "Petrify",
	"COMBAT_STATUS_FEAR": "Fear",
}

const STATUS_KEY_TO_LOC: Dictionary = {
	"sleep": "COMBAT_STATUS_SLEEP",
	"poison": "COMBAT_STATUS_POISON",
	"paralyze": "COMBAT_STATUS_PARALYZE",
	"paralysis": "COMBAT_STATUS_PARALYZE",
	"silence": "COMBAT_STATUS_SILENCE",
	"confuse": "COMBAT_STATUS_CONFUSE",
	"charm": "COMBAT_STATUS_CHARM",
	"petrify": "COMBAT_STATUS_PETRIFY",
	"fear": "COMBAT_STATUS_FEAR",
}


static func format_entry(entry: Dictionary, translator: Callable = Callable()) -> String:
	var lines: Array[String] = format_lines(entry, translator)
	var packed: PackedStringArray = PackedStringArray()
	for ln: String in lines:
		if not ln.is_empty():
			packed.append(ln)
	return "\n".join(packed)


static func format_segments(entry: Dictionary, translator: Callable = Callable()) -> Array[String]:
	return format_lines(entry, translator)


## SPEC-16.1 / SPEC-06 4.4: 행동자별 순차 멀티라인 전투 로그 라인 배열 생성
## 순서: [actor_name, action_name, ("{hits} HIT" if has_hit_roll), result_text, ("{targets} 사망" if died_targets)]
static func format_lines(entry: Dictionary, translator: Callable = Callable()) -> Array[String]:
	var lines: Array[String] = []
	for item: Dictionary in format_colored_lines(entry, translator):
		var txt: String = String(item.get("text", ""))
		if not txt.is_empty():
			lines.append(txt)
	return lines


## SPEC-16.1 4.3: Flexoki Dark 라인별 강조 색상 포함 순차 라인 목록
## (#CECDC3 기본, #DA702C HIT 라인, #879A39 회복/부활, #D14D41 사망/즉사)
static func format_colored_lines(entry: Dictionary, translator: Callable = Callable()) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if entry.is_empty():
		return items

	# 1. actor_name (아군, 소환수, 적 포함)
	var actor_name: String = String(entry.get("actor_name", "")).strip_edges()
	if not actor_name.is_empty():
		items.append({
			"kind": "actor",
			"text": actor_name,
			"color": UIPalette.TEXT_PRIMARY,
		})

	# 2. action_name (공격, 방어, 도주, 스킬명, 주문명, 아이템명)
	var action_name: String = String(entry.get("action_name", "")).strip_edges()
	if not action_name.is_empty():
		items.append({
			"kind": "action",
			"text": action_name,
			"color": UIPalette.TEXT_PRIMARY,
		})

	# 3. HIT 라인 (has_hit_roll == true인 경우에만 포함, false이면 완전 생략)
	if bool(entry.get("has_hit_roll", false)):
		var hit_count: int = maxi(0, int(entry.get("hit_count", 0)))
		var hit_seg: String = _tr("COMBAT_LOG_HIT_SEG", {"hits": hit_count}, translator)
		if not hit_seg.is_empty():
			items.append({
				"kind": "hit",
				"text": hit_seg,
				"color": UIPalette.ACCENT_ORANGE,
			})

	# 4. result 라인 (복수 결과는 ", "로 결합)
	var raw_outcomes: Variant = entry.get("outcomes", [])
	var outcome_parts: PackedStringArray = PackedStringArray()
	var has_heal_outcome: bool = false
	var has_damage_outcome: bool = false
	var has_instant_death: bool = false
	var has_flee_success: bool = false
	if raw_outcomes is Array:
		for raw_item: Variant in (raw_outcomes as Array):
			if raw_item is Dictionary:
				var out_dict: Dictionary = raw_item as Dictionary
				var otype: String = String(out_dict.get("type", "")).strip_edges().to_lower()
				if otype in ["heal", "revive", "absorb"]:
					has_heal_outcome = true
				elif otype == "damage":
					has_damage_outcome = true
				elif otype == "instant_death":
					has_instant_death = true
				elif otype == "flee" and bool(out_dict.get("success", false)):
					has_flee_success = true
				var formatted_outcome: String = format_outcome(out_dict, translator)
				if not formatted_outcome.is_empty():
					outcome_parts.append(formatted_outcome)
	if not outcome_parts.is_empty():
		var res_color: Color = UIPalette.TEXT_PRIMARY
		if has_instant_death:
			res_color = UIPalette.STATUS_DANGER
		elif has_heal_outcome and not has_damage_outcome:
			res_color = UIPalette.STATUS_SUCCESS
		elif has_flee_success:
			res_color = UIPalette.STATUS_INFO
		items.append({
			"kind": "result",
			"text": ", ".join(outcome_parts),
			"color": res_color,
		})

	# 5. death 라인 (died_targets가 비어있지 않을 때만 표시)
	var raw_died: Variant = entry.get("died_targets", entry.get("died_target_names", []))
	var died_names: PackedStringArray = PackedStringArray()
	if raw_died is Array:
		for raw_t: Variant in (raw_died as Array):
			var t_name: String = String(raw_t).strip_edges()
			if not t_name.is_empty():
				died_names.append(t_name)
	elif raw_died is PackedStringArray:
		for t_name: String in (raw_died as PackedStringArray):
			var clean_t: String = t_name.strip_edges()
			if not clean_t.is_empty():
				died_names.append(clean_t)

	if not died_names.is_empty():
		var targets_joined: String = ", ".join(died_names)
		var death_seg: String = _tr("COMBAT_LOG_DEATH_SUFFIX", {"targets": targets_joined}, translator)
		if not death_seg.is_empty():
			items.append({
				"kind": "death",
				"text": death_seg,
				"color": UIPalette.STATUS_DANGER,
			})

	return items


static func format_outcome(outcome: Dictionary, translator: Callable = Callable()) -> String:
	var otype: String = String(outcome.get("type", "")).strip_edges().to_lower()
	match otype:
		"damage":
			return str(int(outcome.get("amount", 0)))
		"miss":
			return _tr("COMBAT_LOG_RES_MISS", {}, translator)
		"heal":
			return _tr("COMBAT_LOG_RES_HEAL", {"amount": int(outcome.get("amount", 0))}, translator)
		"revive":
			return _tr("COMBAT_LOG_RES_REVIVE", {"amount": int(outcome.get("amount", 0))}, translator)
		"buff":
			if not bool(outcome.get("applied", true)):
				return _tr("COMBAT_LOG_RES_NO_EFFECT", {}, translator)
			var stat_b: String = String(outcome.get("stat", "")).strip_edges()
			return _tr("COMBAT_LOG_RES_BUFF", {"stat": stat_b}, translator)
		"debuff":
			if not bool(outcome.get("applied", true)):
				return _tr("COMBAT_LOG_RES_NO_EFFECT", {}, translator)
			var stat_d: String = String(outcome.get("stat", "")).strip_edges()
			return _tr("COMBAT_LOG_RES_DEBUFF", {"stat": stat_d}, translator)
		"no_effect":
			return _tr("COMBAT_LOG_RES_NO_EFFECT", {}, translator)
		"status_applied":
			var st_name_a: String = _resolve_status_label(outcome, translator)
			return _tr("COMBAT_LOG_RES_STATUS_APPLIED", {"status": st_name_a}, translator)
		"status_resisted":
			var st_name_r: String = _resolve_status_label(outcome, translator)
			return _tr("COMBAT_LOG_RES_STATUS_RESISTED", {"status": st_name_r}, translator)
		"status_cured":
			var st_name_c: String = _resolve_status_label(outcome, translator)
			return _tr("COMBAT_LOG_RES_STATUS_CURED", {"status": st_name_c}, translator)
		"instant_death":
			return _tr("COMBAT_LOG_RES_INSTANT_DEATH", {}, translator)
		"defend":
			return _tr("COMBAT_LOG_RES_DEFEND", {}, translator)
		"hide":
			var hide_key: String = "COMBAT_LOG_RES_HIDE_OK" if bool(outcome.get("success", false)) else "COMBAT_LOG_RES_HIDE_FAIL"
			return _tr(hide_key, {}, translator)
		"steal":
			if bool(outcome.get("success", false)):
				var item_label: String = String(outcome.get("item_name", outcome.get("item", ""))).strip_edges()
				return _tr("COMBAT_LOG_RES_STEAL_OK", {"item": item_label}, translator)
			return _tr("COMBAT_LOG_RES_STEAL_FAIL", {}, translator)
		"flee":
			var flee_key: String = "COMBAT_LOG_RES_FLEE_OK" if bool(outcome.get("success", false)) else "COMBAT_LOG_RES_FLEE_FAIL"
			return _tr(flee_key, {}, translator)
		"absorb":
			return _tr("COMBAT_LOG_ABSORB", {"heal": int(outcome.get("amount", 0))}, translator)
		"immune":
			return _tr("COMBAT_LOG_IMMUNE", {}, translator)
		"disarm":
			var disarm_key: String = "COMBAT_LOG_DISARM_OK" if bool(outcome.get("success", false)) else "COMBAT_LOG_DISARM_FAIL"
			return _tr(disarm_key, {"target": String(outcome.get("target_name", ""))}, translator)
		"buff_cleared":
			return _tr("COMBAT_LOG_BUFF_CLEARED", {"target": String(outcome.get("target_name", ""))}, translator)
		"summon":
			if bool(outcome.get("success", false)):
				return _tr("COMBAT_LOG_SUMMON_JOIN", {"name": String(outcome.get("name", ""))}, translator)
			return _tr("COMBAT_LOG_RES_NO_EFFECT", {}, translator)
		"text":
			return String(outcome.get("text", "")).strip_edges()
		_:
			return ""


static func get_localized_status_name(status_key: String, translator: Callable = Callable()) -> String:
	var norm: String = status_key.strip_edges().to_lower()
	if norm.is_empty():
		return ""
	var loc_key: String = String(STATUS_KEY_TO_LOC.get(norm, ""))
	if loc_key.is_empty():
		return status_key.strip_edges()
	return _tr(loc_key, {}, translator)


static func _resolve_status_label(outcome: Dictionary, translator: Callable) -> String:
	var explicit_name: String = String(outcome.get("status_name", "")).strip_edges()
	if not explicit_name.is_empty():
		return explicit_name
	var status_key: String = String(outcome.get("status_id", outcome.get("status_key", ""))).strip_edges()
	if not status_key.is_empty():
		return get_localized_status_name(status_key, translator)
	return ""


static func _tr(key: String, params: Dictionary, translator: Callable) -> String:
	var text: String = ""
	if translator.is_valid():
		var arg_cnt: int = translator.get_argument_count()
		if arg_cnt == 1:
			text = String(translator.call(key))
		else:
			text = String(translator.call(key, params))
	else:
		text = TranslationServer.translate(key)

	if text.is_empty() or text == key:
		var locale: String = TranslationServer.get_locale().to_lower()
		var table: Dictionary = FALLBACK_EN if locale.begins_with("en") else FALLBACK_KO
		text = String(table.get(key, key))

	if not params.is_empty() and text.contains("{"):
		text = text.format(params)
	return text
