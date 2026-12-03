class_name SkillVfxBase
extends Control

## 스킬 VFX 씬 공용 베이스 스크립트.
## Control 기반으로 UI 레이어(VfxLayer) 위에서 안전하게 재생되며,
## play(color, duration) 호출 시 하위 이펙트를 실행하고 종료 후 자동으로 queue_free() 된다.

const CLEANUP_GRACE_SECONDS: float = 0.15

var _cleanup_scheduled: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play(color: Color = Color.WHITE, duration: float = 0.35) -> void:
	var safe_duration: float = maxf(0.05, duration)
	_on_play(color, safe_duration)
	_schedule_auto_free(safe_duration + CLEANUP_GRACE_SECONDS)


## 서브클래스에서 구체적인 이펙트 연출을 오버라이드한다.
## 기본 구현은 자식 AnimatedSprite2D / CPUParticles2D를 자동 시작한다.
func _on_play(color: Color, _duration: float) -> void:
	_auto_start_children(self, color)


func _auto_start_children(node: Node, color: Color) -> void:
	for child: Node in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if child is AnimatedSprite2D:
			var anim_sp: AnimatedSprite2D = child as AnimatedSprite2D
			anim_sp.modulate = color
			anim_sp.play()
		elif child is CPUParticles2D:
			var particles: CPUParticles2D = child as CPUParticles2D
			particles.color = color
			particles.restart()
			particles.emitting = true
		_auto_start_children(child, color)


func _schedule_auto_free(delay_sec: float) -> void:
	if _cleanup_scheduled:
		return
	_cleanup_scheduled = true
	if not is_inside_tree():
		queue_free()
		return
	var timer: SceneTreeTimer = get_tree().create_timer(delay_sec)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(self):
			queue_free()
	)
