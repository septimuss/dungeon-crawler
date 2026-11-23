class_name CombatUI
extends Control

## 3D 던전 화면 위 투명 오버레이 형태의 임시 전투 UI 및 코드 기반 타격 피드백.
## - 상단 중앙: 최대 3체의 적 슬롯 (PNG 또는 ColorRect 폴백, 타겟 선택, 피격 플래시/흔들림)
## - 중단 하부: 커맨드 패널 ([공격], [방어], [도주], [취소])
## - 하단(MessageLogUI 위): 6인 파티 상태 바 (HP, EXP, 입력 차례 하이라이트, 피격 플래시)

@export var game_state: GameState
@export var party_manager: PartyManager
@export var combat_manager: CombatManager
@export var player_controller: PlayerController
@export var use_pixel_filter: bool = true

const PANEL_BG: Color = Color(0.05, 0.06, 0.09, 0.84)
const PANEL_BORDER_NORMAL: Color = Color(0.42, 0.46, 0.54, 0.90)
const PANEL_BORDER_ACTIVE: Color = Color(1.0, 0.84, 0.28, 1.0)
const PANEL_BORDER_TARGET: Color = Color(1.0, 0.42, 0.32, 1.0)
const PANEL_BORDER_DEAD: Color = Color(0.32, 0.20, 0.22, 0.75)

var _selecting_target: bool = false
var _selected_target_index: int = -1

var _enemy_container: HBoxContainer
var _enemy_slots: Array[Dictionary] = []

var _command_panel: PanelContainer
var _prompt_label: Label
var _attack_btn: Button
var _defend_btn: Button
var _flee_btn: Button
var _cancel_btn: Button

var _party_container: HBoxContainer
var _party_cards: Array[Dictionary] = []

var _ui_shake_tween: Tween


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_layout()
	_connect_signals()
	_refresh_party_cards()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or combat_manager == null:
		return
	if combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	if not (event is InputEventKey):
		return

	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	if _selecting_target:
		match key_ev.physical_keycode:
			KEY_1, KEY_KP_1:
				_try_select_enemy_target(0)
				get_viewport().set_input_as_handled()
			KEY_2, KEY_KP_2:
				_try_select_enemy_target(1)
				get_viewport().set_input_as_handled()
			KEY_3, KEY_KP_3:
				_try_select_enemy_target(2)
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				_set_target_selection_mode(false)
				get_viewport().set_input_as_handled()
	else:
		if key_ev.physical_keycode == KEY_ESCAPE and combat_manager.can_cancel_command():
			combat_manager.cancel_previous_command()
			get_viewport().set_input_as_handled()


func _connect_signals() -> void:
	if game_state != null and not game_state.mode_changed.is_connected(_on_mode_changed):
		game_state.mode_changed.connect(_on_mode_changed)

	if party_manager != null and not party_manager.party_updated.is_connected(_refresh_party_cards):
		party_manager.party_updated.connect(_refresh_party_cards)

	if combat_manager != null:
		if not combat_manager.combat_started.is_connected(_on_combat_started):
			combat_manager.combat_started.connect(_on_combat_started)
		if not combat_manager.input_member_changed.is_connected(_on_input_member_changed):
			combat_manager.input_member_changed.connect(_on_input_member_changed)
		if not combat_manager.combat_state_changed.is_connected(_on_combat_state_changed):
			combat_manager.combat_state_changed.connect(_on_combat_state_changed)
		if not combat_manager.enemy_damaged.is_connected(_on_enemy_damaged):
			combat_manager.enemy_damaged.connect(_on_enemy_damaged)
		if not combat_manager.ally_damaged.is_connected(_on_ally_damaged):
			combat_manager.ally_damaged.connect(_on_ally_damaged)
		if not combat_manager.combat_ended.is_connected(_on_combat_ended):
			combat_manager.combat_ended.connect(_on_combat_ended)


