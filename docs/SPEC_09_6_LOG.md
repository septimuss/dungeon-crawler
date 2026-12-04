# SPEC-09.6 구현 로그 (마을·주점 고정 사이즈 UI 리뉴얼, 대기 보관함 및 공용 팝업)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_09_6_Town_Tavern_Fixed_UI.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/party_manager.gd` | 수정 | `reserve_members: Array[CharacterData]` 추가, 초기 파티 생성 시 `DataDB` + `GrowthSystem.create_character()`로 초기 대기 캐릭터 3명(BP 0) 기본 등록, `move_to_reserve()`(`MIN_PARTY_SIZE=1` 보호)·`add_from_reserve()`(`MAX_PARTY_SIZE=6` 보호) 및 `to_dict()`/`from_dict()` 직렬화·하위 호환 구현 |
| `res://scripts/save_manager.gd` | 수정 | `SaveManager.to_dict()`에 `reserve_members` 배열 직렬화 추가, 구버전 세이브(`reserve_members` 누락) 로드 시 빈 배열 안전 초기화 유지 |
| `res://scripts/ui/modal_popup.gd` | 신규 | `ModalPopup` (`Control`): 전체 반투명 Dim(`Color(0,0,0,0.6)`) + 고정 크기 알림형(`Notice`, `480 × 200`, 3줄 + `[확인]`) / 확인형(`Confirm`, `480 × 220`, 4줄 + `[예]/[아니오]`), 활성 중 하위 입력 전면 차단 |
| `res://scripts/ui/stat_pip_panel.gd` | 신규 | `StatPipPanel` (`Panel`, `460 × 450` 고정): 전직(`■` 보유 / `▲` 부족 / `□` 빈 칸)과 성장(`■` 기존 / `◆` 증가 / `□` 빈 칸)이 공유하는 6축 × 20칸 고정 스탯 Pip 컴포넌트 |
| `res://scripts/town/town_ui.gd` | 수정 | `1280 × 720` 고정 사이즈 기준 마을(`TOWN_MAIN`, `TOWN_CONFIG`, `TOWN_WORLD_MAP`) 및 주점(`TAVERN_MAIN`, `ADD_LIST`/`ADD_SLOT`, `REMOVE_SELECT`, `STATUS_SELECT`/`RESULT`, `JOB_SELECT`/`CHANGE`, `GROWTH_SELECT`/`ALLOC`) 통합 상태 머신 리뉴얼, `CombatUI` 규격 하단 6슬롯 고정 파티 바(`1240 × 124`, 슬롯 `196 × 112` 빈 프레임 유지), 우측 하단 스탠딩(`380 × 520`), `P` 키 디버그 액션 바(`KEY_P` 즉시 소비, `WASD` 비충돌) 구현 |
| `res://data/localization/ui_strings.csv` | 수정 | `UI_TAVERN_NAME`, 마을/주점 메뉴, 팝업, Pip 범례, 힌트 등 신규 로컬라이제이션 키 39종(`ko`/`en`) 등록 및 Godot `--import` 반영 |
| `res://project.godot` | 수정 | `[display]` 기준 뷰포트 해상도 `1280 × 720` 명시 (`window/size/viewport_width=1280`, `viewport_height=720`) |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 `SPEC-08`~`SPEC-09.5` 테스트(224개) 회귀 유지 + `SPEC-09.6` 테스트 4개 스위트(94개 assertion) 추가 → 총 318개 검증 |

---

## 2. 핵심 구현 상세

1. **대기 보관함 (`reserve_members`)**:
   - `init_default_party()` 호출 시 `GrowthSystem.create_character()`를 통해 `BP = 0`, `Lv.1`, `ALIVE`, 이노센트 상태의 초기 대기 캐릭터 3명(`알렉스`, `엘라`, `카인`)을 생성한다.
   - `move_to_reserve(idx)`는 `MIN_PARTY_SIZE (1)` 보호, `add_from_reserve(reserve_idx, target_slot)`는 `MAX_PARTY_SIZE (6)` 보호를 보장한다.
