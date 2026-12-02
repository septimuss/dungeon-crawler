# SPEC-06 구현 로그 (전투 화면 분리, 레퍼런스 기반 전투 UI 리워크 및 에셋 연결)

- **작성일**: 2026-12-02
- **기준 스펙**: `docs/SPEC_06_Combat_UI_Rework.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/character_data.gd` | 수정 | `standing_texture`, `face_texture`, `standing_texture_path`, `face_texture_path` 및 `get_default_standing_path()`, `get_default_face_path()`, `resolve_standing_texture()`, `resolve_face_texture()` 추가 (`from_dict()` 세이브 복원 시에도 기본 경로 자동 연결) |
| `res://scripts/party_manager.gd` | 수정 | 초기 6인 파티 생성(`_create_member`) 시 캐릭터 ID 기준 `res://assets/characters/` 스탠딩·페이스 경로 자동 설정 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `Phase.ENCOUNTER_INTRO` 단계 및 `@export var encounter_banner_duration = 1.0`, `log_line_delay = 0.25` 추가. `encounter_intro_started`, `battle_log_cleared`, `battle_log_line` 시그널 및 행동자별 1줄 순차 간략 로그(행동자 → 행동/무기/마법명 → 데미지/결과 → 사망 시 `<대상> 사망`)와 종료 요약 출력 구현 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 4단계 정통 DRPG 전투 화면 전면 리워크 (조우 배너 / 바이옴별 전투 배경 + 대형 몬스터 / 좌측 세로 커맨드 + 우측 스탠딩 / 상단 `▼` 바운스 타겟 커서 + 우상단 적 이름 / 좌상단 간략 배틀 로그 / 하단 6인 Face+현재 HP+HP Bar). AC·EXP·적 대열 아이콘·중하단 안내 바 제외 준수 |
| `res://scripts/automap_ui.gd` | 수정 | `Mode.COMBAT` 진입 시 오토맵(`AutoMapUI`) 자동 숨김 및 `M` 키 토글 차단, 전투 종료 후 탐험 복귀 시 자동 복원 |
| `res://scripts/player_controller.gd` | 수정 | `Mode.COMBAT` 진입 시 탐험용 `StatusLabel` 및 기존 하단 `MessageLogUI` 자동 숨김, 탐험 복귀 시 자동 복원 |
| `res://assets/characters/` | 폴더 생성 | 아군 캐릭터 스탠딩(`<id>_standing.png`) 및 페이스(`<id>_face.png`) PNG 배치 폴더 생성 |
| `res://docs/SPEC_06_LOG.md` | 신규 | 구현 요약, 에셋 파일명 규약, 4단계 전투 UI 상태 흐름 및 검증 결과 기록 |

---

## 2. 에셋 파일명 규약 및 폴백 규칙

이미지가 없어도 에러 없이 폴백 UI로 정상 동작하며, 지정 경로에 PNG를 배치하면 코드 수정 없이 즉시 자동 반영됩니다.

### 2.1 전투 배경 (`res://assets/backgrounds/`)
- 현재 층의 바이옴(`MapData.get_floor_biome(floor_id)`)에 따라 `battle_<biome>.png`를 우선 탐색합니다.
  - 실내 던전 (`dungeon`): `res://assets/backgrounds/battle_dungeon.png`
  - 야외 숲 (`forest`): `res://assets/backgrounds/battle_forest.png`
  - 추후 신규 바이옴(예: `desert`): `res://assets/backgrounds/battle_desert.png`
- 우선순위: `battle_<biome>.png` → `CombatUI.default_battle_bg`(인스펙터 지정) → 단색 폴백(`Color(0.06, 0.05, 0.08)`).
- 표시 방식: 화면 전체 `STRETCH_KEEP_ASPECT_COVERED`로 3D 던전 뷰를 완전히 가립니다.

### 2.2 아군 캐릭터 스탠딩 & 페이스 (`res://assets/characters/`)
- 인스펙터의 `CharacterData.standing_texture` / `face_texture`가 비어 있으면 캐릭터 `id` 기준으로 아래 경로를 자동 조회합니다.

| 캐릭터 | `id` | 스탠딩 파일명 (`StandingPanel`) | 페이스 파일명 (`PartyStatusBar`) |
| :--- | :--- | :--- | :--- |
| 전사1 | `fighter_1` | `res://assets/characters/fighter_1_standing.png` | `res://assets/characters/fighter_1_face.png` |
| 전사2 | `fighter_2` | `res://assets/characters/fighter_2_standing.png` | `res://assets/characters/fighter_2_face.png` |
| 성기사 | `paladin` | `res://assets/characters/paladin_standing.png` | `res://assets/characters/paladin_face.png` |
| 도적 | `rogue` | `res://assets/characters/rogue_standing.png` | `res://assets/characters/rogue_face.png` |
| 마법사 | `mage` | `res://assets/characters/mage_standing.png` | `res://assets/characters/mage_face.png` |
| 승려 | `priest` | `res://assets/characters/priest_standing.png` | `res://assets/characters/priest_face.png` |

