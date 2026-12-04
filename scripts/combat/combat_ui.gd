class_name CombatUI
extends Control

## 정통 DRPG 4단계 전투 UI (조우 배너 -> 커맨드 입력 -> 타겟 선택 -> 좌상단 간략 배틀 로그).
## - 별도 전투 배경(바이옴별 자동 로드 + 단색 폴백)으로 3D 던전 뷰를 분리
## - 중앙 대형 몬스터 스프라이트 + 상단 바운스 타겟 커서(▼) + 우상단 대상 이름
## - 좌측 상단 캐릭터 이름 + 세로 4커맨드 스택 + 우측 캐릭터 스탠딩 일러스트
## - 하단 6인 Face + 현재 HP 수치 + HP Bar (AC/EXP 미표시, 전투 전 단계 공통 유지)
## - 통일된 키보드 조작(방향키/WASD + Enter 확인 + Space 취소 + 1~3 숫자키 타겟) 및 마우스 병행 지원

@export var game_state: GameState
@export var party_manager: PartyManager
@export var combat_manager: CombatManager
@export var player_controller: PlayerController
@export var use_pixel_filter: bool = false
@export var default_battle_bg: Texture2D
@export_range(0.4, 1.1, 0.02) var standing_height_ratio: float = 0.90:
	set(value):
		standing_height_ratio = value
		_update_standing_layout()
@export var standing_right_margin: float = 16.0:
	set(value):
		standing_right_margin = value
		_update_standing_layout()
@export var standing_bottom_offset: float = 0.0:
	set(value):
		standing_bottom_offset = value
		_update_standing_layout()

const BATTLE_BG_DIR: String = "res://assets/backgrounds"
const FALLBACK_BATTLE_BG_COLOR: Color = Color(0.06, 0.05, 0.08, 1.0)
const BASE_VFX_SCENE: PackedScene = preload("res://scenes/vfx/base_vfx.tscn")
const VFX_CANVAS_LAYER_INDEX: int = 2
const COMBAT_HUD_CANVAS_LAYER_INDEX: int = 10

const PANEL_BG: Color = Color(0.05, 0.06, 0.10, 0.88)
const PANEL_BG_SOFT: Color = Color(0.06, 0.07, 0.11, 0.72)
const PANEL_BORDER_NORMAL: Color = Color(0.46, 0.50, 0.60, 0.92)
const PANEL_BORDER_ACTIVE: Color = Color(1.0, 0.85, 0.30, 1.0)
const PANEL_BORDER_TARGET: Color = Color(1.0, 0.48, 0.34, 1.0)
const PANEL_BORDER_HEAL: Color = Color(0.34, 0.96, 0.58, 1.0)
const PANEL_BORDER_DEAD: Color = Color(0.42, 0.20, 0.22, 0.85)
const HP_FILL_HIGH: Color = Color(0.28, 0.78, 0.42, 1.0)
const HP_FILL_MID: Color = Color(0.92, 0.76, 0.24, 1.0)
const HP_FILL_LOW: Color = Color(0.88, 0.28, 0.26, 1.0)
const HP_BG_COLOR: Color = Color(0.10, 0.11, 0.15, 0.95)

enum InputSubMode {
	COMMAND,
	SKILL_SELECT,
	ENEMY_TARGETING,
	ALLY_TARGETING,
}

var _input_sub_mode: InputSubMode = InputSubMode.COMMAND
var _selecting_target: bool = false
var _selected_target_index: int = -1
var _selected_ally_target_index: int = -1
var _selected_cmd_index: int = 0
var _selected_skill_index: int = 0
var _pending_skill: SkillData = null

# 전체 전투 무대 (배경 + 적 + 커맨드/타겟/배틀로그, ENCOUNTER_INTRO 중에는 숨김)
var _battle_stage: Control
var _battle_bg_fallback: ColorRect
var _battle_bg_tex: TextureRect
var _battle_bg_scrim: ColorRect

# 대형 몬스터 영역
var _enemy_stage: Control
var _enemy_container: HBoxContainer
var _enemy_slots: Array[Dictionary] = []

# 우측 캐릭터 스탠딩 영역 (COMMAND 전용)
var _standing_panel: Control
var _standing_tex_rect: TextureRect
var _standing_fallback_panel: PanelContainer
var _standing_fallback_initial: Label
var _standing_fallback_name: Label

# 상단 좌측 행동 캐릭터 이름 (COMMAND / TARGETING)
var _top_left_actor_panel: PanelContainer
var _actor_name_label: Label

# 좌측 세로 커맨드 버튼 스택 (COMMAND 전용)
var _command_panel: PanelContainer
var _attack_btn: Button
var _skill_btn: Button
var _defend_btn: Button
var _flee_btn: Button
var _cancel_btn: Button
var _command_buttons: Array[Button] = []

# 좌측 스킬 선택 서브 메뉴 (SKILL_SELECT 전용)
var _skill_panel: PanelContainer
var _skill_mp_label: Label
var _skill_buttons_vbox: VBoxContainer
var _skill_desc_label: Label
var _skill_buttons: Array[Button] = []
var _skill_list_items: Array[SkillData] = []

# 상단 우측 대상 이름 (ENEMY_TARGETING / ALLY_TARGETING 전용)
var _top_right_target_panel: PanelContainer
var _top_right_target_style: StyleBoxFlat
var _target_name_label: Label

# 상단 좌측 간략 배틀 로그창 (EXECUTE_PHASE / ENDING 전용)
var _battle_log_panel: PanelContainer
var _battle_log_vbox: VBoxContainer
var _battle_log_lines: Array[String] = []

# 조우 배너 팝업 (ENCOUNTER_INTRO 전용 — 3D 던전 뷰 위에 표시)
var _encounter_overlay: Control
var _encounter_banner_panel: PanelContainer
var _encounter_label: Label

# 하단 6인 파티 바 (전투 4단계 전체 공통 유지)
var _party_bar: HBoxContainer
var _party_cards: Array[Dictionary] = []

# 최상단 스킬 VFX 재생 레이어 (Glow 대상 CanvasLayer: layer = 2 <= background_canvas_max_layer)
var _vfx_canvas_layer: CanvasLayer
var _vfx_layer: Control

# 전투 HUD 오버레이 레이어 (Glow 비영향 CanvasLayer: layer = 10 > background_canvas_max_layer)
var _combat_hud_layer: CanvasLayer
var _combat_hud_root: Control

var _ui_shake_tween: Tween
var _cursor_bounce_tween: Tween


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_layout()
	_sync_child_canvas_layers()
	_connect_signals()
	if not resized.is_connected(_update_standing_layout):
		resized.connect(_update_standing_layout)
	_update_standing_layout()
	_refresh_party_cards()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_child_canvas_layers()


func _sync_child_canvas_layers() -> void:
	var shown: bool = is_visible_in_tree() if is_inside_tree() else visible
	if _vfx_canvas_layer != null:
		_vfx_canvas_layer.visible = shown
	if _combat_hud_layer != null:
		_combat_hud_layer.visible = shown


func get_vfx_layer() -> Control:
	return _vfx_layer


func get_vfx_canvas_layer() -> CanvasLayer:
	return _vfx_canvas_layer


func get_combat_hud_layer() -> CanvasLayer:
	return _combat_hud_layer


func _input(event: InputEvent) -> void:
	if not visible or combat_manager == null:
		return
	if _is_transition_locked():
		return
	if game_state != null and game_state.current_mode != GameState.Mode.COMBAT:
		return
	if not (event is InputEventKey):
		return

	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	# 조우 배너 / 실행 / 종료 단계에서는 사용자 입력을 일절 받지 않고 소비
	if combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		if _is_ui_control_key(key_ev.physical_keycode):
			get_viewport().set_input_as_handled()
		return

	match _input_sub_mode:
		InputSubMode.ENEMY_TARGETING:
			match key_ev.physical_keycode:
				KEY_LEFT, KEY_UP, KEY_A, KEY_W:
					_move_target_cursor(-1)
					get_viewport().set_input_as_handled()
				KEY_RIGHT, KEY_DOWN, KEY_D, KEY_S:
					_move_target_cursor(1)
					get_viewport().set_input_as_handled()
				KEY_ENTER, KEY_KP_ENTER:
					_try_select_enemy_target(_selected_target_index)
					get_viewport().set_input_as_handled()
				KEY_SPACE, KEY_ESCAPE:
					if _pending_skill != null:
						_set_input_sub_mode(InputSubMode.SKILL_SELECT)
					else:
						_set_input_sub_mode(InputSubMode.COMMAND)
					get_viewport().set_input_as_handled()
				KEY_1, KEY_KP_1:
					_try_select_enemy_target(0)
					get_viewport().set_input_as_handled()
				KEY_2, KEY_KP_2:
					_try_select_enemy_target(1)
					get_viewport().set_input_as_handled()
				KEY_3, KEY_KP_3:
					_try_select_enemy_target(2)
					get_viewport().set_input_as_handled()
		InputSubMode.ALLY_TARGETING:
			match key_ev.physical_keycode:
				KEY_LEFT, KEY_UP, KEY_A, KEY_W:
					_move_ally_target_cursor(-1)
					get_viewport().set_input_as_handled()
				KEY_RIGHT, KEY_DOWN, KEY_D, KEY_S:
					_move_ally_target_cursor(1)
					get_viewport().set_input_as_handled()
				KEY_ENTER, KEY_KP_ENTER:
					_try_select_ally_target(_selected_ally_target_index)
					get_viewport().set_input_as_handled()
				KEY_SPACE, KEY_ESCAPE:
					_set_input_sub_mode(InputSubMode.SKILL_SELECT)
					get_viewport().set_input_as_handled()
				KEY_1, KEY_KP_1:
					_try_select_ally_target(0)
					get_viewport().set_input_as_handled()
				KEY_2, KEY_KP_2:
					_try_select_ally_target(1)
					get_viewport().set_input_as_handled()
				KEY_3, KEY_KP_3:
					_try_select_ally_target(2)
					get_viewport().set_input_as_handled()
				KEY_4, KEY_KP_4:
					_try_select_ally_target(3)
					get_viewport().set_input_as_handled()
				KEY_5, KEY_KP_5:
					_try_select_ally_target(4)
					get_viewport().set_input_as_handled()
				KEY_6, KEY_KP_6:
					_try_select_ally_target(5)
					get_viewport().set_input_as_handled()
		InputSubMode.SKILL_SELECT:
			match key_ev.physical_keycode:
				KEY_UP, KEY_LEFT, KEY_W, KEY_A:
					_move_skill_cursor(-1)
					get_viewport().set_input_as_handled()
				KEY_DOWN, KEY_RIGHT, KEY_S, KEY_D:
					_move_skill_cursor(1)
					get_viewport().set_input_as_handled()
				KEY_ENTER, KEY_KP_ENTER:
					_activate_selected_skill()
					get_viewport().set_input_as_handled()
				KEY_SPACE, KEY_ESCAPE:
					_pending_skill = null
					_set_input_sub_mode(InputSubMode.COMMAND)
					get_viewport().set_input_as_handled()
		_:
			match key_ev.physical_keycode:
				KEY_UP, KEY_LEFT, KEY_W, KEY_A:
					_move_command_cursor(-1)
					get_viewport().set_input_as_handled()
				KEY_DOWN, KEY_RIGHT, KEY_S, KEY_D:
					_move_command_cursor(1)
					get_viewport().set_input_as_handled()
				KEY_ENTER, KEY_KP_ENTER:
					_activate_selected_command()
					get_viewport().set_input_as_handled()
				KEY_SPACE, KEY_ESCAPE:
					if combat_manager.can_cancel_command():
						combat_manager.cancel_previous_command()
					get_viewport().set_input_as_handled()


