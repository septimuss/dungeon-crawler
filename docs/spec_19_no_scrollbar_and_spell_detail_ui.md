# SPEC-19: 전역 UI 스크롤바 금지·장비 매트릭스 정리, 캠프 상태/스펠 분리 및 공용 스펠 상세/사용 화면

## 1. 개요, 전제 조건 및 비목표 (Scope & Non-Goals)

### 1.1 목적
1. **전역 UI 스크롤바 금지 및 SPEC-18 후속 정리**: 키보드 중심 던전 크롤러 UX 일관성을 위해 모든 게임 UI 패널에서 `ScrollContainer` 및 시각적 스크롤바를 전면 금지하고, `EquipmentDetailPanelUI`의 `전체 장착 조건 매트릭스` 타이틀 바와 스크롤바를 제거해 단일 고정 프레임 안에 깔끔히 수납한다.
2. **공용 스펠 상세·사용 화면(`SpellDetailPanelUI`) 구축**: 기존의 단순 텍스트 나열형 스펠 보기 화면을 개편하여, `TownUI`(거점)와 `CampUI`(캠프)가 100% 공유하는 인터랙티브 스펠 화면을 구현한다. `MAX 4` 주문 계통 기준의 심플한 티어 잔여 횟수 매트릭스(`4 / 2 / 0 / 0 / 0 / 0 / 0`), 티어별 `MAX 4` 주문 목록, 별도 상세 설명 패널, 그리고 거점/캠프별 발동 가능 데이터(`usable_in_town`, `usable_in_camp`)에 따른 회복 주문 직접 시전까지 한 번에 완성한다.
3. **캠프(`CampUI`) `상태/스펠` 커맨드 분리 및 거점과 공용 컴포넌트 통일**: 캠프 좌측 메뉴의 통합 커맨드(`상태/스펠`)를 `상태`와 `스펠` 두 개의 독립 커맨드로 분리하고, 각각 거점(`TownUI`)과 100% 동일한 공용 컴포넌트(`StatusPanelUI`, `SpellDetailPanelUI`)로 동작하게 일원화한다.

### 1.2 전제 조건 (Baseline: SPEC-18 완료 상태)
- 엔진 및 해상도: Godot 4.7.2 / GDScript (정적 타이핑), `1280 × 720` 고정 뷰포트.
- 공통 UI 표준: `UIPalette` (Flexoki Dark 15토큰), `UIStyleKit` (`panel_box`, `panel_box_sub`, `alpha = 0.91`), `PartyBarUI` (`188 × 124`), `StandingPortraitUI` (`380 × 520`), `StatusPanelUI` & `EquipmentDetailPanelUI` (`810 × 490`, `(242, 66)`), 상단 중앙 단일 네비게이션 바(`_refresh_top_nav_hint()`).
- 검증 기준선 (`SPEC_18_LOG.md` 기준): `test_runner.gd` **1019 / 1019** (72 suites), `validate_localization.py` **640 keys** (7 CSV, 1 dialog, 12 master JSON, 0 에러).

### 1.3 명시적 비목표 (Non-Goals — Antigravity 임의 확장 금지)
- **주문 설명 변수명 토큰 치환 엔진 구현 금지**: 향후 `{power}`, `{status}` 등 변수명 토큰 치환을 붙일 수 있도록 `SpellDetailViewModel.format_spell_description()` 단일 진입점 훅만 마련하며, 현재 단계에서는 CSV 테이블의 전체 설명 문자열을 그대로 읽어 출력한다.
- **던전 워프/텔레포트 실제 맵 이동 로직 구현 금지**: 본 스펙에서는 `usable_in_camp: true`, `usable_in_town: false` 같은 컨텍스트 분기 데이터와 UI 활성/비활성 판정 및 회복/치유 계열 주문 시전까지 구현한다. (워프 주문 자체가 아직 `spells.json`에 없거나 이동 시스템이 미구현이라면 비전투 효과 분기 훅만 안전하게 유지한다.)
- **신규 Autoload 및 프로시저럴 `_draw()` 프레임 추가 금지**: `LocalizationManager` 단독 Autoload 정책 및 `UIStyleKit` 기반 `Control` 구성 원칙을 유지한다.
- **전투(`CombatUI`) 스펠 선택 UX 변경 금지**: 본 스펙의 `SpellDetailPanelUI`는 `TownUI` 및 `CampUI` 전용 공용 화면이다.

