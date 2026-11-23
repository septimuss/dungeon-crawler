# [SPEC-04] 마을 허브, 여관(회복·부활·레벨업), 골드 및 저장/불러오기

## 1. 작업 개요 및 전제
- **목표**: SPEC-03(`docs/SPEC_03_LOG.md` 기준)에서 구축한 던전·전투 구조 위에 **마을 허브(`TownUI`), 여관(회복·부활·고정 수치 레벨업), 골드 보상, 던전↔마을 왕복, JSON 저장/불러오기(`SaveManager`)**를 구현해 전체 게임 순환 루프를 완성한다.
- **게임 시작 흐름**: 실행 시 **마을 화면(`GameState.Mode.TOWN`)**에서 시작하며, `[던전으로 출발]` 버튼을 누르면 B1F `(1, 1)`로 진입한다.
- **범위 제한 (중요)**:
  - 상점·장비·인벤토리, 사원 별도 시설, 스킬/마법, 파티 편성/교체 UI는 **이번 스펙에서 제외**한다.
  - 사망자 부활은 여관 숙박 시 일괄 처리하되, 추후 사원(Temple) 시설로 분리하기 쉽도록 `PartyManager` 내부 메서드는 `heal_alive_members()`와 `revive_dead_members()`로 분리해 둔다.
  - 레벨업 스탯 성장은 추후 데이터/랜덤 규칙으로 교체하기 쉽도록 `CharacterData` 내부 메서드(`apply_level_up()`)로 캡슐화하고, 이번 스펙에서는 고정 수치로 상승시킨다.

---

## 2. 추가 및 수정 파일 구조

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://scripts/data/character_data.gd` | 수정 | `get_required_exp_for_next_level()`, `can_level_up()`, `apply_level_up()` 추가 (고정 성장치 `@export` 또는 상수화) |
| `res://scripts/data/enemy_data.gd` | 수정 | `@export var gold_reward: int = 10` 추가 |
| `res://resources/enemies/slime.tres` | 수정 | `gold_reward = 12` 설정 |
| `res://resources/enemies/goblin.tres` | 수정 | `gold_reward = 22` 설정 |
| `res://scripts/party_manager.gd` | 수정 | 파티 공용 `gold: int = 100` 추가, `add_gold()`, `spend_gold()`, `heal_alive_members()`, `revive_dead_members()`, `try_level_up_all()`, 직렬화(`to_dict` / `from_dict`) 구현 |
| `res://scripts/save_manager.gd` | 신규 | `user://save.json` 기반 게임 저장/불러오기/삭제 (`PartyManager`, `GameState` 탐험·이벤트 기록 포함) |
| `res://scripts/town/town_ui.gd` | 신규 | 마을 허브 UI (파티 요약 상태, `[던전으로 출발]`, `[여관 숙박]`, `[저장하기]`, `[불러오기]`, `[새 게임/초기화]`) |
| `res://scripts/game_state.gd` | 수정 | 초기 모드를 `Mode.TOWN`으로 변경, 탐험·이벤트 기록 직렬화 헬퍼 추가 |
| `res://scripts/map_data.gd` | 수정 | B1F `(1, 1)`에 지상 귀환 계단(`type: "town_exit"`, `trigger: "on_interact"`, `once: false`) 추가 |
| `res://scripts/event_manager.gd` | 수정 | `"town_exit"` 이벤트 타입 핸들러 구현 (확인 후 `GameState.Mode.TOWN` 전환) |
| `res://scripts/combat/combat_manager.gd` | 수정 | 승리 시 `gold_reward` 지급 추가, **파티 전멸 시 B1F 대신 마을(`Mode.TOWN`)로 복귀**하도록 변경 |
| `res://scripts/player_controller.gd` | 수정 | `Mode.TOWN`일 때 `DebugHUD`·`AutoMapUI`·`MessageLogUI` 표시/입력 충돌 정리 |
| `res://scenes/main.tscn` | 수정 | `SaveManager`, `TownUI` 노드 배치 및 연결 |
| `res://docs/SPEC_04_LOG.md` | 신규 | 작업 완료 후 구현 파일, 세이브 데이터 구조, 레벨업 공식, 테스트 경로 자동 기록 |

---

## 3. 골드 및 고정 수치 레벨업 규칙 (`character_data.gd`, `enemy_data.gd`, `party_manager.gd`)

### 3.1 골드 보상 및 초기 자금
- `PartyManager`는 파티 공용 재화 `var gold: int = 100`을 관리한다.
- `CombatManager` 전투 승리 시 처치한 적들의 `gold_reward` 합계를 `PartyManager.add_gold(total_gold)`로 지급하고 로그에 출력한다.

### 3.2 레벨업 규칙 (여관 숙박 시 판정)
- 다음 레벨에 필요한 누적 경험치 공식:
  - `get_required_exp_for_next_level() -> int`: 예) `level * 100` (Lv1→2: 100 EXP, Lv2→3: 200 EXP … 누적 기준은 `level * (level + 1) * 50` 또는 현재 레벨당 필요치 차감 방식 중 하나로 일관되게 통일).
  - *권장*: 누적 경험치(`exp`) 유지 방식 — `next_level_total_exp(lvl) = lvl * (lvl + 1) * 50` (Lv2 = 100, Lv3 = 300, Lv4 = 600).
