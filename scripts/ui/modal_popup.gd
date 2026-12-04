class_name ModalPopup
extends Control

## 공용 고정 사이즈 모달 팝업 (SPEC-09.6.1 중앙 정렬 개선).
## - 루트 PRESET_FULL_RECT + Dim ColorRect(PRESET_FULL_RECT) + CenterContainer(PRESET_FULL_RECT)
## - 어떤 해상도/창 크기에서도 정확히 화면 정중앙에 고정 크기 모달 박스 배치
## - 알림형(Notice, 480x200): 고정 3줄 메시지 + [확인] 버튼 1개 (Enter/Space 닫기)
## - 확인형(Confirm, 480x220): 고정 4줄 메시지 + [예]/[아니오] 버튼 2개 (A/D 이동, Enter 확정, Space 아니오)

signal closed(confirmed: bool)

enum Mode {
	NONE,
	NOTICE,
	CONFIRM,
}

const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const NOTICE_SIZE: Vector2 = Vector2(480.0, 200.0)
const CONFIRM_SIZE: Vector2 = Vector2(480.0, 220.0)
const BTN_SIZE: Vector2 = Vector2(144.0, 40.0)

const BOX_BG: Color = Color(0.06, 0.08, 0.13, 0.98)
const BORDER_NORMAL: Color = Color(0.50, 0.56, 0.68, 0.96)
const BORDER_ACTIVE: Color = Color(1.0, 0.85, 0.30, 1.0)
const BTN_BG_NORMAL: Color = Color(0.11, 0.14, 0.21, 0.95)
const BTN_BG_ACTIVE: Color = Color(0.24, 0.28, 0.40, 0.98)

var _mode: Mode = Mode.NONE
var _selected_choice: int = 0 # 0: OK/YES, 1: NO
var _on_yes_cb: Callable = Callable()
var _on_no_cb: Callable = Callable()

var _dim_rect: ColorRect
var _center_container: CenterContainer
var _box: Panel
var _message_label: Label
var _ok_btn: Button
var _yes_btn: Button
var _no_btn: Button


func _ready() -> void:
	visible = false
	z_index = 100
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_layout()
	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func show_notice(message: String, on_close: Callable = Callable()) -> void:
	_mode = Mode.NOTICE
	_selected_choice = 0
	_on_yes_cb = on_close
	_on_no_cb = Callable()
	_apply_box_geometry(NOTICE_SIZE, 3)
	_message_label.text = message
	_ok_btn.visible = true
	_yes_btn.visible = false
	_no_btn.visible = false
	_refresh_button_texts_and_styles()
	visible = true


func show_confirm(
	message: String,
	on_yes: Callable = Callable(),
	on_no: Callable = Callable(),
	default_yes: bool = true
) -> void:
	_mode = Mode.CONFIRM
	_selected_choice = 0 if default_yes else 1
	_on_yes_cb = on_yes
	_on_no_cb = on_no
	_apply_box_geometry(CONFIRM_SIZE, 4)
	_message_label.text = message
	_ok_btn.visible = false
	_yes_btn.visible = true
	_no_btn.visible = true
	_refresh_button_texts_and_styles()
	visible = true


func close_popup() -> void:
	visible = false
	_mode = Mode.NONE
	_on_yes_cb = Callable()
	_on_no_cb = Callable()


func is_open() -> bool:
	return visible and _mode != Mode.NONE


func get_mode() -> Mode:
	return _mode


func get_selected_choice() -> int:
	return _selected_choice


func get_message_text() -> String:
	return _message_label.text if _message_label != null else ""


func get_box_size() -> Vector2:
	return _box.size if _box != null else Vector2.ZERO


func get_center_container() -> CenterContainer:
	return _center_container


func get_modal_box() -> Panel:
	return _box


func handle_key_event(key_ev: InputEventKey) -> bool:
	if not is_open() or key_ev == null or not key_ev.pressed or key_ev.echo:
		return false

	var code: int = key_ev.physical_keycode
	if _mode == Mode.NOTICE:
		if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			_finish(true)
		return true

	if _mode == Mode.CONFIRM:
		match code:
			KEY_LEFT, KEY_A, KEY_UP, KEY_W:
				_selected_choice = posmod(_selected_choice - 1, 2)
				_refresh_button_texts_and_styles()
			KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S:
				_selected_choice = posmod(_selected_choice + 1, 2)
				_refresh_button_texts_and_styles()
			KEY_ENTER, KEY_KP_ENTER:
				_finish(_selected_choice == 0)
			KEY_SPACE, KEY_ESCAPE:
				_finish(false)
		return true

	return false


