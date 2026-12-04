class_name DialogUI
extends CanvasLayer

## 하이브리드 대사 UI (CanvasLayer layer = 50).
## - layer = 50 > background_canvas_max_layer(2): HDR Glow 텍스트 번짐 차단
## - layer = 50 < ScreenTransition(120): 다이아몬드 화면 전환이 대사창 위를 덮도록 보장
## - 통일 조작계: 타이핑 중 Enter/Space 즉시 완성, 일반 대사 완료 시 Enter/Space 진행,
##   선택지 표시 중 W/S·방향키 커서 이동 + Enter 확정 + Space 무동작(확정 금지)
## - GameState.is_transitioning 동안 모든 키보드·마우스 입력 차단

const DIALOG_LAYER_INDEX: int = 50
const CHARACTER_ASSETS_DIR: String = "res://assets/characters"

const PANEL_BG: Color = Color(0.05, 0.06, 0.10, 0.92)
const NAME_BG: Color = Color(0.08, 0.10, 0.16, 0.96)
const CHOICE_BG_NORMAL: Color = Color(0.06, 0.08, 0.13, 0.92)
const CHOICE_BG_SELECTED: Color = Color(0.20, 0.24, 0.34, 0.96)
const BORDER_NORMAL: Color = Color(0.46, 0.50, 0.60, 0.92)
const BORDER_ACTIVE: Color = Color(1.0, 0.85, 0.30, 1.0)

@export var game_state: GameState
@export var dialog_manager: DialogManager
@export_range(10.0, 200.0, 1.0) var chars_per_second: float = 45.0

var _root: Control
var _portrait_rect: TextureRect
var _speaker_panel: PanelContainer
var _speaker_label: Label
var _dialog_panel: PanelContainer
var _body_label: RichTextLabel
var _next_indicator: Label
var _choices_panel: PanelContainer
var _choices_vbox: VBoxContainer

var _is_open: bool = false
var _is_typing: bool = false
var _char_accumulator: float = 0.0
var _total_chars: int = 0
var _current_node: Dictionary = {}
var _choices: Array[Dictionary] = []
var _choice_buttons: Array[Button] = []
var _selected_choice_index: int = 0
var _indicator_tween: Tween = null


func _ready() -> void:
	layer = DIALOG_LAYER_INDEX
	_build_layout()
	_connect_signals()
	_set_open(false)


func _process(delta: float) -> void:
	if not _is_open or not _is_typing:
		return
	if _is_transition_locked():
		return

	_char_accumulator += delta * chars_per_second
	var next_count: int = int(_char_accumulator)
	if next_count >= _total_chars:
		_finish_typing()
	elif _body_label != null:
		_body_label.visible_characters = next_count


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if _is_transition_locked():
		return

	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return
		_handle_key_input(key_ev.physical_keycode)


