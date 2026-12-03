class_name SkillData
extends Resource

## 데이터 주도 스킬·마법 정의 리소스.
## Godot 인스펙터에서 새 .tres 파일을 생성해 코드 수정 없이 스킬과 커스텀 VFX(.tscn)를 추가할 수 있다.

enum EffectType {
	DAMAGE,
	HEAL,
}

enum TargetType {
	ENEMY_SINGLE,
	ENEMY_ALL,
	ALLY_SINGLE,
	ALLY_ALL,
}

enum SpawnMode {
	ON_TARGET,
	SCREEN_CENTER,
}

@export var id: String = ""
@export var display_name: String = ""
@export var mp_cost: int = 3
@export var effect_type: EffectType = EffectType.DAMAGE
@export var target_type: TargetType = TargetType.ENEMY_SINGLE
@export var power: int = 12
@export_multiline var description: String = ""

@export_group("VFX")
@export var vfx_preset: VFXPreset = null
@export var vfx_scene: PackedScene = null
@export var vfx_color: Color = Color.WHITE
@export_range(0.1, 2.0, 0.05) var vfx_duration: float = 0.35
@export var vfx_spawn_mode: SpawnMode = SpawnMode.ON_TARGET
