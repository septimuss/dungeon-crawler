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
const FALLBACK_BATTLE_BG_COLOR: Color = UIPalette.BG_DIM
const BASE_VFX_SCENE: PackedScene = preload("res://scenes/vfx/base_vfx.tscn")
const VFX_CANVAS_LAYER_INDEX: int = 2
const COMBAT_HUD_CANVAS_LAYER_INDEX: int = 10

const PANEL_BG: Color = Color(UIPalette.SURFACE_MAIN.r, UIPalette.SURFACE_MAIN.g, UIPalette.SURFACE_MAIN.b, UIPalette.PANEL_MAIN_ALPHA)
const PANEL_BG_SOFT: Color = Color(UIPalette.SURFACE_MAIN.r, UIPalette.SURFACE_MAIN.g, UIPalette.SURFACE_MAIN.b, 0.72)
const PANEL_BORDER_NORMAL: Color = UIPalette.BORDER_STRONG
const PANEL_BORDER_ACTIVE: Color = UIPalette.ACCENT_GOLD
const PANEL_BORDER_TARGET: Color = UIPalette.ACCENT_ORANGE
const PANEL_BORDER_HEAL: Color = UIPalette.STATUS_SUCCESS
const PANEL_BORDER_DEAD: Color = UIPalette.STATUS_DANGER
const HP_FILL_HIGH: Color = UIPalette.STATUS_SUCCESS
const HP_FILL_MID: Color = UIPalette.ACCENT_GOLD
const HP_FILL_LOW: Color = UIPalette.STATUS_DANGER
const HP_BG_COLOR: Color = UIPalette.SURFACE_SUB

# SPEC-12 / SPEC-16: Streamlined top-level combat character commands (Skill & Spell separated per SPEC-12).
# Cancel (Space), Repeat (R), Auto-Attack (T) are remappable InputMap actions.
# Hide & Steal are shown strictly inside the Skill submenu when owned by the actor.
const CMD_TEXT_KEYS: Array[String] = [
	"UI_CMD_ATTACK",
	"UI_CMD_SKILL",
	"UI_CMD_SPELL",
	"UI_CMD_ITEM",
	"UI_CMD_DEFEND",
	"UI_CMD_FLEE",
]

enum InputSubMode {
	COMMAND,
	SKILL_SELECT,
	ENEMY_TARGETING,
	ALLY_TARGETING,
	ITEM_SELECT,
	SPELL_SELECT,
}

var _input_sub_mode: InputSubMode = InputSubMode.COMMAND
var _selecting_target: bool = false
var _selected_target_index: int = -1
var _selected_ally_target_index: int = -1
var _selected_cmd_index: int = 0
var _selected_skill_index: int = 0
var _pending_data_skill: Dictionary = {}
var _pending_spell: Dictionary = {}
var _pending_item_entry: Dictionary = {}
var _pending_special_cmd: String = "" # "ambush" / "steal" when initiated from SKILL_SELECT
var _pending_enemy_action: CombatManager.ActionType = CombatManager.ActionType.ATTACK
var _identify_service: IdentifyService = IdentifyService.new()

# 전체 전투 무대 (배경 + 적 + 커맨드/타겟/배틀로그, ENCOUNTER_INTRO 중에는 숨김)
var _battle_stage: Control
var _battle_bg_fallback: ColorRect
var _battle_bg_tex: TextureRect
var _battle_bg_scrim: ColorRect

# 대형 몬스터 영역
var _enemy_stage: Control
var _enemy_container: HBoxContainer
var _enemy_slots: Array[Dictionary] = []

# 우측 캐릭터 스탠딩 영역 (공용 StandingPortraitUI, COMMAND/SKILL_SELECT 전용)
var _standing_ui: StandingPortraitUI

# 상단 좌측 행동 캐릭터 이름 (COMMAND / TARGETING)
var _top_left_actor_panel: PanelContainer
var _actor_name_label: Label

# 좌측 세로 커맨드 버튼 스택 (COMMAND 전용 — SPEC-12 스킬/주문 분리 포함 6종 캐릭터 액션)
var _command_panel: PanelContainer
var _attack_btn: Button
var _skill_btn: Button
var _spell_btn: Button
var _item_btn: Button
var _defend_btn: Button
var _flee_btn: Button
var _command_buttons: Array[Button] = []

# 좌측 하단 동적 단축키 힌트 스트립 (INPUT_PHASE / COMMAND 전용)
var _shortcut_hint_label: RichTextLabel
var _shortcut_hint_plain: String = ""

# 좌측 스킬 선택 서브 메뉴 (SKILL_SELECT 전용)
var _skill_panel: PanelContainer
var _skill_header_label: Label
var _skill_buttons_vbox: VBoxContainer
var _skill_desc_label: Label
var _skill_buttons: Array[Button] = []
var _skill_entries: Array[Dictionary] = []

# 상단 우측 대상 이름 (ENEMY_TARGETING / ALLY_TARGETING 전용)
var _top_right_target_panel: PanelContainer
var _target_name_label: Label

# 상단 좌측 간략 배틀 로그창 (EXECUTE_PHASE / ENDING 전용)
var _battle_log_panel: PanelContainer
var _battle_log_vbox: VBoxContainer
var _battle_log_lines: Array[String] = []

# 조우 배너 팝업 (ENCOUNTER_INTRO 전용 — 3D 던전 뷰 위에 표시)
var _encounter_overlay: Control
var _encounter_banner_panel: PanelContainer
var _encounter_label: Label

# 하단 공용 고정 6슬롯 파티 바 (전투 4단계 전체 공통 유지 — PartyBarUI 단일 소스)
var _party_bar_ui: PartyBarUI
var _party_cards: Array[Dictionary] = []

# 최상단 스킬 VFX 재생 레이어 (Glow 대상 CanvasLayer: layer = 2 <= background_canvas_max_layer)
var _vfx_canvas_layer: CanvasLayer
var _vfx_layer: Control

# 전투 HUD 오버레이 레이어 (Glow 비영향 CanvasLayer: layer = 10 > background_canvas_max_layer)
var _combat_hud_layer: CanvasLayer
var _combat_hud_root: Control

var _ui_shake_tween: Tween
var _cursor_bounce_tween: Tween
var _vfx_spawn_history: Array[Dictionary] = []


func _ready() -> void:
	CombatInputActions.ensure_default_actions()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_layout()
	_sync_child_canvas_layers()
	_connect_signals()
	if not resized.is_connected(_update_standing_layout):
		resized.connect(_update_standing_layout)
	_update_standing_layout()
	_refresh_party_cards()
	_refresh_shortcut_hint()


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


func get_party_bar_ui() -> PartyBarUI:
	return _party_bar_ui


func get_standing_portrait_ui() -> StandingPortraitUI:
	return _standing_ui


func get_command_buttons() -> Array[Button]:
	return _command_buttons


func get_selected_command_index() -> int:
	return _selected_cmd_index


func get_skill_buttons() -> Array[Button]:
	return _skill_buttons


func get_skill_entries() -> Array[Dictionary]:
	return _skill_entries


func get_skill_button() -> Button:
	return _skill_btn


func get_spell_button() -> Button:
	return _spell_btn


func get_item_button() -> Button:
	return _item_btn


func get_input_sub_mode() -> InputSubMode:
	return _input_sub_mode


func get_battle_log_panel() -> PanelContainer:
	return _battle_log_panel


func get_battle_log_line_labels() -> Array[Label]:
	var out: Array[Label] = []
	if _battle_log_vbox == null:
		return out
	for child: Node in _battle_log_vbox.get_children():
		if child is Label:
			out.append(child as Label)
	return out


func get_command_panel() -> PanelContainer:
	return _command_panel


func get_shortcut_hint_text() -> String:
	return _shortcut_hint_plain


func is_shortcut_hint_visible() -> bool:
	return _shortcut_hint_label != null and _shortcut_hint_label.visible


func _input(event: InputEvent) -> void:
	if not visible or combat_manager == null:
		return
	if _is_transition_locked():
		return
	if _is_blocking_overlay_open():
		return
	if game_state != null and game_state.current_mode != GameState.Mode.COMBAT:
		return
	if not (event is InputEventKey):
		return

	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	# 조우 배너 / 실행 / 종료 단계에서는 모든 전투 입력(R/T/Space 포함)을 일절 처리하지 않고 차단
	if combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		if _is_ui_control_key(key_ev.physical_keycode):
			get_viewport().set_input_as_handled()
		return

	# SPEC-16 Section 4.2 & 4.3: Remappable combat_cancel (Space) + Escape fallback
	var is_cancel: bool = (
		CombatInputActions.is_action_just_pressed(event, CombatInputActions.ACTION_CANCEL)
		or key_ev.physical_keycode == KEY_ESCAPE
	)

	# SPEC-16 Section 4.3: combat_repeat (R) & combat_auto_attack (T) strictly guarded to COMMAND top-level ONLY
	var is_repeat: bool = CombatInputActions.is_action_just_pressed(event, CombatInputActions.ACTION_REPEAT)
	var is_auto_attack: bool = CombatInputActions.is_action_just_pressed(event, CombatInputActions.ACTION_AUTO_ATTACK)

	if is_repeat or is_auto_attack:
		if _input_sub_mode != InputSubMode.COMMAND:
			return
		if is_repeat:
			_on_repeat_pressed()
		else:
			_on_auto_attack_pressed()
		get_viewport().set_input_as_handled()
		return

	if is_cancel:
		_on_cancel_pressed()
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
		InputSubMode.SKILL_SELECT, InputSubMode.SPELL_SELECT, InputSubMode.ITEM_SELECT:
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


