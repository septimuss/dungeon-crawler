# [SPEC-03] 턴제 전투 프로토타입 및 캐릭터·몬스터 데이터 구조

## 1. 작업 개요 및 전제
- **목표**: SPEC-02(`docs/SPEC_02_LOG.md` 기준)의 던전 탐험 구조 위에 **6인 파티 데이터, 리소스 기반 적 몬스터(투명 PNG), 턴제 라운드 전투 시스템, 조우 트리거(고정+랜덤), 기본 전투 UI 및 타격 피드백**을 구현한다.
- **기존 코드 유지**: `GameState`, `EventManager`, `MapData`, `DungeonBuilder`, `PlayerController`, `AutoMapUI`, `MessageLogUI`의 기존 동작을 유지하며 확장한다.
- **범위 제한 (중요)**:
  - 명중/회피 판정, 방어력(AC/DEF), 크리티컬, 속성, 스킬/마법, 아이템, 전열·후열 공격 제한은 **이번 스펙에서 제외**한다.
  - **레벨업 처리도 이번 스펙에서 제외**한다(승리 시 경험치 누적만 수행).
  - UI는 외부 이미지 에셋 없이 Godot 기본 `Control` 노드(`PanelContainer`, `Button`, `Label`, `ProgressBar`, `TextureRect`)로 깔끔하게 임시 구현한다.

---

## 2. 추가 및 수정 파일 구조

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://scripts/data/character_data.gd` | 신규 | 아군 캐릭터 데이터 `Resource` (`id`, `name`, `level`, `exp`, `mhp`, `chp`, `atk`, `dex`) |
| `res://scripts/data/enemy_data.gd` | 신규 | 적 몬스터 정의 `Resource` (`id`, `name`, `mhp`, `atk`, `dex`, `exp_reward`, `sprite_texture`) |
| `res://scripts/party_manager.gd` | 신규 | 초기 6인 파티 생성·보관, 생존/전멸 판정, 경험치 지급, 전멸 시 회복 처리 |
| `res://scripts/combat/combat_manager.gd` | 신규 | 턴제 전투 상태 머신 (커맨드 입력 → DEX 속도 정렬 → 순차 실행 → 승패/도주 판정) |
| `res://scripts/combat/combat_ui.gd` | 신규 | 전투 화면 임시 UI (적 최대 3체 배치·타겟 선택·플래시, 하단 6인 파티 상태, 커맨드 버튼) |
| `res://resources/enemies/slime.tres` | 신규 | 슬라임 `EnemyData` 리소스 (`res://assets/monsters/slime.png` 참조) |
| `res://resources/enemies/goblin.tres` | 신규 | 고블린 `EnemyData` 리소스 (`res://assets/monsters/goblin.png` 참조) |
| `res://assets/monsters/` | 폴더 생성 | 투명 배경 몬스터 PNG(`slime.png`, `goblin.png`) 배치 폴더 |
| `res://scripts/event_manager.gd` | 수정 | `"encounter"` 이벤트 타입을 실제 `CombatManager.start_combat()`으로 연결 |
| `res://scripts/map_data.gd` | 수정 | B1F 시작 지점 인근에 고정 조우 테스트 타일(`type: "encounter"`) 1개 이상 추가 |
| `res://scripts/player_controller.gd` | 수정 | 이동 완료 후 랜덤 인카운터 판정 추가 (`@export`로 활성화/확률 관리), 화면 흔들림 공용 메서드 노출 |
| `res://scenes/main.tscn` | 수정 | `PartyManager`, `CombatManager`, `CombatUI` 노드 배치 및 참조 연결 |
| `res://docs/SPEC_03_LOG.md` | 신규 | 작업 완료 후 구현 파일, 리소스 등록 방법, 테스트 경로 자동 기록 |

---

## 3. 데이터 구조 (`character_data.gd`, `enemy_data.gd`, `party_manager.gd`)

### 3.1 아군 캐릭터 (`CharacterData extends Resource`, `class_name CharacterData`)
- `@export var id: String`
- `@export var display_name: String`
- `@export var level: int = 1`
- `@export var exp: int = 0`
- `@export var mhp: int = 30`
- `@export var chp: int = 30`
- `@export var atk: int = 8`
- `@export var dex: int = 10` (행동 순서 결정용)
- 헬퍼 메서드: `is_alive() -> bool` (`chp > 0`), `take_damage(amount: int) -> int`, `heal_full() -> void`.

### 3.2 초기 6인 파티 (`PartyManager`)
- 게임 시작 시 코드에서 기본 6인 파티(예: 전사1, 전사2, 성기사, 도적, 마법사, 승려 — 각기 다른 `ATK`, `MHP`, `DEX` 수치로 턴 순서 차이를 체감할 수 있게 구성)를 초기화한다.
- 모든 멤버는 `chp == mhp` 상태로 시작한다.

