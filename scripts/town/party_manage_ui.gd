class_name PartyManageUI
extends Control

## 거점(TownUI) 내 3탭 통합 파티/캐릭터 관리 패널 (SPEC-09.5).
## - 탭 1 (STATUS): 6축 스탯(현재/종족 상한), 성향/성별/태그, 전직 이력, 계통별 1~7단계 주문 슬롯 열람
## - 탭 2 (GROWTH_CLASS): 잔여 BP 배분 및 basic/advanced 전직(조건 사유 + 결과 미리보기 + 확정)
## - 탭 3 (PARTY): 1~6인 가변 파티 편성(신규 캐릭터 생성 BP=0, 멤버 제거 MIN=1 보호, 전열/후열 순서 교체)
## - F1 디버그 액션 바(기본 숨김): EXP +1000, 레벨 -1 드레인, 사망/부활 토글
## - 통일 조작계: WASD/방향키 이동, A/D 탭·옵션 전환, Enter 확정, Space 뒤로/닫기, is_transitioning 차단

signal closed()

enum Tab {
	STATUS,
	GROWTH_CLASS,
	PARTY,
}

enum FocusArea {
	MEMBER_LIST,
	CONTENT,
	PARTY_SWAP,
	CREATE_FORM,
}

const DEBUG_ACTIONS_ENABLED: bool = true

const BACKDROP_COLOR: Color = Color(0.02, 0.03, 0.06, 0.86)
const PANEL_BG: Color = Color(0.07, 0.09, 0.14, 0.96)
const SECTION_BG: Color = Color(0.05, 0.07, 0.11, 0.92)
const ROW_BG_NORMAL: Color = Color(0.10, 0.12, 0.19, 0.90)
const ROW_BG_SELECTED: Color = Color(0.22, 0.26, 0.38, 0.96)
const DEBUG_BG: Color = Color(0.16, 0.09, 0.10, 0.94)
const BORDER_NORMAL: Color = Color(0.42, 0.46, 0.56, 0.92)
const BORDER_ACTIVE: Color = Color(1.0, 0.85, 0.30, 1.0)
const BORDER_DEBUG: Color = Color(0.92, 0.42, 0.42, 0.92)

var game_state: GameState
var party_manager: PartyManager
var growth_system: GrowthSystem = GrowthSystem.new()
var class_change_system: ClassChangeSystem = ClassChangeSystem.new()

var _current_tab: Tab = Tab.STATUS
var _focus_area: FocusArea = FocusArea.MEMBER_LIST
var _selected_member_idx: int = 0
var _selected_growth_idx: int = 0
var _selected_party_action_idx: int = 0
var _swap_source_idx: int = -1
var _swap_target_idx: int = 0

var _growth_entries: Array[Dictionary] = []
var _party_actions: Array[Dictionary] = []

# 신규 캐릭터 생성 폼 상태
var _create_row_idx: int = 0
var _create_race_idx: int = 0
var _create_class_idx: int = 0
var _create_align_idx: int = 0
var _create_gender_idx: int = 0
var _create_races: Array[Dictionary] = []
var _create_classes: Array[Dictionary] = []
var _create_alignments: Array[Dictionary] = []
var _create_genders: Array[Dictionary] = []
var _create_counter: int = 1

# UI 위젯 참조
var _title_label: Label
var _tab_buttons: Array[Button] = []
var _members_header: Label
var _members_vbox: VBoxContainer

var _status_container: VBoxContainer
var _status_basic_header: Label
var _status_identity_label: Label
var _status_lv_exp_label: Label
var _status_hp_life_label: Label
var _status_meta_label: Label
var _status_class_hist_label: Label
var _status_stats_header: Label
var _status_stats_grid: GridContainer
var _status_spells_header: Label
var _status_spells_label: Label

var _growth_container: VBoxContainer
var _growth_stats_header: Label
var _growth_stats_vbox: VBoxContainer
var _growth_class_header: Label
var _growth_classes_vbox: VBoxContainer
var _growth_preview_label: Label

var _party_container: VBoxContainer
var _party_header: Label
var _party_actions_vbox: VBoxContainer
var _party_swap_panel: PanelContainer
var _party_swap_prompt: Label
var _party_swap_vbox: VBoxContainer
var _create_panel: PanelContainer
var _create_header: Label
var _create_race_btn: Button
var _create_class_btn: Button
var _create_align_btn: Button
var _create_gender_btn: Button
var _create_name_label: Label
var _create_name_edit: LineEdit
var _create_preview_label: Label
var _create_confirm_btn: Button

var _feedback_label: Label
var _debug_bar: PanelContainer
var _debug_title_label: Label
var _debug_exp_btn: Button
var _debug_drain_btn: Button
var _debug_life_btn: Button
var _hint_label: Label


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_layout()
	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func setup(state_ref: GameState, party_ref: PartyManager) -> void:
	game_state = state_ref
	party_manager = party_ref


func open_panel(initial_tab: int = Tab.STATUS) -> void:
	if _is_transition_locked():
		return
	_current_tab = clampi(initial_tab, Tab.STATUS, Tab.PARTY) as Tab
	_focus_area = FocusArea.MEMBER_LIST
	_selected_member_idx = 0
	_selected_growth_idx = 0
	_selected_party_action_idx = 0
	_swap_source_idx = -1
	if _feedback_label != null:
		_feedback_label.text = ""
	if _debug_bar != null:
		_debug_bar.visible = false
	visible = true
	refresh()


func close_panel() -> void:
	if not visible:
		return
	_release_name_edit_focus()
	_swap_source_idx = -1
	_focus_area = FocusArea.MEMBER_LIST
	visible = false
	closed.emit()


func is_panel_open() -> bool:
	return visible


func get_current_tab() -> Tab:
	return _current_tab


func get_focus_area() -> FocusArea:
	return _focus_area


func get_focus_column() -> int:
	return 0 if _focus_area == FocusArea.MEMBER_LIST else 1


func get_selected_member_index() -> int:
	return _selected_member_idx


func open_tab(tab: int) -> void:
	if _is_transition_locked():
		return
	_release_name_edit_focus()
	_current_tab = clampi(tab, Tab.STATUS, Tab.PARTY) as Tab
	_swap_source_idx = -1
	if _focus_area == FocusArea.PARTY_SWAP or _focus_area == FocusArea.CREATE_FORM:
		_focus_area = FocusArea.MEMBER_LIST
	elif _current_tab == Tab.STATUS:
		_focus_area = FocusArea.MEMBER_LIST
	refresh()


func toggle_debug_bar() -> void:
	if not DEBUG_ACTIONS_ENABLED or not visible or _is_transition_locked():
		return
	if _debug_bar != null:
		_debug_bar.visible = not _debug_bar.visible


func is_debug_bar_visible() -> bool:
	return _debug_bar != null and _debug_bar.visible


func get_status_summary_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if _status_identity_label != null:
		parts.append(_status_identity_label.text)
	if _status_lv_exp_label != null:
		parts.append(_status_lv_exp_label.text)
	if _status_hp_life_label != null:
		parts.append(_status_hp_life_label.text)
	if _status_meta_label != null:
		parts.append(_status_meta_label.text)
	if _status_class_hist_label != null:
		parts.append(_status_class_hist_label.text)
	if _status_stats_grid != null:
		for child: Node in _status_stats_grid.get_children():
			if child is Label:
				parts.append((child as Label).text)
	if _status_spells_label != null:
		parts.append(_status_spells_label.text)
	return "\n".join(parts)


## --- 디버그 액션 3종 (F1 디버그 바) ---

func debug_add_exp(amount: int = 1000) -> bool:
	if not DEBUG_ACTIONS_ENABLED or _is_transition_locked():
		return false
	var ch: CharacterData = _get_selected_member()
	if ch == null or amount <= 0:
		return false
	ch.exp += amount
	_set_feedback(
		LocalizationManager.t("UI_PM_DEBUG_EXP_DONE", {
			"name": ch.display_name,
			"exp": ch.exp,
		})
	)
	_notify_party_changed_and_refresh()
	return true


