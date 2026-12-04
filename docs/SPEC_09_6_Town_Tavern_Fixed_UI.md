# SPEC-09.6: 마을·주점 고정 사이즈 UI 리뉴얼, 대기 보관함(`reserve_members`) 및 공용 팝업

* **문서 위치**: `res://docs/SPEC_09_6_Town_Tavern_Fixed_UI.md`
* **선행 기준선**: `SPEC-09.5` (`PartyManageUI`, `TownUI`, `GrowthSystem`, `ClassChangeSystem`, `SaveManager` v2 완료)
* **상위 기준서**: `dungeon_crawler_system_spec.md` (`Q01`~`Q13`)
* **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑 필수)

---

## 1. 목표 및 범위 (Scope)

`SPEC-10`(전투 코어 엔진) 진입 전, 마을(`TownUI`)과 주점(`Tavern`) UI를 기존 **4단계 전투 UI(`CombatUI`)와 시각적·조작적 일관성**을 갖추도록 전면 개편한다. 모든 패널은 글자 수나 언어(`ko`/`en`)에 따라 크기가 변하지 않는 **고정 사이즈(Fixed Size)** 원칙을 엄격히 적용하며, 파티 이탈 캐릭터를 보관하는 `reserve_members` 로스터를 추가한다.

### 1.1 구현 대상 (In-Scope)

1. **`PartyManager` & `SaveManager` 대기 보관함(`reserve_members`) 확장**:
   * 이탈한 캐릭터를 보관하는 `reserve_members: Array[CharacterData]` 추가.
   * 초기 테스트용 대기 캐릭터 2~3명 기본 생성(`GrowthSystem.create_character()` 사용, BP 0).
   * `SaveManager` v2 직렬화/역직렬화에 `reserve_members` 통합(구버전 세이브 하위 호환 유지).
2. **마을(`TOWN`) 및 주점(`TAVERN`) 고정 사이즈 통합 UI (`1280 × 720` 기준)**:
   * 기존 `TownUI` 및 `PartyManageUI`를 레퍼런스 기반 고정 레이아웃 프레임(상단 좌측 위치명 박스, 좌측 메뉴, 중앙/우측 작업 영역 + 스탠딩, 하단 6슬롯 고정 파티 바)으로 재구성.
   * 마을 메뉴: `Tavern`, `Inn`(즉시 숙박 + 알림 팝업), `Config`(좌측 메뉴 교체: `Save`/`Load`/`Reset`/`Language`), `World Map`(좌측 메뉴 교체: 던전 2종).
   * 주점 메뉴: `파티 추가`, `대기(이탈)`, `상태`, `전직`, `성장(BP)`.
3. **공용 스탯 칸(Pip) UI 컴포넌트 및 모달 팝업**:
   * 전직(`TAVERN_JOB_CHANGE`)과 성장(`TAVERN_GROWTH_ALLOC`)이 공유하는 고정 20칸 스탯 Pip 패널.
   * 공용 알림형(`Notice`, `480 × 200`) / 확인형(`Confirm`, `480 × 220`) 모달 팝업.
4. **검증용 디버그 액션 바 (`P` 키 토글)**:
   * 기존 `F1` 대신 **`P` 키(`KEY_P`)**로 디버그 액션 바(`EXP +1000`, `레벨 -1`, `사망/부활 토글`) 표시/숨김 토글.
   * 입력 처리 직후 `get_viewport().set_input_as_handled()` 및 `return`을 보장해 타 입력(`WASD`)과 충돌하지 않도록 수정.
5. **헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)**:
   * 기존 테스트(224개) 회귀 검증 + `reserve_members` 편입/이탈/세이브, 마을·주점 고정 UI 플로우, 팝업 및 `P` 키 디버그 바 토글 검증 추가.

### 1.2 비목표 (Out-of-Scope)

* 인벤토리, 장비 장착, 주문 시전 상세 UI (상태창 좌측 `스펠`/`장비` 및 전직 우상단 박스는 고정 크기 빈 자리만 확보)
* 전투 엔진 개편 (`SPEC-10` 범위)

---

## 2. 아키텍처 및 프로젝트 제약 준수 사항

