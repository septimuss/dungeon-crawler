# SPEC-09.5: 캐릭터 상태, 성장·전직 및 파티 관리 통합 UI (`PartyManageUI`)

- **문서 위치**: `res://docs/SPEC_09_5_Character_Status_Party_UI.md`
- **선행 기준선**: `SPEC-09` (`CharacterData` 6축 스탯·주문 슬롯·`ALIVE/DEAD`, `GrowthSystem`, `ClassChangeSystem`, `SaveManager` v2, `GrowthClassUI` 완료)
- **상위 기준서**: `dungeon_crawler_system_spec.md` (`Q01`~`Q13`)
- **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑 필수)

---

## 1. 목표 및 범위 (Scope)

`SPEC-10`(전투 코어 엔진) 진입 전, `SPEC-08`~`SPEC-09`에서 구축한 **1~6인 가변 파티, 캐릭터 생성(BP 0), 6축 스탯/상한, 계통별 주문 슬롯, 고정 BP 배분, `basic`/`advanced` 전직, 레벨 하락 및 생사 2단계(`ALIVE/DEAD`)**를 인게임에서 직관적으로 검증할 수 있는 통합 거점 관리 UI를 구축한다.

### 1.1 구현 대상 (In-Scope)
1. **기존 `GrowthClassUI` 확장·대체**:
   - `TownUI`의 기존 `[성장 / 전직]` 진입점을 **`[파티 / 캐릭터 관리]`**로 통합하고, `res://scripts/town/growth_class_ui.gd`를 3탭 구조(`상태` · `성장/전직` · `파티 편성`)의 통합 관리 패널로 확장한다(또는 `party_manage_ui.gd`로 리팩터링 후 기존 참조 정리).
2. **3개 핵심 탭 구현**:
   - **탭 1: 상태 (`STATUS`)** — 캐릭터 기본 정보, 6축 스탯(현재/종족 상한), 성향·성별·태그, 전직 횟수(무전직 여부), 계통별 1~7단계 주문 슬롯 열람.
   - **탭 2: 성장 · 전직 (`GROWTH & CLASS`)** — `unspent_bp` 기반 6축 스탯 `+1` 배분(종족 상한 차단), 전체 직업 목록·전직 가능 여부/불가 사유·전직 결과 미리보기(`Lv=1`, `MHP 유지`, `스탯 종족 초기치 복원`) 및 전직 확정.
   - **탭 3: 파티 편성 (`PARTY`)** — 1~6인 가변 파티원 추가(신규 캐릭터 생성: 종족/직업/성향/성별 선택, 생성 BP 0), 파티원 제거(`MIN_PARTY_SIZE = 1` 보호), 전열(`0..2`)/후열(`3..5`) 순서 교체(`swap_members`).
3. **검증용 디버그 액션 바 (`F1` 토글)**:
   - 키보드 `F1` 입력으로 하단 디버그 액션 바의 표시/숨김을 토글(기본값: 숨김).
   - 포함 액션 3종: `EXP +1000`, `레벨 -1 (드레인 테스트)`, `사망/부활 토글`.
   - `OS.is_debug_build()` 또는 상수 플래그(`DEBUG_ACTIONS_ENABLED = true`)로 릴리스 시 비활성화 가능.
4. **헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)**:
   - 기존 `SPEC-08`~`SPEC-09` 테스트(169개) 유지 + 통합 UI 탭 전환, 파티 생성/제거/순서 교체, `F1` 디버그 액션 3종 검증 케이스 추가.

### 1.2 비목표 (Out-of-Scope)
- 인벤토리 및 아이템 목록/장착 UI (아이템 마스터 스키마 확정 후 별도 진행)
- 던전 탐색 중(`Mode.EXPLORE`) 단축키 호출 (거점 `TownUI` 전용으로 한정)
- `.tscn` 기반 최종 아트워크 UI 스킨 (코드 기반 `Control` 유지, 추후 교체 가능하도록 도메인 로직과 View 분리)

---

## 2. 아키텍처 및 프로젝트 제약 준수 사항

- **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않는다.
- **정적 타이핑**: 모든 신규·수정 GDScript는 명시적 타입 힌트를 준수한다.
- **통합 UI 조작 및 전환 잠금**:
  - `WASD` / 방향키: 커서 이동 및 좌우 탭/옵션 선택
  - `Enter`: 항목 확정 / 실행
  - `Space`: 취소 / 상위 포커스 복귀 / 패널 닫기 (Godot `ui_accept`에서 `Space` 분리 유지)
  - `F1`: 디버그 액션 바 토글 (`WASD` 이동 키와 충돌 없음)
  - `GameState.is_transitioning == true` 동안 모든 키보드/마우스 입력을 차단한다.
