class_name EnemyData
extends Resource

## 적 몬스터 정의 리소스.
## Godot 인스펙터에서 새 .tres 파일을 생성해 몬스터를 추가할 수 있다.
## sprite_texture가 비어 있더라도 fallback_texture_path의 PNG를 자동 탐색하며,
## 이미지가 없으면 UI에서 단색 사각형 + 이름 라벨로 폴백 렌더링한다.

@export var id: String = ""
@export var display_name: String = ""
@export var mhp: int = 20
@export var atk: int = 5
@export var dex: int = 8
@export var exp_reward: int = 25
@export var gold_reward: int = 10
@export var sprite_texture: Texture2D
@export var fallback_texture_path: String = ""
@export var fallback_color: Color = Color(0.32, 0.58, 0.42, 1.0)


func resolve_texture() -> Texture2D:
	if sprite_texture != null:
		return sprite_texture

	if fallback_texture_path.is_empty():
		return null

	if ResourceLoader.exists(fallback_texture_path):
		var resource: Resource = load(fallback_texture_path)
		if resource is Texture2D:
			return resource as Texture2D
	elif FileAccess.file_exists(fallback_texture_path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(fallback_texture_path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)

	return null
