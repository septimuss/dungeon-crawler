# SPEC-18: 상단 키 네비게이션 UI 통일, 장비 비교 바 개편 및 2페이지 공용 장비 상세 화면

## 1. 개요, 전제 조건 및 비목표 (Scope & Non-Goals)

### 1.1 목적
현재 주점(`TownUI`) 및 캠프(`CampUI`) 등 상단 네비게이션 바가 존재하는 화면에서 서브 패널 하단·우상단에 중복 출력되던 조작 힌트를 상단 바의 중앙 단일 영역으로 일원화하고, 장비 관리 화면의 하단 변경 미리보기를 직관적인 `Before / After` 2행 비교 바로 개편한다. 아울러 캐릭터 상태창(`StatusPanelUI`, `SPEC-17`)과 완전히 동일한 **2페이지 구조**를 공유하는 공용 장비 상세 화면(`EquipmentDetailPanelUI`)을 구축한다. Page 1은 아직 확정되지 않은 직업·종족 수 변화에 높이가 흔들리지 않는 **하이브리드 요약 칩(시안 B)** + **연금 제약 해제 인라인 직접 갱신** 방식으로 설계하고, Page 2는 기존 `StatusPanelUI` Page 2 전체를 공용 컴포넌트(`CombatAffinityPanelUI`)로 추출해 100% 동일 코드로 재사용한다.

### 1.2 전제 조건 (Baseline: SPEC-17 완료 상태)
- 엔진 및 해상도: Godot 4.7.2 / GDScript (정적 타이핑), `1280 × 720` 고정 뷰포트.
- 공통 UI 시스템: `UIPalette` (Flexoki Dark 15토큰), `UIStyleKit` (9-slice / `TILE` + 자동 폴백), `PartyBarUI` (Galleria 스타일 `188 × 124`), `StandingPortraitUI` (`380 × 520`), `StatusPanelUI` (`810 × 490`, `(242, 66)`, `alpha = 0.91`), `MenuStyleHelper`, `ModalPopup`.
- 검증 기준선: `test_runner.gd` **971 / 971** (67 suites), `validate_localization.py` **563 keys** (0 에러).

### 1.3 명시적 비목표 (Non-Goals — Antigravity 임의 확장 금지)
- **전투(`CombatUI`) 및 필드 탐색(`EXPLORE`) 화면의 조작 힌트/레이아웃 변경 금지**: 본 스펙의 키 네비게이션 통일은 **상단 네비게이션 바가 이미 표시되고 있는 화면(`TownUI`, `CampUI`)**으로 한정한다.
- **연금/단조(Alchemy/Forging) 제작 로직 구현 금지**: 본 스펙에서는 향후 연금 시스템이 `forged_mods.removed_restrictions` 데이터를 주입했을 때 Page 1에 즉시 인라인 반영되도록 데이터 훅·직렬화·표시 규칙만 구현한다. 연금 UI·재료·AP 계산은 구현하지 않는다.
- **신규 Autoload 추가 금지**: `LocalizationManager` 단독 Autoload 정책을 유지한다.
- **신규 프로시저럴 `_draw()` 프레임 추가 금지**: 모든 패널·바·구분선은 `UIStyleKit` 및 `UIPalette` 기반 `Control` 노드로 구성한다.
- **세로 텍스트 및 `=`/`X` 종족 상성 기호 도입 금지**: `SPEC-17`에서 확정된 가로 요약 필 + `Tab` 토글 8×2 가로 그리드 표준을 그대로 따른다.

---

## 2. 파일 변경 목록 (File Change Table)

