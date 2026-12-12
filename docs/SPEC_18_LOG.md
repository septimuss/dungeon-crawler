# SPEC-18 구현 로그 (상단 키 네비게이션 UI 통일, 장비 비교 바 개편 및 2페이지 공용 장비 상세 화면)

- **작성일**: 2026-12-12
- **기준 스펙**: `docs/SPEC_18_UI_Navigation_And_Equipment_Detail.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/item_detail_view_model.gd` | 신규 | 순수 `RefCounted` 장비 상세(2페이지) 및 `Before / After` 비교 바 뷰모델(`ItemDetailViewModel`): 무기 vs 방어구·장신구 모드 판별, 위저드리 역방향 AC 비교 판정(`better`/`worse`/`same`), `[장비 해제]`/`__OCCUPIED_BY_MAIN__` 처리, Page 1 시안 B 하이브리드 요약 칩(`DataDB` 동적 순회·전체 가능 압축·`MAX_INLINE_CHIPS = 5` 초과 배지) + 연금 제약 해제(`forged_mods.removed_restrictions`) 인라인 직접 갱신 + Page 2 공용 `page2_affinity` 스키마 생성 |
| `res://scripts/ui/combat_affinity_panel_ui.gd` | 신규 | `StatusPanelUI` Page 2 전체(5대 속성 공방 대칭 + 학파별 스펠 내성 2×2 + `StatusSystem.DISPLAY_STATUS_IDS` 기반 상태이상 공방 대칭 + 16종족 배율 요약 필↔`Tab` 8×2 수평 그리드)를 추출한 공용 컴포넌트(`CombatAffinityPanelUI`, `778 × 422`). `StatusDisplayMode.CHARACTER_DUAL_HAND`(주/보 분리) 및 `StatusDisplayMode.ITEM_SINGLE`(단일 부여) 동시 지원, 음수 `#D14D41` 강조 및 `set_masked(true)` `?` 마스킹 제공 |
| `res://scripts/ui/equipment_compare_bar_ui.gd` | 신규 | 장비 관리 하단 `Before / After` 2행 고정 그리드 비교 바(`EquipmentCompareBarUI`, 높이 `68px`, `panel_box_sub`): 무기(`유형/사거리/명중/공격력/타수`) 및 방어구·장신구(`유형/AC/명중/회복`) 컬럼 전환, Flexoki Dark 시맨틱 증감 색상(`#879A39`/`#D14D41`/`#CECDC3`/`#575653`/`#3AA99F`), `[장비 해제]`/`양손 점유` 시 우측 수치 컬럼 숨김, `ko`↔`en` 0px 시프트 |
| `res://scripts/ui/equipment_detail_panel_ui.gd` | 신규 | `TownUI`·`CampUI`(및 향후 상점/창고/연금) 공용 2페이지 장비 상세 패널(`EquipmentDetailPanelUI`, `810 × 490`, 위치 `(242, 66)`, `panel_box` `alpha = 0.91`). 공통 44px 헤더(아이템명 + `[미감정]`/`[저주]`/`[제약해제]` 배지 + 중복 `[Q/E]` 텍스트 없는 2페이지 탭), Page 1(미감정명 행, 고정 3행 하이브리드 요약 칩 + 선택 `14×14` 아이콘 + `Tab` 전체 조건 매트릭스 드로어, 연금 인라인 청록 `#3AA99F` 덮어쓰기, 2열 기본 성능 + 선택 1줄 사용 효과/부여 스킬 스트립 `#8B7EC8`), Page 2(`CombatAffinityPanelUI` `ITEM_SINGLE` 100% 재사용 + 미감정 `?` 마스킹) |
| `res://scripts/ui/status_panel_ui.gd` | 수정 | Page 2 내부 구현을 공용 `CombatAffinityPanelUI`(`CHARACTER_DUAL_HAND`)로 교체하고 게터/시그널을 위임, 우상단 중복 `[Q/E] 탭 전환` 힌트 라벨(`_tab_hint_lbl`) 완전 제거 |
| `res://scripts/combat/status_system.gd` | 수정 | UI 표시용 상태이상 정렬 순서 단일 진실 공급원 `DISPLAY_STATUS_IDS`(9종) 및 `DISPLAY_STATUS_META`, `get_display_status_name_key()`, `get_display_status_specs()` 추가 |
| `res://scripts/systems/status_view_model.gd` | 수정 | 상태이상 집계 루프를 `StatusSystem.DISPLAY_STATUS_IDS` 단일 진실 공급원 순회로 통합하고 `values` 호환 필드 추가 |
| `res://scripts/core/asset_registry.gd` | 수정 | 선택적 엔티티 아이콘 로더 `load_entity_icon(category, entity_id) -> Texture2D` 및 `_entity_icon_cache` 추가 (미존재 시 경고 스팸 없이 `null` 안전 폴백) |
| `res://scripts/data/party_inventory.gd` | 수정 | 장비 인스턴스 `forged_mods` 직렬화/복원 시 `Dictionary`(`removed_restrictions` 포함)와 SPEC-13 `Array` 포맷 양쪽을 안전 보존하고, 구버전 세이브 누락 시 `{}` 기본값 복원. `clone_forged_mods()`, `get_removed_restrictions()`, `has_removed_restrictions()` 추가 |
| `res://scripts/town/town_ui.gd` | 수정 | 상단 중앙 단일 네비게이션 바 동적 갱신 `_refresh_top_nav_hint()` 통합(디버그 빌드 + 주점/마을 메인 한정 `P: 디버그 바` 접미사), 모든 서브 패널 하단 중복 키 힌트(`_add_footer_label`, `_status_spells_hint_lbl`, `_status_equip_hint_lbl`, `_growth_bp_hint`) 제거, 스펠 화면 `A`/`D` 파티원 전환 지원, `_status_equip_preview_lbl`을 `EquipmentCompareBarUI`로 교체, `EquipmentDetailPanelUI` 연동(`KEY_I` 열기/가드/하위 입력 차단/`Q`/`E`/`Tab`/`Space`/`I`) |
| `res://scripts/ui/camp_ui.gd` | 수정 | 상단 중앙 네비게이션 바 `_refresh_top_nav_hint()` 일원화(`StatusPanelUI`/`EquipmentDetailPanelUI` 페이지 전환 즉시 반영), `_config_footer_label` 및 빈 인벤토리 중복 힌트 제거, 캠프 인벤토리 장비 항목에 `EquipmentCompareBarUI` 및 `KEY_I` 공용 `EquipmentDetailPanelUI` 연동 |
| `res://data/localization/ui_strings.csv` | 수정 | `UI_NAV_*`(17종), `UI_EQUIP_COMPARE_*`/`UI_EQUIP_COL_*`/`UI_EQUIP_TYPE_*`(21종), `UI_EQUIP_DETAIL_*`/`UI_EQUIP_COND_*`/`UI_EQUIP_STAT_*`/`UI_EQUIP_BADGE_*`/`UI_STATUS_COL_INFLICT_SINGLE`(39종) 총 **77개 키(`ko`/`en`)** 추가 (`ui_strings.{ko,en}.translation` 재임포트 완료) |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-18` 신규 헤드리스 테스트 스위트 5종(`test_spec18_item_detail_vm_chips_overflow_unid_cursed`, `test_spec18_before_after_compare_bar_verdicts`, `test_spec18_inline_removed_restrictions_and_save_compat`, `test_spec18_combat_affinity_panel_shared_sync`, `test_spec18_top_nav_unification_and_town_camp_equip_detail_flow`) 추가 → 총 **72개 스위트, 1019개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-18` 완료 마일스톤, 신규 4개 파일 및 최신 테스트/로컬라이제이션 기준선 반영 |

