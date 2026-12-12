class_name UIStyleKit
extends RefCounted

## SPEC-16: Asset-Driven Common UI Kit ("Astrolabe & Rhombus" — Flexoki Dark).
## - Loads PNG assets lazily from res://assets/ui/common/ via AssetRegistry.load_ui_texture().
## - Builds 9-slice StyleBoxTexture (TILE on panel_box edges to prevent micro-ruler stretching),
##   TextureProgressBar textures, and verified Flexoki Dark StyleBoxFlat / ColorRect fallbacks.
## - Supports Phase-2 per-screen override_path and per-component UIStyleKit override instances.

const COMMON_ASSET_DIR: String = "res://assets/ui/common"

const ASSET_FILENAMES: Dictionary = {
	"panel_box": "panel_box_9slice.png",
	"panel_box_sub": "panel_box_sub_9slice.png",
	"panel_box_compact": "panel_box_sub_9slice.png",
	"menu_normal": "menu_ribbon_normal_9slice.png",
	"menu_focus": "menu_ribbon_focus_9slice.png",
	"menu_disabled": "menu_ribbon_disabled_9slice.png",
	"party_frame": "party_card_frame.png",
	"party_frame_focus": "party_card_frame_focus.png",
	"party_empty": "party_card_empty.png",
	"party_mask": "party_portrait_mask.png",
	"hp_track": "hp_bar_track.png",
	"hp_fill_ok": "hp_bar_fill_ok.png",
	"hp_fill_low": "hp_bar_fill_low.png",
	"pip_base": "pip_base.png",
	"pip_gain": "pip_gain.png",
	"pip_short": "pip_short.png",
	"pip_empty": "pip_empty.png",
	"icon_spell": "icon_spell_diamond.png",
	"icon_cursor": "icon_cursor_diamond.png",
}

# Stateless warn-once set when called without an AssetRegistry instance (strings only, zero resource refs).
static var _stateless_missing_logged: Dictionary = {}

# Instance-level overrides (for Phase-2 per-screen styling and headless fallback tests)
var asset_registry: AssetRegistry = null
var path_overrides: Dictionary = {} # asset_key -> custom res:// path
var asset_dir_override: String = ""
var force_fallback: bool = false


func _init(
	p_registry: AssetRegistry = null,
	p_overrides: Dictionary = {},
	p_asset_dir_override: String = "",
	p_force_fallback: bool = false
) -> void:
	asset_registry = p_registry
	path_overrides = p_overrides.duplicate()
	asset_dir_override = p_asset_dir_override
	force_fallback = p_force_fallback


func set_override(asset_key: String, custom_path: String) -> void:
	if custom_path.strip_edges().is_empty():
		path_overrides.erase(asset_key)
	else:
		path_overrides[asset_key] = custom_path.strip_edges()


func clear_overrides() -> void:
	path_overrides.clear()


static func clear_stateless_warnings() -> void:
	_stateless_missing_logged.clear()


static func get_default_asset_path(asset_key: String) -> String:
	var fn: String = String(ASSET_FILENAMES.get(asset_key, ""))
	if fn.is_empty():
		return ""
	return "%s/%s" % [COMMON_ASSET_DIR, fn]


static func get_texture(
	asset_key: String,
	override_path: String = "",
	registry: AssetRegistry = null,
	override_kit: UIStyleKit = null
) -> Texture2D:
	if override_kit != null and override_kit.force_fallback:
		return null

	var reg: AssetRegistry = registry if registry != null else (override_kit.asset_registry if override_kit != null else null)

	# 1. Explicit per-call override_path (Phase-2 override hook)
	var clean_override: String = override_path.strip_edges()
	if not clean_override.is_empty():
		var ov_tex: Texture2D = _load_texture_via_registry(clean_override, reg)
		if ov_tex != null:
			return ov_tex

	# 2. Per-component UIStyleKit override map
	if override_kit != null and override_kit.path_overrides.has(asset_key):
		var kit_ov_path: String = String(override_kit.path_overrides[asset_key]).strip_edges()
		if not kit_ov_path.is_empty():
			var kit_tex: Texture2D = _load_texture_via_registry(kit_ov_path, reg)
			if kit_tex != null:
				return kit_tex

	# 3. Common manifest asset path (or kit directory override)
	var fn: String = String(ASSET_FILENAMES.get(asset_key, ""))
	if fn.is_empty():
		return null
	var base_dir: String = (
		override_kit.asset_dir_override.strip_edges().trim_suffix("/")
		if (override_kit != null and not override_kit.asset_dir_override.strip_edges().is_empty())
		else COMMON_ASSET_DIR
	)
	var common_path: String = "%s/%s" % [base_dir, fn]
	return _load_texture_via_registry(common_path, reg)