func _is_blocking_overlay_open() -> bool:
	var hud_parent: Node = get_parent()
	var main_root: Node = hud_parent.get_parent() if hud_parent != null else null
	if main_root != null:
		var dlg: Node = main_root.get_node_or_null("DialogUI")
		if dlg != null:
			if dlg.has_method("is_open") and bool(dlg.call("is_open")):
				return true
			if dlg is CanvasLayer and (dlg as CanvasLayer).visible:
				return true
		var town_node: Node = main_root.get_node_or_null("DebugHUD/TownUI")
		if town_node != null and town_node.has_method("get_modal_popup"):
			var t_mp: Variant = town_node.call("get_modal_popup")
			if t_mp != null and t_mp.has_method("is_open") and bool(t_mp.call("is_open")):
				return true
		var camp_node: Node = main_root.get_node_or_null("DebugHUD/CampUI")
		if camp_node != null and camp_node.has_method("get_modal_popup"):
			var c_mp: Variant = camp_node.call("get_modal_popup")
			if c_mp != null and c_mp.has_method("is_open") and bool(c_mp.call("is_open")):
				return true
	return false


func _is_ui_control_key(keycode: int) -> bool:
	return keycode in [
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN,
		KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_M, KEY_R, KEY_T,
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
		if not combat_manager.vfx_requested.is_connected(_on_vfx_requested):
			combat_manager.vfx_requested.connect(_on_vfx_requested)
		if not combat_manager.spell_vfx_requested.is_connected(_on_spell_vfx_requested):
			combat_manager.spell_vfx_requested.connect(_on_spell_vfx_requested)
		if not combat_manager.direct_vfx_requested.is_connected(_on_direct_vfx_requested):
			combat_manager.direct_vfx_requested.connect(_on_direct_vfx_requested)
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

	# 1-C. 우측 캐릭터 스탠딩 일러스트 (공용 StandingPortraitUI, 몬스터 앞 / 파티 바·커맨드 뒤)
	_standing_ui = StandingPortraitUI.new()
	_standing_ui.name = "StandingPortraitUI"
	_standing_ui.standing_height_ratio = standing_height_ratio
	_standing_ui.standing_right_margin = standing_right_margin
	_standing_ui.standing_bottom_offset = standing_bottom_offset
	_standing_ui.use_pixel_filter = use_pixel_filter
	_standing_ui.visible = false
	_battle_stage.add_child(_standing_ui)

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
	var reg: AssetRegistry = _get_asset_registry()
	_top_left_actor_panel = PanelContainer.new()
	_top_left_actor_panel.name = "TopLeftActorPanel"
	_top_left_actor_panel.anchor_left = 0.0
	_top_left_actor_panel.anchor_top = 0.0
	_top_left_actor_panel.offset_left = 20.0
	_top_left_actor_panel.offset_top = 18.0
	_top_left_actor_panel.offset_right = 240.0
	_top_left_actor_panel.offset_bottom = 64.0
	_top_left_actor_panel.add_theme_stylebox_override("panel", UIStyleKit.get_panel_style("panel_box_compact", "", reg))
	_top_left_actor_panel.visible = false
	_combat_hud_root.add_child(_top_left_actor_panel)

	var actor_margin: MarginContainer = MarginContainer.new()
	actor_margin.add_theme_constant_override("margin_left", 4)
	actor_margin.add_theme_constant_override("margin_right", 4)
	actor_margin.add_theme_constant_override("margin_top", 0)
	actor_margin.add_theme_constant_override("margin_bottom", 0)
	_top_left_actor_panel.add_child(actor_margin)

	_actor_name_label = Label.new()
	_actor_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_actor_name_label.add_theme_font_size_override("font_size", 20)
	_actor_name_label.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
	actor_margin.add_child(_actor_name_label)

	# 1-E. 좌측 세로 1열 커맨드 버튼 스택 (SPEC-12 스킬/주문 분리 + SPEC-16 캐릭터 액션 전용)
	_command_panel = PanelContainer.new()
	_command_panel.name = "CommandPanel"
	_command_panel.anchor_left = 0.0
	_command_panel.anchor_top = 0.0
	_command_panel.offset_left = 20.0
	_command_panel.offset_top = 72.0
	_command_panel.offset_right = 264.0
	_command_panel.offset_bottom = 412.0
	_command_panel.add_theme_stylebox_override("panel", UIStyleKit.get_panel_style("panel_box", "", reg))
	_command_panel.visible = false
	_combat_hud_root.add_child(_command_panel)

	var cmd_vbox: VBoxContainer = VBoxContainer.new()
	cmd_vbox.add_theme_constant_override("separation", 8)
	_command_panel.add_child(cmd_vbox)

	_attack_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_ATTACK"), 0)
	_attack_btn.pressed.connect(_on_attack_pressed)
	cmd_vbox.add_child(_attack_btn)

	_skill_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_SKILL"), 1)
	_skill_btn.pressed.connect(_on_skill_pressed)
	cmd_vbox.add_child(_skill_btn)

	_spell_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_SPELL"), 2)
	_spell_btn.pressed.connect(_on_spell_pressed)
	cmd_vbox.add_child(_spell_btn)

	_item_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_ITEM"), 3)
	_item_btn.pressed.connect(_on_item_pressed)
	cmd_vbox.add_child(_item_btn)

	_defend_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_DEFEND"), 4)
	_defend_btn.pressed.connect(_on_defend_pressed)
	cmd_vbox.add_child(_defend_btn)

	_flee_btn = _create_cmd_button(LocalizationManager.t("UI_CMD_FLEE"), 5)
	_flee_btn.pressed.connect(_on_flee_pressed)
	cmd_vbox.add_child(_flee_btn)

	_command_buttons = [
		_attack_btn,
		_skill_btn,
		_spell_btn,
		_item_btn,
		_defend_btn,
		_flee_btn,
	]

	# 1-E1. 좌측 하단 동적 단축키 힌트 스트립 (INPUT_PHASE / COMMAND 전용, 비대화형)
	_shortcut_hint_label = RichTextLabel.new()
	_shortcut_hint_label.name = "CombatShortcutHint"
	_shortcut_hint_label.anchor_left = 0.0
	_shortcut_hint_label.anchor_top = 1.0
	_shortcut_hint_label.anchor_bottom = 1.0
	_shortcut_hint_label.offset_left = 24.0
	_shortcut_hint_label.offset_right = 560.0
	_shortcut_hint_label.offset_top = -168.0
	_shortcut_hint_label.offset_bottom = -142.0
	_shortcut_hint_label.bbcode_enabled = true
	_shortcut_hint_label.scroll_active = false
	_shortcut_hint_label.fit_content = false
	_shortcut_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shortcut_hint_label.add_theme_font_size_override("normal_font_size", 14)
	_shortcut_hint_label.add_theme_color_override("default_color", UIPalette.TEXT_MUTED)
	_shortcut_hint_label.visible = false
	_combat_hud_root.add_child(_shortcut_hint_label)

	# 1-E2. 좌측 스킬 선택 서브 메뉴 (SKILL_SELECT / ITEM_SELECT 전용, 커맨드 영역 대체)
	_skill_panel = PanelContainer.new()
	_skill_panel.name = "SkillPanel"
	_skill_panel.anchor_left = 0.0
	_skill_panel.anchor_top = 0.0
	_skill_panel.offset_left = 20.0
	_skill_panel.offset_top = 72.0
	_skill_panel.offset_right = 310.0
	_skill_panel.offset_bottom = 358.0
	_skill_panel.custom_minimum_size = Vector2(290.0, 0.0)
	_skill_panel.add_theme_stylebox_override("panel", UIStyleKit.get_panel_style("panel_box", "", reg))
	_skill_panel.visible = false
	_combat_hud_root.add_child(_skill_panel)

	var skill_outer_vbox: VBoxContainer = VBoxContainer.new()
	skill_outer_vbox.add_theme_constant_override("separation", 8)
	_skill_panel.add_child(skill_outer_vbox)

	_skill_header_label = Label.new()
	_skill_header_label.name = "SkillHeaderLabel"
	_skill_header_label.add_theme_font_size_override("font_size", 15)
	_skill_header_label.add_theme_color_override("font_color", UIPalette.STATUS_INFO)
	skill_outer_vbox.add_child(_skill_header_label)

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
	_skill_desc_label.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	skill_outer_vbox.add_child(_skill_desc_label)

	# 1-F. 상단 우측 대상 이름 박스 (ENEMY_TARGETING / ALLY_TARGETING 전용)
	_top_right_target_panel = PanelContainer.new()
	_top_right_target_panel.name = "TopRightTargetPanel"
	_top_right_target_panel.anchor_left = 1.0
	_top_right_target_panel.anchor_right = 1.0
	_top_right_target_panel.anchor_top = 0.0
	_top_right_target_panel.offset_left = -260.0
	_top_right_target_panel.offset_right = -20.0
	_top_right_target_panel.offset_top = 18.0
	_top_right_target_panel.offset_bottom = 64.0
	_top_right_target_panel.add_theme_stylebox_override("panel", UIStyleKit.get_panel_style("panel_box_compact", "", reg))
	_top_right_target_panel.visible = false
	_combat_hud_root.add_child(_top_right_target_panel)

	var target_margin: MarginContainer = MarginContainer.new()
	target_margin.add_theme_constant_override("margin_left", 4)
	target_margin.add_theme_constant_override("margin_right", 4)
	target_margin.add_theme_constant_override("margin_top", 0)
	target_margin.add_theme_constant_override("margin_bottom", 0)
	_top_right_target_panel.add_child(target_margin)

	_target_name_label = Label.new()
	_target_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_target_name_label.add_theme_font_size_override("font_size", 20)
	_target_name_label.add_theme_color_override("font_color", UIPalette.ACCENT_ORANGE)
	target_margin.add_child(_target_name_label)

	# 1-G. 상단 좌측 간략 배틀 로그창 (460px 폭, panel_box_9slice.png TILE 바인딩, 최대 5줄 순차 출력 여유 확보)
	_battle_log_panel = PanelContainer.new()
	_battle_log_panel.name = "BattleLogPanel"
	_battle_log_panel.anchor_left = 0.0
	_battle_log_panel.anchor_top = 0.0
	_battle_log_panel.offset_left = 20.0
	_battle_log_panel.offset_top = 18.0
	_battle_log_panel.offset_right = 480.0
	_battle_log_panel.offset_bottom = 200.0
	_battle_log_panel.custom_minimum_size = Vector2(460.0, 148.0)
	_battle_log_panel.add_theme_stylebox_override("panel", UIStyleKit.get_panel_style("panel_box", "", reg))
	_battle_log_panel.visible = false
	_combat_hud_root.add_child(_battle_log_panel)

	_battle_log_vbox = VBoxContainer.new()
	_battle_log_vbox.name = "BattleLogLines"
	_battle_log_vbox.add_theme_constant_override("separation", 6)
	_battle_log_panel.add_child(_battle_log_vbox)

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
	_encounter_banner_panel.add_theme_stylebox_override("panel", UIStyleKit.get_panel_style("panel_box", "", reg))
	_encounter_overlay.add_child(_encounter_banner_panel)

	_encounter_label = Label.new()
	_encounter_label.name = "EncounterLabel"
	_encounter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_encounter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_encounter_label.add_theme_font_size_override("font_size", 32)
	_encounter_label.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
	_encounter_label.text = LocalizationManager.t("COMBAT_ENCOUNTER_BANNER")
	_encounter_banner_panel.add_child(_encounter_label)

	# =========================================================
	# 3. 하단 공용 고정 6슬롯 파티 바 (전투 4단계 전체 공통 유지 — PartyBarUI 재사용)
	# =========================================================
	_party_bar_ui = PartyBarUI.new()
	_party_bar_ui.name = "PartyBarUI"
	_party_bar_ui.use_pixel_filter = use_pixel_filter
	_party_bar_ui.anchor_left = 0.5
	_party_bar_ui.anchor_right = 0.5
	_party_bar_ui.anchor_top = 1.0
	_party_bar_ui.anchor_bottom = 1.0
	_party_bar_ui.offset_left = -PartyBarUI.BAR_SIZE.x * 0.5
	_party_bar_ui.offset_right = PartyBarUI.BAR_SIZE.x * 0.5
	_party_bar_ui.offset_top = -PartyBarUI.BAR_SIZE.y - 12.0
	_party_bar_ui.offset_bottom = -12.0
	_party_bar_ui.slot_clicked.connect(_on_party_slot_clicked)
	_party_bar_ui.slot_hovered.connect(_on_party_slot_hovered)
	add_child(_party_bar_ui)
	_party_cards = _party_bar_ui.get_slot_cards()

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


func _get_asset_registry() -> AssetRegistry:
	return game_state.asset_registry if game_state != null else null


func _create_cmd_button(label_text: String, btn_index: int) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 44.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 16)
	MenuStyleHelper.apply_menu_button_style(btn, label_text, btn_index == _selected_cmd_index, false, null, _get_asset_registry())
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled and _input_sub_mode == InputSubMode.COMMAND:
			_selected_cmd_index = btn_index
			_refresh_command_button_styles()
	)
	return btn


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

	# 적 상단 중앙 타겟 커서 영역 (icon_cursor_diamond.png 스프라이트 + ▼ 폴백)
	var cursor_holder: Control = Control.new()
	cursor_holder.name = "CursorHolder"
	cursor_holder.custom_minimum_size = Vector2(0.0, 38.0)
	cursor_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(cursor_holder)

	var cursor_tex: Texture2D = UIStyleKit.get_texture("icon_cursor", "", _get_asset_registry())
	var cursor_node: Control
	if cursor_tex != null:
		var cursor_icon: TextureRect = TextureRect.new()
		cursor_icon.name = "TargetCursor"
		cursor_icon.set_anchors_preset(Control.PRESET_CENTER)
		cursor_icon.offset_left = -12.0
		cursor_icon.offset_right = 12.0
		cursor_icon.offset_top = -12.0
		cursor_icon.offset_bottom = 12.0
		cursor_icon.custom_minimum_size = Vector2(24.0, 24.0)
		cursor_icon.size = Vector2(24.0, 24.0)
		cursor_icon.texture = cursor_tex
		cursor_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cursor_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cursor_icon.texture_filter = _get_2d_filter()
		cursor_icon.visible = false
		cursor_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cursor_holder.add_child(cursor_icon)
		cursor_node = cursor_icon
	else:
		var cursor_label: Label = Label.new()
		cursor_label.name = "TargetCursor"
		cursor_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		cursor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cursor_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cursor_label.add_theme_font_size_override("font_size", 28)
		cursor_label.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
		cursor_label.text = "▼"
		cursor_label.visible = false
		cursor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cursor_holder.add_child(cursor_label)
		cursor_node = cursor_label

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
		"cursor_label": cursor_node,
		"cursor_base_y": cursor_node.position.y,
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


