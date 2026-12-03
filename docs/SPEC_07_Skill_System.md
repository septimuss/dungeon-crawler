# [SPEC-07] 데이터 주도 스킬·마법 시스템 (`SkillData`) 및 MP 도입

## 1. 작업 개요 및 전제
- **목표**: 스킬을 코드에 하드코딩하지 않고 `SkillData` 리소스(`.tres`)로 등록·확장할 수 있는 기초 스킬 시스템과 캐릭터 `MP`를 도입한다.
- **기존 구조 유지**: `SPEC-06` / `SPEC-06.1`의 전투 화면(조우 배너, 전투 배경, 우측 하단 밀착 스탠딩, 하단 6인 Face+HP Bar, 좌상단 간략 배틀 로그)과 통일된 키보드 조작(`Enter` 확인 / `Space` 취소 / 방향키·WASD 커서)을 유지한다.
- **범위 제한**:
  - 스킬 효과 타입은 `DAMAGE`, `HEAL` 2종만 구현한다(버프·디버프, 상태이상, 속성 상성, 전열·후열 사거리 제한, 탐험 중 스킬 사용은 추후 확장).
  - 명중/크리티컬 판정 없이 확정 적용한다.

## 2. 추가 및 수정 파일 구조

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/skill_data.gd` | 신규 | 스킬 정의 `Resource` (`id`, `display_name`, `mp_cost`, `effect_type`, `target_type`, `power`, `description`) |
| `res://resources/skills/power_strike.tres` | 신규 | `강타` (`mp_cost=3`, `DAMAGE`, `ENEMY_SINGLE`, `power=18`) |
| `res://resources/skills/fireball.tres` | 신규 | `파이어볼` (`mp_cost=5`, `DAMAGE`, `ENEMY_ALL`, `power=14`) |
| `res://resources/skills/heal.tres` | 신규 | `치유` (`mp_cost=4`, `HEAL`, `ALLY_SINGLE`, `power=20`) |
| `res://resources/skills/party_heal.tres` | 신규 | `전체 치유` (`mp_cost=8`, `HEAL`, `ALLY_ALL`, `power=14`) |
| `res://scripts/data/character_data.gd` | 수정 | `mmp`, `cmp`, `skills: Array[SkillData]` 추가, 레벨업 시 고정 `mmp += 3` / `cmp = mmp`, `to_dict`/`from_dict` 하위 호환 직렬화 |
| `res://scripts/party_manager.gd` | 수정 | 초기 6인 파티에 `mmp`/`cmp` 및 기본 `.tres` 스킬 배정, 여관 회복/부활 시 `cmp = mmp` 복원 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `SKILL` 커맨드 추가, 실행 시 MP 차감 및 `match skill.effect_type:` (`DAMAGE` / `HEAL`) 처리, 자동 타겟 전환 및 간략 배틀 로그 출력 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 좌측 커맨드에 `[스킬]` 버튼 추가, 스킬 선택 서브 메뉴(`SKILL_SELECT`), 아군 단일 타겟 선택(`ALLY_TARGETING`), 아군 회복 초록 플래시 피드백 |
| `res://scripts/town/town_ui.gd` | 수정 | 마을 파티 카드에 `MP (CMP/MMP)` 표기 추가 |
| `res://docs/SPEC_07_LOG.md` | 신규 | 작업 완료 후 구현 요약, 새 스킬 `.tres` 추가 가이드, 검증 결과 자동 기록 |

## 3. 데이터 구조 (`skill_data.gd`, `character_data.gd`)

### 3.1 `SkillData` (`class_name SkillData extends Resource`)
- `enum EffectType { DAMAGE, HEAL }`
- `enum TargetType { ENEMY_SINGLE, ENEMY_ALL, ALLY_SINGLE, ALLY_ALL }`
- `@export var id: String = ""`
- `@export var display_name: String = ""`
- `@export var mp_cost: int = 3`
- `@export var effect_type: EffectType = EffectType.DAMAGE`
- `@export var target_type: TargetType = TargetType.ENEMY_SINGLE`
- `@export var power: int = 12`
- `@export var description: String = ""`

### 3.2 `CharacterData` 확장 및 초기 6인 배정 (`party_manager.gd`)
- `CharacterData`에 `@export var mmp: int = 0`, `@export var cmp: int = 0`, `@export var skills: Array[SkillData] = []` 추가.
- `apply_level_up()` 시 `mmp > 0`이면 `mmp += 3`, `cmp = mmp` 적용.
- `from_dict()`에서 기존 `save.json`에 `mmp`/`cmp` 키가 없더라도 에러 없이 기본값(`mmp`, `cmp = mmp`)으로 복원되도록 하위 호환을 보장한다.
- 초기 6인 파티 기본 MP 및 스킬 배정:
  - `fighter_1`(전사1), `fighter_2`(전사2), `rogue`(도적): `mmp = 6`, `[power_strike.tres]`
  - `paladin`(성기사): `mmp = 10`, `[power_strike.tres, heal.tres]`
  - `mage`(마법사): `mmp = 16`, `[fireball.tres]`
  - `priest`(승려): `mmp = 16`, `[heal.tres, party_heal.tres]`

