# SPEC-03 구현 로그 (턴제 전투 프로토타입 및 캐릭터·몬스터 데이터 구조)

- **작성일**: 2026-11-23
- **기준 스펙**: `docs/spec_03_combat_prototype.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/character_data.gd` | 신규 | 아군 캐릭터 데이터 `Resource` (`id`, `display_name`, `level`, `exp`, `mhp`, `chp`, `atk`, `dex`, `is_alive`, `take_damage`, `heal_full`) |
| `res://scripts/data/enemy_data.gd` | 신규 | 적 몬스터 정의 `Resource` (`id`, `display_name`, `mhp`, `atk`, `dex`, `exp_reward`, `sprite_texture`, `fallback_texture_path`, `resolve_texture`) |
| `res://scripts/party_manager.gd` | 신규 | 초기 6인 파티 생성·보관, 생존/전멸 판정, 승리 시 경험치 지급(레벨업 제외), 전멸 시 전원 회복 |
| `res://scripts/combat/combat_manager.gd` | 신규 | 위저드리식 턴제 라운드 전투 상태 머신 (`INPUT_PHASE` 일괄 입력 → `DEX` 내림차순 정렬 → `EXECUTE_PHASE` 순차 실행 → 승패/도주/전멸 처리) |
| `res://scripts/combat/combat_ui.gd` | 신규 | 3D 던전 위 투명 오버레이 전투 UI (최대 3체 적 슬롯·타겟 선택·피격 플래시/흔들림, 커맨드 버튼, 하단 6인 파티 상태 바) |
| `res://resources/enemies/slime.tres` | 신규 | 슬라임 `EnemyData` (`mhp=18, atk=4, dex=6, exp_reward=20`, `res://assets/monsters/slime.png` 참조) |
| `res://resources/enemies/goblin.tres` | 신규 | 고블린 `EnemyData` (`mhp=26, atk=7, dex=12, exp_reward=35`, `res://assets/monsters/goblin.png` 참조) |
| `res://assets/monsters/` | 폴더 확인 | 투명 배경 몬스터 PNG(`slime.png`, `goblin.png`) 보관 폴더 |
| `res://scripts/event_manager.gd` | 수정 | `"encounter"` 이벤트 타입을 `CombatManager.start_combat()`으로 연결 |
| `res://scripts/map_data.gd` | 수정 | B1F 시작 지점 인근 `(1, 2)`에 고정 조우 테스트 타일(`b1f_encounter_test_01`: 슬라임·고블린·슬라임) 추가 |
| `res://scripts/player_controller.gd` | 수정 | 이동 완료 후 랜덤 인카운터 판정(`enable_random_encounter`, `encounter_rate`) 및 `play_screen_shake()` 공용 화면 흔들림 메서드 추가 |
| `res://scenes/main.tscn` | 수정 | `PartyManager`, `CombatManager`, `DebugHUD/CombatUI` 노드 배치 및 참조 연결 |
| `res://docs/SPEC_03_LOG.md` | 신규 | 구현 요약, 몬스터 리소스 등록법, 랜덤 인카운터 설정법, 테스트 경로 기록 |

---

## 2. 초기 6인 파티 구성 (`PartyManager`)

턴 순서(`DEX`) 차이를 체감할 수 있도록 6인의 스탯을 다르게 구성했으며, 전원 `chp == mhp`, `level == 1`, `exp == 0`으로 시작합니다.

| 슬롯 | ID | 이름 | MHP | ATK | DEX |
| :---: | :--- | :--- | :---: | :---: | :---: |
| 1 | `fighter_1` | 전사1 | 42 | 10 | 9 |
| 2 | `fighter_2` | 전사2 | 38 | 9 | 11 |
| 3 | `paladin` | 성기사 | 48 | 8 | 7 |
| 4 | `rogue` | 도적 | 30 | 9 | 15 |
| 5 | `mage` | 마법사 | 24 | 11 | 10 |
| 6 | `priest` | 승려 | 32 | 6 | 8 |

---

## 3. 새 몬스터 `.tres` 리소스 등록 방법

1. 투명 배경 PNG 이미지를 `res://assets/monsters/<몬스터id>.png`에 배치합니다(없어도 단색 사각형 + 이름 라벨로 자동 폴백됨).
2. Godot 에디터 파일시스템에서 `res://resources/enemies/` 폴더 우클릭 → **새로 만들기 → 리소스...** → `EnemyData`를 선택해 `<몬스터id>.tres`를 생성합니다.
3. 인스펙터에서 필드를 입력합니다.
   - `id`: 고유 문자열 키 (예: `"skeleton"`) — 이벤트의 `"enemies": ["skeleton"]`에서 참조
   - `display_name`: 화면 및 로그 표시 이름 (예: `"스켈레톤"`)
   - `mhp`, `atk`, `dex`, `exp_reward`: 기본 전투 수치 및 경험치 보상
   - `sprite_texture`: PNG 파일을 직접 드래그해 연결하거나, 비워 두고 `fallback_texture_path`에 `"res://assets/monsters/skeleton.png"` 입력
   - `fallback_color`: 이미지가 없을 때 표시할 폴백 색상
