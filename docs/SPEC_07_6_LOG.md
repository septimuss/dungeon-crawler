# SPEC-07.6 구현 로그 (데이터 주도 스프라이트 시트 VFX 표준 시스템 + HDR Glow + 실시간 프리뷰)

- **작성일**: 2026-12-03
- **기준 스펙**: `docs/SPEC_07_6_VFX_Standard.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `rendering/viewport/hdr_2d = true`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://project.godot` | 수정 | `[rendering]` 섹션에 `viewport/hdr_2d=true` (`rendering/viewport/hdr_2d`) 활성화 |
| `res://vfx/shaders/vfx_master.gdshader` | 신규 | 공용 2D VFX 마스터 셰이더 (`blend_mix` 기본): `remove_black_bg`, `black_cutoff`, `hdr_boost`, `glow_threshold`, `tint_color` 및 코어 중심 HDR 부스트 |
| `res://vfx/shaders/vfx_master_add.gdshader` | 신규 | `render_mode blend_add;` 변형 공용 셰이더 (`use_additive == true` 시 자동 적용, uniform 5종 완전 동일) |
| `res://scripts/data/vfx_preset.gd` | 신규 | `VFXPreset` (`Resource`): 4×4 시트·프레임/FPS·셰이더·스케일 펀치·보조 스파크 통합 리소스, 미존재 이미지 시 절차적 4×4 폴백 시트 안전 대체 |
| `res://scenes/vfx/base_vfx.tscn` | 신규 | 공용 재사용 VFX 씬 (`Control` 루트 + `Sprite2D` + `GPUParticles2D`) |
| `res://scripts/combat/base_vfx.gd` | 신규 | `BaseVFX` (`SkillVfxBase` 상속): `play_preset(preset, auto_free)`로 공용 셰이더 주입, 0..N 프레임 재생, 초기 0.08초 스케일 펀치(`0.65 → 1.15 → 1.0`), 코드 생성 `GradientTexture2D` HDR 스파크 방출, 재생·파티클 종료 후 자동 `queue_free()` 및 실시간 파라미터 갱신(`update_live_preset`) |
| `res://vfx/VFXPreview.tscn` | 신규 | 독립 실행(`F6`) 가능한 실시간 튜닝 프리뷰 씬 (`BG_CANVAS` Glow + 레이어 분리 구조) |
| `res://vfx/vfx_preview.gd` | 신규 | 프리셋 드롭다운(`fireball.tres`, `impact_gold.tres`, `lightning_orb.tres` + 폴더 자동 스캔), `Space` / `[재생]` 버튼, 5종 슬라이더 + 4종 체크박스 실시간 반영, `[현재 프리셋 저장]` (`ResourceSaver.save`) |
| `res://resources/vfx/fireball.tres` | 신규 | 화염 폭발 프리셋 (`fireball_4x4.png`, `use_additive = true`, `remove_black_bg = false`, `hdr_boost = 1.8`, 주황 스파크) |
| `res://resources/vfx/impact_gold.tres` | 신규 | 황금빛 타격 임팩트 프리셋 (`impact_gold_4x4.png`, `use_additive = true`, `remove_black_bg = true`, `hdr_boost = 2.2`, 황금 스파크) |
| `res://resources/vfx/lightning_orb.tres` | 신규 | 전기 플라즈마 구체 프리셋 (`lightning_orb_4x4.png`, `use_additive = true`, `remove_black_bg = true`, `hdr_boost = 2.4`, 청백색 스파크) |
| `res://scripts/data/skill_data.gd` | 수정 | `VFX` 그룹에 `@export var vfx_preset: VFXPreset = null` 추가 (기존 `vfx_scene` 하위 호환 유지) |
| `res://resources/skills/fireball.tres` | 수정 | `vfx_preset`에 `res://resources/vfx/fireball.tres` 연결 |
| `res://resources/skills/power_strike.tres` | 수정 | `vfx_preset`에 `res://resources/vfx/impact_gold.tres` 연결 |
| `res://scripts/environment_controller.gd` | 수정 | 단일 `WorldEnvironment`에 `glow_enabled = true`, `glow_hdr_threshold = 1.05`, `background_canvas_max_layer = 2` 적용. 2D 전투 무대 진입(`combat_started`) 시에만 `BG_CANVAS` + `Camera3D.cull_mask = 0` 전환, 전투 종료(`combat_ended` / 탐험 복귀) 시 3D 바이옴(`BG_SKY` / `BG_COLOR`) 및 카메라 원복 |
| `res://scenes/main.tscn` | 수정 | 기존 `Environment_dungeon`에 Glow 기본값 반영 및 `EnvironmentController`에 `combat_manager`, `main_camera` 경로 연결 (단일 `WorldEnvironment` 유지) |
| `res://scripts/combat/combat_ui.gd` | 수정 | `VfxCanvasLayer`(`layer = 2`, Glow 대상)와 `CombatHudLayer`(`layer = 10`, Glow 비영향) 분리, `PartyBar` 플래시 색상을 SDR 범위(`<= 1.0`)로 유지해 텍스트 번짐 원천 방지, `play_skill_vfx()`에서 `vfx_preset` → `vfx_scene` → 폴백 순으로 재생 |
| `res://docs/SPEC_07_6_LOG.md` | 신규 | 표준 VFX 아키텍처, 레이어 분리 구성, 제작·튜닝 워크플로우 및 검증 결과 기록 |

