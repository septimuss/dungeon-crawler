class_name EquipmentDetailPanelUI
extends Panel

## SPEC-18: TownUI / CampUI(및 향후 상점·창고·연금) 공용 2-페이지 장비 상세 패널.
## - 고정 기하: position = (242, 66), size = (810, 490), alpha = 0.91 (StandingPortraitUI 투과, PartyBarUI 유지)
## - 공통 헤더 (44px): 아이템명 + [미감정]/[저주]/[제약해제] 배지 + 2페이지 탭 버튼 (중복 [Q/E] 텍스트 없음)
## - Page 1: 미감정명 행 + 시안 B 하이브리드 요약 칩(고정 3행, DataDB 동적 순회, MAX_INLINE_CHIPS 초과 배지, Tab 전체 조건 매트릭스) + 연금 제약 해제 인라인 직접 갱신 + 2열 기본 성능 + 선택 사용 효과/부여 스킬 스트립
## - Page 2: CombatAffinityPanelUI(StatusDisplayMode.ITEM_SINGLE) 100% 공용 재사용 (미감정 시 '?' 마스킹)

enum Page {
	BASIC = 0,
	AFFINITY = 1,
}

signal page_changed(new_page: int)
signal conditions_expanded_changed(expanded: bool)
signal race_expanded_changed(expanded: bool)
signal closed()

const PANEL_POS: Vector2 = Vector2(242.0, 66.0)
const PANEL_SIZE: Vector2 = Vector2(810.0, 490.0)
const PANEL_BG_ALPHA: float = 0.91

var asset_registry: AssetRegistry = null
var style_kit: UIStyleKit = null

var _current_page: int = Page.BASIC
var _conditions_expanded: bool = false
var _detail_model: Dictionary = {}
var _is_open: bool = false
var _layout_built: bool = false

# 공통 헤더 (44px)
var _header_root: Control
var _title_box: HBoxContainer
var _item_name_lbl: Label
var _badge_unid: Panel
var _badge_unid_lbl: Label
var _badge_cursed: Panel
var _badge_cursed_lbl: Label
var _badge_unlocked: Panel
var _badge_unlocked_lbl: Label
var _tab_basic_btn: Button
var _tab_affinity_btn: Button

# Page 1: 기본 · 장착 조건 · 성능
var _page_basic_root: Control
var _unid_card: Panel
var _unid_chip_lbl: Label
var _unid_value_lbl: Label

var _cond_card: Panel
var _cond_header_lbl: Label
var _cond_toggle_btn: Button
var _cond_row_labels: Dictionary = {}      # category -> Label
var _cond_row_containers: Dictionary = {}  # category -> HBoxContainer
var _cond_row_chips: Dictionary = {}       # category -> Array[Control]
var _cond_overflow_badges: Dictionary = {} # category -> Control

var _stats_card: Panel
var _stats_header_lbl: Label
var _stat_label_nodes: Dictionary = {}     # key -> Label
var _stat_value_nodes: Dictionary = {}     # key -> Label
var _extra_effect_strip: Panel
var _extra_effect_lbl: Label

var _cond_matrix_card: Panel
var _cond_matrix_vbox: VBoxContainer

# Page 2: 공방 대칭표 · 종족 특효 (CombatAffinityPanelUI 100% 공용)
var _page_affinity_root: Control
var _affinity_panel: CombatAffinityPanelUI


func _ready() -> void:
	position = PANEL_POS
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_layout()
	_apply_panel_styles()
	var loc: Node = _get_loc_mgr()
	if loc != null and loc.has_signal("locale_changed") and not loc.is_connected("locale_changed", _on_locale_changed):
		loc.connect("locale_changed", _on_locale_changed)
	if not _detail_model.is_empty():
		_render_all()


func setup(asset_registry_ref: AssetRegistry = null, style_kit_ref: UIStyleKit = null) -> void:
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_ensure_layout()
	_apply_panel_styles()
	if not _detail_model.is_empty():
		_render_all()


func set_style_kit(style_kit_ref: UIStyleKit) -> void:
	style_kit = style_kit_ref
	_ensure_layout()
	_apply_panel_styles()
	if not _detail_model.is_empty():
		_render_all()


## 공용 장비 상세 열람 진입점 (TownUI / CampUI 공용).
func open_item(item_entry: Dictionary, item_def: Dictionary, db: DataDB) -> void:
	_ensure_layout()
	_detail_model = ItemDetailViewModel.build_detail_model(item_entry, db, item_def)
	_current_page = Page.BASIC
	_conditions_expanded = false
	if _affinity_panel != null:
		_affinity_panel.set_race_expanded(false)
	_is_open = true
	visible = true
	_render_all()
	page_changed.emit(_current_page)


func close_panel() -> void:
	if not _is_open and not visible:
		return
	_is_open = false
	visible = false
	_conditions_expanded = false
	closed.emit()


func is_open() -> bool:
	return _is_open and visible


func get_current_page() -> int:
	return _current_page


func set_page(page_idx: int) -> void:
	var target: int = Page.AFFINITY if posmod(page_idx, 2) == 1 else Page.BASIC
	var changed: bool = (_current_page != target)
	_current_page = target
	# 페이지 전환 시 Page 1 조건 확장 드로어를 닫는다 (SPEC-18 Section 7.1)
	if _conditions_expanded:
		_conditions_expanded = false
		conditions_expanded_changed.emit(false)
	_ensure_layout()
	_refresh_page_visibility_and_tabs()
	_refresh_lower_area_visibility()
	if changed:
		page_changed.emit(_current_page)


func toggle_page() -> int:
	set_page(Page.AFFINITY if _current_page == Page.BASIC else Page.BASIC)
	return _current_page


func is_conditions_expanded() -> bool:
	return _conditions_expanded


