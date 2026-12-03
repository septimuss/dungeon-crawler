# [SPEC-07.6] 데이터 주도 스프라이트 시트 VFX 표준 시스템 (`VFXPreset` + HDR Glow + 실시간 프리뷰)

## 1. 작업 개요 및 전제
- **목표**: 매번 개별 `.tscn` 이펙트 씬을 수동 작성하지 않고, **4×4 스프라이트 시트 + `VFXPreset`(`.tres`) 데이터만 등록하면 공용 셰이더(검은 배경 제거·HDR Glow)와 스케일 펀치·보조 스파크 파티클이 자동 적용되는 표준 VFX 파이프라인**을 구축한다.
- **기존 프로젝트 통합 (`SPEC-05`, `SPEC-07`, `SPEC-07.5` 호환)**:
  - 현재 프로젝트는 3D 던전(`main.tscn`) + 2D 전투 UI(`CanvasLayer`) 혼합 구조이므로, 기존 `EnvironmentController`의 3D 하늘/안개/조명과 충돌하지 않도록 메인 씬과 독립 2D 프리뷰 씬의 `WorldEnvironment` 역할을 명확히 분리한다.
  - 기존 `SkillData.vfx_scene`은 하위 호환으로 유지하되, 신규 `SkillData.vfx_preset`이 지정되어 있으면 `BaseVFX.tscn`으로 우선 재생한다.

## 2. 추가 및 수정 파일 구조

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://project.godot` | 수정 | `rendering/viewport/hdr_2d = true` 활성화 |
| `res://vfx/shaders/vfx_master.gdshader` | 신규 | 공용 2D VFX 셰이더 (`blend_mix` 기본: `remove_black_bg`, `black_cutoff`, `hdr_boost`, `glow_threshold`, `tint_color`) |
| `res://vfx/shaders/vfx_master_add.gdshader` | 신규 | `render_mode blend_add;` 변형 셰이더 (`use_additive == true` 시 자동 적용, uniform 완전 동일) |
| `res://scripts/data/vfx_preset.gd` | 신규 | `VFXPreset` (`Resource` 클래스): 스프라이트 시트·재생·셰이더·연출 파라미터 통합 데이터 |
| `res://scenes/vfx/base_vfx.tscn` | 신규 | 공용 재사용 VFX 씬 (`SkillVfxBase` 상속 + `Sprite2D` + `GPUParticles2D`) |
| `res://scripts/combat/base_vfx.gd` | 신규 | `VFXPreset`을 받아 셰이더/프레임/스케일 펀치/보조 스파크 자동 실행 후 `queue_free()` |
| `res://vfx/VFXPreview.tscn` + `vfx_preview.gd` | 신규 | 독립 실행(`F6`) 가능한 실시간 튜닝 프리뷰 씬 (`BG_CANVAS` Glow + 우측 슬라이더/체크박스 UI + Space 재생) |
| `res://resources/vfx/fireball.tres` | 신규 | 화염 폭발 프리셋 (`res://assets/vfx/fireball_4x4.png` 연결) |
| `res://resources/vfx/impact_gold.tres` | 신규 | 황금빛 타격 임팩트 프리셋 (`res://assets/vfx/impact_gold_4x4.png` 연결, 파일 없으면 폴백) |
| `res://resources/vfx/lightning_orb.tres` | 신규 | 전기 플라즈마 구체 프리셋 (`res://assets/vfx/lightning_orb_4x4.png` 연결, 파일 없으면 폴백) |
| `res://scripts/data/skill_data.gd` | 수정 | `@export var vfx_preset: VFXPreset = null` 추가 |
| `res://resources/skills/fireball.tres`, `power_strike.tres` | 수정 | `vfx_preset`에 각각 `resources/vfx/fireball.tres`, `impact_gold.tres` 연결 |
| `res://scripts/environment_controller.gd` | 수정 | 메인 씬 단일 `WorldEnvironment`에 `glow_enabled = true` 설정 및 전투 시 VFX 레이어만 Glow 적용되도록 `background_canvas_max_layer` 관리 |
| `res://scripts/combat/combat_ui.gd` | 수정 | `VfxLayer`가 Glow 대상 레이어에 속하도록 계층 정리(일반 HUD/파티 바는 Glow 비영향), `play_skill_vfx()`에서 `vfx_preset` → `vfx_scene` → 폴백 순으로 재생 |
| `res://docs/SPEC_07_6_LOG.md` | 신규 | 작업 완료 후 표준 VFX 제작·튜닝 절차 및 레이어 구성 기록 |