func _is_ui_control_key(keycode: int) -> bool:
	return keycode in [
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN,
		KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_M,
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE,
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6,
		KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6,
	]


func _is_transition_locked() -> bool:
	return game_state != null and game_state.is_transitioning


func _connect_signals() -> void:
	if game_state != null:
		if not game_state.mode_changed.is_connected(_on_mode_changed):
			game_state.mode_changed.connect(_on_mode_changed)
		if not game_state.transition_state_changed.is_connected(_on_transition_state_changed):
			game_state.transition_state_changed.connect(_on_transition_state_changed)

	if party_manager != null and not party_manager.party_updated.is_connected(_refresh_party_cards):
		party_manager.party_updated.connect(_refresh_party_cards)

	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)

	if combat_manager != null:
		if not combat_manager.encounter_intro_started.is_connected(_on_encounter_intro_started):
			combat_manager.encounter_intro_started.connect(_on_encounter_intro_started)
		if not combat_manager.combat_started.is_connected(_on_combat_started):
			combat_manager.combat_started.connect(_on_combat_started)
		if not combat_manager.input_member_changed.is_connected(_on_input_member_changed):
			combat_manager.input_member_changed.connect(_on_input_member_changed)
		if not combat_manager.combat_state_changed.is_connected(_on_combat_state_changed):
			combat_manager.combat_state_changed.connect(_on_combat_state_changed)
		if not combat_manager.battle_log_cleared.is_connected(_on_battle_log_cleared):
			combat_manager.battle_log_cleared.connect(_on_battle_log_cleared)
		if not combat_manager.battle_log_line.is_connected(_on_battle_log_line):
			combat_manager.battle_log_line.connect(_on_battle_log_line)
		if not combat_manager.enemy_damaged.is_connected(_on_enemy_damaged):
			combat_manager.enemy_damaged.connect(_on_enemy_damaged)
		if not combat_manager.ally_damaged.is_connected(_on_ally_damaged):
			combat_manager.ally_damaged.connect(_on_ally_damaged)
		if not combat_manager.ally_healed.is_connected(_on_ally_healed):
			combat_manager.ally_healed.connect(_on_ally_healed)
		if not combat_manager.skill_vfx_requested.is_connected(_on_skill_vfx_requested):
			combat_manager.skill_vfx_requested.connect(_on_skill_vfx_requested)
		if not combat_manager.combat_ended.is_connected(_on_combat_ended):
			combat_manager.combat_ended.connect(_on_combat_ended)