func set_conditions_expanded(expanded: bool) -> void:
	var is_ident: bool = bool(_detail_model.get("is_identified", true))
	var target: bool = expanded and is_ident
	var changed: bool = (_conditions_expanded != target)
	_conditions_expanded = target
	_ensure_layout()
	_refresh_lower_area_visibility()
	if changed:
		conditions_expanded_changed.emit(_conditions_expanded)


func toggle_conditions_expanded() -> bool:
	set_conditions_expanded(not _conditions_expanded)
	return _conditions_expanded


func is_race_expanded() -> bool:
	_ensure_layout()
	return _affinity_panel.is_race_expanded()


func handle_key_code(code: int) -> bool:
	if not is_open():
		return false
	match code:
		KEY_Q, KEY_E:
			toggle_page()
			return true
		KEY_TAB:
			if _current_page == Page.BASIC:
				toggle_conditions_expanded()
			else:
				_affinity_panel.toggle_race_expanded()
			return true
		KEY_SPACE, KEY_I:
			close_panel()
			return true
	# 상세 패널이 열린 동안 하위 화면 입력을 모두 차단한다
	return true


func get_detail_model() -> Dictionary:
	return _detail_model.duplicate(true)


func get_combat_affinity_panel() -> CombatAffinityPanelUI:
	_ensure_layout()
	return _affinity_panel


func get_condition_row_chips(category: String) -> Array[Control]:
	_ensure_layout()
	if _cond_row_chips.has(category):
		return _cond_row_chips[category] as Array[Control]
	return []


func get_condition_overflow_badge(category: String) -> Control:
	_ensure_layout()
	var raw: Variant = _cond_overflow_badges.get(category, null)
	return raw as Control if raw is Control else null


func get_stat_value_label(stat_key: String) -> Label:
	_ensure_layout()
	var raw: Variant = _stat_value_nodes.get(stat_key, null)
	return raw as Label if raw is Label else null


func get_extra_effect_strip() -> Panel:
	_ensure_layout()
	return _extra_effect_strip


func get_visible_text() -> String:
	_ensure_layout()
	var parts: PackedStringArray = PackedStringArray()
	_collect_visible_texts(_header_root, parts)
	if _current_page == Page.BASIC:
		_collect_visible_texts(_page_basic_root, parts)
	else:
		_collect_visible_texts(_page_affinity_root, parts)
	return "\n".join(parts)


func get_layout_metrics() -> Dictionary:
	_ensure_layout()
	return {
		"position": position,
		"size": size,
		"header_size": _header_root.size,
		"unid_card_size": _unid_card.size,
		"cond_card_size": _cond_card.size,
		"stats_card_size": _stats_card.size,
		"matrix_card_size": _cond_matrix_card.size,
		"affinity_size": _affinity_panel.size,
	}


## =========================================================
## 레이아웃 구축 (810 × 490 고정, alpha = 0.91)
## =========================================================

func _ensure_layout() -> void:
	if _layout_built:
		return
	_layout_built = true
	position = PANEL_POS
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true

	_build_header_bar()
	_build_page_basic()
	_build_page_affinity()
	_refresh_page_visibility_and_tabs()


func _apply_panel_styles() -> void:
	if not _layout_built:
		return
	var outer_sb: StyleBox = UIStyleKit.get_panel_style(
		"panel_box",
		"",
		asset_registry,
		style_kit,
		Vector4(-1.0, -1.0, -1.0, -1.0),
		Color(1.0, 1.0, 1.0, PANEL_BG_ALPHA)
	)
	if outer_sb is StyleBoxFlat:
		(outer_sb as StyleBoxFlat).bg_color = UIPalette.with_alpha(UIPalette.SURFACE_MAIN, PANEL_BG_ALPHA)
	add_theme_stylebox_override("panel", outer_sb)

	for sp: Panel in [_unid_card, _cond_card, _stats_card, _cond_matrix_card]:
		if sp != null:
			sp.add_theme_stylebox_override(
				"panel",
				UIStyleKit.get_panel_style("panel_box_sub", "", asset_registry, style_kit)
			)

	if _affinity_panel != null:
		_affinity_panel.asset_registry = asset_registry
		_affinity_panel.style_kit = style_kit
		_affinity_panel.apply_panel_styles()


func _build_header_bar() -> void:
	_header_root = Control.new()
	_header_root.name = "HeaderBar"
	_header_root.position = Vector2(16.0, 8.0)
	_header_root.custom_minimum_size = Vector2(778.0, 44.0)
	_header_root.size = Vector2(778.0, 44.0)
	_header_root.clip_contents = true
	add_child(_header_root)

	_title_box = HBoxContainer.new()
	_title_box.name = "TitleAndBadgesBox"
	_title_box.position = Vector2(0.0, 6.0)
	_title_box.custom_minimum_size = Vector2(378.0, 32.0)
	_title_box.size = Vector2(378.0, 32.0)
	_title_box.add_theme_constant_override("separation", 6)
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_root.add_child(_title_box)

	_item_name_lbl = Label.new()
	_item_name_lbl.name = "ItemNameLabel"
	_item_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_name_lbl.custom_minimum_size = Vector2(120.0, 32.0)
	_item_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_item_name_lbl.clip_text = true
	_item_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_item_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_name_lbl.add_theme_font_size_override("font_size", 17)
	_item_name_lbl.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
	_title_box.add_child(_item_name_lbl)

	var b_unid: Dictionary = _make_header_badge("BadgeUnidentified", UIPalette.STATUS_CURSE, 74.0)
	_badge_unid = b_unid["panel"] as Panel
	_badge_unid_lbl = b_unid["label"] as Label
	_title_box.add_child(_badge_unid)

	var b_cursed: Dictionary = _make_header_badge("BadgeCursed", UIPalette.STATUS_DANGER, 58.0)
	_badge_cursed = b_cursed["panel"] as Panel
	_badge_cursed_lbl = b_cursed["label"] as Label
	_title_box.add_child(_badge_cursed)

	var b_unlocked: Dictionary = _make_header_badge("BadgeUnlocked", UIPalette.STATUS_TAG, 74.0)
	_badge_unlocked = b_unlocked["panel"] as Panel
	_badge_unlocked_lbl = b_unlocked["label"] as Label
	_title_box.add_child(_badge_unlocked)

	_tab_basic_btn = _make_tab_button("TabBasicButton", Vector2(386.0, 5.0), Vector2(192.0, 34.0))
	_tab_basic_btn.pressed.connect(func() -> void: set_page(Page.BASIC))
	_header_root.add_child(_tab_basic_btn)

	_tab_affinity_btn = _make_tab_button("TabAffinityButton", Vector2(586.0, 5.0), Vector2(192.0, 34.0))
	_tab_affinity_btn.pressed.connect(func() -> void: set_page(Page.AFFINITY))
	_header_root.add_child(_tab_affinity_btn)

	add_child(_make_divider(Vector2(16.0, 53.0), 778.0))


