class_name UIPalette
extends RefCounted

## SPEC-16: Verified Flexoki Dark semantic color tokens (100% off-palette-free).
## All text colors, modulate tints, and fallback StyleBoxFlat fills MUST use these constants.

const BG_DIM: Color = Color("#100F0F")          # BG (Black) — Fullscreen modal dim, focus ribbon inverted text
const SURFACE_MAIN: Color = Color("#1C1B1A")    # BG-2 (950) — Primary panel fallback fill, normal menu ribbon
const SURFACE_SUB: Color = Color("#282726")     # UI (900)   — Sub-panel fallback fill, HP bar track, explored floor
const BORDER_DEFAULT: Color = Color("#343331")  # UI-2 (850) — Default 1px border fallback, empty pip, EMPTY frame
const BORDER_STRONG: Color = Color("#403E3C")   # UI-3 (800) — Double hairline border, automap wall lines, dividers
const TEXT_DISABLED: Color = Color("#575653")   # TX-3 (700) — Disabled menu items, EMPTY slot label, dead portrait dim
const TEXT_MUTED: Color = Color("#878580")      # TX-2 (500) — Secondary captions, keybind hint text, unfocused metadata
const TEXT_PRIMARY: Color = Color("#CECDC3")    # TX (200)   — Primary labels, battle log text, names, current HP
const ACCENT_GOLD: Color = Color("#D0A215")     # Yellow 400 — Focused menu ribbon, corner brackets, player arrow, base pip
const ACCENT_ORANGE: Color = Color("#DA702C")   # Orange 400 — Active turn actor emphasis, {hits} HIT highlight
const STATUS_SUCCESS: Color = Color("#879A39")  # Green 400  — Healthy HP bar (> 30%), heal log, positive stat delta
const STATUS_DANGER: Color = Color("#D14D41")   # Red 400    — Critical HP bar (<= 30%), DEAD state, damage/short pip, death
const STATUS_INFO: Color = Color("#4385BE")     # Blue 400   — Spell tier diamonds, automap doors/stairs, buff/info highlights
const STATUS_TAG: Color = Color("#3AA99F")      # Cyan 400   — Growth gain pip, buff/passive tags
const STATUS_CURSE: Color = Color("#8B7EC8")    # Purple 400 — Status ailments, cursed equipment tag

# Standard semantic alpha presets
const MODAL_DIM_ALPHA: float = 0.65
const PANEL_MAIN_ALPHA: float = 0.88
const PANEL_SUB_ALPHA: float = 0.90
const MENU_NORMAL_ALPHA: float = 0.92
const MENU_DISABLED_ALPHA: float = 0.50
const PARTY_EMPTY_ALPHA: float = 0.75


static func with_alpha(col: Color, alpha: float) -> Color:
	return Color(col.r, col.g, col.b, clampf(alpha, 0.0, 1.0))


static func to_bbcode_hex(col: Color) -> String:
	return "#" + col.to_html(false).to_upper()


static func get_all_tokens() -> Dictionary:
	return {
		"BG_DIM": BG_DIM,
		"SURFACE_MAIN": SURFACE_MAIN,
		"SURFACE_SUB": SURFACE_SUB,
		"BORDER_DEFAULT": BORDER_DEFAULT,
		"BORDER_STRONG": BORDER_STRONG,
		"TEXT_DISABLED": TEXT_DISABLED,
		"TEXT_MUTED": TEXT_MUTED,
		"TEXT_PRIMARY": TEXT_PRIMARY,
		"ACCENT_GOLD": ACCENT_GOLD,
		"ACCENT_ORANGE": ACCENT_ORANGE,
		"STATUS_SUCCESS": STATUS_SUCCESS,
		"STATUS_DANGER": STATUS_DANGER,
		"STATUS_INFO": STATUS_INFO,
		"STATUS_TAG": STATUS_TAG,
		"STATUS_CURSE": STATUS_CURSE,
	}