| 경로 | 구분 | 역할 |
| :--- | :--- | :--- |
| `res://scripts/systems/item_detail_view_model.gd` | 신규 | 순수 `RefCounted` 장비 상세(2페이지) 및 `Before / After` 비교 뷰모델 (`ItemDetailViewModel`), 하이브리드 요약 칩/인라인 제약 해제 계산 |
| `res://scripts/ui/combat_affinity_panel_ui.gd` | 신규 | `StatusPanelUI` Page 2 전체(5대 속성 공방 대칭 + 스펠 학파 내성 + 9대 상태이상 공방 대칭 + 16종족 배율)를 추출한 공용 컴포넌트 (`CombatAffinityPanelUI`) |
| `res://scripts/ui/equipment_compare_bar_ui.gd` | 신규 | 장비 관리 하단 `Before / After` 2행 비교 바 컴포넌트 (`EquipmentCompareBarUI`) |
| `res://scripts/ui/equipment_detail_panel_ui.gd` | 신규 | 2페이지 공용 장비 상세 패널 (`EquipmentDetailPanelUI`, `810 × 490`, `TownUI`/`CampUI` 공용) |
| `res://scripts/ui/status_panel_ui.gd` | 수정 | Page 2 내부 구현을 `CombatAffinityPanelUI` (`CHARACTER_DUAL_HAND`) 호출로 교체, 우상단 `[Q/E] 탭 전환` 및 하단 중복 키 힌트 제거 |
| `res://scripts/core/asset_registry.gd` | 수정 | 선택적 엔티티 아이콘 로더 `load_entity_icon(category: String, entity_id: String)` 추가 (미존재 시 `null` 안전 폴백) |
| `res://scripts/town/town_ui.gd` | 수정 | 상단 중앙 네비게이션 바 동적 갱신 메서드 통합, 모든 서브 패널 하단 중복 키 힌트 제거, 장비 관리에 `EquipmentCompareBarUI` 및 `EquipmentDetailPanelUI` 연동 |
| `res://scripts/ui/camp_ui.gd` | 수정 | 상단 네비게이션 바(존재 시) 동적 갱신 일원화, 서브 패널 하단 중복 키 힌트 제거, 캠프 장비 관리에 `EquipmentCompareBarUI` 및 `EquipmentDetailPanelUI` 연동 |
| `res://scripts/data/party_inventory.gd` | 수정 | 장비 인스턴스 딕셔너리에서 `forged_mods.removed_restrictions` 선택 필드를 안전하게 보존/직렬화 (`from_dict` 구버전 호환) |
| `res://scripts/combat/status_system.gd` | 수정 | UI 표시용 상태이상 정렬 순서 단일 진실 공급원 상수(`DISPLAY_STATUS_IDS`) 노출 (이미 존재 시 재사용) |
| `res://data/localization/ui_strings.csv` | 수정 | 상단 네비게이션 컨텍스트별 힌트 키, `Before`/`After` 라벨, 장비 상세 2페이지 라벨, 인라인 `ALL (해제)` 및 요약 칩 키 추가 (`ko`/`en`) |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-18` 헤드리스 검증 스위트 추가 (`ItemDetailViewModel` 요약 칩/미감정/저주, `Before/After` 비교, 인라인 `removed_restrictions` 훅 및 구버전 세이브 호환, `CombatAffinityPanelUI` 단일 목록 동기화, 상단 네비게이션 키 매핑) |
| `res://docs/SPEC_18_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 작업 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-18` 완료 상태 및 최신 테스트/키 카운트 반영 |

---

## 3. 요구사항 1: 상단 키 네비게이션 UI 통일

### 3.1 적용 범위 및 동작 원칙
- **적용 대상**: 상단 바에 키 네비게이션 영역이 배치된 `TownUI` 전 서브 화면(메인 메뉴, 여관, 주점/파티 편성, 캐릭터 생성, 전직, BP 스탯 배분, 상태창, 스펠, 장비 관리, 장비 상세, 환경 설정) 및 `CampUI`의 상단 바(캠프 화면에 상단 바가 있는 경우 동일 계약 적용).
- **제외 대상**: `CombatUI` (전투 하단 단축키 스트립 유지), 필드 탐색(`EXPLORE`), `DialogUI`.
- **단일 표시 원칙**:
  1. 각 서브 패널 내부 하단에 개별 배치되어 있던 파란색/하단 키 힌트 라벨(예: `W/S: 부위 선택 | Enter/D: 장비 변경 | Space: 뒤로`, `Space: 상태창 복귀`, `W/S: 스탯 선택 | A/D: -1/+1 BP | Enter: 확정 | Space: 취소` 등) 및 `StatusPanelUI` 우상단의 `[Q/E] 탭 전환` 힌트 라벨을 **모두 제거**한다.
  2. 상단 바 중앙의 단일 네비게이션 라벨(`_top_nav_hint_label`)에 현재 활성 화면 및 포커스 상태에 맞는 키 힌트 문자열을 동적으로 갱신한다.
  3. 서브 패널 하단에서 제거된 힌트 영역(`~28–34px`)만큼 패널 내부 본문/비교 바의 하단 여백을 깔끔하게 정리하여 빈 띠가 남지 않도록 한다.