func _build_page_basic() -> void:
	_page_basic_root = Control.new()
	_page_basic_root.name = "PageBasic"
	_page_basic_root.position = Vector2(16.0, 58.0)
	_page_basic_root.custom_minimum_size = Vector2(778.0, 420.0)
	_page_basic_root.size = Vector2(778.0, 420.0)
	_page_basic_root.clip_contents = true
	add_child(_page_basic_root)

	# 1. 미감정명 행 (778 × 34)
	_unid_card = _make_subcard("UnidentifiedNameCard", Vector2(0.0, 0.0), Vector2(778.0, 34.0))
	_page_basic_root.add_child(_unid_card)

	var unid_chip: Panel = Panel.new()
	unid_chip.position = Vector2(10.0, 6.0)
	unid_chip.custom_minimum_size = Vector2(128.0, 22.0)
	unid_chip.size = Vector2(128.0, 22.0)
	unid_chip.clip_contents = true
	unid_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unid_chip.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(
			UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.85),
			UIPalette.BORDER_DEFAULT,
			1
		)
	)
	_unid_card.add_child(unid_chip)

	_unid_chip_lbl = _make_label(Vector2(4.0, 0.0), Vector2(120.0, 22.0), 11, UIPalette.TEXT_MUTED)
	_unid_chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unid_chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	unid_chip.add_child(_unid_chip_lbl)

	_unid_value_lbl = _make_label(Vector2(146.0, 5.0), Vector2(620.0, 24.0), 14, UIPalette.TEXT_PRIMARY)
	_unid_value_lbl.name = "UnidentifiedNameValue"
	_unid_value_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_unid_card.add_child(_unid_value_lbl)

	# 2. 장착 조건 블록 — 시안 B: 고정 높이 3행 (778 × 128)
	_cond_card = _make_subcard("ConditionsSubCard", Vector2(0.0, 40.0), Vector2(778.0, 128.0))
	_page_basic_root.add_child(_cond_card)

	_cond_header_lbl = _make_label(Vector2(12.0, 6.0), Vector2(530.0, 22.0), 13, UIPalette.ACCENT_GOLD)
	_cond_header_lbl.name = "ConditionsHeaderLabel"
	_cond_header_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cond_card.add_child(_cond_header_lbl)

	_cond_toggle_btn = Button.new()
	_cond_toggle_btn.name = "ConditionsToggleButton"
	_cond_toggle_btn.position = Vector2(560.0, 5.0)
	_cond_toggle_btn.custom_minimum_size = Vector2(206.0, 22.0)
	_cond_toggle_btn.size = Vector2(206.0, 22.0)
	_cond_toggle_btn.focus_mode = Control.FOCUS_NONE
	_cond_toggle_btn.clip_text = true
	_cond_toggle_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_cond_toggle_btn.add_theme_font_size_override("font_size", 11)
	_cond_toggle_btn.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
	_cond_toggle_btn.add_theme_color_override("font_hover_color", UIPalette.BG_DIM)
	_cond_toggle_btn.add_theme_stylebox_override(
		"normal",
		UIStyleKit.make_flat_accent_style(UIPalette.SURFACE_MAIN, UIPalette.ACCENT_GOLD, 1)
	)
	_cond_toggle_btn.add_theme_stylebox_override(
		"hover",
		UIStyleKit.make_flat_accent_style(UIPalette.ACCENT_GOLD, UIPalette.ACCENT_GOLD, 1)
	)
	_cond_toggle_btn.add_theme_stylebox_override(
		"pressed",
		UIStyleKit.make_flat_accent_style(UIPalette.ACCENT_GOLD, UIPalette.ACCENT_GOLD, 1)
	)
	_cond_toggle_btn.pressed.connect(func() -> void: toggle_conditions_expanded())
	_cond_card.add_child(_cond_toggle_btn)

	_cond_card.add_child(_make_divider(Vector2(12.0, 30.0), 754.0))

	# 1행: 직업 (전폭)
	_build_condition_row("classes", Vector2(12.0, 35.0), 56.0, 694.0)
	# 2행: 종족 (전폭)
	_build_condition_row("races", Vector2(12.0, 65.0), 56.0, 694.0)
	# 3행: 성별 (좌반) + 성향 (우반)
	_build_condition_row("genders", Vector2(12.0, 95.0), 56.0, 310.0)
	_build_condition_row("alignments", Vector2(394.0, 95.0), 56.0, 310.0)

	# 3A. 하단 기본 성능 2열 그리드 카드 (778 × 246)
	_stats_card = _make_subcard("BasePerformanceCard", Vector2(0.0, 174.0), Vector2(778.0, 246.0))
	_page_basic_root.add_child(_stats_card)

	_stats_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(754.0, 20.0), 13, UIPalette.ACCENT_GOLD)
	_stats_header_lbl.name = "BasePerfHeaderLabel"
	_stats_card.add_child(_stats_header_lbl)
	_stats_card.add_child(_make_divider(Vector2(12.0, 31.0), 754.0))

	# 중앙 세로 구분선
	var v_div: ColorRect = ColorRect.new()
	v_div.position = Vector2(388.0, 38.0)
	v_div.custom_minimum_size = Vector2(1.0, 156.0)
	v_div.size = Vector2(1.0, 156.0)
	v_div.color = UIPalette.BORDER_DEFAULT
	v_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_card.add_child(v_div)

	var left_keys: Array[String] = ["type", "accuracy", "damage", "ac", "status_recovery"]
	var right_keys: Array[String] = ["range", "attack_rate", "lowered_ac", "turn_recovery", "special"]
	for i: int in range(5):
		var ry: float = 38.0 + float(i) * 31.0
		_build_stat_cell(left_keys[i], 12.0, ry, 152.0, 208.0)
		_build_stat_cell(right_keys[i], 402.0, ry, 162.0, 202.0)

	# 하단 1줄 선택 스트립: 사용 효과 / 부여 스킬 (#8B7EC8)
	_extra_effect_strip = Panel.new()
	_extra_effect_strip.name = "ExtraEffectStrip"
	_extra_effect_strip.position = Vector2(12.0, 204.0)
	_extra_effect_strip.custom_minimum_size = Vector2(754.0, 30.0)
	_extra_effect_strip.size = Vector2(754.0, 30.0)
	_extra_effect_strip.clip_contents = true
	_extra_effect_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extra_effect_strip.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(
			UIPalette.with_alpha(UIPalette.STATUS_CURSE, 0.14),
			UIPalette.STATUS_CURSE,
			1
		)
	)
	_extra_effect_strip.visible = false
	_stats_card.add_child(_extra_effect_strip)

	_extra_effect_lbl = _make_label(Vector2(10.0, 4.0), Vector2(734.0, 22.0), 12, UIPalette.STATUS_CURSE)
	_extra_effect_lbl.name = "ExtraEffectLabel"
	_extra_effect_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_extra_effect_strip.add_child(_extra_effect_lbl)

	# 3B. SPEC-19: Tab 토글 전체 장착 조건 매트릭스 드로어 (778 × 246, 타이틀 바·스크롤바 완전 제거)
	_cond_matrix_card = _make_subcard("FullConditionsMatrixCard", Vector2(0.0, 174.0), Vector2(778.0, 246.0))
	_cond_matrix_card.visible = false
	_page_basic_root.add_child(_cond_matrix_card)

	_cond_matrix_vbox = VBoxContainer.new()
	_cond_matrix_vbox.name = "FullMatrixVBox"
	_cond_matrix_vbox.position = Vector2(12.0, 10.0)
	_cond_matrix_vbox.custom_minimum_size = Vector2(754.0, 226.0)
	_cond_matrix_vbox.size = Vector2(754.0, 226.0)
	_cond_matrix_vbox.clip_contents = true
	_cond_matrix_vbox.add_theme_constant_override("separation", 6)
	_cond_matrix_card.add_child(_cond_matrix_vbox)