---

## 2. 파일 변경 목록 (File Change Table)

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://scripts/systems/spell_detail_view_model.gd` | 신규 | 순수 `RefCounted` 스펠 상세·티어 매트릭스·컨텍스트별 시전 가능 판정 및 설명 포맷 훅 뷰모델 (`SpellDetailViewModel`) |
| `res://scripts/ui/spell_detail_panel_ui.gd` | 신규 | `TownUI`·`CampUI` 100% 공용 스펠 상세/사용 패널 (`SpellDetailPanelUI`, `810 × 490`, `(242, 66)`, `alpha = 0.91`, 스크롤바 0개) |
| `res://scripts/ui/equipment_detail_panel_ui.gd` | 수정 | `전체 장착 조건 매트릭스` 상단 타이틀 바 제거 및 `ScrollContainer` 완전 제거 (`VBoxContainer` + `성별`/`성향` 1행 2분할로 고정 높이 내 수납) |
| `res://scripts/systems/spell_system.gd` | 수정 | 컨텍스트(`TOWN` / `CAMP`) 기반 사용 가능 판정 `can_cast_in_context()` 및 비전투 회복 주문 시전 `cast_out_of_combat()` 추가/보강 |
| `res://data/master/spells.json` | 수정 | 각 주문에 `usable_in_camp: bool`, `usable_in_town: bool` 필드 명시 (누락 시 `SpellSystem` 안전 폴백 유지) |
| `res://scripts/core/data_db.gd` | 수정 | `spells.json` 검증 시 선택 필드 `usable_in_camp` / `usable_in_town` Boolean 타입 검증 추가 |
| `res://scripts/town/town_ui.gd` | 수정 | 기존 읽기 전용 스펠 보기 패널을 공용 `SpellDetailPanelUI` (`Context.TOWN`)로 교체, 회복 주문 대상 선택 시 하단 `PartyBarUI` 연동, 상단 네비게이션 바 3단계(`TIER`/`LIST`/`TARGET`) 갱신, 잔여 `ScrollContainer` 전수 제거 |
| `res://scripts/ui/camp_ui.gd` | 수정 | 좌측 메뉴의 `상태/스펠` 통합 커맨드를 `상태`와 `스펠`로 각각 분리하고 거점과 100% 동일한 `StatusPanelUI` / `SpellDetailPanelUI` (`Context.CAMP`) 연결, 상단 네비게이션 바 동기화, 잔여 `ScrollContainer` 전수 제거 |
| `res://scripts/ui/status_panel_ui.gd` | 수정 | 잔여 `ScrollContainer` 유무 점검 및 제거 (전역 무스크롤바 정책 준수) |
| `res://data/localization/ui_strings.csv` | 수정 | `UI_NAV_SPELL_TIER`, `UI_NAV_SPELL_LIST`, `UI_NAV_SPELL_TARGET`, 컨텍스트 태그(`거점·캠프`, `캠프 전용`, `전투 전용`), 시전 결과 메시지 키 및 캠프 분리 메뉴 라벨(`상태`/`스펠`, 기존 키 재사용 가능 시 재사용) 추가 (`ko`/`en`) |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-19` 헤드리스 테스트 스위트 추가 (`SpellDetailViewModel` MAX 4 계통/MAX 4 주문/단순 숫자 포맷, `TOWN` vs `CAMP` 활성·비활성 분기, 비전투 회복 주문 시전 및 슬롯 소모, `CampUI` `상태`/`스펠` 커맨드 분리 및 공용 컴포넌트 바인딩, 전역 UI `ScrollContainer` 미사용 검증) |
| `res://docs/SPEC_19_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 작업 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-19` 완료 마일스톤, 전역 무스크롤바 정책, 캠프 `상태`/`스펠` 분리, `SpellDetailPanelUI` 및 최신 테스트/키 기준선 반영 |

