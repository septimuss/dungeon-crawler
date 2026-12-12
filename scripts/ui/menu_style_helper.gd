class_name MenuStyleHelper
extends RefCounted

## SPEC-16: 공용 에셋 주도 좌측 메뉴·리본 스타일 통일 헬퍼 (Combat / Town / Camp / Dialog / Modal 공유).
## - NORMAL: menu_ribbon_normal_9slice.png (#1C1B1A 폴백) + #CECDC3 텍스트
## - FOCUSED: menu_ribbon_focus_9slice.png (#D0A215 폴백) + 반전 #100F0F 텍스트 + 우측 전진(+8px) + "▶ "
## - DISABLED: menu_ribbon_disabled_9slice.png (#1C1B1A @ 0.50 폴백) + #575653 텍스트

enum ItemState {
	NORMAL,
	FOCUSED,
	DISABLED,
}

const ARROW_PREFIX: String = "▶ "
const IDLE_PREFIX: String = "   "

# Flexoki Dark verified semantic references (preserved for external callers)
const BG_NORMAL: Color = UIPalette.SURFACE_MAIN
const BG_SELECTED: Color = UIPalette.ACCENT_GOLD
const BG_DISABLED: Color = Color(UIPalette.SURFACE_MAIN.r, UIPalette.SURFACE_MAIN.g, UIPalette.SURFACE_MAIN.b, UIPalette.MENU_DISABLED_ALPHA)

const BORDER_NORMAL: Color = UIPalette.BORDER_DEFAULT
const BORDER_SELECTED: Color = UIPalette.ACCENT_GOLD
const BORDER_DISABLED: Color = UIPalette.BORDER_DEFAULT

const FONT_NORMAL: Color = UIPalette.TEXT_PRIMARY
const FONT_SELECTED: Color = UIPalette.BG_DIM
const FONT_DISABLED: Color = UIPalette.TEXT_DISABLED


## SPEC-16 Section 3.3: Unified item styling API across Combat, Town, Camp, Dialog, and ModalPopup.
static func apply_item_style(
	control: Control,
	state: ItemState,
	override_kit: UIStyleKit = null,
	registry: AssetRegistry = null
) -> void:
	if control == null:
		return

	var asset_key: String = "menu_normal"
	var font_col: Color = UIPalette.TEXT_PRIMARY
	match state:
		ItemState.FOCUSED:
			asset_key = "menu_focus"
			font_col = UIPalette.BG_DIM
		ItemState.DISABLED:
			asset_key = "menu_disabled"
			font_col = UIPalette.TEXT_DISABLED
		_:
			asset_key = "menu_normal"
			font_col = UIPalette.TEXT_PRIMARY

	var style: StyleBox = UIStyleKit.get_panel_style(asset_key, "", registry, override_kit)

	if control is Button:
		var btn: Button = control as Button
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		btn.add_theme_stylebox_override("pressed", style)
		btn.add_theme_stylebox_override("focus", style)
		btn.add_theme_stylebox_override("disabled", style)

		btn.add_theme_color_override("font_color", font_col)
		btn.add_theme_color_override("font_hover_color", font_col)
		btn.add_theme_color_override("font_focus_color", font_col)
		btn.add_theme_color_override("font_pressed_color", font_col)
		btn.add_theme_color_override("font_disabled_color", UIPalette.TEXT_DISABLED)
	elif control is Panel or control is PanelContainer:
		control.add_theme_stylebox_override("panel", style)


static func apply_menu_button_style(
	btn: Button,
	base_label: String,
	selected: bool,
	is_disabled: bool = false,
	override_kit: UIStyleKit = null,
	registry: AssetRegistry = null
) -> void:
	if btn == null:
		return

	var active: bool = selected and not is_disabled
	var state: ItemState = (
		ItemState.DISABLED if is_disabled
		else (ItemState.FOCUSED if active else ItemState.NORMAL)
	)
	btn.disabled = is_disabled
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.text = (ARROW_PREFIX if active else IDLE_PREFIX) + base_label
	apply_item_style(btn, state, override_kit, registry)