func _build_layout() -> void:
	# 1. 상단 중앙 적 영역 (StatusLabel / AutoMapUI / CommandPanel과 겹치지 않음)
	var enemy_center: CenterContainer = CenterContainer.new()
	enemy_center.name = "EnemyArea"
	enemy_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_center.anchor_left = 0.5
	enemy_center.anchor_right = 0.5
	enemy_center.anchor_top = 0.0
	enemy_center.anchor_bottom = 0.0
	enemy_center.offset_left = -330.0
	enemy_center.offset_right = 330.0
	enemy_center.offset_top = 56.0
	enemy_center.offset_bottom = 292.0
	add_child(enemy_center)

	_enemy_container = HBoxContainer.new()
	_enemy_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemy_container.add_theme_constant_override("separation", 18)
	_enemy_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_center.add_child(_enemy_container)

	# 2. 커맨드 패널 (파티 상태 바 바로 위)
	_command_panel = PanelContainer.new()
	_command_panel.name = "CommandPanel"
	_command_panel.anchor_left = 0.5
	_command_panel.anchor_right = 0.5
	_command_panel.anchor_top = 1.0
	_command_panel.anchor_bottom = 1.0
	_command_panel.offset_left = -360.0
	_command_panel.offset_right = 360.0
	_command_panel.offset_top = -296.0
	_command_panel.offset_bottom = -238.0
	_command_panel.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BORDER_NORMAL))
	add_child(_command_panel)

	var cmd_margin: MarginContainer = MarginContainer.new()
	cmd_margin.add_theme_constant_override("margin_left", 14)
	cmd_margin.add_theme_constant_override("margin_right", 14)
	cmd_margin.add_theme_constant_override("margin_top", 8)
	cmd_margin.add_theme_constant_override("margin_bottom", 8)
	_command_panel.add_child(cmd_margin)

	var cmd_hbox: HBoxContainer = HBoxContainer.new()
	cmd_hbox.add_theme_constant_override("separation", 10)
	cmd_margin.add_child(cmd_hbox)

	_prompt_label = Label.new()
	_prompt_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.84))
	cmd_hbox.add_child(_prompt_label)

	_attack_btn = _create_cmd_button("공격")
	_attack_btn.pressed.connect(_on_attack_pressed)
	cmd_hbox.add_child(_attack_btn)

	_defend_btn = _create_cmd_button("방어")
	_defend_btn.pressed.connect(_on_defend_pressed)
	cmd_hbox.add_child(_defend_btn)

	_flee_btn = _create_cmd_button("도주")
	_flee_btn.pressed.connect(_on_flee_pressed)
	cmd_hbox.add_child(_flee_btn)

	_cancel_btn = _create_cmd_button("취소")
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	cmd_hbox.add_child(_cancel_btn)

	# 3. 하단 6인 파티 상태 바 (MessageLogUI 바로 위)
	_party_container = HBoxContainer.new()
	_party_container.name = "PartyStatusBar"
	_party_container.anchor_left = 0.5
	_party_container.anchor_right = 0.5
	_party_container.anchor_top = 1.0
	_party_container.anchor_bottom = 1.0
	_party_container.offset_left = -440.0
	_party_container.offset_right = 440.0
	_party_container.offset_top = -230.0
	_party_container.offset_bottom = -144.0
	_party_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_party_container.add_theme_constant_override("separation", 8)
	add_child(_party_container)

	_party_cards.clear()
	for i: int in range(6):
		var card: Dictionary = _create_party_card()
		_party_cards.append(card)
		_party_container.add_child(card["panel"])


func _create_cmd_button(label_text: String) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(74.0, 34.0)
	btn.add_theme_font_size_override("font_size", 14)
	return btn


func _create_party_card() -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(138.0, 82.0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = _make_panel_style(PANEL_BORDER_NORMAL)
	panel.add_theme_stylebox_override("panel", style)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	margin.add_child(vbox)

	var name_label: Label = Label.new()
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	vbox.add_child(name_label)

	var hp_bar: ProgressBar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(0.0, 12.0)
	hp_bar.show_percentage = false
	vbox.add_child(hp_bar)

	var hp_label: Label = Label.new()
	hp_label.add_theme_font_size_override("font_size", 12)
	hp_label.add_theme_color_override("font_color", Color(0.84, 0.92, 0.84))
	vbox.add_child(hp_label)

	var exp_label: Label = Label.new()
	exp_label.add_theme_font_size_override("font_size", 11)
	exp_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.95))
	vbox.add_child(exp_label)

	return {
		"panel": panel,
		"style": style,
		"name_label": name_label,
		"hp_bar": hp_bar,
		"hp_label": hp_label,
		"exp_label": exp_label,
	}