---

## 3. 요구사항 1: 전역 UI 스크롤바 금지 및 SPEC-18 매트릭스 수정

### 3.1 전역 UI 무스크롤바 정책 (Mandatory UI Rule)
- **적용 범위**: `TownUI`, `CampUI`, `StatusPanelUI`, `EquipmentDetailPanelUI`, `SpellDetailPanelUI`, `PartyManageUI` 등 모든 메뉴·상세·관리 UI. (단, 50줄 탐색 텍스트 기록용 `MessageLogUI`만 예외.)
- **금지 사항**:
  - UI 패널 내부에 `ScrollContainer`, `VScrollBar`, `HScrollBar` 노드를 생성하거나 배치하지 않는다.
  - 항목 수가 화면 고정 슬롯을 초과할 가능성이 있는 목록은 스크롤바 대신 **고정 슬롯 윈도우(커서 이동에 따른 슬라이딩 표시)** 또는 **페이지 전환**으로 처리한다.
- **전수 점검**: 기존 `TownUI`, `CampUI`, `StatusPanelUI`, `EquipmentDetailPanelUI`에서 `ScrollContainer` 사용 지점을 모두 검색해 일반 `VBoxContainer` / 고정 그리드 / 고정 윈도우로 교체한다.

### 3.2 `EquipmentDetailPanelUI` 장착 조건 매트릭스 수정
- `EquipmentDetailPanelUI` Page 1에서 `Tab`으로 여는 `전체 장착 조건 매트릭스` 영역을 아래와 같이 정리한다:
  1. 상단의 `전체 장착 조건 매트릭스` **타이틀 바 라벨 행을 완전히 삭제**한다 (상단 버튼이 `[Tab] 성능 보기`로 이미 상태를 표시하므로 중복 제거 + 세로 약 26px 확보).
  2. 내부 `ScrollContainer`를 제거하고 일반 `VBoxContainer` (`clip_contents = true`)로 교체한다.
  3. 확보된 공간 안에서 `직업`, `종족`, 그리고 `성별 | 성향`(1행 좌우 2분할)을 스크롤바 없이 여유롭게 한 화면에 모두 표시한다.

---

## 4. 요구사항 2: 공용 스펠 상세·사용 화면 (`SpellDetailPanelUI`) 및 캠프 메뉴 분리

### 4.1 전체 레이아웃 (`810 × 490`, `(242, 66)`, `alpha = 0.91`, 스크롤바 0개)
`StatusPanelUI`, `EquipmentDetailPanelUI`와 동일한 위치·크기·반투명 프레임으로 `StandingPortraitUI` 및 하단 `PartyBarUI` 위에 정합 배치된다.

| 영역 | 고정 높이 | 구성 및 표시 규칙 |
| :--- | :---: | :--- |
| **헤더 바** | `44px` | 좌측: `{캐릭터명} — 스펠` (`#D0A215`), 우측: 현재 컨텍스트 배지 (`거점` / `캠프`, `#878580`) |
| **상단: `spell-tier-stocks`** | `172px` | **MAX 4 계통 고정 크기** (`4행 × 38px`, `panel_box_sub`). 등록된 계통이 4개 미만이어도 패널 높이는 4행 기준으로 고정 유지 |
| **하단 좌측: `spell-tier-list`** | `238px` (`폭 300px`) | 선택된 `(계통, 티어)`의 습득 주문 목록 (**MAX 4슬롯 고정**, `4행 × 50px`, `panel_box_sub`). 순수 주문명만 표시 |
| **하단 우측: `주문 상세 설명`** | `238px` (`폭 466px`) | `spell-tier-list`와 명확히 분리된 별도 `panel_box_sub` 패널. 포커스된 주문의 이름, 발동 컨텍스트 태그, 전체 설명 본문 표시 |

