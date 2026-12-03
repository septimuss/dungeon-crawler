# SPEC-07.7 구현 로그 (다이아몬드 화면 전환 시스템 — Screen Transition)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_07_7_Screen_Transition.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `rendering/viewport/hdr_2d = true`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://vfx/shaders/diamond_transition.gdshader` | 신규 | Godot 4.7.2 최적화 다이아몬드 격자 전환 셰이더 (`smoothstep` 분기 제거, `3.0` 범위 정규화, `sweep_direction` 방향성 및 `is_revealing` 전진 걷힘, `FRAGCOORD.xy` 해상도 독립 정사각 비율 유지) |
| `res://scripts/data/transition_preset.gd` | 신규 | `TransitionPreset` (`Resource`): `id`, `enabled`, `fill_color`, `diamond_pixel_size`, `close/hold/open_duration`, `sweep_direction`, `reverse_reveal`, `edge_feather`, `trans_type`, `ease_type`, `custom_shader` |
| `res://resources/transitions/default.tres` | 신규 | 기본 폴백 프리셋 (`&"default"`, `#0A0A12`, `48.0`, `0.35 / 0.05 / 0.35`, `(1, 1)`) |
| `res://resources/transitions/town_to_dungeon.tres` | 신규 | 타운 → 던전/숲 출발 프리셋 (`&"town_to_dungeon"`, `#090910`, `48.0`, `0.40 / 0.08 / 0.40`, `(1, 1)`) |
| `res://resources/transitions/dungeon_to_town.tres` | 신규 | 던전/전투(전멸) → 타운 복귀 프리셋 (`&"dungeon_to_town"`, `#0D111A`, `48.0`, `0.40 / 0.08 / 0.40`, `(-1, -1)`) |
| `res://resources/transitions/dungeon_to_combat.tres` | 신규 | 던전(`ENCOUNTER` 배너 후) → 전투 무대 진입 프리셋 (`&"dungeon_to_combat"`, `#14060A`, `40.0`, `0.26 / 0.04 / 0.28`, `(1, 0)`) |
| `res://resources/transitions/combat_to_dungeon.tres` | 신규 | 전투(승리/도주) → 던전 복귀 프리셋 (`&"combat_to_dungeon"`, `#090910`, `48.0`, `0.30 / 0.05 / 0.32`, `(-1, 0)`) |
| `res://resources/transitions/dungeon_floor_change.tres` | 신규 | 던전 층 이동(계단) 프리셋 (`&"dungeon_floor_change"`, `#07070C`, `52.0`, `0.35 / 0.08 / 0.35`, `(0, 1)`) |
| `res://scripts/ui/screen_transition_manager.gd` | 신규 | `ScreenTransitionManager` (`CanvasLayer`): `StringName` ID 레지스트리, `play(transition_id, on_midpoint)` Close→Midpoint→Hold→Open 실행기, 시그널 3종(`transition_started/midpoint/finished`), 중복 호출 가드, 미등록/비활성 시 즉시 콜백 폴백, 셰이더 로드 실패 시 `modulate.a` 단순 페이드 폴백, 전환 중 키보드·마우스 입력 소비 |
| `res://scenes/ui/screen_transition.tscn` | 신규 | 최상위 `CanvasLayer` (`layer = 120`, `process_mode = PROCESS_MODE_ALWAYS`) + 풀스크린 `ColorRect` (`Overlay`, 초기 `visible = false`, `MOUSE_FILTER_IGNORE`) 및 기본 프리셋 5종 + 폴백/셰이더 연결 |
| `res://scenes/main.tscn` | 수정 | `ScreenTransition` 인스턴스 배치 및 `GameState`, `EventManager`, `CombatManager`, `TownUI` 노드 경로 연결 (단일 `WorldEnvironment` 유지) |
| `res://scripts/game_state.gd` | 수정 | `is_transitioning: bool` 플래그, `transition_state_changed(active: bool)` 시그널 및 `set_transitioning()` 메서드 추가 (`to_dict()`/`from_dict()` 세이브 스키마 미변경) |
| `res://scripts/player_controller.gd` | 수정 | `is_transitioning` 동안 이동·회전·상호작용(`E`/`Space`) 및 랜덤 인카운터 판정 차단 |
| `res://scripts/automap_ui.gd` | 수정 | `is_transitioning` 동안 `M` 키 오토맵 토글 차단 |
| `res://scripts/town/town_ui.gd` | 수정 | 타운 → 던전/숲 출발 시 `&"town_to_dungeon"` 전환 적용, 전환 중 키보드/버튼/대화상자 입력 차단 및 전환 종료 시 버튼 포커스 안전 복구 |
| `res://scripts/event_manager.gd` | 수정 | `is_transitioning` 가드 추가, `stairs` (`&"dungeon_floor_change"`) 및 `town_exit` (`&"dungeon_to_town"`) 전환 연동 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `is_transitioning` 가드 추가, `ENCOUNTER_INTRO` 배너 종료 직후 `&"dungeon_to_combat"` 전환 연동, 전투 종료 시 승리/도주(`&"combat_to_dungeon"`) 및 전멸 마을 이송(`&"dungeon_to_town"`) 전환 연동 |
| `res://scripts/combat/combat_ui.gd` | 수정 | `is_transitioning` 동안 전투 키보드/버튼/슬롯 클릭 입력 차단 및 전환 종료 시 `INPUT_PHASE` 커맨드/스킬 포커스 안전 복구 |

