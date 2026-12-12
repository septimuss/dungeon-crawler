class_name StatusPanelUI
extends Panel

## SPEC-17: 마을(TownUI)과 캠프(CampUI)가 100% 공유하는 2-페이지 캐릭터 STATUS 패널 (Proposal B).
## - 고정 기하: position = (242, 66), size = (810, 490), clip_contents = true
## - 외곽 프레임: UIStyleKit("panel_box", TILE 엣지, alpha 0.91 반투명 — 후면 StandingPortraitUI 투과)
## - 내부 서브카드: UIStyleKit("panel_box_sub") + Flexoki Dark UIPalette 15종 토큰 100% 준수
## - Page 1: 기본 프로필(비약어 종족/직업/성향/성별, 처치/사망·AGE·GP 제외) + 6축 20-Pip + 계열별 1~7티어 스펠 스톡 + 보유 스킬 + 자연 회복 스트립
## - Page 2: 5대 속성 공방 대칭 + 학파 스펠 내성 + 9대 상태이상 공방 대칭 + 16종족 공격 배율(요약 기본 / Tab 8×2 수평 그리드)

enum Page {
	CORE = 0,
	MATRIX = 1,
}

signal page_changed(new_page: int)
signal race_expanded_changed(expanded: bool)

const PANEL_POS: Vector2 = Vector2(242.0, 66.0)
const PANEL_SIZE: Vector2 = Vector2(810.0, 490.0)
const PANEL_BG_ALPHA: float = 0.91
const MAX_PIPS: int = 20
const PIP_TEX_SIZE: Vector2 = Vector2(13.0, 13.0)
const PIP_FALLBACK_SIZE: Vector2 = Vector2(9.0, 9.0)
const HP_LOW_RATIO: float = 0.30

var asset_registry: AssetRegistry = null
var style_kit: UIStyleKit = null

var _current_page: int = Page.CORE
var _race_expanded: bool = false
var _snapshot: Dictionary = {}
var _layout_built: bool = false

# 상단 탭 바
var _tab_bar_root: Control
var _tab_core_btn: Button
var _tab_matrix_btn: Button
var _tab_hint_lbl: Label

# Page 1: 기본 프로필 · 6축 · 스펠 스톡 · 스킬
var _page_core_root: Control
var _identity_card: Panel
var _name_lbl: Label
var _level_lbl: Label
var _cond_badge_panel: Panel
var _cond_badge_lbl: Label
var _identity_line_lbl: Label
var _hp_lbl: Label
var _ac_lbl: Label
var _exp_lbl: Label

var _stats_card: Panel
var _stats_header_lbl: Label
var _stat_rows: Dictionary = {} # stat_id -> {name_lbl, val_lbl, pips: Array[Dictionary]}

var _spell_stocks_card: Panel
var _spell_stocks_header_lbl: Label
var _spell_stocks_scroll: ScrollContainer
var _spell_stocks_vbox: VBoxContainer
var _spell_stock_row_refs: Array[Dictionary] = []

var _skills_card: Panel
var _skills_header_lbl: Label
var _skills_scroll: ScrollContainer
var _skills_vbox: VBoxContainer
var _skills_empty_lbl: Label

var _recovery_strip: Panel
var _recovery_status_lbl: Label
var _recovery_hp_lbl: Label

# Page 2: 공방 대칭표 · 종족 특효
var _page_matrix_root: Control
var _elem_card: Panel
var _elem_header_lbl: Label
var _elem_col_name_lbl: Label
var _elem_col_atk_lbl: Label
var _elem_col_def_lbl: Label
var _elem_rows: Array[Dictionary] = []
var _spell_res_header_lbl: Label
var _spell_res_grid: GridContainer
var _spell_res_cell_refs: Array[Dictionary] = []

var _status_card: Panel
var _status_header_lbl: Label
var _status_col_name_lbl: Label
var _status_col_inflict_lbl: Label
var _status_col_resist_lbl: Label
var _status_rows: Array[Dictionary] = []

var _race_card: Panel
var _race_header_lbl: Label
var _race_toggle_btn: Button
var _race_summary_root: Control
var _race_summary_flow: HFlowContainer
var _race_summary_empty_lbl: Label
var _race_summary_pills: Array[Control] = []
var _race_grid_root: Control
var _race_grid: GridContainer
var _race_grid_cells: Array[Dictionary] = []


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_layout()
	_apply_panel_styles()
	var loc: Node = _get_loc_mgr()
	if loc != null and loc.has_signal("locale_changed") and not loc.is_connected("locale_changed", _on_locale_changed):
		loc.connect("locale_changed", _on_locale_changed)
	if _snapshot.is_empty():
		_snapshot = StatusViewModel.build(null)
	_render_all()


func setup(asset_registry_ref: AssetRegistry = null, style_kit_ref: UIStyleKit = null) -> void:
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_ensure_layout()
	_apply_panel_styles()
	if not _snapshot.is_empty():
		_render_all()


func set_style_kit(style_kit_ref: UIStyleKit) -> void:
	style_kit = style_kit_ref
	_ensure_layout()
	_apply_panel_styles()
	if not _snapshot.is_empty():
		_render_all()


## CharacterData로부터 StatusViewModel 스냅샷을 생성해 즉시 렌더링한다.
func set_character(
	character: CharacterData,
	data_db: DataDB = null,
	equipment_system: EquipmentSystem = null,
	skill_engine: SkillModifierEngine = null,
	spell_system: SpellSystem = null
) -> void:
	_ensure_layout()
	_snapshot = StatusViewModel.build(character, data_db, equipment_system, skill_engine, spell_system)
	_render_all()


## 사전 계산된 StatusViewModel 스냅샷을 직접 바인딩한다 (단위 테스트 / 외부 연동용).
func set_snapshot(snapshot: Dictionary) -> void:
	_ensure_layout()
	_snapshot = snapshot.duplicate(true)
	_render_all()


func get_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


func get_current_page() -> int:
	return _current_page


func set_page(page_idx: int) -> void:
	var target: int = Page.MATRIX if posmod(page_idx, 2) == 1 else Page.CORE
	var changed: bool = (_current_page != target)
	_current_page = target
	_ensure_layout()
	if _skills_scroll != null:
		_skills_scroll.scroll_vertical = 0
	if _spell_stocks_scroll != null:
		_spell_stocks_scroll.scroll_vertical = 0
	_refresh_page_visibility_and_tabs()
	if changed:
		page_changed.emit(_current_page)


func toggle_page() -> int:
	set_page(Page.MATRIX if _current_page == Page.CORE else Page.CORE)
	return _current_page


func is_race_expanded() -> bool:
	return _race_expanded


func set_race_expanded(expanded: bool) -> void:
	var changed: bool = (_race_expanded != expanded)
	_race_expanded = expanded
	_ensure_layout()
	_render_race_section()
	if changed:
		race_expanded_changed.emit(_race_expanded)


func toggle_race_expanded() -> bool:
	set_race_expanded(not _race_expanded)
	return _race_expanded


func reset_view_state() -> void:
	_current_page = Page.CORE
	_race_expanded = false
	_ensure_layout()
	if _skills_scroll != null:
		_skills_scroll.scroll_vertical = 0
	if _spell_stocks_scroll != null:
		_spell_stocks_scroll.scroll_vertical = 0
	_refresh_page_visibility_and_tabs()
	_render_race_section()


