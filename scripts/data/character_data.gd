class_name CharacterData
extends Resource

## 아군 파티원 1명의 데이터 리소스 (SPEC-09 확장).
## - 6축 스탯(STR/INT/PIE/VIT/AGI/LUC), 종족/직업/성향/성별/태그
## - 고정 BP 성장(unspent_bp), 전직 횟수(class_change_count), 생사 2단계(ALIVE/DEAD)
## - 계통별 1~7단계 횟수제 주문 슬롯(spell_slots, 단계당 최대 9), 장착 슬롯(equipped_slots)
## - 기존 전투/UI 호환 필드(display_name/name, chp/hp, mhp, mmp/cmp, atk, dex, skills) 유지

enum LifeState {
	ALIVE,
	DEAD,
}

const STAT_KEYS: Array[String] = ["str", "int", "pie", "vit", "agi", "luc"]
const MAX_SPELL_TIER: int = 7
const MAX_SPELL_SLOTS_PER_TIER: int = 9

const CHARACTER_ASSET_DIR: String = "res://assets/characters"
const SKILL_RESOURCE_DIR: String = "res://resources/skills"

const LEVEL_UP_MHP_GAIN: int = 6
const LEVEL_UP_MMP_GAIN: int = 3
const LEVEL_UP_ATK_GAIN: int = 2
const LEVEL_UP_DEX_GAIN: int = 1

const DEFAULT_BASE_STATS: Dictionary = {
	"str": 8,
	"int": 8,
	"pie": 7,
	"vit": 9,
	"agi": 8,
	"luc": 9,
}

const DEFAULT_MEMBER_MMP: Dictionary = {
	"fighter_1": 6,
	"fighter_2": 6,
	"paladin": 10,
	"rogue": 6,
	"mage": 16,
	"priest": 16,
}

const DEFAULT_MEMBER_SKILL_IDS: Dictionary = {
	"fighter_1": ["power_strike"],
	"fighter_2": ["power_strike"],
	"paladin": ["power_strike", "heal"],
	"rogue": ["power_strike"],
	"mage": ["fireball"],
	"priest": ["heal", "party_heal"],
}

@export var id: String = ""
@export var display_name: String = ""
@export var race_id: String = "origin_01"
@export var class_id: String = "class_01"
@export var alignment_id: String = "neutral"
@export var gender_id: String = "neutral"
@export var tags: Array[String] = []
@export var level: int = 1
@export var exp: int = 0
@export var mhp: int = 30
@export var chp: int = 30
@export var mmp: int = 0
@export var cmp: int = 0
@export var atk: int = 8
@export var dex: int = 10
@export var stats: Dictionary = {
	"str": 8,
	"int": 8,
	"pie": 7,
	"vit": 9,
	"agi": 8,
	"luc": 9,
}
@export var unspent_bp: int = 0
@export var class_change_count: int = 0
@export var life_state: LifeState = LifeState.ALIVE
@export var spell_slots: Dictionary = {}
@export var equipped_slots: Dictionary = {}
@export var skills: Array[SkillData] = []
@export var standing_texture: Texture2D
@export var face_texture: Texture2D
@export var standing_texture_path: String = ""
@export var face_texture_path: String = ""

## 하위/상위 호환 별칭 (SPEC-09 hp / name 참조 지원)
var hp: int:
	get:
		return chp
	set(value):
		chp = clampi(value, 0, maxi(1, mhp))
		if chp <= 0:
			life_state = LifeState.DEAD

var name: String:
	get:
		return display_name
	set(value):
		display_name = value


func _init() -> void:
	stats = DEFAULT_BASE_STATS.duplicate(true)


func is_alive() -> bool:
	return life_state == LifeState.ALIVE and chp > 0


func is_innocent() -> bool:
	return class_change_count == 0


func set_dead() -> void:
	life_state = LifeState.DEAD
	chp = 0