### 4.2 상단 `spell-tier-stocks` 표시 및 포커스 규칙
- **계통 수 대응**: `DataDB.spell_schools`에서 동적으로 읽어오되 레이아웃은 **최대 4계통(`MAX_SPELL_SCHOOLS = 4`)**을 기준으로 고정 크기를 확보한다.
- **불필요 텍스트 전면 삭제**:
  - `1~7단계 슬롯`, `[T1]`, `T1:3/3` 같은 단계 라벨 및 `현재/최대` 분수 표기를 **모두 제거**한다.
- **심플 숫자 포맷 (`spell-tier-stocks.jpg` 준수)**:
  - 좌측: 계통 배지 (`마도`, `신성`, `연금`, `소환` 등 `140px` 고정폭, `clip_text = true`).
  - 우측: 1~7티어의 **현재 남아있는 발동 횟수 숫자만** `/` 구분자로 배치한다.
    - 예: `4 / 2 / 0 / 0 / 0 / 0 / 0`
- **색상 및 포커스 하이라이트 (`UIPalette`)**:
  - 잔여 횟수 `> 0`: `#CECDC3` (또는 `#4385BE` arcane blue), 잔여 횟수 `== 0`: `#575653` (muted).
  - 현재 포커스된 `(계통, 티어)` 숫자 셀: 골드 테두리(`#D0A215`) + 반투명 골드 배경(`#3A2D04`) 프레임으로 강조 (`spell-tier-stocks.jpg`의 `4` 포커스 박스 스타일).

### 4.3 하단 좌측 `spell-tier-list` 표시 규칙
- **MAX 4개 고정 표시**: 한 티어당 최대 **4개(`MAX_SPELLS_PER_TIER = 4`)** 주문을 고정 슬롯으로 세로 나열한다 (스크롤바 없음).
- **순수 주문명만 표시**: `[T1]` 같은 티어 접두사를 붙이지 않고 `LocalizationManager.t(spell.name_key)`만 출력한다 (`spell-tier-list.png` 준수).
- **활성화 vs 비활성화 시각 구분**:
  - **발동 가능한 주문**: 밝은 텍스트 (`#CECDC3`, 커서 포커스 시 `#D0A215` 골드 + `▶` 및 골드 리본 하이라이트 — 레퍼런스의 `Feiria`).
  - **발동 불가능한 주문**: 어두운 음영 (`#575653` muted, 커서 포커스 시에도 텍스트는 `#878580`으로 낮추고 테두리/커서만 표시 — 레퍼런스의 `Harias`/`Tashif`/`Erod`).
  - **중요**: 비활성화 주문이라도 `SPELL_SELECT` 단계에서 **포커스 이동은 허용**하여 상세 설명 패널에서 주문 효과를 확인할 수 있어야 한다. (`Enter` 입력 시에만 시전을 차단한다.)

### 4.4 하단 우측 `주문 상세 설명` 별도 패널
- `spell-tier-list`와 물리적·시각적으로 분리된 별도 `panel_box_sub` 컨테이너로 배치한다.
- 표시 항목:
  1. 상단 바: 포커스된 주문명 (`#D0A215` 또는 비활성 시 `#878580`) + 우측 사용 컨텍스트 태그 (`거점·캠프` `#879A39` / `캠프 전용` `#3AA99F` / `전투 전용` `#575653`).
  2. 본문: `SpellDetailViewModel.format_spell_description(spell_def, caster)`가 반환한 설명 문자열 (`autowrap_mode = TextServer.AUTOWRAP_WORD_SMART`, `clip_contents = true`, 스크롤바 없음).
  3. **향후 토큰 치환 대비 훅**: 현재는 `LocalizationManager.t(spell_def.desc_key)`를 그대로 반환하되, 향후 `{power}`, `{status}`, `{hits}` 등의 변수명 토큰 치환을 이 함수 한 곳에만 추가하면 전체 UI에 자동 적용되도록 단일 진입점을 유지한다.