## 패널 내부 단축키 처리 (Q/E: 페이지 전환, Page 2 전용 Tab: 16종족 요약↔8×2 토글).
func handle_key_code(code: int) -> bool:
	match code:
		KEY_Q, KEY_E:
			toggle_page()
			return true
		KEY_TAB:
			if _current_page == Page.MATRIX:
				toggle_race_expanded()
				return true
			return false
	return false


## 현재 활성 페이지의 모든 가시 텍스트를 결합해 반환한다 (헤드리스 테스트 검증용).
func get_visible_text() -> String:
	_ensure_layout()
	var parts: PackedStringArray = PackedStringArray()
	_collect_visible_texts(_tab_bar_root, parts)
	if _current_page == Page.CORE:
		_collect_visible_texts(_page_core_root, parts)
	else:
		_collect_visible_texts(_page_matrix_root, parts)
	return "\n".join(parts)


func get_all_pages_text() -> String:
	_ensure_layout()
	var parts: PackedStringArray = PackedStringArray()
	_collect_all_label_texts(self, parts)
	return "\n".join(parts)


func get_page_node(page_idx: int) -> Control:
	_ensure_layout()
	return _page_matrix_root if page_idx == Page.MATRIX else _page_core_root


func get_tab_button(page_idx: int) -> Button:
	_ensure_layout()
	return _tab_matrix_btn if page_idx == Page.MATRIX else _tab_core_btn


func get_stat_pip_nodes(stat_id: String) -> Array:
	_ensure_layout()
	if _stat_rows.has(stat_id):
		return (_stat_rows[stat_id] as Dictionary).get("pips", []) as Array
	return []


func get_spell_stock_rows() -> Array[Dictionary]:
	return _spell_stock_row_refs


func get_element_rows() -> Array[Dictionary]:
	return _elem_rows


func get_spell_resist_cells() -> Array[Dictionary]:
	return _spell_res_cell_refs


func get_status_rows() -> Array[Dictionary]:
	return _status_rows


func get_race_summary_pills() -> Array[Control]:
	return _race_summary_pills


func get_race_grid_cells() -> Array[Dictionary]:
	return _race_grid_cells


func get_race_grid_container() -> GridContainer:
	return _race_grid


func get_race_toggle_button() -> Button:
	return _race_toggle_btn


func get_subcard_sizes() -> Dictionary:
	_ensure_layout()
	return {
		"root": size,
		"identity": _identity_card.size,
		"stats": _stats_card.size,
		"spell_stocks": _spell_stocks_card.size,
		"skills": _skills_card.size,
		"recovery": _recovery_strip.size,
		"elements": _elem_card.size,
		"statuses": _status_card.size,
		"races": _race_card.size,
	}


## =========================================================
## 레이아웃 구축 (810 × 490 고정)
## =========================================================

func _ensure_layout() -> void:
	if _layout_built:
		return
	_layout_built = true
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true
	_build_tab_bar()
	_build_page_core()
	_build_page_matrix()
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

	var sub_panels: Array[Panel] = [
		_identity_card,
		_stats_card,
		_spell_stocks_card,
		_skills_card,
		_recovery_strip,
		_elem_card,
		_status_card,
		_race_card,
	]
	for sp: Panel in sub_panels:
		if sp != null:
			sp.add_theme_stylebox_override(
				"panel",
				UIStyleKit.get_panel_style("panel_box_sub", "", asset_registry, style_kit)
			)


func _build_tab_bar() -> void:
	_tab_bar_root = Control.new()
	_tab_bar_root.name = "TopTabBar"
	_tab_bar_root.position = Vector2(16.0, 12.0)
	_tab_bar_root.custom_minimum_size = Vector2(778.0, 36.0)
	_tab_bar_root.size = Vector2(778.0, 36.0)
	_tab_bar_root.clip_contents = true
	add_child(_tab_bar_root)

	_tab_core_btn = _make_tab_button("TabCoreButton", Vector2(0.0, 1.0), Vector2(326.0, 34.0))
	_tab_core_btn.pressed.connect(func() -> void: set_page(Page.CORE))
	_tab_bar_root.add_child(_tab_core_btn)

	_tab_matrix_btn = _make_tab_button("TabMatrixButton", Vector2(334.0, 1.0), Vector2(276.0, 34.0))
	_tab_matrix_btn.pressed.connect(func() -> void: set_page(Page.MATRIX))
	_tab_bar_root.add_child(_tab_matrix_btn)

	_tab_hint_lbl = _make_label(Vector2(616.0, 1.0), Vector2(162.0, 34.0), 12, UIPalette.TEXT_MUTED)
	_tab_hint_lbl.name = "TabHintLabel"
	_tab_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tab_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tab_bar_root.add_child(_tab_hint_lbl)

	var top_div: ColorRect = _make_divider(Vector2(16.0, 50.0), 778.0)
	add_child(top_div)