func _handle_key_input(keycode: int) -> void:
	if _is_typing:
		match keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_finish_typing()
				get_viewport().set_input_as_handled()
			KEY_W, KEY_S, KEY_UP, KEY_DOWN:
				get_viewport().set_input_as_handled()
		return

	if _choices.is_empty():
		match keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if dialog_manager != null:
					dialog_manager.advance()
				get_viewport().set_input_as_handled()
			KEY_W, KEY_S, KEY_UP, KEY_DOWN:
				get_viewport().set_input_as_handled()
		return

	# 선택지 표시 중: W/S·↑/↓ 커서 이동, Enter 확정, Space는 확정 금지(무동작)
	match keycode:
		KEY_W, KEY_UP:
			_move_choice_cursor(-1)
			get_viewport().set_input_as_handled()
		KEY_S, KEY_DOWN:
			_move_choice_cursor(1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			if dialog_manager != null:
				dialog_manager.select_choice(_selected_choice_index)
			get_viewport().set_input_as_handled()
		KEY_SPACE:
			get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _is_open


func is_typing() -> bool:
	return _is_typing


func get_selected_choice_index() -> int:
	return _selected_choice_index


func get_choice_count() -> int:
	return _choices.size()


func is_choices_visible() -> bool:
	return _choices_panel != null and _choices_panel.visible


func is_portrait_visible() -> bool:
	return _portrait_rect != null and _portrait_rect.visible


func get_body_text() -> String:
	return _body_label.text if _body_label != null else ""


func get_speaker_text() -> String:
	return _speaker_label.text if _speaker_label != null else ""


func skip_typing() -> void:
	if _is_open and _is_typing:
		_finish_typing()


func _is_transition_locked() -> bool:
	return game_state != null and game_state.is_transitioning


func _connect_signals() -> void:
	if dialog_manager != null:
		if not dialog_manager.dialog_started.is_connected(_on_dialog_started):
			dialog_manager.dialog_started.connect(_on_dialog_started)
		if not dialog_manager.dialog_node_changed.is_connected(_on_dialog_node_changed):
			dialog_manager.dialog_node_changed.connect(_on_dialog_node_changed)
		if not dialog_manager.dialog_finished.is_connected(_on_dialog_finished):
			dialog_manager.dialog_finished.connect(_on_dialog_finished)

	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func _build_layout() -> void:
	_root = Control.new()
	_root.name = "DialogRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_root_gui_input)
	add_child(_root)

	# 1. 초상화 레이어 (대사창 뒤쪽 좌/우 하단, 고해상도 LINEAR_WITH_MIPMAPS 유지)
	_portrait_rect = TextureRect.new()
	_portrait_rect.name = "PortraitTexture"
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_rect.visible = false
	_root.add_child(_portrait_rect)

	# 2. 선택지 패널 (대사 패널 우측 상단, 타이핑 완료 + 선택지 존재 시 표시)
	_choices_panel = PanelContainer.new()
	_choices_panel.name = "ChoicesPanel"
	_choices_panel.anchor_left = 1.0
	_choices_panel.anchor_right = 1.0
	_choices_panel.anchor_top = 1.0
	_choices_panel.anchor_bottom = 1.0
	_choices_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_choices_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_choices_panel.offset_left = -460.0
	_choices_panel.offset_right = -40.0
	_choices_panel.offset_top = -340.0
	_choices_panel.offset_bottom = -212.0
	_choices_panel.custom_minimum_size = Vector2(360.0, 0.0)
	_choices_panel.add_theme_stylebox_override("panel", _make_style(BORDER_ACTIVE, PANEL_BG))
	_choices_panel.visible = false
	_root.add_child(_choices_panel)

	var choices_margin: MarginContainer = MarginContainer.new()
	choices_margin.add_theme_constant_override("margin_left", 12)
	choices_margin.add_theme_constant_override("margin_right", 12)
	choices_margin.add_theme_constant_override("margin_top", 10)
	choices_margin.add_theme_constant_override("margin_bottom", 10)
	_choices_panel.add_child(choices_margin)

	_choices_vbox = VBoxContainer.new()
	_choices_vbox.name = "ChoicesVBox"
	_choices_vbox.add_theme_constant_override("separation", 8)
	choices_margin.add_child(_choices_vbox)

	# 3. 화자 이름표 (하단 대사 패널 상단 좌측)
	_speaker_panel = PanelContainer.new()
	_speaker_panel.name = "SpeakerNamePanel"
	_speaker_panel.anchor_left = 0.0
	_speaker_panel.anchor_right = 0.0
	_speaker_panel.anchor_top = 1.0
	_speaker_panel.anchor_bottom = 1.0
	_speaker_panel.offset_left = 40.0
	_speaker_panel.offset_right = 290.0
	_speaker_panel.offset_top = -246.0
	_speaker_panel.offset_bottom = -204.0
	_speaker_panel.add_theme_stylebox_override("panel", _make_style(BORDER_ACTIVE, NAME_BG))
	_speaker_panel.visible = false
	_root.add_child(_speaker_panel)

	var speaker_margin: MarginContainer = MarginContainer.new()
	speaker_margin.add_theme_constant_override("margin_left", 16)
	speaker_margin.add_theme_constant_override("margin_right", 16)
	speaker_margin.add_theme_constant_override("margin_top", 6)
	speaker_margin.add_theme_constant_override("margin_bottom", 6)
	_speaker_panel.add_child(speaker_margin)

	_speaker_label = Label.new()
	_speaker_label.name = "SpeakerNameLabel"
	_speaker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speaker_label.add_theme_font_size_override("font_size", 19)
	_speaker_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64))
	speaker_margin.add_child(_speaker_label)

	# 4. 하단 대사 패널
	_dialog_panel = PanelContainer.new()
	_dialog_panel.name = "DialogPanel"
	_dialog_panel.anchor_left = 0.0
	_dialog_panel.anchor_right = 1.0
	_dialog_panel.anchor_top = 1.0
	_dialog_panel.anchor_bottom = 1.0
	_dialog_panel.offset_left = 40.0
	_dialog_panel.offset_right = -40.0
	_dialog_panel.offset_top = -200.0
	_dialog_panel.offset_bottom = -24.0
	_dialog_panel.add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL, PANEL_BG))
	_root.add_child(_dialog_panel)

	var body_holder: Control = Control.new()
	body_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialog_panel.add_child(body_holder)

	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_margin.add_theme_constant_override("margin_left", 24)
	body_margin.add_theme_constant_override("margin_right", 44)
	body_margin.add_theme_constant_override("margin_top", 18)
	body_margin.add_theme_constant_override("margin_bottom", 24)
	body_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_holder.add_child(body_margin)

	_body_label = RichTextLabel.new()
	_body_label.name = "DialogBodyLabel"
	_body_label.bbcode_enabled = true
	_body_label.scroll_active = false
	_body_label.fit_content = false
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_label.add_theme_font_size_override("normal_font_size", 20)
	_body_label.add_theme_color_override("default_color", Color(0.95, 0.96, 0.98))
	body_margin.add_child(_body_label)

	_next_indicator = Label.new()
	_next_indicator.name = "NextIndicator"
	_next_indicator.anchor_left = 1.0
	_next_indicator.anchor_right = 1.0
	_next_indicator.anchor_top = 1.0
	_next_indicator.anchor_bottom = 1.0
	_next_indicator.offset_left = -36.0
	_next_indicator.offset_right = -12.0
	_next_indicator.offset_top = -34.0
	_next_indicator.offset_bottom = -8.0
	_next_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next_indicator.text = "▼"
	_next_indicator.add_theme_font_size_override("font_size", 18)
	_next_indicator.add_theme_color_override("font_color", BORDER_ACTIVE)
	_next_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_indicator.visible = false
	body_holder.add_child(_next_indicator)