### 3.2 상태별 상단 네비게이션 바 매핑

| 활성 화면 / 상태 | 로컬라이제이션 키 (`ui_strings.csv`) | `ko` 표시 예시 | `en` 표시 예시 |
| :--- | :--- | :--- | :--- |
| 주점 메인 메뉴 | `UI_NAV_TOWN_MAIN` | `W/S: 메뉴 \| Enter: 확인 \| Space: 뒤로` (+ 디버그 빌드 한정 `\| P: 디버그 바`) | `W/S: Menu \| Enter: Confirm \| Space: Back` (+ debug only `\| P: Debug`) |
| 상태창 (`StatusPanelUI`) Page 1 | `UI_NAV_STATUS_P1` | `Q/E: 페이지 \| A/D: 파티원 \| Space: 뒤로` | `Q/E: Page \| A/D: Member \| Space: Back` |
| 상태창 (`StatusPanelUI`) Page 2 | `UI_NAV_STATUS_P2` | `Q/E: 페이지 \| A/D: 파티원 \| Tab: 종족 상세 \| Space: 뒤로` | `Q/E: Page \| A/D: Member \| Tab: Race Grid \| Space: Back` |
| 보유 주문 및 슬롯 (`SPELL`) | `UI_NAV_SPELL_VIEW` | `A/D: 파티원 \| Space: 뒤로` | `A/D: Member \| Space: Back` |
| BP 스탯 배분 (`BP_ALLOC`) | `UI_NAV_BP_ALLOC` | `W/S: 스탯 선택 \| A/D: -1/+1 BP \| Enter: 확정 \| Space: 취소` | `W/S: Stat \| A/D: -1/+1 BP \| Enter: Confirm \| Space: Cancel` |
| 장비 관리 — 부위 선택 | `UI_NAV_EQUIP_SLOT` | `W/S: 부위 선택 \| Enter/D: 장비 변경 \| I: 상세 정보 \| Space: 뒤로` | `W/S: Slot \| Enter/D: Change \| I: Details \| Space: Back` |
| 장비 관리 — 후보 선택 | `UI_NAV_EQUIP_CANDIDATE` | `W/S: 장비 선택 \| Enter: 장착 \| I: 상세 정보 \| Space/A: 부위 목록` | `W/S: Item \| Enter: Equip \| I: Details \| Space/A: Slots` |
| 장비 상세 — Page 1 (기본·조건) | `UI_NAV_EQUIP_DETAIL_P1` | `Q/E: 페이지 \| Tab: 조건 전체 보기 \| Space/I: 닫기` | `Q/E: Page \| Tab: Expand Cond \| Space/I: Close` |
| 장비 상세 — Page 2 (공방·상성) | `UI_NAV_EQUIP_DETAIL_P2` | `Q/E: 페이지 \| Tab: 종족 상세 \| Space/I: 닫기` | `Q/E: Page \| Tab: Race Grid \| Space/I: Close` |
| 기타 서브 메뉴 (설정/전직/파티 편성 등) | 기존 각 화면의 힌트 키를 `UI_NAV_*`로 통합 | 해당 화면 실제 조작키만 표시 | 해당 화면 실제 조작키만 표시 |

- **디버그 빌드 분기**: `P: 디버그 바` 문구는 `OS.is_debug_build()`가 `true`이고 주점 메인 상태일 때만 접미사로 결합한다. 릴리스 빌드에서는 절대 노출하지 않는다.
- **레이아웃 안정성**: 상단 네비게이션 라벨은 `clip_text = true`, `text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS`, 고정 폭을 유지하여 상태 전환 및 `ko`↔`en` 언어 전환 시 `0px` 레이아웃 시프트를 보장한다.
- **실시간 갱신 훅**: 상태 전이 함수(`_set_state()`, 페이지 전환 시그널 `page_changed`, 장비 포커스 전환, `LocalizationManager.locale_changed`)에서 공통 메서드 `_refresh_top_nav_hint()`를 호출하여 항상 현재 화면과 일치시킨다.

---

## 4. 요구사항 2: 장비 창 하단 `Before / After` 변경 비교 바 개편

### 4.1 디자인 및 구조 (`EquipmentCompareBarUI`)
기존의 단일 델타 텍스트(`변화 미리보기: AC 0 | 공격력 -1~-5 | 명중 -2 | 타수 0`)를 제거하고, 장비 관리 패널 하단(`panel_box_sub` 스타일, 높이 `68px`, 전체 폭 `770px` 내외)에 **2행 고정 그리드 비교 바**를 배치한다.