func _build_page_core() -> void:
	_page_core_root = Control.new()
	_page_core_root.name = "PageCore"
	_page_core_root.position = Vector2(16.0, 56.0)
	_page_core_root.custom_minimum_size = Vector2(778.0, 422.0)
	_page_core_root.size = Vector2(778.0, 422.0)
	_page_core_root.clip_contents = true
	add_child(_page_core_root)

	# 1. 상단 Identity Header (778 × 66)
	_identity_card = _make_subcard("IdentityHeaderCard", Vector2(0.0, 0.0), Vector2(778.0, 66.0))
	_page_core_root.add_child(_identity_card)

	_name_lbl = _make_label(Vector2(12.0, 6.0), Vector2(220.0, 26.0), 18, UIPalette.TEXT_PRIMARY)
	_name_lbl.name = "NameLabel"
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_name_lbl)

	_level_lbl = _make_label(Vector2(236.0, 6.0), Vector2(78.0, 26.0), 16, UIPalette.ACCENT_GOLD)
	_level_lbl.name = "LevelLabel"
	_level_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_level_lbl)

	_cond_badge_panel = Panel.new()
	_cond_badge_panel.name = "ConditionBadge"
	_cond_badge_panel.position = Vector2(320.0, 8.0)
	_cond_badge_panel.custom_minimum_size = Vector2(136.0, 22.0)
	_cond_badge_panel.size = Vector2(136.0, 22.0)
	_cond_badge_panel.clip_contents = true
	_cond_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_identity_card.add_child(_cond_badge_panel)

	_cond_badge_lbl = _make_label(Vector2(4.0, 0.0), Vector2(128.0, 22.0), 12, UIPalette.STATUS_SUCCESS)
	_cond_badge_lbl.name = "ConditionBadgeLabel"
	_cond_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cond_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cond_badge_panel.add_child(_cond_badge_lbl)

	_identity_line_lbl = _make_label(Vector2(12.0, 36.0), Vector2(468.0, 22.0), 13, UIPalette.TEXT_MUTED)
	_identity_line_lbl.name = "IdentityLineLabel"
	_identity_line_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_identity_line_lbl)

	_hp_lbl = _make_label(Vector2(486.0, 8.0), Vector2(280.0, 24.0), 16, UIPalette.STATUS_SUCCESS)
	_hp_lbl.name = "HpKpiLabel"
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_hp_lbl)

	_ac_lbl = _make_label(Vector2(486.0, 36.0), Vector2(100.0, 22.0), 14, UIPalette.ACCENT_GOLD)
	_ac_lbl.name = "AcKpiLabel"
	_ac_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ac_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_ac_lbl)

	_exp_lbl = _make_label(Vector2(594.0, 36.0), Vector2(172.0, 22.0), 14, UIPalette.TEXT_PRIMARY)
	_exp_lbl.name = "ExpKpiLabel"
	_exp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_exp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_exp_lbl)

	# 2. 좌측 상단: 6축 기본 능력치 + 20 다이아몬드 Pip (429 × 214)
	_stats_card = _make_subcard("StatsSubCard", Vector2(0.0, 74.0), Vector2(429.0, 214.0))
	_page_core_root.add_child(_stats_card)

	_stats_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(405.0, 22.0), 13, UIPalette.ACCENT_GOLD)
	_stats_header_lbl.name = "StatsHeaderLabel"
	_stats_card.add_child(_stats_header_lbl)
	_stats_card.add_child(_make_divider(Vector2(12.0, 32.0), 405.0))

	_stat_rows.clear()
	for i: int in range(StatusViewModel.STAT_SPECS.size()):
		var spec: Dictionary = StatusViewModel.STAT_SPECS[i]
		var sid: String = String(spec["id"])
		var row_y: float = 38.0 + float(i) * 28.0

		var s_name_lbl: Label = _make_label(Vector2(12.0, row_y), Vector2(40.0, 24.0), 13, UIPalette.TEXT_PRIMARY)
		s_name_lbl.name = "StatName_%s" % sid.to_upper()
		s_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_stats_card.add_child(s_name_lbl)

		var s_val_lbl: Label = _make_label(Vector2(52.0, row_y), Vector2(58.0, 24.0), 13, UIPalette.TEXT_PRIMARY)
		s_val_lbl.name = "StatVal_%s" % sid.to_upper()
		s_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		s_val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_stats_card.add_child(s_val_lbl)

		var pip_slots: Array[Dictionary] = []
		for p: int in range(MAX_PIPS):
			var slot_root: Control = Control.new()
			slot_root.name = "StatPip_%s_%d" % [sid.to_upper(), p]
			slot_root.position = Vector2(118.0 + float(p) * 15.0, row_y + 5.0)
			slot_root.custom_minimum_size = Vector2(14.0, 14.0)
			slot_root.size = Vector2(14.0, 14.0)
			slot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_stats_card.add_child(slot_root)

			var tex_rect: TextureRect = TextureRect.new()
			tex_rect.name = "PipSprite"
			tex_rect.position = Vector2(0.5, 0.5)
			tex_rect.custom_minimum_size = PIP_TEX_SIZE
			tex_rect.size = PIP_TEX_SIZE
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tex_rect.visible = false
			slot_root.add_child(tex_rect)

			var fb_rect: ColorRect = ColorRect.new()
			fb_rect.name = "PipFallback"
			fb_rect.position = Vector2(2.5, 2.5)
			fb_rect.custom_minimum_size = PIP_FALLBACK_SIZE
			fb_rect.size = PIP_FALLBACK_SIZE
			fb_rect.color = UIPalette.BORDER_DEFAULT
			fb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_root.add_child(fb_rect)

			pip_slots.append({
				"root": slot_root,
				"tex_rect": tex_rect,
				"fallback_rect": fb_rect,
				"state": "empty",
			})

		_stat_rows[sid] = {
			"name_lbl": s_name_lbl,
			"val_lbl": s_val_lbl,
			"pips": pip_slots,
		}

	# 3. 좌측 하단: 계열별 1~7티어 스펠 스톡 (429 × 126)
	_spell_stocks_card = _make_subcard("SpellStocksSubCard", Vector2(0.0, 296.0), Vector2(429.0, 126.0))
	_page_core_root.add_child(_spell_stocks_card)

	_spell_stocks_header_lbl = _make_label(Vector2(12.0, 7.0), Vector2(405.0, 20.0), 13, UIPalette.STATUS_INFO)
	_spell_stocks_header_lbl.name = "SpellStocksHeaderLabel"
	_spell_stocks_card.add_child(_spell_stocks_header_lbl)
	_spell_stocks_card.add_child(_make_divider(Vector2(12.0, 29.0), 405.0))

	_spell_stocks_scroll = ScrollContainer.new()
	_spell_stocks_scroll.name = "SpellStocksScroll"
	_spell_stocks_scroll.position = Vector2(12.0, 34.0)
	_spell_stocks_scroll.custom_minimum_size = Vector2(405.0, 86.0)
	_spell_stocks_scroll.size = Vector2(405.0, 86.0)
	_spell_stocks_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_spell_stocks_card.add_child(_spell_stocks_scroll)

	_spell_stocks_vbox = VBoxContainer.new()
	_spell_stocks_vbox.name = "SpellStocksVBox"
	_spell_stocks_vbox.custom_minimum_size = Vector2(400.0, 0.0)
	_spell_stocks_vbox.add_theme_constant_override("separation", 2)
	_spell_stocks_scroll.add_child(_spell_stocks_vbox)

	# 4. 우측 상단: 보유 스킬 목록 (337 × 302)
	_skills_card = _make_subcard("SkillsSubCard", Vector2(441.0, 74.0), Vector2(337.0, 302.0))
	_page_core_root.add_child(_skills_card)

	_skills_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(313.0, 22.0), 13, UIPalette.ACCENT_GOLD)
	_skills_header_lbl.name = "SkillsHeaderLabel"
	_skills_card.add_child(_skills_header_lbl)
	_skills_card.add_child(_make_divider(Vector2(12.0, 32.0), 313.0))

	_skills_scroll = ScrollContainer.new()
	_skills_scroll.name = "SkillsScroll"
	_skills_scroll.position = Vector2(10.0, 38.0)
	_skills_scroll.custom_minimum_size = Vector2(317.0, 256.0)
	_skills_scroll.size = Vector2(317.0, 256.0)
	_skills_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_skills_card.add_child(_skills_scroll)

	_skills_vbox = VBoxContainer.new()
	_skills_vbox.name = "SkillsVBox"
	_skills_vbox.custom_minimum_size = Vector2(310.0, 0.0)
	_skills_vbox.add_theme_constant_override("separation", 4)
	_skills_scroll.add_child(_skills_vbox)

	_skills_empty_lbl = _make_label(Vector2(12.0, 140.0), Vector2(313.0, 28.0), 13, UIPalette.TEXT_DISABLED)
	_skills_empty_lbl.name = "SkillsEmptyLabel"
	_skills_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skills_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skills_empty_lbl.visible = false
	_skills_card.add_child(_skills_empty_lbl)

	# 5. 우측 하단: 자연 회복 콤팩트 스트립 (337 × 38)
	_recovery_strip = _make_subcard("RecoveryStrip", Vector2(441.0, 384.0), Vector2(337.0, 38.0))
	_page_core_root.add_child(_recovery_strip)

	_recovery_status_lbl = _make_label(Vector2(10.0, 7.0), Vector2(154.0, 24.0), 12, UIPalette.STATUS_SUCCESS)
	_recovery_status_lbl.name = "RecoveryStatusLabel"
	_recovery_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_recovery_strip.add_child(_recovery_status_lbl)

	_recovery_hp_lbl = _make_label(Vector2(168.0, 7.0), Vector2(159.0, 24.0), 12, UIPalette.STATUS_SUCCESS)
	_recovery_hp_lbl.name = "RecoveryHpLabel"
	_recovery_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_recovery_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_recovery_strip.add_child(_recovery_hp_lbl)