- 선택된 티어에 습득한 주문이 0개일 때는 빈 상태 안내 문구(`UI_SPELL_TIER_EMPTY`: `습득한 주문이 없습니다.`)를 `#575653`으로 표시한다.

### 4.5 캠프(`CampUI`) `상태/스펠` 커맨드 분리 및 거점 공용 컴포넌트 통합
- 기존 `CampUI` 좌측 메뉴의 통합 커맨드(`상태/스펠`)를 아래 두 개의 독립 커맨드로 분리한다:
  1. **`상태`**: `TownUI`와 100% 동일한 공용 `StatusPanelUI` (`810 × 490`, `(242, 66)`, `alpha = 0.91`)를 열어 2페이지 상태창(`Q/E` 페이지 전환, `A/D` 파티원 전환, `Tab` Page 2 종족 그리드, `Space` 복귀)으로 동작한다.
  2. **`스펠`**: `TownUI`와 100% 동일한 공용 `SpellDetailPanelUI` (`Context.CAMP`)를 열어 3단계 포커스(`TIER_SELECT` → `SPELL_SELECT` → `TARGET_SELECT`) 및 회복·캠프 전용 주문 사용으로 동작한다.
- 기존의 캠프 전용 상태/스펠 혼합 UI 코드가 남아 있다면 완전히 제거하고, `StatusPanelUI`와 `SpellDetailPanelUI` 두 공용 컴포넌트만 호출하도록 단순화한다.
- 캠프 좌측 메뉴의 나머지 기존 커맨드(자동 회복, 인벤토리/장비, 설정, 닫기 등)는 기존 기능과 순서를 유지하며, `MenuStyleHelper` 스타일 및 상단 중앙 네비게이션 바(`_refresh_top_nav_hint()`)가 분리된 두 커맨드 모두에 정상 연동되어야 한다.

---

## 5. 데이터 스키마: 거점(`TOWN`) vs 캠프(`CAMP`) 발동 구분 및 회복 주문 시전

### 5.1 `spells.json` 확장 필드
`res://data/master/spells.json`의 각 주문 객체에 아래 2개 필드를 추가한다.

| 필드명 | 타입 | 기본 폴백 규칙 (필드 미기재 시) | 예시 |
| :--- | :---: | :--- | :--- |
| `usable_in_camp` | `bool` | `effect_type`이 회복·상태이상 해제·부활·탐색 지원이면 `true`, 전투 전용이면 `false` | 힐 `true`, 워프 `true`, 화염탄 `false` |
| `usable_in_town` | `bool` | `effect_type`이 HP 회복·상태이상 해제·부활 등 거점 허용 치유형이면 `true`, 워프·전투 전용이면 `false` | 힐 `true`, 워프 `false`, 화염탄 `false` |

### 5.2 발동 가능 판정 (`SpellSystem.can_cast_in_context`)
`SpellSystem.can_cast_in_context(caster: CharacterData, spell_def: Dictionary, context: String) -> bool` (`context`는 `"town"` 또는 `"camp"`):
1. `caster != null` 및 `caster.is_alive()` (`ALIVE` 상태).
2. `context == "town"`이면 `usable_in_town == true`, `context == "camp"`이면 `usable_in_camp == true`.
3. `caster`가 해당 `spell_id`를 습득(`learned_spells` 포함)하고 있음.
4. `caster`의 `(school_id, tier)` 현재 잔여 슬롯 횟수 `>= 1`.
5. 네 조건이 모두 참일 때만 `true` (활성화), 하나라도 거짓이면 `false` (비활성화).

### 5.3 비전투 회복 주문 시전 (`SpellSystem.cast_out_of_combat`)
- 대상 타입 분기:
  - **단일 아군 대상 (`ally_single` / `ally_dead`)**: `TARGET_SELECT` 단계로 진입해 하단 `PartyBarUI`에서 파티원 1명을 선택 후 시전.
  - **아군 전체 대상 (`ally_all`)**: 대상 선택 없이 즉시 시전(또는 전체 대상 확정 후 시전).
