# SPEC-09.6.1 구현 로그 (공용 UI 컴포넌트 통일, 팝업 중앙 정렬 및 고정 6슬롯 유지 패치)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_09_6_1_UI_Unification_And_Slot_Fix.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/ui/party_bar_ui.gd` | 신규 | `PartyBarUI` (`Panel`, `1240 × 124` 고정): `TownUI`와 `CombatUI`가 단일 소스로 재사용하는 하단 고정 6슬롯 파티 바(슬롯 각 `196 × 112`, 빈 슬롯 `EMPTY` 유지, 자동 `SIZE_EXPAND_FILL` 제거). 카드 표기를 전투 기준(`이름 + 초상화 + 현재 HP 숫자 + HP 바 + 포커스 금색 테두리 + DEAD 어둡게`)으로 통일하고 `Lv`, `/MHP`, `EXP`, `BP`, `▼` 제거. `refresh_slots()`, `set_focused_slot()`, `play_slot_flash()` 제공 |
| `res://scripts/ui/standing_portrait_ui.gd` | 신규 | `StandingPortraitUI` (`Control`): `CombatUI`의 우측 최하단 대형 스탠딩 일러스트 배치(`height_ratio=0.90`, `right_margin=16.0`) 및 `AssetRegistry` 폴백 로직을 공용 컴포넌트로 추출해 `CombatUI`와 `TownUI`가 동일 코드 재사용 |
| `res://scripts/ui/menu_style_helper.gd` | 신규 | `MenuStyleHelper` (`RefCounted`): 마을/주점 좌측 메뉴 선택 스타일(`▶` 화살표 + 텍스트 약간 우측 전진 + 금색 테두리/배경 하이라이트)을 `TownUI`와 `CombatUI` 좌측 커맨드·스킬 메뉴에 동일하게 적용하는 공용 정적 헬퍼 |
| `res://scripts/ui/modal_popup.gd` | 수정 | 수동 오프셋 계산을 폐기하고 루트 `PRESET_FULL_RECT` + Dim `ColorRect` + `CenterContainer(PRESET_FULL_RECT)` 구조로 변경해 모든 해상도·창 크기에서 `Notice(480×200)` / `Confirm(480×220)` 박스가 화면 정중앙에 정렬되도록 수정 |
| `res://scripts/party_manager.gd` | 수정 | 내부 저장을 고정 길이 6 슬롯 배열 `party_slots: Array` (`CharacterData` 또는 `null`)로 전환. `move_to_reserve()`/`remove_member()` 시 배열 앞당김 제거(`party_slots[slot] = null` 유지), `add_from_reserve(reserve_idx, target_slot)` 지정 빈 슬롯 직접 배치, `swap_members()` 빈 슬롯(`null`) 스왑 허용, 전열(`0..2`)/후열(`3..5`) 슬롯 인덱스 기준 고정, `get_active_members()`/`get_member_at()`/`get_occupied_slot_indices()`/`get_empty_slot_indices()` 제공 |
| `res://scripts/save_manager.gd` | 수정 | 고정 6슬롯(`null` 포함) 직렬화 지원 및 구버전 압축 배열(`1~6`, `null` 없음) 로드 시 `0..N-1` 배치 + 나머지 `null` 패딩 하위 호환 유지 |
| `res://scripts/combat/combat_manager.gd` | 수정 | 모든 파티원 조회를 `party_manager.get_member_at(slot_idx)` 기반으로 전환해 비연속 고정 6슬롯(예: `0`번이 `null`이고 `1..5`번이 점유된 파티) 전투를 무결성 있게 지원 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 중복 파티 바·스탠딩 구현 제거 후 공용 `PartyBarUI`·`StandingPortraitUI` 교체(6명 미만 자동 늘어남 제거 + `EMPTY` 프레임 유지), 좌측 커맨드/스킬 메뉴에 `MenuStyleHelper`(`▶` 화살표 + 전진) 적용 |
| `res://scripts/town/town_ui.gd` | 수정 | 공용 `PartyBarUI`·`StandingPortraitUI`·`MenuStyleHelper` 교체. `STATUS_RESULT`, `JOB_CHANGE`, `GROWTH_ALLOC`에서도 `StandingPortraitUI`를 하위 레이어에 상시 표시하고 반투명 세부 패널을 상위에 덮어 일러스트가 비쳐 보이도록 레이어링 구성. 이탈/편입 커서를 고정 6슬롯 비압축 인덱스(`0..5`) 기반으로 전환 |
| `res://scripts/town/party_manage_ui.gd` | 수정 | 고정 6슬롯 `party_slots`와 `get_occupied_slot_indices()` 매핑 호환 보강 |
| `res://scripts/ui/stat_pip_panel.gd` | 수정 | 하위 레이어 `StandingPortraitUI`가 자연스럽게 비쳐 보이도록 배경 알파(`0.84`) 조정 |
| `res://scripts/tests/test_runner.gd` | 수정 | 고정 6슬롯/통일 `PartyBarUI` 규격 반영 + `SPEC-09.6.1` 테스트 4개 스위트 추가 → 총 358개 자동 검증 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 공용 UI 컴포넌트 목록 갱신 및 **"향후 모든 UI 작업은 특별한 케이스가 아닌 이상 앞서 작업된 사양과 공용 컴포넌트를 먼저 확인하고 통일된 규격을 유지한다"** 전역 원칙 명시 |

---

## 2. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 223 string keys across 6 CSV files, 1 dialog files, and 7 master files.` (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **358 / 358 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 21개 스위트 전량 회귀 통과 + 신규 `SPEC-09.6.1` 4개 스위트 통과:
    1. `test_fixed_6_slot_no_shift_on_remove`: 0번 슬롯 이탈 시 `party_slots[0] == null` 및 `1..5`번 인덱스 무이동, 빈 슬롯 스왑, 지정 빈 슬롯 편입, `SaveManager` 희소 6슬롯 저장/복원 및 구버전 압축 세이브 `null` 패딩 하위 호환 확인.
    2. `test_shared_party_bar_combat_and_town`: `TownUI`/`CombatUI` 동일 `PartyBarUI` 스크립트·`1240×124` 크기, 비연속 3인 파티 전투 진입 시 양쪽 모두 6슬롯 고정(`196×112`) + `EMPTY` 프레임 유지 및 `Lv`/`EXP`/`BP`/`MHP(/)`/`▼` 미표시 확인.
    3. `test_modal_popup_centered_layout`: `ModalPopup`의 `CenterContainer` 사용 및 `Notice(480×200)`/`Confirm(480×220)` 박스 중심 좌표가 뷰포트 정중앙과 `<= 1px` 이내 일치함을 확인.
    4. `test_standing_portrait_layering_and_left_menu_arrow`: `TownUI`/`CombatUI` 동일 `StandingPortraitUI` 공유, `STATUS_RESULT`/`JOB_CHANGE`/`GROWTH_ALLOC` 상시 표시 및 세부 패널·`PartyBarUI` 하위 레이어 순서 확인, `CombatUI` 좌측 커맨드 선택 행 `▶` 화살표 이동 확인.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
