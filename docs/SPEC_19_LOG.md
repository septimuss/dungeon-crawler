# SPEC-19 구현 로그 (전역 UI 스크롤바 금지·장비 매트릭스 정리, 캠프 상태/스펠 분리 및 공용 스펠 상세/사용 화면)

- **작성일**: 2026-12-12
- **기준 스펙**: `docs/SPEC_19_No_Scrollbar_And_Spell_Detail_UI.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/spell_detail_view_model.gd` | 신규 | 순수 `RefCounted` 공용 스펠 상세/사용 뷰모델(`SpellDetailViewModel`): `MAX_SPELL_SCHOOLS = 4`, `MAX_SPELL_TIERS = 7`, `MAX_SPELLS_PER_TIER = 4` 상한 적용, 심플 잔여 횟수 포매터(`format_tier_counts_line()` → `"4 / 2 / 0 / 0 / 0 / 0 / 0"`, `T1:`/`현재/최대` 제거), 거점·캠프 컨텍스트 태그 판별(`get_context_tag_info()`), 향후 변수명 토큰 치환 확장을 위한 단일 진입점 훅(`format_spell_description()`, 현 단계 CSV `desc_key` 번역 원문 반환), `build()` 정규화 스냅샷 생성 |
| `res://scripts/ui/spell_detail_panel_ui.gd` | 신규 | `TownUI`(거점 `Context.TOWN`)와 `CampUI`(캠프 `Context.CAMP`)가 100% 공유하는 고정 `810 × 490`, `(242, 66)`, `alpha = 0.91`, 스크롤바 0개 스펠 상세/사용 패널(`SpellDetailPanelUI`). 44px 헤더(`{name} — 스펠` + 컨텍스트 배지), 상단 `spell-tier-stocks`(`778 × 172`, `panel_box_sub`, MAX 4 계통 고정·잔여 횟수 단독 표기·포커스 골드 셀 `#D0A215`/`#3A2D04`), 하단 좌측 `spell-tier-list`(`300 × 238`, `panel_box_sub`, MAX 4 고정 슬롯·순수 주문명·활성/비활성 구분 및 비활성 주문 포커스 열람 지원), 하단 우측 `주문 상세 설명`(`466 × 238`, 별도 `panel_box_sub`, 주문명 + 컨텍스트 태그 + `format_spell_description()` 본문), 3단계 포커스 상태 머신(`TIER_SELECT` → `SPELL_SELECT` → `TARGET_SELECT`), `PartyBarUI` 마우스 호버/클릭 대상 선택(`select_target_slot`) 지원 |
| `res://data/master/spells.json` | 수정 | 13개 마스터 주문 전체에 `usable_in_camp: bool` 및 `usable_in_town: bool` 명시 추가 (치유·정화·부활 5종은 둘 다 `true`, `spell_escape_warp`는 `usable_in_camp: true, usable_in_town: false`[캠프 전용], 전투 공격·버프·소환 7종은 둘 다 `false`) |
| `res://scripts/core/data_db.gd` | 수정 | `_validate_spells()`에 선택적 `usable_in_camp` / `usable_in_town` 불리언 타입 무결성 검증 추가 |
| `res://scripts/systems/spell_system.gd` | 수정 | `is_spell_usable_in_camp()`, `is_spell_usable_in_town()`(미기재 시 안전 폴백 포함), `can_cast_in_context(caster, spell_def, context)`, `cast_out_of_combat(caster, targets, spell_id, data_db, context)`(사전 대상 생존/사망 유효성 검증으로 무효 시전 슬롯 소모 방지, `hp_heal`/`status_cure`/`revive`/탐색 지원 안전 훅 및 `forgets_on_use` 반영, SFX ID·잔여 슬롯 반환) 추가 |
| `res://scripts/ui/equipment_detail_panel_ui.gd` | 수정 | SPEC-18 Page 1 `Tab` 전체 장착 조건 매트릭스 드로어의 중복 제목 라벨(`전체 장착 조건 매트릭스`) 및 `ScrollContainer` 완전 제거, `clip_contents = true` 고정 `VBoxContainer`와 `직업` / `종족` / `성별 \| 성향`(1행 2열 `HBoxContainer` `MatrixGenderAlignmentRow`) 콤팩트 레이아웃으로 교체 |
| `res://scripts/ui/status_panel_ui.gd` | 수정 | `_spell_stocks_scroll` 및 `_skills_scroll`(`ScrollContainer`)을 `clip_contents = true` 고정 `Control` 컨테이너(`_spell_stocks_clip`, `_skills_clip`)로 교체하여 전역 UI 스크롤바 0개 정책 완수 |
| `res://scripts/town/town_ui.gd` | 수정 | 기존 읽기 전용 `_status_spells_panel`을 공용 `SpellDetailPanelUI`(`Context.TOWN`)로 전면 교체, 상단 중앙 네비게이션 바(`UI_NAV_SPELL_TIER` / `UI_NAV_SPELL_LIST` / `UI_NAV_SPELL_TARGET`) 및 `PartyBarUI` `TARGET_SELECT` 회복 하이라이트 연동, 시전 완료 시 `AudioManager` SFX·피드백·`message_log`·`party_updated` 즉시 갱신 |
| `res://scripts/ui/camp_ui.gd` | 수정 | 좌측 캠프 메뉴의 `상태 / 스펠` 통합 항목을 `[상태]`(index 2 → 공용 `StatusPanelUI`)와 `[스펠]`(index 3 → 공용 `SpellDetailPanelUI`, `Context.CAMP`)로 분리(총 6종 고정 버튼, `LEFT_MENU_SIZE = 260 × 360`), `ScreenState.CAMP_SPELL_SELECT`(6) / `CAMP_SPELL_VIEW`(7) 추가 및 상단 네비게이션 바·`PartyBarUI`·SFX·`message_log` 연동 |
| `res://data/localization/ui_strings.csv` | 수정 | `UI_NAV_SPELL_TIER`/`LIST`/`TARGET`, `UI_SPELL_HEADER_TITLE`, `UI_SPELL_CTX_TOWN`/`CAMP`, `UI_SPELL_TAG_*`(4종), `UI_SPELL_TIER_EMPTY`, `UI_SPELL_CAST_*`(6종), `UI_CAMP_MENU_STATUS`/`SPELLS`, `UI_CAMP_SPELL_SELECT_PROMPT` 총 **20개 키(`ko`/`en`)** 추가 (`ui_strings.{ko,en}.translation` 재임포트 완료) |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-19 규격 변경에 맞춘 기존 회귀 검증 4건 갱신 + 신규 SPEC-19 헤드리스 테스트 스위트 6종(Suites 73~78: `test_spec19_spell_detail_vm_max4_and_desc_hook`, `test_spec19_town_vs_camp_context_activation`, `test_spec19_out_of_combat_heal_cast_and_slot_depletion`, `test_spec19_spell_detail_panel_ui_3stage_flow_and_locale`, `test_spec19_camp_status_spell_split_and_town_shared_integration`, `test_spec19_global_no_scrollbar_and_equip_matrix_cleanup`) 추가 → 총 **78개 스위트, 1062개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-19` 완료 마일스톤, 전역 UI 스크롤바 금지 원칙, `CampUI` 상태/스펠 분리, 신규 `SpellDetailViewModel`/`SpellDetailPanelUI` 및 최신 테스트·로컬라이제이션 기준선 반영 |

---

## 2. 핵심 구현 상세 및 설계 노트

- **전역 UI 스크롤바 금지 원칙 (Global No-Scrollbar Policy)**:
  - `TownUI`, `CampUI`, `StatusPanelUI`, `EquipmentDetailPanelUI`, `SpellDetailPanelUI`, `PartyManageUI` 전체 노드 트리 및 스크립트/씬에서 `ScrollContainer`, `VScrollBar`, `HScrollBar`를 전수 제거했다(예외: 탐험 화면 `MessageLogUI`만 허용).
  - `EquipmentDetailPanelUI` Page 1 `Tab` 드로어는 불필요한 제목 라벨을 제거하고 `직업` / `종족` / `성별 | 성향`(1행 2열) 고정 영역으로 배치해 스크롤 없이 모든 장착 조건을 한눈에 표시한다.
- **`TownUI` & `CampUI` 100% 공용 `SpellDetailPanelUI` & 3단계 포커스 흐름**:
  - `SpellDetailPanelUI`는 `StatusPanelUI`/`EquipmentDetailPanelUI`와 완벽히 동일한 프레임 기하(`810 × 490`, `(242, 66)`, `alpha = 0.91`)를 유지하여 후면 `StandingPortraitUI` 투과와 하단 `PartyBarUI` 가시성을 보존한다.
  - 상단 `spell-tier-stocks`(`778 × 172`)는 `MAX_SPELL_SCHOOLS = 4` 계통을 고정 높이로 배치하고 `4 / 2 / 0 / 0 / 0 / 0 / 0` 심플 잔여 횟수만 표기한다.
  - 하단 좌측 `spell-tier-list`(`300 × 238`, `MAX_SPELLS_PER_TIER = 4` 고정 슬롯)와 하단 우측 `주문 상세 설명`(`466 × 238`, 별도 `panel_box_sub`)을 분리해, 현재 컨텍스트에서 비활성인 전투 전용·캠프 전용 주문에도 자유롭게 포커스를 옮겨 설명과 컨텍스트 태그(`거점·캠프` / `캠프 전용` / `전투 전용`)를 열람할 수 있으며 비활성 주문의 `Enter`는 안전하게 무시된다.
  - `TIER_SELECT`(계통/티어 `W/S/A/D`, 파티원 `Q/E`, 진입 `Enter`, 닫기 `Space`) → `SPELL_SELECT`(주문 `W/S`, `Q/E` 잠금, 시전/대상 진입 `Enter`, 복귀 `Space`) → `TARGET_SELECT`(`PartyBarUI` `A/D` + `BORDER_HEAL` 하이라이트, 시전 확정 `Enter`, 취소 `Space`)의 3단계 상태 머신과 상단 네비게이션 바(`UI_NAV_SPELL_TIER`/`LIST`/`TARGET`)를 완전히 동기화했다.
- **비목표 준수 & 향후 확장성 유지**:
  - `SpellDetailViewModel.format_spell_description(spell_def, caster, tr_callable)`은 향후 `{power}`/`{status}`/`{hits}` 변수명 토큰 치환 엔진을 단일 지점에 도입할 수 있도록 인터페이스를 보존하되, 현 단계에서는 CSV `desc_key` 원문을 그대로 반환한다.
  - 던전 귀환/워프/텔레포트 맵 이동 로직은 구현하지 않고 `SpellSystem.cast_out_of_combat()`의 비전투 확장 훅으로만 안전하게 유지했다.
  - `CombatUI`의 전투 스펠 메뉴와 `CampAutoHealSystem` 로직은 일절 변경하지 않았다.

---

## 3. 자동화 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - 신규 전역 클래스 2종(`SpellDetailViewModel`, `SpellDetailPanelUI`) 등록 및 `ui_strings.csv` 재임포트 오류 0건 (exit code `0`)
- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 660 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`, `NAME_*` 금지 접두사 0건)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **1062 / 1062 항목 통과 (78개 스위트, 0 failed, 0 script errors, 0 ObjectDB leaks, exit code `0`)**
  - 기존 SPEC-08 ~ SPEC-18 및 Windows 빌드 파이프라인 전수 통과 + SPEC-19 신규 6개 스위트(43개 검증 항목) 전수 통과.