- **고정 스탯 상승 (`CharacterData.apply_level_up()`)**:
  - `level += 1`
  - `mhp += 6`, `chp = mhp`
  - `atk += 2`
  - `dex += 1`
  - 다중 레벨업 가능(누적 EXP가 충분하면 `while can_level_up():` 루프).
- 전투 종료 시에는 레벨업하지 않고, **여관 숙박 시**에만 `try_level_up_all()`이 실행된다.

---

## 4. 여관 및 마을 허브 (`town_ui.gd`)

### 4.1 마을 UI 구성 (임시 기본 Control UI)
- `GameState.current_mode == GameState.Mode.TOWN`일 때 화면을 덮는 불투명/어두운 배경의 `TownUI`를 표시한다. (던전 HUD·오토맵은 숨기거나 비활성화)
- **상단 헤더**: 마을 제목(`"트레보르의 마을"`), 현재 보유 `GOLD`, 세이브 파일 존재 여부 표시.
- **중앙 파티 상태 카드 (6인)**: 각 캐릭터의 이름, `Lv`, `HP (CHP/MHP)`, `ATK`, `DEX`, `EXP / 다음 레벨 필요 EXP`, 상태(`생존` / `사망` / `레벨업 가능` 표시).
- **하단 액션 버튼**:
  1. **던전으로 출발**: `GameState.set_mode(GameState.Mode.EXPLORE)`, B1F 시작 위치 `(1, 1)` `DIR: E`로 던전 빌드 및 배치.
  2. **여관 숙박 (비용: 예 `30 GOLD`)**:
     - 생존자 HP 전체 회복(`heal_alive_members()`) + 사망자 부활(`revive_dead_members()`) 일괄 수행.
     - 보유 골드가 부족해도 **파티 전원 HP가 1도 없거나(전멸 귀환 직후) 생존자가 없는 경우** 무료 긴급 치료(0 GOLD)를 허용해 소프트락을 방지한다.
     - 숙박 직후 `try_level_up_all()`을 실행해 레벨업한 캐릭터와 상승 스탯을 마을 안내 라벨(또는 로그)로 알려준다.
  3. **저장하기**: `SaveManager.save_game()` 호출 후 `"저장되었습니다."` 피드백 표시.
  4. **불러오기**: 저장 파일이 있을 때만 활성화, `SaveManager.load_game()` 호출 후 파티/골드/탐험 기록 복원 및 UI 갱신.
  5. **새 게임(초기화)**: 확인 후 파티·골드·탐험·이벤트 기록을 초기 상태로 리셋(세이브 파일 삭제 옵션 포함).

---

## 5. 던전 ↔ 마을 전환 및 전멸 처리 (`map_data.gd`, `event_manager.gd`, `combat_manager.gd`)
1. **던전 → 마을 귀환**:
   - B1F `(1, 1)`에 `type: "town_exit"`, `trigger: "on_interact"`, `once: false` 이벤트를 배치한다(또는 `DungeonBuilder`에서 B1F `(1, 1)`에 상승 계단 표식 추가).
   - 플레이어가 `(1, 1)`에서 `E`/`Space`를 누르면 마을(`Mode.TOWN`)로 복귀한다.
2. **전멸 시 마을 복귀**:
   - `CombatManager`에서 파티 전멸 시 `"파티가 전멸했습니다! 구조대에 의해 마을로 이송됩니다."` 로그 출력 후, `Mode.TOWN`으로 전환한다.
   - 전멸 이송 상태에서도 여관에서 무료 긴급 회복·부활(또는 비용 지불) 후 다시 출발할 수 있어 게임 진행이 막히지 않는다.

---

## 6. 저장/불러오기 구조 (`save_manager.gd`)
- 저장 경로: `user://save.json`
- 저장 항목:
  - `version: int = 1`
  - `gold: int`
  - `party: Array[Dictionary]` (각 멤버의 `id`, `display_name`, `level`, `exp`, `mhp`, `chp`, `atk`, `dex`)
  - `explored_tiles: Dictionary` (층별 방문 좌표 목록 `[x, y]` 배열로 직렬화)
  - `triggered_events: Array[String]` (완료된 1회성 이벤트 ID 목록)
- 불러오기 시 손상되었거나 버전이 맞지 않는 JSON은 크래시 없이 경고 로그 후 무시한다.

---

## 7. 완료 검증 기준 및 작업 로그 저장
1. Godot 4에서 `F5` 실행 시 **마을 화면**에서 시작하며 6인 파티 상태와 보유 골드(`100 GOLD`)가 표시된다.
2. `[던전으로 출발]` 클릭 시 B1F `(1, 1)`로 진입하고, `(1, 1)`에서 `E`/`Space`를 누르면 다시 마을로 돌아온다.
3. 전투 승리 시 경험치와 골드가 함께 증가하며, 마을 여관 숙박 시 HP 회복·사망자 부활과 함께 조건 충족 캐릭터의 레벨업(고정 수치)이 정상 반영된다.
4. 전투에서 전멸 시 B1F가 아니라 마을로 이송되며, 골드가 0이어도 여관에서 무료 긴급 회복 후 재출발할 수 있다.
5. 마을에서 `[저장하기]` 후 재실행하여 `[불러오기]`를 누르면 레벨·EXP·HP·골드·오토맵 탐험 타일·1회성 이벤트 상태가 그대로 복원된다.
6. **작업 완료 후**: 추가·수정 파일 목록, 레벨업 공식/고정 성장치, `save.json` 스키마, 테스트 절차를 `res://docs/SPEC_04_LOG.md`에 저장한다.