func _build_condition_row(category: String, pos: Vector2, lbl_w: float, box_w: float) -> void:
	var row_lbl: Label = _make_label(pos, Vector2(lbl_w, 24.0), 12, UIPalette.TEXT_MUTED)
	row_lbl.name = "CondRowLabel_%s" % category
	row_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cond_card.add_child(row_lbl)
	_cond_row_labels[category] = row_lbl

	var box_clip: Control = Control.new()
	box_clip.name = "CondRowClip_%s" % category
	box_clip.position = Vector2(pos.x + lbl_w + 4.0, pos.y)
	box_clip.custom_minimum_size = Vector2(box_w, 24.0)
	box_clip.size = Vector2(box_w, 24.0)
	box_clip.clip_contents = true
	box_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cond_card.add_child(box_clip)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.name = "CondChips_%s" % category
	hbox.position = Vector2.ZERO
	hbox.custom_minimum_size = Vector2(box_w, 24.0)
	hbox.size = Vector2(box_w, 24.0)
	hbox.add_theme_constant_override("separation", 6)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_clip.add_child(hbox)
	_cond_row_containers[category] = hbox
	_cond_row_chips[category] = [] as Array[Control]
	_cond_overflow_badges[category] = null


func _build_stat_cell(stat_key: String, x_pos: float, y_pos: float, lbl_w: float, val_w: float) -> void:
	var n_lbl: Label = _make_label(Vector2(x_pos, y_pos), Vector2(lbl_w, 24.0), 13, UIPalette.TEXT_MUTED)
	n_lbl.name = "StatLabel_%s" % stat_key
	n_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stats_card.add_child(n_lbl)
	_stat_label_nodes[stat_key] = n_lbl

	var v_lbl: Label = _make_label(Vector2(x_pos + lbl_w + 4.0, y_pos), Vector2(val_w, 24.0), 13, UIPalette.TEXT_PRIMARY)
	v_lbl.name = "StatValue_%s" % stat_key
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stats_card.add_child(v_lbl)
	_stat_value_nodes[stat_key] = v_lbl


func _build_page_affinity() -> void:
	_page_affinity_root = Control.new()
	_page_affinity_root.name = "PageAffinity"
	_page_affinity_root.position = Vector2(16.0, 56.0)
	_page_affinity_root.custom_minimum_size = Vector2(778.0, 422.0)
	_page_affinity_root.size = Vector2(778.0, 422.0)
	_page_affinity_root.clip_contents = true
	_page_affinity_root.visible = false
	add_child(_page_affinity_root)

	_affinity_panel = CombatAffinityPanelUI.new()
	_affinity_panel.name = "CombatAffinityPanel"
	_affinity_panel.position = Vector2.ZERO
	_page_affinity_root.add_child(_affinity_panel)
	_affinity_panel.setup(CombatAffinityPanelUI.StatusDisplayMode.ITEM_SINGLE, asset_registry, style_kit)
	_affinity_panel.race_expanded_changed.connect(func(expanded: bool) -> void:
		race_expanded_changed.emit(expanded)
	)