func _focus_attack_command() -> void:
	if not visible or _input_sub_mode != InputSubMode.COMMAND:
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	_selected_cmd_index = 0
	_refresh_command_button_styles()


func _is_submenu_mode(mode: InputSubMode = _input_sub_mode) -> bool:
	return (
		mode == InputSubMode.SKILL_SELECT
		or mode == InputSubMode.SPELL_SELECT
		or mode == InputSubMode.ITEM_SELECT
	)


func _focus_first_enabled_skill() -> void:
	if not visible or not _is_submenu_mode():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	for i: int in range(_skill_buttons.size()):
		if not _skill_buttons[i].disabled:
			_selected_skill_index = i
			_refresh_skill_button_styles()
			_update_skill_description()
			return
	_selected_skill_index = -1
	_refresh_skill_button_styles()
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
			_refresh_command_button_styles()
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
			_refresh_skill_button_styles()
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
		var ctrl: Control = slot["cursor_label"] as Control
		if is_instance_valid(ctrl):
			ctrl.position.y = float(slot.get("cursor_base_y", 0.0))


func _start_cursor_bounce(cursor_ctrl: Control, base_y: float = 0.0) -> void:
	_stop_cursor_bounce()
	if cursor_ctrl == null or not is_instance_valid(cursor_ctrl):
		return
	cursor_ctrl.position.y = base_y
	_cursor_bounce_tween = create_tween()
	_cursor_bounce_tween.set_loops()
	_cursor_bounce_tween.set_trans(Tween.TRANS_SINE)
	_cursor_bounce_tween.set_ease(Tween.EASE_IN_OUT)
	_cursor_bounce_tween.tween_property(cursor_ctrl, "position:y", base_y + 7.0, 0.32)
	_cursor_bounce_tween.tween_property(cursor_ctrl, "position:y", base_y, 0.32)