## 4. 전투 커맨드·타겟팅·실행 규칙 (`combat_manager.gd`, `combat_ui.gd`)

### 4.1 커맨드 및 스킬 선택 UI
- `COMMAND` 좌측 세로 버튼 구성을 `[공격]`, `[스킬]`, `[방어]`, `[도주]`, `[취소]`로 확장한다.
- 보유 스킬이 없는 캐릭터는 `[스킬]` 버튼을 비활성(`disabled`) 처리한다.
- `[스킬]` 선택 시 좌측 커맨드 영역을 스킬 목록(`스킬명 (MP X)`)으로 전환하고, 현재 캐릭터의 남은 `MP (CMP/MMP)`를 함께 표시한다.
- `cmp < skill.mp_cost`인 스킬은 비활성화하고, `↑`/`↓`(`W`/`S`) 이동 · `Enter` 선택 · `Space` 취소(`COMMAND` 복귀)로 조작한다.

### 4.2 `target_type`별 타겟팅 분기
- `ENEMY_SINGLE`: 기존 적 타겟 선택(`TARGETING` — 적 상단 커서 + 우상단 적 이름) 화면으로 이동.
- `ALLY_SINGLE`: 하단 6인 파티 바에서 `←`/`→`(`A`/`D`)로 **생존한 아군** 선택(선택 슬롯 강조 테두리 + 우상단 아군 이름 표시), `Enter` 확정, `Space` 취소(스킬 목록 복귀).
- `ENEMY_ALL` / `ALLY_ALL`: 별도 개별 선택 없이 즉시 해당 캐릭터의 커맨드를 확정하고 다음 파티원으로 이동.

### 4.3 `EXECUTE_PHASE` 실행 및 간략 배틀 로그
- 행동 시점에 `cmp < skill.mp_cost`이면 `"MP 부족"` 로그 출력 후 스킵.
- `cmp -= skill.mp_cost` 차감 후 `match skill.effect_type:` 분기 실행:
  - `DAMAGE`:
    - `ENEMY_SINGLE`: 지정 적이 이미 사망했으면 남은 생존 적으로 자동 타겟 전환 후 `power` 피해 + 적 피격 플래시/흔들림.
    - `ENEMY_ALL`: 생존한 모든 적에게 `power` 피해 + 전체 적 피격 플래시/흔들림.
  - `HEAL`:
    - `ALLY_SINGLE` / `ALLY_ALL`: 생존 아군(`chp > 0`)의 `chp = mini(mhp, chp + power)` 회복 + 해당 파티 카드 초록색 플래시 피드백.
- **좌상단 간략 배틀 로그 (SPEC-06 형식 유지)**:
  - 1줄: 행동자 이름 (예: `마법사` / `승려`)
  - 2줄: 스킬명 (예: `파이어볼` / `치유`)
  - 3줄: 결과 수치 (예: `14 데미지` / `전원 14 데미지` / `전사1 20 회복`)
  - 4줄 (사망 발생 시에만): `<대상 이름> 사망`

## 5. 완료 검증 기준 및 작업 로그 저장
1. 전투 중 `[스킬]` 선택 시 캐릭터별 보유 스킬과 `MP` 비용이 표시되며, MP 부족 스킬은 선택할 수 없다.
2. `강타`(적 단일 + 자동 타겟 전환), `파이어볼`(적 전체 피해), `치유`(아군 단일 선택 + 회복), `전체 치유`(아군 전체 회복) 4종이 모두 `SkillData` 리소스로 동작하고 MP가 정확히 차감된다.
3. 좌상단 간략 배틀 로그에 스킬명·데미지/회복량·사망 여부가 깔끔하게 출력된다.
4. 마을 여관 숙박 시 HP와 함께 MP(`cmp = mmp`)도 완전 회복되며, 레벨업 시 `mmp` 증가가 정상 반영된다.
5. 기존 `save.json` 불러오기 및 신규 저장/불러오기 시 `mmp`/`cmp`가 손실 없이 복원된다.
6. **작업 완료 후**: 추가·수정 파일 목록, 새 스킬 `.tres` 제작 가이드, 테스트 결과를 `res://docs/SPEC_07_LOG.md`에 저장한다.