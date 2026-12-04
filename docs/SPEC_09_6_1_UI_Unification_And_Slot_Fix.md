# SPEC-09.6.1: 공용 UI 컴포넌트 통일(`PartyBar` · `Standing` · 좌측 메뉴), 팝업 중앙 정렬 및 고정 6슬롯 유지 패치

* **문서 위치**: `res://docs/SPEC_09_6_1_UI_Unification_And_Slot_Fix.md`
* **선행 기준선**: `SPEC-09.6` (`TownUI` 고정 사이즈 리뉴얼, `reserve_members`, `ModalPopup`, `StatPipPanel` 완료)
* **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑, `1280 × 720` 기준)

---

## 1. 목표 및 범위 (Scope)

`SPEC-10`(전투 코어 엔진) 진입 전, `SPEC-09.6` 실기 검증에서 확인된 마을·주점·전투 간 UI 불일치와 슬롯·팝업 버그를 수정하고, 향후 UI 유지보수 비용을 줄이기 위해 **단일 공용 UI 컴포넌트 재사용 구조**로 통일한다.

### 1.1 구현 대상 (In-Scope)

1. **공용 하단 6슬롯 파티 바 (`res://scripts/ui/party_bar_ui.gd`) 통합**:
   * `CombatUI`와 `TownUI`가 완전히 동일한 `PartyBarUI` 컴포넌트를 재사용한다.
   * 카드 표기는 전투 화면 기준으로 통일(`이름 + 초상화 + 현재 HP 숫자 + HP 바`). `Lv`, `MHP(/최대HP)`, `EXP`, `BP`, 포커스 화살표(`▼`) 제거.
   * `CombatUI`에서 파티원이 6명 미만일 때 카드가 화면 폭에 맞춰 자동 확장되는 로직 삭제 → 마을과 동일하게 **고정 6슬롯 + 빈 슬롯(`EMPTY`)** 유지.
2. **모달 팝업 화면 중앙 정렬 수정 (`res://scripts/ui/modal_popup.gd`)**:
   * 좌측 상단 치우침/잘림 버그 수정. 고정 좌표 계산을 폐기하고 캔버스 전체(`PRESET_FULL_RECT`) 기준 `CenterContainer` 중앙 정렬로 변경.
3. **파티 고정 6슬롯 인덱스 유지 (`PartyManager` & `SaveManager`)**:
   * 파티원 대기/이탈 시 남은 파티원을 앞당겨 재정렬하는 동작 제거.
   * 슬롯 `0..5` 고정 배열(`null` 허용)로 관리하여 1번 슬롯 이탈 시 1번만 `EMPTY`(`null`)로 비우고 2~6번은 원래 슬롯을 유지한다.
4. **공용 우측 스탠딩 컴포넌트 (`res://scripts/ui/standing_portrait_ui.gd`) 통합 및 레이어링**:
   * 전투 화면과 동일한 위치·크기의 스탠딩 표시 코드를 상태·전직·성장 하위 화면에서도 재사용한다.
   * `STATUS_RESULT`, `JOB_CHANGE`, `GROWTH_ALLOC` 화면에서도 스탠딩을 항상 하단 레이어에 표시하고, 세부 UI 패널을 상위 레이어에 덮어 스탠딩 일러스트가 항상 비쳐 보이도록 구성한다.
5. **좌측 메뉴 스타일 통일 (전투 → 마을/주점 기준) 및 전역 UI 규격 원칙 문서화**:
   * 마을/주점 좌측 메뉴의 선택 스타일(`▶` 화살표 표시 + 글자 약간 전진 + 하이라이트 테두리)을 유지하고, `CombatUI`의 좌측 커맨드 메뉴에도 동일한 스타일/컴포넌트를 적용한다.
   * `res://docs/PROJECT_CONTEXT.md`에 **"향후 모든 UI 작업은 특별한 케이스가 아닌 이상 앞서 작업된 사양과 공용 컴포넌트를 먼저 확인하고 통일된 규격을 유지한다"**는 전역 원칙을 명시한다.

---

## 2. 상세 구현 명세

### 2.1 공용 하단 6슬롯 파티 바 (`res://scripts/ui/party_bar_ui.gd`)