---

## 4. 수동 확인 체크리스트 (에디터 / 런타임 실행용)

- [ ] 주점 `[장비]` 및 캠프 `[인벤토리]` 장비 상세(`I`) Page 1에서 `Tab`을 눌렀을 때 중복 제목과 스크롤바 없이 `직업` / `종족` / `성별 | 성향`(1행 2열) 조건 매트릭스가 깔끔하게 표시되는지 확인.
- [ ] 캠프(`C`) 좌측 메뉴가 `자동 회복` / `자동 회복 설정` / `상태` / `스펠` / `인벤토리` / `닫기` 6종으로 분리되어 있고, `[상태]`는 `StatusPanelUI`를, `[스펠]`은 `SpellDetailPanelUI`(배지: `캠프`)를 여는지 확인.
- [ ] 주점 상태창 `[스펠]`과 캠프 `[스펠]` 모두 동일한 `810 × 490`, `(242, 66)`, `alpha = 0.91` 반투명 패널로 열리고 뒤로 `StandingPortraitUI`가 자연스럽게 비치며 하단 `PartyBarUI`가 유지되는지 확인.
- [ ] 상단 스톡 영역이 `4 / 2 / 0 / 0 / 0 / 0 / 0` 심플 잔여 횟수만 표시하고, `W/S/A/D`로 `(계통, 티어)` 포커스를 이동하면 골드 셀 하이라이트(`#D0A215`/`#3A2D04`)와 하단 좌측 주문 목록이 즉시 갱신되는지 확인.
- [ ] `SPELL_SELECT`에서 비활성 주문(예: `화염탄` 또는 거점에서의 `탈출 워프`)에도 포커스를 옮겨 우측 별도 설명 패널의 설명과 컨텍스트 태그(`전투 전용`/`캠프 전용`)를 읽을 수 있고 `Enter`가 무시되는지 확인.
- [ ] 활성 회복 주문 선택 후 `TARGET_SELECT`에서 하단 `PartyBarUI` 아군을 선택해 `Enter` 시전 시 SFX 재생, HP 즉시 회복, 잔여 횟수 즉시 차감, 0 도달 시 즉각 비활성화, 그리고 `ko`↔`en` 전환 시 `0px` 레이아웃 시프트 유지 여부를 확인.