func _reset_input_state() -> void:
	_input_sub_mode = InputSubMode.COMMAND
	_selecting_target = false
	_selected_target_index = -1
	_selected_ally_target_index = -1
	_selected_cmd_index = 0
	_selected_skill_index = 0
	_pending_data_skill = {}
	_pending_spell = {}
	_pending_item_entry = {}
	_pending_special_cmd = ""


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
	elif _is_submenu_mode():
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
	elif _input_sub_mode == InputSubMode.SPELL_SELECT:
		_rebuild_spell_menu(_get_active_character())
	elif _input_sub_mode == InputSubMode.ITEM_SELECT:
		_rebuild_item_menu()
	_refresh_target_header()


func _refresh_localized_texts() -> void:
	_refresh_command_button_styles()
	_refresh_shortcut_hint()
	if _encounter_label != null:
		_encounter_label.text = LocalizationManager.t("COMBAT_ENCOUNTER_BANNER")


func _refresh_shortcut_hint() -> void:
	_shortcut_hint_plain = CombatInputActions.format_shortcut_hint_plain()
	if _shortcut_hint_label != null:
		_shortcut_hint_label.text = CombatInputActions.format_shortcut_hint_bbcode()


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
	return party_manager.get_member_at(idx)


func _on_attack_pressed() -> void:
	if _is_transition_locked():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	var alive_enemies: Array[int] = combat_manager.get_alive_enemy_indices()
	if alive_enemies.is_empty():
		return
	_pending_enemy_action = CombatManager.ActionType.ATTACK
	_selected_target_index = alive_enemies[0]
	_set_input_sub_mode(InputSubMode.ENEMY_TARGETING)


func _on_skill_pressed() -> void:
	if _is_transition_locked():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	var ch: CharacterData = _get_active_character()
	var active_idx: int = combat_manager.get_current_input_member_index()
	if ch == null or active_idx < 0 or not combat_manager.has_usable_skill_for_slot(active_idx):
		return
	_pending_data_skill = {}
	_pending_spell = {}
	_pending_item_entry = {}
	_pending_special_cmd = ""
	_rebuild_skill_menu(ch)
	_set_input_sub_mode(InputSubMode.SKILL_SELECT)


func _on_spell_pressed() -> void:
	if _is_transition_locked():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	var ch: CharacterData = _get_active_character()
	var active_idx: int = combat_manager.get_current_input_member_index()
	if ch == null or active_idx < 0 or not combat_manager.has_usable_spell_for_slot(active_idx):
		return
	_pending_data_skill = {}
	_pending_spell = {}
	_pending_item_entry = {}
	_pending_special_cmd = ""
	_rebuild_spell_menu(ch)
	_set_input_sub_mode(InputSubMode.SPELL_SELECT)


func _on_item_pressed() -> void:
	if _is_transition_locked():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	var active_idx: int = combat_manager.get_current_input_member_index()
	if active_idx < 0 or not combat_manager.can_slot_use_items(active_idx):
		return
	_pending_data_skill = {}
	_pending_spell = {}
	_pending_item_entry = {}
	_rebuild_item_menu()
	_set_input_sub_mode(InputSubMode.ITEM_SELECT)


func _on_skill_item_pressed(skill_idx: int) -> void:
	if _is_transition_locked():
		return
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	if skill_idx < 0 or skill_idx >= _skill_entries.size():
		return
	var ch: CharacterData = _get_active_character()
	if ch == null:
		return

	var entry: Dictionary = _skill_entries[skill_idx]
	var entry_kind: String = String(entry.get("kind", "data"))
	if entry_kind == "special_cmd":
		var cmd_id: String = String(entry.get("cmd_id", ""))
		if cmd_id == "hide":
			_pending_special_cmd = ""
			_set_input_sub_mode(InputSubMode.COMMAND)
			combat_manager.submit_command(CombatManager.ActionType.HIDE)
		elif cmd_id == "ambush":
			var alive_e_amb: Array[int] = combat_manager.get_alive_enemy_indices()
			if alive_e_amb.is_empty():
				return
			_pending_special_cmd = "ambush"
			_pending_enemy_action = CombatManager.ActionType.AMBUSH
			_selected_target_index = alive_e_amb[0]
			_set_input_sub_mode(InputSubMode.ENEMY_TARGETING)
		elif cmd_id == "steal":
			var alive_e_st: Array[int] = combat_manager.get_alive_enemy_indices()
			if alive_e_st.is_empty():
				return
			_pending_special_cmd = "steal"
			_pending_enemy_action = CombatManager.ActionType.STEAL
			_selected_target_index = alive_e_st[0]
			_set_input_sub_mode(InputSubMode.ENEMY_TARGETING)
		return

	if entry_kind == "item":
		var sp_def_it: Dictionary = entry.get("spell_def", {}) as Dictionary
		var item_def_it: Dictionary = entry.get("item_def", {}) as Dictionary
		var inst_it: Dictionary = entry.get("instance", {}) as Dictionary
		var it_scope: String = String(sp_def_it.get("target_scope", "self"))
		var it_eff: String = String(sp_def_it.get("effect_type", ""))
		var db_it: DataDB = game_state.data_db if game_state != null else null
		var it_label: String = LocalizationManager.t(_identify_service.get_display_name_key(inst_it, db_it)) if db_it != null else String(item_def_it.get("id", ""))
		match it_scope:
			"single_enemy", "enemy_group":
				var alive_enemies_it: Array[int] = combat_manager.get_alive_enemy_indices()
				if alive_enemies_it.is_empty():
					return
				_pending_data_skill = {}
				_pending_spell = {}
				_pending_item_entry = entry
				_selected_target_index = alive_enemies_it[0]
				_set_input_sub_mode(InputSubMode.ENEMY_TARGETING)
			"single_ally":
				if party_manager == null:
					return
				var target_slot_it: int = -1
				if it_eff == "revive":
					for s_i: int in range(PartyManager.MAX_PARTY_SIZE):
						var m_it: CharacterData = party_manager.get_member_at(s_i)
						if m_it != null and not m_it.is_alive():
							target_slot_it = s_i
							break
					if target_slot_it < 0:
						var occ_it: Array[int] = party_manager.get_occupied_slot_indices()
						target_slot_it = occ_it[0] if not occ_it.is_empty() else 0
				else:
					var alive_allies_it: Array[int] = party_manager.get_alive_indices()
					if alive_allies_it.is_empty():
						return
					target_slot_it = alive_allies_it[0]
				_pending_data_skill = {}
				_pending_spell = {}
				_pending_item_entry = entry
				_selected_ally_target_index = target_slot_it
				_set_input_sub_mode(InputSubMode.ALLY_TARGETING)
			_:
				_pending_data_skill = {}
				_pending_spell = {}
				_pending_item_entry = {}
				_set_input_sub_mode(InputSubMode.COMMAND)
				combat_manager.submit_command(
					CombatManager.ActionType.ITEM,
					-1,
					it_label,
					"",
					"",
					String(entry.get("instance_id", "")),
					String(entry.get("slot_key", ""))
				)
		return

	if entry_kind == "spell":
		var sp_def: Dictionary = entry.get("spell_def", {}) as Dictionary
		var active_idx_sp: int = combat_manager.get_current_input_member_index()
		if sp_def.is_empty() or not combat_manager.can_cast_combat_spell(active_idx_sp, sp_def):
			return
		var sp_scope: String = String(sp_def.get("target_scope", "self"))
		var sp_eff: String = String(sp_def.get("effect_type", ""))
		match sp_scope:
			"single_enemy", "enemy_group":
				var alive_enemies_sp: Array[int] = combat_manager.get_alive_enemy_indices()
				if alive_enemies_sp.is_empty():
					return
				_pending_data_skill = {}
				_pending_spell = sp_def
				_selected_target_index = alive_enemies_sp[0]
				_set_input_sub_mode(InputSubMode.ENEMY_TARGETING)
			"single_ally":
				if party_manager == null:
					return
				var target_slot: int = -1
				if sp_eff == "revive":
					for s_i: int in range(PartyManager.MAX_PARTY_SIZE):
						var m: CharacterData = party_manager.get_member_at(s_i)
						if m != null and not m.is_alive():
							target_slot = s_i
							break
					if target_slot < 0:
						var occ: Array[int] = party_manager.get_occupied_slot_indices()
						target_slot = occ[0] if not occ.is_empty() else 0
				else:
					var alive_allies_sp: Array[int] = party_manager.get_alive_indices()
					if alive_allies_sp.is_empty():
						return
					target_slot = alive_allies_sp[0]
				_pending_data_skill = {}
				_pending_spell = sp_def
				_selected_ally_target_index = target_slot
				_set_input_sub_mode(InputSubMode.ALLY_TARGETING)
			_:
				_pending_data_skill = {}
				_pending_spell = {}
				_set_input_sub_mode(InputSubMode.COMMAND)
				combat_manager.submit_command(
					CombatManager.ActionType.SPELL,
					-1,
					LocalizationManager.t(String(sp_def.get("name_key", String(sp_def.get("id", ""))))),
					"",
					String(sp_def.get("id", ""))
				)
		return

	if entry_kind == "data":
		var sk_def: Dictionary = entry.get("skill_def", {}) as Dictionary
		var active_idx: int = combat_manager.get_current_input_member_index()
		if sk_def.is_empty() or not combat_manager.can_use_data_skill(active_idx, sk_def):
			return
		var scope: String = String(sk_def.get("target_scope", "self"))
		match scope:
			"enemy_single", "enemy_group":
				var alive_enemies: Array[int] = combat_manager.get_alive_enemy_indices()
				if alive_enemies.is_empty():
					return
				_pending_data_skill = sk_def
				_selected_target_index = alive_enemies[0]
				_set_input_sub_mode(InputSubMode.ENEMY_TARGETING)
			"ally_single":
				if party_manager == null:
					return
				var alive_allies: Array[int] = party_manager.get_alive_indices()
				if alive_allies.is_empty():
					return
				_pending_data_skill = sk_def
				_selected_ally_target_index = alive_allies[0]
				_set_input_sub_mode(InputSubMode.ALLY_TARGETING)
			_:
				_pending_data_skill = {}
				_set_input_sub_mode(InputSubMode.COMMAND)
				combat_manager.submit_command(
					CombatManager.ActionType.SKILL,
					-1,
					LocalizationManager.t(String(sk_def.get("name_key", String(sk_def.get("id", ""))))),
					String(sk_def.get("id", ""))
				)
		return


