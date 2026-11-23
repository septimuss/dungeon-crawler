class_name MessageLogUI
extends PanelContainer

## 화면 하단 스크롤형 메시지 로그창.
## 최대 50줄을 유지하며 새 메시지가 추가되면 자동으로 최하단으로 스크롤한다.

const MAX_LINES: int = 50

var _entries: Array[Dictionary] = []

@onready var rich_text: RichTextLabel = $MarginContainer/RichTextLabel


func _ready() -> void:
	if rich_text != null:
		rich_text.scroll_following = true
		rich_text.bbcode_enabled = false
	_rebuild_log()


func add_message(text: String, color: Color = Color.WHITE) -> void:
	if text.is_empty():
		return

	_entries.append({
		"text": text,
		"color": color,
	})
	while _entries.size() > MAX_LINES:
		_entries.pop_front()

	_rebuild_log()


func clear_messages() -> void:
	_entries.clear()
	_rebuild_log()


func get_line_count() -> int:
	return _entries.size()


func get_last_message() -> String:
	if _entries.is_empty():
		return ""
	return String(_entries[_entries.size() - 1].get("text", ""))


func _rebuild_log() -> void:
	if rich_text == null:
		return

	rich_text.clear()
	for i: int in range(_entries.size()):
		var entry: Dictionary = _entries[i]
		var entry_color: Color = entry.get("color", Color.WHITE)
		var entry_text: String = String(entry.get("text", ""))
		rich_text.push_color(entry_color)
		rich_text.add_text(entry_text)
		rich_text.pop()
		if i < _entries.size() - 1:
			rich_text.newline()

	if _entries.size() > 0:
		rich_text.scroll_to_line(_entries.size() - 1)
