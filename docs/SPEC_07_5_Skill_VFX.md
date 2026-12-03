# [SPEC-07.5] 스킬 이펙트(VFX) 리소스 슬롯 구조 및 기본 연출 샘플 구축

## 1. 작업 개요 및 전제
- **목표**: `SPEC-07`(`docs/SPEC_07_LOG.md`)에서 구현된 `SkillData`에 **범용 이펙트 리소스 슬롯(`vfx_scene: PackedScene`)**을 추가하여, 추후 스프라이트 시트 애니메이션(`AnimatedSprite2D`), 파티클(`CPUParticles2D`), 쉐이더(`ShaderMaterial`) 등 어떤 형식의 `.tscn` 이펙트든 코드 수정 없이 스킬에 연결할 수 있는 파이프라인을 구축한다.
- **기존 동작 유지**: `SPEC-07`의 MP 소모, 스킬 타겟팅, 좌상단 간략 배틀 로그, 적 피격 플래시/흔들림, 아군 회복 플래시를 유지하면서 VFX 재생을 자연스럽게 동기화한다.

## 2. 추가 및 수정 파일 구조

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/skill_data.gd` | 수정 | `vfx_scene: PackedScene`, `vfx_color: Color`, `vfx_duration: float`, `vfx_spawn_mode: SpawnMode` 추가 |
| `res://scripts/combat/skill_vfx_base.gd` | 신규 | 스킬 VFX 씬 공용 베이스 스크립트 (`Control` 기반, `play(color, duration)` 및 자동 소멸) |
| `res://scenes/vfx/vfx_slash.tscn` | 신규 | 샘플 1: 참격 이펙트 (`power_strike.tres` 연결 — 대각선 검기/섬광 연출) |
| `res://scenes/vfx/vfx_fireball.tscn` | 신규 | 샘플 2: 화염 폭발 이펙트 (`fireball.tres` 연결 — 폭발 파동 + `CPUParticles2D` 불꽃) |
| `res://scenes/vfx/vfx_heal.tscn` | 신규 | 샘플 3: 치유 빛가루 이펙트 (`heal.tres`, `party_heal.tres` 연결 — 상승 `CPUParticles2D`) |
| `res://resources/skills/*.tres` | 수정 | 기존 4개 스킬 리소스에 샘플 `vfx_scene`, `vfx_color`, `vfx_duration`, `vfx_spawn_mode` 연결 |
| `res://scripts/combat/combat_ui.gd` | 수정 | `VfxLayer` 추가 및 `play_skill_vfx(skill, target_controls)` 범용 재생기 + `vfx_scene == null` 폴백 연출 구현 |
| `res://scripts/combat/combat_manager.gd` | 수정 | 스킬 실행 시 `CombatUI.play_skill_vfx()` 호출 및 `vfx_duration` 기반 연출 타이밍 연동 |
| `res://docs/SPEC_07_5_LOG.md` | 신규 | 구현 요약 및 스프라이트 시트(`AnimatedSprite2D`)·쉐이더 `.tscn` 커스텀 이펙트 교체 가이드 기록 |

## 3. `SkillData` VFX 필드 규약 (`skill_data.gd`)
- `enum SpawnMode { ON_TARGET, SCREEN_CENTER }`
- `@export var vfx_scene: PackedScene = null` — 스프라이트 애니메이션·파티클·쉐이더 `.tscn` 연결 슬롯
- `@export var vfx_color: Color = Color.WHITE` — 기본 틴트 및 `vfx_scene == null`일 때 폴백 색상
- `@export_range(0.1, 2.0, 0.05) var vfx_duration: float = 0.35` — 이펙트 재생 시간(초)
- `@export var vfx_spawn_mode: SpawnMode = SpawnMode.ON_TARGET`
  - `ON_TARGET`: 단일/다수 대상 각각의 UI 슬롯 중앙에 생성 (예: `강타`, `치유`)
  - `SCREEN_CENTER`: 적 영역 중앙 또는 화면 중앙에 1회 크게 생성 (예: `파이어볼`, `전체 치유`)

## 4. 범용 VFX 재생기 및 안전 소멸 (`skill_vfx_base.gd`, `combat_ui.gd`)

### 4.1 `VfxLayer` 레이어링
- `CombatUI` 내부에 전체 화면 크기의 `VfxLayer` (`Control`, `mouse_filter = Control.MOUSE_FILTER_IGNORE`)를 두고, 적 스프라이트 및 하단 파티 바보다 **앞 레이어**에 배치한다.