func _build_layout() -> void:
	# =========================================================
	# 1. 별도 전투 무대 (BattleStage: ENCOUNTER_INTRO 이후 전체 화면 커버)
	# =========================================================
	_battle_stage = Control.new()
	_battle_stage.name = "BattleStage"
	_battle_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_battle_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_stage.visible = false
	add_child(_battle_stage)

	# 1-A. 배경 단색 폴백 + 바이옴 전투 배경 이미지
	_battle_bg_fallback = ColorRect.new()
	_battle_bg_fallback.name = "BattleBgFallback"
	_battle_bg_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	_battle_bg_fallback.color = FALLBACK_BATTLE_BG_COLOR
	_battle_bg_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_stage.add_child(_battle_bg_fallback)

	_battle_bg_tex = TextureRect.new()
	_battle_bg_tex.name = "BattleBgTexture"
	_battle_bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_battle_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_battle_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_battle_bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_bg_tex.visible = false
	_battle_stage.add_child(_battle_bg_tex)

	_battle_bg_scrim = ColorRect.new()
	_battle_bg_scrim.name = "BattleBgScrim"
	_battle_bg_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_battle_bg_scrim.color = Color(0.02, 0.02, 0.04, 0.20)
	_battle_bg_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_stage.add_child(_battle_bg_scrim)

	# 1-B. 중앙 대형 몬스터 스프라이트 영역 (상단 이름 박스와 하단 파티 바 사이 최대 공간 활용)
	_enemy_stage = Control.new()
	_enemy_stage.name = "EnemyStage"
	_enemy_stage.anchor_left = 0.0
	_enemy_stage.anchor_right = 1.0
	_enemy_stage.anchor_top = 0.0
	_enemy_stage.anchor_bottom = 1.0
	_enemy_stage.offset_left = 56.0
	_enemy_stage.offset_right = -56.0
	_enemy_stage.offset_top = 94.0
	_enemy_stage.offset_bottom = -156.0
	_enemy_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_stage.add_child(_enemy_stage)

	_enemy_container = HBoxContainer.new()
	_enemy_container.name = "EnemyContainer"
	_enemy_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemy_container.add_theme_constant_override("separation", 18)
	_enemy_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_stage.add_child(_enemy_container)

	# 1-C. 우측 캐릭터 스탠딩 일러스트 (COMMAND 단계 전용, 몬스터 앞 / 파티 바·커맨드 뒤, 화면 최하단 밀착 정렬)
	_standing_panel = Control.new()
	_standing_panel.name = "StandingPanel"
	_standing_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_standing_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standing_panel.visible = false
	_battle_stage.add_child(_standing_panel)

	_standing_tex_rect = TextureRect.new()
	_standing_tex_rect.name = "StandingTexture"
	_standing_tex_rect.anchor_left = 1.0
	_standing_tex_rect.anchor_right = 1.0
	_standing_tex_rect.anchor_top = 1.0
	_standing_tex_rect.anchor_bottom = 1.0
	_standing_tex_rect.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_standing_tex_rect.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_standing_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_standing_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_standing_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standing_tex_rect.visible = false
	_standing_panel.add_child(_standing_tex_rect)

	_standing_fallback_panel = PanelContainer.new()
	_standing_fallback_panel.name = "StandingFallback"
	_standing_fallback_panel.anchor_left = 1.0
	_standing_fallback_panel.anchor_right = 1.0
	_standing_fallback_panel.anchor_top = 1.0
	_standing_fallback_panel.anchor_bottom = 1.0
	_standing_fallback_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_standing_fallback_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_standing_fallback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standing_fallback_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BORDER_NORMAL, PANEL_BG_SOFT))
	_standing_panel.add_child(_standing_fallback_panel)

	var standing_fb_vbox: VBoxContainer = VBoxContainer.new()
	standing_fb_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	standing_fb_vbox.add_theme_constant_override("separation", 10)
	standing_fb_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standing_fallback_panel.add_child(standing_fb_vbox)

	_standing_fallback_initial = Label.new()
	_standing_fallback_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_standing_fallback_initial.add_theme_font_size_override("font_size", 64)
	_standing_fallback_initial.add_theme_color_override("font_color", Color(0.88, 0.90, 0.96, 0.78))
	_standing_fallback_initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	standing_fb_vbox.add_child(_standing_fallback_initial)

	_standing_fallback_name = Label.new()
	_standing_fallback_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_standing_fallback_name.add_theme_font_size_override("font_size", 20)
	_standing_fallback_name.add_theme_color_override("font_color", Color(0.95, 0.92, 0.80, 0.92))
	_standing_fallback_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	standing_fb_vbox.add_child(_standing_fallback_name)

	# =========================================================
	# 1-D ~ 1-G. 전투 텍스트 HUD 오버레이 (Glow 비영향 CanvasLayer: layer = 10)
	# =========================================================
	_combat_hud_layer = CanvasLayer.new()
	_combat_hud_layer.name = "CombatHudLayer"
	_combat_hud_layer.layer = COMBAT_HUD_CANVAS_LAYER_INDEX
	_combat_hud_layer.visible = false
	add_child(_combat_hud_layer)

	_combat_hud_root = Control.new()
	_combat_hud_root.name = "CombatHudRoot"
	_combat_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_hud_layer.add_child(_combat_hud_root)

	# 1-D. 상단 좌측 행동 캐릭터 이름 박스 (COMMAND / TARGETING)
	_top_left_actor_panel = PanelContainer.new()
	_top_left_actor_panel.name = "TopLeftActorPanel"
	_top_left_actor_panel.anchor_left = 0.0
	_top_left_actor_panel.anchor_top = 0.0
	_top_left_actor_panel.offset_left = 20.0
	_top_left_actor_panel.offset_top = 18.0
	_top_left_actor_panel.offset_right = 224.0
	_top_left_actor_panel.offset_bottom = 64.0
	_top_left_actor_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BORDER_ACTIVE, PANEL_BG))
	_top_left_actor_panel.visible = false
	_combat_hud_root.add_child(_top_left_actor_panel)

	var actor_margin: MarginContainer = MarginContainer.new()
	actor_margin.add_theme_constant_override("margin_left", 14)
	actor_margin.add_theme_constant_override("margin_right", 14)
	actor_margin.add_theme_constant_override("margin_top", 6)
	actor_margin.add_theme_constant_override("margin_bottom", 6)
	_top_left_actor_panel.add_child(actor_margin)

	_actor_name_label = Label.new()
	_actor_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_actor_name_label.add_theme_font_size_override("font_size", 20)
	_actor_name_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	actor_margin.add_child(_actor_name_label)

	# 1-E. 좌측 세로 1열 커맨드 버튼 스택 (COMMAND 전용, 캐릭터 이름 바로 아래)
	_command_panel = PanelContainer.new()
	_command_panel.name = "CommandPanel"
	_command_panel.anchor_left = 0.0
	_command_panel.anchor_top = 0.0
	_command_panel.offset_left = 20.0
	_command_panel.offset_top = 72.0
	_command_panel.offset_right = 224.0
	_command_panel.offset_bottom = 314.0
	_command_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BORDER_NORMAL, PANEL_BG))
	_command_panel.visible = false
	_combat_hud_root.add_child(_command_panel)

	var cmd_margin: MarginContainer = MarginContainer.new()
	cmd_margin.add_theme_constant_override("margin_left", 10)
	cmd_margin.add_theme_constant_override("margin_right", 10)
	cmd_margin.add_theme_constant_override("margin_top", 10)
	cmd_margin.add_theme_constant_override("margin_bottom", 10)
	_command_panel.add_child(cmd_margin)

	var cmd_vbox: VBoxContainer = VBoxContainer.new()
	cmd_vbox.add_theme_constant_override("separation", 8)
	cmd_margin.add_child(cmd_vbox)

	_attack_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_ATTACK"), 0)
	_attack_btn.pressed.connect(_on_attack_pressed)
	cmd_vbox.add_child(_attack_btn)

	_skill_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_SKILL"), 1)
	_skill_btn.pressed.connect(_on_skill_pressed)
	cmd_vbox.add_child(_skill_btn)

	_defend_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_DEFEND"), 2)
	_defend_btn.pressed.connect(_on_defend_pressed)
	cmd_vbox.add_child(_defend_btn)

	_flee_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_FLEE"), 3)
	_flee_btn.pressed.connect(_on_flee_pressed)
	cmd_vbox.add_child(_flee_btn)

	_cancel_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_CANCEL"), 4)
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	cmd_vbox.add_child(_cancel_btn)

	_command_buttons = [_attack_btn, _skill_btn, _defend_btn, _flee_btn, _cancel_btn]

	# 1-E2. 좌측 스킬 선택 서브 메뉴 (SKILL_SELECT 전용, 커맨드 영역 대체)
	_skill_panel = PanelContainer.new()
	_skill_panel.name = "SkillPanel"
	_skill_panel.anchor_left = 0.0
	_skill_panel.anchor_top = 0.0
	_skill_panel.offset_left = 20.0
	_skill_panel.offset_top = 72.0
	_skill_panel.offset_right = 276.0
	_skill_panel.offset_bottom = 314.0
	_skill_panel.custom_minimum_size = Vector2(256.0, 0.0)
	_skill_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BORDER_ACTIVE, PANEL_BG))
	_skill_panel.visible = false
	_combat_hud_root.add_child(_skill_panel)

	var skill_margin: MarginContainer = MarginContainer.new()
	skill_margin.add_theme_constant_override("margin_left", 10)
	skill_margin.add_theme_constant_override("margin_right", 10)
	skill_margin.add_theme_constant_override("margin_top", 10)
	skill_margin.add_theme_constant_override("margin_bottom", 10)
	_skill_panel.add_child(skill_margin)

	var skill_outer_vbox: VBoxContainer = VBoxContainer.new()
	skill_outer_vbox.add_theme_constant_override("separation", 8)
	skill_margin.add_child(skill_outer_vbox)

	_skill_mp_label = Label.new()
	_skill_mp_label.name = "SkillMPLabel"
	_skill_mp_label.add_theme_font_size_override("font_size", 15)
	_skill_mp_label.add_theme_color_override("font_color", Color(0.56, 0.86, 1.0))
	skill_outer_vbox.add_child(_skill_mp_label)

	var skill_sep: HSeparator = HSeparator.new()
	skill_outer_vbox.add_child(skill_sep)

	_skill_buttons_vbox = VBoxContainer.new()
	_skill_buttons_vbox.name = "SkillButtonsVBox"
	_skill_buttons_vbox.add_theme_constant_override("separation", 6)
	skill_outer_vbox.add_child(_skill_buttons_vbox)

	_skill_desc_label = Label.new()
	_skill_desc_label.name = "SkillDescLabel"
	_skill_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_skill_desc_label.add_theme_font_size_override("font_size", 12)
	_skill_desc_label.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90))
	skill_outer_vbox.add_child(_skill_desc_label)

	# 1-F. 상단 우측 대상 이름 박스 (ENEMY_TARGETING / ALLY_TARGETING 전용)
	_top_right_target_panel = PanelContainer.new()
	_top_right_target_panel.name = "TopRightTargetPanel"
	_top_right_target_panel.anchor_left = 1.0
	_top_right_target_panel.anchor_right = 1.0
	_top_right_target_panel.anchor_top = 0.0
	_top_right_target_panel.offset_left = -244.0
	_top_right_target_panel.offset_right = -20.0
	_top_right_target_panel.offset_top = 18.0
	_top_right_target_panel.offset_bottom = 64.0
	_top_right_target_style = _make_panel_style(PANEL_BORDER_TARGET, PANEL_BG)
	_top_right_target_panel.add_theme_stylebox_override("panel", _top_right_target_style)
	_top_right_target_panel.visible = false
	_combat_hud_root.add_child(_top_right_target_panel)

	var target_margin: MarginContainer = MarginContainer.new()
	target_margin.add_theme_constant_override("margin_left", 14)
	target_margin.add_theme_constant_override("margin_right", 14)
	target_margin.add_theme_constant_override("margin_top", 6)
	target_margin.add_theme_constant_override("margin_bottom", 6)
	_top_right_target_panel.add_child(target_margin)

	_target_name_label = Label.new()
	_target_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_target_name_label.add_theme_font_size_override("font_size", 20)
	_target_name_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.72))
	target_margin.add_child(_target_name_label)

	# 1-G. 상단 좌측 간략 배틀 로그창 (EXECUTE_PHASE / ENDING 전용)
	_battle_log_panel = PanelContainer.new()
	_battle_log_panel.name = "BattleLogPanel"
	_battle_log_panel.anchor_left = 0.0
	_battle_log_panel.anchor_top = 0.0
	_battle_log_panel.offset_left = 20.0
	_battle_log_panel.offset_top = 18.0
	_battle_log_panel.offset_right = 392.0
	_battle_log_panel.offset_bottom = 166.0
	_battle_log_panel.custom_minimum_size = Vector2(360.0, 128.0)
	_battle_log_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BORDER_NORMAL, PANEL_BG))
	_battle_log_panel.visible = false
	_combat_hud_root.add_child(_battle_log_panel)

	var log_margin: MarginContainer = MarginContainer.new()
	log_margin.add_theme_constant_override("margin_left", 16)
	log_margin.add_theme_constant_override("margin_right", 16)
	log_margin.add_theme_constant_override("margin_top", 12)
	log_margin.add_theme_constant_override("margin_bottom", 12)
	_battle_log_panel.add_child(log_margin)

	_battle_log_vbox = VBoxContainer.new()
	_battle_log_vbox.name = "BattleLogLines"
	_battle_log_vbox.add_theme_constant_override("separation", 6)
	log_margin.add_child(_battle_log_vbox)

	# =========================================================
	# 2. 조우 배너 팝업 (ENCOUNTER_INTRO 전용 — 3D 던전 뷰 위에 오버레이)
	# =========================================================
	_encounter_overlay = Control.new()
	_encounter_overlay.name = "EncounterBannerOverlay"
	_encounter_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_encounter_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_encounter_overlay.visible = false
	add_child(_encounter_overlay)

	_encounter_banner_panel = PanelContainer.new()
	_encounter_banner_panel.name = "EncounterBannerPanel"
	_encounter_banner_panel.anchor_left = 0.0
	_encounter_banner_panel.anchor_right = 1.0
	_encounter_banner_panel.anchor_top = 0.36
	_encounter_banner_panel.anchor_bottom = 0.50
	_encounter_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_encounter_banner_panel.add_theme_stylebox_override("panel", _make_banner_style())
	_encounter_overlay.add_child(_encounter_banner_panel)

	_encounter_label = Label.new()
	_encounter_label.name = "EncounterLabel"
	_encounter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_encounter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_encounter_label.add_theme_font_size_override("font_size", 32)
	_encounter_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.74))
	_encounter_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
	_encounter_label.add_theme_constant_override("shadow_offset_x", 2)
	_encounter_label.add_theme_constant_override("shadow_offset_y", 2)
	_encounter_label.text = LocalizationManager.t("COMBAT_ENCOUNTER_BANNER")
	_encounter_banner_panel.add_child(_encounter_label)

	# =========================================================
	# 3. 하단 6인 파티 바 (전투 4단계 전체 공통 유지 — Face + 현재 HP + HP Bar)
	# =========================================================
	_party_bar = HBoxContainer.new()
	_party_bar.name = "PartyStatusBar"
	_party_bar.anchor_left = 0.0
	_party_bar.anchor_right = 1.0
	_party_bar.anchor_top = 1.0
	_party_bar.anchor_bottom = 1.0
	_party_bar.offset_left = 16.0
	_party_bar.offset_right = -16.0
	_party_bar.offset_top = -148.0
	_party_bar.offset_bottom = -10.0
	_party_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_party_bar.add_theme_constant_override("separation", 10)
	add_child(_party_bar)

	_party_cards.clear()
	for i: int in range(6):
		var card: Dictionary = _create_party_card(i)
		_party_cards.append(card)
		_party_bar.add_child(card["panel"])

	# =========================================================
	# 4. 스킬 VFX 레이어 (Glow 적용 CanvasLayer: layer = 2, 적·파티 바보다 앞 & 입력 통과)
	# =========================================================
	_vfx_canvas_layer = CanvasLayer.new()
	_vfx_canvas_layer.name = "VfxCanvasLayer"
	_vfx_canvas_layer.layer = VFX_CANVAS_LAYER_INDEX
	_vfx_canvas_layer.visible = false
	add_child(_vfx_canvas_layer)

	_vfx_layer = Control.new()
	_vfx_layer.name = "VfxLayer"
	_vfx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vfx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vfx_canvas_layer.add_child(_vfx_layer)