* **단일 소스 원칙**: `TownUI`와 `CombatUI` 모두 `PartyBarUI` 인스턴스를 생성·사용하며, 별도 중복 파티 카드 생성 코드를 제거한다.
* **고정 레이아웃 (`1240 × 124`, 6슬롯 각 `196 × 112`)**:
  * 파티원 수(`1~6인`)와 무관하게 항상 6개 슬롯을 고정 크기로 배치한다(자동 `SIZE_EXPAND_FILL` 늘어남 금지).
  * 슬롯이 `null`인 경우 `EMPTY` 빈 프레임으로 렌더링한다.
* **카드 표시 항목 (전투 UI 기준 통일)**:
  * **유지**: 캐릭터 이름, 초상화, 현재 `HP` 숫자(우측 하단), `HP` 프로그레스 바, 포커스 시 금색 테두리 하이라이트, `DEAD` 상태 어둡게 처리.
  * **제거**: `Lv`, `/ MHP`, `EXP`, `BP`, 포커스 화살표(`▼`).
* **공용 API**:
  * `refresh_slots(slots: Array, focused_slot: int = -1) -> void`
  * `set_focused_slot(slot_index: int) -> void`
  * `play_slot_flash(slot_index: int, color: Color)` 등 기존 `CombatUI` 피해/회복 연출 훅 호환 유지.

### 2.2 모달 팝업 화면 중앙 정렬 (`res://scripts/ui/modal_popup.gd`)

* `ModalPopup` 루트 `Control`에 `set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)`를 적용해 뷰포트/캔버스 전체를 덮도록 고정한다.
* 반투명 Dim `ColorRect`(`PRESET_FULL_RECT`) 위에 `CenterContainer`(`PRESET_FULL_RECT`)를 배치하고, 그 자식으로 고정 크기 모달 박스(`Notice: 480 × 200`, `Confirm: 480 × 220`)를 둔다.
* 수동 `position = Vector2(...)` 계산을 전부 제거하여 어떤 해상도·창 크기에서도 정확히 화면 중앙에 정렬되도록 보장한다.

### 2.3 파티 고정 6슬롯 유지 (`PartyManager` & `SaveManager`)

* **`PartyManager` (`res://scripts/party_manager.gd`)**:
  * 내부 저장 구조를 고정 길이 6 슬롯 배열(`party_slots: Array` — 각 원소는 `CharacterData` 또는 `null`, 길이 항상 `6`)로 관리한다.
  * 기존 코드 호환을 위해 `get_active_members() -> Array[CharacterData]` (`null` 제외 생존/등록 멤버 목록) 및 `get_member_at(slot_index: int) -> CharacterData` 제공.
  * **`move_to_reserve(slot_index: int) -> bool`**:
    * 활성 멤버 수가 `MIN_PARTY_SIZE (1)` 이하이면 `false`.
    * `party_slots[slot_index]`를 `reserve_members`로 옮긴 뒤, **배열을 당기지 않고 `party_slots[slot_index] = null`로 유지**한다.
  * **`add_from_reserve(reserve_index: int, target_slot: int = -1) -> bool`**:
    * `target_slot`이 유효하고 비어 있으면(`null`) 해당 슬롯에 직접 배치, `-1`이면 첫 번째 `null` 슬롯에 배치한다.
  * **`swap_members(slot_a: int, slot_b: int) -> bool`**: 빈 슬롯(`null`)과의 위치 교환도 허용해 전열(`0..2`)/후열(`3..5`) 자유 배치 지원.
  * **전열/후열 판정**: 슬롯 인덱스 `0..2`는 전열, `3..5`는 후열(빈 슬롯 여부와 무관하게 슬롯 인덱스 기준 유지).
* **`SaveManager` (`res://scripts/save_manager.gd`)**:
  * `to_dict()`에서 길이 6의 슬롯 배열(`null` 포함)을 직렬화한다.
  * `from_dict()`는 구버전 압축 배열(길이 `1~6`, `null` 없음) 로드 시 `0..N-1` 슬롯에 순서대로 채우고 나머지를 `null`로 패딩해 하위 호환을 유지한다.

### 2.4 공용 스탠딩 컴포넌트 (`res://scripts/ui/standing_portrait_ui.gd`) 및 레이어링