## 3. HDR 2D 및 `WorldEnvironment` Glow 설정 (3D+2D 충돌 방지)
1. **`project.godot`**: `Rendering > Viewport > HDR 2D` (`rendering/viewport/hdr_2d = true`) 활성화.
2. **프리뷰 씬 (`res://vfx/VFXPreview.tscn`)**:
   - 독립 2D 씬이므로 전용 `WorldEnvironment`를 배치하고 `background_mode = BG_CANVAS`, `glow_enabled = true`, `glow_hdr_threshold = 1.0`, `glow_intensity = 0.8`, `glow_bloom = 0.25`, `glow_blend_mode = GLOW_BLEND_MODE_ADDITIVE`로 설정한다.
   - 우측 튜닝 UI는 `WorldEnvironment.background_canvas_max_layer`보다 높은 `layer`의 `CanvasLayer`에 배치해 UI 텍스트가 번지지 않도록 분리한다.
3. **메인 씬 (`res://scenes/main.tscn` & `EnvironmentController`)**:
   - 별도의 `WorldEnvironment`를 중복 추가하지 않고, 기존 `EnvironmentController`의 단일 `Environment`에 `glow_enabled = true`, `glow_hdr_threshold = 1.05`를 설정한다.
   - 전투 중 `VfxLayer`만 Glow의 영향을 받고 `PartyBar` / `CommandPanel` / `BattleLog` UI 텍스트는 번지지 않도록 `CanvasLayer` 레이어 분리 또는 `background_canvas_max_layer` 설정을 명확히 문서화(`SPEC_07_6_LOG.md`)한다.

## 4. 공용 VFX 셰이더 (`vfx_master.gdshader` / `vfx_master_add.gdshader`)
- `shader_type canvas_item;`
- `vfx_master_add.gdshader`는 상단에 `render_mode blend_add;`를 선언하며, 두 셰이더는 아래 uniform을 완전히 동일하게 제공한다:
  - `uniform bool remove_black_bg = false;`
  - `uniform float black_cutoff : hint_range(0.0, 0.5) = 0.05;`
  - `uniform float hdr_boost : hint_range(0.5, 5.0) = 1.8;`
  - `uniform float glow_threshold : hint_range(0.0, 1.0) = 0.5;`
  - `uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);`
- **프래그먼트 처리 로직**:
  1. `vec4 tex = texture(TEXTURE, UV);`
  2. 픽셀 휘도 `float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));` 계산.
  3. `remove_black_bg == true`일 때: `float bg_alpha = smoothstep(black_cutoff, black_cutoff + 0.15, luma);`를 계산해 `tex.a *= bg_alpha;` 적용.
  4. **코어 중심 HDR 부스트**: `float core_mask = smoothstep(glow_threshold, 1.0, luma);`를 계산해 `float boost = mix(1.0, hdr_boost, core_mask);`로 밝은 코어 영역에만 `hdr_boost`가 강하게 걸리도록 `rgb = tex.rgb * tint_color.rgb * boost;` 출력 (`COLOR = vec4(rgb, tex.a * tint_color.a);`).

## 5. 데이터 기반 VFX 구조 (`VFXPreset`, `BaseVFX`)

### 5.1 `VFXPreset` (`class_name VFXPreset extends Resource`)
- `@export var texture: Texture2D`
- `@export var fallback_texture_path: String = ""` (파일 미존재 시 폴백 경로)
- `@export var hframes: int = 4`
- `@export var vframes: int = 4`
- `@export var total_frames: int = 15`
- `@export_range(1.0, 60.0, 1.0) var fps: float = 24.0`
- `@export var base_scale: float = 1.0`
- `@export var use_additive: bool = true`
- `@export var remove_black_bg: bool = false`
- `@export_range(0.0, 0.5, 0.01) var black_cutoff: float = 0.05`
- `@export_range(0.5, 5.0, 0.05) var hdr_boost: float = 1.8`
- `@export_range(0.0, 1.0, 0.05) var glow_threshold: float = 0.5`
- `@export var tint_color: Color = Color.WHITE`
- `@export var scale_punch: bool = true`
- `@export var spawn_sparks: bool = true`
- `@export var spark_color: Color = Color(1.0, 0.75, 0.3, 1.0)`