func _build_page_matrix() -> void:
	_page_matrix_root = Control.new()
	_page_matrix_root.name = "PageMatrix"
	_page_matrix_root.position = Vector2(16.0, 56.0)
	_page_matrix_root.custom_minimum_size = Vector2(778.0, 422.0)
	_page_matrix_root.size = Vector2(778.0, 422.0)
	_page_matrix_root.clip_contents = true
	_page_matrix_root.visible = false
	add_child(_page_matrix_root)

	# 1. 좌측 상단 서브카드: 5대 속성 공방 대칭 + 학파 스펠 내성 (383 × 274)
	_elem_card = _make_subcard("ElementsAndSpellResistCard", Vector2(0.0, 0.0), Vector2(383.0, 274.0))
	_page_matrix_root.add_child(_elem_card)

	_elem_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(359.0, 20.0), 13, UIPalette.ACCENT_GOLD)
	_elem_header_lbl.name = "ElementsHeaderLabel"
	_elem_card.add_child(_elem_header_lbl)

	_elem_col_name_lbl = _make_label(Vector2(12.0, 30.0), Vector2(135.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_elem_col_atk_lbl = _make_label(Vector2(152.0, 30.0), Vector2(104.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_elem_col_atk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_elem_col_def_lbl = _make_label(Vector2(262.0, 30.0), Vector2(109.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_elem_col_def_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_elem_card.add_child(_elem_col_name_lbl)
	_elem_card.add_child(_elem_col_atk_lbl)
	_elem_card.add_child(_elem_col_def_lbl)
	_elem_card.add_child(_make_divider(Vector2(12.0, 50.0), 359.0))

	_elem_rows.clear()
	for i: int in range(StatusViewModel.ELEMENT_SPECS.size()):
		var row_y: float = 54.0 + float(i) * 21.0
		var e_name: Label = _make_label(Vector2(12.0, row_y), Vector2(135.0, 20.0), 13, UIPalette.TEXT_PRIMARY)
		var e_atk: Label = _make_label(Vector2(152.0, row_y), Vector2(104.0, 20.0), 13, UIPalette.TEXT_DISABLED)
		e_atk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var e_def: Label = _make_label(Vector2(262.0, row_y), Vector2(109.0, 20.0), 13, UIPalette.TEXT_DISABLED)
		e_def.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_elem_card.add_child(e_name)
		_elem_card.add_child(e_atk)
		_elem_card.add_child(e_def)
		_elem_rows.append({
			"id": String(StatusViewModel.ELEMENT_SPECS[i]["id"]),
			"name_lbl": e_name,
			"atk_lbl": e_atk,
			"def_lbl": e_def,
		})

	_elem_card.add_child(_make_divider(Vector2(12.0, 166.0), 359.0))

	_spell_res_header_lbl = _make_label(Vector2(12.0, 172.0), Vector2(359.0, 20.0), 13, UIPalette.STATUS_TAG)
	_spell_res_header_lbl.name = "SpellResistHeaderLabel"
	_elem_card.add_child(_spell_res_header_lbl)

	_spell_res_grid = GridContainer.new()
	_spell_res_grid.name = "SpellResistGrid"
	_spell_res_grid.columns = 2
	_spell_res_grid.position = Vector2(12.0, 198.0)
	_spell_res_grid.custom_minimum_size = Vector2(359.0, 68.0)
	_spell_res_grid.size = Vector2(359.0, 68.0)
	_spell_res_grid.add_theme_constant_override("h_separation", 10)
	_spell_res_grid.add_theme_constant_override("v_separation", 6)
	_elem_card.add_child(_spell_res_grid)

	# 2. 우측 상단 서브카드: 9대 상태이상 공방 대칭 (383 × 274)
	_status_card = _make_subcard("StatusMatrixSubCard", Vector2(395.0, 0.0), Vector2(383.0, 274.0))
	_page_matrix_root.add_child(_status_card)

	_status_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(359.0, 20.0), 13, UIPalette.STATUS_CURSE)
	_status_header_lbl.name = "StatusMatrixHeaderLabel"
	_status_card.add_child(_status_header_lbl)

	_status_col_name_lbl = _make_label(Vector2(12.0, 30.0), Vector2(115.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_status_col_inflict_lbl = _make_label(Vector2(130.0, 30.0), Vector2(148.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_status_col_inflict_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_col_resist_lbl = _make_label(Vector2(282.0, 30.0), Vector2(89.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_status_col_resist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_card.add_child(_status_col_name_lbl)
	_status_card.add_child(_status_col_inflict_lbl)
	_status_card.add_child(_status_col_resist_lbl)
	_status_card.add_child(_make_divider(Vector2(12.0, 50.0), 359.0))

	_status_rows.clear()
	for i: int in range(StatusViewModel.STATUS_SPECS.size()):
		var row_y: float = 54.0 + float(i) * 24.0
		var st_name: Label = _make_label(Vector2(12.0, row_y), Vector2(115.0, 22.0), 13, UIPalette.TEXT_PRIMARY)
		st_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_card.add_child(st_name)

		var main_lbl: Label = _make_label(Vector2(130.0, row_y), Vector2(68.0, 22.0), 13, UIPalette.TEXT_DISABLED)
		main_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		main_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_card.add_child(main_lbl)

		var slash_lbl: Label = _make_label(Vector2(200.0, row_y), Vector2(12.0, 22.0), 12, UIPalette.TEXT_DISABLED)
		slash_lbl.text = "/"
		slash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_card.add_child(slash_lbl)

		var sub_lbl: Label = _make_label(Vector2(212.0, row_y), Vector2(66.0, 22.0), 13, UIPalette.TEXT_DISABLED)
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_card.add_child(sub_lbl)

		var res_lbl: Label = _make_label(Vector2(282.0, row_y), Vector2(89.0, 22.0), 13, UIPalette.TEXT_DISABLED)
		res_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		res_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_card.add_child(res_lbl)

		_status_rows.append({
			"id": String(StatusViewModel.STATUS_SPECS[i]["id"]),
			"name_lbl": st_name,
			"main_lbl": main_lbl,
			"sub_lbl": sub_lbl,
			"resist_lbl": res_lbl,
		})

	# 3. 하단 전체폭 서브카드: 16종족 공격 배율 (778 × 140)
	_race_card = _make_subcard("RaceMultipliersSubCard", Vector2(0.0, 282.0), Vector2(778.0, 140.0))
	_page_matrix_root.add_child(_race_card)

	_race_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(506.0, 22.0), 13, UIPalette.ACCENT_GOLD)
	_race_header_lbl.name = "RaceHeaderLabel"
	_race_header_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_race_card.add_child(_race_header_lbl)

	_race_toggle_btn = Button.new()
	_race_toggle_btn.name = "RaceToggleButton"
	_race_toggle_btn.position = Vector2(534.0, 6.0)
	_race_toggle_btn.custom_minimum_size = Vector2(232.0, 24.0)
	_race_toggle_btn.size = Vector2(232.0, 24.0)
	_race_toggle_btn.focus_mode = Control.FOCUS_NONE
	_race_toggle_btn.clip_text = true
	_race_toggle_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_race_toggle_btn.add_theme_font_size_override("font_size", 12)
	_race_toggle_btn.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
	_race_toggle_btn.add_theme_color_override("font_hover_color", UIPalette.BG_DIM)
	_race_toggle_btn.add_theme_stylebox_override(
		"normal",
		UIStyleKit.make_flat_accent_style(UIPalette.SURFACE_MAIN, UIPalette.ACCENT_GOLD, 1)
	)
	_race_toggle_btn.add_theme_stylebox_override(
		"hover",
		UIStyleKit.make_flat_accent_style(UIPalette.ACCENT_GOLD, UIPalette.ACCENT_GOLD, 1)
	)
	_race_toggle_btn.add_theme_stylebox_override(
		"pressed",
		UIStyleKit.make_flat_accent_style(UIPalette.ACCENT_GOLD, UIPalette.ACCENT_GOLD, 1)
	)
	_race_toggle_btn.pressed.connect(func() -> void: toggle_race_expanded())
	_race_card.add_child(_race_toggle_btn)

	_race_card.add_child(_make_divider(Vector2(12.0, 34.0), 754.0))

	# Summary 모드 컨테이너 (기본)
	_race_summary_root = Control.new()
	_race_summary_root.name = "RaceSummaryContainer"
	_race_summary_root.position = Vector2(12.0, 42.0)
	_race_summary_root.custom_minimum_size = Vector2(754.0, 90.0)
	_race_summary_root.size = Vector2(754.0, 90.0)
	_race_summary_root.clip_contents = true
	_race_card.add_child(_race_summary_root)

	_race_summary_flow = HFlowContainer.new()
	_race_summary_flow.name = "RaceSummaryFlow"
	_race_summary_flow.position = Vector2.ZERO
	_race_summary_flow.custom_minimum_size = Vector2(754.0, 90.0)
	_race_summary_flow.size = Vector2(754.0, 90.0)
	_race_summary_flow.add_theme_constant_override("h_separation", 8)
	_race_summary_flow.add_theme_constant_override("v_separation", 6)
	_race_summary_root.add_child(_race_summary_flow)

	_race_summary_empty_lbl = _make_label(Vector2(0.0, 28.0), Vector2(754.0, 28.0), 13, UIPalette.TEXT_DISABLED)
	_race_summary_empty_lbl.name = "RaceSummaryEmptyLabel"
	_race_summary_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_race_summary_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_race_summary_empty_lbl.visible = false
	_race_summary_root.add_child(_race_summary_empty_lbl)

	# Expanded 8×2 수평 그리드 컨테이너 (Tab 토글)
	_race_grid_root = Control.new()
	_race_grid_root.name = "RaceGridContainerRoot"
	_race_grid_root.position = Vector2(12.0, 40.0)
	_race_grid_root.custom_minimum_size = Vector2(754.0, 94.0)
	_race_grid_root.size = Vector2(754.0, 94.0)
	_race_grid_root.clip_contents = true
	_race_grid_root.visible = false
	_race_card.add_child(_race_grid_root)

	_race_grid = GridContainer.new()
	_race_grid.name = "RaceGrid8x2"
	_race_grid.columns = 8
	_race_grid.position = Vector2.ZERO
	_race_grid.custom_minimum_size = Vector2(754.0, 94.0)
	_race_grid.size = Vector2(754.0, 94.0)
	_race_grid.add_theme_constant_override("h_separation", 6)
	_race_grid.add_theme_constant_override("v_separation", 6)
	_race_grid_root.add_child(_race_grid)

	_race_grid_cells.clear()
	for i: int in range(StatusViewModel.MONSTER_RACE_SPECS.size()):
		var cell_panel: Panel = Panel.new()
		cell_panel.name = "RaceCell_%d" % i
		cell_panel.custom_minimum_size = Vector2(89.0, 44.0)
		cell_panel.size = Vector2(89.0, 44.0)
		cell_panel.clip_contents = true
		cell_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_race_grid.add_child(cell_panel)

		var r_name: Label = _make_label(Vector2(3.0, 4.0), Vector2(83.0, 18.0), 12, UIPalette.TEXT_DISABLED)
		r_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell_panel.add_child(r_name)

		var r_val: Label = _make_label(Vector2(3.0, 22.0), Vector2(83.0, 18.0), 12, UIPalette.TEXT_DISABLED)
		r_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell_panel.add_child(r_val)

		_race_grid_cells.append({
			"id": String(StatusViewModel.MONSTER_RACE_SPECS[i]["id"]),
			"panel": cell_panel,
			"name_lbl": r_name,
			"val_lbl": r_val,
		})


## =========================================================
## 렌더링
## =========================================================

func _render_all() -> void:
	if not _layout_built:
		return
	_refresh_page_visibility_and_tabs()
	_render_identity()
	_render_stats()
	_render_spell_stocks()
	_render_skills()
	_render_recovery()
	_render_elements()
	_render_spell_resists()
	_render_statuses()
	_render_race_section()


func _refresh_page_visibility_and_tabs() -> void:
	if not _layout_built:
		return
	var is_core: bool = (_current_page == Page.CORE)
	_page_core_root.visible = is_core
	_page_matrix_root.visible = not is_core

	_tab_core_btn.text = _tr("UI_STATUS_TAB_CORE")
	_tab_matrix_btn.text = _tr("UI_STATUS_TAB_MATRIX")
	_tab_hint_lbl.text = _tr("UI_STATUS_HINT_TAB")

	_style_tab_button(_tab_core_btn, is_core)
	_style_tab_button(_tab_matrix_btn, not is_core)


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


func _render_identity() -> void:
	var id_data: Dictionary = _snapshot.get("identity", {}) as Dictionary
	var ch_name: String = String(id_data.get("name", ""))
	var lv: int = int(id_data.get("level", 1))
	var exp_val: int = int(id_data.get("exp", 0))
	var hp: int = int(id_data.get("hp", 0))
	var max_hp: int = maxi(1, int(id_data.get("max_hp", 1)))
	var ac: int = int(id_data.get("ac", 10))
	var is_healthy: bool = bool(id_data.get("is_healthy", true))
	var cond_key: String = String(id_data.get("condition_key", "UI_STATUS_COND_HEALTHY"))

	_name_lbl.text = ch_name
	_level_lbl.text = "Lv.%d" % lv

	var badge_col: Color = UIPalette.STATUS_SUCCESS if is_healthy else UIPalette.STATUS_CURSE
	_cond_badge_panel.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(badge_col, 0.18), badge_col, 1)
	)
	_cond_badge_lbl.text = _tr(cond_key)
	_cond_badge_lbl.add_theme_color_override("font_color", badge_col)

	_identity_line_lbl.text = _tr("UI_STATUS_IDENTITY_LINE", {
		"race": _tr(String(id_data.get("race_key", ""))),
		"class_name": _tr(String(id_data.get("class_key", ""))),
		"alignment": _tr(String(id_data.get("alignment_key", ""))),
		"gender": _tr(String(id_data.get("gender_key", ""))),
	})

	var hp_ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var is_low_hp: bool = (hp <= 0) or (hp_ratio <= HP_LOW_RATIO)
	_hp_lbl.text = "HP %d / %d" % [hp, max_hp]
	_hp_lbl.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_DANGER if is_low_hp else UIPalette.STATUS_SUCCESS
	)
	_ac_lbl.text = "AC %d" % ac
	_exp_lbl.text = "EXP %d" % exp_val


func _render_stats() -> void:
	_stats_header_lbl.text = _tr("UI_STATUS_SEC_STATS")
	var stats_arr: Array = _snapshot.get("stats", []) as Array
	var tex_base: Texture2D = UIStyleKit.get_texture("pip_base", "", asset_registry, style_kit)
	var tex_gain: Texture2D = UIStyleKit.get_texture("pip_gain", "", asset_registry, style_kit)
	var tex_empty: Texture2D = UIStyleKit.get_texture("pip_empty", "", asset_registry, style_kit)

	for item_raw: Variant in stats_arr:
		if not (item_raw is Dictionary):
			continue
		var entry: Dictionary = item_raw as Dictionary
		var sid: String = String(entry.get("id", ""))
		if not _stat_rows.has(sid):
			continue
		var row: Dictionary = _stat_rows[sid] as Dictionary
		var name_lbl: Label = row["name_lbl"] as Label
		var val_lbl: Label = row["val_lbl"] as Label
		var pips: Array = row["pips"] as Array

		var base_val: int = int(entry.get("base", 0))
		var bonus_val: int = int(entry.get("bonus", 0))
		var total_val: int = int(entry.get("total", base_val + bonus_val))

		name_lbl.text = _tr(String(entry.get("label_key", sid.to_upper())))
		if bonus_val > 0:
			val_lbl.text = "%d (+%d)" % [total_val, bonus_val]
			val_lbl.add_theme_color_override("font_color", UIPalette.STATUS_TAG)
		elif bonus_val < 0:
			val_lbl.text = "%d (%d)" % [total_val, bonus_val]
			val_lbl.add_theme_color_override("font_color", UIPalette.STATUS_DANGER)
		else:
			val_lbl.text = str(total_val)
			val_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)

		var base_clamped: int = clampi(base_val, 0, MAX_PIPS)
		var bonus_clamped: int = clampi(maxi(0, bonus_val), 0, MAX_PIPS - base_clamped)
		for p: int in range(MAX_PIPS):
			var slot: Dictionary = pips[p] as Dictionary
			var tex_rect: TextureRect = slot["tex_rect"] as TextureRect
			var fb_rect: ColorRect = slot["fallback_rect"] as ColorRect
			var pip_tex: Texture2D = null
			var fb_col: Color = UIPalette.BORDER_DEFAULT
			var st_tag: String = "empty"

			if p < base_clamped:
				pip_tex = tex_base
				fb_col = UIPalette.ACCENT_GOLD
				st_tag = "base"
			elif p < base_clamped + bonus_clamped:
				pip_tex = tex_gain
				fb_col = UIPalette.STATUS_TAG
				st_tag = "gain"
			else:
				pip_tex = tex_empty
				fb_col = UIPalette.BORDER_DEFAULT
				st_tag = "empty"

			slot["state"] = st_tag
			if pip_tex != null:
				tex_rect.texture = pip_tex
				tex_rect.visible = true
				fb_rect.visible = false
			else:
				tex_rect.texture = null
				tex_rect.visible = false
				fb_rect.color = fb_col
				fb_rect.visible = true


func _render_spell_stocks() -> void:
	_spell_stocks_header_lbl.text = _tr("UI_STATUS_SEC_SPELL_STOCKS")
	_clear_children(_spell_stocks_vbox)
	_spell_stock_row_refs.clear()

	var stocks: Array = _snapshot.get("spell_stocks", []) as Array
	for item_raw: Variant in stocks:
		if not (item_raw is Dictionary):
			continue
		var entry: Dictionary = item_raw as Dictionary
		var sc_id: String = String(entry.get("school_id", ""))
		var name_key: String = String(entry.get("name_key", sc_id))
		var tiers: Array = entry.get("tiers", []) as Array
		var has_any: bool = bool(entry.get("has_any", false))

		var row_ctrl: Control = Control.new()
		row_ctrl.name = "SpellStockRow_%s" % sc_id
		row_ctrl.custom_minimum_size = Vector2(398.0, 20.0)
		row_ctrl.size = Vector2(398.0, 20.0)
		row_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_spell_stocks_vbox.add_child(row_ctrl)

		var sc_lbl: Label = _make_label(
			Vector2(0.0, 0.0),
			Vector2(138.0, 20.0),
			12,
			UIPalette.TEXT_PRIMARY if has_any else UIPalette.TEXT_DISABLED
		)
		sc_lbl.text = _tr(name_key)
		sc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_ctrl.add_child(sc_lbl)

		var tiers_hbox: HBoxContainer = HBoxContainer.new()
		tiers_hbox.name = "TiersBox"
		tiers_hbox.position = Vector2(142.0, 0.0)
		tiers_hbox.custom_minimum_size = Vector2(256.0, 20.0)
		tiers_hbox.size = Vector2(256.0, 20.0)
		tiers_hbox.alignment = BoxContainer.ALIGNMENT_END
		tiers_hbox.add_theme_constant_override("separation", 4)
		row_ctrl.add_child(tiers_hbox)

		var tier_labels: Array[Label] = []
		for t: int in range(CharacterData.MAX_SPELL_TIER):
			if t > 0:
				var slash: Label = Label.new()
				slash.text = "/"
				slash.custom_minimum_size = Vector2(8.0, 20.0)
				slash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				slash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				slash.clip_text = true
				slash.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slash.add_theme_font_size_override("font_size", 12)
				slash.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				tiers_hbox.add_child(slash)

			var val: int = maxi(0, int(tiers[t])) if t < tiers.size() else 0
			var t_lbl: Label = Label.new()
			t_lbl.name = "Tier_%d" % (t + 1)
			t_lbl.text = str(val)
			t_lbl.custom_minimum_size = Vector2(18.0, 20.0)
			t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			t_lbl.clip_text = true
			t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t_lbl.add_theme_font_size_override("font_size", 13)
			t_lbl.add_theme_color_override(
				"font_color",
				UIPalette.STATUS_INFO if val > 0 else UIPalette.TEXT_DISABLED
			)
			tiers_hbox.add_child(t_lbl)
			tier_labels.append(t_lbl)

		_spell_stock_row_refs.append({
			"school_id": sc_id,
			"name_lbl": sc_lbl,
			"tier_labels": tier_labels,
			"formatted": StatusViewModel.format_spell_stock_tiers(tiers),
			"has_any": has_any,
		})


func _render_skills() -> void:
	_skills_header_lbl.text = _tr("UI_STATUS_SEC_SKILLS")
	_skills_empty_lbl.text = _tr("UI_STATUS_SKILLS_EMPTY")
	_clear_children(_skills_vbox)

	var skills_arr: Array = _snapshot.get("skills", []) as Array
	var is_empty: bool = skills_arr.is_empty()
	_skills_empty_lbl.visible = is_empty
	_skills_scroll.visible = not is_empty
	if is_empty:
		return

	for item_raw: Variant in skills_arr:
		if not (item_raw is Dictionary):
			continue
		var entry: Dictionary = item_raw as Dictionary
		var sk_id: String = String(entry.get("id", ""))
		var sk_type: String = String(entry.get("type", "PASSIVE")).to_upper()
		var sk_name: String = _tr(String(entry.get("name_key", sk_id)))

		var row_panel: Panel = Panel.new()
		row_panel.name = "SkillRow_%s" % sk_id
		row_panel.custom_minimum_size = Vector2(310.0, 26.0)
		row_panel.size = Vector2(310.0, 26.0)
		row_panel.clip_contents = true
		row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(
				UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.72),
				UIPalette.BORDER_DEFAULT,
				1
			)
		)
		_skills_vbox.add_child(row_panel)

		var name_lbl: Label = _make_label(Vector2(8.0, 2.0), Vector2(220.0, 22.0), 13, UIPalette.TEXT_PRIMARY)
		name_lbl.text = sk_name
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_panel.add_child(name_lbl)

		var badge_key: String = "UI_STATUS_SKILL_PASSIVE"
		var badge_col: Color = UIPalette.STATUS_TAG
		match sk_type:
			"ACTIVE":
				badge_key = "UI_STATUS_SKILL_ACTIVE"
				badge_col = UIPalette.ACCENT_ORANGE
			"REACTION":
				badge_key = "UI_STATUS_SKILL_REACTION"
				badge_col = UIPalette.STATUS_INFO

		var badge_panel: Panel = Panel.new()
		badge_panel.position = Vector2(234.0, 3.0)
		badge_panel.custom_minimum_size = Vector2(68.0, 20.0)
		badge_panel.size = Vector2(68.0, 20.0)
		badge_panel.clip_contents = true
		badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(badge_col, 0.16), badge_col, 1)
		)
		row_panel.add_child(badge_panel)

		var badge_lbl: Label = _make_label(Vector2(2.0, 0.0), Vector2(64.0, 20.0), 11, badge_col)
		badge_lbl.text = _tr(badge_key)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_panel.add_child(badge_lbl)


func _render_recovery() -> void:
	var rec: Dictionary = _snapshot.get("recovery", {}) as Dictionary
	var rec_pct: float = float(rec.get("status_recovery_pct", 0.0))
	var regen_hp: int = int(rec.get("turn_hp_regen", 0))

	_recovery_status_lbl.text = _tr("UI_STATUS_RECOVERY_STATUS", {
		"pct": StatusViewModel.format_number(rec_pct),
	})
	_recovery_status_lbl.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_SUCCESS if rec_pct > 0.0 else UIPalette.TEXT_DISABLED
	)

	_recovery_hp_lbl.text = _tr("UI_STATUS_RECOVERY_TURN_HP", {
		"amount": regen_hp,
	})
	_recovery_hp_lbl.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_SUCCESS if regen_hp > 0 else UIPalette.TEXT_DISABLED
	)