func _create_cmd_button(label_text: String, btn_index: int) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0.0, 38.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_stylebox_override("focus", _make_focus_style())
	btn.focus_entered.connect(func() -> void: _selected_cmd_index = btn_index)
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled and _input_sub_mode == InputSubMode.COMMAND:
			_selected_cmd_index = btn_index
			btn.grab_focus()
	)
	return btn


func _create_party_card(slot_idx: int) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style: StyleBoxFlat = _make_panel_style(PANEL_BORDER_NORMAL, Color(0.07, 0.08, 0.12, 0.92))
	panel.add_theme_stylebox_override("panel", style)
	panel.gui_input.connect(_on_party_card_gui_input.bind(slot_idx))
	panel.mouse_entered.connect(_on_party_card_hovered.bind(slot_idx))

	var content: Control = Control.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.clip_contents = true
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)

	# 페이스 이미지 폴백 프레임 + 이니셜
	var face_fallback: ColorRect = ColorRect.new()
	face_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	face_fallback.color = Color(0.11, 0.13, 0.19, 0.92)
	face_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(face_fallback)

	var face_initial: Label = Label.new()
	face_initial.set_anchors_preset(Control.PRESET_FULL_RECT)
	face_initial.offset_top = 18.0
	face_initial.offset_bottom = -28.0
	face_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	face_initial.add_theme_font_size_override("font_size", 36)
	face_initial.add_theme_color_override("font_color", Color(0.70, 0.75, 0.85, 0.55))
	face_initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_fallback.add_child(face_initial)

	# 페이스 TextureRect
	var face_tex: TextureRect = TextureRect.new()
	face_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	face_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_tex.visible = false
	content.add_child(face_tex)

	# 상단 이름 밴드
	var top_strip: ColorRect = ColorRect.new()
	top_strip.anchor_left = 0.0
	top_strip.anchor_right = 1.0
	top_strip.anchor_top = 0.0
	top_strip.anchor_bottom = 0.0
	top_strip.offset_bottom = 24.0
	top_strip.color = Color(0.03, 0.04, 0.07, 0.78)
	top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(top_strip)

	var name_label: Label = Label.new()
	name_label.anchor_left = 0.0
	name_label.anchor_right = 1.0
	name_label.anchor_top = 0.0
	name_label.anchor_bottom = 0.0
	name_label.offset_left = 8.0
	name_label.offset_right = -8.0
	name_label.offset_top = 2.0
	name_label.offset_bottom = 24.0
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96))
	name_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	name_label.add_theme_constant_override("shadow_offset_x", 1)
	name_label.add_theme_constant_override("shadow_offset_y", 1)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(name_label)

	# 아군 단일 타겟 선택 표시 커서 (ALLY_TARGETING 시 선택 슬롯 우상단에 표시)
	var ally_cursor_label: Label = Label.new()
	ally_cursor_label.name = "AllyTargetCursor"
	ally_cursor_label.anchor_left = 1.0
	ally_cursor_label.anchor_right = 1.0
	ally_cursor_label.anchor_top = 0.0
	ally_cursor_label.anchor_bottom = 0.0
	ally_cursor_label.offset_left = -28.0
	ally_cursor_label.offset_right = -4.0
	ally_cursor_label.offset_top = 1.0
	ally_cursor_label.offset_bottom = 24.0
	ally_cursor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ally_cursor_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ally_cursor_label.add_theme_font_size_override("font_size", 15)
	ally_cursor_label.add_theme_color_override("font_color", PANEL_BORDER_HEAL)
	ally_cursor_label.text = "▼"
	ally_cursor_label.visible = false
	ally_cursor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(ally_cursor_label)

	# 하단 가독성 딤 + 큰 현재 HP 수치(chp) + 최하단 HP Bar (AC·EXP 표기 제외)
	var bottom_scrim: ColorRect = ColorRect.new()
	bottom_scrim.anchor_left = 0.0
	bottom_scrim.anchor_right = 1.0
	bottom_scrim.anchor_top = 1.0
	bottom_scrim.anchor_bottom = 1.0
	bottom_scrim.offset_top = -46.0
	bottom_scrim.color = Color(0.03, 0.04, 0.07, 0.72)
	bottom_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(bottom_scrim)

	var hp_value_label: Label = Label.new()
	hp_value_label.anchor_left = 0.0
	hp_value_label.anchor_right = 1.0
	hp_value_label.anchor_top = 1.0
	hp_value_label.anchor_bottom = 1.0
	hp_value_label.offset_left = 8.0
	hp_value_label.offset_right = -8.0
	hp_value_label.offset_top = -46.0
	hp_value_label.offset_bottom = -13.0
	hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_value_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hp_value_label.add_theme_font_size_override("font_size", 24)
	hp_value_label.add_theme_color_override("font_color", Color(0.95, 0.98, 0.95))
	hp_value_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	hp_value_label.add_theme_constant_override("shadow_offset_x", 2)
	hp_value_label.add_theme_constant_override("shadow_offset_y", 2)
	hp_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(hp_value_label)

	var hp_bar: ProgressBar = ProgressBar.new()
	hp_bar.anchor_left = 0.0
	hp_bar.anchor_right = 1.0
	hp_bar.anchor_top = 1.0
	hp_bar.anchor_bottom = 1.0
	hp_bar.offset_left = 4.0
	hp_bar.offset_right = -4.0
	hp_bar.offset_top = -11.0
	hp_bar.offset_bottom = -3.0
	hp_bar.show_percentage = false
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_bg_style: StyleBoxFlat = StyleBoxFlat.new()
	hp_bg_style.bg_color = HP_BG_COLOR
	hp_bg_style.corner_radius_top_left = 2
	hp_bg_style.corner_radius_top_right = 2
	hp_bg_style.corner_radius_bottom_left = 2
	hp_bg_style.corner_radius_bottom_right = 2
	var hp_fill_style: StyleBoxFlat = StyleBoxFlat.new()
	hp_fill_style.bg_color = HP_FILL_HIGH
	hp_fill_style.corner_radius_top_left = 2
	hp_fill_style.corner_radius_top_right = 2
	hp_fill_style.corner_radius_bottom_left = 2
	hp_fill_style.corner_radius_bottom_right = 2
	hp_bar.add_theme_stylebox_override("background", hp_bg_style)
	hp_bar.add_theme_stylebox_override("fill", hp_fill_style)
	content.add_child(hp_bar)

	return {
		"panel": panel,
		"style": style,
		"face_fallback": face_fallback,
		"face_initial": face_initial,
		"face_tex": face_tex,
		"name_label": name_label,
		"ally_cursor_label": ally_cursor_label,
		"hp_value_label": hp_value_label,
		"hp_bar": hp_bar,
		"hp_fill_style": hp_fill_style,
	}


func _rebuild_enemy_slots(enemies: Array) -> void:
	_stop_cursor_bounce()
	for child: Node in _enemy_container.get_children():
		_enemy_container.remove_child(child)
		child.queue_free()
	_enemy_slots.clear()

	var slot_width: float = 380.0
	if enemies.size() == 2:
		slot_width = 330.0
	elif enemies.size() >= 3:
		slot_width = 296.0

	for i: int in range(enemies.size()):
		var enemy: CombatManager.EnemyInstance = enemies[i]
		var slot: Dictionary = _create_enemy_slot(i, enemy, slot_width)
		_enemy_slots.append(slot)
		_enemy_container.add_child(slot["slot_root"])


func _create_enemy_slot(slot_idx: int, enemy: CombatManager.EnemyInstance, slot_width: float) -> Dictionary:
	var slot_root: Control = Control.new()
	slot_root.name = "EnemySlot_%d" % slot_idx
	slot_root.custom_minimum_size = Vector2(slot_width, 320.0)
	slot_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_root.mouse_filter = Control.MOUSE_FILTER_STOP
	slot_root.gui_input.connect(_on_enemy_slot_gui_input.bind(slot_idx))
	slot_root.mouse_entered.connect(_on_enemy_slot_hovered.bind(slot_idx))

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_root.add_child(vbox)

	# 적 상단 중앙 타겟 커서 영역 (▼ 바운스 마커)
	var cursor_holder: Control = Control.new()
	cursor_holder.name = "CursorHolder"
	cursor_holder.custom_minimum_size = Vector2(0.0, 38.0)
	cursor_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(cursor_holder)

	var cursor_label: Label = Label.new()
	cursor_label.name = "TargetCursor"
	cursor_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	cursor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cursor_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cursor_label.add_theme_font_size_override("font_size", 28)
	cursor_label.add_theme_color_override("font_color", PANEL_BORDER_ACTIVE)
	cursor_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	cursor_label.add_theme_constant_override("shadow_offset_x", 2)
	cursor_label.add_theme_constant_override("shadow_offset_y", 2)
	cursor_label.text = "▼"
	cursor_label.visible = false
	cursor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor_holder.add_child(cursor_label)

	# 대형 몬스터 스프라이트 홀더 (배경 없이 깔끔하게 중앙 배치)
	var visual_holder: Control = Control.new()
	visual_holder.name = "VisualHolder"
	visual_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	visual_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	visual_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(visual_holder)

	var visual_root: Control = Control.new()
	visual_root.name = "VisualRoot"
	visual_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	visual_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual_holder.add_child(visual_root)

	var tex: Texture2D = enemy.data.resolve_texture() if enemy.data != null else null
	if tex != null:
		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.name = "SpriteTexture"
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.texture = tex
		tex_rect.texture_filter = _get_2d_filter()
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		visual_root.add_child(tex_rect)
	else:
		var fallback_rect: ColorRect = ColorRect.new()
		fallback_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback_rect.offset_left = 24.0
		fallback_rect.offset_right = -24.0
		fallback_rect.offset_top = 24.0
		fallback_rect.offset_bottom = -24.0
		fallback_rect.color = enemy.data.fallback_color if enemy.data != null else Color(0.4, 0.45, 0.5)
		fallback_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		visual_root.add_child(fallback_rect)

		var fallback_label: Label = Label.new()
		fallback_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback_label.add_theme_font_size_override("font_size", 22)
		fallback_label.add_theme_color_override("font_color", Color.WHITE)
		fallback_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
		fallback_label.add_theme_constant_override("shadow_offset_x", 2)
		fallback_label.add_theme_constant_override("shadow_offset_y", 2)
		fallback_label.text = enemy.display_name
		fallback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback_rect.add_child(fallback_label)

	return {
		"slot_root": slot_root,
		"cursor_label": cursor_label,
		"visual_root": visual_root,
		"has_texture": tex != null,
	}