---

## 2. 인스펙터 설정값 요약 (`ScreenTransition`)

- **씬 계층**: `ScreenTransition` (`CanvasLayer`, `layer = 120`, `process_mode = PROCESS_MODE_ALWAYS`) → `Overlay` (`ColorRect`, `PRESET_FULL_RECT`, `visible = false`, `mouse_filter = MOUSE_FILTER_IGNORE`, `color = Color.WHITE`)
- **레지스트리 설정**:
  - `game_state`: `../GameState` (`main.tscn`에서 연결)
  - `default_preset`: `res://resources/transitions/default.tres`
  - `presets`: `[town_to_dungeon.tres, dungeon_to_town.tres, dungeon_to_combat.tres, combat_to_dungeon.tres, dungeon_floor_change.tres]`
  - `default_shader`: `res://vfx/shaders/diamond_transition.gdshader`
  - `fallback_to_default`: `false` (목록에서 제거되거나 미등록된 ID 호출 시 연출 생략 후 즉시 `on_midpoint` 실행)
- **Glow 레이어 분리**: `ScreenTransition` (`layer = 120`) > `WorldEnvironment.background_canvas_max_layer` (`2`)이므로 전투 `BG_CANVAS` HDR Glow의 번짐 없이 선명한 기하학적 엣지로 렌더링된다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable`)

- **SPEC-07.7 자동화 검증 (`--headless`)**: **138 / 138 항목 통과 (0 failed)**
  1. `diamond_transition.gdshader` 로드 및 프리셋 6종(`default` + 전환 5종)의 `id`, `fill_color`, `diamond_pixel_size`, `close/hold/open_duration`, `sweep_direction`, `reverse_reveal`, `TRANS_CUBIC`, `EASE_IN_OUT` 값 검증.
  2. `main.tscn` 단일 `WorldEnvironment` 유지(`count = 1`), `ScreenTransition` 레이어(`120`)·`PROCESS_MODE_ALWAYS`·노드 경로 연결, `use_pixel_filter = false` 유지 검증.
  3. **5개 전환 지점 및 Midpoint 교체 검증**:
     - `town_to_dungeon`: `TOWN → B1F(dungeon)` 및 `TOWN → F1(forest)` 전환 시 Close 구간 중 모드 미전환(pop-in 없음), Midpoint에서 모드/바이옴/층 교체, Hold 후 Open 및 입력 해제 확인.
     - `dungeon_floor_change`: `B1F ↔ B2F` 계단 이동 시 Midpoint에서만 층 재빌드 및 플레이어 이동 확인.
     - `dungeon_to_combat`: `ENCOUNTER_INTRO` 배너 동안 3D 숲 뷰 유지 및 `is_transitioning == false` 확인 → 배너 종료 후 다이아몬드 전환 → Midpoint에서 `BG_CANVAS` 전투 무대 및 `INPUT_PHASE` 진입 확인.
     - `combat_to_dungeon`: 도주 종료 시 다이아몬드 전환 후 `Mode.EXPLORE`, `CombatUI` 숨김 및 3D 숲 환경 복원 확인.
     - `dungeon_to_town`: B1F/F1 `town_exit` 이벤트 및 전투 전멸 이송 분기 모두에서 `Mode.TOWN` 복귀 확인.
  4. **입력 잠금 및 중복 방지**: 전환 중 `TownUI` 여관/메뉴, `CombatManager.start_combat()`, `EventManager.try_trigger()` 및 `ScreenTransitionManager.play()` 중복 호출 모두 차단 확인.
  5. **폴백 동작**: `enabled = false`, `unregister_preset()`, 미등록 ID 호출 시 에러 없이 즉시 콜백 실행, 셰이더 미존재 시 `modulate.a` 단순 페이드 폴백 확인.
  6. **기존 시스템 호환**: `GameState.to_dict()` 스키마 미변경(`is_transitioning` 미포함), `SaveManager` 저장/불러오기 정상 동작, `Space` 키와 `ui_accept` 분리 규약 유지 확인.
- **실렌더링 GPU 셰이더 컴파일 확인 (`Forward+ D3D12`, NVIDIA GeForce RTX 2060)**:
  - `main.tscn` 실실행 및 `town_to_dungeon` 다이아몬드 전환 전 구간 실행에서 셰이더 컴파일 에러 및 콘솔 경고 **0건** 확인.

---

## 4. 특이사항 및 향후 확장 포인트
- 신규 `class_name` (`TransitionPreset`, `ScreenTransitionManager`) 등록을 위해 Godot `--import`로 전역 클래스 캐시를 갱신했으며, `.tscn`의 타입 배열은 `Array[ExtResource(...)]` 형식으로 직렬화해 타입 경고 없이 로드된다.
- 추후 SPEC-10(오디오)에서는 `ScreenTransitionManager`의 `transition_started`, `transition_midpoint`, `transition_finished` 시그널에 전환별 SFX/BGM 페이드를 호출부 수정 없이 연결할 수 있다.