- **행 구성**:
  - **1행 (`Before`)**: 현재 포커스된 장비 슬롯에 장착 중인 아이템의 성능 스냅샷.
  - **2행 (`After`)**: 현재 후보 목록에서 커서가 올라가 있는 아이템(부위 선택 단계에서는 현재 장착 아이템과 동일 표시, `[장비 해제]` 포커스 시 `없음`)의 성능 스냅샷.
- **컬럼 배지 구성 (Flexoki Dark `UIPalette` 칩 스타일)**:
  - 행 라벨: `Before` / `After` (고정폭 `64px`, `#878580` secondary)
  - `[유형 / TYPE]`: `주무기`, `보조무기`, `양손`, `투구`, `갑옷`, `팔`, `발`, `장신구`, 또는 미장착/해제 시 `없음` (`Nothing`).
  - **무기 슬롯(`main_hand`, `sub_hand` 무기) 또는 무기 후보일 때**:
    - `[사거리 / RANGE]`: `S` / `M` / `L` (단거리/중거리/장거리, 방어구·방패는 `-`)
    - `[명중 / ACC]`: 부호 포함 정수 (예: `-2`, `+1`, `0`)
    - `[공격력 / DMG]`: `min ~ max` (예: `2 ~ 6`)
    - `[타수 / HIT]`: 공격 횟수 정수 (예: `1`)
  - **방어구·장신구 슬롯(`head`, `body`, `arms`, `feet`, `accessory_1`, `accessory_2`, 방패 등)일 때**:
    - `[AC]`: AC 보정치 (예: `-2`, `0` — 위저드리 규칙상 낮을수록 유리)
    - `[명중 / ACC]`: 명중 보정 (0이 아닐 때 강조, 0이면 `#575653`)
    - `[회복 / REC]`: 턴당 HP 회복량 (예: `0` 또는 `+2`)
  - **비어 있는 상태 (`없음` / `[장비 해제]`)**:
    - `After [유형] 없음` 만 출력하고 우측 수치 컬럼은 비워 시각적 노이즈를 제거한다.

### 4.2 수치 변화 색상 규칙 (`UIPalette`)
`After` 행의 각 수치는 `Before` 행의 대응 수치와 비교하여 아래 색상으로 렌더링한다.
- **성능 향상**: `#879A39` (green) — 공격력(평균/최대) 상승, 명중 상승, 타수 상승, AC 하락(수치 감소), 회복량 상승.
- **성능 저하**: `#D14D41` (red) — 공격력 하락, 명중 하락, 타수 하락, AC 상승(수치 증가), 회복량 하락.
- **변화 없음**: `#CECDC3` (text-primary), 단 `0` 또는 `-`는 `#575653` (text-muted).
- **양손 무기 특수 처리**: `sub_hand`가 `__OCCUPIED_BY_MAIN__` 상태인 경우, `Before`는 `[유형] 양손 점유`로 표시한다.

---

## 5. 요구사항 3: 2페이지 공용 장비 상세 화면 (`EquipmentDetailPanelUI`)

### 5.1 패널 배치, 계층 및 공용성
- **크기 및 위치**: `StatusPanelUI`와 완벽히 동일한 **`810 × 490`**, 좌표 **`(242, 66)`**.
- **시각 계층**: `UIStyleKit.apply_panel_box(..., alpha = 0.91)` 반투명 패널을 사용하여 우측 하단의 `StandingPortraitUI` (`380 × 520`)가 뒤로 자연스럽게 비치도록 유지한다. 하단 `PartyBarUI` (`188 × 124`)도 그대로 유지한다.
- **헤더 바 (공통, 높이 `44px`)**:
  - 좌측: 아이템명 (`#D0A215` gold, 미감정 시 미감정명 표시 + `[미감정]` `#8B7EC8` 배지, 저주 장비일 경우 `[저주]` `#D14D41` 배지, 연금 제약 해제가 1개 이상 활성화된 경우 `[제약해제]` `#3AA99F` 배지).
  - 우측: `StatusPanelUI`와 동일한 2페이지 탭 버튼 (`[1] 기본 · 장착 조건 · 성능` / `[2] 공방 대칭표 · 종족 특효` — 활성 탭 `#D0A215`, 비활성 `#878580`, 중복 `[Q/E] 탭 전환` 텍스트는 배치하지 않음).