func revive(restore_hp: int = 1) -> void:
	life_state = LifeState.ALIVE
	chp = clampi(maxi(1, restore_hp), 1, maxi(1, mhp))


func get_stat(stat_id: String) -> int:
	return int(stats.get(stat_id, 0))


func get_stat_cap(stat_id: String, data_db: DataDB) -> int:
	if data_db != null and data_db.is_loaded():
		var race_def: Dictionary = data_db.get_race(race_id)
		if not race_def.is_empty():
			var base_block: Variant = race_def.get("base_stats", {})
			var max_inc_block: Variant = race_def.get("max_increase_stats", {})
			if base_block is Dictionary and max_inc_block is Dictionary:
				return int((base_block as Dictionary).get(stat_id, 0)) + int((max_inc_block as Dictionary).get(stat_id, 0))
	return get_stat(stat_id) + 10


func set_spell_slot(school: String, tier: int, max_uses: int, current_uses: int = -1) -> void:
	if school.is_empty() or tier < 1 or tier > MAX_SPELL_TIER:
		return
	var clamped_max: int = clampi(max_uses, 0, MAX_SPELL_SLOTS_PER_TIER)
	var clamped_cur: int = clamped_max if current_uses < 0 else clampi(current_uses, 0, clamped_max)
	if not spell_slots.has(school) or not (spell_slots[school] is Dictionary):
		spell_slots[school] = {}
	var school_dict: Dictionary = spell_slots[school] as Dictionary
	school_dict[tier] = {
		"current": clamped_cur,
		"max": clamped_max,
	}


func get_spell_slot(school: String, tier: int) -> Dictionary:
	if not spell_slots.has(school) or not (spell_slots[school] is Dictionary):
		return {"current": 0, "max": 0}
	var school_dict: Dictionary = spell_slots[school] as Dictionary
	if school_dict.has(tier) and school_dict[tier] is Dictionary:
		return school_dict[tier] as Dictionary
	var tier_str: String = str(tier)
	if school_dict.has(tier_str) and school_dict[tier_str] is Dictionary:
		return school_dict[tier_str] as Dictionary
	return {"current": 0, "max": 0}


func consume_spell_slot(school: String, tier: int, forgets_on_use: bool = false) -> bool:
	if school.is_empty() or tier < 1 or tier > MAX_SPELL_TIER:
		return false
	if not spell_slots.has(school) or not (spell_slots[school] is Dictionary):
		return false

	var school_dict: Dictionary = spell_slots[school] as Dictionary
	var slot_key: Variant = tier if school_dict.has(tier) else (str(tier) if school_dict.has(str(tier)) else null)
	if slot_key == null or not (school_dict[slot_key] is Dictionary):
		return false

	var slot: Dictionary = school_dict[slot_key] as Dictionary
	var cur: int = int(slot.get("current", 0))
	if cur <= 0:
		return false

	cur -= 1
	slot["current"] = cur
	if forgets_on_use:
		var new_max: int = maxi(0, int(slot.get("max", 0)) - 1)
		slot["max"] = new_max
		slot["current"] = mini(cur, new_max)
	return true


func restore_all_spell_slots() -> void:
	for school_key: Variant in spell_slots.keys():
		var school_raw: Variant = spell_slots[school_key]
		if not (school_raw is Dictionary):
			continue
		var school_dict: Dictionary = school_raw as Dictionary
		for tier_key: Variant in school_dict.keys():
			var slot_raw: Variant = school_dict[tier_key]
			if slot_raw is Dictionary:
				var slot: Dictionary = slot_raw as Dictionary
				var max_val: int = clampi(int(slot.get("max", 0)), 0, MAX_SPELL_SLOTS_PER_TIER)
				slot["max"] = max_val
				slot["current"] = max_val


func take_damage(amount: int) -> int:
	var dmg: int = maxi(0, amount)
	chp = maxi(0, chp - dmg)
	if chp <= 0:
		life_state = LifeState.DEAD
	return dmg


