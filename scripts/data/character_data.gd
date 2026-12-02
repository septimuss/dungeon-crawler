class_name CharacterData
extends Resource

## 아군 파티원 1명의 기본 스탯, 캐릭터 이미지(스탠딩/페이스), 레벨업 성장 및 직렬화 데이터 리소스.

const CHARACTER_ASSET_DIR: String = "res://assets/characters"

const LEVEL_UP_MHP_GAIN: int = 6
const LEVEL_UP_ATK_GAIN: int = 2
const LEVEL_UP_DEX_GAIN: int = 1

@export var id: String = ""
@export var display_name: String = ""
@export var level: int = 1
@export var exp: int = 0
@export var mhp: int = 30
@export var chp: int = 30
@export var atk: int = 8
@export var dex: int = 10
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


func heal_full() -> void:
	chp = mhp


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
	atk += LEVEL_UP_ATK_GAIN
	dex += LEVEL_UP_DEX_GAIN
	return {
		"new_level": level,
		"mhp_gain": LEVEL_UP_MHP_GAIN,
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


func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"level": level,
		"exp": exp,
		"mhp": mhp,
		"chp": chp,
		"atk": atk,
		"dex": dex,
	}


static func from_dict(data: Dictionary) -> CharacterData:
	var ch: CharacterData = CharacterData.new()
	ch.id = String(data.get("id", ""))
	ch.display_name = String(data.get("display_name", "모험가"))
	ch.level = maxi(1, int(data.get("level", 1)))
	ch.exp = maxi(0, int(data.get("exp", 0)))
	ch.mhp = maxi(1, int(data.get("mhp", 30)))
	ch.chp = clampi(int(data.get("chp", ch.mhp)), 0, ch.mhp)
	ch.atk = maxi(1, int(data.get("atk", 8)))
	ch.dex = maxi(1, int(data.get("dex", 10)))
	ch.standing_texture_path = ch.get_default_standing_path()
	ch.face_texture_path = ch.get_default_face_path()
	return ch
