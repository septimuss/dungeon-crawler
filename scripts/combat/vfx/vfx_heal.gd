extends SkillVfxBase

## 샘플 3: 치유 빛가루 상승 이펙트 (heal.tres, party_heal.tres 연결).

@onready var _glow: Polygon2D = $HealGlow
@onready var _particles: CPUParticles2D = $HealParticles


func _on_play(color: Color, duration: float) -> void:
	var soft_color: Color = color.lerp(Color.WHITE, 0.35)

	if _glow != null:
		_glow.color = Color(soft_color.r, soft_color.g, soft_color.b, 0.72)
		_glow.position = Vector2(0.0, 22.0)
		_glow.scale = Vector2(0.55, 0.40)
		_glow.modulate = Color(1.0, 1.0, 1.0, 1.0)

		var tween: Tween = create_tween()
		tween.set_parallel(true)
		tween.tween_property(_glow, "position", Vector2(0.0, -34.0), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(_glow, "scale", Vector2(1.15, 1.15), duration * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_glow, "modulate:a", 0.0, duration * 0.75).set_delay(duration * 0.25)

	if _particles != null:
		_particles.color = color
		_particles.lifetime = maxf(0.25, duration * 0.95)
		_particles.restart()
		_particles.emitting = true
