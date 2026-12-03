extends SkillVfxBase

## 샘플 1: 대각선 검기/섬광 참격 이펙트 (power_strike.tres 기본 연결).

@onready var _blade_pivot: Node2D = $BladePivot
@onready var _outer_blade: Polygon2D = $BladePivot/OuterBlade
@onready var _core_blade: Polygon2D = $BladePivot/CoreBlade
@onready var _impact_flash: Polygon2D = $ImpactFlash
@onready var _sparks: CPUParticles2D = $Sparks


func _on_play(color: Color, duration: float) -> void:
	var core_color: Color = color.lerp(Color.WHITE, 0.72)

	if _outer_blade != null:
		_outer_blade.color = color
	if _core_blade != null:
		_core_blade.color = core_color
	if _impact_flash != null:
		_impact_flash.color = core_color
		_impact_flash.scale = Vector2(0.2, 0.2)
		_impact_flash.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if _blade_pivot != null:
		_blade_pivot.position = Vector2(56.0, -56.0)
		_blade_pivot.scale = Vector2(0.25, 1.25)
		_blade_pivot.modulate = Color(1.0, 1.0, 1.0, 1.0)

		var sweep_dur: float = duration * 0.42
		var fade_dur: float = duration * 0.58

		var tween: Tween = create_tween()
		tween.set_parallel(true)
		tween.tween_property(_blade_pivot, "position", Vector2(-34.0, 34.0), sweep_dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.tween_property(_blade_pivot, "scale", Vector2(1.30, 0.85), sweep_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.chain().set_parallel(true)
		tween.tween_property(_blade_pivot, "scale", Vector2(1.45, 0.12), fade_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(_blade_pivot, "modulate:a", 0.0, fade_dur)

	if _impact_flash != null:
		var flash_tween: Tween = create_tween()
		flash_tween.set_parallel(true)
		flash_tween.tween_property(_impact_flash, "scale", Vector2(1.35, 1.35), duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flash_tween.tween_property(_impact_flash, "modulate:a", 0.0, duration * 0.70).set_delay(duration * 0.10)

	if _sparks != null:
		_sparks.color = color
		_sparks.lifetime = maxf(0.18, duration * 0.9)
		_sparks.restart()
		_sparks.emitting = true