- 폴백: 파일이 없을 경우 반투명 다크 프레임 + 캐릭터 이니셜/이름 라벨로 자동 대체됩니다.

---

## 3. 전투 화면 4단계 상태 흐름

| 단계 | `CombatManager.Phase` | 화면 구성 및 동작 |
| :--- | :--- | :--- |
| **1. `ENCOUNTER`** | `ENCOUNTER_INTRO` | 3D 던전 탐험 화면 위에 가로 조우 배너(`"적과 조우했습니다!"`) + 하단 6인 파티 바 표시. `AutoMapUI`·`StatusLabel`·`MessageLogUI` 숨김 및 모든 입력 차단. `encounter_banner_duration`(기본 `1.0`초) 후 별도 전투 화면(`COMMAND`)으로 자동 전환. |
| **2. `COMMAND`** | `INPUT_PHASE` (비타겟) | 별도 전투 배경 + 중앙 대형 몬스터(최대 3체) + 좌상단 행동 캐릭터 이름 + 좌측 세로 4커맨드(`[공격]`, `[방어]`, `[도주]`, `[취소]`) + 우측 캐릭터 스탠딩 + 하단 6인 Face/현재 HP/HP Bar. `↑`/`↓`(`W`/`S`) 이동, `Enter` 확정, `Space` 이전 파티원 복귀. 캐릭터 변경 시 이름·스탠딩·하단 하이라이트 즉시 교체. |
| **3. `TARGETING`** | `INPUT_PHASE` (타겟 선택) | `[공격]` 확정 시 커맨드 패널·우측 스탠딩 숨김. 좌상단 행동 캐릭터 이름 유지, 우상단 대상 적 이름 표시, 선택된 생존 적 상단 중앙에 바운스 `▼` 커서 표시. `←`/`→`(`A`/`D`)로 생존 적 순환(숫자키 `1~3` 및 마우스 클릭 병행), `Enter` 확정, `Space` 취소(`COMMAND` 복귀). |
| **4. `BATTLE LOG`** | `EXECUTE_PHASE` / `ENDING` | 입력·타겟·스탠딩 패널 모두 숨김. 좌상단 소형 다크 로그창에 행동자별로 이전 로그를 비우고 `행동자 이름 → 행동/무기/마법명 → 데미지/결과 → (사망 시) <대상> 사망`을 1줄씩 순차 출력. 종료 시 결과 요약(`전투 승리! EXP +N, M GOLD` 등)을 짧게 표시한 뒤 탐험/마을로 복귀하며 탐험 HUD·오토맵 자동 복원. |

---

## 4. 검증 결과 (`Godot v4.7.2-stable`)

- **SPEC-06 자동화 검증 (`--headless`)**: **62 / 62 항목 통과 (0 failed)**
  - `CharacterData` 스탠딩·페이스 경로 및 `from_dict` 세이브 호환 확인.
  - `ENCOUNTER_INTRO` 3D 배경 위 조우 배너 표시, `AutoMapUI`/`StatusLabel`/`MessageLogUI` 숨김, `M` 키 및 입력 차단, 지정 시간 후 `INPUT_PHASE` 자동 전환 검증.
  - `COMMAND` 좌상단 캐릭터 이름, 4커맨드 스택, 우측 스탠딩 전환/취소 복귀, 하단 6인 파티 카드(AC·EXP 미표시) 검증.
  - `TARGETING` 커맨드·스탠딩 숨김, `←`/`→` 이동에 따른 상단 `▼` 커서 및 우상단 대상 이름 실시간 갱신, `Space` 복귀 검증.
  - `EXECUTE_PHASE` 좌상단 간략 배틀 로그 4줄 순차 출력(`전사1 → 롱소드 → N 데미지 → 슬라임 사망`) 및 승리 요약(`전투 승리! EXP +..., ... GOLD`) 출력, 전투 종료 후 탐험 HUD/오토맵 복원 검증.
  - 배경·스탠딩·페이스 누락 폴백 및 임시 PNG 배치 시 즉시 자동 로드 확인.
- **SPEC-05 회귀 검증 (`--headless`)**: **71 / 71 항목 통과 (0 failed)**
- **실렌더링 시각 확인 (Forward+ D3D12)**: 4단계(`ENCOUNTER`, `COMMAND`, `TARGETING`, `BATTLE LOG`) 렌더링 캡처로 레이아웃·겹침 없음·HP 색상 및 사망 어둡게 처리 확인 완료.