func _get_2d_filter() -> CanvasItem.TextureFilter:
	return (
		CanvasItem.TEXTURE_FILTER_NEAREST if use_pixel_filter
		else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	)


func _apply_battle_background() -> void:
	var resolved: Texture2D = _resolve_battle_background_texture()
	if _battle_bg_tex != null:
		_battle_bg_tex.texture = resolved
		_battle_bg_tex.texture_filter = _get_2d_filter()
		_battle_bg_tex.visible = (resolved != null)
	if _battle_bg_scrim != null:
		_battle_bg_scrim.visible = (resolved != null)


func _resolve_battle_background_texture() -> Texture2D:
	var floor_id: int = game_state.current_floor if game_state != null else MapData.START_FLOOR
	var biome_id: String = MapData.get_floor_biome(floor_id)
	var biome_bg_path: String = "%s/battle_%s.png" % [BATTLE_BG_DIR, biome_id]

	var tex: Texture2D = _load_texture_from_path(biome_bg_path)
	if tex != null:
		return tex

	if default_battle_bg != null:
		return default_battle_bg

	return null


func _load_texture_from_path(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	elif FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			if not use_pixel_filter and not img.has_mipmaps():
				img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	return null


func has_battle_background_texture() -> bool:
	return _battle_bg_tex != null and _battle_bg_tex.texture != null and _battle_bg_tex.visible


func get_battle_log_lines() -> Array[String]:
	return _battle_log_lines.duplicate()


func _make_panel_style(border_color: Color, bg_color: Color = PANEL_BG) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	return style


func _make_banner_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.09, 0.86)
	style.border_color = PANEL_BORDER_ACTIVE
	style.border_width_top = 3
	style.border_width_bottom = 3
	style.border_width_left = 0
	style.border_width_right = 0
	return style


func _make_focus_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.24, 0.28, 0.38, 0.94)
	style.border_color = PANEL_BORDER_ACTIVE
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	return style


func _focus_attack_command() -> void:
	if not visible or _input_sub_mode != InputSubMode.COMMAND:
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	_selected_cmd_index = 0
	if _attack_btn != null and not _attack_btn.disabled:
		_attack_btn.grab_focus()


func _focus_first_enabled_skill() -> void:
	if not visible or _input_sub_mode != InputSubMode.SKILL_SELECT:
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	for i: int in range(_skill_buttons.size()):
		if not _skill_buttons[i].disabled:
			_selected_skill_index = i
			_skill_buttons[i].grab_focus()
			_update_skill_description()
			return
	_selected_skill_index = -1
	_update_skill_description()


func _release_command_focus() -> void:
	for btn: Button in _command_buttons:
		if is_instance_valid(btn) and btn.has_focus():
			btn.release_focus()
	for btn: Button in _skill_buttons:
		if is_instance_valid(btn) and btn.has_focus():
			btn.release_focus()


func _move_command_cursor(step: int) -> void:
	var count: int = _command_buttons.size()
	if count == 0:
		return

	for offset: int in range(1, count + 1):
		var candidate: int = posmod(_selected_cmd_index + step * offset, count)
		if not _command_buttons[candidate].disabled:
			_selected_cmd_index = candidate
			_command_buttons[candidate].grab_focus()
			return


func _activate_selected_command() -> void:
	if _selected_cmd_index < 0 or _selected_cmd_index >= _command_buttons.size():
		return
	var btn: Button = _command_buttons[_selected_cmd_index]
	if not btn.disabled:
		btn.pressed.emit()


func _move_skill_cursor(step: int) -> void:
	var count: int = _skill_buttons.size()
	if count == 0:
		return

	var base_idx: int = _selected_skill_index if _selected_skill_index >= 0 else 0
	for offset: int in range(1, count + 1):
		var candidate: int = posmod(base_idx + step * offset, count)
		if not _skill_buttons[candidate].disabled:
			_selected_skill_index = candidate
			_skill_buttons[candidate].grab_focus()
			_update_skill_description()
			return


func _activate_selected_skill() -> void:
	if _selected_skill_index < 0 or _selected_skill_index >= _skill_buttons.size():
		return
	var btn: Button = _skill_buttons[_selected_skill_index]
	if not btn.disabled:
		btn.pressed.emit()


func _move_target_cursor(step: int) -> void:
	if combat_manager == null:
		return
	var alive_indices: Array[int] = combat_manager.get_alive_enemy_indices()
	if alive_indices.is_empty():
		return

	var pos: int = alive_indices.find(_selected_target_index)
	if pos < 0:
		_selected_target_index = alive_indices[0]
	else:
		_selected_target_index = alive_indices[posmod(pos + step, alive_indices.size())]

	_refresh_enemy_slots()
	_refresh_target_header()


func _move_ally_target_cursor(step: int) -> void:
	if party_manager == null:
		return
	var alive_indices: Array[int] = party_manager.get_alive_indices()
	if alive_indices.is_empty():
		return

	var pos: int = alive_indices.find(_selected_ally_target_index)
	if pos < 0:
		_selected_ally_target_index = alive_indices[0]
	else:
		_selected_ally_target_index = alive_indices[posmod(pos + step, alive_indices.size())]

	_refresh_party_cards()
	_refresh_target_header()


func _stop_cursor_bounce() -> void:
	if _cursor_bounce_tween != null and _cursor_bounce_tween.is_running():
		_cursor_bounce_tween.kill()
	_cursor_bounce_tween = null
	for slot: Dictionary in _enemy_slots:
		var lbl: Label = slot["cursor_label"]
		if is_instance_valid(lbl):
			lbl.position.y = 0.0


func _start_cursor_bounce(cursor_label: Label) -> void:
	_stop_cursor_bounce()
	if cursor_label == null or not is_instance_valid(cursor_label):
		return
	cursor_label.position.y = 0.0
	_cursor_bounce_tween = create_tween()
	_cursor_bounce_tween.set_loops()
	_cursor_bounce_tween.set_trans(Tween.TRANS_SINE)
	_cursor_bounce_tween.set_ease(Tween.EASE_IN_OUT)
	_cursor_bounce_tween.tween_property(cursor_label, "position:y", 7.0, 0.32)
	_cursor_bounce_tween.tween_property(cursor_label, "position:y", 0.0, 0.32)


func _reset_input_state() -> void:
	_input_sub_mode = InputSubMode.COMMAND
	_selecting_target = false
	_selected_target_index = -1
	_selected_ally_target_index = -1
	_selected_cmd_index = 0
	_selected_skill_index = 0
	_pending_skill = null


func _on_mode_changed(new_mode: GameState.Mode) -> void:
	visible = (new_mode == GameState.Mode.COMBAT)
	if not visible:
		_reset_input_state()
		_clear_vfx_layer()
		_stop_cursor_bounce()
		_release_command_focus()
		_battle_stage.visible = false
		_encounter_overlay.visible = false


func _on_transition_state_changed(active: bool) -> void:
	if active or not visible or combat_manager == null:
		return
	if combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	if _input_sub_mode == InputSubMode.COMMAND:
		call_deferred("_focus_attack_command")
	elif _input_sub_mode == InputSubMode.SKILL_SELECT:
		call_deferred("_focus_first_enabled_skill")


func _on_encounter_intro_started(enemies: Array) -> void:
	_reset_input_state()
	_clear_battle_log_ui()
	_apply_battle_background()
	_rebuild_enemy_slots(enemies)
	_refresh_localized_texts()
	visible = true
	_refresh_all()


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_localized_texts()
	if _input_sub_mode == InputSubMode.SKILL_SELECT:
		_rebuild_skill_menu(_get_active_character())
	_refresh_target_header()


func _refresh_localized_texts() -> void:
	if _attack_btn != null:
		_attack_btn.text = LocalizationManager.t("UI_CMD_ATTACK")
	if _skill_btn != null:
		_skill_btn.text = LocalizationManager.t("UI_CMD_SKILL")
	if _defend_btn != null:
		_defend_btn.text = LocalizationManager.t("UI_CMD_DEFEND")
	if _flee_btn != null:
		_flee_btn.text = LocalizationManager.t("UI_CMD_FLEE")
	if _cancel_btn != null:
		_cancel_btn.text = LocalizationManager.t("UI_CMD_CANCEL")
	if _encounter_label != null:
		_encounter_label.text = LocalizationManager.t("COMBAT_ENCOUNTER_BANNER")


func _on_combat_started(enemies: Array) -> void:
	_reset_input_state()
	_apply_battle_background()
	if _enemy_slots.size() != enemies.size():
		_rebuild_enemy_slots(enemies)
	visible = true
	_refresh_all()
	call_deferred("_focus_attack_command")


func _on_input_member_changed(member_index: int) -> void:
	_reset_input_state()
	_refresh_all()
	if member_index >= 0:
		call_deferred("_focus_attack_command")
	else:
		_release_command_focus()


func _on_combat_state_changed() -> void:
	_refresh_all()


func _on_battle_log_cleared() -> void:
	_clear_battle_log_ui()


func _on_battle_log_line(text: String, color: Color) -> void:
	_battle_log_lines.append(text)
	if _battle_log_vbox == null:
		return
	var line_label: Label = Label.new()
	line_label.text = text
	line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_label.add_theme_font_size_override("font_size", 18)
	line_label.add_theme_color_override("font_color", color)
	line_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
	line_label.add_theme_constant_override("shadow_offset_x", 1)
	line_label.add_theme_constant_override("shadow_offset_y", 1)
	_battle_log_vbox.add_child(line_label)