func heal_hp(amount: int) -> int:
	if not is_alive() or amount <= 0:
		return 0
	var before: int = chp
	chp = mini(mhp, chp + amount)
	return chp - before


func has_mp(cost: int) -> bool:
	return cmp >= maxi(0, cost)


func spend_mp(cost: int) -> bool:
	var need: int = maxi(0, cost)
	if cmp < need:
		return false
	cmp -= need
	return true


func has_skills() -> bool:
	for sk: SkillData in skills:
		if sk != null:
			return true
	return false


func get_valid_skills() -> Array[SkillData]:
	var valid: Array[SkillData] = []
	for sk: SkillData in skills:
		if sk != null:
			valid.append(sk)
	return valid


func heal_full() -> void:
	life_state = LifeState.ALIVE
	chp = mhp
	cmp = mmp
	restore_all_spell_slots()


## 다음 레벨 도달에 필요한 누적 경험치 (레거시 폴백 — DataDB 연동 시 GrowthSystem 우선 사용)
func get_required_exp_for_next_level() -> int:
	return level * (level + 1) * 50


func can_level_up() -> bool:
	return exp >= get_required_exp_for_next_level()


## 레거시 고정 수치 레벨업 (DataDB 미연결 폴백용)
func apply_level_up() -> Dictionary:
	level += 1
	mhp += LEVEL_UP_MHP_GAIN
	chp = mhp
	var mmp_gain: int = 0
	if mmp > 0:
		mmp += LEVEL_UP_MMP_GAIN
		cmp = mmp
		mmp_gain = LEVEL_UP_MMP_GAIN
	atk += LEVEL_UP_ATK_GAIN
	dex += LEVEL_UP_DEX_GAIN
	return {
		"new_level": level,
		"mhp_gain": LEVEL_UP_MHP_GAIN,
		"mmp_gain": mmp_gain,
		"atk_gain": LEVEL_UP_ATK_GAIN,
		"dex_gain": LEVEL_UP_DEX_GAIN,
		"bp_gain": 0,
	}


func get_default_standing_path() -> String:
	if id.is_empty():
		return ""
	return "%s/%s_standing.png" % [CHARACTER_ASSET_DIR, id]


func get_default_face_path() -> String:
	if id.is_empty():
		return ""
	return "%s/%s_face.png" % [CHARACTER_ASSET_DIR, id]


func resolve_standing_texture() -> Texture2D:
	if standing_texture != null:
		return standing_texture
	return _load_first_available_texture([standing_texture_path, get_default_standing_path()])


func resolve_face_texture() -> Texture2D:
	if face_texture != null:
		return face_texture
	return _load_first_available_texture([face_texture_path, get_default_face_path()])


func _load_first_available_texture(paths: Array[String]) -> Texture2D:
	var tried: Dictionary = {}
	for path: String in paths:
		if path.is_empty() or tried.has(path):
			continue
		tried[path] = true
		if ResourceLoader.exists(path):
			var resource: Resource = load(path)
			if resource is Texture2D:
				return resource as Texture2D
		elif FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				if not img.has_mipmaps():
					img.generate_mipmaps()
				return ImageTexture.create_from_image(img)
	return null


static func load_skill_by_id(skill_id: String) -> SkillData:
	if skill_id.is_empty():
		return null

	var direct_path: String = "%s/%s.tres" % [SKILL_RESOURCE_DIR, skill_id]
	if ResourceLoader.exists(direct_path):
		var direct_res: Resource = load(direct_path)
		if direct_res is SkillData:
			return direct_res as SkillData

	var dir: DirAccess = DirAccess.open(SKILL_RESOURCE_DIR)
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while not file_name.is_empty():
			if not dir.current_is_dir() and file_name.ends_with(".tres"):
				var full_path: String = "%s/%s" % [SKILL_RESOURCE_DIR, file_name]
				if ResourceLoader.exists(full_path):
					var res: Resource = load(full_path)
					if res is SkillData and (res as SkillData).id == skill_id:
						dir.list_dir_end()
						return res as SkillData
			file_name = dir.get_next()
		dir.list_dir_end()

	return null


