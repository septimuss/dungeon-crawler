# SPEC-16 구현 로그 (에셋 주도 공용 UI 키트 및 전투 커맨드·로그 통일)

- **작성일**: 2026-12-11
- **기준 스펙**: `docs/spec_16_common_ui_kit_and_combat_ux.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://assets/ui/common/*.png` | 에셋(17종) | 사용자 제공 `Astrolabe & Rhombus` (Flexoki Dark) 공용 UI PNG 17종 (`panel_box_9slice`, `panel_box_sub_9slice`, `menu_ribbon_{normal,focus,disabled}_9slice`, `party_card_{active,empty}`, `party_portrait_mask`, `hp_bar_{track,fill_ok,fill_low}`, `pip_{base,gain,short,empty}`, `icon_{spell,cursor}_diamond`) 임포트 완료 |
| `res://scripts/ui/ui_palette.gd` | 신규 | `UIPalette` (`RefCounted`): 검증된 Flexoki Dark 시맨틱 컬러 토큰 15종(`BG_DIM` `#100F0F` ~ `STATUS_CURSE` `#8B7EC8`), 표준 알파 프리셋, `with_alpha()`, `to_bbcode_hex()`, `get_all_tokens()` 정의 |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_ui_texture(path: String) -> Texture2D` 캐시 로더 및 `has_logged_missing_ui_texture()` 추가 (누락 경로 최초 1회 경고 후 `null` 안전 폴백, `clear_cache()` 정리 포함, `SPEC-14`/`SPEC-15` 오디오·VFX 로더 보존) |
| `res://scripts/ui/ui_style_kit.gd` | 신규 | `UIStyleKit` (`RefCounted`): 17종 공용 PNG 매니페스트, `get_texture()`/`get_panel_style()` 9-슬라이스 팩토리(`panel_box` 32px 마진 + `AXIS_STRETCH_MODE_TILE` H/V로 눈금 왜곡 방지, `panel_box_sub`/`panel_box_compact`, `menu_normal`/`menu_focus`[`+8px` 들여쓰기]/`menu_disabled`), PNG 부재 시 Flexoki Dark `StyleBoxFlat` 자동 폴백, Phase-2 화면별 `override_path` 및 `UIStyleKit` 인스턴스 오버라이드 훅(`force_fallback`, `asset_dir_override`) 지원 |
| `res://scripts/ui/menu_style_helper.gd` | 수정 | `ItemState` (`NORMAL`/`FOCUSED`/`DISABLED`) 및 `apply_item_style()` 추가, `apply_menu_button_style()`을 `UIStyleKit` 9-슬라이스 리본 + `#D0A215` 골드 포커스 위 `#100F0F` 반전 텍스트 + `+8px` 들여쓰기 규격으로 통합 (`"▶ "`/`"   "` 접두사 하위 호환 유지) |
| `res://scripts/ui/party_bar_ui.gd` | 수정 | `party_card_active`/`party_card_empty`, `party_portrait_mask`(`CLIP_CHILDREN_ONLY`, `(6, 20)` `72×72` 동심 정렬), `TextureProgressBar`(`hp_bar_track`/`fill_ok`/`fill_low`, `(54, 80)` `116×14` 텍스트 미중첩) 및 Flexoki Dark 폴백 바인딩; `1240 × 124`, 6×`196 × 112` 고정 슬롯·`EMPTY`·현재 HP 단독 표기·`SPEC-15` `get_slot_control()`/`get_slot_frame()` 좌표 조회 불변 보존 |
| `res://scripts/ui/stat_pip_panel.gd` | 수정 | `panel_box`/`panel_box_compact` 바인딩, 20칸 텍스트 Pip을 `16×16` `TextureRect`(`pip_base`/`gain`/`short`/`empty`) + `12×12` Flexoki Dark `ColorRect` 폴백으로 전환, `get_row_pip_nodes()` 및 `create_spell_tier_icon()`(`icon_spell_diamond.png`) 추가 (`get_pip_counts()`/`get_pip_string()` 하위 호환 유지) |
| `res://scripts/ui/modal_popup.gd` | 수정 | `panel_box`, `#100F0F @ 0.65` 딤, `MenuStyleHelper` 버튼 및 `setup()` 바인딩 (`CenterContainer` 중앙 정렬·`480×200`/`480×220` 고정 규격 유지) |
| `res://scripts/ui/dialog_ui.gd` | 수정 | `_dialog_panel`/`_choices_panel`(`panel_box`), `_speaker_panel`(`panel_box_compact`), 선택지 `MenuStyleHelper` 및 `UIPalette` 적용 (`CanvasLayer layer = 50` 보존) |
| `res://scripts/ui/standing_portrait_ui.gd` | 수정 | 폴백 프레임·텍스트를 `UIStyleKit`/`UIPalette`로 통일 (우측 하단 `380×520` / `standing_height_ratio = 0.90` 배치 및 레이어 순서 보존) |
| `res://scripts/automap_ui.gd` | 수정 | 외곽 베젤(`AutomapBezel`, `show_behind_parent = true`, `panel_box`) 및 `UIPalette` Flexoki Dark 팔레트 적용 (내부 20×20 타일 `_draw()` 로직 무변경) |
| `res://scripts/ui/camp_ui.gd` | 수정 | 전 패널(`760×450` 세부 패널·좌측 메뉴·상단 헤더/프롬프트) `UIStyleKit` 바인딩, 메뉴/행 `MenuStyleHelper` 및 `UIPalette` 적용, `PartyBarUI`/`ModalPopup` `asset_registry` 주입 |
| `res://scripts/town/town_ui.gd` | 수정 | 마을·주점·설정 전 패널 `UIStyleKit` 바인딩, 메뉴/상태/전직/성장/장비/설정 행 `MenuStyleHelper`/`UIPalette` 적용, `PartyBarUI`/`StatPipPanel`/`ModalPopup` `asset_registry` 주입 |
| `res://project.godot` | 수정 | `[input]` 섹션에 리매핑 가능 액션 3종 `combat_cancel`(`Space`), `combat_repeat`(`R`), `combat_auto_attack`(`T`) 등록 (`ui_accept`와 `Space` 분리 유지, `LocalizationManager` 단일 Autoload 유지) |
| `res://scripts/combat/combat_input_actions.gd` | 신규 | `CombatInputActions` (`RefCounted`, Autoload 비의존): `ensure_default_actions()`, `rebind_action_key()`, `reset_default_actions()`, `is_action_just_pressed()`, `get_action_key_label()`, `format_shortcut_hint_plain()`, `format_shortcut_hint_bbcode()` 구현 |
| `res://scripts/combat/combat_ui.gd` | 수정 | SPEC-12 스킬/스펠 분리를 반영한 최상위 커맨드 6종(`공격`, `스킬`, `스펠`, `아이템`, `방어`, `도주`) 단일화(`취소`/`숨기`/`훔치기`/`리피트`/`자동 공격` 최상위 제거), `SKILL_SELECT`(skills.json ACTIVE + 보유자 전용 `숨기`/`기습`·`훔치기`)와 `SPELL_SELECT`(SpellSystem 1~7티어 스펠) 서브메뉴 분리 및 각각 0개 시 독립 비활성화, 엄격 입력 가드(`COMMAND` 전용 `R`/`T`, `SKILL_SELECT`/`SPELL_SELECT`/`ITEM_SELECT`/`TARGETING`/`is_transitioning`/`DialogUI`/`ModalPopup` 차단), 동적 단축키 힌트 바(`_shortcut_hint_label`), `UIStyleKit`(`460px` BattleLog `panel_box` TILE 등) 및 `icon_cursor_diamond.png` 타겟 커서 바인딩 (`SPEC-15` `VfxCanvasLayer layer = 2`·VFX 훅 보존) |
| `res://scripts/combat/combat_log_formatter.gd` | 신규 | `CombatLogFormatter` (`RefCounted`, SceneTree 비의존): 통일 슬래시 구분 포매터 `{actor} / {action}[ / {hits} HIT] / {result}[ / {death}]` 구현 (`has_hit_roll == false` 시 `HIT` 완전 생략, `died_targets` 비어 있을 때 사망 접미사 생략, 15종 결과 타입 및 복수 결과 `", "` 결합·`ko`/`en` 지원) |
| `res://scripts/combat/combat_engine.gd` | 수정 | `format_attack_log()`를 `CombatLogFormatter`로 위임, `has_hide_skill()`/`has_steal_skill()` 소유 조회 헬퍼 추가, 물리/기습/스킬/주문/아이템/방어/숨기/장비해제/훔치기/도주/소환수 전 행동 결과에 `log_entry`·`log_text` 부여 |
| `res://scripts/combat/combat_manager.gd` | 수정 | 스킬 전용 `get_skill_submenu_entries_for_slot()`·`has_usable_skill_for_slot()` 및 스펠(1~7티어) 전용 `get_spell_submenu_entries_for_slot()`·`has_usable_spell_for_slot()` 분리 추가, 전 전투 행동(아군/적/스킬/주문/아이템/방어/숨기/기습/장비해제/훔치기/도주) `battle_log_line` 출력을 `CombatLogFormatter`로 통일, `COLOR_*` 상수 `UIPalette` 전환, `submit_repeat_commands()`/`submit_auto_attack_commands()`에 라운드 경계 가드(`round_number == target_round`) 보강 (`SPEC-14` SFX·`SPEC-15` `TEMP_BASIC_ATTACK_VFX_*` `TODO(VFX-CLEANUP)` 및 VFX 시그널 무변경 보존) |
| `res://data/localization/ui_strings.csv` | 수정 | SPEC-16 신규 키 20종(`UI_HINT_COMBAT_SHORTCUTS`, `COMBAT_LOG_HIT_SEG`, `COMBAT_LOG_RES_*` 17종, `COMBAT_LOG_DEATH_SUFFIX`) 추가, `UI_CMD_SPELL` `ko` 라벨을 `스펠`로 통일 및 `ui_strings.{ko,en}.translation` 재임포트 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-12/SPEC-16 6종 전투 커맨드(`공격`/`스킬`/`스펠`/`아이템`/`방어`/`도주`) 및 스킬·스펠 독립 비활성화/서브메뉴 분리 반영 + 신규 `SPEC-16` 3개 스위트(#62~#64) 추가 → 총 **64개 스위트, 916개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-16` 공용 에셋 주도 UI 키트(`UIPalette`, `UIStyleKit`, `assets/ui/common/`), `CombatInputActions`, SPEC-12 스킬/스펠 분리 6종 전투 커맨드 및 `CombatLogFormatter`를 최신 기준선으로 반영 |

---

## 2. 아키텍처 준수 및 주의 사항

- **Autoload 정책 엄수**: `LocalizationManager` 단일 Autoload 유지 (`project.godot` 검증 완료). `UIPalette`, `UIStyleKit`, `CombatInputActions`, `CombatLogFormatter` 모두 순수 `RefCounted`로 구현되어 헤드리스 환경과 Autoload 이전 로드 단계에서도 안전하게 컴파일·실행된다.
- **9-슬라이스 타일링 및 폴백 무결성**:
  - `panel_box_9slice.png`는 수평/수직 에지 모두 `AXIS_STRETCH_MODE_TILE`(32px 마진, 20/16 콘텐츠 마진)을 사용하여 `460px` 배틀 로그 패널과 `760 × 450` 주점/캠프 패널 간 눈금선 늘어짐을 원천 차단한다.
  - `res://assets/ui/common/*.png` 부재 시에도 `AssetRegistry.load_ui_texture()`가 경로당 최초 1회 경고 후 `null`을 반환하고, `UIStyleKit`·`PartyBarUI`·`StatPipPanel`·`MenuStyleHelper`가 검증된 Flexoki Dark `StyleBoxFlat`/`ColorRect` 폴백으로 무에러 렌더링된다.
  - Phase-2 화면별 스타일 커스터마이징은 `override_path` 또는 컴포넌트별 `UIStyleKit` 오버라이드 인스턴스로 공용 키트 수정 없이 교체 가능하다.
- **기존 레이아웃·렌더링·VFX 불변 조건 보존**:
  - `PartyBarUI` 고정 규격(`1240 × 124`, 6×`196 × 112`, `null` → `EMPTY` 앞당김 금지, 현재 HP 단독 표기, `SPEC-15` `get_slot_control()`/`get_slot_frame()`), `StandingPortraitUI` 배치(파티 바 뒤·세부 패널 뒤), `CanvasLayer` 계층(`VfxCanvasLayer = 2`, `CombatHudLayer = 10`, `DialogUI = 50`, `ScreenTransition = 120`), `AutoMapUI` 내부 20×20 타일 렌더링, `SPEC-15` `TEMP_BASIC_ATTACK_VFX_*` (`TODO(VFX-CLEANUP)`) 및 스펠/아이템 VFX 트리거 전부를 무손실 보존했다.
- **전투 입력 가드 및 라운드 경계 안정화**:
  - `combat_repeat`(`R`)·`combat_auto_attack`(`T`)는 `Mode.COMBAT` + `INPUT_PHASE` + `COMMAND` 최상위에서만 작동하며 `SKILL_SELECT`/`SPELL_SELECT`/`ITEM_SELECT`/`TARGETING`/`EXECUTE_PHASE`/`is_transitioning`/`DialogUI`/`ModalPopup` 오픈 시 완전 차단된다.
  - `CombatManager.submit_repeat_commands()` 및 `submit_auto_attack_commands()`에 `round_number == target_round` 가드를 추가하여 `action_delay == 0.0` 헤드리스/즉시 실행 환경에서 다중 라운드가 동기 연쇄 실행되는 잠재 버그를 방지했다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 497 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - 오류 0건 (`assets/ui/common/*.png` 17종 및 `ui_strings.{ko,en}.translation` 임포트 완료, exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **916 / 916 항목 통과 (64개 스위트, 0 failed, 0 script errors, exit code `0`)**
  - 기존 61개 스위트(`SPEC-08` ~ `SPEC-15` + 단독 Windows 릴리즈 빌드 파이프라인) 전량 회귀 통과 + 신규 `SPEC-16` 3개 스위트 통과:
    1. `test_spec16_ui_kit_palette_fallbacks_and_overrides` (#62): Flexoki Dark 15종 헥스 토큰, `AssetRegistry.load_ui_texture()` 17종 로드 및 누락 warn-once/캐시 초기화, `UIStyleKit` `panel_box` 32px `TILE` 9-슬라이스·`menu_focus` `+8px` 들여쓰기, `force_fallback`/누락 디렉토리 Flexoki Dark 폴백, Phase-2 `override_path` 교체, `MenuStyleHelper.apply_item_style()` 반전/비활성 색상, `StatPipPanel` 20칸 `TextureRect`/`ColorRect` 폴백 및 `get_pip_string()` 호환, `main.tscn` `PartyBarUI`(`1240×124`, `196×112`, `CLIP_CHILDREN_ONLY`, `TextureProgressBar`, `SPEC-15` 슬롯 좌표)·`CombatUI`(`460px` BattleLog `TILE`)·`AutoMapUI` 베젤·`DialogUI`(`layer = 50`)·`TownUI` 실연동 검증.
    2. `test_spec16_combat_commands_and_input_guards` (#63): `CombatInputActions` `combat_cancel`(`Space`)/`combat_repeat`(`R`)/`combat_auto_attack`(`T`) 등록·`ui_accept` 비결합·런타임 리바인드 및 복원, SPEC-12 스킬/스펠 분리 최상위 커맨드 6종 순서(`공격`/`스킬`/`스펠`/`아이템`/`방어`/`도주`) 및 금지 항목 배제, 스킬(0개 시 비활성, `skills.json` ACTIVE + 보유 시 `숨기`/`훔치기` 전용)과 스펠(0개 시 독립 비활성, `SpellSystem` 1~7티어 스펠 전용) 4가지 조합 독립 게이팅 및 `SPELL_SELECT` 타겟 취소 복귀, 동적 단축키 힌트 바 가시성/리바인드 반영, 엄격 입력 가드 매트릭스(`SKILL_SELECT`/`SPELL_SELECT`/`ENEMY_TARGETING`/`is_transitioning`/`DialogUI`/`ModalPopup` 중 `R`/`T` 완전 차단, `Space` 이전 액터 취소, 정상 `COMMAND` 상태에서 `R`/`T` 실행) 검증.
    3. `test_spec16_combat_log_formatter_and_live_logs` (#64): 스펙 5.4 대표 출력 10종 + 15종 전 결과 타입(`damage`, `miss`, `heal`, `revive`, `buff`/`debuff` 적용·효과없음, `no_effect`, `status_applied`/`resisted`/`cured`, `instant_death`, `defend`, `hide`, `steal`, `flee`, 다중 사망) `ko`/`en` 전수 검증, 비명중 행동 `HIT` 완전 생략 및 생존 대상 사망 접미사 생략 확인, `CombatEngine`(회복/버프 주문·방어·소환수 공격) 및 `CombatManager` 실전 라운드 `battle_log_line`(방어·적 공격·치명타 사망 접미사) 통합 검증.
- **SPEC-07.8.1 로컬라이제이션 & 아키텍처 불변 회귀 점검 (`--headless`)**:
  - **48 / 48 항목 통과 (0 failed, exit code `0`)** — 14종 `.translation` 파일(7 CSV × `ko`/`en`), 도메인·SPEC-16 키 번역, `TownUI`/`EventManager`/`CombatManager` 실시간 로케일 전환, 단일 `WorldEnvironment`, `Space` 비확정, `LocalizationManager` 단일 Autoload 확인.