* **고정 사이즈 절대 원칙**: 모든 패널·버튼·라벨·슬롯은 `custom_minimum_size`와 `size`를 명시적으로 고정하고, 텍스트가 넘칠 경우 `text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS` 또는 `clip_text = true`로 처리한다. 글자 수에 따라 패널 폭/높이가 늘어나는 가변 컨테이너 배치를 금지한다.
* **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않는다.
* **정적 타이핑**: 모든 신규·수정 GDScript는 명시적 타입 힌트를 준수한다.
* **통합 UI 조작 및 전환 잠금**:
  * `W/S`(↑/↓): 목록/메뉴 커서 이동
  * `A/D`(←/→): 하단 6인 파티 슬롯 이동, BP 증감, 팝업 버튼 선택
  * `Enter`: 확정 / 실행
  * `Space`: 취소 / 직전 상위 화면 복귀 (`ui_accept`에서 `Space` 분리 유지)
  * `P`: 디버그 액션 바 토글 (`set_input_as_handled()` 필수)
  * `GameState.is_transitioning == true` 동안 모든 입력 차단.
* **로컬라이제이션**: 모든 신규 문자열(임시 주점명 `UI_TAVERN_NAME`, 메뉴, 팝업 문구 등)은 `res://data/localization/ui_strings.csv`에 `ko`/`en`으로 등록하고 `python tools/validate_localization.py`를 통과해야 한다.

---

## 3. 상세 구현 명세

### 3.1 `PartyManager` & `SaveManager` 대기 보관함 (`reserve_members`)

* **`PartyManager` (`res://scripts/party_manager.gd`)**:
  * `var reserve_members: Array[CharacterData] = []` 추가.
  * 초기 파티 세팅 시(또는 신규 게임 시) `DataDB`와 `GrowthSystem.create_character()`를 사용해 **초기 테스트용 대기 캐릭터 2~3명**을 `reserve_members`에 기본 등록.
  * `move_to_reserve(party_index: int) -> bool`: `party_members.size() <= MIN_PARTY_SIZE`이면 `false` 반환. 성공 시 해당 멤버를 `party_members`에서 제거해 `reserve_members`에 추가하고 `party_updated` 발행.
  * `add_from_reserve(reserve_index: int, target_slot: int = -1) -> bool`: `party_members.size() >= MAX_PARTY_SIZE`이면 `false` 반환. 성공 시 `reserve_members`에서 꺼내 `party_members`에 편입(지정 슬롯 또는 빈 슬롯)하고 `party_updated` 발행.
* **`SaveManager` (`res://scripts/save_manager.gd`)**:
  * `to_dict()`에 `"reserve_members"` 배열 직렬화 추가.
  * `from_dict()`에서 `"reserve_members"` 키가 없는 구버전 세이브 로드 시 빈 배열(또는 기본 대기 로스터)로 안전 초기화.

### 3.2 공통 고정 프레임 (`1280 × 720` 기준)

* **상단 좌측 위치명 박스 (`280 × 44`, 고정)**:
  * `TOWN_*` 상태: 마을명 표시.
  * `TAVERN_*` 상태: 박스를 숨기지 않고 유지하며 임시 주점명(`UI_TAVERN_NAME`) 표시.
* **좌측 메뉴 패널 (`260 × 360`, 행당 높이 `48px` 고정)**:
  * 현재 상태에 따라 항목 리스트만 교체(패널 외곽 크기 고정).
* **우측 하단 스탠딩 영역 (`380 × 520`, 고정)**:
  * 파티원 선택 화면(`대기`, `상태 선택`, `전직 선택`, `성장 선택`)에서 포커스된 캐릭터의 스탠딩 일러스트 표시 (`AssetRegistry` 폴백 준수).
* **하단 6인 파티 바 (`1240 × 124`, 중앙 정렬, 고정)**:
  * 전투 UI(`CombatUI`)와 동일한 규격의 **6개 고정 슬롯(`196 × 112`)** 배치.
  * 파티원이 6명 미만이어도 미사용 슬롯을 숨기지 않고 **빈 프레임**으로 유지해 카드 위치가 흔들리지 않도록 한다.

### 3.3 마을 (`TOWN`) 화면 플로우