func _rebuild_enemy_slots(enemies: Array) -> void:
	for child: Node in _enemy_container.get_children():
		_enemy_container.remove_child(child)
		child.queue_free()
	_enemy_slots.clear()

	for i: int in range(enemies.size()):
		var enemy: CombatManager.EnemyInstance = enemies[i]
		var slot: Dictionary = _create_enemy_slot(i, enemy)
		_enemy_slots.append(slot)
		_enemy_container.add_child(slot["panel"])


func _create_enemy_slot(slot_idx: int, enemy: CombatManager.EnemyInstance) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(188.0, 224.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style: StyleBoxFlat = _make_panel_style(PANEL_BORDER_NORMAL, Color(0.04, 0.05, 0.08, 0.56))
	panel.add_theme_stylebox_override("panel", style)
	panel.gui_input.connect(_on_enemy_slot_gui_input.bind(slot_idx))
	panel.mouse_entered.connect(_on_enemy_slot_hovered.bind(slot_idx))

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	var key_hint: Label = Label.new()
	key_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_hint.add_theme_font_size_override("font_size", 12)
	key_hint.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	key_hint.text = "[%d]" % (slot_idx + 1)
	key_hint.visible = false
	vbox.add_child(key_hint)

	# 비주얼 영역 (투명 PNG TextureRect 또는 ColorRect + 몬스터 이름 폴백)
	var visual_holder: Control = Control.new()
	visual_holder.custom_minimum_size = Vector2(148.0, 122.0)
	visual_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	visual_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(visual_holder)

	var visual_root: Control = Control.new()
	visual_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	visual_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual_holder.add_child(visual_root)

	var tex: Texture2D = enemy.data.resolve_texture() if enemy.data != null else null
	if tex != null:
		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.texture = tex
		tex_rect.texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST if use_pixel_filter
			else CanvasItem.TEXTURE_FILTER_LINEAR
		)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		visual_root.add_child(tex_rect)
	else:
		var fallback_rect: ColorRect = ColorRect.new()
		fallback_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback_rect.color = enemy.data.fallback_color if enemy.data != null else Color(0.4, 0.45, 0.5)
		fallback_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		visual_root.add_child(fallback_rect)

		var fallback_label: Label = Label.new()
		fallback_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback_label.add_theme_font_size_override("font_size", 18)
		fallback_label.add_theme_color_override("font_color", Color.WHITE)
		fallback_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		fallback_label.add_theme_constant_override("shadow_offset_x", 1)
		fallback_label.add_theme_constant_override("shadow_offset_y", 1)
		fallback_label.text = enemy.display_name
		fallback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback_rect.add_child(fallback_label)

	var name_label: Label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96))
	name_label.text = enemy.display_name
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_label)

	var hp_bar: ProgressBar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(0.0, 12.0)
	hp_bar.max_value = float(enemy.mhp)
	hp_bar.value = float(enemy.chp)
	hp_bar.show_percentage = false
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hp_bar)

	var hp_label: Label = Label.new()
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.add_theme_font_size_override("font_size", 12)
	hp_label.add_theme_color_override("font_color", Color(0.92, 0.84, 0.84))
	hp_label.text = "HP %d / %d" % [enemy.chp, enemy.mhp]
	hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hp_label)

	return {
		"panel": panel,
		"style": style,
		"key_hint": key_hint,
		"visual_root": visual_root,
		"name_label": name_label,
		"hp_bar": hp_bar,
		"hp_label": hp_label,
		"has_texture": tex != null,
	}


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


func _on_mode_changed(new_mode: GameState.Mode) -> void:
	visible = (new_mode == GameState.Mode.COMBAT)
	if not visible:
		_selecting_target = false
		_selected_target_index = -1


func _on_combat_started(enemies: Array) -> void:
	_selecting_target = false
	_selected_target_index = -1
	_rebuild_enemy_slots(enemies)
	visible = true
	_refresh_all()


func _on_input_member_changed(_member_index: int) -> void:
	_selecting_target = false
	_selected_target_index = -1
	_refresh_all()


func _on_combat_state_changed() -> void:
	_refresh_all()


