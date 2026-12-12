# SPEC-17 구현 로그 (공용 2-페이지 캐릭터 STATUS UI 전면 개편 — Proposal B 공방 대칭표)

- **작성일**: 2026-12-12
- **기준 스펙**: `docs/SPEC_17_Status_UI_Rework.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/status_view_model.gd` | 신규 | 순수 `RefCounted` 캐릭터 STATUS 집계기(`StatusViewModel.build(character, data_db, equipment_system, skill_engine, spell_system) -> Dictionary`, SceneTree 비의존): 비약어 종족/직업/성향/성별·실시간 AC·상태 배지(`kills`/`deaths`/`age`/`gp` 완전 제외), 6축 기본+장비 보너스 스탯, `spell_schools.json` 기반 계열별 1~7티어 스펠 스톡(`format_spell_stock_tiers()`), 보유 스킬(`ACTIVE`/`PASSIVE`/`REACTION`, `CLASS`/`EQUIP` 출처 구분), 자연 회복 지표(`status_recovery_pct`, `turn_hp_regen`), 5대 속성 공방 대칭 + 0% 뮤팅 메타, 학파별 스펠 내성, 9대 상태이상 주/보 부여↔저항 대칭, 16종족 공격 배율(`SLAYER`/`NULLIFY`/`NORMAL`) 및 유효 특효 필터(`get_active_race_multipliers()`) 집계 |
| `res://scripts/ui/status_panel_ui.gd` | 신규 | `TownUI`와 `CampUI`가 100% 공유하는 고정 크기(`810 × 490`, 위치 `(242, 66)`, `clip_contents = true`) 2-페이지 `StatusPanelUI`: 외곽 `UIStyleKit("panel_box")` `TILE` 9-슬라이스(`alpha = 0.91` 반투명, 후면 `StandingPortraitUI` 투과) + 내부 `panel_box_sub` 서브카드 + Flexoki Dark `UIPalette` 15종 준수. Page 1(상단 프로필/KPI, 6축 20 다이아몬드 Pip, 계열별 1~7티어 스펠 스톡, 보유 스킬 스크롤 목록, 38px 자연 회복 스트립), Page 2(5대 속성 ATK↔DEF 대칭표, 2×2 학파 내성, 9대 상태이상 부여(주/보)↔저항 대칭표, 16종족 공격 배율 요약 알약 기본 + `Tab`/버튼 토글 8×2 수평 그리드 — 세로 글씨·`=`·`X` 완전 배제, 0%/×1.0 `#575653` 뮤팅, 모든 라벨 `clip_text`+말줄임으로 `ko`↔`en` 0px 시프트) |
| `res://scripts/town/town_ui.gd` | 수정 | 레거시 인라인 `_status_detail_panel`(`760 × 450`)을 공용 `StatusPanelUI`(`810 × 490`)로 교체하고 `get_status_panel_ui()` 공개. `TAVERN_STATUS_RESULT`에서 `Q`/`E` 페이지 전환, Page 2 `Tab` 16종족 그리드 토글, `A`/`D`(`←`/`→`) 점유 파티원 순환(`PartyBarUI`·`StandingPortraitUI`·`StatusPanelUI` 즉시 동기화), `Space` 뒤로가기, `is_transitioning` 및 `ModalPopup` 입력 차단 연결. 기존 좌측 `[스펠]`(`SPEC-12`)·`[장비]`(`SPEC-13`) 진입 흐름 무손실 유지 |
| `res://scripts/ui/camp_ui.gd` | 수정 | 레거시 인라인 `_status_view_panel`(`760 × 450`)을 공용 `StatusPanelUI`(`810 × 490`)로 교체하고 `get_status_panel_ui()` 공개. `CAMP_STATUS_VIEW`에 동일한 `StatusViewModel` 파이프라인 및 `Q`/`E`·`Tab`·`A`/`D`(`←`/`→`)·`Space`·`is_transitioning`·`ModalPopup` 가드 연결, `KEY_Q`/`KEY_TAB` 탐험 입력 유출 차단 추가 |
| `res://data/localization/ui_strings.csv` | 수정 | `UI_STATUS_*`(탭/프로필/섹션/회복/스킬 태그/종족 요약·토글), `UI_STAT_*`(6축), `UI_ELEM_*`(5대 속성), `UI_STATUS_AIL_*`(9대 상태이상), `UI_MONSTER_RACE_*`(16종족) 총 66개 키(`ko`/`en`) 신규 추가 및 `UI_CAMP_HINT_STATUS_VIEW` 단축키 힌트 최신화 (`ui_strings.{ko,en}.translation` 재임포트 완료) |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 Town/Camp 상태창 크기·스펠 스톡 포맷 단언을 `SPEC-17` 공용 `StatusPanelUI`(`810 × 490`, `n / n / n / n / n / n / n`, STATUS 내 스펠 목록 배제) 기준으로 갱신하고, `SPEC-17` 전용 헤드리스 테스트 스위트 3종(`test_spec17_status_view_model_aggregation`, `test_spec17_status_panel_ui_pages_visuals_and_locale`, `test_spec17_town_and_camp_shared_status_integration`) 추가 → 총 **67개 스위트, 971개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-17`(`StatusViewModel` + Town/Camp 공용 2-페이지 `StatusPanelUI`)을 최신 기준선으로 반영 |

---

## 2. 핵심 구현 상세 및 설계 노트

- **헤드리스 스크립트 컴파일 독립성**: `StatusPanelUI`는 `get_node_or_null("/root/LocalizationManager")` 안전 조회와 `TranslationServer` 폴백을 사용해 `--script res://scripts/tests/test_runner.gd` 단독 실행 시에도 Autoload 초기화 순서와 무관하게 컴파일·동작한다.
- **비목표 및 잠금 UI 계약 100% 준수**:
  - `StatusPanelUI` 내부에는 개별 주문 설명·시전 목록을 넣지 않고 Page 1에 계열별 1~7티어 잔여 스톡(`4 / 3 / 2 / 1 / 0 / 0 / 0`)만 표시하며, 기존 주점 `[스펠]`(`TAVERN_STATUS_SPELLS`, `SPEC-12`)과 `[장비]`(`TAVERN_STATUS_EQUIP`, `SPEC-13`) 화면을 그대로 보존했다.
  - `처치 / 사망`(`kills`/`deaths`), `AGE`, 개인 `GP` 필드는 `StatusViewModel`과 `StatusPanelUI` 양쪽에서 완전히 제외했다.
  - 우측 하단 `StandingPortraitUI`는 반투명(`alpha = 0.91`) `StatusPanelUI` 뒤에서 상시 노출되며, 하단 `SPEC-16.1` 갈레리아 스타일 `PartyBarUI`(`188 × 124`, 이름 미표시·HP 단독)와 `Space` 취소 분리 규약을 그대로 유지했다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - 신규 클래스(`StatusViewModel`, `StatusPanelUI`) 전역 등록 및 `ui_strings.csv` → `.translation` 재임포트 오류 0건 (exit code `0`)
- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 563 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
  - 폐기 접두사 `NAME_` 잔존 참조 **0건** 확인 (`SPEC-07.8.1` 회귀 통과)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **971 / 971 항목 통과 (67개 스위트, 0 failed, 0 script errors, exit code `0`)**
  - 신규 검증 범위:
    - `StatusViewModel`: null 안전 기본값, 4학파 1~7티어 스톡 포매팅, 6축 기본+장비 합산, 스킬 `ACTIVE`/`PASSIVE`/`REACTION`·`CLASS`/`EQUIP` 분류, 자연 회복률/턴당 HP 재생, 5대 속성·학파 내성·9대 상태이상(주/보 분리)·0% 뮤팅 메타, 16종족 `SLAYER`/`NULLIFY`/`NORMAL` 및 유효 필터링, `kills`/`deaths`/`age`/`gp` 완전 배제.
    - `StatusPanelUI`: `810 × 490` 고정 기하, `panel_box` `TILE` 9-슬라이스(`alpha = 0.91`), Page 1/Page 2 색상 토큰(`#4385BE`, `#DA702C`, `#8B7EC8`, `#3AA99F`, `#D14D41`, `#575653`), 20 다이아몬드 Pip, `Q`/`E` 전환, Page 1 `Tab` 무시, Page 2 `Tab` 8×2 수평 그리드(회전 0°·`=`/`X` 배제), `ko`↔`en` 0px 레이아웃 시프트.
    - `TownUI` & `CampUI` 통합: 동일 `StatusPanelUI` 인스턴스 재사용, `StandingPortraitUI`/`PartyBarUI` 동시 연동, `A`/`D`(`←`/`→`) 파티원 순환 동기화, `is_transitioning` 입력 차단, `Space` 취소 복귀.