### 4.2 어떤 `.tscn`이든 수용하는 재생 규칙 (`play_skill_vfx`)
- `skill.vfx_scene != null`일 때:
  - 인스턴스를 `VfxLayer`에 추가하고 대상 `Control`의 `get_global_rect().get_center()`(또는 `SCREEN_CENTER` 좌표)에 배치한다.
  - 인스턴스에 `play(color, duration)` 메서드가 있으면 호출하고, **`SkillVfxBase`를 상속하지 않은 일반 `AnimatedSprite2D` / `CPUParticles2D` / 쉐이더 씬**이라도 내부 `AnimatedSprite2D.play()` / `CPUParticles2D.emitting = true`를 자동 시작한다.
  - `vfx_duration` (+ 약간의 여유 0.15초) 후 인스턴스가 아직 유효하면 `queue_free()`로 자동 정리해 메모리 누수를 방지한다.
- `skill.vfx_scene == null`일 때 (폴백):
  - 대상 중앙에 `skill.vfx_color` 색상의 원형/사각 섬광 플래시(Tween 스케일 확대 + 알파 페이드아웃)를 코드로 생성해 재생한다.

## 5. 테스트용 기본 VFX 샘플 3종 (`res://scenes/vfx/`)
외부 이미지 없이 Godot 기본 노드(`ColorRect`/`Polygon2D`/`CPUParticles2D` + 간단한 쉐이더 또는 Tween)로 바로 동작하는 템플릿 3종을 제작해 기존 스킬에 연결한다:
1. `vfx_slash.tscn` → `power_strike.tres` (`vfx_color = Color(1.0, 0.95, 0.75)`, `ON_TARGET`)
2. `vfx_fireball.tscn` → `fireball.tres` (`vfx_color = Color(1.0, 0.45, 0.15)`, `SCREEN_CENTER`)
3. `vfx_heal.tscn` → `heal.tres` (`ON_TARGET`), `party_heal.tres` (`ON_TARGET`, `vfx_color = Color(0.35, 1.0, 0.55)`)

## 6. 완료 검증 기준 및 작업 로그 저장
1. `강타`, `파이어볼`, `치유`, `전체 치유` 시전 시 각각 지정된 위치(`ON_TARGET` / `SCREEN_CENTER`)에서 서로 다른 VFX 씬이 재생되고 종료 후 노드 잔여물 없이 정리된다.
2. 새 `SkillData`에서 `vfx_scene`을 비워 두어도 에러 없이 `vfx_color` 기반 폴백 이펙트가 정상 재생된다.
3. VFX 재생 중 마우스/키보드 입력이 꼬이거나 기존 피격 플래시·좌상단 배틀 로그와 겹쳐 깨지지 않는다.
4. **작업 완료 후**: 추가·수정 파일 목록과 함께, 사용자가 나중에 스프라이트 시트(`AnimatedSprite2D`)나 쉐이더 `.tscn`을 만들어 `SkillData.vfx_scene`에 교체하는 절차를 `res://docs/SPEC_07_5_LOG.md`에 저장한다.

## [SPEC-07.5 추가 요청] 파이어볼 4×4 스프라이트 시트 이펙트 적용
- `res://assets/vfx/fireball_4x4.png` (4×4 그리드, 0~14번 총 15프레임 + 15번 빈 프레임)를 사용해 `res://scenes/vfx/vfx_fireball.tscn`을 구현한다.
- 루트는 `SkillVfxBase`(`Control`)로 두고, 내부에 중앙 정렬된 `Sprite2D` (`texture = fireball_4x4.png`, `hframes = 4`, `vframes = 4`, `centered = true`)를 배치한다.
- `play(color, duration)` 호출 시:
  - `duration` (기본 `0.55`초 권장) 동안 `Sprite2D.frame`을 `0`에서 `15`까지 순차 재생한다.
  - 동시에 `scale`을 `0.85 → 1.18`로 부드럽게 확대(`Tween`)하여 폭발 타격감을 강조한다.
  - `fireball.tres`의 `vfx_scene`에 `vfx_fireball.tscn`을 연결하고, `vfx_duration = 0.55`, `vfx_spawn_mode = ON_TARGET`(또는 `SCREEN_CENTER`, 전체 공격 시 각 적 위 동시 폭발을 원하면 `ON_TARGET`)으로 설정한다.
