class_name CampAutoHealSystem
extends RefCounted

## 캠프 원버튼 파티 자동 회복 및 식사/요리 확장 훅 시스템 (SPEC-12: M07, M08, 순수 RefCounted).
## - hp_threshold_pct 미만인 생존 아군을 대상으로, reserve_slots_by_tier[tier] 초과 슬롯을 가진
##   시전자의 usable_in에 "camp"가 포함된 hp_heal 주문을 우선순위 규칙에 따라 반복 시전한다.
## - forgets_on_use == true 주문은 영구 손실 방지를 위해 자동 회복 후보에서 무조건 제외한다.

const MAX_AUTO_HEAL_ITERATIONS: int = 100

var _spell_system: SpellSystem = SpellSystem.new()


static func create_default_rule() -> Dictionary:
	return {
		"hp_threshold_pct": 80,
		"priority_mode": "low_tier_first",
		"preferred_spell_ids": [],
		"reserve_slots_by_tier": {
			1: 0,
			2: 0,
			3: 0,
			4: 0,
			5: 0,
			6: 0,
			7: 0,
		},
	}


static func normalize_rule(raw_rule: Variant) -> Dictionary:
	var out: Dictionary = create_default_rule()
	if not (raw_rule is Dictionary):
		return out
	var src: Dictionary = raw_rule as Dictionary
	out["hp_threshold_pct"] = clampi(int(src.get("hp_threshold_pct", 80)), 1, 100)
	var mode_str: String = String(src.get("priority_mode", "low_tier_first"))
	if mode_str in ["low_tier_first", "high_tier_first", "preferred_ids"]:
		out["priority_mode"] = mode_str
	var pref_out: Array[String] = []
	var pref_raw: Variant = src.get("preferred_spell_ids", [])
	if pref_raw is Array:
		for item: Variant in (pref_raw as Array):
			var sp_s: String = String(item).strip_edges()
			if not sp_s.is_empty():
				pref_out.append(sp_s)
	out["preferred_spell_ids"] = pref_out

	var res_out: Dictionary = {}
	var res_raw: Variant = src.get("reserve_slots_by_tier", {})
	for t: int in range(1, CharacterData.MAX_SPELL_TIER + 1):
		var val: int = 0
		if res_raw is Dictionary:
			var rd: Dictionary = res_raw as Dictionary
			if rd.has(t):
				val = int(rd[t])
			elif rd.has(str(t)):
				val = int(rd[str(t)])
		res_out[t] = maxi(0, val)
	out["reserve_slots_by_tier"] = res_out
	return out


