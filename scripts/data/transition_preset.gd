class_name TransitionPreset
extends Resource

## 다이아몬드 화면 전환 프리셋 데이터 리소스.
## 호출부와 연출 정의를 분리하여, 전환별 색상·타일 크기·속도·방향·활성 여부를 인스펙터에서 제어한다.

@export var id: StringName = &""
@export var enabled: bool = true
@export var fill_color: Color = Color(0.04, 0.04, 0.07, 1.0)
@export_range(8.0, 160.0, 1.0) var diamond_pixel_size: float = 48.0
@export_range(0.05, 2.0, 0.01) var close_duration: float = 0.35
@export_range(0.0, 1.0, 0.01) var hold_duration: float = 0.05
@export_range(0.05, 2.0, 0.01) var open_duration: float = 0.35
@export var sweep_direction: Vector2 = Vector2(1.0, 1.0)
@export var reverse_reveal: bool = true
@export_range(0.001, 0.15, 0.001) var edge_feather: float = 0.02
@export var trans_type: Tween.TransitionType = Tween.TRANS_CUBIC
@export var ease_type: Tween.EaseType = Tween.EASE_IN_OUT
@export var custom_shader: Shader = null