func _render_elements() -> void:
	_elem_header_lbl.text = _tr("UI_STATUS_SEC_ELEMENTS")
	_elem_col_name_lbl.text = _tr("UI_STATUS_COL_ELEMENT")
	_elem_col_atk_lbl.text = _tr("UI_STATUS_COL_ATK")
	_elem_col_def_lbl.text = _tr("UI_STATUS_COL_DEF")

	var elems: Array = _snapshot.get("elements", []) as Array
	for i: int in range(mini(elems.size(), _elem_rows.size())):
		var entry: Dictionary = elems[i] as Dictionary
		var row: Dictionary = _elem_rows[i]
		var atk_pct: float = float(entry.get("atk_pct", 0.0))
		var def_pct: float = float(entry.get("def_pct", 0.0))
		var atk_zero: bool = is_zero_approx(atk_pct)
		var def_zero: bool = is_zero_approx(def_pct)

		var name_lbl: Label = row["name_lbl"] as Label
		var atk_lbl: Label = row["atk_lbl"] as Label
		var def_lbl: Label = row["def_lbl"] as Label

		name_lbl.text = _tr(String(entry.get("name_key", "")))
		name_lbl.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_MUTED if (atk_zero and def_zero) else UIPalette.TEXT_PRIMARY
		)

		atk_lbl.text = StatusViewModel.format_percent(atk_pct)
		atk_lbl.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_DISABLED if atk_zero else UIPalette.ACCENT_ORANGE
		)

		def_lbl.text = StatusViewModel.format_percent(def_pct)
		def_lbl.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_DISABLED if def_zero else UIPalette.STATUS_INFO
		)