## =========================================================
## 렌더링
## =========================================================

func _render_all() -> void:
	if not _layout_built:
		return
	_refresh_page_visibility_and_tabs()
	_render_header()
	_render_page_basic()
	_render_page_affinity()


func _refresh_page_visibility_and_tabs() -> void:
	if not _layout_built:
		return
	var is_basic: bool = (_current_page == Page.BASIC)
	_page_basic_root.visible = is_basic
	_page_affinity_root.visible = not is_basic

	_tab_basic_btn.text = _tr("UI_EQUIP_DETAIL_TAB_BASIC")
	_tab_affinity_btn.text = _tr("UI_EQUIP_DETAIL_TAB_AFFINITY")
	_style_tab_button(_tab_basic_btn, is_basic)
	_style_tab_button(_tab_affinity_btn, not is_basic)


func _refresh_lower_area_visibility() -> void:
	if not _layout_built:
		return
	var is_ident: bool = bool(_detail_model.get("is_identified", true))
	var show_matrix: bool = _conditions_expanded and is_ident
	_stats_card.visible = not show_matrix
	_cond_matrix_card.visible = show_matrix
	_cond_toggle_btn.visible = is_ident
	_cond_toggle_btn.text = _tr(
		"UI_EQUIP_DETAIL_COND_TOGGLE_CLOSE" if show_matrix else "UI_EQUIP_DETAIL_COND_TOGGLE_OPEN"
	)


func _render_header() -> void:
	var is_ident: bool = bool(_detail_model.get("is_identified", true))
	var is_cursed: bool = bool(_detail_model.get("is_cursed", false))
	var has_removed: bool = bool(_detail_model.get("has_removed_restrictions", false))
	var disp_key: String = String(_detail_model.get("display_name_key", ""))

	_item_name_lbl.text = _tr(disp_key)
	_badge_unid.visible = not is_ident
	_badge_unid_lbl.text = _tr("UI_EQUIP_BADGE_UNIDENTIFIED")
	_badge_cursed.visible = is_cursed and is_ident
	_badge_cursed_lbl.text = _tr("UI_EQUIP_BADGE_CURSED")
	_badge_unlocked.visible = has_removed and is_ident
	_badge_unlocked_lbl.text = _tr("UI_EQUIP_BADGE_UNLOCKED")


func _render_page_basic() -> void:
	var is_ident: bool = bool(_detail_model.get("is_identified", true))
	var p1: Dictionary = _detail_model.get("page1_basic", {}) as Dictionary
	var conds: Dictionary = p1.get("conditions", {}) as Dictionary
	var stats: Dictionary = p1.get("stats", {}) as Dictionary

	# 1. 미감정명 행
	_unid_chip_lbl.text = _tr("UI_EQUIP_DETAIL_UNID_NAME")
	_unid_value_lbl.text = _tr(String(_detail_model.get("unidentified_name_key", "")))

	# 2. 장착 조건 (시안 B 하이브리드 요약 칩 + 연금 인라인 해제)
	_cond_header_lbl.text = _tr("UI_EQUIP_DETAIL_SEC_CONDITIONS")
	(_cond_row_labels["classes"] as Label).text = _tr("UI_EQUIP_COND_CLASS")
	(_cond_row_labels["races"] as Label).text = _tr("UI_EQUIP_COND_RACE")
	(_cond_row_labels["genders"] as Label).text = _tr("UI_EQUIP_COND_GENDER")
	(_cond_row_labels["alignments"] as Label).text = _tr("UI_EQUIP_COND_ALIGNMENT")

	for cat: String in ["classes", "races", "genders", "alignments"]:
		var group: Dictionary = conds.get(cat, {}) as Dictionary
		_render_condition_chips(cat, group, is_ident)

	# 3A. 기본 성능 2열 그리드
	_render_base_stats(stats, is_ident)

	# 3B. 전체 장착 조건 매트릭스 드로어
	_render_full_conditions_matrix(conds, is_ident)
	_refresh_lower_area_visibility()


func _render_condition_chips(category: String, group: Dictionary, is_ident: bool) -> void:
	var hbox: HBoxContainer = _cond_row_containers[category] as HBoxContainer
	_clear_children(hbox)
	var chips_arr: Array[Control] = []
	_cond_row_chips[category] = chips_arr
	_cond_overflow_badges[category] = null

	if not is_ident:
		var q_chip: Panel = _create_badge_chip("?", UIPalette.TEXT_DISABLED, null)
		hbox.add_child(q_chip)
		chips_arr.append(q_chip)
		return

	var mode: String = String(group.get("mode", "all"))
	var total_cnt: int = int(group.get("total_count", 0))

	if mode == "unlocked_all":
		var u_chip: Panel = _create_badge_chip(_tr("UI_EQUIP_COND_UNLOCKED_ALL"), UIPalette.STATUS_TAG, null)
		u_chip.name = "UnlockedBadge_%s" % category
		hbox.add_child(u_chip)
		chips_arr.append(u_chip)
		return

	if mode == "all":
		var all_text: String = ""
		match category:
			"classes":
				all_text = _tr("UI_EQUIP_COND_ALL_CLASSES", {"count": total_cnt})
			"races":
				all_text = _tr("UI_EQUIP_COND_ALL_RACES", {"count": total_cnt})
			"genders":
				all_text = _tr("UI_EQUIP_COND_ALL_GENDERS")
			"alignments":
				all_text = _tr("UI_EQUIP_COND_ALL_ALIGNMENTS")
		var all_chip: Panel = _create_badge_chip(all_text, UIPalette.STATUS_SUCCESS, null)
		all_chip.name = "AllBadge_%s" % category
		hbox.add_child(all_chip)
		chips_arr.append(all_chip)
		return

	# 부분 가능: 하이브리드 요약 칩 (최대 MAX_INLINE_CHIPS개 + 초과 시 골드 배지)
	var inline_entries: Array = group.get("inline_entries", []) as Array
	for raw_e: Variant in inline_entries:
		if not (raw_e is Dictionary):
			continue
		var entry: Dictionary = raw_e as Dictionary
		var eid: String = String(entry.get("id", ""))
		var label_txt: String = _tr(String(entry.get("name_key", eid)))
		var icon_tex: Texture2D = (
			asset_registry.load_entity_icon(category, eid)
			if asset_registry != null
			else null
		)
		var chip: Panel = _create_badge_chip(label_txt, UIPalette.TEXT_PRIMARY, icon_tex)
		chip.name = "SubsetChip_%s_%s" % [category, eid]
		hbox.add_child(chip)
		chips_arr.append(chip)

	var overflow_cnt: int = int(group.get("overflow_count", 0))
	if overflow_cnt > 0:
		var over_txt: String = _tr("UI_EQUIP_COND_MORE_TAB", {"count": overflow_cnt})
		var over_chip: Panel = _create_badge_chip(over_txt, UIPalette.ACCENT_GOLD, null)
		over_chip.name = "OverflowBadge_%s" % category
		hbox.add_child(over_chip)
		_cond_overflow_badges[category] = over_chip