---

## 2. 핵심 구현 상세 및 설계 노트

- **상단 키 네비게이션 단일 진실 공급원 (`TownUI` & `CampUI`)**:
  - `TownUI`와 `CampUI`의 모든 서브 패널 하단 키 힌트 및 `StatusPanelUI` 우상단 `[Q/E] 탭 전환`을 완전히 제거하고, 상단 중앙 네비게이션 바(`_hint_label`)만 상태 전환·페이지 전환(`page_changed`)·장비 포커스 전환·언어 전환(`locale_changed`) 시 `_refresh_top_nav_hint()`로 즉시 갱신되도록 일원화했다.
  - `P: 디버그 바` 접미사는 `is_debug_bar_enabled()`(`OS.is_debug_build()`)가 `true`이고 `TOWN_MAIN`/`TAVERN_MAIN`일 때만 결합하며 릴리스 모드에서는 절대 노출되지 않는다.
  - 비목표 준수: `CombatUI`, `EXPLORE`, `DialogUI`의 레이아웃 및 단축키 힌트는 일절 변경하지 않았다.
- **시안 B 하이브리드 요약 칩 + 동적 풀 고정 높이**:
  - `ItemDetailViewModel`은 `DataDB`의 `get_all_classes()`/`get_all_races()`/`get_all_genders()`/`get_all_alignments()`를 100% 동적 순회하며, 전체 가능 시 단일 녹색 배지(`전 직업 (N)` 등), 부분 가능 시 최대 `5개`(`MAX_INLINE_CHIPS`) 칩 + 골드 초과 배지(`[+N 더보기 (Tab)]`)로 압축하여 직업·종족 수가 증감해도 Page 1 조건 카드 높이(`128px`)가 `0px`도 변하지 않는다.
  - `forged_mods.removed_restrictions`의 `class`/`race`/`gender`/`alignment`/`main`/`sub`/`range` 플래그는 별도 표 없이 Page 1의 해당 필드 자체를 청록색(`#3AA99F`) `ALL (해제)` / `주·보조 (해제)` / `L (해제)`로 직접 덮어쓴다.