func _on_combat_ended(_result: String) -> void:
	_selecting_target = false
	_selected_target_index = -1
	visible = false


func _on_attack_pressed() -> void:
	if combat_manager == null or combat_manager.phase != CombatManager.Phase.INPUT_PHASE:
		return
	var alive_enemies: Array[int] = combat_manager.get_alive_enemy_indices()
	if alive_enemies.is_empty():
		return
	_selected_target_index = alive_enemies[0]
	_set_target_selection_mode(true)


func _on_defend_pressed() -> void:
	if combat_manager == null:
		return
	_set_target_selection_mode(false)
	combat_manager.submit_command(CombatManager.ActionType.DEFEND)


func _on_flee_pressed() -> void:
	if combat_manager == null:
		return
	_set_target_selection_mode(false)
	combat_manager.submit_command(CombatManager.ActionType.FLEE)


func _on_cancel_pressed() -> void:
	if _selecting_target:
		_set_target_selection_mode(false)
		return
	if combat_manager != null and combat_manager.can_cancel_command():
		combat_manager.cancel_previous_command()


func _on_enemy_slot_gui_input(event: InputEvent, slot_idx: int) -> void:
	if not _selecting_target:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_try_select_enemy_target(slot_idx)


func _on_enemy_slot_hovered(slot_idx: int) -> void:
	if not _selecting_target or combat_manager == null:
		return
	if slot_idx >= 0 and slot_idx < combat_manager.enemies.size() and combat_manager.enemies[slot_idx].is_alive():
		_selected_target_index = slot_idx
		_refresh_enemy_slots()


func _try_select_enemy_target(slot_idx: int) -> void:
	if combat_manager == null or not _selecting_target:
		return
	if slot_idx < 0 or slot_idx >= combat_manager.enemies.size():
		return
	if not combat_manager.enemies[slot_idx].is_alive():
		return

	_selecting_target = false
	_selected_target_index = -1
	combat_manager.submit_command(CombatManager.ActionType.ATTACK, slot_idx)


func _set_target_selection_mode(enabled: bool) -> void:
	_selecting_target = enabled
	if not enabled:
		_selected_target_index = -1
	_refresh_all()


func _refresh_all() -> void:
	_refresh_enemy_slots()
	_refresh_party_cards()
	_refresh_command_panel()


func _refresh_enemy_slots() -> void:
	if combat_manager == null:
		return
	for i: int in range(mini(_enemy_slots.size(), combat_manager.enemies.size())):
		var slot: Dictionary = _enemy_slots[i]
		var enemy: CombatManager.EnemyInstance = combat_manager.enemies[i]
		var panel: PanelContainer = slot["panel"]
		var style: StyleBoxFlat = slot["style"]
		var key_hint: Label = slot["key_hint"]
		var hp_bar: ProgressBar = slot["hp_bar"]
		var hp_label: Label = slot["hp_label"]

		hp_bar.max_value = float(enemy.mhp)
		hp_bar.value = float(enemy.chp)
		hp_label.text = "HP %d / %d" % [enemy.chp, enemy.mhp]

		var alive: bool = enemy.is_alive()
		key_hint.visible = _selecting_target and alive
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (_selecting_target and alive) else Control.CURSOR_ARROW

		if not alive:
			style.border_color = PANEL_BORDER_DEAD
		elif _selecting_target and i == _selected_target_index:
			style.border_color = PANEL_BORDER_TARGET
		elif _selecting_target:
			style.border_color = PANEL_BORDER_ACTIVE
		else:
			style.border_color = PANEL_BORDER_NORMAL


func _refresh_party_cards() -> void:
	if party_manager == null:
		return
	var members: Array[CharacterData] = party_manager.get_members()
	var active_idx: int = combat_manager.get_current_input_member_index() if combat_manager != null else -1

	for i: int in range(mini(_party_cards.size(), members.size())):
		var card: Dictionary = _party_cards[i]
		var ch: CharacterData = members[i]
		var style: StyleBoxFlat = card["style"]
		var name_label: Label = card["name_label"]
		var hp_bar: ProgressBar = card["hp_bar"]
		var hp_label: Label = card["hp_label"]
		var exp_label: Label = card["exp_label"]

		var alive: bool = ch.is_alive()
		name_label.text = ch.display_name if alive else "%s [DEAD]" % ch.display_name
		name_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96) if alive else Color(1.0, 0.42, 0.42))

		hp_bar.max_value = float(ch.mhp)
		hp_bar.value = float(ch.chp)
		hp_label.text = "HP %d / %d" % [ch.chp, ch.mhp]
		exp_label.text = "EXP: %d" % ch.exp

		if not alive:
			style.border_color = PANEL_BORDER_DEAD
		elif i == active_idx:
			style.border_color = PANEL_BORDER_ACTIVE
		else:
			style.border_color = PANEL_BORDER_NORMAL