- **재사용성**: `EquipmentDetailPanelUI.open_item(item_entry: Dictionary, item_def: Dictionary, db: DataDB)` 인터페이스로 `TownUI` 장비 관리, `CampUI` 장비 관리, 향후 상점/창고/연금 화면에서 그대로 재사용한다.

### 5.2 Page 1: 기본 정보 · 장착 조건 (시안 B: 하이브리드 요약 칩 + 인라인 제약 해제)
1. **미감정명 행 (`UNIDENTIFIED NAME`)**:
   - 라벨 칩 + 아이템의 `unidentified_name_key` 번역 텍스트 (예: `? 메이스` / `? Mace`).
   - 아직 감정되지 않은 아이템 인스턴스를 열람할 경우: 장착 조건 및 기본 성능 수치는 `?`로 마스킹하고 미감정명과 장착 부위 유형만 표시한다.
2. **장착 조건 블록 — 시안 B: 하이브리드 요약 칩 (동적 직업·종족 풀 완벽 대응)**:
   - 직업(`db.classes`), 종족(`db.races`), 성별(`db.genders`), 성향(`db.alignments`)을 **100% `DataDB`에서 동적 순회**하며 하드코딩을 금지한다.
   - **표시 규칙 (고정 높이 3행 유지)**:
     - **1행 (`직업`) / 2행 (`종족`) / 3행 (`성별` + `성향` 2분할)**.
     - **전체 가능 압축**: 제한 조건 배열이 비어 있거나 전체 항목이 장착 가능할 경우, 개별 칩을 나열하지 않고 단일 녹색 배지(`[전 직업 (N)]` / `[전 종족 (N)]` / `[전 성별]` / `[전 성향]`, `#879A39`)로 압축한다.
     - **부분 가능 (하이브리드 칩)**: 장착 가능한 항목만 `[선택 아이콘(14×14) + 로컬라이즈 이름]` 칩(`#CECDC3`)으로 출력한다. 아이콘은 `AssetRegistry.load_entity_icon(category, id)`로 로드하며, 에셋이 없으면 아이콘 노드만 숨기고 깔끔한 텍스트 칩으로 자동 폴백한다.
     - **1줄 초과 시 스마트 압축**: 장착 가능 항목이 최대 표시 개수(`MAX_INLINE_CHIPS = 5`)를 초과하면 앞 5개 칩 뒤에 골드 배지(`[+N 더보기 (Tab)]`, `#D0A215`)를 배치해 세로 높이가 절대 늘어나지 않게 고정한다.
     - **`Tab` 전체 매트릭스 펼치기**: Page 1에서 `Tab` 키를 누르면 하단 기본 성능 그리드 영역에 **전체 직업·종족 On/Off 매트릭스 드로어**(가능 `#CECDC3`, 불가 `#575653`, 해제 `#3AA99F`)를 토글 표시하여 모든 항목의 장착 가능 여부를 한눈에 확인할 수 있다.
3. **연금 제약 해제 (`forged_mods.removed_restrictions`) 인라인 직접 갱신**:
   - 별도의 제약 해제 표를 두지 않고, `forged_mods.removed_restrictions`에 `true`로 설정된 제약은 **Page 1의 해당 항목 자체를 청록색(`#3AA99F`)으로 직접 덮어써** 즉각적으로 인식되게 한다.
   - 인라인 매핑 규칙:
     - `class` 해제 → 직업 칸을 `ALL (해제)` (`#3AA99F`)로 직접 변경
     - `race` 해제 → 종족 칸을 `ALL (해제)` (`#3AA99F`)로 직접 변경
     - `gender` 해제 → 성별 칸을 `ALL (해제)` (`#3AA99F`)로 직접 변경
     - `alignment` 해제 → 성향 칸을 `ALL (해제)` (`#3AA99F`)로 직접 변경
     - `main` 또는 `sub` 해제 → `유형 (TYPE)` 칸을 `주·보조 (해제)` (`#3AA99F`)로 직접 갱신
     - `range` 해제 → `사거리 (RANGE)` 칸을 `L (해제)` (`#3AA99F`)로 직접 갱신