## M07: CampAutoHealRule 기반 원버튼 파티 자동 회복 실행.
func execute_auto_heal(party_slots: Array, rule: Dictionary, data_db: DataDB) -> Dictionary:
	var logs: Array[Dictionary] = []
	var total_casts: int = 0
	var total_healed: int = 0

	if data_db == null or not data_db.is_loaded():
		return {"casts": 0, "total_healed": 0, "logs": logs}

	var norm: Dictionary = normalize_rule(rule)
	var threshold_pct: float = float(norm["hp_threshold_pct"])
	var priority_mode: String = String(norm["priority_mode"])
	var preferred_ids: Array[String] = norm["preferred_spell_ids"] as Array[String]
	var reserve_map: Dictionary = norm["reserve_slots_by_tier"] as Dictionary

	var living_members: Array[CharacterData] = []
	for entry: Variant in party_slots:
		if entry is CharacterData and (entry as CharacterData).is_alive():
			living_members.append(entry as CharacterData)

	if living_members.is_empty():
		return {"casts": 0, "total_healed": 0, "logs": logs}

	for _iter: int in range(MAX_AUTO_HEAL_ITERATIONS):
		# 1. hp_threshold_pct 미만인 생존 회복 대상 수집 (HP 비율 가장 낮은 대상 우선)
		var injured: Array[CharacterData] = []
		for ch: CharacterData in living_members:
			if not ch.is_alive() or ch.chp >= ch.mhp:
				continue
			var hp_pct: float = float(ch.chp) / float(maxi(1, ch.mhp)) * 100.0
			if hp_pct < threshold_pct:
				injured.append(ch)
		if injured.is_empty():
			break

		injured.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
			var ratio_a: float = float(a.chp) / float(maxi(1, a.mhp))
			var ratio_b: float = float(b.chp) / float(maxi(1, b.mhp))
			return ratio_a < ratio_b
		)

		# 2. 사용 가능한 캠프 회복 주문 후보 수집 (forgets_on_use == true 무조건 제외, reserve 초과만 허용)
		var candidates: Array[Dictionary] = []
		for caster: CharacterData in living_members:
			if not caster.is_alive():
				continue
			for sp_id: String in caster.learned_spells:
				var sp_def: Dictionary = data_db.get_spell(sp_id)
				if sp_def.is_empty():
					continue
				if String(sp_def.get("effect_type", "")) != "hp_heal":
					continue
				if bool(sp_def.get("forgets_on_use", false)):
					continue # M07: 망각 주문 자동 제외
				var usable_raw: Variant = sp_def.get("usable_in", [])
				if not (usable_raw is Array) or not (usable_raw as Array).has("camp"):
					continue
				var school_id: String = String(sp_def.get("school_id", ""))
				var tier: int = int(sp_def.get("tier", 1))
				var slot: Dictionary = caster.get_spell_slot(school_id, tier)
				var cur_slots: int = int(slot.get("current", 0))
				var reserve_floor: int = maxi(0, int(reserve_map.get(tier, 0)))
				if cur_slots <= reserve_floor:
					continue
				var pref_rank: int = preferred_ids.find(sp_id)
				candidates.append({
					"caster": caster,
					"spell_def": sp_def,
					"spell_id": sp_id,
					"school_id": school_id,
					"tier": tier,
					"spare_slots": cur_slots - reserve_floor,
					"pref_rank": pref_rank,
				})

		if candidates.is_empty():
			break

		# 3. priority_mode에 따라 최적 후보 정렬
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if priority_mode == "preferred_ids":
				var pa: int = int(a["pref_rank"])
				var pb: int = int(b["pref_rank"])
				var a_is_pref: bool = pa >= 0
				var b_is_pref: bool = pb >= 0
				if a_is_pref != b_is_pref:
					return a_is_pref
				if a_is_pref and pa != pb:
					return pa < pb
				# 비선호 폴백: 낮은 티어 우선
				if int(a["tier"]) != int(b["tier"]):
					return int(a["tier"]) < int(b["tier"])
				return int(a["spare_slots"]) > int(b["spare_slots"])
			elif priority_mode == "high_tier_first":
				if int(a["tier"]) != int(b["tier"]):
					return int(a["tier"]) > int(b["tier"])
				return int(a["spare_slots"]) > int(b["spare_slots"])
			else:
				# low_tier_first (기본)
				if int(a["tier"]) != int(b["tier"]):
					return int(a["tier"]) < int(b["tier"])
				return int(a["spare_slots"]) > int(b["spare_slots"])
		)

		var chosen: Dictionary = candidates[0]
		var caster_ch: CharacterData = chosen["caster"] as CharacterData
		var sp_def: Dictionary = chosen["spell_def"] as Dictionary
		var sp_id: String = String(chosen["spell_id"])
		var school_id: String = String(chosen["school_id"])
		var tier: int = int(chosen["tier"])

		if not caster_ch.consume_spell_slot(school_id, tier, false):
			break

		var heal_power: int = _spell_system.calc_camp_spell_power(caster_ch, sp_def, data_db)
		var scope: String = String(sp_def.get("target_scope", "single_ally"))
		var healed_this_cast: int = 0
		var target_ids: Array[String] = []

		if scope == "all_allies":
			for ally: CharacterData in living_members:
				if ally.is_alive() and ally.chp < ally.mhp:
					var h: int = ally.heal_hp(heal_power)
					if h > 0:
						healed_this_cast += h
						target_ids.append(ally.id)
		else:
			var primary_target: CharacterData = injured[0]
			var h: int = primary_target.heal_hp(heal_power)
			healed_this_cast = h
			target_ids.append(primary_target.id)

		total_casts += 1
		total_healed += healed_this_cast
		logs.append({
			"caster_id": caster_ch.id,
			"caster_name": caster_ch.display_name,
			"spell_id": sp_id,
			"school_id": school_id,
			"tier": tier,
			"target_ids": target_ids,
			"healed": healed_this_cast,
		})

		if healed_this_cast <= 0:
			break

	return {
		"casts": total_casts,
		"total_healed": total_healed,
		"logs": logs,
	}


## M08: 캠프 식사/요리 확장 훅 (장비·아이템 도메인 이후 구현 예정 — 안전 반환 예약).
func execute_camp_meal_hook(_party_slots: Array, _meal_id: String = "") -> Dictionary:
	return {
		"implemented": false,
		"meal_id": _meal_id,
		"healed": 0,
		"reason": "not_implemented_yet",
	}
