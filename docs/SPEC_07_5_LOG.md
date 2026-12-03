# SPEC-07.5 구현 로그 (스킬 VFX 리소스 슬롯 구조, 기본 연출 3종 및 파이어볼 4×4 스프라이트 시트 적용)

- **작성일**: 2026-12-02
- **기준 스펙**: `docs/SPEC_07_5_Skill_VFX.md` (추가 요청 포함)
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/skill_data.gd` | 수정 | `enum SpawnMode { ON_TARGET, SCREEN_CENTER }` 및 `@export var vfx_scene: PackedScene`, `vfx_color: Color`, `vfx_duration: float`, `vfx_spawn_mode: SpawnMode` 추가 |
| `res://scripts/combat/skill_vfx_base.gd` | 신규 | `SkillVfxBase` (`Control` 기반) 공용 VFX 베이스 스크립트. `play(color, duration)` 인터페이스, 자식 `AnimatedSprite2D` / `CPUParticles2D` 자동 시작, `duration + 0.15`초 후 자동 `queue_free()` 안전 소멸 구현 |
| `res://scripts/combat/vfx/vfx_slash.gd` | 신규 | `vfx_slash.tscn` 전용 연출 스크립트(대각선 검기 스윕 + 중앙 섬광 + 스파크 파티클) |
| `res://scripts/combat/vfx/vfx_fireball.gd` | 신규 | `vfx_fireball.tscn` 전용 연출 스크립트(`fireball_4x4.png` 0~15 프레임 순차 재생 + `scale 0.85 -> 1.18` 폭발 확대 Tween) |
| `res://scripts/combat/vfx/vfx_heal.gd` | 신규 | `vfx_heal.tscn` 전용 연출 스크립트(상승 빛가루 `CPUParticles2D` + 상승 발광 글로우) |
| `res://scenes/vfx/vfx_slash.tscn` | 신규 | 샘플 1: 참격 이펙트 씬 (`power_strike.tres` 연결) |
| `res://scenes/vfx/vfx_fireball.tscn` | 신규 | 샘플 2 (추가 요청): `res://assets/vfx/fireball_4x4.png` 4×4 `Sprite2D` 폭발 이펙트 씬 (`fireball.tres` 연결) |
| `res://scenes/vfx/vfx_heal.tscn` | 신규 | 샘플 3: 치유 빛가루 이펙트 씬 (`heal.tres`, `party_heal.tres` 연결) |
| `res://resources/skills/*.tres` | 수정 | `power_strike.tres`(`vfx_slash.tscn`, `0.35s`, `ON_TARGET`), `fireball.tres`(`vfx_fireball.tscn`, `0.55s`, `ON_TARGET`), `heal.tres`/`party_heal.tres`(`vfx_heal.tscn`, `0.45s`, `ON_TARGET`) 연결 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 적 스프라이트·하단 파티 바보다 앞 레이어에 `VfxLayer`(`MOUSE_FILTER_IGNORE`) 추가, 범용 `play_skill_vfx(skill, target_controls)` 재생기(`SkillVfxBase` + 일반 `AnimatedSprite2D`/`CPUParticles2D`/`GPUParticles2D`/`AnimationPlayer` 자동 시작 + 안전 타이머 소멸) 및 `vfx_scene == null` 코드 섬광 폴백 구현 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `skill_vfx_requested` 시그널 추가 및 `_execute_ally_skill()` 내 VFX 발동·임팩트/종료 타이밍(`vfx_duration`) 연동 |
| `res://docs/SPEC_07_5_LOG.md` | 신규 | 구현 요약 및 커스텀 스프라이트 시트(`AnimatedSprite2D` / `Sprite2D`)·쉐이더 `.tscn` 교체 가이드 기록 |

---

## 2. 커스텀 스킬 VFX(`.tscn`) 제작 및 교체 가이드

코드 수정 없이 원하는 형식의 `.tscn` 이펙트를 만들어 `SkillData.vfx_scene` 슬롯에 교체할 수 있습니다.