---

## 2. 3D + 2D `WorldEnvironment` Glow 및 `CanvasLayer` 분리 구조

### 2.1 프리뷰 씬 (`res://vfx/VFXPreview.tscn`, 독립 2D)
- **전용 `WorldEnvironment`**: `background_mode = BG_CANVAS`, `background_canvas_max_layer = 5`, `glow_enabled = true`, `glow_hdr_threshold = 1.0`, `glow_intensity = 0.8`, `glow_bloom = 0.25`, `glow_blend_mode = GLOW_BLEND_MODE_ADDITIVE`.
- **레이어 구성**:
  - `BgLayer` (`CanvasLayer`, `layer = 0` ≤ 5): 어두운 단색 배경 `Color(0.05, 0.05, 0.07)`.
  - `VfxStageLayer` (`CanvasLayer`, `layer = 2` ≤ 5): 중앙 `BaseVFX` 재생 무대 (**HDR Glow 적용**).
  - `UiLayer` (`CanvasLayer`, `layer = 10` > 5): 좌상단 안내 문구 및 우측 튜닝 패널 (**Glow 완전 비영향 — 텍스트 번짐 없음**).

### 2.2 메인 씬 (`res://scenes/main.tscn` + `EnvironmentController` + `CombatUI`)
- **단일 `WorldEnvironment` 유지**: 중복 노드를 추가하지 않고 기존 `Main/WorldEnvironment`만 사용한다.
- **탐험 및 조우 배너(`EXPLORE` / `TOWN` / `ENCOUNTER_INTRO`)**:
  - 실내 던전은 `BG_COLOR`, 야외 숲(`forest`)은 `BG_SKY` + `DirectionalLight3D`를 그대로 유지하며 `glow_enabled = true`, `glow_hdr_threshold = 1.05`가 적용된다.
  - 조우 배너(`ENCOUNTER_INTRO`) 중에는 3D 던전 화면이 배너 뒤에 보여야 하므로 `BG_CANVAS` 전환을 지연한다.
- **2D 전투 무대(`INPUT_PHASE` / `EXECUTE_PHASE` / `ENDING`)**:
  - `CombatManager.combat_started` 시점에 `EnvironmentController`가 `env.background_mode = Environment.BG_CANVAS`, `env.background_canvas_max_layer = 2`로 전환하고, 3D 메시가 2D 전투 배경 위로 겹치지 않도록 `Camera3D.cull_mask`를 임시로 `0`으로 설정한다.
  - **전투 `CanvasLayer` 구성**:
    - `DebugHUD` (`layer = 1` ≤ 2): `BattleStage`(전투 배경·적 스프라이트·스탠딩 일러스트) 및 하단 `PartyStatusBar`. 모든 색상/텍스트가 SDR(`<= 1.0`)이므로 `glow_hdr_threshold = 1.05` 미만으로 유지되어 번짐이 발생하지 않는다.
    - `VfxCanvasLayer` (`layer = 2` ≤ 2): `VfxLayer` 전용 레이어. 적 스프라이트 및 하단 파티 바보다 앞에 그려지며 **HDR Glow가 적용**된다.
    - `CombatHudLayer` (`layer = 10` > 2): `TopLeftActorPanel`, `CommandPanel`, `SkillPanel`, `TopRightTargetPanel`, `BattleLogPanel`. `background_canvas_max_layer`보다 높은 레이어에 배치되어 **Glow 후처리에서 완전히 제외**된다.
  - 전투 종료(`combat_ended`) 또는 비전투 모드 전환 시 `EnvironmentController`가 `Camera3D.cull_mask`와 현재 바이옴의 3D `Environment`(`BG_SKY` / `BG_COLOR`)를 즉시 복원한다.

---

## 3. 새 4×4 스프라이트 시트로 표준 VFX 추가·튜닝 워크플로우

개별 `.tscn`이나 스크립트를 새로 만들지 않고 아래 4단계만으로 새 스킬 VFX를 추가할 수 있습니다.