func _on_root_gui_input(event: InputEvent) -> void:
	if not _is_open or _is_transition_locked():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _is_typing:
				_finish_typing()
			elif _choices.is_empty() and dialog_manager != null:
				dialog_manager.advance()


func _on_dialog_started(_group_id: String) -> void:
	_set_open(true)


func _on_dialog_node_changed(node_data: Dictionary) -> void:
	_current_node = node_data
	_choices = dialog_manager.get_available_choices() if dialog_manager != null else []
	_selected_choice_index = 0
	_apply_node_visuals(true)


func _on_dialog_finished(_group_id: String, _end_action: Dictionary) -> void:
	_current_node = {}
	_choices.clear()
	_clear_choice_buttons()
	_stop_indicator_bounce()
	_set_open(false)


func _on_locale_changed(_new_locale: String) -> void:
	if not _is_open or _current_node.is_empty():
		return
	_apply_node_visuals(false)


func _apply_node_visuals(reset_typing: bool) -> void:
	# 1. 화자 이름표
	var speaker_key: String = String(_current_node.get("speaker_name_key", ""))
	if speaker_key.is_empty():
		_speaker_panel.visible = false
		_speaker_label.text = ""
	else:
		_speaker_label.text = LocalizationManager.t(speaker_key)
		_speaker_panel.visible = true

	# 2. 초상화 (안전 폴백)
	var speaker_id: String = String(_current_node.get("speaker_id", ""))
	var emotion: String = String(_current_node.get("emotion", "normal"))
	var side: String = String(_current_node.get("portrait_side", "right"))
	_apply_portrait(speaker_id, emotion, side)

	# 3. 본문 텍스트 + 타이핑 연출
	var text_key: String = String(_current_node.get("text_key", ""))
	var text_params: Dictionary = {}
	var raw_params: Variant = _current_node.get("text_params", {})
	if raw_params is Dictionary:
		text_params = raw_params as Dictionary

	var translated_body: String = LocalizationManager.t(text_key, text_params)
	_body_label.text = translated_body
	_total_chars = _body_label.get_total_character_count()

	if reset_typing:
		_choices_panel.visible = false
		_next_indicator.visible = false
		_stop_indicator_bounce()
		_rebuild_choice_buttons()

		if _total_chars <= 0 or chars_per_second <= 0.0:
			_finish_typing()
		else:
			_is_typing = true
			_char_accumulator = 0.0
			_body_label.visible_characters = 0
	else:
		# 로케일 실시간 변경 시: 이미 완료된 문장은 즉시 전체 표시, 타이핑 중이면 진행 유지
		_rebuild_choice_buttons()
		if not _is_typing:
			_body_label.visible_characters = -1
			_refresh_post_typing_ui()
		else:
			if int(_char_accumulator) >= _total_chars:
				_finish_typing()
			else:
				_body_label.visible_characters = int(_char_accumulator)


func _finish_typing() -> void:
	_is_typing = false
	if _body_label != null:
		_body_label.visible_characters = -1
	_refresh_post_typing_ui()


func _refresh_post_typing_ui() -> void:
	if not _choices.is_empty():
		_choices_panel.visible = true
		_next_indicator.visible = false
		_stop_indicator_bounce()
		_refresh_choice_highlight()
	else:
		_choices_panel.visible = false
		_next_indicator.visible = true
		_start_indicator_bounce()