* **`TOWN_MAIN`**: 좌측 메뉴 4행 고정 — `Tavern`, `Inn`, `Config`, `World Map`.
  * `Tavern`: `TAVERN_MAIN`으로 진입.
  * `Inn`: 별도 하위 메뉴 없이 즉시 숙박(파티 회복 + `GrowthSystem` 레벨업 정산) 실행 후 **알림 팝업(`Notice`)**으로 결과(회복/레벨업/획득 BP) 표시.
  * `Config`: 좌측 메뉴 4행을 즉시 `Save`, `Load`, `Reset`, `Language`로 교체 (`Space`로 `TOWN_MAIN` 복귀, `Reset`은 **확인 팝업(`Confirm`)** 경유).
  * `World Map`: 좌측 메뉴를 즉시 현재 등록된 **던전 2종** 출발 버튼으로 교체 (`Space`로 `TOWN_MAIN` 복귀).

### 3.4 주점 (`TAVERN`) 화면 플로우

* **`TAVERN_MAIN`**: 상단 위치명 박스에 주점명 표시. 좌측 메뉴 5행 고정 — `파티 추가`, `대기`, `상태`, `전직`, `성장`.
* **`TAVERN_ADD_LIST` → `TAVERN_ADD_SLOT` (`파티 추가`)**:
  * 중앙/좌측 고정 목록 패널(`520 × 420`, 고정 행 높이): `reserve_members`를 **`이름 (220px) | 직업 (180px) | Lv (80px)`** 3열로 표시 (**골드 열 제외**).
  * 파티가 이미 6인 만원이면 진입/확정 시 **알림 팝업** 표시.
  * 목록에서 캐릭터 선택(`Enter`) → 하단 6인 파티 바의 **첫 번째 빈 슬롯**에 자동 포커스. `A/D`로 빈 슬롯 이동 후 `Enter`로 즉시 편입(`add_from_reserve`), 목록으로 복귀.
* **`TAVERN_REMOVE_SELECT` (`대기` / 파티 이탈)**:
  * 좌측 메뉴 숨김, 전투 UI 타겟 선택과 동일하게 하단 파티 바 커서 + 우측 스탠딩 표시.
  * `Enter`: 확인 팝업 없이 **즉시 이탈**(`move_to_reserve`) → 직후 **다음 파티원 순서로 자동 포커스**하여 연속 이탈 가능.
  * 남은 파티원이 1명일 때 `Enter` 시 이탈 차단 + **알림 팝업**.
  * `Space`: `TAVERN_MAIN` 복귀.
* **`TAVERN_STATUS_SELECT` → `TAVERN_STATUS_RESULT` (`상태`)**:
  * `TAVERN_STATUS_SELECT`: `TAVERN_REMOVE_SELECT`와 100% 동일한 선택 방식(하단 파티 바 + 스탠딩).
  * `TAVERN_STATUS_RESULT`:
    * 좌측 고정 메뉴(`200 × 240`): `스펠`, `장비` 항목을 비활성 스타일로 자리만 배치(클릭/엔터 반응 없음).
    * 중앙 고정 상태창(`760 × 450`): `SPEC-09` 기준 보유 데이터(이름, 종족, 직업+tier, 성향, 성별, Lv/EXP/Next EXP/BP/전직횟수, HP/MHP/`ALIVE|DEAD`, 태그, 6축 스탯 `현재/상한`, 계통별 1~7단계 주문 슬롯 요약) 표기.
* **`TAVERN_JOB_SELECT` → `TAVERN_JOB_CHANGE` (`전직`)**:
  * 파티원 선택 후 2단 고정 레이아웃 표시:
    * **좌측 캐릭터 스탯 창 (`460 × 450`)**: 6축 스탯을 **고정 20칸(Pip)**으로 표기 (`■` 현재 보유 스탯, `▲` 선택 직업 `req_stats` 대비 **모자란 칸**, `□` 빈 칸).
    * **우측 상단 (`480 × 150`)**: 고정 크기 자리만 확보하고 내용은 비움.
    * **우측 하단 (`480 × 288`)**: 직업 목록(`DataDB.get_all_classes()`). `W/S` 이동 시 좌측 스탯 창의 부족 칸(`▲`) 실시간 갱신.
  * `Enter`: `ClassChangeSystem.can_change_class()` 충족 시 **확인 팝업(`Confirm`)** → 확정 시 전직 실행. 미달 시 **알림 팝업(`Notice`)**으로 불가 사유 표시.