func _render_base_stats(stats: Dictionary, is_ident: bool) -> void:
	_stats_header_lbl.text = _tr("UI_EQUIP_DETAIL_SEC_STATS")

	(_stat_label_nodes["type"] as Label).text = _tr("UI_EQUIP_STAT_TYPE")
	(_stat_label_nodes["range"] as Label).text = _tr("UI_EQUIP_STAT_RANGE")
	(_stat_label_nodes["accuracy"] as Label).text = _tr("UI_EQUIP_STAT_HIT_ACC")
	(_stat_label_nodes["attack_rate"] as Label).text = _tr("UI_EQUIP_STAT_ATK_RATE")
	(_stat_label_nodes["damage"] as Label).text = _tr("UI_EQUIP_STAT_DAMAGE")
	(_stat_label_nodes["lowered_ac"] as Label).text = _tr("UI_EQUIP_STAT_LOWERED_AC")
	(_stat_label_nodes["ac"] as Label).text = _tr("UI_EQUIP_STAT_AC_ADJ")
	(_stat_label_nodes["turn_recovery"] as Label).text = _tr("UI_EQUIP_STAT_TURN_REC")
	(_stat_label_nodes["status_recovery"] as Label).text = _tr("UI_EQUIP_STAT_STATUS_REC")
	(_stat_label_nodes["special"] as Label).text = _tr("UI_EQUIP_STAT_SPECIAL")

	var type_val: Label = _stat_value_nodes["type"] as Label
	var type_unlocked: bool = bool(stats.get("type_unlocked", false)) and is_ident
	type_val.text = _tr(String(stats.get("type_key", "UI_EQUIP_COMPARE_NONE")))
	type_val.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_TAG if type_unlocked else UIPalette.TEXT_PRIMARY
	)

	if not is_ident:
		for sk: String in ["range", "accuracy", "attack_rate", "damage", "lowered_ac", "ac", "turn_recovery", "status_recovery", "special"]:
			var vl: Label = _stat_value_nodes[sk] as Label
			vl.text = "?"
			vl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
		_extra_effect_strip.visible = false
		return

	# 사거리 (range 해제 시 L (해제) 청록색 직접 갱신)
	var range_val: Label = _stat_value_nodes["range"] as Label
	var range_unlocked: bool = bool(stats.get("range_unlocked", false))
	var range_text: String = String(stats.get("range_text", "-"))
	if range_unlocked:
		range_val.text = _tr("UI_EQUIP_RANGE_UNLOCKED")
		range_val.add_theme_color_override("font_color", UIPalette.STATUS_TAG)
	else:
		range_val.text = range_text
		range_val.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_DISABLED if range_text == "-" else UIPalette.TEXT_PRIMARY
		)

	# 명중 보정
	var acc: int = int(stats.get("accuracy", 0))
	var acc_val: Label = _stat_value_nodes["accuracy"] as Label
	acc_val.text = ItemDetailViewModel.format_signed_int(acc) if acc != 0 else "0"
	acc_val.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_DANGER if acc < 0 else (UIPalette.TEXT_PRIMARY if acc > 0 else UIPalette.TEXT_DISABLED)
	)

	# 공격 횟수
	var rate: int = int(stats.get("attack_rate", 0))
	var rate_val: Label = _stat_value_nodes["attack_rate"] as Label
	rate_val.text = str(rate) if rate > 0 else "-"
	rate_val.add_theme_color_override(
		"font_color",
		UIPalette.TEXT_PRIMARY if rate > 0 else UIPalette.TEXT_DISABLED
	)

	# 공격력
	var dmin: int = int(stats.get("damage_min", 0))
	var dmax: int = int(stats.get("damage_max", 0))
	var dmg_val: Label = _stat_value_nodes["damage"] as Label
	dmg_val.text = ItemDetailViewModel.format_damage_range(dmin, dmax)
	dmg_val.add_theme_color_override(
		"font_color",
		UIPalette.TEXT_PRIMARY if (dmin > 0 or dmax > 0) else UIPalette.TEXT_DISABLED
	)

	# AC 저하 무효 (ON #3AA99F / OFF #575653)
	var lowered_ac: bool = bool(stats.get("lowered_ac_ability", false))
	var low_val: Label = _stat_value_nodes["lowered_ac"] as Label
	low_val.text = _tr("UI_EQUIP_STAT_ON" if lowered_ac else "UI_EQUIP_STAT_OFF")
	low_val.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_TAG if lowered_ac else UIPalette.TEXT_DISABLED
	)

	# AC 보정 (음수가 방어력 향상)
	var ac_adj: int = int(stats.get("ac", 0))
	var ac_val: Label = _stat_value_nodes["ac"] as Label
	ac_val.text = ItemDetailViewModel.format_signed_int(ac_adj) if ac_adj != 0 else "0"
	ac_val.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_SUCCESS if ac_adj < 0 else (UIPalette.STATUS_DANGER if ac_adj > 0 else UIPalette.TEXT_DISABLED)
	)

	# 턴당 HP 회복
	var turn_rec: int = int(stats.get("turn_recovery", 0))
	var rec_val: Label = _stat_value_nodes["turn_recovery"] as Label
	rec_val.text = ItemDetailViewModel.format_signed_int(turn_rec) if turn_rec > 0 else str(turn_rec)
	rec_val.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_SUCCESS if turn_rec > 0 else (UIPalette.STATUS_DANGER if turn_rec < 0 else UIPalette.TEXT_DISABLED)
	)

	# 상태 회복률
	var st_rec: float = float(stats.get("status_recovery_rate", 0.0))
	var st_rec_val: Label = _stat_value_nodes["status_recovery"] as Label
	st_rec_val.text = "%.1f%%" % st_rec
	st_rec_val.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_SUCCESS if st_rec > 0.0 else (UIPalette.STATUS_DANGER if st_rec < 0.0 else UIPalette.TEXT_DISABLED)
	)

	# 특수 속성 (양손 / 저주 배지 요약)
	var sp_tags: PackedStringArray = PackedStringArray()
	if bool(stats.get("is_two_handed", false)):
		sp_tags.append(_tr("UI_EQUIP_STAT_2H_TAG"))
	if bool(_detail_model.get("is_cursed", false)):
		sp_tags.append(_tr("UI_EQUIP_BADGE_CURSED"))
	var sp_val: Label = _stat_value_nodes["special"] as Label
	if sp_tags.is_empty():
		sp_val.text = "-"
		sp_val.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
	else:
		sp_val.text = " ".join(sp_tags)
		sp_val.add_theme_color_override(
			"font_color",
			UIPalette.STATUS_DANGER if bool(_detail_model.get("is_cursed", false)) else UIPalette.ACCENT_GOLD
		)

	# 선택 1줄 보조 스트립: use_spell_id / granted_skill_ids (#8B7EC8)
	var extra_parts: PackedStringArray = PackedStringArray()
	var use_sp_id: String = String(stats.get("use_spell_id", ""))
	if not use_sp_id.is_empty():
		var sp_name: String = _tr(String(stats.get("use_spell_name_key", use_sp_id)))
		extra_parts.append(_tr("UI_EQUIP_DETAIL_USE_SPELL", {"spell": sp_name}))

	var sk_keys: Array = stats.get("granted_skill_name_keys", []) as Array
	if not sk_keys.is_empty():
		var sk_names: PackedStringArray = PackedStringArray()
		for k_raw: Variant in sk_keys:
			sk_names.append(_tr(String(k_raw)))
		extra_parts.append(_tr("UI_EQUIP_DETAIL_GRANT_SKILL", {"skills": ", ".join(sk_names)}))

	if extra_parts.is_empty():
		_extra_effect_strip.visible = false
	else:
		_extra_effect_lbl.text = "%s  |  %s" % [
			_tr("UI_EQUIP_DETAIL_EXTRA_EFFECT"),
			"  ·  ".join(extra_parts),
		]
		_extra_effect_strip.visible = true