### 3.3 적 몬스터 리소스 (`EnemyData extends Resource`, `class_name EnemyData`)
- Godot 인스펙터에서 새 `.tres` 리소스를 만들어 바로 몬스터를 추가할 수 있는 구조로 설계한다.
- `@export var id: String`
- `@export var display_name: String`
- `@export var mhp: int = 20`
- `@export var atk: int = 5`
- `@export var dex: int = 8`
- `@export var exp_reward: int = 25`
- `@export var sprite_texture: Texture2D` (투명 배경 PNG 연결)
- **기본 몬스터 2종 (`.tres` + 폴백)**:
  1. `slime.tres`: `display_name = "슬라임"`, `mhp = 18`, `atk = 4`, `dex = 6`, `exp_reward = 20`, 텍스처 경로 `res://assets/monsters/slime.png`
  2. `goblin.tres`: `display_name = "고블린"`, `mhp = 26`, `atk = 7`, `dex = 12`, `exp_reward = 35`, 텍스처 경로 `res://assets/monsters/goblin.png`
- `sprite_texture`가 비어 있거나 PNG 파일이 아직 폴더에 없더라도 에러 없이 `ColorRect` + 몬스터 이름 라벨로 폴백 표시한다.
- 전투 중 각 적은 `EnemyData` 원본을 직접 수정하지 않고 런타임 인스턴스(예: `EnemyInstance` 내부 클래스 또는 딕셔너리)로 복제해 개별 `chp`를 관리한다.

---

## 4. 전투 조우 트리거 (고정 + 인스펙터 관리형 랜덤)
1. **고정 조우 타일 (`EventManager`)**:
   - `map_data.gd`의 B1F 시작 지점 인근(예: `(3, 2)` 또는 `(4, 2)` 통로)에 `type: "encounter"`, `trigger: "on_interact"`, `once: false` 테스트 이벤트를 배치한다.
   - `data` 예시: `{ "enemies": ["slime", "goblin", "slime"] }` (최대 3체 지정 가능).
2. **랜덤 인카운터 (`PlayerController` 또는 `CombatManager`)**:
   - 인스펙터에 `@export var enable_random_encounter: bool = true` 및 `@export_range(0.0, 1.0, 0.01) var encounter_rate: float = 0.15`를 노출한다.
   - 통로/문 이동 완료 후 `on_enter` 이벤트가 발동하지 않았고 `enable_random_encounter == true`이면 `encounter_rate` 확률로 1~3체의 랜덤 몬스터 조합(`slime`, `goblin`)으로 전투를 개시한다.
3. 전투 시작 시 `GameState.set_mode(GameState.Mode.COMBAT)`으로 전환해 던전 이동 입력을 잠그고 `CombatUI`를 표시한다.

---

## 5. 턴제 전투 규칙 (`combat_manager.gd`)

### 5.1 라운드 흐름 (위저드리 정통 일괄 입력 방식)
1. **커맨드 입력 단계 (`INPUT_PHASE`)**:
   - 생존한 아군 1번~6번까지 순서대로 커맨드를 입력받는다(전투 불능 `chp <= 0` 멤버는 자동 건너뜀).
   - 커맨드 3종:
     - **공격 (`ATTACK`)**: 생존한 적(1~3체 중) 1체를 타겟으로 선택한다.
     - **방어 (`DEFEND`)**: 해당 라운드 동안 받는 피해를 절반(`maxi(1, atk / 2)`)으로 경감한다.
     - **도주 (`FLEE`)**: 라운드 내 실행 시 일정 확률(예: 60%)로 즉시 전투를 종료하고 던전 탐험(`Mode.EXPLORE`)으로 복귀한다.
   - 적(최대 3체)의 행동도 이 시점에 내부적으로 결정한다(생존 아군 중 무작위 1명 공격).
2. **행동 순서 결정 및 순차 실행 (`EXECUTE_PHASE`)**:
   - 파티 전원 입력이 끝나면 **생존한 아군 + 적 전체**를 `DEX` 내림차순으로 정렬한다(동점 시 랜덤 타이브레이커).
   - 정렬된 순서대로 행동을 하나씩 실행하며, 각 행동 사이에 `0.45초` 내외의 딜레이(`await get_tree().create_timer(...)`)를 두어 로그와 피드백을 눈으로 따라갈 수 있게 한다.
   - **단순 데미지 공식**: 명중/회피 계산 없이 확정 명중, 기본 피해는 공격자의 `ATK`(대상이 방어 중이면 `maxi(1, ATK / 2)`).
   - **자동 타겟 변경**: 아군이 지정한 타겟 적이 본인 차례 전에 이미 쓰러졌으면(`chp <= 0`), 남아 있는 생존 적 중 첫 번째(또는 무작위) 대상으로 자동 전환하여 공격한다.
   - 행동 중 모든 적이 전멸하거나 파티가 전멸, 또는 도주에 성공하면 즉시 남은 행동을 중단하고 전투 종료 단계로 넘어간다.