* **`TAVERN_GROWTH_SELECT` → `TAVERN_GROWTH_ALLOC` (`성장` / BP 배분)**:
  * **좌측 캐릭터 스탯 창 (`460 × 450`)**: `TAVERN_JOB_CHANGE`와 동일한 고정 20칸 Pip 컴포넌트 재사용 (`■` 기존 스탯, `◆` 이번 배분으로 **증가한 칸**, `□` 빈 칸).
  * **우측 BP 조작 패널 (`480 × 450`)**: 잔여 `BP` 및 선택 스탯(`현재 → 변경 후 / 종족 상한`) 표시. `W/S` 스탯 선택, `D`/`→` +1 BP, `A`/`←` -1 BP(미확정분 회수), `Enter` 확정(`GrowthSystem.allocate_bp()`), `Space` 취소 복귀.

### 3.5 공용 모달 팝업 (`ModalPopup`)

* 화면 전체 반투명 Dim 배경(`Color(0, 0, 0, 0.6)`) + 중앙 고정 모달 박스. 팝업 활성화 중 하위 UI 입력 전면 차단.
* **알림형 (`Notice`, `480 × 200`)**: 고정 3줄 메시지 + `[확인]` 버튼 1개 (`Enter`/`Space` 닫기).
* **확인형 (`Confirm`, `480 × 220`)**: 고정 4줄 메시지 + `[예]` / `[아니오]` 버튼 2개 (`A/D` 이동, `Enter` 확정, `Space` 아니오).

### 3.6 `P` 키 검증용 디버그 액션 바

* 마을/주점 UI가 열려 있고 `GameState.is_transitioning == false`, 팝업이 닫혀 있을 때 **`P` 키(`KEY_P`)** 입력으로 하단 디버그 바 토글(기본 숨김).
* `KEY_P` 감지 시 즉시 `get_viewport().set_input_as_handled()` 호출 후 `return`하여 `W/A/S/D` 등 다른 분기로 전파되지 않도록 보장.
* 포함 액션 3종: `EXP +1000`, `레벨 -1 (드레인)`, `사망/부활 토글` (현재 선택/포커스된 파티원 대상 실행 후 파티 바 즉시 갱신).

### 3.7 헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)

기존 테스트(224개)를 유지하고 아래 `SPEC-09.6` 케이스를 추가한다:
1. `test_reserve_roster_and_save_roundtrip()`: 초기 `reserve_members` 존재 확인, `move_to_reserve()`(1인 하한 보호), `add_from_reserve()`(6인 상한 보호), `SaveManager` v2 저장/복원 및 구버전 세이브 하위 호환 확인.
2. `test_town_tavern_fixed_ui_flow()`: `TOWN_MAIN` → `Config`/`World Map` 좌측 메뉴 교체, `Inn` 즉시 숙박 + 알림 팝업, `Tavern` 진입 시 위치명 박스 유지 및 `UI_TAVERN_NAME` 전환 확인.
3. `test_tavern_add_remove_status_job_growth()`: 대기 목록 편입(빈 슬롯 포커스), 연속 이탈(다음 슬롯 자동 포커스), 상태창 더미 메뉴 무반응, 전직 Pip 부족 칸 계산 + 확인 팝업, 성장 Pip 증가 칸 계산 및 확정 확인.
4. `test_debug_bar_p_key_toggle_no_conflict()`: `P` 키 토글 시 디버그 바 표시/숨김 및 `W/A` 커서 이동 오동작 없음 확인.

---

## 4. 완료 기준 (Definition of Done)

* [ ] `PartyManager.reserve_members` + 초기 대기 캐릭터 2~3명 추가 및 `SaveManager` v2 직렬화/하위 호환 완료
* [ ] 마을(`TOWN`) 및 주점(`TAVERN`) 전 화면 고정 사이즈(`1280 × 720` 기준, 가변 리사이즈 배제) 및 전투 UI 통일 하단 6슬롯 파티 바 구현
* [ ] `파티 추가`(골드 제외, 빈 슬롯 포커스), `대기`(즉시 연속 이탈), `상태`(좌측 자리 유지), `전직`/`성장`(공용 20칸 스탯 Pip) 및 공용 팝업(`Notice`/`Confirm`) 동작 완료
* [ ] `P` 키 디버그 바 토글 정상 동작 (`WASD` 충돌 없음)
* [ ] 신규 로컬라이제이션 키(`UI_TAVERN_NAME` 등 `ko`/`en`) 등록 및 `python tools/validate_localization.py` 통과
* [ ] `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0, 기존 224개 회귀 없음)
* [ ] `res://docs/SPEC_09_6_LOG.md` 구현 로그 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료