class_name CharacterData
extends Resource

## 아군 파티원 1명의 기본 스탯(HP/MP/ATK/DEX), 보유 스킬(SkillData),
## 캐릭터 이미지(스탠딩/페이스), 레벨업 성장 및 직렬화 데이터 리소스.

const CHARACTER_ASSET_DIR: String = "res://assets/characters"
const SKILL_RESOURCE_DIR: String = "res://resources/skills"

const LEVEL_UP_MHP_GAIN: int = 6
const LEVEL_UP_MMP_GAIN: int = 3
const LEVEL_UP_ATK_GAIN: int = 2
const LEVEL_UP_DEX_GAIN: int = 1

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
@export var level: int = 1
@export var exp: int = 0
@export var mhp: int = 30
@export var chp: int = 30
@export var mmp: int = 0
@export var cmp: int = 0
@export var atk: int = 8
@export var dex: int = 10
@export var skills: Array[SkillData] = []
@export var standing_texture: Texture2D
@export var face_texture: Texture2D
@export var standing_texture_path: String = ""
@export var face_texture_path: String = ""


func is_alive() -> bool:
	return chp > 0


func take_damage(amount: int) -> int:
	var dmg: int = maxi(0, amount)
	chp = maxi(0, chp - dmg)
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
	chp = mhp
	cmp = mmp


## 다음 레벨 도달에 필요한 누적 경험치 (Lv1->2: 100, Lv2->3: 300, Lv3->4: 600 ...)
func get_required_exp_for_next_level() -> int:
	return level * (level + 1) * 50


func can_level_up() -> bool:
	return exp >= get_required_exp_for_next_level()


## 고정 수치 레벨업 적용 (추후 직업별/랜덤 성장 규칙으로 교체 가능하도록 캡슐화)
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
	return {
		"id": id,
		"display_name": display_name,
		"level": level,
		"exp": exp,
		"mhp": mhp,
		"chp": chp,
		"mmp": mmp,
		"cmp": cmp,
		"atk": atk,
		"dex": dex,
		"skill_ids": skill_ids,
	}


static func from_dict(data: Dictionary) -> CharacterData:
	var ch: CharacterData = CharacterData.new()
	ch.id = String(data.get("id", ""))
	ch.display_name = String(data.get("display_name", "모험가"))
	ch.level = maxi(1, int(data.get("level", 1)))
	ch.exp = maxi(0, int(data.get("exp", 0)))
	ch.mhp = maxi(1, int(data.get("mhp", 30)))
	ch.chp = clampi(int(data.get("chp", ch.mhp)), 0, ch.mhp)

	# 기존 save.json 하위 호환: mmp/cmp 키가 없을 경우 캐릭터 ID 기준 기본 MP(+레벨 보정) 복원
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

	if data.has("skill_ids") and data["skill_ids"] is Array:
		ch.skills = load_skills_by_ids(data["skill_ids"] as Array)
	else:
		ch.skills = load_skills_by_ids(DEFAULT_MEMBER_SKILL_IDS.get(ch.id, []))

	ch.standing_texture_path = ch.get_default_standing_path()
	ch.face_texture_path = ch.get_default_face_path()
	return ch