func _render_spell_resists() -> void:
	_spell_res_header_lbl.text = _tr("UI_STATUS_SEC_SPELL_RESIST")
	_clear_children(_spell_res_grid)
	_spell_res_cell_refs.clear()

	var sp_res: Array = _snapshot.get("spell_resists", []) as Array
	for item_raw: Variant in sp_res:
		if not (item_raw is Dictionary):
			continue
		var entry: Dictionary = item_raw as Dictionary
		var sc_id: String = String(entry.get("school_id", ""))
		var res_pct: float = float(entry.get("resist_pct", 0.0))
		var is_zero: bool = is_zero_approx(res_pct)

		var cell: Panel = Panel.new()
		cell.name = "SpellResistCell_%s" % sc_id
		cell.custom_minimum_size = Vector2(174.0, 28.0)
		cell.size = Vector2(174.0, 28.0)
		cell.clip_contents = true
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(
				UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.72),
				UIPalette.BORDER_DEFAULT,
				1
			)
		)
		_spell_res_grid.add_child(cell)

		var n_lbl: Label = _make_label(
			Vector2(8.0, 3.0),
			Vector2(108.0, 22.0),
			12,
			UIPalette.TEXT_MUTED if is_zero else UIPalette.TEXT_PRIMARY
		)
		n_lbl.text = _tr(String(entry.get("name_key", sc_id)))
		n_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_child(n_lbl)

		var v_lbl: Label = _make_label(
			Vector2(118.0, 3.0),
			Vector2(48.0, 22.0),
			12,
			UIPalette.TEXT_DISABLED if is_zero else UIPalette.STATUS_TAG
		)
		v_lbl.text = StatusViewModel.format_percent(res_pct)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_child(v_lbl)

		_spell_res_cell_refs.append({
			"school_id": sc_id,
			"name_lbl": n_lbl,
			"val_lbl": v_lbl,
			"is_muted": is_zero,
		})