2. **고정 사이즈 절대 원칙 (`1280 × 720`)**:
   - 모든 패널을 `Panel` + `clip_contents = true` + 명시적 `custom_minimum_size`/`size`로 고정하고, 모든 텍스트는 `clip_text = true` + `TextServer.OVERRUN_TRIM_ELLIPSIS`를 적용해 `ko`/`en` 전환 시 1px도 흔들리지 않는다.
   - 규격 준수: 위치명 박스(`280 × 44`, `TAVERN_*`에서 `UI_TAVERN_NAME` 유지), 좌측 메뉴(`260 × 360`, 행당 `48px`), 스탠딩(`380 × 520`), 하단 파티 바(`1240 × 124`, `196 × 112` 빈 프레임 6슬롯 상시 유지), 대기 목록(`520 × 420`, `이름 220 | 직업 180 | Lv 80`, 골드 열 제외), 상태 더미 메뉴(`200 × 240`, `스펠`/`장비` 비활성) + 상세(`760 × 450`), 공용 Pip(`460 × 450`), 전직 우상단 예약(`480 × 150`) + 목록(`480 × 288`), 성장 BP 패널(`480 × 450`), 모달 팝업(`Notice 480 × 200` / `Confirm 480 × 220`).
3. **주점 5대 플로우 & `P` 키 디버그 바**:
   - **파티 추가**: 6인 만원 시 알림 팝업, 대기 목록 선택 → 하단 첫 번째 빈 슬롯 자동 포커스 → `A/D` 이동 → `Enter` 편입 후 목록 복귀.
   - **대기(이탈)**: 확인 팝업 없이 `Enter` 즉시 이탈 + 다음 파티원 자동 포커스(연속 이탈), 1인 남을 시 알림 팝업.
   - **전직 / 성장**: 공용 `StatPipPanel`로 부족 칸(`▲`)·증가 칸(`◆`) 실시간 계산 및 팝업/확정 처리.
   - **`P` 키 디버그 바**: 기본 숨김, `KEY_P` 입력 시 `set_input_as_handled()` + 즉시 `return`으로 `WASD` 커서 오동작 원천 차단, 팝업·전환 중 차단.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 223 string keys across 6 CSV files, 1 dialog files, and 7 master files.` (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **318 / 318 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 `SPEC-08`~`SPEC-09.5` 17개 스위트(224 assertions) 전량 회귀 통과 + 신규 `SPEC-09.6` 4개 스위트(94 assertions) 통과:
    1. `test_reserve_roster_and_save_roundtrip`: 초기 대기 캐릭터 3명(BP=0), 6인 상한·1인 하한 보호, `SaveManager` v2 라운드트립 및 `reserve_members` 누락 구버전 세이브 하위 호환 확인.
    2. `test_town_tavern_fixed_ui_flow`: 12개 핵심 패널 고정 치수 및 `ko ↔ en` 전환 불변성, 1인 파티 시 6슬롯 빈 프레임 유지, `Config`/`World Map` 메뉴 교체, `Reset` 확인 팝업(`480 × 220`), `Inn` 즉시 숙박 + 알림 팝업(`480 × 200`) 및 팝업 입력 차단, `Tavern` 진입 시 위치명 박스 유지 + `UI_TAVERN_NAME` 전환 확인.
    3. `test_tavern_add_remove_status_job_growth`: 6인 만원 알림, 즉시 연속 이탈 + 다음 슬롯 포커스 + 1인 알림, 빈 슬롯 자동 포커스 편입, 상태창 더미 메뉴(`스펠`/`장비`) 무반응, 전직 20칸 Pip 부족(`▲`) 계산 + 알림/확인 팝업, 성장 20칸 Pip 증가(`◆`) + `A/D` 증감 + `Enter` 확정 확인.
    4. `test_debug_bar_p_key_toggle_no_conflict`: `P` 키 토글, `is_transitioning` 차단, `W/A` 커서 비충돌, 포커스 대상 `EXP +1000` / `레벨 -1` / `ALIVE ↔ DEAD` 및 하단 파티 바 즉시 동기화 확인.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