static func load_skills_by_ids(skill_ids: Array) -> Array[SkillData]:
	var result: Array[SkillData] = []
	for raw_id: Variant in skill_ids:
		var id_str: String = String(raw_id)
		var sk: SkillData = load_skill_by_id(id_str)
		if sk != null:
			result.append(sk)
	return result


func to_dict() -> Dictionary:
	var skill_ids: Array[String] = []
	for sk: SkillData in skills:
		if sk != null and not sk.id.is_empty():
			skill_ids.append(sk.id)

	var stats_out: Dictionary = {}
	for stat_key: String in STAT_KEYS:
		stats_out[stat_key] = get_stat(stat_key)

	var tags_out: Array[String] = []
	for tag: String in tags:
		tags_out.append(tag)

	var slots_out: Dictionary = {}
	for school_key: Variant in spell_slots.keys():
		var school_raw: Variant = spell_slots[school_key]
		if not (school_raw is Dictionary):
			continue
		var school_out: Dictionary = {}
		var school_dict: Dictionary = school_raw as Dictionary
		for tier_key: Variant in school_dict.keys():
			var slot_raw: Variant = school_dict[tier_key]
			if slot_raw is Dictionary:
				var slot: Dictionary = slot_raw as Dictionary
				school_out[str(tier_key)] = {
					"current": clampi(int(slot.get("current", 0)), 0, MAX_SPELL_SLOTS_PER_TIER),
					"max": clampi(int(slot.get("max", 0)), 0, MAX_SPELL_SLOTS_PER_TIER),
				}
		slots_out[String(school_key)] = school_out

	return {
		"id": id,
		"display_name": display_name,
		"race_id": race_id,
		"class_id": class_id,
		"alignment_id": alignment_id,
		"gender_id": gender_id,
		"tags": tags_out,
		"level": level,
		"exp": exp,
		"mhp": mhp,
		"chp": chp,
		"mmp": mmp,
		"cmp": cmp,
		"atk": atk,
		"dex": dex,
		"stats": stats_out,
		"unspent_bp": unspent_bp,
		"class_change_count": class_change_count,
		"life_state": "DEAD" if life_state == LifeState.DEAD else "ALIVE",
		"spell_slots": slots_out,
		"equipped_slots": equipped_slots.duplicate(true),
		"skill_ids": skill_ids,
	}