func debug_drain_level(levels: int = 1) -> Dictionary:
	if not DEBUG_ACTIONS_ENABLED or _is_transition_locked():
		return {"changed": false}
	var ch: CharacterData = _get_selected_member()
	var db: DataDB = _get_data_db()
	if ch == null:
		return {"changed": false}
	var res: Dictionary = growth_system.apply_level_drain(ch, levels, db)
	_set_feedback(
		LocalizationManager.t("UI_PM_DEBUG_DRAIN_DONE", {
			"name": ch.display_name,
			"old_lv": int(res.get("old_level", ch.level)),
			"new_lv": int(res.get("new_level", ch.level)),
			"exp": int(res.get("new_exp", ch.exp)),
		})
	)
	_notify_party_changed_and_refresh()
	return res


func debug_toggle_life_state() -> bool:
	if not DEBUG_ACTIONS_ENABLED or _is_transition_locked():
		return false
	var ch: CharacterData = _get_selected_member()
	if ch == null:
		return false
	if ch.is_alive():
		ch.set_dead()
		_set_feedback(LocalizationManager.t("UI_PM_DEBUG_DEAD_DONE", {"name": ch.display_name}))
	else:
		ch.revive(ch.mhp)
		_set_feedback(
			LocalizationManager.t("UI_PM_DEBUG_REVIVE_DONE", {
				"name": ch.display_name,
				"hp": ch.chp,
			})
		)
	_notify_party_changed_and_refresh()
	return true


## --- 파티 편성 액션 헬퍼 (UI 버튼·키보드·테스트 공용) ---

func start_swap_mode() -> bool:
	if _is_transition_locked() or party_manager == null or party_manager.get_party_size() < 2:
		return false
	_current_tab = Tab.PARTY
	_swap_source_idx = clampi(_selected_member_idx, 0, party_manager.get_party_size() - 1)
	_swap_target_idx = posmod(_swap_source_idx + 1, party_manager.get_party_size())
	_focus_area = FocusArea.PARTY_SWAP
	refresh()
	return true


func confirm_swap_with(target_idx: int) -> bool:
	if _is_transition_locked() or party_manager == null:
		return false
	var src_idx: int = _swap_source_idx if _swap_source_idx >= 0 else _selected_member_idx
	var members: Array[CharacterData] = party_manager.get_members()
	var occupied: Array[int] = party_manager.get_occupied_slot_indices()
	if src_idx < 0 or src_idx >= members.size() or target_idx < 0 or target_idx >= members.size():
		return false

	var name_a: String = members[src_idx].display_name
	var name_b: String = members[target_idx].display_name
	var ok: bool = party_manager.swap_members(occupied[src_idx], occupied[target_idx])
	_swap_source_idx = -1
	_focus_area = FocusArea.CONTENT
	if ok:
		_selected_member_idx = target_idx
		_set_feedback(LocalizationManager.t("UI_PM_PARTY_SWAP_DONE", {"a": name_a, "b": name_b}))
	refresh()
	return ok


func remove_selected_member() -> bool:
	if _is_transition_locked() or party_manager == null:
		return false
	var ch: CharacterData = _get_selected_member()
	if ch == null:
		return false
	var occupied: Array[int] = party_manager.get_occupied_slot_indices()
	if _selected_member_idx < 0 or _selected_member_idx >= occupied.size():
		return false
	var removed_name: String = ch.display_name
	if not party_manager.remove_member(occupied[_selected_member_idx]):
		_set_feedback(LocalizationManager.t("UI_PM_PARTY_REMOVE_LOCKED"))
		refresh()
		return false

	_selected_member_idx = clampi(_selected_member_idx, 0, maxi(0, party_manager.get_party_size() - 1))
	_set_feedback(LocalizationManager.t("UI_PM_PARTY_REMOVE_DONE", {"name": removed_name}))
	refresh()
	return true


func open_create_form() -> bool:
	if _is_transition_locked() or party_manager == null:
		return false
	if party_manager.get_party_size() >= PartyManager.MAX_PARTY_SIZE:
		_set_feedback(LocalizationManager.t("UI_PM_PARTY_ADD_FULL"))
		refresh()
		return false

	_current_tab = Tab.PARTY
	_focus_area = FocusArea.CREATE_FORM
	_create_row_idx = 0
	_create_race_idx = 0
	_create_class_idx = 0
	_create_align_idx = 0
	_create_gender_idx = 0
	_sync_create_options()
	if _create_name_edit != null:
		_create_name_edit.text = LocalizationManager.t("UI_PM_CREATE_DEFAULT_NAME", {"num": _create_counter})
	refresh()
	return true


func confirm_create_character(name_override: String = "") -> CharacterData:
	if _is_transition_locked() or party_manager == null:
		return null
	if party_manager.get_party_size() >= PartyManager.MAX_PARTY_SIZE:
		_set_feedback(LocalizationManager.t("UI_PM_PARTY_ADD_FULL"))
		refresh()
		return null

	var db: DataDB = _get_data_db()
	if db == null or not db.is_loaded():
		return null

	_sync_create_options()
	if _create_races.is_empty() or _create_classes.is_empty() or _create_alignments.is_empty() or _create_genders.is_empty():
		_set_feedback(LocalizationManager.t("UI_PM_CREATE_FAIL"))
		refresh()
		return null

	var race_id: String = String(_create_races[_create_race_idx].get("id", ""))
	var class_id: String = String(_create_classes[_create_class_idx].get("id", ""))
	var align_id: String = String(_create_alignments[_create_align_idx].get("id", ""))
	var gender_id: String = String(_create_genders[_create_gender_idx].get("id", ""))

	var raw_name: String = name_override.strip_edges()
	if raw_name.is_empty() and _create_name_edit != null:
		raw_name = _create_name_edit.text.strip_edges()
	if raw_name.is_empty():
		raw_name = LocalizationManager.t("UI_PM_CREATE_DEFAULT_NAME", {"num": _create_counter})

	var new_ch: CharacterData = growth_system.create_character(raw_name, race_id, class_id, align_id, gender_id, db)
	if new_ch == null:
		_set_feedback(LocalizationManager.t("UI_PM_CREATE_FAIL"))
		refresh()
		return null

	if not party_manager.add_member(new_ch):
		_set_feedback(LocalizationManager.t("UI_PM_CREATE_FAIL"))
		refresh()
		return null

	_create_counter += 1
	_release_name_edit_focus()
	_selected_member_idx = party_manager.get_party_size() - 1
	_focus_area = FocusArea.MEMBER_LIST
	_set_feedback(
		LocalizationManager.t("UI_PM_CREATE_OK", {
			"name": new_ch.display_name,
			"race": _get_race_display_name(race_id, db),
			"class_name": _get_class_display_name(class_id, db),
		})
	)
	refresh()
	return new_ch


## --- 통합 입력 처리 ---

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _is_transition_locked():
		return
	if not (event is InputEventKey):
		return

	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	# LineEdit 텍스트 입력 중에는 Enter/Escape로만 포커스 해제
	if _create_name_edit != null and _create_name_edit.has_focus():
		if key_ev.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_create_name_edit.release_focus()
			get_viewport().set_input_as_handled()
		return

	var code: int = key_ev.physical_keycode

	# F1: 디버그 액션 바 토글 (WASD 충돌 없음)
	if code == KEY_F1:
		toggle_debug_bar()
		get_viewport().set_input_as_handled()
		return

	# 숫자 1~3으로 빠른 탭 전환 (생성 폼/스왑 중 제외)
	if _focus_area == FocusArea.MEMBER_LIST or _focus_area == FocusArea.CONTENT:
		if code == KEY_1 or code == KEY_KP_1:
			open_tab(Tab.STATUS)
			get_viewport().set_input_as_handled()
			return
		elif code == KEY_2 or code == KEY_KP_2:
			open_tab(Tab.GROWTH_CLASS)
			get_viewport().set_input_as_handled()
			return
		elif code == KEY_3 or code == KEY_KP_3:
			open_tab(Tab.PARTY)
			get_viewport().set_input_as_handled()
			return

	match _focus_area:
		FocusArea.MEMBER_LIST:
			_handle_member_list_key(code)
		FocusArea.CONTENT:
			_handle_content_key(code)
		FocusArea.PARTY_SWAP:
			_handle_swap_key(code)
		FocusArea.CREATE_FORM:
			_handle_create_form_key(code)