- 시전 처리:
  1. `SpellSystem`을 통해 해당 `(school_id, tier)` 슬롯 `1` 소모 (`forgets_on_use` 주문이면 기존 규칙 준수).
  2. 회복량 계산 및 대상 `CharacterData.hp` 갱신 (최대 HP 초과 금지, 상태이상 해제/부활 효과 포함 시 함께 적용).
  3. `AudioManager`를 통해 해당 주문의 `cast_sfx_id` / `hit_sfx_id` (또는 기본 힐 SFX) 재생.
  4. `spell-tier-stocks` 잔여 횟수, `spell-tier-list` 활성/비활성 상태(잔여 횟수가 `0`이 되면 즉시 비활성화), 하단 `PartyBarUI` HP 수치/바를 즉시 갱신.

---

## 6. 조작 체계, 상단 네비게이션 바 연동 및 가드

### 6.1 3단계 포커스 상태 머신 (`SpellDetailPanelUI`)

| 상태 | 이동 키 | `Enter` | `Space` | `Q / E` |
| :--- | :--- | :--- | :--- | :--- |
| **`TIER_SELECT`** | `W/S`: 계통 상하 순환<br>`A/D`: 1~7티어 좌우 순환 | 해당 티어에 습득 주문이 `>= 1`이면 `SPELL_SELECT`로 이동 | 스펠 화면 종료 (상위 메뉴 복귀) | 파티원 전환 (`PartyManager` 유효 슬롯 순환) |
| **`SPELL_SELECT`** | `W/S`: 주문 목록(최대 4) 상하 순환 | 활성 주문이면 `TARGET_SELECT`(단일) 또는 즉시 시전(전체). 비활성 주문이면 무시 | `TIER_SELECT`로 복귀 (직전 티어 포커스 유지) | 무시 (하위 목록 잠금) |
| **`TARGET_SELECT`** | `A/D`: 하단 `PartyBarUI` 대상 좌우 순환 | 선택된 대상에게 회복 주문 시전 후 `SPELL_SELECT`로 복귀 (잔여 0이면 자동 비활성) | `SPELL_SELECT`로 복귀 | 무시 |

### 6.2 상단 중앙 네비게이션 바 매핑 (`SPEC-18` 통일 규격 준수)
- `TIER_SELECT` (`UI_NAV_SPELL_TIER`): `W/S/A/D: 티어 선택 | Q/E: 파티원 | Enter: 주문 목록 | Space: 뒤로`
- `SPELL_SELECT` (`UI_NAV_SPELL_LIST`): `W/S: 주문 선택 | Enter: 사용 | Space: 티어 목록`
- `TARGET_SELECT` (`UI_NAV_SPELL_TARGET`): `A/D: 대상 선택 | Enter: 시전 | Space: 취소`
- `SpellDetailPanelUI` 내부 하단·우상단에는 어떤 중복 키 힌트도 배치하지 않으며, 상태 전이 시그널(`sub_state_changed`)로 `TownUI` / `CampUI`의 `_refresh_top_nav_hint()`를 즉시 호출한다.

### 6.3 공통 가드
- `GameState.is_transitioning == true` 또는 `ModalPopup` 활성 시 모든 입력 차단.
- `Space`는 `ui_accept`와 분리 유지하여 절대 확인/시전으로 동작하지 않는다.
- `LocalizationManager.locale_changed` 수신 시 계통명·주문명·상세 설명·컨텍스트 태그·상단 네비게이션 바가 즉시 재번역되며 `0px` 레이아웃 시프트를 유지한다.

---

## 7. 인수 기준 및 검증 절차 (Acceptance Criteria)