func _finish(confirmed: bool) -> void:
	var cb: Callable = _on_yes_cb if confirmed else _on_no_cb
	close_popup()
	closed.emit(confirmed)
	if cb.is_valid():
		cb.call()


func _build_layout() -> void:
	_dim_rect = ColorRect.new()
	_dim_rect.name = "DimBackdrop"
	_dim_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim_rect.color = DIM_COLOR
	_dim_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim_rect)

	_center_container = CenterContainer.new()
	_center_container.name = "ModalCenterContainer"
	_center_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_container)

	_box = Panel.new()
	_box.name = "ModalBox"
	_box.clip_contents = true
	_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_box.add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL, BOX_BG))
	_center_container.add_child(_box)

	_message_label = Label.new()
	_message_label.name = "MessageLabel"
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.clip_text = true
	_message_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_message_label.add_theme_font_size_override("font_size", 16)
	_message_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	_box.add_child(_message_label)

	_ok_btn = _create_fixed_button()
	_ok_btn.name = "OkButton"
	_ok_btn.pressed.connect(func() -> void: _finish(true))
	_box.add_child(_ok_btn)

	_yes_btn = _create_fixed_button()
	_yes_btn.name = "YesButton"
	_yes_btn.mouse_entered.connect(func() -> void:
		_selected_choice = 0
		_refresh_button_texts_and_styles()
	)
	_yes_btn.pressed.connect(func() -> void: _finish(true))
	_box.add_child(_yes_btn)

	_no_btn = _create_fixed_button()
	_no_btn.name = "NoButton"
	_no_btn.mouse_entered.connect(func() -> void:
		_selected_choice = 1
		_refresh_button_texts_and_styles()
	)
	_no_btn.pressed.connect(func() -> void: _finish(false))
	_box.add_child(_no_btn)

	_apply_box_geometry(NOTICE_SIZE, 3)
	_refresh_button_texts_and_styles()


func _apply_box_geometry(box_size: Vector2, max_lines: int) -> void:
	_box.custom_minimum_size = box_size
	_box.size = box_size

	var msg_h: float = box_size.y - 84.0
	_message_label.position = Vector2(20.0, 18.0)
	_message_label.custom_minimum_size = Vector2(box_size.x - 40.0, msg_h)
	_message_label.size = Vector2(box_size.x - 40.0, msg_h)
	_message_label.max_lines_visible = max_lines

	var btn_y: float = box_size.y - BTN_SIZE.y - 18.0
	_ok_btn.position = Vector2((box_size.x - BTN_SIZE.x) * 0.5, btn_y)
	_ok_btn.custom_minimum_size = BTN_SIZE
	_ok_btn.size = BTN_SIZE

	var gap: float = 24.0
	var pair_x: float = (box_size.x - (BTN_SIZE.x * 2.0 + gap)) * 0.5
	_yes_btn.position = Vector2(pair_x, btn_y)
	_yes_btn.custom_minimum_size = BTN_SIZE
	_yes_btn.size = BTN_SIZE

	_no_btn.position = Vector2(pair_x + BTN_SIZE.x + gap, btn_y)
	_no_btn.custom_minimum_size = BTN_SIZE
	_no_btn.size = BTN_SIZE

	if _center_container != null:
		_center_container.queue_sort()


func _create_fixed_button() -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = BTN_SIZE
	btn.size = BTN_SIZE
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 15)
	return btn


func _refresh_button_texts_and_styles() -> void:
	if _ok_btn == null:
		return
	var ok_txt: String = LocalizationManager.t("UI_POPUP_OK")
	var yes_txt: String = LocalizationManager.t("UI_POPUP_YES")
	var no_txt: String = LocalizationManager.t("UI_POPUP_NO")

	_ok_btn.text = "▶ " + ok_txt
	_apply_btn_style(_ok_btn, true)

	var yes_sel: bool = (_selected_choice == 0)
	_yes_btn.text = ("▶ " if yes_sel else "") + yes_txt
	_apply_btn_style(_yes_btn, yes_sel)

	var no_sel: bool = (_selected_choice == 1)
	_no_btn.text = ("▶ " if no_sel else "") + no_txt
	_apply_btn_style(_no_btn, no_sel)


func _apply_btn_style(btn: Button, selected: bool) -> void:
	var style: StyleBoxFlat = _make_style(
		BORDER_ACTIVE if selected else BORDER_NORMAL,
		BTN_BG_ACTIVE if selected else BTN_BG_NORMAL
	)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if selected else Color(0.88, 0.90, 0.94))


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_button_texts_and_styles()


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
