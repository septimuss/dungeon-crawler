# SPEC-04.5 구현 로그 (마을 배경 리소스 및 전체 UI 키보드 조작 통일)

- **작성일**: 2026-11-23
- **기준 스펙**: `docs/spec_04_5_ui_polish.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑)

---

## 1. 수정된 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://project.godot` | 수정 | `ui_accept`를 `Enter`/`KP_Enter` 전용으로 분리, `ui_select`에서 `Space` 제거(포커스 버튼 오작동 방지), `ui_cancel_action`(`Space`/`Escape`) 등록 |
| `res://assets/backgrounds/` | 폴더 확인 | 마을 배경 이미지(`town_bg.png`) 보관 폴더 확인 및 자동 로딩 연동 |
| `res://scripts/town/town_ui.gd` | 수정 | `@export var background_texture: Texture2D` 및 `town_bg.png`/`.jpg`/`.webp` 자동 로딩(`EXPAND_IGNORE_SIZE`, `STRETCH_KEEP_ASPECT_COVERED`), 반투명 딤(dim) 레이어, 단색 폴백(`Color(0.08, 0.09, 0.12)`), 방향키/WASD 커서 이동(비활성 버튼 자동 건너뜀) + `Enter` 확인 + `Space` 취소(초기화 팝업 포함) 구현 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 커맨드 및 적 타겟 선택을 방향키/WASD 커서 이동 + `Enter` 확인 + `Space` 취소(타겟 선택 취소 → 이전 파티원 커맨드 취소)로 통일, 생존 적만 순환하는 타겟 하이라이트 및 `EXECUTE_PHASE` 중복 입력 차단 |
| `res://docs/SPEC_04_5_LOG.md` | 신규 | 수정 파일 목록 및 통일된 키보드 조작표 기록 |

---

## 2. 마을 배경 리소스 적용 규칙 (`TownUI`)

1. `Main/DebugHUD/TownUI` 인스펙터의 `Background Texture`에 이미지를 직접 지정하면 최우선 적용됩니다.
2. 비어 있으면 `res://assets/backgrounds/town_bg.png` → `.jpg` → `.webp` 순으로 자동 탐색해 최하단 `TextureRect` (`EXPAND_IGNORE_SIZE`, `STRETCH_KEEP_ASPECT_COVERED`)에 표시합니다.
3. 배경 이미지 위에 반투명 어두운 `ColorRect` 딤 레이어(`Color(0.04, 0.05, 0.08, 0.62)`)를 겹쳐 파티 카드와 버튼 가독성을 확보했습니다.
4. 이미지가 없어도 에러 없이 어두운 단색 배경(`Color(0.08, 0.09, 0.12)`)으로 폴백 렌더링합니다.

---

## 3. 통일된 전체 키보드 조작표 (마우스 클릭 병행 지원)

### 3.1 마을 화면 (`Mode.TOWN`)

| 키 | 동작 |
| :---: | :--- |
| `←` / `→` / `↑` / `↓` 또는 `W` / `A` / `S` / `D` | `[던전으로 출발]`, `[여관 숙박]`, `[저장하기]`, `[불러오기]`, `[새 게임 (초기화)]` 순환 이동 (비활성 버튼 자동 건너뜀) |
| `Enter` (`KP_Enter`) | 현재 포커스된 버튼 실행 (초기화 확인 팝업에서는 초기화 확정) |
| `Space` / `Escape` | 초기화 확인 팝업 취소·닫기 (최상위 화면에서는 확인으로 오작동하지 않고 안전 소비) |

### 3.2 전투 화면 (`Mode.COMBAT`)

| 단계 | 키 | 동작 |
| :---: | :---: | :--- |
| **커맨드 선택** | `←` / `→` / `↑` / `↓` 또는 `W` / `A` / `S` / `D` | `[공격]`, `[방어]`, `[도주]`, `[취소]` 사이 이동 (비활성 버튼 자동 건너뜀) |
| **커맨드 선택** | `Enter` (`KP_Enter`) | 현재 커서 커맨드 확정 (`[공격]` 시 적 타겟 선택 진입) |
| **커맨드 선택** | `Space` / `Escape` | 이전 파티원 커맨드 입력으로 되돌아가기 (1번 캐릭터일 때는 무동작) |
| **적 타겟 선택** | `←` / `→` / `↑` / `↓` 또는 `W` / `A` / `S` / `D` | 생존한 적 슬롯만 순환 이동하며 `▶ [N] ◀` 테두리 하이라이트 갱신 |
| **적 타겟 선택** | `Enter` (`KP_Enter`) | 현재 하이라이트된 적을 공격 타겟으로 확정 |
| **적 타겟 선택** | `Space` / `Escape` | 타겟 선택 취소 후 해당 캐릭터 커맨드 선택(`[공격]`)으로 복귀 |
| **적 타겟 선택** | `1` / `2` / `3` (숫자키 보조) | 해당 슬롯의 생존 적을 즉시 타겟으로 확정 |
| **라운드 실행 중** | 전체 UI 제어 키 | 무시·소비하여 중복 입력 방지 |

### 3.3 던전 탐험 (`Mode.EXPLORE` — 기존 유지)

| 키 | 동작 |
| :---: | :--- |
| `W` / `S` (또는 `↑` / `↓`) | 전진 / 후진 |
| `A` / `D` (또는 `←` / `→`) | 좌 / 우 90° 회전 |
| `E` / `Space` | 상호작용 (현재 타일 → 앞 타일 → 앞 문 열기) |
| `M` | 우상단 오토맵 표시/숨김 토글 |

---

## 4. 검증 결과 (`Godot v4.7.2-stable` headless)
- `ui_accept`(Enter 전용), `ui_select`(Space 제거), `ui_cancel_action`(Space/Escape), `interact`(E/Space 유지) 입력 매핑 확인.
- `res://assets/backgrounds/town_bg.png` 자동 로드, `EXPAND_IGNORE_SIZE` + `STRETCH_KEEP_ASPECT_COVERED`, 딤 레이어 및 폴백 색상 검증.
- 마을 화면에서 마우스 없이 방향키/WASD + `Enter`만으로 여관·저장·불러오기·출발 실행, 비활성 `[불러오기]` 자동 스킵, `Space` 오작동 방지 및 초기화 팝업 `Space` 취소 검증.
- 전투 화면에서 `[공격]` 자동 포커스 → `Enter` 타겟 선택 → 방향키/WASD 생존 적 순환(사망 적 자동 스킵) → `Space` 타겟 취소 → `Enter` 확정 → `Space` 이전 파티원 취소까지 전 항목(34개) 통과.