func _on_defend_pressed() -> void:
	if _is_transition_locked() or combat_manager == null:
		return
	_set_input_sub_mode(InputSubMode.COMMAND)
	combat_manager.submit_command(CombatManager.ActionType.DEFEND)


func _on_flee_pressed() -> void:
	if _is_transition_locked() or combat_manager == null:
		return
	_set_input_sub_mode(InputSubMode.COMMAND)
	combat_manager.submit_command(CombatManager.ActionType.FLEE)


func _on_cancel_pressed() -> void:
	if _is_transition_locked():
		return
	if _input_sub_mode == InputSubMode.ALLY_TARGETING:
		if not _pending_item_entry.is_empty():
			_set_input_sub_mode(InputSubMode.ITEM_SELECT)
		elif not _pending_spell.is_empty():
			_set_input_sub_mode(InputSubMode.SPELL_SELECT)
		else:
			_set_input_sub_mode(InputSubMode.SKILL_SELECT)
		return
	if _input_sub_mode == InputSubMode.ENEMY_TARGETING:
		if not _pending_item_entry.is_empty():
			_set_input_sub_mode(InputSubMode.ITEM_SELECT)
		elif not _pending_spell.is_empty():
			_set_input_sub_mode(InputSubMode.SPELL_SELECT)
		elif not _pending_data_skill.is_empty() or not _pending_special_cmd.is_empty():
			_pending_special_cmd = ""
			_pending_enemy_action = CombatManager.ActionType.ATTACK
			_set_input_sub_mode(InputSubMode.SKILL_SELECT)
		else:
			_set_input_sub_mode(InputSubMode.COMMAND)
		return
	if _is_submenu_mode():
		_pending_data_skill = {}
		_pending_spell = {}
		_pending_item_entry = {}
		_pending_special_cmd = ""
		_set_input_sub_mode(InputSubMode.COMMAND)
		return
	if combat_manager != null and combat_manager.can_cancel_command():
		combat_manager.cancel_previous_command()


func _on_repeat_pressed() -> void:
	if _is_transition_locked() or combat_manager == null:
		return
	if combat_manager.phase != CombatManager.Phase.INPUT_PHASE or _input_sub_mode != InputSubMode.COMMAND:
		return
	if not combat_manager.has_repeat_commands():
		return
	_set_input_sub_mode(InputSubMode.COMMAND)
	combat_manager.submit_repeat_commands()


func _on_auto_attack_pressed() -> void:
	if _is_transition_locked() or combat_manager == null:
		return
	if combat_manager.phase != CombatManager.Phase.INPUT_PHASE or _input_sub_mode != InputSubMode.COMMAND:
		return
	_set_input_sub_mode(InputSubMode.COMMAND)
	combat_manager.submit_auto_attack_commands()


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


func _on_party_slot_clicked(slot_idx: int) -> void:
	if _is_transition_locked() or _input_sub_mode != InputSubMode.ALLY_TARGETING:
		return
	_try_select_ally_target(slot_idx)


func _on_party_slot_hovered(slot_idx: int) -> void:
	if _is_transition_locked() or _input_sub_mode != InputSubMode.ALLY_TARGETING or party_manager == null:
		return
	var ch: CharacterData = party_manager.get_member_at(slot_idx)
	if ch != null and ch.is_alive():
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

	var chosen_data_skill: Dictionary = _pending_data_skill.duplicate(true)
	var chosen_spell: Dictionary = _pending_spell.duplicate(true)
	var chosen_item: Dictionary = _pending_item_entry.duplicate(true)
	var chosen_action: CombatManager.ActionType = _pending_enemy_action
	_pending_enemy_action = CombatManager.ActionType.ATTACK
	_pending_data_skill = {}
	_pending_spell = {}
	_pending_item_entry = {}
	_reset_input_state()
	_stop_cursor_bounce()

	if not chosen_item.is_empty():
		var db_e: DataDB = game_state.data_db if game_state != null else null
		var inst_e: Dictionary = chosen_item.get("instance", {}) as Dictionary
		var label_e: String = LocalizationManager.t(_identify_service.get_display_name_key(inst_e, db_e)) if db_e != null else ""
		combat_manager.submit_command(
			CombatManager.ActionType.ITEM,
			slot_idx,
			label_e,
			"",
			"",
			String(chosen_item.get("instance_id", "")),
			String(chosen_item.get("slot_key", ""))
		)
	elif not chosen_data_skill.is_empty():
		combat_manager.submit_command(
			CombatManager.ActionType.SKILL,
			slot_idx,
			LocalizationManager.t(String(chosen_data_skill.get("name_key", String(chosen_data_skill.get("id", ""))))),
			String(chosen_data_skill.get("id", ""))
		)
	elif not chosen_spell.is_empty():
		combat_manager.submit_command(
			CombatManager.ActionType.SPELL,
			slot_idx,
			LocalizationManager.t(String(chosen_spell.get("name_key", String(chosen_spell.get("id", ""))))),
			"",
			String(chosen_spell.get("id", ""))
		)
	else:
		combat_manager.submit_command(chosen_action, slot_idx)


func _try_select_ally_target(slot_idx: int) -> void:
	if combat_manager == null or party_manager == null or _input_sub_mode != InputSubMode.ALLY_TARGETING:
		return
	var target_ch: CharacterData = party_manager.get_member_at(slot_idx)
	var is_revive_spell: bool = (
		(not _pending_spell.is_empty() and String(_pending_spell.get("effect_type", "")) == "revive")
		or (not _pending_item_entry.is_empty() and String((_pending_item_entry.get("spell_def", {}) as Dictionary).get("effect_type", "")) == "revive")
	)
	if target_ch == null or (not is_revive_spell and not target_ch.is_alive()):
		return
	if _pending_data_skill.is_empty() and _pending_spell.is_empty() and _pending_item_entry.is_empty():
		return

	var chosen_data_skill: Dictionary = _pending_data_skill.duplicate(true)
	var chosen_spell: Dictionary = _pending_spell.duplicate(true)
	var chosen_item: Dictionary = _pending_item_entry.duplicate(true)
	_pending_data_skill = {}
	_pending_spell = {}
	_pending_item_entry = {}
	_reset_input_state()
	if not chosen_item.is_empty():
		var db_a: DataDB = game_state.data_db if game_state != null else null
		var inst_a: Dictionary = chosen_item.get("instance", {}) as Dictionary
		var label_a: String = LocalizationManager.t(_identify_service.get_display_name_key(inst_a, db_a)) if db_a != null else ""
		combat_manager.submit_command(
			CombatManager.ActionType.ITEM,
			slot_idx,
			label_a,
			"",
			"",
			String(chosen_item.get("instance_id", "")),
			String(chosen_item.get("slot_key", ""))
		)
	elif not chosen_data_skill.is_empty():
		combat_manager.submit_command(
			CombatManager.ActionType.SKILL,
			slot_idx,
			LocalizationManager.t(String(chosen_data_skill.get("name_key", String(chosen_data_skill.get("id", ""))))),
			String(chosen_data_skill.get("id", ""))
		)
	else:
		combat_manager.submit_command(
			CombatManager.ActionType.SPELL,
			slot_idx,
			LocalizationManager.t(String(chosen_spell.get("name_key", String(chosen_spell.get("id", ""))))),
			"",
			String(chosen_spell.get("id", ""))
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
	elif _is_submenu_mode(new_mode):
		_selected_target_index = -1
		_selected_ally_target_index = -1
		_stop_cursor_bounce()

	_refresh_all()

	if new_mode == InputSubMode.COMMAND:
		call_deferred("_focus_attack_command")
	elif _is_submenu_mode(new_mode):
		call_deferred("_focus_first_enabled_skill")


func _rebuild_skill_menu(ch: CharacterData) -> void:
	for child: Node in _skill_buttons_vbox.get_children():
		_skill_buttons_vbox.remove_child(child)
		child.queue_free()
	_skill_buttons.clear()
	_skill_entries.clear()
	_selected_skill_index = -1

	if _skill_header_label != null:
		_skill_header_label.text = LocalizationManager.t("UI_CMD_SKILL")
		_skill_header_label.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)

	if ch == null:
		_skill_desc_label.text = ""
		return

	# SPEC-11 / SPEC-12 / SPEC-16: 스킬 전용 서브메뉴 (skills.json ACTIVE 스킬 + 보유 시 숨기/기습 & 훔치기, 주문 분리)
	if combat_manager != null:
		var active_idx: int = combat_manager.get_current_input_member_index()
		var sub_entries: Array[Dictionary] = combat_manager.get_skill_submenu_entries_for_slot(active_idx)
		for entry: Dictionary in sub_entries:
			var idx_capture: int = _skill_entries.size()
			var usable: bool = bool(entry.get("usable", true))
			var btn: Button = _create_skill_entry_button(idx_capture, not usable)
			_skill_buttons_vbox.add_child(btn)
			_skill_buttons.append(btn)
			_skill_entries.append(entry)

	_refresh_skill_button_styles()
	_update_skill_description()