- **로컬라이제이션**: 모든 신규 UI 라벨·탭·버튼·안내 문구는 하드코딩하지 않고 `res://data/localization/ui_strings.csv`에 `<CATEGORY>_<ENTITY_ID>_<FIELD>` 규칙(`ko`/`en`)으로 등록하며 `locale_changed` 시그널 수신 시 실시간 갱신한다. `python tools/validate_localization.py` 통과 필수.
- **View/Domain 분리**: UI 스크립트는 스탯 계산·전직 검증·파티 제약 규칙을 직접 중복 구현하지 않고 `GrowthSystem`, `ClassChangeSystem`, `PartyManager`, `DataDB` 메서드만 호출한다.

---

## 3. 상세 구현 명세

### 3.1 레이아웃 및 포커스 구조

단일 오버레이 패널(`Control`, `TownUI` 하위 또는 전용 `CanvasLayer` `layer = 20`)로 구성한다.

- **상단 헤더**:
  - 좌측: 파티원 셀렉터 (`1~6인` 동적 목록, 전열 `[F]` / 후열 `[B]` 및 `DEAD` 상태 표기)
  - 우측: 탭 바 (`[1. 상태]` | `[2. 성장/전직]` | `[3. 파티 편성]`)
- **중앙 본문**: 선택된 탭의 콘텐츠 영역
- **하단 푸터**: 조작 안내 바 (`WASD: 이동 | Enter: 확정 | Space: 뒤로 | F1: 디버그`)
- **디버그 액션 바** (푸터 위쪽, 기본 `visible = false`, `F1`으로 토글):
  - `[EXP +1000]`, `[레벨 -1]`, `[사망/부활 토글]` 버튼 3종 (선택된 캐릭터 대상 즉시 적용 후 뷰 갱신 및 `TownUI` 파티 카드 동기화)

### 3.2 탭별 상세 기능

#### 탭 1: 상태 (`STATUS`)
- 선택된 `CharacterData`의 읽기 전용 상세 정보 표시:
  - 이름, 종족명(`RACE_*`), 직업명(`CLASS_*`) + 등급 태그(`basic` / `advanced`)
  - 레벨, 현재 EXP / 다음 레벨 필요 EXP (`GrowthSystem.get_required_exp_for_level()`)
  - HP / MHP, 생사 상태 (`ALIVE` / `DEAD`)
  - 6축 스탯(`STR`, `INT`, `PIE`, `VIT`, `AGI`, `LUC`): `현재값 / 종족 상한` (`get_stat_cap(stat_id, data_db)`)
  - 성향(`ALIGNMENT_*`), 성별(`GENDER_*`), 보유 태그(`tags` + 종족 `tags`), 전직 횟수(`class_change_count`, `0`이면 무전직/이노센트 표기)
  - 계통별 1~7단계 주문 슬롯 요약(`current / max`, 보유 계통이 없으면 "없음" 표시)

#### 탭 2: 성장 · 전직 (`GROWTH & CLASS`)
- 기존 `SPEC-09` `GrowthClassUI` 기능을 그대로 계승·보강한다:
  - **BP 배분 영역**: `unspent_bp` 표시 및 6축 스탯별 `+1` 배분 버튼 (`GrowthSystem.allocate_bp()` 호출, 상한 도달 또는 BP 0이면 비활성화).
  - **전직 영역**: `DataDB.get_all_classes()` 목록 표시.
    - 각 직업의 `tier_tag`(`basic`/`advanced`), 전직 가능 여부, 불가 시 `ClassChangeSystem.can_change_class().reasons` 사유 표시.
    - 전직 대상 선택 시 결과 미리보기(`Lv -> 1`, `MHP 유지`, `스탯 -> 종족 초기치 복원`, `전직 횟수 +1`) 표시 후 `Enter`로 확정 (`ClassChangeSystem.change_class()`).

#### 탭 3: 파티 편성 (`PARTY`)
- **현재 파티원 목록 (`1~6인`)**:
  - 인덱스별 전열(`0..2`) / 후열(`3..5`) 구분 표시.
  - **순서 교체 (`Swap`)**: 기준 멤버 선택 후 대상 슬롯 선택 시 `PartyManager.swap_members(idx_a, idx_b)` 호출.
  - **멤버 제거 (`Remove`)**: 현재 파티원이 `MIN_PARTY_SIZE (1)`보다 많을 때만 활성화, `PartyManager.remove_member(index)` 호출.
