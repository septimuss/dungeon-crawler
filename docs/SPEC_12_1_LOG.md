# SPEC-12.1 구현 로그 (레거시 MP·구 스킬 시스템 완전 제거 및 던전 캠프 `C` 키 UI 구축 패치)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_12_1_MP_Removal_And_Camp_UI.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 삭제·추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/skill_data.gd` (+ `.uid`) | 삭제 | 레거시 MP 기반 `SkillData` 리소스 클래스 완전 제거 |
| `res://resources/skills/*.tres` (`fireball`, `heal`, `party_heal`, `power_strike`) | 삭제 | 구 `.tres` 스킬 에셋 및 `resources/skills/` 디렉터리 완전 제거 |
| `res://scripts/data/character_data.gd` | 수정 | `mmp`, `cmp`, `skills`, `LEVEL_UP_MMP_GAIN`, `DEFAULT_MEMBER_MMP`, `DEFAULT_MEMBER_SKILL_IDS`, `SKILL_RESOURCE_DIR`, `has_mp()`, `spend_mp()`, `has_skills()`, `get_valid_skills()`, `load_skill_by_id()`, `load_skills_by_ids()` 완전 제거; `has_spent_spell_slots()` 추가; `to_dict()`에서 레거시 MP/스킬 키 미출력, `from_dict()`에서 구버전 세이브의 `mp`/`max_mp`/`mmp`/`cmp`/`skill_ids`/`skills` 키를 오류 없이 안전 무시 |
| `res://scripts/party_manager.gd` | 수정 | `_create_member()` 및 `init_default_party()`에서 `mmp_val`/`skill_ids` 제거, `heal_alive_members()`를 `chp < mhp or has_spent_spell_slots()` 기반으로 전환, `try_level_up_all()`에서 `mmp_gain` 제거 |
| `res://scripts/systems/growth_system.gd` | 수정 | `process_inn_level_up()` 내 레거시 `mmp`/`cmp` 증가 블록 제거 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `SkillData` 파라미터·분기·MP 소비 로직 완전 제거(`ActionType.SKILL`은 `skills.json` 기반 `_execute_ally_data_skill()`로 단일화, `ActionType.SPELL`은 `spells.json` 유지), VFX 시그널을 `SkillData` 비의존 `vfx_requested(vfx_preset, vfx_color, vfx_duration, spawn_center, target_is_ally, target_indices)`로 정리 |
| `res://scripts/combat/combat_ui.gd` | 수정 | `_skill_mp_label`(`MP: %d / %d`), `_pending_skill`, `_skill_list_items` 및 모든 `SkillData` 참조 제거; 스킬 서브메뉴 헤더를 `UI_COMBAT_SKILL_MENU_HEADER`(`스킬 / 주문`)로 교체하고 `skills.json` + `spells.json` 항목만 표기; `play_vfx()`로 `BaseVFX`/`VFXPreset` 재생기 유지 |
| `res://scripts/town/town_ui.gd` | 수정 | 여관 레벨업 결과 출력에서 `mmp_gain` 분기 제거 |
| `res://scripts/game_state.gd` | 수정 | `Mode` enum 말미에 `CAMP`(인덱스 `4`, 기존 `0..3` 무변경) 및 `is_in_camp()` 추가 |
| `res://scripts/player_controller.gd` | 수정 | 탐험 HUD(`StatusLabel`)에 `UI_HINT_CAMP`(`C: 캠프` / `C: Camp`) 표기 추가 및 `LocalizationManager.locale_changed` 연동, `Mode.CAMP` 동안 던전 HUD/메시지 로그 숨김 및 이동·상호작용 차단 |
| `res://scripts/automap_ui.gd` | 수정 | `Mode.CAMP` 동안 오토맵 숨김 및 `M` 키 토글 차단 |
| `res://scripts/ui/camp_ui.gd` | 신규 | `CampUI` (`1280 × 720` 고정 프레임): 공용 `PartyBarUI`·`StandingPortraitUI`(하위 레이어)·`MenuStyleHelper`(`▶` 화살표 + 전진)·`ModalPopup`(중앙 Notice) 재사용, `Mode.EXPLORE` + `is_transitioning == false` + `DialogUI`/모달 비활성 시 `C` 키 진입, `CAMP_MAIN` 4메뉴(`[자동 회복]`, `[자동 회복 설정]` `760×450`, `[상태 / 스펠]` `760×450`, `[닫기]`) 및 `WASD`/`Enter`/`Space` 통일 조작 구현 |
| `res://scenes/main.tscn` | 수정 | `DebugHUD` 하위에 `CampUI` 노드 배치 및 `GameState`/`PartyManager`/`DialogUI`/`MessageLogUI` 연결, `StatusLabel` 우측 폭 확장(`400 → 560`) |
| `res://data/localization/ui_strings.csv` | 수정 | 미사용 MP 전용 키 3종(`UI_SKILL_MP_LACK`, `COMBAT_LOG_MP_LACK`, `COMBAT_DETAIL_MP_LACK`) 제거, `UI_COMBAT_SKILL_MENU_HEADER`, `UI_HINT_CAMP`, `UI_CAMP_*` 21키(`ko`/`en`) 추가 |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-12.1` 4개 신규 스위트(`test_mp_and_legacy_skill_removed`, `test_camp_ui_open_close_and_transition_lock`, `test_camp_ui_auto_heal_and_config`, `test_camp_ui_status_and_spells_view`) 추가 → 총 45개 스위트, 594개 자동 검증 통과 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `skill_data.gd`·`resources/skills/` 제거 반영, `Mode.CAMP`·`CampUI`·탐험 `C: 캠프` 조작·`test_runner.gd` 594 assertions·`SPEC-12.1` 완료 마일스톤 최신화 |

---

## 2. 아키텍처 준수 확인

- **레거시 MP·`SkillData` 잔존 0건**: 전체 `.gd`/`.tscn`/`.tres` 전수 검색으로 `SkillData`, `skill_data.gd`, `resources/skills`, `mmp`, `cmp`, `max_mp`, `mp_cost`, `has_mp`, `spend_mp`, `MP:` 참조 **0건** 확인.
- **신규 Autoload 없음**: `LocalizationManager` 외 추가 Autoload 없이 `CampUI`를 `scenes/main.tscn` 씬 트리 노드로 연결.
- **전역 UI 통일 규격 유지 (`SPEC-09.6.1`)**: `CampUI`는 `1280 × 720` 고정 스테이지 안에서 공용 `PartyBarUI`(하단 6슬롯 `1240 × 124`), `StandingPortraitUI`(우측 하단, 세부 패널보다 하위 레이어), `MenuStyleHelper`(`▶` 화살표 + 전진), `ModalPopup`(`CenterContainer` 정중앙 Notice)를 100% 재사용하고 `WASD`/방향키 + `Enter` 확정 + `Space` 뒤로/닫기 및 `GameState.is_transitioning` 입력 차단을 엄수.
- **레이어 계층 보존**: `VfxCanvasLayer=2`, `CombatHudLayer=10`, `DialogUI=50`, `ScreenTransition=120`, 단일 `WorldEnvironment` 유지.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 349 string keys across 6 CSV files, 1 dialog files, and 9 master files.` (exit code `0`)
- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - `SkillData` 클래스 제거 및 `CampUI` 글로벌 클래스 등록 완료, 오류 0건 (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류·경고 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **594 / 594 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 41개 스위트 전량 회귀 통과 + 신규 `SPEC-12.1` 4개 스위트 통과:
    1. `test_mp_and_legacy_skill_removed`: `skill_data.gd`·`resources/skills/*.tres` 삭제 확인, `CharacterData` MP/구 스킬 프로퍼티·`to_dict()` 미출력 검증, 구버전 세이브(`mp`/`max_mp`/`mmp`/`cmp`/`skill_ids`/`skills`) 안전 무시 검증, `heal_alive_members()` 주문 슬롯 회복 및 `CombatUI` MP 텍스트 0건 확인.
    2. `test_camp_ui_open_close_and_transition_lock`: `Mode.TOWN`·`is_transitioning`·`DialogUI` 열림 시 `C` 키 차단, `Mode.EXPLORE` HUD `C: 캠프` 힌트 표시, `C` 키로 `CampUI`/`Mode.CAMP` 진입, 캠프 열림 중 HUD/오토맵 숨김 및 `M` 차단, `MenuStyleHelper` `▶` 커서 이동, `Space` 및 `[닫기]`로 `Mode.EXPLORE` 복귀 확인.
    3. `test_camp_ui_auto_heal_and_config`: `[자동 회복]` 원버튼 실행(부상자 HP 회복 + 주문 슬롯 차감 + `PartyBarUI` 즉시 갱신 + `ModalPopup(Notice)`), `[자동 회복 설정]`(`760×450`)에서 `hp_threshold_pct`(10% 단위)·`priority_mode`(3종 순환)·`reserve_slots_by_tier[1..7]` 조정 즉시 `PartyManager.camp_auto_heal_rule` 반영 및 `SaveManager` 라운드트립 저장 검증.
    4. `test_camp_ui_status_and_spells_view`: `[상태 / 스펠]` 파티원 `A/D` 선택 + `StandingPortraitUI` 연동 및 하위 레이어 유지, `760×450` 고정 패널 내 6축 스탯·생사·1~7단계 `spell_slots`·`learned_spells` 표시(MP 텍스트 0건), `Space` 단계 복귀 및 `ko`/`en` 런타임 로케일 전환 검증.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
