extends SkillVfxBase

## 샘플 2 (SPEC-07.5 추가 요청): 4x4 파이어볼 스프라이트 시트 폭발 이펙트 (fireball.tres 연결).
## fireball_4x4.png의 0~15번 프레임(0~14 화염 폭발 + 15 빈 프레임)을 duration 동안 순차 재생하며
## 동시에 scale을 0.85 -> 1.18로 부드럽게 확대한다.

const TOTAL_FRAMES: int = 16

@onready var _sprite: Sprite2D = $FireballSprite
var _base_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	super._ready()
	if _sprite != null:
		_base_scale = _sprite.scale


func _on_play(color: Color, duration: float) -> void:
	if _sprite == null:
		return

	_sprite.frame = 0
	_sprite.scale = _base_scale * 0.85
	# 원본 화염 컬러를 유지하면서 vfx_color를 은은하게 반영
	_sprite.modulate = Color.WHITE.lerp(color, 0.15)
	_sprite.modulate.a = 1.0

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_method(_set_sprite_frame_progress, 0.0, 1.0, duration)
	tween.tween_property(_sprite, "scale", _base_scale * 1.18, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_sprite_frame_progress(t: float) -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	var frame_idx: int = clampi(int(floorf(t * float(TOTAL_FRAMES - 1) + 0.0001)), 0, TOTAL_FRAMES - 1)
	if t >= 0.999:
		frame_idx = TOTAL_FRAMES - 1
	_sprite.frame = frame_idx