func _render_full_conditions_matrix(conds: Dictionary, is_ident: bool) -> void:
	_clear_children(_cond_matrix_vbox)
	if not is_ident:
		return

	# 1~2블록: 직업 · 종족 (전폭)
	for pair: Array in [
		["classes", "UI_EQUIP_COND_CLASS"],
		["races", "UI_EQUIP_COND_RACE"],
	]:
		_append_matrix_category_block(_cond_matrix_vbox, String(pair[0]), String(pair[1]), conds, 750.0)

	# 3블록: 성별 | 성향 (1행 좌우 2분할)
	var split_row: HBoxContainer = HBoxContainer.new()
	split_row.name = "MatrixGenderAlignmentRow"
	split_row.custom_minimum_size = Vector2(754.0, 0.0)
	split_row.add_theme_constant_override("separation", 14)
	split_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cond_matrix_vbox.add_child(split_row)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.name = "MatrixGenderCol"
	left_col.custom_minimum_size = Vector2(370.0, 0.0)
	left_col.add_theme_constant_override("separation", 4)
	split_row.add_child(left_col)
	_append_matrix_category_block(left_col, "genders", "UI_EQUIP_COND_GENDER", conds, 368.0)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.name = "MatrixAlignmentCol"
	right_col.custom_minimum_size = Vector2(370.0, 0.0)
	right_col.add_theme_constant_override("separation", 4)
	split_row.add_child(right_col)
	_append_matrix_category_block(right_col, "alignments", "UI_EQUIP_COND_ALIGNMENT", conds, 368.0)