func _refresh_command_panel() -> void:
	if combat_manager == null:
		return

	var is_input: bool = combat_manager.phase == CombatManager.Phase.INPUT_PHASE
	var active_idx: int = combat_manager.get_current_input_member_index()
	var active_name: String = ""
	if party_manager != null and active_idx >= 0 and active_idx < party_manager.members.size():
		active_name = party_manager.members[active_idx].display_name

	if not is_input:
		_prompt_label.text = "라운드 %d 진행 중..." % combat_manager.round_number
		_attack_btn.disabled = true
		_defend_btn.disabled = true
		_flee_btn.disabled = true
		_cancel_btn.disabled = true
		return

	if _selecting_target:
		_prompt_label.text = "%s: 공격 대상 선택 (적 클릭 또는 1~3 키)" % active_name
		_attack_btn.disabled = true
		_defend_btn.disabled = true
		_flee_btn.disabled = true
		_cancel_btn.disabled = false
	else:
		_prompt_label.text = "[라운드 %d] %s의 행동 선택" % [combat_manager.round_number, active_name]
		_attack_btn.disabled = false
		_defend_btn.disabled = false
		_flee_btn.disabled = false
		_cancel_btn.disabled = not combat_manager.can_cancel_command()


func _on_enemy_damaged(enemy_index: int, _damage: int, defeated: bool) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_slots.size():
		return

	var slot: Dictionary = _enemy_slots[enemy_index]
	var panel: PanelContainer = slot["panel"]
	var visual_root: Control = slot["visual_root"]

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	# 짧은 흰색/붉은색 플래시
	tween.tween_property(visual_root, "modulate", Color(2.0, 0.45, 0.45, 1.0), 0.04)
	tween.chain().tween_property(visual_root, "modulate", Color.WHITE, 0.14)

	# 좌우 미세 흔들림 (약 0.18초)
	var shake_tween: Tween = create_tween()
	shake_tween.tween_property(visual_root, "position:x", -10.0, 0.045)
	shake_tween.tween_property(visual_root, "position:x", 10.0, 0.045)
	shake_tween.tween_property(visual_root, "position:x", -5.0, 0.045)
	shake_tween.tween_property(visual_root, "position:x", 0.0, 0.045)

	if defeated:
		var fade_tween: Tween = create_tween()
		fade_tween.tween_interval(0.14)
		fade_tween.tween_property(panel, "modulate:a", 0.0, 0.22)


func _on_ally_damaged(member_index: int, _damage: int, _defeated: bool) -> void:
	if player_controller != null:
		player_controller.play_screen_shake(0.09, 0.22)

	_play_ui_shake()

	if member_index >= 0 and member_index < _party_cards.size():
		var card: Dictionary = _party_cards[member_index]
		var panel: PanelContainer = card["panel"]
		var flash_tween: Tween = create_tween()
		flash_tween.tween_property(panel, "modulate", Color(1.8, 0.45, 0.45, 1.0), 0.05)
		flash_tween.tween_property(panel, "modulate", Color.WHITE, 0.18)


func _play_ui_shake() -> void:
	if _ui_shake_tween != null and _ui_shake_tween.is_running():
		_ui_shake_tween.kill()
	position = Vector2.ZERO
	_ui_shake_tween = create_tween()
	_ui_shake_tween.tween_property(self, "position", Vector2(-6.0, 3.0), 0.045)
	_ui_shake_tween.tween_property(self, "position", Vector2(6.0, -3.0), 0.045)
	_ui_shake_tween.tween_property(self, "position", Vector2(-3.0, 2.0), 0.045)
	_ui_shake_tween.tween_property(self, "position", Vector2.ZERO, 0.045)