func _rebuild_spell_menu(ch: CharacterData) -> void:
	for child: Node in _skill_buttons_vbox.get_children():
		_skill_buttons_vbox.remove_child(child)
		child.queue_free()
	_skill_buttons.clear()
	_skill_entries.clear()
	_selected_skill_index = -1

	if _skill_header_label != null:
		_skill_header_label.text = LocalizationManager.t("UI_CMD_SPELL")
		_skill_header_label.add_theme_color_override("font_color", UIPalette.STATUS_INFO)

	if ch == null:
		_skill_desc_label.text = ""
		return

	# SPEC-12: 주문(스펠) 전용 서브메뉴 (spells.json 전투용 습득 주문, 티어/잔여 슬롯·[1회]·침묵/슬롯 0 비활성)
	if combat_manager != null:
		var active_idx: int = combat_manager.get_current_input_member_index()
		var spell_entries: Array[Dictionary] = combat_manager.get_spell_submenu_entries_for_slot(active_idx)
		for entry: Dictionary in spell_entries:
			var idx_capture: int = _skill_entries.size()
			var usable: bool = bool(entry.get("usable", true))
			var btn: Button = _create_skill_entry_button(idx_capture, not usable)
			_skill_buttons_vbox.add_child(btn)
			_skill_buttons.append(btn)
			_skill_entries.append(entry)

	_refresh_skill_button_styles()
	_update_skill_description()


func _rebuild_item_menu() -> void:
	for child: Node in _skill_buttons_vbox.get_children():
		_skill_buttons_vbox.remove_child(child)
		child.queue_free()
	_skill_buttons.clear()
	_skill_entries.clear()
	_selected_skill_index = -1

	if _skill_header_label != null:
		_skill_header_label.text = LocalizationManager.t("UI_CMD_ITEM")
		_skill_header_label.add_theme_color_override("font_color", UIPalette.STATUS_TAG)

	if combat_manager != null:
		var active_idx: int = combat_manager.get_current_input_member_index()
		var usable_items: Array[Dictionary] = combat_manager.get_usable_combat_items_for_slot(active_idx)
		for it_entry: Dictionary in usable_items:
			var idx_it: int = _skill_entries.size()
			var btn: Button = _create_skill_entry_button(idx_it, false)
			_skill_buttons_vbox.add_child(btn)
			_skill_buttons.append(btn)
			var copy_entry: Dictionary = it_entry.duplicate(true)
			copy_entry["kind"] = "item"
			_skill_entries.append(copy_entry)

	_refresh_skill_button_styles()
	_update_skill_description()


func _create_skill_entry_button(idx_capture: int, is_disabled: bool) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 36.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 15)
	btn.disabled = is_disabled
	btn.pressed.connect(func() -> void: _on_skill_item_pressed(idx_capture))
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled and _is_submenu_mode():
			_selected_skill_index = idx_capture
			_refresh_skill_button_styles()
			_update_skill_description()
	)
	return btn


func _format_data_skill_cost_tag(slot_idx: int, sk_def: Dictionary) -> String:
	var cost: Dictionary = sk_def.get("cost", {"type": "none", "value": 0}) as Dictionary if sk_def.get("cost", null) is Dictionary else {}
	var cost_type: String = String(cost.get("type", "none"))
	var val: int = int(cost.get("value", 0))
	match cost_type:
		"uses_per_battle":
			var rem: int = combat_manager.get_data_skill_remaining_uses(slot_idx, sk_def) if combat_manager != null else val
			return LocalizationManager.t("UI_SKILL_COST_USES", {"rem": maxi(0, rem), "max": val})
		"hp_flat":
			return LocalizationManager.t("UI_SKILL_COST_HP", {"value": val})
		"hp_pct":
			return LocalizationManager.t("UI_SKILL_COST_HP_PCT", {"value": val})
		"level_drain":
			return LocalizationManager.t("UI_SKILL_COST_LV", {"value": val})
		"spell_slot":
			var params: Dictionary = cost.get("params", {}) as Dictionary if cost.get("params", null) is Dictionary else {}
			return LocalizationManager.t("UI_SKILL_COST_SLOT", {"tier": int(params.get("tier", 1))})
		_:
			return LocalizationManager.t("UI_SKILL_COST_FREE")


func _refresh_skill_button_styles() -> void:
	var reg: AssetRegistry = _get_asset_registry()
	for i: int in range(mini(_skill_buttons.size(), _skill_entries.size())):
		var entry: Dictionary = _skill_entries[i]
		var label_str: String = ""
		var e_kind: String = String(entry.get("kind", "data"))
		if e_kind == "special_cmd":
			label_str = LocalizationManager.t(String(entry.get("name_key", "UI_CMD_SKILL")))
		elif e_kind == "item":
			var inst_i: Dictionary = entry.get("instance", {}) as Dictionary
			var db_i: DataDB = game_state.data_db if game_state != null else null
			var it_name: String = LocalizationManager.t(_identify_service.get_display_name_key(inst_i, db_i)) if db_i != null else String(inst_i.get("item_id", ""))
			if String(entry.get("source", "")) == "equipped":
				label_str = "%s %s" % [it_name, LocalizationManager.t("UI_ITEM_EQUIPPED_TAG")]
			else:
				label_str = "%s x%d" % [it_name, maxi(1, int(inst_i.get("quantity", 1)))]
		elif e_kind == "spell":
			var sp_def: Dictionary = entry.get("spell_def", {}) as Dictionary
			var slot_idx_sp: int = int(entry.get("slot_idx", -1))
			var sp_name: String = LocalizationManager.t(String(sp_def.get("name_key", String(sp_def.get("id", "")))))
			var sc_id: String = String(sp_def.get("school_id", ""))
			var tier_v: int = int(sp_def.get("tier", 1))
			var slot_info: Dictionary = combat_manager.get_spell_slot_for_slot(slot_idx_sp, sc_id, tier_v) if combat_manager != null else {"current": 0, "max": 0}
			var forget_suffix: String = " " + LocalizationManager.t("UI_SPELL_FORGETS_TAG") if bool(sp_def.get("forgets_on_use", false)) else ""
			label_str = "%s (T%d %d/%d)%s" % [sp_name, tier_v, int(slot_info.get("current", 0)), int(slot_info.get("max", 0)), forget_suffix]
		elif e_kind == "data":
			var sk_def: Dictionary = entry.get("skill_def", {}) as Dictionary
			var slot_idx: int = int(entry.get("slot_idx", -1))
			var sk_name: String = LocalizationManager.t(String(sk_def.get("name_key", String(sk_def.get("id", "")))))
			var cost_tag: String = _format_data_skill_cost_tag(slot_idx, sk_def)
			label_str = "%s (%s)" % [sk_name, cost_tag]
		MenuStyleHelper.apply_menu_button_style(
			_skill_buttons[i],
			label_str,
			i == _selected_skill_index,
			_skill_buttons[i].disabled,
			null,
			reg
		)