func _render_statuses() -> void:
	_status_header_lbl.text = _tr("UI_STATUS_SEC_STATUS_MATRIX")
	_status_col_name_lbl.text = _tr("UI_STATUS_COL_AILMENT")
	_status_col_inflict_lbl.text = _tr("UI_STATUS_COL_INFLICT")
	_status_col_resist_lbl.text = _tr("UI_STATUS_COL_RESIST")

	var statuses: Array = _snapshot.get("statuses", []) as Array
	for i: int in range(mini(statuses.size(), _status_rows.size())):
		var entry: Dictionary = statuses[i] as Dictionary
		var row: Dictionary = _status_rows[i]
		var main_pct: float = float(entry.get("main_pct", 0.0))
		var sub_pct: float = float(entry.get("sub_pct", 0.0))
		var res_pct: float = float(entry.get("resist_pct", 0.0))
		var main_zero: bool = is_zero_approx(main_pct)
		var sub_zero: bool = is_zero_approx(sub_pct)
		var res_zero: bool = is_zero_approx(res_pct)

		var name_lbl: Label = row["name_lbl"] as Label
		var main_lbl: Label = row["main_lbl"] as Label
		var sub_lbl: Label = row["sub_lbl"] as Label
		var resist_lbl: Label = row["resist_lbl"] as Label

		name_lbl.text = _tr(String(entry.get("name_key", "")))
		name_lbl.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_MUTED if (main_zero and sub_zero and res_zero) else UIPalette.TEXT_PRIMARY
		)

		main_lbl.text = StatusViewModel.format_percent(main_pct)
		main_lbl.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_DISABLED if main_zero else UIPalette.STATUS_CURSE
		)

		sub_lbl.text = StatusViewModel.format_percent(sub_pct)
		sub_lbl.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_DISABLED if sub_zero else UIPalette.STATUS_CURSE
		)

		resist_lbl.text = StatusViewModel.format_percent(res_pct)
		resist_lbl.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_DISABLED if res_zero else UIPalette.STATUS_INFO
		)


