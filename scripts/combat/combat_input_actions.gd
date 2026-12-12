class_name CombatInputActions
extends RefCounted

## SPEC-16: Remappable Godot InputMap actions for non-command combat controls.
## - combat_cancel      -> Default KEY_SPACE (decoupled from ui_accept)
## - combat_repeat      -> Default KEY_R     (strictly guarded to INPUT_PHASE / COMMAND only)
## - combat_auto_attack -> Default KEY_T     (strictly guarded to INPUT_PHASE / COMMAND only)

const ACTION_CANCEL: StringName = &"combat_cancel"
const ACTION_REPEAT: StringName = &"combat_repeat"
const ACTION_AUTO_ATTACK: StringName = &"combat_auto_attack"

const DEFAULT_BINDINGS: Dictionary = {
	ACTION_CANCEL: KEY_SPACE,
	ACTION_REPEAT: KEY_R,
	ACTION_AUTO_ATTACK: KEY_T,
}


## Ensures all combat actions exist in InputMap with their default physical_keycode bindings
## (safe for both live runs and headless test_runner.gd invocations).
static func ensure_default_actions() -> void:
	for action_name: StringName in DEFAULT_BINDINGS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = int(DEFAULT_BINDINGS[action_name]) as Key
			InputMap.action_add_event(action_name, ev)


## Rebinds a combat InputMap action to a single new physical keycode (used by future Input Config & tests).
static func rebind_action_key(action_name: StringName, new_physical_keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	InputMap.action_erase_events(action_name)
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = new_physical_keycode
	InputMap.action_add_event(action_name, ev)


## Restores all combat actions back to their default keybindings.
static func reset_default_actions() -> void:
	for action_name: StringName in DEFAULT_BINDINGS.keys():
		rebind_action_key(action_name, int(DEFAULT_BINDINGS[action_name]) as Key)


## Checks whether a newly pressed non-echo InputEvent matches the named combat InputMap action.
static func is_action_just_pressed(event: InputEvent, action_name: StringName) -> bool:
	if event == null:
		return false
	ensure_default_actions()
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return false
		if InputMap.event_is_action(event, action_name, false):
			return true
		var ev_code: int = int(kev.physical_keycode) if kev.physical_keycode != KEY_NONE else int(kev.keycode)
		for bound: InputEvent in InputMap.action_get_events(action_name):
			if bound is InputEventKey:
				var bkev: InputEventKey = bound as InputEventKey
				var b_code: int = int(bkev.physical_keycode) if bkev.physical_keycode != KEY_NONE else int(bkev.keycode)
				if b_code != 0 and b_code == ev_code:
					return true
		return false
	return event.is_action_pressed(action_name, false, false)


## Queries InputMap dynamically and returns a human-readable key label (e.g., "Space", "R", "T").
static func get_action_key_label(action_name: StringName) -> String:
	ensure_default_actions()
	if not InputMap.has_action(action_name):
		return "?"
	var events: Array[InputEvent] = InputMap.action_get_events(action_name)
	for ev: InputEvent in events:
		if ev is InputEventKey:
			var kev: InputEventKey = ev as InputEventKey
			var code: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
			return _keycode_to_label(code)
	return "?"


## Returns plain localized shortcut hint string for UI & tests (Autoload-free via TranslationServer).
static func format_shortcut_hint_plain() -> String:
	var params: Dictionary = {
		"repeat": get_action_key_label(ACTION_REPEAT),
		"auto": get_action_key_label(ACTION_AUTO_ATTACK),
		"cancel": get_action_key_label(ACTION_CANCEL),
	}
	var tmpl: String = TranslationServer.translate("UI_HINT_COMBAT_SHORTCUTS")
	if tmpl.is_empty() or tmpl == "UI_HINT_COMBAT_SHORTCUTS":
		var loc: String = TranslationServer.get_locale().to_lower()
		tmpl = (
			"[{repeat}] Repeat   [{auto}] Auto   [{cancel}] Cancel"
			if loc.begins_with("en")
			else "[{repeat}] 리피트   [{auto}] 자동 공격   [{cancel}] 취소"
		)
	return tmpl.format(params)


## Returns BBCode-formatted shortcut hint (keycaps in TEXT_PRIMARY, labels in TEXT_MUTED).
static func format_shortcut_hint_bbcode() -> String:
	var key_hex: String = UIPalette.to_bbcode_hex(UIPalette.TEXT_PRIMARY)
	var muted_hex: String = UIPalette.to_bbcode_hex(UIPalette.TEXT_MUTED)
	var r_key: String = get_action_key_label(ACTION_REPEAT)
	var a_key: String = get_action_key_label(ACTION_AUTO_ATTACK)
	var c_key: String = get_action_key_label(ACTION_CANCEL)
	var plain: String = format_shortcut_hint_plain()
	# Highlight each [Key] token with TEXT_PRIMARY while base text uses TEXT_MUTED
	var out: String = plain
	for token: String in [r_key, a_key, c_key]:
		var bracketed: String = "[%s]" % token
		var colored: String = "[color=%s][lb]%s[rb][/color]" % [key_hex, token]
		out = out.replace(bracketed, colored)
	return "[color=%s]%s[/color]" % [muted_hex, out]


static func _keycode_to_label(code: Key) -> String:
	match code:
		KEY_SPACE:
			return "Space"
		KEY_ESCAPE:
			return "Esc"
		KEY_ENTER, KEY_KP_ENTER:
			return "Enter"
		KEY_TAB:
			return "Tab"
		KEY_BACKSPACE:
			return "Backspace"
		_:
			var s: String = OS.get_keycode_string(code)
			return s if not s.is_empty() else "?"
