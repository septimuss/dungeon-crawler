class_name StandingPortraitUI
extends Control

## 전투(CombatUI)와 마을·주점(TownUI)이 공유하는 우측 하단 대형 스탠딩 일러스트 컴포넌트 (SPEC-09.6.1).
## - 전투 화면과 동일한 우측 최하단 밀착 배치 및 비율(height_ratio=0.90, right_margin=16.0)
## - AssetRegistry 폴백 + CharacterData.resolve_standing_texture() + 텍스트 폴백 프레임 지원
## - 주점 상태/전직/성장 세부 패널의 하위 레이어에 배치해 반투명 패널 뒤로 일러스트가 항상 비쳐 보이게 함

@export_range(0.4, 1.1, 0.02) var standing_height_ratio: float = 0.90:
	set(value):
		standing_height_ratio = value
		update_standing_layout()
@export var standing_right_margin: float = 16.0:
	set(value):
		standing_right_margin = value
		update_standing_layout()
@export var standing_bottom_offset: float = 0.0:
	set(value):
		standing_bottom_offset = value
		update_standing_layout()
@export var use_pixel_filter: bool = false

const PANEL_BG_SOFT: Color = Color(0.06, 0.07, 0.11, 0.72)
const PANEL_BORDER_NORMAL: Color = Color(0.46, 0.50, 0.60, 0.92)

var asset_registry: AssetRegistry
var _displayed_character: CharacterData = null

var _standing_tex_rect: TextureRect
var _standing_fallback_panel: Panel
var _standing_fallback_initial: Label
var _standing_fallback_name: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_layout()
	if not resized.is_connected(update_standing_layout):
		resized.connect(update_standing_layout)
	update_standing_layout()


func setup(asset_registry_ref: AssetRegistry = null) -> void:
	asset_registry = asset_registry_ref


func set_character(ch: CharacterData) -> void:
	_displayed_character = ch
	if _standing_tex_rect == null or _standing_fallback_panel == null:
		return

	if ch == null:
		_standing_tex_rect.texture = null
		_standing_tex_rect.visible = false
		_standing_fallback_panel.visible = false
		return

	var tex: Texture2D = _resolve_standing_texture(ch)
	if tex != null:
		_standing_tex_rect.texture = tex
		_standing_tex_rect.texture_filter = _get_2d_filter()
		_standing_tex_rect.visible = true
		_standing_fallback_panel.visible = false
	else:
		_standing_tex_rect.texture = null
		_standing_tex_rect.visible = false
		_standing_fallback_panel.visible = true
		_standing_fallback_initial.text = ch.display_name.left(1) if not ch.display_name.is_empty() else "?"
		_standing_fallback_name.text = ch.display_name

	update_standing_layout()


func clear_character() -> void:
	set_character(null)


func get_displayed_character() -> CharacterData:
	return _displayed_character


func update_standing_layout() -> void:
	if _standing_tex_rect == null or _standing_fallback_panel == null:
		return

	var vp_size: Vector2 = size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		var parent_ctrl: Control = get_parent() as Control
		if parent_ctrl != null and parent_ctrl.size.x > 1.0 and parent_ctrl.size.y > 1.0:
			vp_size = parent_ctrl.size
		else:
			vp_size = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)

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

	_standing_fallback_initial.position = Vector2(16.0, target_h * 0.28)
	_standing_fallback_initial.size = Vector2(maxf(40.0, fb_w - 32.0), 96.0)
	_standing_fallback_name.position = Vector2(16.0, target_h * 0.48)
	_standing_fallback_name.size = Vector2(maxf(40.0, fb_w - 32.0), 36.0)


func _build_layout() -> void:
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
	_standing_tex_rect.texture_filter = _get_2d_filter()
	_standing_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standing_tex_rect.visible = false
	add_child(_standing_tex_rect)

	_standing_fallback_panel = Panel.new()
	_standing_fallback_panel.name = "StandingFallback"
	_standing_fallback_panel.anchor_left = 1.0
	_standing_fallback_panel.anchor_right = 1.0
	_standing_fallback_panel.anchor_top = 1.0
	_standing_fallback_panel.anchor_bottom = 1.0
	_standing_fallback_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_standing_fallback_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_standing_fallback_panel.clip_contents = true
	_standing_fallback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standing_fallback_panel.add_theme_stylebox_override("panel", _make_style())
	_standing_fallback_panel.visible = false
	add_child(_standing_fallback_panel)

	_standing_fallback_initial = Label.new()
	_standing_fallback_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_standing_fallback_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_standing_fallback_initial.clip_text = true
	_standing_fallback_initial.add_theme_font_size_override("font_size", 64)
	_standing_fallback_initial.add_theme_color_override("font_color", Color(0.88, 0.90, 0.96, 0.78))
	_standing_fallback_initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standing_fallback_panel.add_child(_standing_fallback_initial)

	_standing_fallback_name = Label.new()
	_standing_fallback_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_standing_fallback_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_standing_fallback_name.clip_text = true
	_standing_fallback_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_standing_fallback_name.add_theme_font_size_override("font_size", 20)
	_standing_fallback_name.add_theme_color_override("font_color", Color(0.95, 0.92, 0.80, 0.92))
	_standing_fallback_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standing_fallback_panel.add_child(_standing_fallback_name)


func _resolve_standing_texture(ch: CharacterData) -> Texture2D:
	if ch == null:
		return null
	if asset_registry != null and not ch.id.is_empty():
		var reg_tex: Texture2D = asset_registry.get_texture("characters", "%s_standing" % ch.id, true)
		if reg_tex != null:
			return reg_tex
	return ch.resolve_standing_texture()


func _get_2d_filter() -> CanvasItem.TextureFilter:
	return (
		CanvasItem.TEXTURE_FILTER_NEAREST if use_pixel_filter
		else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	)


func _make_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_BG_SOFT
	style.border_color = PANEL_BORDER_NORMAL
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	return style