func _handle_member_list_key(code: int) -> void:
	match code:
		KEY_UP, KEY_W:
			_move_member_cursor(-1)
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			_move_member_cursor(1)
			get_viewport().set_input_as_handled()
		KEY_LEFT, KEY_A:
			_cycle_tab(-1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			_cycle_tab(1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			if _get_selected_member() != null and _current_tab != Tab.STATUS:
				_focus_area = FocusArea.CONTENT
				_selected_growth_idx = 0
				_selected_party_action_idx = 0
				refresh()
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			close_panel()
			get_viewport().set_input_as_handled()


func _handle_content_key(code: int) -> void:
	if _current_tab == Tab.GROWTH_CLASS:
		match code:
			KEY_UP, KEY_W:
				if not _growth_entries.is_empty():
					_selected_growth_idx = posmod(_selected_growth_idx - 1, _growth_entries.size())
					refresh()
				get_viewport().set_input_as_handled()
			KEY_DOWN, KEY_S:
				if not _growth_entries.is_empty():
					_selected_growth_idx = posmod(_selected_growth_idx + 1, _growth_entries.size())
					refresh()
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A, KEY_SPACE, KEY_ESCAPE:
				_focus_area = FocusArea.MEMBER_LIST
				refresh()
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				if _selected_growth_idx >= 0 and _selected_growth_idx < _growth_entries.size():
					_execute_growth_entry(_growth_entries[_selected_growth_idx])
				get_viewport().set_input_as_handled()
	elif _current_tab == Tab.PARTY:
		match code:
			KEY_UP, KEY_W:
				if not _party_actions.is_empty():
					_selected_party_action_idx = posmod(_selected_party_action_idx - 1, _party_actions.size())
					refresh()
				get_viewport().set_input_as_handled()
			KEY_DOWN, KEY_S:
				if not _party_actions.is_empty():
					_selected_party_action_idx = posmod(_selected_party_action_idx + 1, _party_actions.size())
					refresh()
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A, KEY_SPACE, KEY_ESCAPE:
				_focus_area = FocusArea.MEMBER_LIST
				refresh()
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				if _selected_party_action_idx >= 0 and _selected_party_action_idx < _party_actions.size():
					_execute_party_action(String(_party_actions[_selected_party_action_idx].get("action", "")))
				get_viewport().set_input_as_handled()
	else:
		if code in [KEY_SPACE, KEY_ESCAPE, KEY_LEFT, KEY_A]:
			_focus_area = FocusArea.MEMBER_LIST
			refresh()
			get_viewport().set_input_as_handled()


func _handle_swap_key(code: int) -> void:
	var count: int = party_manager.get_party_size() if party_manager != null else 0
	match code:
		KEY_UP, KEY_W:
			if count > 0:
				_swap_target_idx = posmod(_swap_target_idx - 1, count)
				refresh()
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			if count > 0:
				_swap_target_idx = posmod(_swap_target_idx + 1, count)
				refresh()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			confirm_swap_with(_swap_target_idx)
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			_swap_source_idx = -1
			_focus_area = FocusArea.CONTENT
			refresh()
			get_viewport().set_input_as_handled()


func _handle_create_form_key(code: int) -> void:
	const TOTAL_ROWS: int = 6 # 0:race, 1:class, 2:align, 3:gender, 4:name, 5:confirm
	match code:
		KEY_UP, KEY_W:
			_create_row_idx = posmod(_create_row_idx - 1, TOTAL_ROWS)
			refresh()
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			_create_row_idx = posmod(_create_row_idx + 1, TOTAL_ROWS)
			refresh()
			get_viewport().set_input_as_handled()
		KEY_LEFT, KEY_A:
			_cycle_create_option(_create_row_idx, -1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			_cycle_create_option(_create_row_idx, 1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			if _create_row_idx == 4 and _create_name_edit != null:
				_create_name_edit.grab_focus()
			elif _create_row_idx == 5:
				confirm_create_character()
			else:
				_create_row_idx = mini(5, _create_row_idx + 1)
				refresh()
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			_focus_area = FocusArea.CONTENT
			refresh()
			get_viewport().set_input_as_handled()


## --- 뷰 갱신 ---

func refresh() -> void:
	if _title_label == null:
		return

	_title_label.text = LocalizationManager.t("UI_PM_TITLE")
	_hint_label.text = LocalizationManager.t("UI_PM_HINT")
	_members_header.text = LocalizationManager.t("UI_GROWTH_MEMBERS")
	_refresh_tab_bar()
	_refresh_debug_bar_texts()

	var members: Array[CharacterData] = party_manager.get_members() if party_manager != null else []
	if members.is_empty():
		_selected_member_idx = -1
	else:
		_selected_member_idx = clampi(_selected_member_idx, 0, members.size() - 1)

	_rebuild_member_list(members)

	_status_container.visible = (_current_tab == Tab.STATUS)
	_growth_container.visible = (_current_tab == Tab.GROWTH_CLASS)
	_party_container.visible = (_current_tab == Tab.PARTY)

	var active_ch: CharacterData = _get_selected_member()
	match _current_tab:
		Tab.STATUS:
			_refresh_status_tab(active_ch)
		Tab.GROWTH_CLASS:
			_refresh_growth_tab(active_ch)
		Tab.PARTY:
			_refresh_party_tab(members)


func _refresh_tab_bar() -> void:
	var tab_keys: Array[String] = ["UI_PM_TAB_STATUS", "UI_PM_TAB_GROWTH", "UI_PM_TAB_PARTY"]
	for i: int in range(mini(_tab_buttons.size(), tab_keys.size())):
		var btn: Button = _tab_buttons[i]
		var active: bool = (i == int(_current_tab))
		btn.text = LocalizationManager.t(tab_keys[i])
		btn.add_theme_stylebox_override(
			"normal",
			_make_style(BORDER_ACTIVE if active else BORDER_NORMAL, ROW_BG_SELECTED if active else ROW_BG_NORMAL)
		)
		btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if active else Color(0.78, 0.82, 0.88))


func _refresh_debug_bar_texts() -> void:
	if _debug_title_label != null:
		_debug_title_label.text = LocalizationManager.t("UI_PM_DEBUG_TITLE")
	if _debug_exp_btn != null:
		_debug_exp_btn.text = LocalizationManager.t("UI_PM_DEBUG_EXP")
	if _debug_drain_btn != null:
		_debug_drain_btn.text = LocalizationManager.t("UI_PM_DEBUG_DRAIN")
	if _debug_life_btn != null:
		_debug_life_btn.text = LocalizationManager.t("UI_PM_DEBUG_LIFE")


func _rebuild_member_list(members: Array[CharacterData]) -> void:
	for child: Node in _members_vbox.get_children():
		_members_vbox.remove_child(child)
		child.queue_free()

	var db: DataDB = _get_data_db()
	var is_col_active: bool = (_focus_area == FocusArea.MEMBER_LIST)

	for i: int in range(members.size()):
		var ch: CharacterData = members[i]
		var row_tag: String = LocalizationManager.t(
			"UI_PM_ROW_FRONT" if (party_manager != null and party_manager.is_front_row(i)) else "UI_PM_ROW_BACK"
		)
		var cls_name: String = _get_class_display_name(ch.class_id, db)
		var dead_tag: String = (" " + LocalizationManager.t("UI_STATUS_DEAD")) if not ch.is_alive() else ""
		var selected: bool = (i == _selected_member_idx)
		var prefix: String = "▶ " if (selected and is_col_active) else ("• " if selected else "   ")

		var btn: Button = Button.new()
		btn.text = "%s%s %s Lv.%d [%s] BP:%d%s" % [prefix, row_tag, ch.display_name, ch.level, cls_name, ch.unspent_bp, dead_tag]
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_stylebox_override(
			"normal",
			_make_style(
				BORDER_ACTIVE if (selected and is_col_active) else BORDER_NORMAL,
				ROW_BG_SELECTED if selected else ROW_BG_NORMAL
			)
		)
		if not ch.is_alive():
			btn.add_theme_color_override("font_color", Color(1.0, 0.48, 0.48))
		else:
			btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if selected else Color(0.90, 0.92, 0.96))

		var idx_capture: int = i
		btn.pressed.connect(func() -> void:
			if _is_transition_locked():
				return
			_selected_member_idx = idx_capture
			if _focus_area == FocusArea.PARTY_SWAP:
				confirm_swap_with(idx_capture)
				return
			_selected_growth_idx = 0
			refresh()
		)
		_members_vbox.add_child(btn)


func _refresh_status_tab(ch: CharacterData) -> void:
	_status_basic_header.text = LocalizationManager.t("UI_PM_STATUS_BASIC")
	_status_stats_header.text = LocalizationManager.t("UI_PM_STATUS_STATS_HEADER")
	_status_spells_header.text = LocalizationManager.t("UI_PM_STATUS_SPELLS_HEADER")

	for child: Node in _status_stats_grid.get_children():
		_status_stats_grid.remove_child(child)
		child.queue_free()

	if ch == null:
		_status_identity_label.text = ""
		_status_lv_exp_label.text = ""
		_status_hp_life_label.text = ""
		_status_meta_label.text = ""
		_status_class_hist_label.text = ""
		_status_spells_label.text = ""
		return

	var db: DataDB = _get_data_db()
	var race_name: String = _get_race_display_name(ch.race_id, db)
	var cls_name: String = _get_class_display_name(ch.class_id, db)
	var cls_def: Dictionary = db.get_class_def(ch.class_id) if (db != null and db.is_loaded()) else {}
	var tier_tag: String = String(cls_def.get("tier_tag", "basic"))
	var next_exp: int = growth_system.get_required_exp_for_level(ch.level + 1, ch.race_id, ch.class_id, db)
	var life_text: String = LocalizationManager.t("UI_STATUS_ALIVE" if ch.is_alive() else "UI_STATUS_DEAD")
	var align_name: String = _get_alignment_display_name(ch.alignment_id, db)
	var gender_name: String = _get_gender_display_name(ch.gender_id, db)

	# 태그 병합 (캐릭터 태그 + 종족 태그)
	var tag_list: PackedStringArray = PackedStringArray()
	var seen_tags: Dictionary = {}
	for t: String in ch.tags:
		if not seen_tags.has(t):
			seen_tags[t] = true
			tag_list.append(t)
	if db != null and db.is_loaded():
		var race_def: Dictionary = db.get_race(ch.race_id)
		var r_tags: Variant = race_def.get("tags", [])
		if r_tags is Array:
			for rt: Variant in (r_tags as Array):
				var rt_s: String = String(rt)
				if not rt_s.is_empty() and not seen_tags.has(rt_s):
					seen_tags[rt_s] = true
					tag_list.append(rt_s)
	var tags_str: String = ", ".join(tag_list) if not tag_list.is_empty() else LocalizationManager.t("UI_PM_NONE")

	_status_identity_label.text = "%s — %s" % [
		ch.display_name,
		LocalizationManager.t("UI_PM_STATUS_IDENTITY", {
			"race": race_name,
			"class_name": cls_name,
			"tier": tier_tag,
		}),
	]
	_status_lv_exp_label.text = LocalizationManager.t("UI_PM_STATUS_LV_EXP", {
		"level": ch.level,
		"exp": ch.exp,
		"next_exp": next_exp,
		"bp": ch.unspent_bp,
	})
	_status_hp_life_label.text = LocalizationManager.t("UI_PM_STATUS_HP_LIFE", {
		"hp": ch.chp,
		"mhp": ch.mhp,
		"life": life_text,
	})
	_status_meta_label.text = LocalizationManager.t("UI_PM_STATUS_META", {
		"alignment": align_name,
		"gender": gender_name,
		"tags": tags_str,
	})
	if ch.is_innocent():
		_status_class_hist_label.text = LocalizationManager.t("UI_PM_STATUS_INNOCENT")
	else:
		_status_class_hist_label.text = LocalizationManager.t("UI_PM_STATUS_CHANGES", {"count": ch.class_change_count})

	# 6축 스탯 (현재 / 종족 상한)
	for stat_id: String in CharacterData.STAT_KEYS:
		var lbl: Label = Label.new()
		lbl.text = "%s: %d / %d" % [stat_id.to_upper(), ch.get_stat(stat_id), ch.get_stat_cap(stat_id, db)]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 0.98))
		_status_stats_grid.add_child(lbl)

	# 계통별 1~7단계 주문 슬롯 요약
	if ch.spell_slots.is_empty():
		_status_spells_label.text = LocalizationManager.t("UI_PM_NONE")
	else:
		var school_lines: PackedStringArray = PackedStringArray()
		var school_keys: Array = ch.spell_slots.keys()
		school_keys.sort()
		for sk_raw: Variant in school_keys:
			var school_id: String = String(sk_raw)
			var tier_parts: PackedStringArray = PackedStringArray()
			for tier: int in range(1, CharacterData.MAX_SPELL_TIER + 1):
				var slot: Dictionary = ch.get_spell_slot(school_id, tier)
				tier_parts.append("T%d:%d/%d" % [tier, int(slot.get("current", 0)), int(slot.get("max", 0))])
			school_lines.append("[%s] %s" % [school_id.to_upper(), "  ".join(tier_parts)])
		_status_spells_label.text = "\n".join(school_lines)