### 방법 A. `AnimatedSprite2D` 스프라이트 시트 이펙트 (스크립트 없이 바로 교체 가능)
1. 새 씬을 만들고 루트 노드를 `Node2D` 또는 `Control`로 설정합니다(예: `res://scenes/vfx/vfx_lightning.tscn`).
2. 자식으로 `AnimatedSprite2D`를 추가하고, `SpriteFrames`에 스프라이트 시트 프레임을 등록합니다(`loop = false`, 원하는 FPS 설정).
3. `res://resources/skills/<스킬>.tres`를 열고 인스펙터의 **VFX** 섹션에서:
   - `Vfx Scene`: `vfx_lightning.tscn` 드래그 앤 드롭
   - `Vfx Color`: 틴트 색상(원본 색 유지 시 `Color.WHITE`)
   - `Vfx Duration`: 재생 시간(초)
   - `Vfx Spawn Mode`: 대상별 동시 생성은 `ON_TARGET`, 중앙 1회 생성은 `SCREEN_CENTER`
4. 실행 시 `CombatUI.play_skill_vfx()`가 내부 `AnimatedSprite2D.play()`를 자동 시작하고, `vfx_duration + 0.15`초 뒤 자동 `queue_free()`로 정리합니다.

### 방법 B. `Sprite2D` 4×4 / N×M 스프라이트 시트 + Tween (`SkillVfxBase` 상속)
- `res://scenes/vfx/vfx_fireball.tscn` + `res://scripts/combat/vfx/vfx_fireball.gd`를 템플릿으로 복제합니다.
- `Sprite2D`의 `texture`, `hframes`, `vframes`를 새 시트에 맞게 변경하고, 스크립트의 `TOTAL_FRAMES`와 스케일/회전 Tween만 조정해 새 스킬 `.tres`의 `vfx_scene`에 연결합니다.

### 방법 C. 쉐이더(`ShaderMaterial`) 또는 파티클(`CPUParticles2D` / `GPUParticles2D`) 이펙트
1. 루트에 `SkillVfxBase`를 붙인 `Control` 씬을 생성합니다.
2. 자식에 `ColorRect`(쉐이더용 `ShaderMaterial` 할당) 또는 `CPUParticles2D`를 중앙(`position = Vector2.ZERO` 기준)에 배치합니다.
3. 쉐이더 파라미터 애니메이션이 필요하다면 `SkillVfxBase`를 상속한 스크립트에서 `_on_play(color, duration)`을 오버라이드해 `material.set_shader_parameter("progress", ...)`를 `create_tween().tween_method(...)`로 구동합니다.
4. 별도 스크립트 없이 `CPUParticles2D` / `AnimationPlayer`만 배치해도 `CombatUI.play_skill_vfx()`가 자동으로 시작 및 정리합니다.

### 폴백 동작 (`vfx_scene == null`)
- 새 스킬 `.tres`에서 `vfx_scene`을 비워 두면 `CombatUI`가 `vfx_color` 기반의 코드 섬광 플래시(스케일 확대 + 알파 페이드아웃)를 자동 재생합니다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable`)

- **SPEC-07.5 자동화 검증 (`--headless`)**: **23 / 23 항목 통과 (0 failed)**
  1. 4개 스킬 `.tres`의 `vfx_scene`, `vfx_duration`(`fireball.tres = 0.55`), `vfx_spawn_mode` 연결 확인.
  2. `vfx_fireball.tscn`의 `SkillVfxBase` 상속, 중앙 정렬 4×4 `Sprite2D`(`fireball_4x4.png`), 프레임 `0 → 7 → 15` 순차 진행 및 `scale 0.85 → 1.18` 확대 Tween 검증.
  3. `VfxLayer`의 최상단 레이어 순서(적·파티 바 앞) 및 `MOUSE_FILTER_IGNORE` 입력 통과 확인.
  4. `ON_TARGET`(적 3체 동시 3개 생성) / `SCREEN_CENTER`(1개 생성) / `vfx_scene == null` 폴백 / `SkillVfxBase` 미상속 일반 `CPUParticles2D` 커스텀 씬 자동 시작 및 종료 후 잔여 노드 `0`개 정리 검증.
  5. 전투 실행 중 4종 스킬(`강타`, `파이어볼`, `치유`, `전체 치유`)의 `skill_vfx_requested` 연동 및 종료 후 메모리 누수 없음 확인.
- **SPEC-07 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed)**
- **실렌더링 시각 확인 (Forward+ D3D12)**: `강타` 대각선 참격, `파이어볼` 4×4 스프라이트 시트 적 3체 동시 폭발, `전체 치유` 하단 6인 파티 바 위 상승 빛가루 이펙트 캡처 확인 완료.