### 5.2 `BaseVFX.tscn` + `base_vfx.gd` (`extends SkillVfxBase`)
- 구성: 루트 `Control` (`mouse_filter = MOUSE_FILTER_IGNORE`) 아래 `Sprite2D` (`centered = true`) + `GPUParticles2D` (`one_shot = true`, `explosiveness = 0.85`).
- `play_preset(preset: VFXPreset, auto_free: bool = true) -> void`:
  1. `preset.use_additive`에 따라 `vfx_master_add.gdshader` 또는 `vfx_master.gdshader`로 `ShaderMaterial`을 생성하고 모든 uniform을 주입한다.
  2. `duration = float(preset.total_frames) / maxf(1.0, preset.fps)`로 계산해 `Sprite2D.frame`을 `0`에서 `total_frames`까지 재생한다.
  3. `scale_punch == true`일 때: 초기 `0.08초` 동안 `base_scale * 0.65 → base_scale * 1.15 → base_scale * 1.0`으로 탄력 있는 스케일 펀치 Tween을 적용한다.
  4. `spawn_sparks == true`일 때: 방사형 `ParticleProcessMaterial` + `spark_color * maxf(1.0, preset.hdr_boost)` (HDR 발광 입자)로 보조 스파크를 방출한다. (외부 파티클 이미지 없이 코드 생성 `GradientTexture2D` 원형 입자 사용)
  5. 스프라이트 재생과 파티클 수명이 모두 종료되면 `auto_free == true`일 때 자동으로 `queue_free()`한다.

## 6. 실시간 튜닝 프리뷰 씬 (`res://vfx/VFXPreview.tscn`)
- Godot 에디터에서 **`F6`(현재 씬 실행)**으로 즉시 띄워 튜닝할 수 있는 전용 툴 씬을 구현한다.
- **중앙 뷰**: 어두운 단색 배경(`Color(0.05, 0.05, 0.07)`) 중앙에 `Space` 키(또는 `[재생]` 버튼)를 누를 때마다 현재 선택된 `VFXPreset`을 `BaseVFX`로 재생한다.
- **우측 튜닝 패널 (Glow 비영향 `CanvasLayer`)**:
  - 프리셋 선택 드롭다운 (`fireball.tres`, `impact_gold.tres`, `lightning_orb.tres` 전환)
  - 실시간 조절 슬라이더/체크박스: `fps`, `hdr_boost`, `glow_threshold`, `black_cutoff`, `base_scale`, `use_additive`, `remove_black_bg`, `scale_punch`, `spawn_sparks`
  - 현재 튜닝값을 바로 확인할 수 있는 수치 라벨 및 `[현재 프리셋 저장]` 버튼 (`ResourceSaver.save()` — 에디터 실행 중 즉시 `.tres` 반영).
- **기본 프리셋 3종 (`res://resources/vfx/`)**:
  1. `fireball.tres`: `res://assets/vfx/fireball_4x4.png`, `use_additive = true`, `remove_black_bg = false`, `hdr_boost = 1.8`, `spark_color = 주황`
  2. `impact_gold.tres`: `res://assets/vfx/impact_gold_4x4.png`, `use_additive = true`, `remove_black_bg = true`, `hdr_boost = 2.2`, `spark_color = 황금색`
  3. `lightning_orb.tres`: `res://assets/vfx/lightning_orb_4x4.png`, `use_additive = true`, `remove_black_bg = true`, `hdr_boost = 2.4`, `spark_color = 하늘색/청백색`
  *(참고: `impact_gold_4x4.png`, `lightning_orb_4x4.png` 파일이 아직 폴더에 없더라도 에러 없이 폴백 텍스처로 프리뷰가 열리도록 방어 처리한다.)*

## 7. 완료 검증 기준 및 작업 로그 저장
1. `VFXPreview.tscn`을 `F6`으로 실행해 `Space`를 누르면 `fireball.tres` 4×4 스프라이트 시트가 HDR Glow + 스케일 펀치 + 스파크 파티클과 함께 재생되며, 우측 UI 슬라이더·체크박스 변경이 즉시 반영된다.
2. `VFXPreview.tscn` 우측 UI 텍스트에는 Glow 번짐이 발생하지 않는다.
3. `main.tscn` (`F5`) 전투에서 `파이어볼`, `강타` 시전 시 `SkillData.vfx_preset`을 통해 `BaseVFX`가 정상 재생되고 종료 후 노드 누수가 없으며, 기존 3D 던전(실내·야외 숲)의 하늘/조명이 깨지지 않는다.
4. **작업 완료 후**: 추가·수정 파일 목록, 새 4×4 시트로 `VFXPreset` `.tres`를 추가하고 프리뷰에서 튜닝·저장하는 워크플로우를 `res://docs/SPEC_07_6_LOG.md`에 저장한다.