4. **기본 성능 2열 그리드**:
   - 좌열 / 우열 대칭 배치:
     - `유형 (TYPE)` | `사거리 (RANGE)`
     - `명중 보정 (HIT ACCURACY)` | `공격 횟수 (ATTACK RATE)`
     - `공격력 (DAMAGE)` (`min ~ max`) | `AC 저하 무효 (LOWERED AC)` (`ON` `#3AA99F` / `OFF` `#575653`)
     - `AC 보정 (AC ADJUSTMENT)` | `턴당 HP 회복 (TURN RECOVERY)` (`0`)
     - `상태 회복률 (STATUS RECOVERY)` (`0.0%`) | (여백 또는 저주/양손 상태 배지)
   - 아이템에 `use_spell_id` 또는 `granted_skill_ids`가 정의되어 있을 경우, 하단 1줄 보조 스트립(`사용 효과 / 부여 스킬`, `#8B7EC8`)에 간결하게 표기한다.

### 5.3 Page 2: 공방 대칭표 · 종족 특효 — `CombatAffinityPanelUI` 100% 공용 재사용
- **아키텍처 핵심**: `StatusPanelUI` Page 2에 구현된 4개 섹션 전체를 단일 공용 컴포넌트 **`CombatAffinityPanelUI`** (`res://scripts/ui/combat_affinity_panel_ui.gd`)로 추출하여 캐릭터 상태창과 장비 상세창이 100% 동일한 코드·레이아웃·데이터 정의를 공유한다.
- **내부 4개 섹션 (기존 `StatusPanelUI` Page 2와 동일 배치)**:
  1. **좌상단 — 5대 속성 공방 대칭 (`화염`, `수속`, `뇌속`, `신성`, `암흑`)**: `공격 ATK %` ↔ `방어 DEF %` (`0%`는 `#575653`, 양수 공격 `#DA702C`, 양수 방어 `#3AA99F`, 음수 `#D14D41`).
  2. **좌중단 — 스펠 학파 내성**: `db.spell_schools` 기반 2×2 그리드 (`0%`는 `#575653`, 양수 `#4385BE`/`#3AA99F`, 음수 `#D14D41`).
  3. **우측 — 9대 상태이상 공방 대칭**: `StatusSystem.DISPLAY_STATUS_IDS` 단일 진실 공급원 기반 동적 행 생성.
     - `StatusDisplayMode.CHARACTER_DUAL_HAND` (`StatusPanelUI`): `상태이상 | 부여(주/보) | 저항`
     - `StatusDisplayMode.ITEM_SINGLE` (`EquipmentDetailPanelUI`): `상태이상 | 부여 | 저항`
     - 추후 `StatusSystem.DISPLAY_STATUS_IDS`에서 항목이 추가되거나 제거되면 캐릭터 상태창과 장비 상세창이 동시에 자동 갱신된다.
  4. **하단 — 종족 공격 배율 (전체 16종족)**: 기본 요약 필 ↔ `Tab` 토글 8×2 가로 그리드 (`×1.0`은 `#575653`, `> ×1.0`은 `#D0A215`, `< ×1.0`은 `#D14D41`).
- **미감정 아이템 처리**: `is_identified == false`일 때 `CombatAffinityPanelUI.set_masked(true)`를 호출해 모든 속성·학파·상태이상·종족 수치를 `?` (`#575653`)로 안전하게 마스킹한다.

---

## 6. 데이터 스키마 및 뷰모델 계약 (`ItemDetailViewModel`)

### 6.1 `items.json` 및 `PartyInventory` 선택 필드 폴백 규칙
기존 `res://data/master/items.json` 스키마를 깨뜨리지 않도록, 모든 확장 필드는 **선택(Optional)**으로 읽고 미정의 시 아래 안전한 기본값으로 폴백한다.

| 필드명 | 위치 | 타입 | 기본값 | 용도 |
| :--- | :--- | :--- | :--- | :--- |
| `lowered_ac_ability` | `items.json` | `bool` | `false` | AC 저하 무효/능력 ON/OFF |
| `status_recovery_rate` | `items.json` | `float` | `0.0` | 상태이상 자연회복률 보정 (%) |
| `turn_recovery` | `items.json` | `int` | `0` | 턴당 HP 회복량 |
| `spell_resist` | `items.json` | `Dictionary` | `{}` | 주문 계통별 저항 `%` (`school_id -> float`) |
| `element_atk` / `element_def` | `items.json` | `Dictionary` | `{}` | 5대 속성 공격/방어 `%` |
| `race_multipliers` | `items.json` | `Dictionary` | `{}` | 16종족 배율 (`race_id -> float`, 기본 `1.0`) |
| `status_inflict` / `status_resist` | `items.json` | `Dictionary` | `{}` | 9대 상태이상 부여/저항 `%` (`status_id -> float`) |
| `forged_mods.removed_restrictions` | `PartyInventory` 인스턴스 | `Dictionary` | `{}` | 연금 제약 제거 플래그 (`class`, `main`, `range`, `sub`, `alignment`, `gender`, `race` -> `bool`) |