func _clear_battle_log_ui() -> void:
	_battle_log_lines.clear()
	if _battle_log_vbox == null:
		return
	for child: Node in _battle_log_vbox.get_children():
		_battle_log_vbox.remove_child(child)
		child.queue_free()


func _on_combat_ended(_result: String) -> void:
	_reset_input_state()
	_clear_vfx_layer()
	_stop_cursor_bounce()
	_release_command_focus()
	_battle_stage.visible = false
	_encounter_overlay.visible = false
	visible = false


func _get_active_character() -> CharacterData:
	if combat_manager == null or party_manager == null:
		return null
	var idx: int = combat_manager.get_current_input_member_index()
	var members: Array[CharacterData] = party_manager.get_members()
	if idx < 0 or idx >= members.size():
		return null
	return members[idx]


func _on_attack_pressed() -> void:
	if _is_transition_locked():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	var alive_enemies: Array[int] = combat_manager.get_alive_enemy_indices()
	if alive_enemies.is_empty():
		return
	_pending_skill = null
	_selected_target_index = alive_enemies[0]
	_set_input_sub_mode(InputSubMode.ENEMY_TARGETING)


func _on_skill_pressed() -> void:
	if _is_transition_locked():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	var ch: CharacterData = _get_active_character()
	if ch == null or not ch.has_skills():
		return
	_pending_skill = null
	_rebuild_skill_menu(ch)
	_set_input_sub_mode(InputSubMode.SKILL_SELECT)


func _on_skill_item_pressed(skill_idx: int) -> void:
	if _is_transition_locked():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	if skill_idx < 0 or skill_idx >= _skill_list_items.size():
		return
	var ch: CharacterData = _get_active_character()
	var skill: SkillData = _skill_list_items[skill_idx]
	if ch == null or skill == null or not ch.has_mp(skill.mp_cost):
		return

	match skill.target_type:
		SkillData.TargetType.ENEMY_SINGLE:
			var alive_enemies: Array[int] = combat_manager.get_alive_enemy_indices()
			if alive_enemies.is_empty():
				return
			_pending_skill = skill
			_selected_target_index = alive_enemies[0]
			_set_input_sub_mode(InputSubMode.ENEMY_TARGETING)
		SkillData.TargetType.ALLY_SINGLE:
			if party_manager == null:
				return
			var alive_allies: Array[int] = party_manager.get_alive_indices()
			if alive_allies.is_empty():
				return
			_pending_skill = skill
			_selected_ally_target_index = alive_allies[0]
			_set_input_sub_mode(InputSubMode.ALLY_TARGETING)
		SkillData.TargetType.ENEMY_ALL, SkillData.TargetType.ALLY_ALL:
			_pending_skill = null
			_set_input_sub_mode(InputSubMode.COMMAND)
			combat_manager.submit_command(
				CombatManager.ActionType.SKILL,
				-1,
				skill.display_name,
				skill
			)


func _on_defend_pressed() -> void:
	if _is_transition_locked() or combat_manager == null:
		return
	_pending_skill = null
	_set_input_sub_mode(InputSubMode.COMMAND)
	combat_manager.submit_command(CombatManager.ActionType.DEFEND)


func _on_flee_pressed() -> void:
	if _is_transition_locked() or combat_manager == null:
		return
	_pending_skill = null
	_set_input_sub_mode(InputSubMode.COMMAND)
	combat_manager.submit_command(CombatManager.ActionType.FLEE)


func _on_cancel_pressed() -> void:
	if _is_transition_locked():
		return
	if _input_sub_mode == InputSubMode.ALLY_TARGETING:
		_set_input_sub_mode(InputSubMode.SKILL_SELECT)
		return
	if _input_sub_mode == InputSubMode.ENEMY_TARGETING:
		if _pending_skill != null:
			_set_input_sub_mode(InputSubMode.SKILL_SELECT)
		else:
			_set_input_sub_mode(InputSubMode.COMMAND)
		return
	if _input_sub_mode == InputSubMode.SKILL_SELECT:
		_pending_skill = null
		_set_input_sub_mode(InputSubMode.COMMAND)
		return
	if combat_manager != null and combat_manager.can_cancel_command():
		combat_manager.cancel_previous_command()


func _on_enemy_slot_gui_input(event: InputEvent, slot_idx: int) -> void:
	if _is_transition_locked() or _input_sub_mode != InputSubMode.ENEMY_TARGETING:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_try_select_enemy_target(slot_idx)


func _on_enemy_slot_hovered(slot_idx: int) -> void:
	if _is_transition_locked() or _input_sub_mode != InputSubMode.ENEMY_TARGETING or combat_manager == null:
		return
	if slot_idx >= 0 and slot_idx < combat_manager.enemies.size() and combat_manager.enemies[slot_idx].is_alive():
		_selected_target_index = slot_idx
		_refresh_enemy_slots()
		_refresh_target_header()


func _on_party_card_gui_input(event: InputEvent, slot_idx: int) -> void:
	if _is_transition_locked() or _input_sub_mode != InputSubMode.ALLY_TARGETING:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_try_select_ally_target(slot_idx)


func _on_party_card_hovered(slot_idx: int) -> void:
	if _is_transition_locked() or _input_sub_mode != InputSubMode.ALLY_TARGETING or party_manager == null:
		return
	var members: Array[CharacterData] = party_manager.get_members()
	if slot_idx >= 0 and slot_idx < members.size() and members[slot_idx].is_alive():
		_selected_ally_target_index = slot_idx
		_refresh_party_cards()
		_refresh_target_header()


func _try_select_enemy_target(slot_idx: int) -> void:
	if combat_manager == null or _input_sub_mode != InputSubMode.ENEMY_TARGETING:
		return
	if slot_idx < 0 or slot_idx >= combat_manager.enemies.size():
		return
	if not combat_manager.enemies[slot_idx].is_alive():
		return

	var chosen_skill: SkillData = _pending_skill
	_reset_input_state()
	_stop_cursor_bounce()

	if chosen_skill != null:
		combat_manager.submit_command(
			CombatManager.ActionType.SKILL,
			slot_idx,
			chosen_skill.display_name,
			chosen_skill
		)
	else:
		combat_manager.submit_command(CombatManager.ActionType.ATTACK, slot_idx)


func _try_select_ally_target(slot_idx: int) -> void:
	if combat_manager == null or party_manager == null or _input_sub_mode != InputSubMode.ALLY_TARGETING:
		return
	var members: Array[CharacterData] = party_manager.get_members()
	if slot_idx < 0 or slot_idx >= members.size() or not members[slot_idx].is_alive():
		return
	if _pending_skill == null:
		return

	var chosen_skill: SkillData = _pending_skill
	_reset_input_state()
	combat_manager.submit_command(
		CombatManager.ActionType.SKILL,
		slot_idx,
		chosen_skill.display_name,
		chosen_skill
	)


func _set_target_selection_mode(enabled: bool) -> void:
	_set_input_sub_mode(InputSubMode.ENEMY_TARGETING if enabled else InputSubMode.COMMAND)


func _set_input_sub_mode(new_mode: InputSubMode) -> void:
	_input_sub_mode = new_mode
	_selecting_target = (
		new_mode == InputSubMode.ENEMY_TARGETING
		or new_mode == InputSubMode.ALLY_TARGETING
	)
	if new_mode == InputSubMode.ENEMY_TARGETING or new_mode == InputSubMode.ALLY_TARGETING:
		_release_command_focus()
	elif new_mode == InputSubMode.COMMAND:
		_selected_target_index = -1
		_selected_ally_target_index = -1
		_selected_cmd_index = 0
		_stop_cursor_bounce()
	elif new_mode == InputSubMode.SKILL_SELECT:
		_selected_target_index = -1
		_selected_ally_target_index = -1
		_stop_cursor_bounce()

	_refresh_all()

	if new_mode == InputSubMode.COMMAND:
		call_deferred("_focus_attack_command")
	elif new_mode == InputSubMode.SKILL_SELECT:
		call_deferred("_focus_first_enabled_skill")