- **신규 캐릭터 생성 서브패널 (`Add Member`)**:
  - 파티원이 `MAX_PARTY_SIZE (6)` 미만일 때 활성화.
  - 선택 항목:
    - 종족 (`DataDB.get_all_races()`) — 선택 시 6축 `base_stats` 미리보기 표시
    - 직업 (`DataDB.get_all_classes()` 중 `basic` 또는 해당 종족 초기 스탯으로 충족 가능한 직업)
    - 성향 (`DataDB.get_all_alignments()`)
    - 성별 (`DataDB.get_all_genders()`)
    - 이름 (기본 자동 생성 이름 제공 또는 `LineEdit` 입력)
  - 확정 시 `GrowthSystem.create_character(...)` 호출(생성 BP 0 확인) → `PartyManager.add_member()` 추가.

### 3.3 `F1` 검증용 디버그 액션 상세
- `F1` 키 입력 시(`is_transitioning == false`이고 패널이 열려 있을 때) 디버그 바 표시 토글.
- 각 버튼 동작(현재 선택된 캐릭터 대상):
  1. **`EXP +1000`**: `character.exp += 1000` (이후 여관 휴식 시 레벨업 정산 흐름을 바로 확인 가능).
  2. **`레벨 -1 (드레인)`**: `GrowthSystem.apply_level_drain(character, 1, data_db)` 호출 (`Lv >= 1` 하한 및 EXP 보정 확인).
  3. **`사망 / 부활 토글`**: `character.is_alive()`면 `character.set_dead()`, 아니면 `character.revive(character.mhp)` 호출.
- 모든 디버그 액션 실행 직후 현재 탭 UI와 `TownUI` 파티 카드 표시를 즉시 갱신한다.

### 3.4 `TownUI` 연동
- 기존 `[성장 / 전직]` 버튼 텍스트를 `[파티 / 캐릭터 관리]`(`UI_TOWN_PARTY_MANAGE`)로 갱신하고 통합 UI를 열도록 연결한다.
- 통합 UI가 닫힐 때(`Space` 또는 닫기) `TownUI`의 파티 카드(인원수 변경, 전열/후열 순서, HP/DEAD, EXP, BP)를 즉시 재렌더링한다.

### 3.5 헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)
기존 `SPEC-08`~`SPEC-09` 테스트(169개)를 유지하고 아래 `SPEC-09.5` 검증 케이스를 추가한다:
1. `test_party_manage_ui_tabs_and_status()`: 통합 UI 열기, `STATUS` / `GROWTH & CLASS` / `PARTY` 3탭 전환, `is_transitioning == true` 입력 차단 확인.
2. `test_party_manage_ui_create_swap_remove()`: UI 경로를 통한 신규 캐릭터 생성(BP 0 + 종족 `base_stats`), 파티원 순서 교체(`swap_members`), 6인 상한 차단, 멤버 제거 및 1인 하한(`MIN_PARTY_SIZE`) 보호 확인.
3. `test_party_manage_ui_f1_debug_actions()`: `F1` 키로 디버그 바 토글 확인, `EXP +1000` → 여관 레벨업 연동, `레벨 -1` 드레인(`Lv >= 1`), `사망/부활 토글`(`ALIVE ↔ DEAD`) 동작 및 `TownUI` 동기화 확인.

---

## 4. 완료 기준 (Definition of Done)

- [ ] 기존 `GrowthClassUI`가 3탭(`상태` · `성장/전직` · `파티 편성`) 통합 UI로 확장·대체되고 `TownUI`에 연결 완료
- [ ] `STATUS` 탭에서 6축 스탯(현재/상한), 성향·성별·태그, 전직 횟수, 1~7단계 주문 슬롯 정상 표시
- [ ] `PARTY` 탭에서 1~6인 캐릭터 생성(BP 0)·제거·전열/후열 순서 교체 정상 동작
- [ ] `F1` 키로 디버그 액션 바(`EXP +1000`, `레벨 -1`, `사망/부활 토글`) 토글 및 정상 동작 (`WASD` 충돌 없음)
- [ ] `Enter`/`Space`/`WASD`/`GameState.is_transitioning` 입력 규약 준수
- [ ] 신규 로컬라이제이션 키(`ko`/`en`) 등록 및 `python tools/validate_localization.py` 통과
- [ ] `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0, 기존 169개 테스트 회귀 없음)
- [ ] `res://docs/SPEC_09_5_LOG.md` 구현 로그 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료