### 6.2 `ItemDetailViewModel` (`RefCounted`) 주요 API
- `static func build_compare_snapshot(slot_id: String, before_item: Dictionary, after_item: Dictionary, db: DataDB) -> Dictionary`:
  - `before` / `after` 각각의 `is_empty`, `is_two_handed_occupied`, `type_key`, `range`, `accuracy`, `damage_min`, `damage_max`, `attack_rate`, `ac`, `turn_recovery` 및 각 지표의 비교 판정(`"better"`, `"worse"`, `"same"`)을 반환한다.
- `static func build_detail_model(item_entry: Dictionary, db: DataDB) -> Dictionary`:
  - `is_identified: bool`, `is_cursed: bool`, `has_removed_restrictions: bool`, `display_name_key`, `unidentified_name_key`
  - `page1_basic`:
    - `conditions`: `classes` / `races` / `genders` / `alignments` 각각의 `{ mode: "all" | "unlocked_all" | "subset", total_count: int, allowed_ids: Array[String], overflow_count: int, all_entries: Array[Dictionary] }`
    - `stats`: `type_key`, `type_unlocked: bool`, `range_text`, `range_unlocked: bool`, `accuracy`, `damage_min`, `damage_max`, `attack_rate`, `ac`, `lowered_ac_ability`, `status_recovery_rate`, `turn_recovery`, `use_spell_id`, `granted_skill_ids`
  - `page2_affinity` (`CombatAffinityPanelUI` 표준 입력 포맷 — `StatusViewModel` Page 2 출력과 100% 동일 스키마):
    - `elements`: 5대 속성 `{ id, atk, def }` 배열
    - `spell_resists`: `db.spell_schools` 순서 `{ id, value }` 배열
    - `status_rows`: `StatusSystem.DISPLAY_STATUS_IDS` 순서 `{ id, values: [inflict, resist] }` 배열
    - `race_multipliers`: 16종족 `{ id, mult }` 배열

---

## 7. 입력 제어, 가드 및 엣지 케이스

1. **장비 상세 열기/닫기**:
   - 장비 관리 화면의 **부위 선택** 상태(해당 부위에 장비가 장착되어 있을 때) 또는 **후보 선택** 상태(커서가 `[장비 해제]`가 아닌 실제 장비 위에 있을 때)에서 `I` 키를 누르면 `EquipmentDetailPanelUI`가 열린다.
   - 비어 있는 슬롯이나 `[장비 해제]`, `(양손 점유)` 항목에서 `I` 키를 누르면 무시하며 크래시하지 않는다.
   - 상세 화면이 열린 동안은 `W/S`, `Enter`, `A/D` 등 하위 장비 관리 입력을 모두 차단한다.
   - `Q`/`E`: Page 1 ↔ Page 2 전환 (전환 시 Page 1의 조건 확장 드로어는 닫히고 상단 네비게이션 바가 즉시 갱신됨).
   - `Tab`:
     - Page 1에서는 전체 직업·종족 조건 매트릭스 드로어 토글.
     - Page 2에서는 `CombatAffinityPanelUI`의 16종족 요약 필 ↔ 8×2 그리드 토글.
   - `Space` 또는 `I`: 상세 화면 닫기, 직전 장비 관리 포커스 위치 그대로 복귀, 상단 네비게이션 바 복구.
2. **공통 가드**:
   - `GameState.is_transitioning == true` 또는 `ModalPopup` 활성 시 모든 입력 차단.
   - `Space`는 `ui_accept`와 분리 유지하여 절대 확인/장착으로 동작하지 않는다.
3. **세이브 하위 호환**:
   - 기존 `user://save.json`의 `party_inventory` 아이템에 `forged_mods` 키가 없어도 `SaveManager.from_dict()` 및 `ItemDetailViewModel`이 오류 없이 기본값(`{}`)으로 로드해야 한다.