func _rebuild_skill_menu(ch: CharacterData) -> void:
	for child: Node in _skill_buttons_vbox.get_children():
		_skill_buttons_vbox.remove_child(child)
		child.queue_free()
	_skill_buttons.clear()
	_skill_list_items.clear()
	_selected_skill_index = -1

	if ch == null:
		_skill_mp_label.text = "MP: 0 / 0"
		_skill_desc_label.text = ""
		return

	_skill_mp_label.text = "MP: %d / %d" % [ch.cmp, ch.mmp]
	var valid_skills: Array[SkillData] = ch.get_valid_skills()
	for i: int in range(valid_skills.size()):
		var sk: SkillData = valid_skills[i]
		var btn: Button = Button.new()
		btn.text = "%s (MP %d)" % [LocalizationManager.t(sk.display_name), sk.mp_cost]
		btn.custom_minimum_size = Vector2(0.0, 36.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_stylebox_override("focus", _make_focus_style())
		btn.disabled = not ch.has_mp(sk.mp_cost)
		var idx_capture: int = i
		btn.pressed.connect(func() -> void: _on_skill_item_pressed(idx_capture))
		btn.focus_entered.connect(func() -> void:
			_selected_skill_index = idx_capture
			_update_skill_description()
		)
		btn.mouse_entered.connect(func() -> void:
			if not btn.disabled and _input_sub_mode == InputSubMode.SKILL_SELECT:
				_selected_skill_index = idx_capture
				btn.grab_focus()
				_update_skill_description()
		)
		_skill_buttons_vbox.add_child(btn)
		_skill_buttons.append(btn)
		_skill_list_items.append(sk)

	_update_skill_description()


func _update_skill_description() -> void:
	if _skill_desc_label == null:
		return
	if _selected_skill_index >= 0 and _selected_skill_index < _skill_list_items.size():
		_skill_desc_label.text = LocalizationManager.t(_skill_list_items[_selected_skill_index].description)
	elif not _skill_list_items.is_empty():
		_skill_desc_label.text = LocalizationManager.t("UI_SKILL_MP_LACK")
	else:
		_skill_desc_label.text = ""


func _refresh_all() -> void:
	_sync_phase_panels()
	_refresh_actor_and_standing()
	_refresh_command_buttons()
	_refresh_enemy_slots()
	_refresh_target_header()
	_refresh_party_cards()


func _sync_phase_panels() -> void:
	if combat_manager == null:
		return

	var current_phase: CombatManager.Phase = combat_manager.phase
	match current_phase:
		CombatManager.Phase.ENCOUNTER_INTRO:
			_battle_stage.visible = false
			_encounter_overlay.visible = true
			_top_left_actor_panel.visible = false
			_command_panel.visible = false
			_skill_panel.visible = false
			_standing_panel.visible = false
			_top_right_target_panel.visible = false
			_battle_log_panel.visible = false
			_party_bar.visible = true
		CombatManager.Phase.INPUT_PHASE:
			_battle_stage.visible = true
			_encounter_overlay.visible = false
			_top_left_actor_panel.visible = true
			_command_panel.visible = (_input_sub_mode == InputSubMode.COMMAND)
			_skill_panel.visible = (_input_sub_mode == InputSubMode.SKILL_SELECT)
			_standing_panel.visible = (
				_input_sub_mode == InputSubMode.COMMAND
				or _input_sub_mode == InputSubMode.SKILL_SELECT
			)
			_top_right_target_panel.visible = (
				_input_sub_mode == InputSubMode.ENEMY_TARGETING
				or _input_sub_mode == InputSubMode.ALLY_TARGETING
			)
			_battle_log_panel.visible = false
			_party_bar.visible = true
		CombatManager.Phase.EXECUTE_PHASE, CombatManager.Phase.ENDING:
			_battle_stage.visible = true
			_encounter_overlay.visible = false
			_top_left_actor_panel.visible = false
			_command_panel.visible = false
			_skill_panel.visible = false
			_standing_panel.visible = false
			_top_right_target_panel.visible = false
			_battle_log_panel.visible = true
			_party_bar.visible = true
		_:
			_battle_stage.visible = false
			_encounter_overlay.visible = false


func _refresh_actor_and_standing() -> void:
	if combat_manager == null or party_manager == null:
		return

	var active_idx: int = combat_manager.get_current_input_member_index()
	var members: Array[CharacterData] = party_manager.get_members()
	if active_idx < 0 or active_idx >= members.size():
		_actor_name_label.text = ""
		return

	var ch: CharacterData = members[active_idx]
	_actor_name_label.text = ch.display_name

	var standing_tex: Texture2D = ch.resolve_standing_texture()
	if standing_tex != null:
		_standing_tex_rect.texture = standing_tex
		_standing_tex_rect.texture_filter = _get_2d_filter()
		_standing_tex_rect.visible = true
		_standing_fallback_panel.visible = false
	else:
		_standing_tex_rect.texture = null
		_standing_tex_rect.visible = false
		_standing_fallback_panel.visible = true
		_standing_fallback_initial.text = ch.display_name.left(1) if not ch.display_name.is_empty() else "?"
		_standing_fallback_name.text = ch.display_name

	_update_standing_layout()


func _update_standing_layout() -> void:
	if _standing_tex_rect == null or _standing_fallback_panel == null:
		return

	var vp_size: Vector2 = size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1152.0, 648.0)

	var target_h: float = vp_size.y * standing_height_ratio
	var max_w: float = maxf(220.0, vp_size.x * 0.56 - standing_right_margin)

	if _standing_tex_rect.texture != null:
		var tex_size: Vector2 = _standing_tex_rect.texture.get_size()
		var aspect: float = tex_size.x / maxf(1.0, tex_size.y)
		var draw_h: float = target_h
		var draw_w: float = draw_h * aspect
		if draw_w > max_w:
			draw_w = max_w
			draw_h = draw_w / maxf(0.01, aspect)

		_standing_tex_rect.offset_right = -standing_right_margin
		_standing_tex_rect.offset_left = -standing_right_margin - draw_w
		_standing_tex_rect.offset_bottom = standing_bottom_offset
		_standing_tex_rect.offset_top = standing_bottom_offset - draw_h

	var fb_w: float = minf(target_h * 0.62, max_w)
	_standing_fallback_panel.offset_right = -standing_right_margin
	_standing_fallback_panel.offset_left = -standing_right_margin - fb_w
	_standing_fallback_panel.offset_bottom = standing_bottom_offset
	_standing_fallback_panel.offset_top = standing_bottom_offset - target_h


func _refresh_command_buttons() -> void:
	if combat_manager == null:
		return

	var is_command_input: bool = (
		combat_manager.phase == CombatManager.Phase.INPUT_PHASE
		and _input_sub_mode == InputSubMode.COMMAND
	)
	var active_ch: CharacterData = _get_active_character()
	var can_use_skill_menu: bool = is_command_input and active_ch != null and active_ch.has_skills()

	_attack_btn.disabled = not is_command_input
	_skill_btn.disabled = not can_use_skill_menu
	_defend_btn.disabled = not is_command_input
	_flee_btn.disabled = not is_command_input
	_cancel_btn.disabled = (not is_command_input) or (not combat_manager.can_cancel_command())


func _refresh_target_header() -> void:
	if combat_manager == null:
		_target_name_label.text = ""
		return

	if _input_sub_mode == InputSubMode.ENEMY_TARGETING:
		if _top_right_target_style != null:
			_top_right_target_style.border_color = PANEL_BORDER_TARGET
		_target_name_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.72))
		if _selected_target_index >= 0 and _selected_target_index < combat_manager.enemies.size():
			_target_name_label.text = combat_manager.enemies[_selected_target_index].display_name
		else:
			_target_name_label.text = ""
	elif _input_sub_mode == InputSubMode.ALLY_TARGETING and party_manager != null:
		if _top_right_target_style != null:
			_top_right_target_style.border_color = PANEL_BORDER_HEAL
		_target_name_label.add_theme_color_override("font_color", Color(0.72, 1.0, 0.80))
		var members: Array[CharacterData] = party_manager.get_members()
		if _selected_ally_target_index >= 0 and _selected_ally_target_index < members.size():
			_target_name_label.text = members[_selected_ally_target_index].display_name
		else:
			_target_name_label.text = ""
	else:
		_target_name_label.text = ""


func _refresh_enemy_slots() -> void:
	if combat_manager == null:
		return

	var is_enemy_targeting: bool = (_input_sub_mode == InputSubMode.ENEMY_TARGETING)
	var active_cursor_label: Label = null
	for i: int in range(mini(_enemy_slots.size(), combat_manager.enemies.size())):
		var slot: Dictionary = _enemy_slots[i]
		var enemy: CombatManager.EnemyInstance = combat_manager.enemies[i]
		var slot_root: Control = slot["slot_root"]
		var cursor_label: Label = slot["cursor_label"]

		var alive: bool = enemy.is_alive()
		var is_targeted: bool = is_enemy_targeting and alive and i == _selected_target_index
		cursor_label.visible = is_targeted
		if is_targeted:
			active_cursor_label = cursor_label

		slot_root.mouse_default_cursor_shape = (
			Control.CURSOR_POINTING_HAND if (is_enemy_targeting and alive)
			else Control.CURSOR_ARROW
		)

	if active_cursor_label != null:
		_start_cursor_bounce(active_cursor_label)
	else:
		_stop_cursor_bounce()


func _refresh_party_cards() -> void:
	if party_manager == null:
		return
	var members: Array[CharacterData] = party_manager.get_members()
	var active_idx: int = combat_manager.get_current_input_member_index() if combat_manager != null else -1
	var is_ally_targeting: bool = (_input_sub_mode == InputSubMode.ALLY_TARGETING)

	for i: int in range(mini(_party_cards.size(), members.size())):
		var card: Dictionary = _party_cards[i]
		var ch: CharacterData = members[i]
		var panel: PanelContainer = card["panel"]
		var style: StyleBoxFlat = card["style"]
		var face_fallback: ColorRect = card["face_fallback"]
		var face_initial: Label = card["face_initial"]
		var face_tex_rect: TextureRect = card["face_tex"]
		var name_label: Label = card["name_label"]
		var ally_cursor_label: Label = card["ally_cursor_label"]
		var hp_value_label: Label = card["hp_value_label"]
		var hp_bar: ProgressBar = card["hp_bar"]
		var hp_fill_style: StyleBoxFlat = card["hp_fill_style"]

		var alive: bool = ch.is_alive()
		var hp_ratio: float = clampf(float(ch.chp) / float(maxi(1, ch.mhp)), 0.0, 1.0)
		var is_ally_target: bool = is_ally_targeting and alive and i == _selected_ally_target_index

		var face_tex: Texture2D = ch.resolve_face_texture()
		if face_tex != null:
			face_tex_rect.texture = face_tex
			face_tex_rect.texture_filter = _get_2d_filter()
			face_tex_rect.visible = true
			face_fallback.visible = false
		else:
			face_tex_rect.texture = null
			face_tex_rect.visible = false
			face_fallback.visible = true
			face_initial.text = ch.display_name.left(1) if not ch.display_name.is_empty() else "?"

		name_label.text = ch.display_name
		ally_cursor_label.visible = is_ally_target
		hp_value_label.text = str(ch.chp)
		hp_bar.max_value = float(ch.mhp)
		hp_bar.value = float(ch.chp)
		panel.mouse_default_cursor_shape = (
			Control.CURSOR_POINTING_HAND if (is_ally_targeting and alive)
			else Control.CURSOR_ARROW
		)

		if not alive:
			hp_fill_style.bg_color = HP_FILL_LOW
			hp_value_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))
			name_label.add_theme_color_override("font_color", Color(0.85, 0.45, 0.45))
			style.border_color = PANEL_BORDER_DEAD
			panel.modulate = Color(0.45, 0.45, 0.50, 0.90)
		else:
			if hp_ratio > 0.5:
				hp_fill_style.bg_color = HP_FILL_HIGH
				hp_value_label.add_theme_color_override("font_color", Color(0.96, 0.98, 0.96))
			elif hp_ratio > 0.25:
				hp_fill_style.bg_color = HP_FILL_MID
				hp_value_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40))
			else:
				hp_fill_style.bg_color = HP_FILL_LOW
				hp_value_label.add_theme_color_override("font_color", Color(1.0, 0.44, 0.38))

			name_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96))
			if is_ally_target:
				style.border_color = PANEL_BORDER_HEAL
			elif i == active_idx:
				style.border_color = PANEL_BORDER_ACTIVE
			else:
				style.border_color = PANEL_BORDER_NORMAL
			panel.modulate = Color.WHITE


