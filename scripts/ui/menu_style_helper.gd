class_name MenuStyleHelper
extends RefCounted

## 마을·주점·전투 좌측 메뉴 버튼 스타일 통일 헬퍼 (SPEC-09.6.1).
## - 선택 행: "▶ " 화살표 + 약간 우측 전진(content_margin_left 증가) + 금색 테두리/배경 하이라이트
## - 비선택 행: 기본 좌측 여백 + 일반 테두리
## - 비활성 행: 어두운 배경 + 흐린 글자색

const ARROW_PREFIX: String = "▶ "
const IDLE_PREFIX: String = "   "

const BG_NORMAL: Color = Color(0.10, 0.12, 0.19, 0.90)
const BG_SELECTED: Color = Color(0.22, 0.26, 0.38, 0.98)
const BG_DISABLED: Color = Color(0.08, 0.09, 0.13, 0.72)

const BORDER_NORMAL: Color = Color(0.46, 0.50, 0.60, 0.92)
const BORDER_SELECTED: Color = Color(1.0, 0.85, 0.30, 1.0)
const BORDER_DISABLED: Color = Color(0.26, 0.30, 0.38, 0.78)

const FONT_NORMAL: Color = Color(0.90, 0.92, 0.96, 1.0)
const FONT_SELECTED: Color = Color(1.0, 0.94, 0.72, 1.0)
const FONT_DISABLED: Color = Color(0.50, 0.54, 0.62, 0.78)


static func apply_menu_button_style(
	btn: Button,
	base_label: String,
	selected: bool,
	is_disabled: bool = false
) -> void:
	if btn == null:
		return

	var active: bool = selected and not is_disabled
	btn.disabled = is_disabled
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.text = (ARROW_PREFIX if active else IDLE_PREFIX) + base_label

	var border_col: Color = BORDER_DISABLED if is_disabled else (BORDER_SELECTED if active else BORDER_NORMAL)
	var bg_col: Color = BG_DISABLED if is_disabled else (BG_SELECTED if active else BG_NORMAL)
	var left_pad: float = 14.0 if active else 8.0
	var style: StyleBoxFlat = _make_button_style(border_col, bg_col, 2 if active else 1, left_pad)

	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	btn.add_theme_stylebox_override("focus", style)
	btn.add_theme_stylebox_override("disabled", style)

	btn.add_theme_color_override("font_color", FONT_SELECTED if active else FONT_NORMAL)
	btn.add_theme_color_override("font_hover_color", FONT_SELECTED if active else FONT_NORMAL)
	btn.add_theme_color_override("font_focus_color", FONT_SELECTED if active else FONT_NORMAL)
	btn.add_theme_color_override("font_pressed_color", FONT_SELECTED)
	btn.add_theme_color_override("font_disabled_color", FONT_DISABLED)


static func _make_button_style(
	border_color: Color,
	bg_color: Color,
	border_w: int,
	left_margin: float
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = border_w
	style.border_width_top = border_w
	style.border_width_right = border_w
	style.border_width_bottom = border_w
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = left_margin
	style.content_margin_right = 8.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style
