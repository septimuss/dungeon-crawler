class_name VFXPreview
extends Node2D

## 독립 실행(F6) 가능한 실시간 VFX 프리셋 튜닝 프리뷰 씬 스크립트.
## - WorldEnvironment(BG_CANVAS, background_canvas_max_layer = 5)로 중앙 VFX 레이어에만 HDR Glow 적용
## - 우측 튜닝 패널 및 안내 텍스트는 layer = 10 CanvasLayer에 분리 배치해 Glow 번짐 원천 차단
## - Space 키 또는 [재생] 버튼으로 즉시 재생, 슬라이더/체크박스 실시간 반영 및 [현재 프리셋 저장] 지원

const BASE_VFX_SCENE: PackedScene = preload("res://scenes/vfx/base_vfx.tscn")
const PRESET_DIR: String = "res://resources/vfx"
const DEFAULT_PRESET_PATHS: Array[String] = [
	"res://resources/vfx/fireball.tres",
	"res://resources/vfx/impact_gold.tres",
	"res://resources/vfx/lightning_orb.tres",
]

const BG_COLOR: Color = Color(0.05, 0.05, 0.07, 1.0)
const PANEL_WIDTH: float = 340.0
const GLOW_MAX_LAYER: int = 5
const UI_LAYER_INDEX: int = 10

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var bg_rect: ColorRect = $BgLayer/BgColorRect
@onready var vfx_stage: Control = $VfxStageLayer/VfxStage
@onready var ui_layer: CanvasLayer = $UiLayer

var _preset_entries: Array[Dictionary] = []
var _current_index: int = -1
var _current_preset: VFXPreset = null
var _current_preset_path: String = ""
var _syncing_ui: bool = false

# UI 위젯 참조
var _hint_label: Label
var _texture_status_label: Label
var _preset_option: OptionButton
var _play_button: Button
var _save_button: Button
var _duration_label: Label
var _status_label: Label

var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _checkboxes: Dictionary = {}


func _ready() -> void:
	_configure_environment()
	if bg_rect != null:
		bg_rect.color = BG_COLOR
	_build_tuning_ui()
	_load_presets()
	if not _preset_entries.is_empty():
		select_preset_index(0)
		call_deferred("play_current_preset")


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.physical_keycode == KEY_SPACE:
			play_current_preset()
			get_viewport().set_input_as_handled()


func _configure_environment() -> void:
	if world_environment == null:
		return
	var env: Environment = world_environment.environment
	if env == null:
		env = Environment.new()
		world_environment.environment = env

	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = GLOW_MAX_LAYER
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.8
	env.glow_bloom = 0.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE

	if ui_layer != null:
		ui_layer.layer = UI_LAYER_INDEX


func _load_presets() -> void:
	_preset_entries.clear()
	var seen_paths: Dictionary = {}

	# 1. 기본 3종 프리셋을 고정 순서로 먼저 등록
	for path: String in DEFAULT_PRESET_PATHS:
		_try_register_preset(path, seen_paths)

	# 2. res://resources/vfx/ 내 추가 .tres 자동 스캔
	var dir: DirAccess = DirAccess.open(PRESET_DIR)
	if dir != null:
		var extra_paths: Array[String] = []
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir() and fname.ends_with(".tres"):
				var full_path: String = "%s/%s" % [PRESET_DIR, fname]
				if not seen_paths.has(full_path):
					extra_paths.append(full_path)
			fname = dir.get_next()
		dir.list_dir_end()
		extra_paths.sort()
		for extra: String in extra_paths:
			_try_register_preset(extra, seen_paths)

	if _preset_entries.is_empty():
		var fallback_preset: VFXPreset = VFXPreset.new()
		_preset_entries.append({
			"name": "default (in-memory)",
			"path": "",
			"preset": fallback_preset,
		})

	if _preset_option != null:
		_preset_option.clear()
		for entry: Dictionary in _preset_entries:
			_preset_option.add_item(String(entry["name"]))