func _refresh_growth_tab(ch: CharacterData) -> void:
	_growth_entries.clear()
	for child: Node in _growth_stats_vbox.get_children():
		_growth_stats_vbox.remove_child(child)
		child.queue_free()
	for child: Node in _growth_classes_vbox.get_children():
		_growth_classes_vbox.remove_child(child)
		child.queue_free()

	if ch == null:
		_growth_stats_header.text = ""
		_growth_class_header.text = ""
		_growth_preview_label.text = ""
		return

	var db: DataDB = _get_data_db()
	_growth_stats_header.text = LocalizationManager.t("UI_GROWTH_STATS_HEADER", {"bp": ch.unspent_bp})
	_growth_class_header.text = LocalizationManager.t("UI_GROWTH_CLASS_HEADER", {
		"class_name": _get_class_display_name(ch.class_id, db),
		"count": ch.class_change_count,
	})

	var idx: int = 0
	var is_col_active: bool = (_focus_area == FocusArea.CONTENT)

	for stat_id: String in CharacterData.STAT_KEYS:
		var cur_val: int = ch.get_stat(stat_id)
		var cap_val: int = ch.get_stat_cap(stat_id, db)
		var at_cap: bool = cur_val >= cap_val
		var can_alloc: bool = (ch.unspent_bp > 0) and (not at_cap)
		var entry: Dictionary = {"kind": "stat", "stat_id": stat_id, "enabled": can_alloc}
		_growth_entries.append(entry)

		var row_key: String = "UI_GROWTH_STAT_MAX" if at_cap else "UI_GROWTH_STAT_ROW"
		var row_text: String = LocalizationManager.t(row_key, {
			"stat": stat_id.to_upper(),
			"value": cur_val,
			"cap": cap_val,
		})
		_growth_stats_vbox.add_child(_create_growth_row_button(idx, row_text, can_alloc, is_col_active, entry))
		idx += 1

	if db != null and db.is_loaded():
		var all_classes: Array[Dictionary] = db.get_all_classes()
		all_classes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return String(a.get("id", "")) < String(b.get("id", ""))
		)
		for cls_def: Dictionary in all_classes:
			var cls_id: String = String(cls_def.get("id", ""))
			var cls_name: String = _get_class_display_name(cls_id, db)
			var tier_tag: String = String(cls_def.get("tier_tag", "basic"))
			var check: Dictionary = class_change_system.can_change_class(ch, cls_id, db)
			var ok: bool = bool(check.get("ok", false))
			var reasons: Array = check.get("reasons", []) as Array

			var row_text: String
			if ch.class_id == cls_id:
				row_text = LocalizationManager.t("UI_GROWTH_CLASS_CURRENT", {"class_name": cls_name, "tier": tier_tag})
			elif ok:
				row_text = LocalizationManager.t("UI_GROWTH_CLASS_AVAIL", {"class_name": cls_name, "tier": tier_tag})
			else:
				row_text = LocalizationManager.t("UI_GROWTH_CLASS_LOCKED", {
					"class_name": cls_name,
					"tier": tier_tag,
					"reason": _format_reasons(reasons),
				})

			var entry: Dictionary = {"kind": "class", "class_id": cls_id, "enabled": ok}
			_growth_entries.append(entry)
			_growth_classes_vbox.add_child(_create_growth_row_button(idx, row_text, ok, is_col_active, entry))
			idx += 1

	if not _growth_entries.is_empty():
		_selected_growth_idx = clampi(_selected_growth_idx, 0, _growth_entries.size() - 1)
		var sel: Dictionary = _growth_entries[_selected_growth_idx]
		if String(sel.get("kind", "")) == "class":
			_growth_preview_label.text = LocalizationManager.t("UI_PM_CLASS_PREVIEW", {
				"mhp": ch.mhp,
				"cur": ch.class_change_count,
				"next": ch.class_change_count + 1,
			})
			_growth_preview_label.visible = true
		else:
			_growth_preview_label.visible = false
	else:
		_growth_preview_label.visible = false