## Primary style factory: resolves override_path -> kit override -> common PNG -> Flexoki Dark StyleBoxFlat fallback.
static func get_panel_style(
	asset_key: String,
	override_path: String = "",
	registry: AssetRegistry = null,
	override_kit: UIStyleKit = null,
	content_margins: Vector4 = Vector4(-1.0, -1.0, -1.0, -1.0),
	modulate_color: Color = Color.WHITE
) -> StyleBox:
	var tex: Texture2D = get_texture(asset_key, override_path, registry, override_kit)
	var effective_modulate: Color = modulate_color

	# Spec 3.2: menu_disabled may gracefully fall back to menu_normal tinted at 0.55 alpha if disabled PNG is absent
	if tex == null and asset_key == "menu_disabled":
		var normal_tex: Texture2D = get_texture("menu_normal", "", registry, override_kit)
		if normal_tex != null:
			tex = normal_tex
			effective_modulate = Color(modulate_color.r, modulate_color.g, modulate_color.b, modulate_color.a * 0.55)

	if tex != null:
		return _build_nine_slice_stylebox(asset_key, tex, content_margins, effective_modulate)

	return make_fallback_style(asset_key, content_margins)


static func _build_nine_slice_stylebox(
	asset_key: String,
	tex: Texture2D,
	content_margins: Vector4,
	modulate_color: Color
) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = tex
	sb.modulate_color = modulate_color

	match asset_key:
		"panel_box":
			sb.texture_margin_left = 32.0
			sb.texture_margin_top = 32.0
			sb.texture_margin_right = 32.0
			sb.texture_margin_bottom = 32.0
			sb.content_margin_left = 20.0
			sb.content_margin_right = 20.0
			sb.content_margin_top = 16.0
			sb.content_margin_bottom = 16.0
			sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		"panel_box_sub":
			sb.texture_margin_left = 24.0
			sb.texture_margin_top = 24.0
			sb.texture_margin_right = 24.0
			sb.texture_margin_bottom = 24.0
			sb.content_margin_left = 12.0
			sb.content_margin_right = 12.0
			sb.content_margin_top = 8.0
			sb.content_margin_bottom = 8.0
			sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
			sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		"panel_box_compact":
			sb.texture_margin_left = 14.0
			sb.texture_margin_top = 14.0
			sb.texture_margin_right = 14.0
			sb.texture_margin_bottom = 14.0
			sb.content_margin_left = 12.0
			sb.content_margin_right = 12.0
			sb.content_margin_top = 6.0
			sb.content_margin_bottom = 6.0
			sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
			sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		"menu_focus":
			sb.texture_margin_left = 16.0
			sb.texture_margin_top = 8.0
			sb.texture_margin_right = 40.0
			sb.texture_margin_bottom = 8.0
			sb.content_margin_left = 22.0 # +8px forward horizontal indent vs menu_normal (14px)
			sb.content_margin_right = 36.0
			sb.content_margin_top = 4.0
			sb.content_margin_bottom = 4.0
			sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
			sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		"menu_normal", "menu_disabled":
			sb.texture_margin_left = 16.0
			sb.texture_margin_top = 8.0
			sb.texture_margin_right = 32.0
			sb.texture_margin_bottom = 8.0
			sb.content_margin_left = 14.0
			sb.content_margin_right = 28.0
			sb.content_margin_top = 4.0
			sb.content_margin_bottom = 4.0
			sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
			sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		_:
			sb.texture_margin_left = 16.0
			sb.texture_margin_top = 16.0
			sb.texture_margin_right = 16.0
			sb.texture_margin_bottom = 16.0
			sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
			sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH

	if content_margins.x >= 0.0:
		sb.content_margin_left = content_margins.x
	if content_margins.y >= 0.0:
		sb.content_margin_top = content_margins.y
	if content_margins.z >= 0.0:
		sb.content_margin_right = content_margins.z
	if content_margins.w >= 0.0:
		sb.content_margin_bottom = content_margins.w

	return sb