func _append_matrix_category_block(
	parent_vbox: VBoxContainer,
	cat: String,
	title_key: String,
	conds: Dictionary,
	block_width: float
) -> void:
	var group: Dictionary = conds.get(cat, {}) as Dictionary
	var all_entries: Array = group.get("all_entries", []) as Array

	var sec_lbl: Label = Label.new()
	sec_lbl.text = _tr(title_key)
	sec_lbl.custom_minimum_size = Vector2(block_width, 18.0)
	sec_lbl.clip_text = true
	sec_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sec_lbl.add_theme_font_size_override("font_size", 12)
	sec_lbl.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
	parent_vbox.add_child(sec_lbl)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = "MatrixFlow_%s" % cat
	flow.custom_minimum_size = Vector2(block_width, 0.0)
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 4)
	parent_vbox.add_child(flow)

	for raw_e: Variant in all_entries:
		if not (raw_e is Dictionary):
			continue
		var entry: Dictionary = raw_e as Dictionary
		var eid: String = String(entry.get("id", ""))
		var is_ok: bool = bool(entry.get("allowed", false))
		var is_unlk: bool = bool(entry.get("unlocked", false))
		var col: Color = (
			UIPalette.STATUS_TAG if is_unlk
			else (UIPalette.TEXT_PRIMARY if is_ok else UIPalette.TEXT_DISABLED)
		)
		var icon_tex: Texture2D = (
			asset_registry.load_entity_icon(cat, eid)
			if asset_registry != null
			else null
		)
		var chip: Panel = _create_badge_chip(_tr(String(entry.get("name_key", eid))), col, icon_tex)
		flow.add_child(chip)


func _render_page_affinity() -> void:
	if _affinity_panel == null:
		return
	var is_ident: bool = bool(_detail_model.get("is_identified", true))
	var aff_data: Dictionary = _detail_model.get("page2_affinity", {}) as Dictionary
	_affinity_panel.set_affinity_data(aff_data)
	_affinity_panel.set_masked(not is_ident)


## =========================================================
## 내부 UI 팩토리 및 유틸리티
## =========================================================

func _create_badge_chip(text_val: String, color: Color, icon_tex: Texture2D) -> Panel:
	var has_icon: bool = icon_tex != null
	var est_w: float = clampf(float(text_val.length()) * 9.5 + (28.0 if has_icon else 16.0), 44.0, 168.0)

	var p: Panel = Panel.new()
	p.custom_minimum_size = Vector2(est_w, 22.0)
	p.size = Vector2(est_w, 22.0)
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(color, 0.14), color, 1)
	)

	var x_off: float = 6.0
	if has_icon:
		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.name = "ChipIcon"
		icon_rect.position = Vector2(5.0, 4.0)
		icon_rect.custom_minimum_size = Vector2(14.0, 14.0)
		icon_rect.size = Vector2(14.0, 14.0)
		icon_rect.texture = icon_tex
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(icon_rect)
		x_off = 22.0

	var lbl: Label = _make_label(Vector2(x_off, 1.0), Vector2(est_w - x_off - 4.0, 20.0), 11, color)
	lbl.name = "ChipLabel"
	lbl.text = text_val
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if has_icon else HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(lbl)
	return p


func _make_header_badge(node_name: String, color: Color, width_px: float) -> Dictionary:
	var p: Panel = Panel.new()
	p.name = node_name
	p.custom_minimum_size = Vector2(width_px, 22.0)
	p.size = Vector2(width_px, 22.0)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.visible = false
	p.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(color, 0.18), color, 1)
	)

	var lbl: Label = _make_label(Vector2(3.0, 0.0), Vector2(width_px - 6.0, 22.0), 11, color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(lbl)
	return {"panel": p, "label": lbl}


func _style_tab_button(btn: Button, active: bool) -> void:
	var bg_col: Color = UIPalette.ACCENT_GOLD if active else UIPalette.SURFACE_SUB
	var border_col: Color = UIPalette.ACCENT_GOLD if active else UIPalette.BORDER_DEFAULT
	var font_col: Color = UIPalette.BG_DIM if active else UIPalette.TEXT_MUTED
	var sb: StyleBoxFlat = UIStyleKit.make_flat_accent_style(bg_col, border_col, 1)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_focus_color", font_col)


func _on_locale_changed(_new_locale: String) -> void:
	if not _detail_model.is_empty():
		_render_all()


func _get_loc_mgr() -> Node:
	return get_node_or_null("/root/LocalizationManager") if is_inside_tree() else null


func _tr(key: String, params: Dictionary = {}) -> String:
	if key.is_empty():
		return ""
	var loc: Node = _get_loc_mgr()
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", key, params))
	var txt: String = TranslationServer.translate(key)
	txt = txt.replace("\\n", "\n")
	if not params.is_empty():
		txt = txt.format(params)
	return txt


func _make_subcard(node_name: String, pos: Vector2, sz: Vector2) -> Panel:
	var p: Panel = Panel.new()
	p.name = node_name
	p.position = pos
	p.custom_minimum_size = sz
	p.size = sz
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override(
		"panel",
		UIStyleKit.get_panel_style("panel_box_sub", "", asset_registry, style_kit)
	)
	return p


func _make_tab_button(node_name: String, pos: Vector2, sz: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.name = node_name
	btn.position = pos
	btn.custom_minimum_size = sz
	btn.size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_theme_font_size_override("font_size", 12)
	return btn


func _make_label(pos: Vector2, sz: Vector2, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.position = pos
	lbl.custom_minimum_size = sz
	lbl.size = sz
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _make_divider(pos: Vector2, width: float) -> ColorRect:
	var div: ColorRect = ColorRect.new()
	div.position = pos
	div.custom_minimum_size = Vector2(width, 1.0)
	div.size = Vector2(width, 1.0)
	div.color = UIPalette.BORDER_STRONG
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div


func _clear_children(container: Node) -> void:
	if container == null:
		return
	var children: Array[Node] = container.get_children()
	for c: Node in children:
		container.remove_child(c)
		c.queue_free()


func _collect_visible_texts(node: Node, out_parts: PackedStringArray) -> void:
	if node == null:
		return
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Label:
		var t: String = (node as Label).text.strip_edges()
		if not t.is_empty():
			out_parts.append(t)
	elif node is Button:
		var bt: String = (node as Button).text.strip_edges()
		if not bt.is_empty():
			out_parts.append(bt)
	for child: Node in node.get_children():
		_collect_visible_texts(child, out_parts)