4. **로컬라이제이션 실시간 전환**:
   - 장비 상세 화면 또는 장비 관리 화면이 열린 상태에서 언어를 전환하더라도(`LocalizationManager.locale_changed`), 상단 네비게이션 바·비교 바·2페이지 상세 패널의 모든 라벨이 즉시 재번역되고 `0px` 레이아웃 시프트를 유지한다.

---

## 8. 인수 기준 및 검증 절차 (Acceptance Criteria)

### 8.1 기능 및 UI 인수 기준
1. `TownUI` (및 상단 바가 있는 `CampUI`)의 모든 서브 화면에서 패널 하단 중복 키 힌트와 `StatusPanelUI` 우상단 `[Q/E] 탭 전환` 힌트가 완전히 제거되고, 상단 바 중앙 영역만 현재 화면 상태에 맞게 동적 갱신된다. (`CombatUI`·필드 탐색은 미변경.)
2. 장비 관리 하단이 `Before / After` 2행 비교 바로 표시되며, `[장비 해제]` 선택 시 `After [유형] 없음`으로 깔끔히 표시되고 수치 증감이 Flexoki Dark 시맨틱 색상(`#879A39` / `#D14D41` / `#CECDC3` / `#575653`)으로 구분된다.
3. 장비 상세 화면(`EquipmentDetailPanelUI`)이 `810 × 490`, `(242, 66)`, `alpha = 0.91`로 `StandingPortraitUI` 및 `PartyBarUI` 위에 정합 배치되며, Page 1(하이브리드 요약 칩 + `Tab` 전체 조건 매트릭스 + 인라인 연금 제약 해제 + 기본 성능)과 Page 2(`CombatAffinityPanelUI` 공용 공방 대칭표·종족 특효) 2페이지가 `Q`/`E`로 전환된다.
4. `StatusPanelUI` Page 2와 `EquipmentDetailPanelUI` Page 2가 동일한 `CombatAffinityPanelUI` 코드 및 `StatusSystem.DISPLAY_STATUS_IDS`를 공유하여, 항목이 추가/제거되었을 때 양쪽 화면에 동일하게 반영된다.
5. `forged_mods.removed_restrictions`에 `race`/`gender`/`alignment`/`class`/`main`/`sub`/`range`가 활성화되면 Page 1의 해당 필드가 청록색(`#3AA99F`) `ALL (해제)` / `주·보조 (해제)` / `L (해제)`로 직접 갱신되며, 직업·종족 수가 동적으로 증감해도 Page 1 세로 높이가 고정 유지된다.

### 8.2 자동화 검증 명령 (필수 통과)
1. **헤드리스 단위/통합 테스트**:
   ```bash
   godot --headless --path . --script res://scripts/tests/test_runner.gd
   ```
   - 기존 **971 / 971** 어서션 전부 통과 + `SPEC-18` 신규 스위트(최소 5개 스위트: `ItemDetailViewModel` 하이브리드 요약 칩/초과 압축/미감정/저주, `Before/After` 비교 판정 및 해제/양손 점유, 인라인 `removed_restrictions` 훅 및 구버전 세이브 호환, `CombatAffinityPanelUI` 단일 스키마·상태이상 목록 동기화, 상단 네비게이션 키 매핑) **0 failed, 0 script errors**.
2. **로컬라이제이션 무결성 검증**:
   ```bash
   python tools/validate_localization.py
   ```
   - 신규 `UI_NAV_*`, `UI_EQUIP_*` 키 모두 `ko`/`en` 누락 없이 통과, `NAME_*` 금지 접두사 0건.

### 8.3 구현 완료 후 문서화 의무 (Antigravity Mandatory Wrap-Up)
구현 및 모든 검증 통과 후 반드시 아래 두 문서를 작성·갱신한다.
1. `res://docs/SPEC_18_LOG.md` 생성: 변경 파일 요약, 구현 세부 사항, 헤드리스 테스트 최종 결과(스위트/어서션 수), 로컬라이제이션 키 총수, 수동 확인 체크리스트 기록.
2. `res://docs/PROJECT_CONTEXT.md` 갱신: `SPEC-18` 완료 마일스톤, 신규 파일(`item_detail_view_model.gd`, `combat_affinity_panel_ui.gd`, `equipment_compare_bar_ui.gd`, `equipment_detail_panel_ui.gd`), 최신 테스트·로컬라이제이션 기준선 반영.