static func make_fallback_style(
	asset_key: String,
	content_margins: Vector4 = Vector4(-1.0, -1.0, -1.0, -1.0)
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1

	match asset_key:
		"panel_box":
			sb.bg_color = UIPalette.with_alpha(UIPalette.SURFACE_MAIN, UIPalette.PANEL_MAIN_ALPHA)
			sb.border_color = UIPalette.BORDER_STRONG
			sb.content_margin_left = 20.0
			sb.content_margin_right = 20.0
			sb.content_margin_top = 16.0
			sb.content_margin_bottom = 16.0
		"panel_box_sub":
			sb.bg_color = UIPalette.with_alpha(UIPalette.SURFACE_SUB, UIPalette.PANEL_SUB_ALPHA)
			sb.border_color = UIPalette.BORDER_DEFAULT
			sb.content_margin_left = 12.0
			sb.content_margin_right = 12.0
			sb.content_margin_top = 8.0
			sb.content_margin_bottom = 8.0
		"panel_box_compact":
			sb.bg_color = UIPalette.with_alpha(UIPalette.SURFACE_SUB, UIPalette.PANEL_SUB_ALPHA)
			sb.border_color = UIPalette.BORDER_DEFAULT
			sb.content_margin_left = 12.0
			sb.content_margin_right = 12.0
			sb.content_margin_top = 6.0
			sb.content_margin_bottom = 6.0
		"menu_normal":
			sb.bg_color = UIPalette.with_alpha(UIPalette.SURFACE_MAIN, UIPalette.MENU_NORMAL_ALPHA)
			sb.border_color = UIPalette.BORDER_DEFAULT
			sb.content_margin_left = 14.0
			sb.content_margin_right = 28.0
			sb.content_margin_top = 4.0
			sb.content_margin_bottom = 4.0
		"menu_focus":
			sb.bg_color = UIPalette.ACCENT_GOLD
			sb.border_color = UIPalette.ACCENT_GOLD
			sb.content_margin_left = 22.0
			sb.content_margin_right = 36.0
			sb.content_margin_top = 4.0
			sb.content_margin_bottom = 4.0
		"menu_disabled":
			sb.bg_color = UIPalette.with_alpha(UIPalette.SURFACE_MAIN, UIPalette.MENU_DISABLED_ALPHA)
			sb.border_color = UIPalette.BORDER_DEFAULT
			sb.content_margin_left = 14.0
			sb.content_margin_right = 28.0
			sb.content_margin_top = 4.0
			sb.content_margin_bottom = 4.0
		"party_frame":
			sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
			sb.border_color = UIPalette.BORDER_STRONG
		"party_frame_focus":
			sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
			sb.border_color = UIPalette.ACCENT_GOLD
			sb.border_width_left = 2
			sb.border_width_top = 2
			sb.border_width_right = 2
			sb.border_width_bottom = 2
		"party_empty":
			sb.bg_color = UIPalette.with_alpha(UIPalette.BG_DIM, 0.78)
			sb.border_color = UIPalette.BORDER_DEFAULT
		_:
			sb.bg_color = UIPalette.with_alpha(UIPalette.SURFACE_MAIN, UIPalette.PANEL_MAIN_ALPHA)
			sb.border_color = UIPalette.BORDER_STRONG

	if content_margins.x >= 0.0:
		sb.content_margin_left = content_margins.x
	if content_margins.y >= 0.0:
		sb.content_margin_top = content_margins.y
	if content_margins.z >= 0.0:
		sb.content_margin_right = content_margins.z
	if content_margins.w >= 0.0:
		sb.content_margin_bottom = content_margins.w

	return sb


static func make_flat_accent_style(
	bg_color: Color,
	border_color: Color,
	border_width: int = 1
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = border_width
	sb.border_width_top = border_width
	sb.border_width_right = border_width
	sb.border_width_bottom = border_width
	return sb


static func make_hp_bar_fallback_styles(is_low: bool) -> Dictionary:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = UIPalette.SURFACE_SUB
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = UIPalette.STATUS_DANGER if is_low else UIPalette.STATUS_SUCCESS
	return {
		"background": bg,
		"fill": fill,
	}


static func make_placeholder_texture(size: Vector2i = Vector2i(16, 16), _color: Color = UIPalette.SURFACE_SUB) -> PlaceholderTexture2D:
	var ph: PlaceholderTexture2D = PlaceholderTexture2D.new()
	ph.size = Vector2(maxi(1, size.x), maxi(1, size.y))
	return ph


static func _load_texture_via_registry(path: String, registry: AssetRegistry) -> Texture2D:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return null
	if registry != null:
		return registry.load_ui_texture(clean_path)

	if ResourceLoader.exists(clean_path):
		var res: Resource = load(clean_path)
		if res is Texture2D:
			return res as Texture2D
	elif FileAccess.file_exists(clean_path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(clean_path))
		if img != null and not img.is_empty():
			if not img.has_mipmaps():
				img.generate_mipmaps()
			return ImageTexture.create_from_image(img)

	if not _stateless_missing_logged.has(clean_path):
		_stateless_missing_logged[clean_path] = true
		push_warning("UIStyleKit: UI 텍스처를 찾을 수 없습니다 (path='%s')." % clean_path)
	return null