* 전투 화면(`CombatUI`)의 우측 스탠딩 일러스트 위치·크기·텍스처 로드(`AssetRegistry` 폴백) 로직을 `StandingPortraitUI` 공용 컴포넌트로 추출해 `CombatUI`와 `TownUI`가 동일 코드를 재사용한다.
* **주점 하위 화면 상시 표시 및 레이어 순서**:
  * 대상 화면: `TAVERN_REMOVE_SELECT`, `TAVERN_STATUS_SELECT`, `TAVERN_STATUS_RESULT`, `TAVERN_JOB_SELECT`, `TAVERN_JOB_CHANGE`, `TAVERN_GROWTH_SELECT`, `TAVERN_GROWTH_ALLOC`.
  * 레이어 순서: `[배경] → [StandingPortraitUI (전투와 동일 위치/크기)] → [상태/전직/성장 세부 패널 (반투명 배경)] → [PartyBarUI] → [ModalPopup]`.
  * 세부 패널이 스탠딩 상위 레이어에 겹쳐 표시되어, 상태·전직·성장 작업 중에도 선택 캐릭터의 스탠딩 일러스트가 항상 비쳐 보이도록 한다.

### 2.5 좌측 메뉴 스타일 통일 (전투 → 마을/주점 기준)

* 마을/주점 좌측 메뉴의 선택 표현(**`▶` 화살표 + 텍스트 약간 우측 전진 + 선택 행 배경/금색 테두리 하이라이트**)을 공용 스타일/헬퍼로 정리하고, `CombatUI`의 좌측 커맨드 메뉴(`공격`, `스킬`, `방어`, `도주`, `취소` 등)에도 동일하게 적용한다.

---

## 3. 헤드리스 테스트 및 완료 기준 (Definition of Done)

`res://scripts/tests/test_runner.gd`에 아래 검증 케이스를 추가하고 기존 테스트와 함께 전체 통과해야 한다:

1. `test_fixed_6_slot_no_shift_on_remove()`: 1번(`index 0`) 슬롯 이탈 시 `party_slots[0] == null`이고 `party_slots[1..5]`의 캐릭터 인덱스가 이동하지 않음을 확인.
2. `test_shared_party_bar_combat_and_town()`: `CombatUI`와 `TownUI`가 동일한 `PartyBarUI` 클래스를 사용하며, 1인~5인 파티에서도 6개 고정 슬롯(`196 × 112`)과 `EMPTY` 프레임이 유지되고 `Lv`/`EXP`/`BP`/`MHP`/`▼`가 표시되지 않음을 확인.
3. `test_modal_popup_centered_layout()`: `ModalPopup`의 `CenterContainer` 및 모달 박스 중앙 좌표가 `1280 × 720` 뷰포트 중앙에 일치함을 확인.
4. `test_standing_portrait_layering_and_left_menu_arrow()`: 주점 `STATUS_RESULT`/`JOB_CHANGE`/`GROWTH_ALLOC`에서 `StandingPortraitUI`가 `visible == true`이며 세부 패널보다 하위 레이어에 위치함을 확인 + `CombatUI` 좌측 메뉴 선택 항목에 `▶` 화살표가 적용됨을 확인.

### 완료 체크리스트
* [ ] `PartyBarUI` 공용화 완료 (`CombatUI` 자동 늘어남 제거, `EXP`/`BP`/`MHP`/`Lv`/`▼` 제거)
* [ ] `ModalPopup` 화면 중앙 정렬 수정 완료
* [ ] `PartyManager` 고정 6슬롯(`null` 허용, 이탈 시 앞당김 제거) 및 `SaveManager` 하위 호환 완료
* [ ] `StandingPortraitUI` 공용화 및 상태/전직/성장 화면 상시 표시(세부 패널 하위 레이어) 완료
* [ ] `CombatUI` 좌측 메뉴에 마을/주점 `▶` + 텍스트 전진 스타일 통일 완료
* [ ] `python tools/validate_localization.py` 및 `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0)
* [ ] `res://docs/SPEC_09_6_1_LOG.md` 작성 및 `res://docs/PROJECT_CONTEXT.md`에 전역 UI 통일 규격 원칙 반영 완료