- **Page 2 100% 단일 컴포넌트 공유 (`CombatAffinityPanelUI`)**:
  - `StatusPanelUI` Page 2와 `EquipmentDetailPanelUI` Page 2 모두 동일한 `CombatAffinityPanelUI`를 임베드하고 `StatusSystem.DISPLAY_STATUS_IDS`를 단일 진실 공급원으로 참조한다.
- **헤드리스 컴파일 독립성**:
  - 모든 신규 UI 컴포넌트(`CombatAffinityPanelUI`, `EquipmentCompareBarUI`, `EquipmentDetailPanelUI`)는 `get_node_or_null("/root/LocalizationManager")` + `TranslationServer` 폴백을 사용해 `--script res://scripts/tests/test_runner.gd` 단독 실행 시에도 Autoload 초기화 순서와 무관하게 컴파일·동작한다.

---

## 3. 자동화 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - 신규 전역 클래스 4종(`ItemDetailViewModel`, `CombatAffinityPanelUI`, `EquipmentCompareBarUI`, `EquipmentDetailPanelUI`) 등록 및 `ui_strings.csv` 재임포트 오류 0건 (exit code `0`)
- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 640 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`, `NAME_*` 금지 접두사 0건)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **1019 / 1019 항목 통과 (72개 스위트, 0 failed, 0 script errors, exit code `0`)**
  - 기존 SPEC-08 ~ SPEC-17 및 Windows 빌드 파이프라인 971건 전수 통과 + SPEC-18 신규 48건 전수 통과.

---

## 4. 수동 확인 체크리스트 (에디터 / 런타임 실행용)

- [ ] 주점 메인 → 상태창(Page 1 ↔ Page 2) → 스펠 → 장비 관리(슬롯 ↔ 후보) → 장비 상세(Page 1 ↔ Page 2) → BP 배분 이동 시 상단 중앙 바가 실시간으로 갱신되고, 서브 패널 하단·우상단에 중복 키 힌트가 없는지 확인.
- [ ] 장비 관리에서 `[장비 해제]` 포커스 시 하단 비교 바가 `After [유형] 없음`만 깔끔히 표시하고, 무기/방어구 교체 시 증감 수치 색상이 `#879A39`(향상) / `#D14D41`(저하) / `#CECDC3`(동일) / `#575653`(0/`-`)으로 구분되는지 확인.
- [ ] 장비 관리 및 캠프 인벤토리 장비 항목에서 `I` 키로 `EquipmentDetailPanelUI`(`810 × 490`, `(242, 66)`, `alpha = 0.91`)가 열리고, 뒤로 `StandingPortraitUI`가 자연스럽게 비치며 하단 `PartyBarUI`가 유지되는지 확인.
- [ ] 장비 상세 Page 1에서 `Tab`으로 전체 장착 조건 매트릭스가 토글되고, `Q`/`E`로 Page 2(`CombatAffinityPanelUI`) 전환 및 Page 2 `Tab`으로 16종족 8×2 수평 그리드가 토글되는지 확인.
- [ ] `Space` 또는 `I`로 상세 화면을 닫을 때 직전 포커스가 그대로 복구되고, `ko`↔`en` 언어 전환 시 모든 패널 크기가 `0px`도 흔들리지 않는지 확인.
