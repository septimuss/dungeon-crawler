# SPEC-09.5 구현 로그 (캐릭터 상태, 성장·전직 및 파티 관리 통합 UI)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_09_5_Character_Status_Party_UI.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12)

---

## 1. 추가·수정 및 삭제 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/town/party_manage_ui.gd` | 신규 | `PartyManageUI` (`Control`): 거점(`TownUI`) 내 3탭 통합 캐릭터/파티 관리 오버레이 패널 구현 (`STATUS`, `GROWTH_CLASS`, `PARTY`) + `F1` 검증용 디버그 액션 바(기본 숨김) + 통일 키보드 조작(`WASD`/방향키, `A/D` 탭·옵션 전환, 숫자 `1~3` 탭 빠른 이동, `Enter` 확정, `Space` 뒤로/닫기) 및 `GameState.is_transitioning` 입력 차단 |
| `res://scripts/town/town_ui.gd` | 수정 | 기존 `[성장 / 전직]`(`GrowthClassUI`)을 `[파티 / 캐릭터 관리]`(`UI_TOWN_PARTY_MANAGE`, `PartyManageUI`)로 교체·연동, 패널 닫힘 및 `party_updated` 시 `TownUI` 파티 카드(1~6인, 전열/후열 순서, HP/DEAD, EXP, BP) 즉시 동기화 |
| `res://scripts/town/growth_class_ui.gd` | 삭제 | 3탭 통합 패널 `PartyManageUI`로 승격·대체됨 (`.uid` 포함 제거) |
| `res://data/localization/ui_strings.csv` | 수정 | `UI_TOWN_PARTY_MANAGE` 및 `UI_PM_*` 신규 키 47종(`ko`/`en`) 등록, 대체된 구 키 3종(`UI_TOWN_GROWTH_CLASS`, `UI_GROWTH_TITLE`, `UI_GROWTH_HINT`) 정리 및 Godot `--import` 재임포트 |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 `SPEC-08`/`SPEC-09` 169개 assertion 유지(`test_growth_class_ui_controls`를 `PartyManageUI` `GROWTH_CLASS` 탭으로 연동) + `SPEC-09.5` 통합 테스트 3종(55개 assertion) 추가 → 총 224개 검증 |

---

## 2. 구현 상세 요약

1. **탭 1 — 상태 (`STATUS`)**:
   - 선택 캐릭터의 이름, 종족, 직업 + `tier_tag`(`basic`/`advanced`), `Lv / EXP / 다음 레벨 필요 EXP / 잔여 BP`, `HP / MHP` 및 `ALIVE / DEAD`, 6축 스탯(`현재 / 종족 상한`), 성향·성별·병합 태그(캐릭터+종족), 전직 횟수(0회 시 무전직/이노센트 표시), 계통별 1~7단계 주문 슬롯 요약(`T1:cur/max ...`)을 읽기 전용으로 표시한다.
2. **탭 2 — 성장 · 전직 (`GROWTH_CLASS`)**:
   - 잔여 BP 및 6축 스탯 `+1 BP` 배분(`GrowthSystem.allocate_bp()`), `DataDB.get_all_classes()` 전체 직업 목록과 `ClassChangeSystem.can_change_class()` 가능 여부·사유 표시, 전직 항목 선택 시 결과 미리보기(`Lv → 1 | MHP 유지 | 스탯 → 종족 초기치 복원 | 전직 횟수 +1`) 표시 및 `Enter` 확정(`ClassChangeSystem.change_class()`).
3. **탭 3 — 파티 편성 (`PARTY`)**:
   - 1~6인 가변 파티의 전열(`0..2`)/후열(`3..5`) 배지 표시.
   - **순서 교체 (`Swap`)**: `PartyManager.swap_members()` 호출로 전열/후열 순서 변경.
   - **멤버 제거 (`Remove`)**: `MIN_PARTY_SIZE = 1` 하한 보호 및 `PartyManager.remove_member()` 호출.
   - **신규 캐릭터 생성 서브패널**: `MAX_PARTY_SIZE = 6` 상한 보호, 종족 선택 시 6축 `base_stats` 미리보기, 종족 초기 스탯으로 충족 가능한 직업·허용 성향/성별 필터링, `LineEdit` 이름 입력(기본 자동 이름 제공), `GrowthSystem.create_character()`(초기 BP 0) → `PartyManager.add_member()` 추가.
4. **`F1` 검증용 디버그 액션 바 (기본 숨김, `DEBUG_ACTIONS_ENABLED = true`)**:
   - 패널 열림 + `is_transitioning == false` 상태에서 `F1` 키로 표시 토글 (`WASD` 비충돌).
   - `EXP +1000`, `레벨 -1 (드레인)`(`GrowthSystem.apply_level_drain()`), `사망 / 부활 토글`(`set_dead()` / `revive(mhp)`) 실행 직후 `party_manager.party_updated.emit()`으로 현재 탭과 `TownUI` 파티 카드를 즉시 동기화한다.

---

## 3. 아키텍처 제약 준수 확인

- **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않았다.
- **View/Domain 분리**: 스탯 상한·BP 배분·전직 판정·캐릭터 생성·레벨 드레인·파티 편성 규칙은 모두 `GrowthSystem`, `ClassChangeSystem`, `PartyManager`, `DataDB`에 위임했다.
- **통일 조작계 및 전환 잠금**: `WASD`/방향키 이동, `A/D` 탭·옵션 전환, `Enter` 확정, `Space` 뒤로/닫기(`ui_accept` 분리 유지), `F1` 디버그 바 토글을 지원하며 `GameState.is_transitioning == true` 동안 모든 입력을 차단한다.

---

## 4. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 184 string keys across 6 CSV files, 1 dialog files, and 7 master files.` (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **224 / 224 항목 통과 (0 failed, exit code `0`)**
  - 기존 `SPEC-08`~`SPEC-09` 14개 스위트(169 assertions) 전부 회귀 통과 + 신규 `SPEC-09.5` 3개 스위트(55 assertions) 전부 통과:
    1. `test_party_manage_ui_tabs_and_status`: `TownUI` 버튼 로컬라이제이션, `STATUS` 탭 6축 스탯/상한·HP·EXP·1~7단계 주문 슬롯 출력, `A/D` 및 숫자 `1~3` 3탭 전환, `is_transitioning == true` 입력 차단(탭/F1/Space), `Space` 닫기 확인.
    2. `test_party_manage_ui_create_swap_remove`: `MAX_PARTY_SIZE=6` 생성 차단, `MIN_PARTY_SIZE=1` 마지막 멤버 제거 보호, 신규 캐릭터 생성(BP=0, Lv.1, 이노센트, 6축 `base_stats` 일치), 전열/후열 순서 교체(`swap_members`) 및 `TownUI` 즉시 동기화, `locale_changed` 실시간 제목 갱신 확인.
    3. `test_party_manage_ui_f1_debug_actions`: 디버그 바 기본 숨김 및 `F1` 토글/`WASD` 비충돌, `EXP +1000` → `TownUI` 동기화 및 여관 휴식 레벨업·BP 적립 연동, `레벨 -1` 드레인 및 `Lv >= 1 / EXP 0` 하한 보호, `ALIVE ↔ DEAD` 토글 및 `TownUI` 즉시 동기화 확인.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
