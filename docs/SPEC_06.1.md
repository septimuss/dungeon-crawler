# [SPEC-06.1] 전투 화면 캐릭터 스탠딩 UI 크기 확대 및 화면 하단 기준 정렬

## 1. 작업 개요
- **대상 파일**: `res://scripts/combat/combat_ui.gd` (및 필요 시 `res://scenes/main.tscn`)
- **목표**: `COMMAND` 단계에서 화면 우측에 표시되는 캐릭터 스탠딩 일러스트가 하단 파티 바 위에 작게 떠 보이는 문제를 수정하고, **화면 높이의 약 90% 크기로 확대하여 화면 최하단(`anchor_bottom = 1.0`) 기준으로 밀착 정렬**한다.

## 2. 레이아웃 및 정렬 규칙

### 2.1 Z-Order (레이어 표시 순서)
스탠딩 일러스트 하단이 자연스럽게 파티 바 뒤로 가려지도록 노드 계층(또는 `z_index`)을 아래 순서로 배치한다:
1. `BattleBackground` (전투 배경)
2. `EnemyContainer` (몬스터 스프라이트)
3. **`StandingContainer` / `StandingTextureRect` (캐릭터 스탠딩 일러스트)** — 몬스터보다 앞에 표시
4. `PartyBar` (하단 6인 파티 바), `CommandPanel`, `TopNameBar` — 스탠딩보다 앞에 표시

### 2.2 크기 확대 및 화면 최하단 밀착 정렬
- **배치 영역**: 화면 우측, **화면 최하단 기준**으로 배치한다 (`anchor_bottom = 1.0`, `offset_bottom = 0.0`).
- **크기**: 기본 표시 높이를 뷰포트 높이의 약 **88% ~ 92%** 수준으로 크게 키운다 (`anchor_top = 0.08`, `anchor_bottom = 1.0`, `anchor_left = 0.54`, `anchor_right = 1.0`).
- **하단 기준 정렬 보장 (공중에 뜨지 않도록 처리)**:
  - `TextureRect`에 `STRETCH_KEEP_ASPECT_CENTERED`만 쓰면 이미지 비율에 따라 아래쪽에 빈 여백이 생길 수 있으므로, 아래 방식 중 하나로 **이미지 바닥면이 항상 화면 최하단에 붙도록** 구현한다:
    - **권장 방식**: 우측 영역에 하단 정렬 `VBoxContainer` (`alignment = BoxContainer.ALIGNMENT_END`, `anchor_top = 0.06`, `anchor_bottom = 1.0`, `anchor_left = 0.56`, `anchor_right = 0.99`)를 두고, 그 안에 `StandingTextureRect`를 `expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL`, `stretch_mode = TextureRect.STRETCH_KEEP_ASPECT`, `size_flags_vertical = Control.SIZE_SHRINK_END`로 배치한다.
    - 또는 텍스처 로드 시 `texture.get_size()` 비율을 계산해 목표 높이(`viewport_height * standing_height_ratio`)에 맞춘 크기로 `custom_minimum_size`를 설정하고 `anchor_bottom = 1.0`, `grow_vertical = GROW_DIRECTION_BEGIN`으로 하단 고정한다.
- **클리핑 및 마우스 통과**:
  - `StandingTextureRect.mouse_filter = Control.MOUSE_FILTER_IGNORE`로 설정해 뒤쪽/주변 UI 클릭을 방해하지 않게 한다.
  - 기존 폴백 박스(스탠딩 이미지가 없을 때)도 동일한 우측 하단 영역에 표시한다.

### 2.3 인스펙터 미세 조정 파라미터 노출 (`@export`)
Godot 에디터에서 바로 비율을 조절할 수 있도록 `CombatUI`에 아래 프로퍼티를 노출한다:
- `@export_range(0.4, 1.1, 0.02) var standing_height_ratio: float = 0.90` (화면 높이 대비 스탠딩 높이 비율)
- `@export var standing_right_margin: float = 16.0` (우측 끝 여백 px)
- `@export var standing_bottom_offset: float = 0.0` (화면 최하단 기준 세로 미세 오프셋 px, 양수면 아래로 더 내림)

## 3. 완료 검증 기준
1. `COMMAND` 단계 진입 시 캐릭터 스탠딩 일러스트가 화면 우측에 크게 표시되며, 허리/하단 절단면이 공중에 뜨지 않고 **화면 최하단 파티 바 뒤로 자연스럽게 가려진다**.
2. 스탠딩 일러스트가 우측 몬스터보다 앞 레이어에 그려지고, 하단 6인 파티 바와 좌측 커맨드 패널보다는 뒤 레이어에 그려진다.
3. 해상도(창 크기)를 변경해도 스탠딩의 하단 밀착 정렬과 종횡비가 깨지지 않는다.
4. `TARGETING` 및 `EXECUTE_PHASE`에서는 기존대로 스탠딩 일러스트가 숨겨진다.