func _update_skill_description() -> void:
	if _skill_desc_label == null:
		return
	if _selected_skill_index >= 0 and _selected_skill_index < _skill_entries.size():
		var entry: Dictionary = _skill_entries[_selected_skill_index]
		var e_kind: String = String(entry.get("kind", "data"))
		if e_kind == "special_cmd":
			var desc_k: String = String(entry.get("desc_key", ""))
			_skill_desc_label.text = LocalizationManager.t(desc_k) if not desc_k.is_empty() else ""
		elif e_kind == "item":
			var it_def_d: Dictionary = entry.get("item_def", {}) as Dictionary
			var inst_d: Dictionary = entry.get("instance", {}) as Dictionary
			if _identify_service.is_instance_identified(inst_d):
				_skill_desc_label.text = LocalizationManager.t(String(it_def_d.get("desc_key", "")))
			else:
				_skill_desc_label.text = LocalizationManager.t("UI_ITEM_UNIDENTIFIED_DESC")
		elif e_kind == "spell":
			var sp_def: Dictionary = entry.get("spell_def", {}) as Dictionary
			_skill_desc_label.text = LocalizationManager.t(String(sp_def.get("desc_key", "")))
		elif e_kind == "data":
			var sk_def: Dictionary = entry.get("skill_def", {}) as Dictionary
			_skill_desc_label.text = LocalizationManager.t(String(sk_def.get("desc_key", "")))
	elif not _skill_entries.is_empty():
		_skill_desc_label.text = LocalizationManager.t("UI_SKILL_COST_UNAVAILABLE")
	else:
		_skill_desc_label.text = ""


func _refresh_all() -> void:
	_sync_phase_panels()
	_refresh_actor_and_standing()
	_refresh_command_buttons()
	_refresh_shortcut_hint()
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
			if _shortcut_hint_label != null:
				_shortcut_hint_label.visible = false
			_skill_panel.visible = false
			_standing_ui.visible = false
			_top_right_target_panel.visible = false
			_battle_log_panel.visible = false
			_party_bar_ui.visible = true
		CombatManager.Phase.INPUT_PHASE:
			_battle_stage.visible = true
			_encounter_overlay.visible = false
			_top_left_actor_panel.visible = true
			_command_panel.visible = (_input_sub_mode == InputSubMode.COMMAND)
			if _shortcut_hint_label != null:
				_shortcut_hint_label.visible = (_input_sub_mode == InputSubMode.COMMAND)
			_skill_panel.visible = _is_submenu_mode()
			_standing_ui.visible = (
				_input_sub_mode == InputSubMode.COMMAND
				or _is_submenu_mode()
			)
			_top_right_target_panel.visible = (
				_input_sub_mode == InputSubMode.ENEMY_TARGETING
				or _input_sub_mode == InputSubMode.ALLY_TARGETING
			)
			_battle_log_panel.visible = false
			_party_bar_ui.visible = true
		CombatManager.Phase.EXECUTE_PHASE, CombatManager.Phase.ENDING:
			_battle_stage.visible = true
			_encounter_overlay.visible = false
			_top_left_actor_panel.visible = false
			_command_panel.visible = false
			if _shortcut_hint_label != null:
				_shortcut_hint_label.visible = false
			_skill_panel.visible = false
			_standing_ui.visible = false
			_top_right_target_panel.visible = false
			_battle_log_panel.visible = true
			_party_bar_ui.visible = true
		_:
			_battle_stage.visible = false
			_encounter_overlay.visible = false
			if _shortcut_hint_label != null:
				_shortcut_hint_label.visible = false


func _refresh_actor_and_standing() -> void:
	if combat_manager == null or party_manager == null:
		return

	var active_idx: int = combat_manager.get_current_input_member_index()
	var ch: CharacterData = party_manager.get_member_at(active_idx)
	if ch == null:
		_actor_name_label.text = ""
		if _standing_ui != null:
			_standing_ui.clear_character()
		return

	_actor_name_label.text = ch.display_name
	if _standing_ui != null:
		_standing_ui.setup(game_state.asset_registry if game_state != null else null)
		_standing_ui.use_pixel_filter = use_pixel_filter
		_standing_ui.set_character(ch)


func _update_standing_layout() -> void:
	if _standing_ui == null:
		return
	_standing_ui.standing_height_ratio = standing_height_ratio
	_standing_ui.standing_right_margin = standing_right_margin
	_standing_ui.standing_bottom_offset = standing_bottom_offset
	_standing_ui.update_standing_layout()


func _refresh_command_buttons() -> void:
	if combat_manager == null:
		return

	var is_command_input: bool = (
		combat_manager.phase == CombatManager.Phase.INPUT_PHASE
		and _input_sub_mode == InputSubMode.COMMAND
	)
	var active_idx: int = combat_manager.get_current_input_member_index()
	var active_ch: CharacterData = _get_active_character()
	var can_use_skill_menu: bool = (
		is_command_input
		and active_ch != null
		and active_idx >= 0
		and combat_manager.has_usable_skill_for_slot(active_idx)
	)
	var can_use_spell_menu: bool = (
		is_command_input
		and active_ch != null
		and active_idx >= 0
		and combat_manager.has_usable_spell_for_slot(active_idx)
	)
	var can_use_items: bool = (
		is_command_input
		and active_idx >= 0
		and combat_manager.can_slot_use_items(active_idx)
	)

	_attack_btn.disabled = not is_command_input
	_skill_btn.disabled = not can_use_skill_menu
	_spell_btn.disabled = not can_use_spell_menu
	_item_btn.disabled = not can_use_items
	_defend_btn.disabled = not is_command_input
	_flee_btn.disabled = not is_command_input
	_refresh_command_button_styles()


func _refresh_command_button_styles() -> void:
	var reg: AssetRegistry = _get_asset_registry()
	for i: int in range(mini(_command_buttons.size(), CMD_TEXT_KEYS.size())):
		var btn: Button = _command_buttons[i]
		var label_text: String = LocalizationManager.t(CMD_TEXT_KEYS[i])
		MenuStyleHelper.apply_menu_button_style(btn, label_text, i == _selected_cmd_index, btn.disabled, null, reg)


func _refresh_target_header() -> void:
	if combat_manager == null:
		_target_name_label.text = ""
		return

	if _input_sub_mode == InputSubMode.ENEMY_TARGETING:
		_target_name_label.add_theme_color_override("font_color", UIPalette.ACCENT_ORANGE)
		if _selected_target_index >= 0 and _selected_target_index < combat_manager.enemies.size():
			_target_name_label.text = combat_manager.enemies[_selected_target_index].display_name
		else:
			_target_name_label.text = ""
	elif _input_sub_mode == InputSubMode.ALLY_TARGETING and party_manager != null:
		_target_name_label.add_theme_color_override("font_color", UIPalette.STATUS_SUCCESS)
		var target_ally_ch: CharacterData = party_manager.get_member_at(_selected_ally_target_index)
		_target_name_label.text = target_ally_ch.display_name if target_ally_ch != null else ""
	else:
		_target_name_label.text = ""


func _refresh_enemy_slots() -> void:
	if combat_manager == null:
		return

	var is_enemy_targeting: bool = (_input_sub_mode == InputSubMode.ENEMY_TARGETING)
	var active_cursor_ctrl: Control = null
	var active_cursor_base_y: float = 0.0
	for i: int in range(mini(_enemy_slots.size(), combat_manager.enemies.size())):
		var slot: Dictionary = _enemy_slots[i]
		var enemy: CombatManager.EnemyInstance = combat_manager.enemies[i]
		var slot_root: Control = slot["slot_root"]
		var cursor_ctrl: Control = slot["cursor_label"] as Control

		var alive: bool = enemy.is_alive()
		var is_targeted: bool = is_enemy_targeting and alive and i == _selected_target_index
		cursor_ctrl.visible = is_targeted
		if is_targeted:
			active_cursor_ctrl = cursor_ctrl
			active_cursor_base_y = float(slot.get("cursor_base_y", 0.0))

		slot_root.mouse_default_cursor_shape = (
			Control.CURSOR_POINTING_HAND if (is_enemy_targeting and alive)
			else Control.CURSOR_ARROW
		)

	if active_cursor_ctrl != null:
		_start_cursor_bounce(active_cursor_ctrl, active_cursor_base_y)
	else:
		_stop_cursor_bounce()


func _refresh_party_cards() -> void:
	if party_manager == null or _party_bar_ui == null:
		return

	var active_idx: int = combat_manager.get_current_input_member_index() if combat_manager != null else -1
	var is_ally_targeting: bool = (_input_sub_mode == InputSubMode.ALLY_TARGETING)

	var focused_slot: int = -1
	var focus_border_col: Color = PartyBarUI.BORDER_ACTIVE
	if is_ally_targeting and _selected_ally_target_index >= 0:
		focused_slot = _selected_ally_target_index
		focus_border_col = PartyBarUI.BORDER_HEAL
	elif active_idx >= 0:
		focused_slot = active_idx
		focus_border_col = PartyBarUI.BORDER_ACTIVE

	_party_bar_ui.setup(game_state.asset_registry if game_state != null else null)
	_party_bar_ui.use_pixel_filter = use_pixel_filter
	_party_bar_ui.refresh_slots(party_manager.get_slots(), focused_slot, focus_border_col)

	for i: int in range(PartyManager.MAX_PARTY_SIZE):
		var ch: CharacterData = party_manager.get_member_at(i)
		var clickable: bool = is_ally_targeting and ch != null and ch.is_alive()
		_party_bar_ui.set_slot_cursor_shape(i, Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW)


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