func _try_register_preset(path: String, seen_paths: Dictionary) -> void:
	if seen_paths.has(path):
		return
	if not ResourceLoader.exists(path):
		return
	var loaded: Resource = load(path)
	if loaded is VFXPreset:
		seen_paths[path] = true
		_preset_entries.append({
			"name": path.get_file(),
			"path": path,
			"preset": loaded as VFXPreset,
		})


func select_preset_index(index: int) -> void:
	if index < 0 or index >= _preset_entries.size():
		return
	_current_index = index
	var entry: Dictionary = _preset_entries[index]
	_current_preset = entry["preset"] as VFXPreset
	_current_preset_path = String(entry["path"])

	if _preset_option != null and _preset_option.selected != index:
		_preset_option.select(index)

	_sync_ui_from_preset()
	_update_texture_status_label()
	if _status_label != null:
		_status_label.text = "프리셋 로드: %s" % String(entry["name"])


func get_current_preset() -> VFXPreset:
	return _current_preset


func get_preset_count() -> int:
	return _preset_entries.size()


func get_preview_spawn_position() -> Vector2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1152.0, 648.0)
	var stage_width: float = maxf(240.0, vp_size.x - PANEL_WIDTH)
	return Vector2(stage_width * 0.5, vp_size.y * 0.5)


func play_current_preset() -> BaseVFX:
	if _current_preset == null or vfx_stage == null or BASE_VFX_SCENE == null:
		return null

	var inst: Node = BASE_VFX_SCENE.instantiate()
	if not (inst is BaseVFX):
		if inst != null:
			inst.queue_free()
		return null

	var base_vfx: BaseVFX = inst as BaseVFX
	vfx_stage.add_child(base_vfx)
	base_vfx.position = get_preview_spawn_position()
	base_vfx.play_preset(_current_preset, true)
	return base_vfx


func save_current_preset() -> Error:
	if _current_preset == null or _current_preset_path.is_empty():
		if _status_label != null:
			_status_label.text = "저장 실패: 저장 경로가 없는 프리셋입니다."
		return ERR_CANT_CREATE

	var err: Error = ResourceSaver.save(_current_preset, _current_preset_path)
	if _status_label != null:
		if err == OK:
			_status_label.text = "저장 완료: %s" % _current_preset_path
			_status_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.65, 1.0))
		else:
			_status_label.text = "저장 실패 (코드 %d): %s" % [err, _current_preset_path]
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.48, 0.45, 1.0))
	return err