func _create_growth_row_button(
	row_idx: int,
	text_body: String,
	actionable: bool,
	is_col_active: bool,
	entry: Dictionary
) -> Button:
	var selected: bool = is_col_active and (row_idx == _selected_growth_idx)
	var btn: Button = Button.new()
	btn.text = ("▶ " if selected else "   ") + text_body
	btn.custom_minimum_size = Vector2(0.0, 32.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_stylebox_override(
		"normal",
		_make_style(BORDER_ACTIVE if selected else BORDER_NORMAL, ROW_BG_SELECTED if selected else ROW_BG_NORMAL)
	)
	btn.add_theme_color_override(
		"font_color",
		Color(1.0, 0.94, 0.72) if selected else (Color(0.92, 0.95, 0.98) if actionable else Color(0.56, 0.60, 0.68))
	)
	var idx_capture: int = row_idx
	var entry_capture: Dictionary = entry
	btn.pressed.connect(func() -> void:
		if _is_transition_locked():
			return
		_focus_area = FocusArea.CONTENT
		_selected_growth_idx = idx_capture
		_execute_growth_entry(entry_capture)
	)
	return btn


func _execute_growth_entry(entry: Dictionary) -> void:
	var ch: CharacterData = _get_selected_member()
	var db: DataDB = _get_data_db()
	if ch == null or db == null:
		return

	var kind: String = String(entry.get("kind", ""))
	if kind == "stat":
		var stat_id: String = String(entry.get("stat_id", ""))
		if growth_system.allocate_bp(ch, stat_id, 1, db):
			_set_feedback(
				LocalizationManager.t("UI_GROWTH_BP_ALLOC_OK", {
					"name": ch.display_name,
					"stat": stat_id.to_upper(),
					"value": ch.get_stat(stat_id),
				})
			)
			_notify_party_changed_and_refresh()
		else:
			_set_feedback(LocalizationManager.t("UI_GROWTH_BP_ALLOC_FAIL"))
			refresh()
	elif kind == "class":
		var target_class_id: String = String(entry.get("class_id", ""))
		var check: Dictionary = class_change_system.can_change_class(ch, target_class_id, db)
		if bool(check.get("ok", false)) and class_change_system.change_class(ch, target_class_id, db):
			_set_feedback(
				LocalizationManager.t("UI_GROWTH_CLASS_OK", {
					"name": ch.display_name,
					"class_name": _get_class_display_name(target_class_id, db),
				})
			)
			_notify_party_changed_and_refresh()
		else:
			_set_feedback(
				LocalizationManager.t("UI_GROWTH_CLASS_FAIL", {
					"reason": _format_reasons(check.get("reasons", []) as Array),
				})
			)
			refresh()


func _refresh_party_tab(members: Array[CharacterData]) -> void:
	var count: int = members.size()
	_party_header.text = LocalizationManager.t("UI_PM_PARTY_HEADER", {
		"count": count,
		"max": PartyManager.MAX_PARTY_SIZE,
	})

	_party_actions.clear()
	for child: Node in _party_actions_vbox.get_children():
		_party_actions_vbox.remove_child(child)
		child.queue_free()

	var can_swap: bool = count >= 2
	var can_remove: bool = count > PartyManager.MIN_PARTY_SIZE
	var can_add: bool = count < PartyManager.MAX_PARTY_SIZE

	_party_actions.append({
		"action": "swap",
		"label": LocalizationManager.t("UI_PM_PARTY_SWAP"),
		"enabled": can_swap,
	})
	_party_actions.append({
		"action": "remove",
		"label": LocalizationManager.t("UI_PM_PARTY_REMOVE" if can_remove else "UI_PM_PARTY_REMOVE_LOCKED"),
		"enabled": can_remove,
	})
	_party_actions.append({
		"action": "add",
		"label": LocalizationManager.t("UI_PM_PARTY_ADD" if can_add else "UI_PM_PARTY_ADD_FULL"),
		"enabled": can_add,
	})

	_selected_party_action_idx = clampi(_selected_party_action_idx, 0, _party_actions.size() - 1)
	var is_col_active: bool = (_focus_area == FocusArea.CONTENT)

	for i: int in range(_party_actions.size()):
		var act: Dictionary = _party_actions[i]
		var selected: bool = is_col_active and (i == _selected_party_action_idx)
		var enabled: bool = bool(act["enabled"])
		var btn: Button = Button.new()
		btn.text = ("▶ " if selected else "   ") + String(act["label"])
		btn.custom_minimum_size = Vector2(0.0, 38.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_stylebox_override(
			"normal",
			_make_style(BORDER_ACTIVE if selected else BORDER_NORMAL, ROW_BG_SELECTED if selected else ROW_BG_NORMAL)
		)
		btn.add_theme_color_override(
			"font_color",
			Color(1.0, 0.94, 0.72) if selected else (Color(0.92, 0.95, 0.98) if enabled else Color(0.55, 0.58, 0.65))
		)
		var idx_capture: int = i
		var action_name: String = String(act["action"])
		btn.pressed.connect(func() -> void:
			if _is_transition_locked():
				return
			_focus_area = FocusArea.CONTENT
			_selected_party_action_idx = idx_capture
			_execute_party_action(action_name)
		)
		_party_actions_vbox.add_child(btn)

	# 스왑 서브패널 갱신
	_party_swap_panel.visible = (_focus_area == FocusArea.PARTY_SWAP)
	if _party_swap_panel.visible and _swap_source_idx >= 0 and _swap_source_idx < count:
		_party_swap_prompt.text = LocalizationManager.t("UI_PM_PARTY_SWAP_PROMPT", {
			"name": members[_swap_source_idx].display_name,
		})
		for child: Node in _party_swap_vbox.get_children():
			_party_swap_vbox.remove_child(child)
			child.queue_free()
		_swap_target_idx = clampi(_swap_target_idx, 0, count - 1)
		for i: int in range(count):
			var row_tag: String = LocalizationManager.t(
				"UI_PM_ROW_FRONT" if party_manager.is_front_row(i) else "UI_PM_ROW_BACK"
			)
			var is_sel: bool = (i == _swap_target_idx)
			var slot_btn: Button = Button.new()
			slot_btn.text = "%s%d. %s %s" % [("▶ " if is_sel else "   "), i + 1, row_tag, members[i].display_name]
			slot_btn.custom_minimum_size = Vector2(0.0, 32.0)
			slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			slot_btn.focus_mode = Control.FOCUS_NONE
			slot_btn.add_theme_stylebox_override(
				"normal",
				_make_style(BORDER_ACTIVE if is_sel else BORDER_NORMAL, ROW_BG_SELECTED if is_sel else ROW_BG_NORMAL)
			)
			var target_capture: int = i
			slot_btn.pressed.connect(func() -> void: confirm_swap_with(target_capture))
			_party_swap_vbox.add_child(slot_btn)

	# 신규 캐릭터 생성 서브패널 갱신
	_create_panel.visible = (_focus_area == FocusArea.CREATE_FORM)
	if _create_panel.visible:
		_refresh_create_form()


func _execute_party_action(action_name: String) -> void:
	match action_name:
		"swap":
			start_swap_mode()
		"remove":
			remove_selected_member()
		"add":
			open_create_form()


func _sync_create_options() -> void:
	var db: DataDB = _get_data_db()
	if db == null or not db.is_loaded():
		_create_races.clear()
		_create_classes.clear()
		_create_alignments.clear()
		_create_genders.clear()
		return

	_create_races = db.get_all_races()
	_create_races.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.get("id", "")) < String(b.get("id", "")))
	if _create_races.is_empty():
		return
	_create_race_idx = clampi(_create_race_idx, 0, _create_races.size() - 1)
	var sel_race: Dictionary = _create_races[_create_race_idx]
	var race_stats: Dictionary = sel_race.get("base_stats", {}) as Dictionary
	var race_tags: Array = sel_race.get("tags", []) as Array

	# 해당 종족의 초기 스탯/태그로 생성 가능한 직업 필터링
	_create_classes.clear()
	var all_classes: Array[Dictionary] = db.get_all_classes()
	all_classes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.get("id", "")) < String(b.get("id", "")))
	for cls_def: Dictionary in all_classes:
		var eligible: bool = true
		for req_t: Variant in (cls_def.get("required_tags", []) as Array):
			if not race_tags.has(String(req_t)):
				eligible = false
				break
		if eligible and String(cls_def.get("tier_tag", "basic")) == "advanced":
			var req_s: Dictionary = cls_def.get("req_stats", {}) as Dictionary
			for k: Variant in req_s.keys():
				if int(race_stats.get(String(k), 0)) < int(req_s[k]):
					eligible = false
					break
		if eligible:
			_create_classes.append(cls_def)

	if _create_classes.is_empty():
		return
	_create_class_idx = clampi(_create_class_idx, 0, _create_classes.size() - 1)
	var sel_cls: Dictionary = _create_classes[_create_class_idx]

	var allowed_aligns: Array = sel_cls.get("allowed_alignments", ["all"]) as Array
	_create_alignments.clear()
	var all_aligns: Array[Dictionary] = db.get_all_alignments()
	all_aligns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.get("id", "")) < String(b.get("id", "")))
	for al: Dictionary in all_aligns:
		var aid: String = String(al.get("id", ""))
		if allowed_aligns.has("all") or allowed_aligns.has(aid):
			_create_alignments.append(al)
	if not _create_alignments.is_empty():
		_create_align_idx = clampi(_create_align_idx, 0, _create_alignments.size() - 1)

	var allowed_genders: Array = sel_cls.get("allowed_genders", ["all"]) as Array
	_create_genders.clear()
	var all_genders: Array[Dictionary] = db.get_all_genders()
	all_genders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.get("id", "")) < String(b.get("id", "")))
	for gd: Dictionary in all_genders:
		var gid: String = String(gd.get("id", ""))
		if allowed_genders.has("all") or allowed_genders.has(gid):
			_create_genders.append(gd)
	if not _create_genders.is_empty():
		_create_gender_idx = clampi(_create_gender_idx, 0, _create_genders.size() - 1)