### 7.1 기능 및 UI 인수 기준
1. `TownUI`, `CampUI`, `StatusPanelUI`, `EquipmentDetailPanelUI`, `SpellDetailPanelUI` 전 화면에 `ScrollContainer` 및 스크롤바가 존재하지 않으며, `EquipmentDetailPanelUI`의 `전체 장착 조건 매트릭스` 타이틀 바가 제거되어 한 화면에 깔끔히 표시된다.
2. `SpellDetailPanelUI`가 `TownUI`와 `CampUI` 양쪽에서 `810 × 490`, `(242, 66)`, `alpha = 0.91`로 동일하게 동작하며, `spell-tier-stocks`가 MAX 4계통 고정 크기로 `4 / 2 / 0 / 0 / 0 / 0 / 0` 심플 잔여 횟수만 표시한다 (`1~7단계 슬롯`, `[T1]`, `T1:3/3` 텍스트 완전 제거).
3. `TIER_SELECT`에서 `W/S/A/D`로 티어 포커스를 이동하면 `spell-tier-list`(MAX 4슬롯)가 즉시 갱신되고, `Enter`로 `SPELL_SELECT` 진입 후 비활성 주문도 포커스 이동으로 별도 설명 패널을 열람할 수 있다.
4. `usable_in_town` / `usable_in_camp` 데이터에 따라 거점에서는 회복 주문만 활성화되고 캠프 전용 주문(예: 워프)은 비활성화되며, 캠프에서는 양쪽 모두 활성화된다.
5. 회복 주문을 시전하면 슬롯이 1 차감되고 대상 HP와 `PartyBarUI`가 즉시 갱신되며, 잔여 횟수가 `0`이 되면 해당 티어 주문들이 즉시 비활성화 상태로 전환된다.
6. `CampUI` 좌측 메뉴의 `상태/스펠` 커맨드가 `상태`와 `스펠`로 각각 분리되어 있으며, `상태`는 공용 `StatusPanelUI`를, `스펠`은 공용 `SpellDetailPanelUI` (`Context.CAMP`)를 거점과 동일한 UI·조작감으로 호출한다.

### 7.2 자동화 검증 명령 (필수 통과)
1. **헤드리스 단위/통합 테스트**:
   ```bash
   godot --headless --path . --script res://scripts/tests/test_runner.gd
   ```
   - 기존 **1019 / 1019** 어서션 전부 통과 + `SPEC-19` 신규 스위트(최소 6개 스위트: `SpellDetailViewModel` MAX 4 계통/MAX 4 주문/심플 잔여 숫자 포맷, `usable_in_town` vs `usable_in_camp` 활성·비활성 분기, 비전투 회복 주문 시전/슬롯 차감/0 도달 시 비활성 전환, `format_spell_description()` 설명 포맷 훅, `CampUI` `상태`/`스펠` 커맨드 분리 및 공용 컴포넌트 바인딩, 주요 UI 씬/컴포넌트 `ScrollContainer` 미사용 검증) **0 failed, 0 script errors**.
2. **로컬라이제이션 무결성 검증**:
   ```bash
   python tools/validate_localization.py
   ```
   - 신규 `UI_NAV_SPELL_*`, `UI_SPELL_*`, 캠프 분리 메뉴 키 모두 `ko`/`en` 누락 없이 통과, `NAME_*` 금지 접두사 0건.

### 7.3 구현 완료 후 문서화 의무 (Antigravity Mandatory Wrap-Up)
구현 및 모든 검증 통과 후 반드시 아래 두 문서를 작성·갱신한다.
1. `res://docs/SPEC_19_LOG.md` 생성: 변경 파일 요약, 구현 세부 사항, 헤드리스 테스트 최종 결과(스위트/어서션 수), 로컬라이제이션 키 총수, 수동 확인 체크리스트 기록.
2. `res://docs/PROJECT_CONTEXT.md` 갱신: `SPEC-19` 완료 마일스톤, 전역 무스크롤바 UI 원칙, 캠프 `상태`/`스펠` 커맨드 분리, `SpellDetailViewModel` / `SpellDetailPanelUI` / `spells.json` 컨텍스트 플래그, 최신 테스트·로컬라이제이션 기준선 반영.