func _on_ally_damaged(member_index: int, _damage: int, _defeated: bool) -> void:
	if player_controller != null:
		player_controller.play_screen_shake(0.09, 0.22)

	_play_ui_shake()

	if _party_bar_ui != null:
		# SPEC-16.1: PartyBarUI dims FacePortrait itself to DEAD_PORTRAIT_MODULATE while keeping HP '0' crisp #D14D41
		_party_bar_ui.play_slot_flash(member_index, Color(1.0, 0.45, 0.45, 1.0), Color.WHITE, 0.18)


func _on_ally_healed(member_index: int, _heal_amount: int) -> void:
	if _party_bar_ui != null:
		_party_bar_ui.play_slot_flash(member_index, Color(0.60, 1.0, 0.72, 1.0), Color.WHITE, 0.24)


func _on_vfx_requested(
	preset: VFXPreset,
	vfx_color: Color,
	vfx_duration: float,
	spawn_center: bool,
	target_is_ally: bool,
	target_indices: Array[int]
) -> void:
	var target_controls: Array[Control] = []
	if target_is_ally:
		for idx: int in target_indices:
			var card_panel: Control = _party_bar_ui.get_slot_control(idx) if _party_bar_ui != null else null
			if is_instance_valid(card_panel) and card_panel.visible:
				target_controls.append(card_panel)
	else:
		for idx: int in target_indices:
			if idx >= 0 and idx < _enemy_slots.size():
				var enemy_ctrl: Control = _enemy_slots[idx]["visual_root"] as Control
				if is_instance_valid(enemy_ctrl):
					target_controls.append(enemy_ctrl)

	play_vfx(preset, target_controls, vfx_color, vfx_duration, spawn_center, not target_is_ally)


func _on_spell_vfx_requested(vfx_id: String, target_is_ally: bool, target_indices: Array[int]) -> void:
	var positions: Array[Vector2] = _resolve_target_global_centers(target_is_ally, target_indices)
	if positions.is_empty():
		return
	play_vfx_by_id(vfx_id, positions)


func _on_direct_vfx_requested(
	scene_path: String,
	preset_path: String,
	target_is_ally: bool,
	target_indices: Array[int]
) -> void:
	var positions: Array[Vector2] = _resolve_target_global_centers(target_is_ally, target_indices)
	if positions.is_empty():
		return
	play_vfx_direct(scene_path, preset_path, positions)


func get_vfx_spawn_history() -> Array[Dictionary]:
	return _vfx_spawn_history.duplicate(true)


func clear_vfx_spawn_history() -> void:
	_vfx_spawn_history.clear()


## SPEC-15: DataDB(vfx.json)의 vfx_id를 해석해 VfxCanvasLayer(layer=2) 위 지정 좌표들에 재생한다.
func play_vfx_by_id(vfx_id: String, positions: Array[Vector2]) -> int:
	var clean_id: String = vfx_id.strip_edges()
	if clean_id.is_empty() or positions.is_empty():
		return 0
	if _vfx_layer == null or _is_transition_locked():
		return 0
	if game_state != null and game_state.current_mode != GameState.Mode.COMBAT:
		return 0

	var db: DataDB = game_state.data_db if game_state != null else null
	if db == null or not db.is_loaded() or not db.has_vfx(clean_id):
		return 0
	var vfx_def: Dictionary = db.get_vfx(clean_id)
	var scene_path: String = String(vfx_def.get("scene_path", "")).strip_edges()
	var preset_path: String = String(vfx_def.get("preset_path", "")).strip_edges()
	var tint: Color = Color(0.45, 0.98, 0.72, 1.0) if clean_id == "vfx_heal" else Color.WHITE
	return play_vfx_direct(scene_path, preset_path, positions, tint, clean_id)


## SPEC-15: scene_path / optional preset_path로 VfxCanvasLayer(layer=2) 위 지정 좌표들에 직접 스폰한다.
func play_vfx_direct(
	scene_path: String,
	preset_path: String,
	positions: Array[Vector2],
	tint_color: Color = Color.WHITE,
	vfx_id_tag: String = ""
) -> int:
	var clean_scene: String = scene_path.strip_edges()
	var clean_preset: String = preset_path.strip_edges()
	if clean_scene.is_empty() or positions.is_empty():
		return 0
	if _vfx_layer == null or _is_transition_locked():
		return 0
	if game_state != null and game_state.current_mode != GameState.Mode.COMBAT:
		return 0

	var reg: AssetRegistry = game_state.asset_registry if game_state != null else null
	var packed: PackedScene = reg.load_vfx_scene(clean_scene) if reg != null else (load(clean_scene) as PackedScene if ResourceLoader.exists(clean_scene) else null)
	if packed == null:
		return 0

	var preset: VFXPreset = null
	if not clean_preset.is_empty():
		preset = reg.load_vfx_preset(clean_preset) if reg != null else (load(clean_preset) as VFXPreset if ResourceLoader.exists(clean_preset) else null)
		if preset == null:
			return 0

	var layer_origin: Vector2 = _vfx_layer.global_position
	var spawned: int = 0
	for pos: Vector2 in positions:
		var inst: Node = packed.instantiate()
		if inst == null:
			continue
		_vfx_layer.add_child(inst)
		var local_pos: Vector2 = pos - layer_origin
		if inst is Control:
			var ctrl: Control = inst as Control
			ctrl.position = local_pos
			ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		elif inst is Node2D:
			(inst as Node2D).position = local_pos
		_set_vfx_mouse_ignore_recursive(inst)

		if preset != null and inst is BaseVFX:
			(inst as BaseVFX).play_preset(preset, true)
		elif inst.has_method("play"):
			inst.call("play", tint_color, 0.45)
			if not (inst is SkillVfxBase) and is_inside_tree():
				var safe_t: SceneTreeTimer = get_tree().create_timer(0.60)
				safe_t.timeout.connect(func() -> void:
					if is_instance_valid(inst):
						inst.queue_free()
				)
		else:
			_auto_start_custom_vfx_node(inst, tint_color)
			if is_inside_tree():
				var fb_t: SceneTreeTimer = get_tree().create_timer(0.60)
				fb_t.timeout.connect(func() -> void:
					if is_instance_valid(inst):
						inst.queue_free()
				)
		spawned += 1

	if spawned > 0:
		_vfx_spawn_history.append({
			"vfx_id": vfx_id_tag,
			"scene_path": clean_scene,
			"preset_path": clean_preset,
			"count": spawned,
		})
		if _vfx_spawn_history.size() > 32:
			_vfx_spawn_history.remove_at(0)
	return spawned


func _resolve_target_global_centers(target_is_ally: bool, target_indices: Array[int]) -> Array[Vector2]:
	var centers: Array[Vector2] = []
	if target_is_ally:
		for idx: int in target_indices:
			if _party_bar_ui == null:
				continue
			var card_ctrl: Control = _party_bar_ui.get_slot_control(idx)
			if card_ctrl == null or not card_ctrl.visible:
				card_ctrl = _party_bar_ui.get_slot_frame(idx)
			if is_instance_valid(card_ctrl):
				centers.append(card_ctrl.get_global_rect().get_center())
	else:
		for idx: int in target_indices:
			if idx >= 0 and idx < _enemy_slots.size():
				var enemy_ctrl: Control = _enemy_slots[idx]["visual_root"] as Control
				if is_instance_valid(enemy_ctrl):
					centers.append(enemy_ctrl.get_global_rect().get_center())
	return centers


## 범용 VFX 재생기 (VFXPreset 우선, 없으면 색상 섬광 폴백).
func play_vfx(
	preset: VFXPreset,
	target_controls: Array[Control] = [],
	vfx_color: Color = Color.WHITE,
	vfx_duration: float = 0.45,
	spawn_center: bool = false,
	prefer_enemy_stage_center: bool = true
) -> void:
	if _vfx_layer == null:
		return

	var spawn_positions: Array[Vector2] = _resolve_vfx_spawn_positions(
		target_controls,
		spawn_center,
		prefer_enemy_stage_center
	)
	var duration: float = maxf(0.1, vfx_duration)

	for local_pos: Vector2 in spawn_positions:
		if preset != null:
			_spawn_preset_vfx(preset, local_pos)
		else:
			_spawn_fallback_vfx(local_pos, vfx_color, duration)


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


func _resolve_vfx_spawn_positions(
	target_controls: Array[Control],
	spawn_center: bool,
	prefer_enemy_stage_center: bool
) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var layer_origin: Vector2 = _vfx_layer.global_position

	if spawn_center or target_controls.is_empty():
		var center_global: Vector2
		if prefer_enemy_stage_center and _enemy_stage != null and _enemy_stage.size.length_squared() > 1.0:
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