func _build_tuning_ui() -> void:
	if ui_layer == null:
		return

	var ui_root: Control = Control.new()
	ui_root.name = "UiRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)

	# 좌상단 안내 & 텍스처 상태 배지 (Glow 비영향 UI 레이어)
	var hint_vbox: VBoxContainer = VBoxContainer.new()
	hint_vbox.name = "TopLeftInfo"
	hint_vbox.position = Vector2(18.0, 14.0)
	hint_vbox.add_theme_constant_override("separation", 4)
	hint_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hint_vbox)

	_hint_label = Label.new()
	_hint_label.name = "HintLabel"
	_hint_label.text = "VFX 실시간 프리뷰 (F6)  |  [Space] 재생"
	_hint_label.add_theme_font_size_override("font_size", 18)
	_hint_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 1.0))
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_vbox.add_child(_hint_label)

	_texture_status_label = Label.new()
	_texture_status_label.name = "TextureStatusLabel"
	_texture_status_label.add_theme_font_size_override("font_size", 13)
	_texture_status_label.add_theme_color_override("font_color", Color(0.70, 0.78, 0.88, 1.0))
	_texture_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_vbox.add_child(_texture_status_label)

	# 우측 튜닝 패널
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TuningPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -PANEL_WIDTH
	panel.offset_right = 0.0
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0

	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.09, 0.13, 0.94)
	panel_style.border_width_left = 2
	panel_style.border_color = Color(0.32, 0.36, 0.46, 0.9)
	panel.add_theme_stylebox_override("panel", panel_style)
	ui_root.add_child(panel)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)

	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	scroll.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title_label: Label = Label.new()
	title_label.text = "VFXPreset 실시간 튜닝"
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.76, 1.0))
	vbox.add_child(title_label)

	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	vbox.add_child(preset_row)

	var preset_lbl: Label = Label.new()
	preset_lbl.text = "프리셋"
	preset_lbl.custom_minimum_size = Vector2(56.0, 0.0)
	preset_lbl.add_theme_font_size_override("font_size", 14)
	preset_row.add_child(preset_lbl)

	_preset_option = OptionButton.new()
	_preset_option.name = "PresetOption"
	_preset_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_option.item_selected.connect(func(idx: int) -> void:
		select_preset_index(idx)
		play_current_preset()
	)
	preset_row.add_child(_preset_option)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	vbox.add_child(action_row)

	_play_button = Button.new()
	_play_button.name = "PlayButton"
	_play_button.text = "재생 (Space)"
	_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_button.custom_minimum_size = Vector2(0.0, 34.0)
	_play_button.pressed.connect(play_current_preset)
	action_row.add_child(_play_button)

	_save_button = Button.new()
	_save_button.name = "SaveButton"
	_save_button.text = "현재 프리셋 저장"
	_save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_button.custom_minimum_size = Vector2(0.0, 34.0)
	_save_button.pressed.connect(save_current_preset)
	action_row.add_child(_save_button)

	vbox.add_child(HSeparator.new())

	# 슬라이더 5종
	_add_slider_control(vbox, "fps", "FPS", 1.0, 60.0, 1.0, "%.0f")
	_add_slider_control(vbox, "hdr_boost", "HDR Boost", 0.5, 5.0, 0.05, "%.2f")
	_add_slider_control(vbox, "glow_threshold", "Glow Threshold", 0.0, 1.0, 0.05, "%.2f")
	_add_slider_control(vbox, "black_cutoff", "Black Cutoff", 0.0, 0.5, 0.01, "%.2f")
	_add_slider_control(vbox, "base_scale", "Base Scale", 0.2, 3.0, 0.05, "%.2f")

	vbox.add_child(HSeparator.new())

	# 체크박스 4종
	_add_checkbox_control(vbox, "use_additive", "use_additive (Additive 블렌드)")
	_add_checkbox_control(vbox, "remove_black_bg", "remove_black_bg (검은 배경 제거)")
	_add_checkbox_control(vbox, "scale_punch", "scale_punch (스케일 펀치)")
	_add_checkbox_control(vbox, "spawn_sparks", "spawn_sparks (보조 스파크)")

	vbox.add_child(HSeparator.new())

	_duration_label = Label.new()
	_duration_label.name = "DurationLabel"
	_duration_label.add_theme_font_size_override("font_size", 13)
	_duration_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.96, 1.0))
	vbox.add_child(_duration_label)

	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.72, 0.80, 0.88, 1.0))
	vbox.add_child(_status_label)


func _add_slider_control(
	parent: VBoxContainer,
	prop_name: String,
	label_text: String,
	min_val: float,
	max_val: float,
	step_val: float,
	fmt: String
) -> void:
	var block: VBoxContainer = VBoxContainer.new()
	block.add_theme_constant_override("separation", 2)
	parent.add_child(block)

	var header: HBoxContainer = HBoxContainer.new()
	block.add_child(header)

	var title: Label = Label.new()
	title.text = label_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.88, 0.90, 0.95, 1.0))
	header.add_child(title)

	var val_label: Label = Label.new()
	val_label.name = "Value_%s" % prop_name
	val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_label.add_theme_font_size_override("font_size", 13)
	val_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56, 1.0))
	header.add_child(val_label)

	var slider: HSlider = HSlider.new()
	slider.name = "Slider_%s" % prop_name
	slider.min_value = min_val
	slider.max_value = max_val
	slider.step = step_val
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(_on_slider_changed.bind(prop_name, fmt))
	block.add_child(slider)

	_sliders[prop_name] = slider
	_value_labels[prop_name] = val_label