static func from_dict(data: Dictionary) -> CharacterData:
	var ch: CharacterData = CharacterData.new()
	ch.id = String(data.get("id", ""))
	ch.display_name = String(data.get("display_name", data.get("name", "모험가")))
	ch.race_id = String(data.get("race_id", "origin_01"))
	ch.class_id = String(data.get("class_id", "class_01"))
	ch.alignment_id = String(data.get("alignment_id", "neutral"))
	ch.gender_id = String(data.get("gender_id", "neutral"))

	ch.tags.clear()
	var raw_tags: Variant = data.get("tags", [])
	if raw_tags is Array:
		for raw_tag: Variant in (raw_tags as Array):
			var tag_str: String = String(raw_tag)
			if not tag_str.is_empty():
				ch.tags.append(tag_str)

	ch.level = maxi(1, int(data.get("level", 1)))
	ch.exp = maxi(0, int(data.get("exp", 0)))
	ch.mhp = maxi(1, int(data.get("mhp", 30)))
	ch.chp = clampi(int(data.get("chp", data.get("hp", ch.mhp))), 0, ch.mhp)

	# 기존 v1 save.json 하위 호환: mmp/cmp 키가 없을 경우 캐릭터 ID 기준 기본 MP(+레벨 보정) 복원
	var fallback_mmp: int = int(DEFAULT_MEMBER_MMP.get(ch.id, 0))
	if fallback_mmp > 0 and ch.level > 1:
		fallback_mmp += (ch.level - 1) * LEVEL_UP_MMP_GAIN

	if data.has("mmp"):
		ch.mmp = maxi(0, int(data.get("mmp", fallback_mmp)))
	else:
		ch.mmp = fallback_mmp

	if data.has("cmp"):
		ch.cmp = clampi(int(data.get("cmp", ch.mmp)), 0, ch.mmp)
	else:
		ch.cmp = ch.mmp

	ch.atk = maxi(1, int(data.get("atk", 8)))
	ch.dex = maxi(1, int(data.get("dex", 10)))

	# 6축 스탯 복원 (누락 축은 DEFAULT_BASE_STATS 안전 기본값 적용)
	ch.stats = DEFAULT_BASE_STATS.duplicate(true)
	var raw_stats: Variant = data.get("stats", {})
	if raw_stats is Dictionary:
		var st_dict: Dictionary = raw_stats as Dictionary
		for stat_key: String in STAT_KEYS:
			if st_dict.has(stat_key):
				ch.stats[stat_key] = maxi(1, int(st_dict[stat_key]))

	ch.unspent_bp = maxi(0, int(data.get("unspent_bp", 0)))
	ch.class_change_count = maxi(0, int(data.get("class_change_count", 0)))

	# 생사 2단계(ALIVE / DEAD) 복원 (v1 세이브에서는 chp > 0 기준 추론)
	if data.has("life_state"):
		var raw_life: Variant = data["life_state"]
		if raw_life is String:
			ch.life_state = LifeState.DEAD if String(raw_life).to_upper() == "DEAD" else LifeState.ALIVE
		else:
			ch.life_state = LifeState.DEAD if int(raw_life) == int(LifeState.DEAD) else LifeState.ALIVE
	else:
		ch.life_state = LifeState.ALIVE if ch.chp > 0 else LifeState.DEAD

	if ch.life_state == LifeState.DEAD:
		ch.chp = 0
	elif ch.chp <= 0:
		ch.life_state = LifeState.DEAD

	# 계통별 주문 슬롯 복원 (JSON 문자열 티어 키를 int 1..7 키로 정규화)
	ch.spell_slots.clear()
	var raw_slots: Variant = data.get("spell_slots", {})
	if raw_slots is Dictionary:
		var slots_dict: Dictionary = raw_slots as Dictionary
		for school_key: Variant in slots_dict.keys():
			var school_raw: Variant = slots_dict[school_key]
			if not (school_raw is Dictionary):
				continue
			var school_str: String = String(school_key)
			var school_in: Dictionary = school_raw as Dictionary
			for tier_key: Variant in school_in.keys():
				var tier_int: int = int(str(tier_key))
				var slot_raw: Variant = school_in[tier_key]
				if tier_int >= 1 and tier_int <= MAX_SPELL_TIER and slot_raw is Dictionary:
					var slot_d: Dictionary = slot_raw as Dictionary
					ch.set_spell_slot(
						school_str,
						tier_int,
						int(slot_d.get("max", 0)),
						int(slot_d.get("current", 0))
					)

	# 장착 슬롯 복원
	ch.equipped_slots.clear()
	var raw_equip: Variant = data.get("equipped_slots", {})
	if raw_equip is Dictionary:
		ch.equipped_slots = (raw_equip as Dictionary).duplicate(true)

	if data.has("skill_ids") and data["skill_ids"] is Array:
		ch.skills = load_skills_by_ids(data["skill_ids"] as Array)
	else:
		ch.skills = load_skills_by_ids(DEFAULT_MEMBER_SKILL_IDS.get(ch.id, []))

	ch.standing_texture_path = ch.get_default_standing_path()
	ch.face_texture_path = ch.get_default_face_path()
	return ch