func _cycle_create_option(row_idx: int, step: int) -> void:
	match row_idx:
		0:
			if not _create_races.is_empty():
				_create_race_idx = posmod(_create_race_idx + step, _create_races.size())
				_sync_create_options()
		1:
			if not _create_classes.is_empty():
				_create_class_idx = posmod(_create_class_idx + step, _create_classes.size())
				_sync_create_options()
		2:
			if not _create_alignments.is_empty():
				_create_align_idx = posmod(_create_align_idx + step, _create_alignments.size())
		3:
			if not _create_genders.is_empty():
				_create_gender_idx = posmod(_create_gender_idx + step, _create_genders.size())
	refresh()


func _refresh_create_form() -> void:
	_sync_create_options()
	var db: DataDB = _get_data_db()
	_create_header.text = LocalizationManager.t("UI_PM_CREATE_HEADER")
	_create_name_label.text = LocalizationManager.t("UI_PM_CREATE_NAME_LABEL")

	var race_label: String = ""
	var stats_preview: String = ""
	if not _create_races.is_empty():
		var r: Dictionary = _create_races[_create_race_idx]
		race_label = _get_race_display_name(String(r.get("id", "")), db)
		var bs: Dictionary = r.get("base_stats", {}) as Dictionary
		var stat_parts: PackedStringArray = PackedStringArray()
		for k: String in CharacterData.STAT_KEYS:
			stat_parts.append("%s:%d" % [k.to_upper(), int(bs.get(k, 0))])
		stats_preview = " ".join(stat_parts)

	var cls_label: String = ""
	var cls_tier: String = "basic"
	if not _create_classes.is_empty():
		var c: Dictionary = _create_classes[_create_class_idx]
		cls_label = _get_class_display_name(String(c.get("id", "")), db)
		cls_tier = String(c.get("tier_tag", "basic"))

	var align_label: String = _get_alignment_display_name(
		String(_create_alignments[_create_align_idx].get("id", "")) if not _create_alignments.is_empty() else "",
		db
	)
	var gender_label: String = _get_gender_display_name(
		String(_create_genders[_create_gender_idx].get("id", "")) if not _create_genders.is_empty() else "",
		db
	)

	_apply_create_row_style(_create_race_btn, 0, LocalizationManager.t("UI_PM_CREATE_RACE", {"value": race_label}))
	_apply_create_row_style(_create_class_btn, 1, LocalizationManager.t("UI_PM_CREATE_CLASS", {"value": cls_label, "tier": cls_tier}))
	_apply_create_row_style(_create_align_btn, 2, LocalizationManager.t("UI_PM_CREATE_ALIGNMENT", {"value": align_label}))
	_apply_create_row_style(_create_gender_btn, 3, LocalizationManager.t("UI_PM_CREATE_GENDER", {"value": gender_label}))
	_create_preview_label.text = LocalizationManager.t("UI_PM_CREATE_PREVIEW", {"stats": stats_preview})
	_apply_create_row_style(_create_confirm_btn, 5, LocalizationManager.t("UI_PM_CREATE_CONFIRM"))


func _apply_create_row_style(btn: Button, row_idx: int, label_text: String) -> void:
	var sel: bool = (_focus_area == FocusArea.CREATE_FORM and _create_row_idx == row_idx)
	btn.text = ("▶ " if sel else "   ") + label_text
	btn.add_theme_stylebox_override(
		"normal",
		_make_style(BORDER_ACTIVE if sel else BORDER_NORMAL, ROW_BG_SELECTED if sel else ROW_BG_NORMAL)
	)
	btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if sel else Color(0.90, 0.93, 0.97))


## --- 헬퍼 및 유틸 ---

func _cycle_tab(step: int) -> void:
	var next_idx: int = posmod(int(_current_tab) + step, 3)
	open_tab(next_idx as Tab)


func _move_member_cursor(step: int) -> void:
	if party_manager == null or party_manager.get_party_size() <= 0:
		return
	_selected_member_idx = posmod(_selected_member_idx + step, party_manager.get_party_size())
	_selected_growth_idx = 0
	refresh()


func _notify_party_changed_and_refresh() -> void:
	if party_manager != null:
		party_manager.party_updated.emit()
	refresh()