3. **라운드 종료**:
   - 모든 참가자의 행동이 끝나면 방어 상태를 초기화하고 다시 `INPUT_PHASE`로 돌아가 다음 턴 커맨드를 입력받는다.

### 5.2 전투 종료 처리
- **승리**: 격파한 적들의 `exp_reward` 합계를 생존한 아군 전원에게 동일하게 분배(또는 각자 지급)해 `exp`에 누적하고 로그 출력 후 `Mode.EXPLORE`로 복귀한다. (레벨업은 수행하지 않음)
- **도주 성공**: 경험치 없이 로그 출력 후 `Mode.EXPLORE`로 복귀한다.
- **파티 전멸**: `"파티가 전멸했습니다! 시작 지점으로 귀환합니다."` 로그를 출력한 뒤, `PartyManager.heal_all()`, `DungeonBuilder.build_floor(1)`(필요 시), `PlayerController.teleport_to(1, MapData.get_start_pos(1), MapData.get_start_facing(1))`로 B1F 시작 지점에 전원 HP 회복 상태로 복귀한다.

---

## 6. 임시 전투 UI 및 타격 피드백 (`combat_ui.gd`)

### 6.1 레이아웃 (3D 던전 배경 위 오버레이)
- 전투 중에도 뒤쪽 3D 던전 화면이 보이도록 투명 배경 오버레이로 `CombatUI`를 구성한다.
- **중앙 적 영역 (`HBoxContainer`)**:
  - 적 최대 3체를 가로로 나란히 배치한다. 각 적 슬롯은 `TextureRect`(투명 PNG, `TEXTURE_FILTER_NEAREST` 지원), 이름, HP 표시(`CHP/MHP` 또는 `ProgressBar`)로 구성한다.
  - 공격 타겟 선택 모드일 때 각 적 슬롯을 클릭(또는 `1/2/3` 키)해 타겟을 고를 수 있으며, 선택된 적에 테두리/하이라이트를 표시한다.
- **하단 파티 상태 바 (`HBoxContainer` 또는 2×3 `GridContainer`)**:
  - 6인 파티원의 이름, `HP (CHP/MHP)`, `EXP`, 현재 입력 차례 하이라이트, 사망(`DEAD`) 상태를 한눈에 표시한다.
- **커맨드 패널**:
  - 현재 입력 중인 캐릭터 이름과 함께 `[공격]`, `[방어]`, `[도주]` 버튼(및 이전 캐릭터로 되돌리기 `[취소]` 버튼 선택 제공)을 배치한다.
- 기존 하단 `MessageLogUI`와 겹치지 않도록 전투 UI와 로그창의 세로 영역을 깔끔하게 분리 배치한다.

### 6.2 코드 기반 타격 피드백
- **적 피격 시**: 해당 적 `TextureRect`를 짧은 흰색/붉은색 `modulate` 플래시 + 좌우 미세 흔들림(Tween, 약 0.18초)으로 연출하고, 쓰러지면 투명도(`modulate.a = 0.0` 또는 숨김)로 페이드아웃한다.
- **아군 피격 시**: 1인칭 카메라(`PlayerController`) 또는 전투 UI 루트에 짧은 화면 흔들림(Screen Shake) + 해당 아군 상태 패널 붉은색 플래시(Tween)를 재생한다.

---

## 7. 완료 검증 기준 및 작업 로그 저장
1. Godot 4에서 `F5` 실행 시 에러 없이 B1F에 진입하며, 고정 조우 타일 조사 또는 이동 중 랜덤 조우로 전투에 진입한다.
2. 전투 진입 시 3D 던전 위에 최대 3체의 적(슬라임/고블린)과 6인 파티 상태창, 커맨드 버튼이 겹침 없이 표시된다.
3. 6인 전원 커맨드 입력(공격 시 타겟 선택 포함) 후 아군+적이 `DEX` 순으로 순차 행동하며, 이미 쓰러진 타겟을 노린 아군은 남은 적으로 자동 전환된다.
4. 적 피격 플래시/흔들림과 아군 피격 화면 흔들림이 정상 동작하고, `slime.png`/`goblin.png`를 `res://assets/monsters/`에 넣으면 투명 배경 스프라이트가 즉시 표시된다.
5. 승리 시 경험치 누적 후 탐험 복귀, 도주 시 탐험 복귀, 전멸 시 B1F `(1, 1)`에서 전원 HP 회복 복귀가 정상 동작한다.
6. **작업 완료 후**: 추가·수정 파일 목록, 새 몬스터 `.tres` 리소스 등록 방법, 인스펙터 랜덤 인카운터 설정법, 테스트 경로를 `res://docs/SPEC_03_LOG.md`에 저장한다.