4. `CombatManager`는 시작 시 `res://resources/enemies/` 폴더의 모든 `.tres`를 자동 스캔해 등록하므로 **코드 수정 없이** 고정 조우(`MapData.FLOORS[층]["events"]`) 및 랜덤 인카운터 풀에 바로 포함됩니다.
   - 특정 몬스터를 인스펙터에서 수동 우선 등록하려면 `Main/CombatManager`의 `Enemy Resources` 배열에 `.tres`를 추가할 수도 있습니다.

---

## 4. 인스펙터 랜덤 인카운터 및 전투 설정 방법

- **랜덤 인카운터 설정 (`Main/PlayerController` 인스펙터)**:
  - `Enable Random Encounter` (`bool`, 기본 `true`): 이동 중 랜덤 조우 활성화/비활성화.
  - `Encounter Rate` (`float`, `0.0 ~ 1.0`, 기본 `0.15`): 통로/문 이동 완료 후 `on_enter` 이벤트가 발동하지 않았을 때 전투가 발생할 확률(기본 15%).
- **전투 연출/도주 설정 (`Main/CombatManager` 인스펙터)**:
  - `Flee Chance` (`float`, 기본 `0.60`): 도주 커맨드 성공 확률(기본 60%).
  - `Action Delay` (`float`, 기본 `0.45`): 라운드 실행 시 각 행동 사이의 대기 시간(초).
- **스프라이트 필터 (`Main/DebugHUD/CombatUI` 인스펙터)**:
  - `Use Pixel Filter` (`bool`, 기본 `true`): `TEXTURE_FILTER_NEAREST` / `TEXTURE_FILTER_LINEAR` 전환.

---

## 5. 테스트 경로 및 조작 가이드

1. **고정 조우 테스트 (B1F 시작 지점 바로 옆)**:
   - 게임 시작 위치 `B1F (1, 1) DIR: E`에서 **`D` 키로 오른쪽 1회 회전(남쪽 `DIR: S`)**하면 바로 앞 `(1, 2)` 바닥에 초록색 이벤트 표식이 보입니다.
   - **`E` 또는 `Space`**를 누르면 `["slime", "goblin", "slime"]` 3체와의 고정 전투가 즉시 시작됩니다(`once: false`이므로 반복 테스트 가능).
2. **전투 커맨드 입력**:
   - 생존한 아군 1번~6번 순서대로 `[공격]`, `[방어]`, `[도주]`, `[취소]` 버튼으로 입력합니다.
   - `[공격]` 선택 후 적 슬롯을 **마우스 클릭**하거나 키보드 **`1` / `2` / `3`** 키로 타겟을 지정합니다(`ESC`로 타겟 선택 취소 또는 이전 파티원 커맨드 취소).
   - 6인 전원 입력이 끝나면 `DEX` 순으로 순차 실행되며, 먼저 쓰러진 적을 노린 아군은 남은 생존 적으로 자동 타겟 전환됩니다.
3. **랜덤 인카운터 테스트**:
   - B1F/B2F 통로를 이동(`W`/`S`)하면 `on_enter` 이벤트가 없는 타일에서 설정된 확률(`encounter_rate`)로 1~3체의 랜덤 전투가 시작됩니다.
4. **승리 / 도주 / 전멸 확인**:
   - **승리**: 격파한 적들의 `exp_reward` 합계가 생존 파티원에게 분배·누적되고 탐험 모드로 복귀합니다.
   - **도주**: 경험치 없이 즉시 탐험 모드로 복귀합니다.
   - **전멸**: `"파티가 전멸했습니다! 시작 지점으로 귀환합니다."` 로그 후 전원 HP가 최대치로 회복되며 B1F `(1, 1)`로 귀환합니다.

---

## 6. 검증 결과 (`Godot v4.7.2-stable` headless)
- `--import` 및 `main.tscn` 로드 시 경고·에러 없음, 전체 전역 클래스 및 `slime.tres`/`goblin.tres`/`slime.png`/`goblin.png` 정상 로드 확인.
- 고정 조우 진입, UI 타겟 선택(`1~3` 키)·취소, 사망 아군 입력 스킵, 자동 타겟 전환 및 승리 경험치 지급(레벨업 미수행), 방어 피해 반감(`ATK 7 → 3`), 도주(0 EXP 복귀), B2F 전멸 시 B1F `(1, 1)` 귀환 및 전원 HP 회복, 랜덤 인카운터 ON/OFF 판정, PNG 부재 시 `ColorRect` 폴백 렌더링, 원본 `.tres` 불변성 검증 테스트를 모두 통과했습니다.