func _add_checkbox_control(parent: VBoxContainer, prop_name: String, label_text: String) -> void:
	var cb: CheckBox = CheckBox.new()
	cb.name = "Check_%s" % prop_name
	cb.text = label_text
	cb.focus_mode = Control.FOCUS_NONE
	cb.add_theme_font_size_override("font_size", 13)
	cb.toggled.connect(_on_checkbox_toggled.bind(prop_name))
	parent.add_child(cb)
	_checkboxes[prop_name] = cb


func _sync_ui_from_preset() -> void:
	if _current_preset == null:
		return
	_syncing_ui = true

	_set_slider_value("fps", _current_preset.fps, "%.0f")
	_set_slider_value("hdr_boost", _current_preset.hdr_boost, "%.2f")
	_set_slider_value("glow_threshold", _current_preset.glow_threshold, "%.2f")
	_set_slider_value("black_cutoff", _current_preset.black_cutoff, "%.2f")
	_set_slider_value("base_scale", _current_preset.base_scale, "%.2f")

	_set_checkbox_value("use_additive", _current_preset.use_additive)
	_set_checkbox_value("remove_black_bg", _current_preset.remove_black_bg)
	_set_checkbox_value("scale_punch", _current_preset.scale_punch)
	_set_checkbox_value("spawn_sparks", _current_preset.spawn_sparks)

	_syncing_ui = false
	_update_duration_label()


func _set_slider_value(prop_name: String, val: float, fmt: String) -> void:
	if _sliders.has(prop_name):
		(_sliders[prop_name] as HSlider).value = val
	if _value_labels.has(prop_name):
		(_value_labels[prop_name] as Label).text = fmt % val


func _set_checkbox_value(prop_name: String, pressed: bool) -> void:
	if _checkboxes.has(prop_name):
		(_checkboxes[prop_name] as CheckBox).button_pressed = pressed


func _on_slider_changed(new_value: float, prop_name: String, fmt: String) -> void:
	if _value_labels.has(prop_name):
		(_value_labels[prop_name] as Label).text = fmt % new_value
	if _syncing_ui or _current_preset == null:
		return

	_current_preset.set(prop_name, new_value)
	_update_duration_label()
	_apply_live_to_active_vfx()


func _on_checkbox_toggled(toggled_on: bool, prop_name: String) -> void:
	if _syncing_ui or _current_preset == null:
		return

	_current_preset.set(prop_name, toggled_on)
	_apply_live_to_active_vfx()


func _apply_live_to_active_vfx() -> void:
	if vfx_stage == null or _current_preset == null:
		return
	for child: Node in vfx_stage.get_children():
		if child is BaseVFX:
			(child as BaseVFX).update_live_preset(_current_preset)


func _update_duration_label() -> void:
	if _duration_label == null or _current_preset == null:
		return
	var dur: float = _current_preset.get_duration()
	_duration_label.text = "예상 재생 시간: %.2fs (%d프레임 @ %.0f FPS)" % [
		dur,
		_current_preset.total_frames,
		_current_preset.fps,
	]


func _update_texture_status_label() -> void:
	if _texture_status_label == null or _current_preset == null:
		return
	if _current_preset.is_using_fallback_texture():
		var target_path: String = _current_preset.fallback_texture_path
		_texture_status_label.text = "텍스처: 폴백 시트 사용 중 (%s 미존재 시 자동 대체)" % target_path
		_texture_status_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45, 1.0))
	else:
		var src_path: String = (
			_current_preset.texture.resource_path
			if _current_preset.texture != null and not _current_preset.texture.resource_path.is_empty()
			else _current_preset.fallback_texture_path
		)
		_texture_status_label.text = "텍스처: %s (%dx%d)" % [src_path, _current_preset.hframes, _current_preset.vframes]
		_texture_status_label.add_theme_color_override("font_color", Color(0.66, 0.90, 0.78, 1.0))