func _is_transition_locked() -> bool:
	return game_state != null and game_state.is_transitioning


func _get_data_db() -> DataDB:
	return game_state.data_db if game_state != null else null


func _get_selected_member() -> CharacterData:
	if party_manager == null:
		return null
	var members: Array[CharacterData] = party_manager.get_members()
	if _selected_member_idx < 0 or _selected_member_idx >= members.size():
		return null
	return members[_selected_member_idx]


func _on_locale_changed(_new_locale: String) -> void:
	if visible:
		refresh()


func _release_name_edit_focus() -> void:
	if _create_name_edit != null and _create_name_edit.has_focus():
		_create_name_edit.release_focus()


func _set_feedback(text: String) -> void:
	if _feedback_label != null:
		_feedback_label.text = text


func _get_race_display_name(race_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_race(race_id)
		var k: String = String(d.get("name_key", ""))
		if not k.is_empty():
			return LocalizationManager.t(k)
	return race_id


func _get_class_display_name(cls_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_class_def(cls_id)
		var k: String = String(d.get("name_key", ""))
		if not k.is_empty():
			return LocalizationManager.t(k)
	return cls_id


func _get_alignment_display_name(align_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_alignment(align_id)
		var k: String = String(d.get("name_key", ""))
		if not k.is_empty():
			return LocalizationManager.t(k)
	return align_id


func _get_gender_display_name(gender_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_gender(gender_id)
		var k: String = String(d.get("name_key", ""))
		if not k.is_empty():
			return LocalizationManager.t(k)
	return gender_id


func _format_reasons(reasons: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for raw: Variant in reasons:
		var r: String = String(raw)
		if r == "same_class":
			parts.append(LocalizationManager.t("UI_GROWTH_REASON_SAME"))
		elif r.begins_with("alignment:"):
			parts.append(LocalizationManager.t("UI_GROWTH_REASON_ALIGN"))
		elif r.begins_with("gender:"):
			parts.append(LocalizationManager.t("UI_GROWTH_REASON_GENDER"))
		elif r.begins_with("tag:"):
			parts.append(LocalizationManager.t("UI_GROWTH_REASON_TAG", {"tag": r.substr(4)}))
		elif r.begins_with("stat:"):
			var segs: PackedStringArray = r.split(":")
			if segs.size() >= 3:
				var pair: PackedStringArray = segs[2].split("/")
				if pair.size() >= 2:
					parts.append(
						LocalizationManager.t("UI_GROWTH_REASON_STAT", {
							"stat": segs[1],
							"cur": pair[0],
							"req": pair[1],
						})
					)
					continue
			parts.append(r)
		else:
			parts.append(r)
	return ", ".join(parts)


## --- 코드 기반 UI 레이아웃 구축 ---

func _build_layout() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = BACKDROP_COLOR
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var outer_margin: MarginContainer = MarginContainer.new()
	outer_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 36)
	outer_margin.add_theme_constant_override("margin_right", 36)
	outer_margin.add_theme_constant_override("margin_top", 24)
	outer_margin.add_theme_constant_override("margin_bottom", 24)
	add_child(outer_margin)

	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _make_style(BORDER_ACTIVE, PANEL_BG))
	outer_margin.add_child(frame)

	var inner_margin: MarginContainer = MarginContainer.new()
	inner_margin.add_theme_constant_override("margin_left", 18)
	inner_margin.add_theme_constant_override("margin_right", 18)
	inner_margin.add_theme_constant_override("margin_top", 14)
	inner_margin.add_theme_constant_override("margin_bottom", 14)
	frame.add_child(inner_margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	inner_margin.add_child(root_vbox)

	# 1. 상단 헤더 (제목 + 3탭 바)
	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header_hbox)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68))
	header_hbox.add_child(_title_label)

	var tab_hbox: HBoxContainer = HBoxContainer.new()
	tab_hbox.add_theme_constant_override("separation", 8)
	header_hbox.add_child(tab_hbox)

	_tab_buttons.clear()
	for t_idx: int in range(3):
		var tab_btn: Button = Button.new()
		tab_btn.custom_minimum_size = Vector2(138.0, 36.0)
		tab_btn.focus_mode = Control.FOCUS_NONE
		tab_btn.add_theme_font_size_override("font_size", 14)
		var captured_tab: int = t_idx
		tab_btn.pressed.connect(func() -> void: open_tab(captured_tab as Tab))
		tab_hbox.add_child(tab_btn)
		_tab_buttons.append(tab_btn)

	# 2. 중앙 2열 (좌: 1~6인 파티원 셀렉터 / 우: 탭별 콘텐츠)
	var body_hbox: HBoxContainer = HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 16)
	root_vbox.add_child(body_hbox)

	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(330.0, 0.0)
	left_panel.add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL, SECTION_BG))
	body_hbox.add_child(left_panel)

	var left_margin: MarginContainer = MarginContainer.new()
	left_margin.add_theme_constant_override("margin_left", 10)
	left_margin.add_theme_constant_override("margin_right", 10)
	left_margin.add_theme_constant_override("margin_top", 10)
	left_margin.add_theme_constant_override("margin_bottom", 10)
	left_panel.add_child(left_margin)

	var left_vbox: VBoxContainer = VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 6)
	left_margin.add_child(left_vbox)

	_members_header = Label.new()
	_members_header.add_theme_font_size_override("font_size", 15)
	_members_header.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	left_vbox.add_child(_members_header)

	_members_vbox = VBoxContainer.new()
	_members_vbox.add_theme_constant_override("separation", 6)
	left_vbox.add_child(_members_vbox)

	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL, SECTION_BG))
	body_hbox.add_child(right_panel)

	var right_margin: MarginContainer = MarginContainer.new()
	right_margin.add_theme_constant_override("margin_left", 14)
	right_margin.add_theme_constant_override("margin_right", 14)
	right_margin.add_theme_constant_override("margin_top", 12)
	right_margin.add_theme_constant_override("margin_bottom", 12)
	right_panel.add_child(right_margin)

	var right_stack: VBoxContainer = VBoxContainer.new()
	right_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_margin.add_child(right_stack)

	_build_status_tab(right_stack)
	_build_growth_tab(right_stack)
	_build_party_tab(right_stack)

	# 3. 피드백 바
	_feedback_label = Label.new()
	_feedback_label.custom_minimum_size = Vector2(0.0, 24.0)
	_feedback_label.add_theme_font_size_override("font_size", 14)
	_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.96, 0.78))
	root_vbox.add_child(_feedback_label)

	# 4. F1 디버그 액션 바 (기본 숨김)
	_debug_bar = PanelContainer.new()
	_debug_bar.name = "DebugActionBar"
	_debug_bar.visible = false
	_debug_bar.add_theme_stylebox_override("panel", _make_style(BORDER_DEBUG, DEBUG_BG))
	root_vbox.add_child(_debug_bar)

	var dbg_margin: MarginContainer = MarginContainer.new()
	dbg_margin.add_theme_constant_override("margin_left", 12)
	dbg_margin.add_theme_constant_override("margin_right", 12)
	dbg_margin.add_theme_constant_override("margin_top", 6)
	dbg_margin.add_theme_constant_override("margin_bottom", 6)
	_debug_bar.add_child(dbg_margin)

	var dbg_hbox: HBoxContainer = HBoxContainer.new()
	dbg_hbox.add_theme_constant_override("separation", 10)
	dbg_margin.add_child(dbg_hbox)

	_debug_title_label = Label.new()
	_debug_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_debug_title_label.add_theme_font_size_override("font_size", 14)
	_debug_title_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.56))
	dbg_hbox.add_child(_debug_title_label)

	_debug_exp_btn = _create_debug_button()
	_debug_exp_btn.pressed.connect(func() -> void: debug_add_exp(1000))
	dbg_hbox.add_child(_debug_exp_btn)

	_debug_drain_btn = _create_debug_button()
	_debug_drain_btn.pressed.connect(func() -> void: debug_drain_level(1))
	dbg_hbox.add_child(_debug_drain_btn)

	_debug_life_btn = _create_debug_button()
	_debug_life_btn.pressed.connect(func() -> void: debug_toggle_life_state())
	dbg_hbox.add_child(_debug_life_btn)

	# 5. 하단 조작 안내 푸터
	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(0.74, 0.80, 0.88))
	root_vbox.add_child(_hint_label)