func _render_race_section() -> void:
	if not _layout_built:
		return
	_race_header_lbl.text = _tr("UI_STATUS_SEC_RACE_ALL" if _race_expanded else "UI_STATUS_SEC_RACE_SUMMARY")
	_race_toggle_btn.text = _tr("UI_STATUS_RACE_TOGGLE_SUMMARY" if _race_expanded else "UI_STATUS_RACE_TOGGLE_ALL")
	_race_summary_root.visible = not _race_expanded
	_race_grid_root.visible = _race_expanded

	# 1. Summary 모드 알약(Pill) 렌더링
	_clear_children(_race_summary_flow)
	_race_summary_pills.clear()

	var active_races: Array[Dictionary] = StatusViewModel.get_active_race_multipliers(_snapshot)
	_race_summary_empty_lbl.text = _tr("UI_STATUS_RACE_ALL_NORMAL")
	_race_summary_empty_lbl.visible = active_races.is_empty()
	_race_summary_flow.visible = not active_races.is_empty()

	var nullify_word: String = _tr("UI_STATUS_RACE_NULLIFY")
	for entry: Dictionary in active_races:
		var state: String = String(entry.get("state", "NORMAL"))
		var race_name: String = _tr(String(entry.get("name_key", "")))
		var mult: float = float(entry.get("mult", 1.0))

		var pill_col: Color = UIPalette.STATUS_DANGER if state == "NULLIFY" else UIPalette.ACCENT_ORANGE
		var pill_text: String = (
			"✕ %s %s" % [race_name, nullify_word]
			if state == "NULLIFY"
			else "▲ %s ×%s" % [race_name, StatusViewModel.format_multiplier(mult)]
		)

		var pill_panel: Panel = Panel.new()
		pill_panel.name = "RacePill_%s" % String(entry.get("id", ""))
		pill_panel.custom_minimum_size = Vector2(144.0, 28.0)
		pill_panel.size = Vector2(144.0, 28.0)
		pill_panel.clip_contents = true
		pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(pill_col, 0.16), pill_col, 1)
		)

		var p_lbl: Label = _make_label(Vector2(6.0, 4.0), Vector2(132.0, 20.0), 12, pill_col)
		p_lbl.text = pill_text
		p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill_panel.add_child(p_lbl)

		_race_summary_flow.add_child(pill_panel)
		_race_summary_pills.append(pill_panel)

	# 2. Expanded 8×2 수평 그리드 렌더링 (세로 글씨·'='·'X' 완전 배제)
	var all_races: Array = _snapshot.get("race_multipliers", []) as Array
	for i: int in range(mini(all_races.size(), _race_grid_cells.size())):
		var entry: Dictionary = all_races[i] as Dictionary
		var cell: Dictionary = _race_grid_cells[i]
		var c_panel: Panel = cell["panel"] as Panel
		var c_name: Label = cell["name_lbl"] as Label
		var c_val: Label = cell["val_lbl"] as Label

		var state: String = String(entry.get("state", "NORMAL"))
		var mult: float = float(entry.get("mult", 1.0))
		var race_name: String = _tr(String(entry.get("name_key", "")))
		c_name.text = race_name

		match state:
			"SLAYER":
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(
						UIPalette.with_alpha(UIPalette.ACCENT_ORANGE, 0.14),
						UIPalette.ACCENT_ORANGE,
						1
					)
				)
				c_name.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
				c_val.text = "▲ ×%s" % StatusViewModel.format_multiplier(mult)
				c_val.add_theme_color_override("font_color", UIPalette.ACCENT_ORANGE)
			"NULLIFY":
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(
						UIPalette.with_alpha(UIPalette.STATUS_DANGER, 0.14),
						UIPalette.STATUS_DANGER,
						1
					)
				)
				c_name.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
				c_val.text = "✕ %s" % nullify_word
				c_val.add_theme_color_override("font_color", UIPalette.STATUS_DANGER)
			_:
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(
						UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.65),
						UIPalette.BORDER_DEFAULT,
						1
					)
				)
				c_name.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				c_val.text = "×1.0"
				c_val.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)


## =========================================================
## 내부 유틸리티
## =========================================================

func _on_locale_changed(_new_locale: String) -> void:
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
	btn.add_theme_font_size_override("font_size", 13)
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
	if node is HBoxContainer and node.name == "TiersBox":
		var inline_parts: PackedStringArray = PackedStringArray()
		for ch: Node in node.get_children():
			if ch is Label:
				var lt: String = (ch as Label).text.strip_edges()
				if not lt.is_empty():
					inline_parts.append(lt)
		if not inline_parts.is_empty():
			out_parts.append(" ".join(inline_parts))
		return
	if node is Label:
		var txt: String = (node as Label).text.strip_edges()
		if not txt.is_empty():
			out_parts.append(txt)
	elif node is Button:
		var btxt: String = (node as Button).text.strip_edges()
		if not btxt.is_empty():
			out_parts.append(btxt)
	for child: Node in node.get_children():
		_collect_visible_texts(child, out_parts)


func _collect_all_label_texts(node: Node, out_parts: PackedStringArray) -> void:
	if node == null:
		return
	if node is HBoxContainer and node.name == "TiersBox":
		var inline_parts: PackedStringArray = PackedStringArray()
		for ch: Node in node.get_children():
			if ch is Label:
				var lt: String = (ch as Label).text.strip_edges()
				if not lt.is_empty():
					inline_parts.append(lt)
		if not inline_parts.is_empty():
			out_parts.append(" ".join(inline_parts))
		return
	if node is Label:
		var txt: String = (node as Label).text.strip_edges()
		if not txt.is_empty():
			out_parts.append(txt)
	elif node is Button:
		var btxt: String = (node as Button).text.strip_edges()
		if not btxt.is_empty():
			out_parts.append(btxt)
	for child: Node in node.get_children():
		_collect_all_label_texts(child, out_parts)