1. **4×4 스프라이트 시트 배치**:
   - 새 시트 이미지를 `res://assets/vfx/<이펙트명>_4x4.png`에 복사합니다.
   - 검은 배경 이미지라도 알파 채널 작업 없이 바로 사용할 수 있습니다(`remove_black_bg = true`).
2. **`VFXPreset` 리소스 생성 (`res://resources/vfx/<이펙트명>.tres`)**:
   - 파일시스템 독에서 `res://resources/vfx/` 우클릭 → **새로 만들기 → 리소스 → `VFXPreset`** 선택(또는 기존 `.tres` 복제).
   - `texture`에 4×4 PNG 연결, `fallback_texture_path`에 경로 입력, `hframes = 4`, `vframes = 4`, `total_frames = 15`(빈 마지막 프레임 제외) 지정.
   - 검은 배경 제거가 필요하면 `remove_black_bg = true`, `black_cutoff = 0.05 ~ 0.08` 설정.
3. **실시간 프리뷰에서 튜닝 및 저장 (`res://vfx/VFXPreview.tscn`)**:
   - `res://vfx/VFXPreview.tscn`을 열고 **`F6`(현재 씬 실행)** 실행.
   - 우측 상단 프리셋 드롭다운에서 방금 추가한 `.tres`를 선택(폴더 자동 스캔 지원).
   - `Space` 키로 반복 재생하며 `FPS`, `HDR Boost`, `Glow Threshold`, `Black Cutoff`, `Base Scale`, `use_additive`, `remove_black_bg`, `scale_punch`, `spawn_sparks`를 실시간 조절.
   - 만족스러우면 **`[현재 프리셋 저장]`** 버튼을 눌러 즉시 `.tres`에 반영.
4. **스킬 리소스에 연결 (`res://resources/skills/<스킬>.tres`)**:
   - 대상 `SkillData` `.tres`의 **VFX → `Vfx Preset`** 슬롯에 생성한 `VFXPreset`을 연결하면 전투 시 `BaseVFX.tscn`으로 자동 재생됩니다. (`vfx_preset`이 비어 있으면 기존 `vfx_scene` → 코드 섬광 폴백 순으로 하위 호환 동작)

---

## 4. 검증 결과 (`Godot v4.7.2-stable`)

- **SPEC-07.6 자동화 검증 (`--headless`)**: **47 / 47 항목 통과 (0 failed)**
  1. `project.godot`의 `rendering/viewport/hdr_2d == true`, 공용 셰이더 2종(`vfx_master.gdshader`, `vfx_master_add.gdshader`) 컴파일 및 5개 uniform 일치 검증.
  2. 기본 프리셋 3종(`fireball.tres`, `impact_gold.tres`, `lightning_orb.tres`) 정상 로드 및 미존재 경로 폴백 텍스처 방어 검증.
  3. `BaseVFX.tscn`의 `SkillVfxBase` 상속, `use_additive` 셰이더 전환, `hdr_boost` 주입, 프레임 순차 진행, HDR 스파크(`color.r > 1.0`), 실시간 `update_live_preset()`, 종료 후 자동 `queue_free()`(노드 누수 0) 검증.
  4. `VFXPreview.tscn`의 `BG_CANVAS` Glow 파라미터, `VfxStageLayer(2) <= max_layer(5) < UiLayer(10)` 레이어 분리, 슬라이더/체크박스 실시간 반영 및 3종 프리셋 전환 검증.
  5. `main.tscn` 단일 `WorldEnvironment` 유지, 실내(`dungeon`) `BG_COLOR` / 야외(`forest`) `BG_SKY` + `DirectionalLight3D` 보존, `ENCOUNTER_INTRO` 중 3D 배경 유지, 전투 진입 시 `BG_CANVAS` + `cull_mask == 0` 전환, `파이어볼`(3체)·`강타`(1체) `BaseVFX` 재생 및 종료 후 잔여 노드 0, `치유` 기존 `vfx_scene` 하위 호환, 전투 종료 후 3D 야외 숲·카메라 복원 검증.
- **실렌더링 시각 확인 (Forward+ D3D12, RTX 2060)**:
  - `VFXPreview.tscn`: `fireball.tres`, `impact_gold.tres`, `lightning_orb.tres` 3종 모두 중앙 HDR Glow + 검은 배경 제거 + 스파크 정상 출력 및 우측 UI 패널 텍스트 Glow 번짐 없음 확인.
  - `main.tscn`: 전투 중 `파이어볼`(적 3체 동시 폭발)과 `강타`(`impact_gold.tres`)의 HDR Glow 정상 표시, `BattleLogPanel` 및 하단 6인 `PartyStatusBar` 텍스트 번짐 없음 확인, 전투 종료 후 야외 숲(`F1`) 3D 하늘·태양광·안개·오토맵 정상 복원 확인.