func _build_status_tab(parent_box: VBoxContainer) -> void:
	_status_container = VBoxContainer.new()
	_status_container.name = "StatusTab"
	_status_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status_container.add_theme_constant_override("separation", 8)
	parent_box.add_child(_status_container)

	_status_basic_header = _make_section_label(Color(1.0, 0.90, 0.60))
	_status_container.add_child(_status_basic_header)

	_status_identity_label = _make_info_label(16, Color(0.98, 0.96, 0.90))
	_status_container.add_child(_status_identity_label)
	_status_lv_exp_label = _make_info_label(15, Color(0.76, 0.90, 1.0))
	_status_container.add_child(_status_lv_exp_label)
	_status_hp_life_label = _make_info_label(15, Color(0.80, 0.96, 0.82))
	_status_container.add_child(_status_hp_life_label)
	_status_meta_label = _make_info_label(14, Color(0.86, 0.88, 0.94))
	_status_container.add_child(_status_meta_label)
	_status_class_hist_label = _make_info_label(14, Color(0.94, 0.86, 0.66))
	_status_container.add_child(_status_class_hist_label)

	_status_container.add_child(HSeparator.new())
	_status_stats_header = _make_section_label(Color(0.68, 0.92, 1.0))
	_status_container.add_child(_status_stats_header)

	_status_stats_grid = GridContainer.new()
	_status_stats_grid.columns = 3
	_status_stats_grid.add_theme_constant_override("h_separation", 20)
	_status_stats_grid.add_theme_constant_override("v_separation", 6)
	_status_container.add_child(_status_stats_grid)

	_status_container.add_child(HSeparator.new())
	_status_spells_header = _make_section_label(Color(0.80, 0.76, 1.0))
	_status_container.add_child(_status_spells_header)

	_status_spells_label = _make_info_label(14, Color(0.86, 0.88, 0.96))
	_status_spells_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_container.add_child(_status_spells_label)


func _build_growth_tab(parent_box: VBoxContainer) -> void:
	_growth_container = VBoxContainer.new()
	_growth_container.name = "GrowthClassTab"
	_growth_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_growth_container.add_theme_constant_override("separation", 6)
	_growth_container.visible = false
	parent_box.add_child(_growth_container)

	_growth_stats_header = _make_section_label(Color(0.68, 0.92, 1.0))
	_growth_container.add_child(_growth_stats_header)

	_growth_stats_vbox = VBoxContainer.new()
	_growth_stats_vbox.add_theme_constant_override("separation", 4)
	_growth_container.add_child(_growth_stats_vbox)

	_growth_class_header = _make_section_label(Color(1.0, 0.86, 0.56))
	_growth_container.add_child(_growth_class_header)

	_growth_classes_vbox = VBoxContainer.new()
	_growth_classes_vbox.add_theme_constant_override("separation", 4)
	_growth_container.add_child(_growth_classes_vbox)

	_growth_preview_label = _make_info_label(13, Color(1.0, 0.92, 0.64))
	_growth_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_growth_preview_label.visible = false
	_growth_container.add_child(_growth_preview_label)


func _build_party_tab(parent_box: VBoxContainer) -> void:
	_party_container = VBoxContainer.new()
	_party_container.name = "PartyTab"
	_party_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_container.add_theme_constant_override("separation", 8)
	_party_container.visible = false
	parent_box.add_child(_party_container)

	_party_header = _make_section_label(Color(1.0, 0.90, 0.60))
	_party_container.add_child(_party_header)

	_party_actions_vbox = VBoxContainer.new()
	_party_actions_vbox.add_theme_constant_override("separation", 6)
	_party_container.add_child(_party_actions_vbox)

	# 순서 교체 서브패널
	_party_swap_panel = PanelContainer.new()
	_party_swap_panel.visible = false
	_party_swap_panel.add_theme_stylebox_override("panel", _make_style(BORDER_ACTIVE, PANEL_BG))
	_party_container.add_child(_party_swap_panel)

	var swap_margin: MarginContainer = MarginContainer.new()
	swap_margin.add_theme_constant_override("margin_left", 10)
	swap_margin.add_theme_constant_override("margin_right", 10)
	swap_margin.add_theme_constant_override("margin_top", 8)
	swap_margin.add_theme_constant_override("margin_bottom", 8)
	_party_swap_panel.add_child(swap_margin)

	var swap_outer: VBoxContainer = VBoxContainer.new()
	swap_outer.add_theme_constant_override("separation", 6)
	swap_margin.add_child(swap_outer)

	_party_swap_prompt = _make_info_label(14, Color(1.0, 0.90, 0.62))
	swap_outer.add_child(_party_swap_prompt)

	_party_swap_vbox = VBoxContainer.new()
	_party_swap_vbox.add_theme_constant_override("separation", 4)
	swap_outer.add_child(_party_swap_vbox)

	# 신규 캐릭터 생성 서브패널
	_create_panel = PanelContainer.new()
	_create_panel.visible = false
	_create_panel.add_theme_stylebox_override("panel", _make_style(BORDER_ACTIVE, PANEL_BG))
	_party_container.add_child(_create_panel)

	var cr_margin: MarginContainer = MarginContainer.new()
	cr_margin.add_theme_constant_override("margin_left", 12)
	cr_margin.add_theme_constant_override("margin_right", 12)
	cr_margin.add_theme_constant_override("margin_top", 10)
	cr_margin.add_theme_constant_override("margin_bottom", 10)
	_create_panel.add_child(cr_margin)

	var cr_vbox: VBoxContainer = VBoxContainer.new()
	cr_vbox.add_theme_constant_override("separation", 6)
	cr_margin.add_child(cr_vbox)

	_create_header = _make_section_label(Color(0.68, 0.94, 1.0))
	cr_vbox.add_child(_create_header)

	_create_race_btn = _make_create_cycle_btn(0)
	cr_vbox.add_child(_create_race_btn)
	_create_class_btn = _make_create_cycle_btn(1)
	cr_vbox.add_child(_create_class_btn)
	_create_align_btn = _make_create_cycle_btn(2)
	cr_vbox.add_child(_create_align_btn)
	_create_gender_btn = _make_create_cycle_btn(3)
	cr_vbox.add_child(_create_gender_btn)

	var name_hbox: HBoxContainer = HBoxContainer.new()
	name_hbox.add_theme_constant_override("separation", 8)
	cr_vbox.add_child(name_hbox)

	_create_name_label = _make_info_label(14, Color(0.90, 0.92, 0.96))
	name_hbox.add_child(_create_name_label)

	_create_name_edit = LineEdit.new()
	_create_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_create_name_edit.custom_minimum_size = Vector2(200.0, 32.0)
	name_hbox.add_child(_create_name_edit)

	_create_preview_label = _make_info_label(13, Color(0.84, 0.95, 0.84))
	cr_vbox.add_child(_create_preview_label)

	_create_confirm_btn = Button.new()
	_create_confirm_btn.custom_minimum_size = Vector2(0.0, 36.0)
	_create_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_create_confirm_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_create_confirm_btn.focus_mode = Control.FOCUS_NONE
	_create_confirm_btn.pressed.connect(func() -> void: confirm_create_character())
	cr_vbox.add_child(_create_confirm_btn)


func _make_create_cycle_btn(row_idx: int) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 32.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	btn.pressed.connect(func() -> void:
		if _is_transition_locked():
			return
		_create_row_idx = row_idx
		_cycle_create_option(row_idx, 1)
	)
	return btn


func _create_debug_button() -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(140.0, 30.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_stylebox_override("normal", _make_style(BORDER_DEBUG, Color(0.24, 0.12, 0.14, 0.95)))
	return btn


func _make_section_label(color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _make_info_label(font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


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