func _on_enemy_damaged(enemy_index: int, _damage: int, defeated: bool) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_slots.size():
		return

	var slot: Dictionary = _enemy_slots[enemy_index]
	var slot_root: Control = slot["slot_root"]
	var visual_root: Control = slot["visual_root"]

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(visual_root, "modulate", Color(2.0, 0.45, 0.45, 1.0), 0.04)
	tween.chain().tween_property(visual_root, "modulate", Color.WHITE, 0.14)

	var shake_tween: Tween = create_tween()
	shake_tween.tween_property(visual_root, "position:x", -12.0, 0.045)
	shake_tween.tween_property(visual_root, "position:x", 12.0, 0.045)
	shake_tween.tween_property(visual_root, "position:x", -6.0, 0.045)
	shake_tween.tween_property(visual_root, "position:x", 0.0, 0.045)

	if defeated:
		var fade_tween: Tween = create_tween()
		fade_tween.tween_interval(0.14)
		fade_tween.tween_property(slot_root, "modulate:a", 0.0, 0.22)


func _on_ally_damaged(member_index: int, _damage: int, defeated: bool) -> void:
	if player_controller != null:
		player_controller.play_screen_shake(0.09, 0.22)

	_play_ui_shake()

	if member_index >= 0 and member_index < _party_cards.size():
		var card: Dictionary = _party_cards[member_index]
		var panel: PanelContainer = card["panel"]
		var end_modulate: Color = Color(0.45, 0.45, 0.50, 0.90) if defeated else Color.WHITE
		var flash_tween: Tween = create_tween()
		flash_tween.tween_property(panel, "modulate", Color(1.0, 0.45, 0.45, 1.0), 0.05)
		flash_tween.tween_property(panel, "modulate", end_modulate, 0.18)


func _on_ally_healed(member_index: int, _heal_amount: int) -> void:
	if member_index < 0 or member_index >= _party_cards.size():
		return
	var card: Dictionary = _party_cards[member_index]
	var panel: PanelContainer = card["panel"]
	var flash_tween: Tween = create_tween()
	flash_tween.tween_property(panel, "modulate", Color(0.60, 1.0, 0.72, 1.0), 0.06)
	flash_tween.tween_property(panel, "modulate", Color.WHITE, 0.24)


func _on_skill_vfx_requested(skill: SkillData, target_is_ally: bool, target_indices: Array[int]) -> void:
	if skill == null:
		return

	var target_controls: Array[Control] = []
	if target_is_ally:
		for idx: int in target_indices:
			if idx >= 0 and idx < _party_cards.size():
				var card_panel: Control = _party_cards[idx]["panel"] as Control
				if is_instance_valid(card_panel):
					target_controls.append(card_panel)
	else:
		for idx: int in target_indices:
			if idx >= 0 and idx < _enemy_slots.size():
				var enemy_ctrl: Control = _enemy_slots[idx]["visual_root"] as Control
				if is_instance_valid(enemy_ctrl):
					target_controls.append(enemy_ctrl)

	play_skill_vfx(skill, target_controls)


## 범용 스킬 VFX 재생기.
## - skill.vfx_preset != null: BaseVFX.tscn으로 VFXPreset 우선 재생 (공용 셰이더 + HDR Glow + 스파크)
## - skill.vfx_scene != null: 하위 호환 커스텀 .tscn 자동 재생 및 안전 소멸
## - 모두 null: skill.vfx_color 기반 코드 섬광 플래시 폴백 재생
func play_skill_vfx(skill: SkillData, target_controls: Array[Control] = []) -> void:
	if skill == null or _vfx_layer == null:
		return

	var spawn_positions: Array[Vector2] = _resolve_vfx_spawn_positions(skill, target_controls)
	var duration: float = maxf(0.1, skill.vfx_duration)

	for local_pos: Vector2 in spawn_positions:
		if skill.vfx_preset != null:
			_spawn_preset_vfx(skill.vfx_preset, local_pos)
		elif skill.vfx_scene != null:
			_spawn_scene_vfx(skill.vfx_scene, local_pos, skill.vfx_color, duration)
		else:
			_spawn_fallback_vfx(local_pos, skill.vfx_color, duration)


func _spawn_preset_vfx(preset: VFXPreset, local_pos: Vector2) -> void:
	if BASE_VFX_SCENE == null or preset == null:
		return
	var inst: Node = BASE_VFX_SCENE.instantiate()
	if not (inst is BaseVFX):
		if inst != null:
			inst.queue_free()
		return
	var base_vfx: BaseVFX = inst as BaseVFX
	_vfx_layer.add_child(base_vfx)
	base_vfx.position = local_pos
	base_vfx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_vfx.play_preset(preset, true)


func _resolve_vfx_spawn_positions(skill: SkillData, target_controls: Array[Control]) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var layer_origin: Vector2 = _vfx_layer.global_position

	if skill.vfx_spawn_mode == SkillData.SpawnMode.SCREEN_CENTER or target_controls.is_empty():
		var center_global: Vector2
		if skill.effect_type == SkillData.EffectType.DAMAGE and _enemy_stage != null and _enemy_stage.size.length_squared() > 1.0:
			center_global = _enemy_stage.get_global_rect().get_center()
		else:
			center_global = _vfx_layer.get_global_rect().get_center()
		positions.append(center_global - layer_origin)
		return positions

	for ctrl: Control in target_controls:
		if is_instance_valid(ctrl):
			var center_global: Vector2 = ctrl.get_global_rect().get_center()
			positions.append(center_global - layer_origin)

	if positions.is_empty():
		positions.append(_vfx_layer.get_global_rect().get_center() - layer_origin)
	return positions


func _spawn_scene_vfx(vfx_scene: PackedScene, local_pos: Vector2, color: Color, duration: float) -> void:
	var inst: Node = vfx_scene.instantiate()
	if inst == null:
		return

	_vfx_layer.add_child(inst)
	if inst is Control:
		var ctrl: Control = inst as Control
		ctrl.position = local_pos
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif inst is Node2D:
		(inst as Node2D).position = local_pos

	_set_vfx_mouse_ignore_recursive(inst)

	if inst.has_method("play"):
		inst.call("play", color, duration)
	else:
		_auto_start_custom_vfx_node(inst, color)

	# 커스텀 .tscn이 스스로 queue_free()하지 않더라도 메모리 누수를 방지하는 안전 타이머
	var timer: SceneTreeTimer = get_tree().create_timer(duration + 0.15)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(inst):
			inst.queue_free()
	)


func _set_vfx_mouse_ignore_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_set_vfx_mouse_ignore_recursive(child)


func _auto_start_custom_vfx_node(node: Node, color: Color) -> void:
	if node is AnimatedSprite2D:
		var anim_sp: AnimatedSprite2D = node as AnimatedSprite2D
		anim_sp.modulate = color
		anim_sp.play()
	elif node is CPUParticles2D:
		var cpu_p: CPUParticles2D = node as CPUParticles2D
		cpu_p.color = color
		cpu_p.restart()
		cpu_p.emitting = true
	elif node is GPUParticles2D:
		var gpu_p: GPUParticles2D = node as GPUParticles2D
		gpu_p.modulate = color
		gpu_p.restart()
		gpu_p.emitting = true
	elif node is AnimationPlayer:
		var anim_player: AnimationPlayer = node as AnimationPlayer
		var anims: PackedStringArray = anim_player.get_animation_list()
		if not anims.is_empty():
			anim_player.play(anims[0])

	for child: Node in node.get_children():
		_auto_start_custom_vfx_node(child, color)


func _spawn_fallback_vfx(local_pos: Vector2, color: Color, duration: float) -> void:
	var holder: Control = Control.new()
	holder.name = "FallbackVfx"
	holder.position = local_pos
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vfx_layer.add_child(holder)

	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var outer: Polygon2D = Polygon2D.new()
	outer.material = add_mat
	outer.color = color
	outer.polygon = PackedVector2Array([
		Vector2(0, -64), Vector2(22, -22), Vector2(64, 0), Vector2(22, 22),
		Vector2(0, 64), Vector2(-22, 22), Vector2(-64, 0), Vector2(-22, -22),
	])
	outer.scale = Vector2(0.25, 0.25)
	holder.add_child(outer)

	var core: Polygon2D = Polygon2D.new()
	core.material = add_mat
	core.color = color.lerp(Color.WHITE, 0.7)
	core.polygon = PackedVector2Array([
		Vector2(0, -34), Vector2(24, -24), Vector2(34, 0), Vector2(24, 24),
		Vector2(0, 34), Vector2(-24, 24), Vector2(-34, 0), Vector2(-24, -24),
	])
	core.scale = Vector2(0.25, 0.25)
	holder.add_child(core)

	var tween: Tween = holder.create_tween()
	tween.set_parallel(true)
	tween.tween_property(outer, "scale", Vector2(1.35, 1.35), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(core, "scale", Vector2(1.15, 1.15), duration * 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(holder, "modulate:a", 0.0, duration * 0.80).set_delay(duration * 0.20)
	tween.finished.connect(func() -> void:
		if is_instance_valid(holder):
			holder.queue_free()
	)


func _clear_vfx_layer() -> void:
	if _vfx_layer == null:
		return
	for child: Node in _vfx_layer.get_children():
		_vfx_layer.remove_child(child)
		child.queue_free()


func _play_ui_shake() -> void:
	if _ui_shake_tween != null and _ui_shake_tween.is_running():
		_ui_shake_tween.kill()
	position = Vector2.ZERO
	_ui_shake_tween = create_tween()
	_ui_shake_tween.tween_property(self, "position", Vector2(-6.0, 3.0), 0.045)
	_ui_shake_tween.tween_property(self, "position", Vector2(6.0, -3.0), 0.045)
	_ui_shake_tween.tween_property(self, "position", Vector2(-3.0, 2.0), 0.045)
	_ui_shake_tween.tween_property(self, "position", Vector2.ZERO, 0.045)