func _apply_portrait(speaker_id: String, emotion: String, side: String) -> void:
	if _portrait_rect == null:
		return

	if speaker_id.is_empty() or side == "none":
		_portrait_rect.texture = null
		_portrait_rect.visible = false
		return

	var tex: Texture2D = _resolve_portrait_texture(speaker_id, emotion)
	if tex == null:
		_portrait_rect.texture = null
		_portrait_rect.visible = false
		return

	_portrait_rect.texture = tex
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_portrait_rect.visible = true

	if side == "left":
		_portrait_rect.anchor_left = 0.0
		_portrait_rect.anchor_right = 0.0
		_portrait_rect.anchor_top = 1.0
		_portrait_rect.anchor_bottom = 1.0
		_portrait_rect.offset_left = 24.0
		_portrait_rect.offset_right = 400.0
		_portrait_rect.offset_top = -540.0
		_portrait_rect.offset_bottom = -20.0
	else:
		_portrait_rect.anchor_left = 1.0
		_portrait_rect.anchor_right = 1.0
		_portrait_rect.anchor_top = 1.0
		_portrait_rect.anchor_bottom = 1.0
		_portrait_rect.offset_left = -400.0
		_portrait_rect.offset_right = -24.0
		_portrait_rect.offset_top = -540.0
		_portrait_rect.offset_bottom = -20.0


func _resolve_portrait_texture(speaker_id: String, emotion: String) -> Texture2D:
	var candidates: Array[String] = []
	if not emotion.is_empty():
		candidates.append("%s/%s_%s.png" % [CHARACTER_ASSETS_DIR, speaker_id, emotion])
	candidates.append("%s/%s_standing.png" % [CHARACTER_ASSETS_DIR, speaker_id])
	candidates.append("%s/%s_face.png" % [CHARACTER_ASSETS_DIR, speaker_id])

	for path: String in candidates:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				return res as Texture2D
		elif FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				if not img.has_mipmaps():
					img.generate_mipmaps()
				return ImageTexture.create_from_image(img)

	return null


func _clear_choice_buttons() -> void:
	_choice_buttons.clear()
	if _choices_vbox == null:
		return
	for child: Node in _choices_vbox.get_children():
		_choices_vbox.remove_child(child)
		child.queue_free()


func _rebuild_choice_buttons() -> void:
	_clear_choice_buttons()
	if _choices.is_empty():
		return

	if _selected_choice_index < 0 or _selected_choice_index >= _choices.size():
		_selected_choice_index = 0

	for i: int in range(_choices.size()):
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(320.0, 40.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 17)
		var idx_capture: int = i
		btn.mouse_entered.connect(func() -> void:
			if _is_open and not _is_typing and not _is_transition_locked():
				_selected_choice_index = idx_capture
				_refresh_choice_highlight()
		)
		btn.pressed.connect(func() -> void:
			if _is_open and not _is_typing and not _is_transition_locked() and dialog_manager != null:
				dialog_manager.select_choice(idx_capture)
		)
		_choices_vbox.add_child(btn)
		_choice_buttons.append(btn)

	_refresh_choice_highlight()


func _move_choice_cursor(step: int) -> void:
	if _choices.is_empty():
		return
	_selected_choice_index = posmod(_selected_choice_index + step, _choices.size())
	_refresh_choice_highlight()


func _refresh_choice_highlight() -> void:
	for i: int in range(mini(_choice_buttons.size(), _choices.size())):
		var btn: Button = _choice_buttons[i]
		var choice: Dictionary = _choices[i]
		var text_key: String = String(choice.get("text_key", ""))
		var label_text: String = LocalizationManager.t(text_key)
		var selected: bool = (i == _selected_choice_index)
		btn.text = ("▶ " if selected else "   ") + label_text

		var style: StyleBoxFlat = _make_style(
			BORDER_ACTIVE if selected else BORDER_NORMAL,
			CHOICE_BG_SELECTED if selected else CHOICE_BG_NORMAL
		)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		btn.add_theme_stylebox_override("pressed", style)
		btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if selected else Color(0.88, 0.90, 0.95))


func _start_indicator_bounce() -> void:
	_stop_indicator_bounce()
	if _next_indicator == null:
		return
	_next_indicator.offset_top = -34.0
	_next_indicator.offset_bottom = -8.0
	_indicator_tween = create_tween()
	_indicator_tween.set_loops()
	_indicator_tween.set_trans(Tween.TRANS_SINE)
	_indicator_tween.set_ease(Tween.EASE_IN_OUT)
	_indicator_tween.tween_property(_next_indicator, "offset_top", -28.0, 0.35)
	_indicator_tween.tween_property(_next_indicator, "offset_top", -34.0, 0.35)


func _stop_indicator_bounce() -> void:
	if _indicator_tween != null and _indicator_tween.is_running():
		_indicator_tween.kill()
	_indicator_tween = null
	if _next_indicator != null:
		_next_indicator.offset_top = -34.0
		_next_indicator.offset_bottom = -8.0


func _set_open(open_state: bool) -> void:
	_is_open = open_state
	visible = open_state
	if _root != null:
		_root.visible = open_state
	if not open_state:
		_is_typing = false


func _make_style(border_color: Color, bg_color: Color) -> StyleBoxFlat:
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
