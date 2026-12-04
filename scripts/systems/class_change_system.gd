class_name ClassChangeSystem
extends RefCounted

## tier_tag("basic" | "advanced") 기반 전직 조건 검증 및 전직 실행 시스템.
## 순수 RefCounted 클래스로, DataDB 인스턴스만 주입하면 씬 트리 없이 헤드리스 실행 가능하다.


func can_change_class(
	character: CharacterData,
	target_class_id: String,
	data_db: DataDB
) -> Dictionary:
	var reasons: Array[String] = []

	if character == null:
		reasons.append("character_null")
		return {"ok": false, "reasons": reasons}

	if data_db == null or not data_db.is_loaded():
		reasons.append("data_db_not_loaded")
		return {"ok": false, "reasons": reasons}

	var class_def: Dictionary = data_db.get_class_def(target_class_id)
	if class_def.is_empty():
		reasons.append("unknown_class:%s" % target_class_id)
		return {"ok": false, "reasons": reasons}

	if character.class_id == target_class_id:
		reasons.append("same_class")

	# basic 직업은 요구 스탯 생략, advanced 직업은 req_stats 전체 충족 필수
	var tier_tag: String = String(class_def.get("tier_tag", "basic"))
	if tier_tag == "advanced":
		var req_stats_raw: Variant = class_def.get("req_stats", {})
		if req_stats_raw is Dictionary:
			var req_stats: Dictionary = req_stats_raw as Dictionary
			for stat_key: Variant in req_stats.keys():
				var sk: String = String(stat_key)
				var needed: int = int(req_stats[stat_key])
				var current: int = character.get_stat(sk)
				if current < needed:
					reasons.append("stat:%s:%d/%d" % [sk.to_upper(), current, needed])

	# 성향 조건
	var allowed_alignments_raw: Variant = class_def.get("allowed_alignments", ["all"])
	if allowed_alignments_raw is Array:
		var allowed_alignments: Array = allowed_alignments_raw as Array
		if not allowed_alignments.has("all") and not allowed_alignments.has(character.alignment_id):
			reasons.append("alignment:%s" % character.alignment_id)

	# 성별 조건
	var allowed_genders_raw: Variant = class_def.get("allowed_genders", ["all"])
	if allowed_genders_raw is Array:
		var allowed_genders: Array = allowed_genders_raw as Array
		if not allowed_genders.has("all") and not allowed_genders.has(character.gender_id):
			reasons.append("gender:%s" % character.gender_id)

	# 범용 태그 조건 (캐릭터 태그 또는 종족 태그 보유 여부)
	var owned_tags: Dictionary = {}
	for t: String in character.tags:
		owned_tags[t] = true
	var race_def: Dictionary = data_db.get_race(character.race_id)
	var race_tags_raw: Variant = race_def.get("tags", [])
	if race_tags_raw is Array:
		for rt: Variant in (race_tags_raw as Array):
			owned_tags[String(rt)] = true

	var req_tags_raw: Variant = class_def.get("required_tags", [])
	if req_tags_raw is Array:
		for req_t: Variant in (req_tags_raw as Array):
			var req_tag_str: String = String(req_t)
			if not owned_tags.has(req_tag_str):
				reasons.append("tag:%s" % req_tag_str)

	return {
		"ok": reasons.is_empty(),
		"reasons": reasons,
	}


func change_class(
	character: CharacterData,
	target_class_id: String,
	data_db: DataDB
) -> bool:
	var check: Dictionary = can_change_class(character, target_class_id, data_db)
	if not bool(check.get("ok", false)):
		return false

	var race_def: Dictionary = data_db.get_race(character.race_id)
	var base_stats_raw: Variant = race_def.get("base_stats", {})
	var restored_stats: Dictionary = CharacterData.DEFAULT_BASE_STATS.duplicate(true)
	if base_stats_raw is Dictionary:
		var bs: Dictionary = base_stats_raw as Dictionary
		for stat_key: String in CharacterData.STAT_KEYS:
			if bs.has(stat_key):
				restored_stats[stat_key] = maxi(1, int(bs[stat_key]))

	character.class_id = target_class_id
	character.level = 1
	character.exp = 0
	# MHP는 전직 후에도 그대로 유지 (현재 HP만 MHP 이하로 클램프)
	character.chp = mini(character.chp, character.mhp)
	# 6축 스탯은 종족 base_stats로 복원, unspent_bp는 기존 보유분 유지
	character.stats = restored_stats
	character.class_change_count += 1
	character.atk = maxi(1, character.get_stat("str"))
	character.dex = maxi(1, character.get_stat("agi"))
	# SPEC-12 M03: 습득 주문 전부 유지 + 타 계통 슬롯 압축 승계
	var sp_sys: SpellSystem = SpellSystem.new()
	sp_sys.apply_class_change_inheritance(character, target_class_id, data_db)
	return true
