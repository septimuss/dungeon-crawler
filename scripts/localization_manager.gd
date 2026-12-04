extends Node

## 전역 로컬라이제이션 매니저 Autoload.
## Godot 네이티브 TranslationServer(CSV -> .translation)를 래핑하고,
## 네임드 플레이스홀더 포맷팅, 런타임 언어 전환 시그널, user://settings.json 영구 저장을 제공한다.

signal locale_changed(new_locale: String)

const SUPPORTED_LOCALES: Array[String] = ["ko", "en"]
const DEFAULT_LOCALE: String = "ko"
const SETTINGS_PATH: String = "user://settings.json"

const LOCALE_DISPLAY_NAMES: Dictionary = {
	"ko": "한국어",
	"en": "English",
}

var current_locale: String = DEFAULT_LOCALE
var settings_path: String = SETTINGS_PATH


func _ready() -> void:
	load_settings()
	TranslationServer.set_locale(current_locale)


func set_locale(locale: String) -> void:
	if not SUPPORTED_LOCALES.has(locale):
		push_warning("LocalizationManager: 지원하지 않는 로케일입니다: '%s'" % locale)
		return
	current_locale = locale
	TranslationServer.set_locale(current_locale)
	save_settings()
	locale_changed.emit(current_locale)


func cycle_locale() -> String:
	var idx: int = SUPPORTED_LOCALES.find(current_locale)
	var next_idx: int = posmod(idx + 1, SUPPORTED_LOCALES.size()) if idx >= 0 else 0
	var next_locale: String = SUPPORTED_LOCALES[next_idx]
	set_locale(next_locale)
	return current_locale


func t(key: String, params: Dictionary = {}) -> String:
	if key.is_empty():
		return ""
	var text: String = tr(key)
	text = text.replace("\\n", "\n")
	if not params.is_empty():
		text = text.format(params)
	return text


func get_locale_display_name(locale: String = "") -> String:
	var target: String = current_locale if locale.is_empty() else locale
	return String(LOCALE_DISPLAY_NAMES.get(target, target))


func load_settings() -> void:
	current_locale = DEFAULT_LOCALE
	if not FileAccess.file_exists(settings_path):
		return

	var file: FileAccess = FileAccess.open(settings_path, FileAccess.READ)
	if file == null:
		return

	var raw_text: String = file.get_as_text()
	file.close()
	if raw_text.is_empty():
		return

	var json: JSON = JSON.new()
	if json.parse(raw_text) != OK:
		push_warning("LocalizationManager: 설정 파일 파싱 실패 (%s) — 기본 로케일로 폴백합니다." % settings_path)
		return

	if not (json.data is Dictionary):
		return

	var data: Dictionary = json.data as Dictionary
	var saved_locale: String = String(data.get("locale", DEFAULT_LOCALE))
	if SUPPORTED_LOCALES.has(saved_locale):
		current_locale = saved_locale


func save_settings() -> bool:
	var data: Dictionary = {}

	# 추후 SPEC-10 오디오 볼륨 등 다른 설정 키가 공존할 수 있도록 기존 설정을 보존하며 병합
	if FileAccess.file_exists(settings_path):
		var read_file: FileAccess = FileAccess.open(settings_path, FileAccess.READ)
		if read_file != null:
			var existing_text: String = read_file.get_as_text()
			read_file.close()
			var existing_json: JSON = JSON.new()
			if not existing_text.is_empty() and existing_json.parse(existing_text) == OK and existing_json.data is Dictionary:
				data = (existing_json.data as Dictionary).duplicate(true)

	data["locale"] = current_locale

	var write_file: FileAccess = FileAccess.open(settings_path, FileAccess.WRITE)
	if write_file == null:
		push_warning("LocalizationManager: 설정 파일을 저장할 수 없습니다 (%s)" % settings_path)
		return false

	write_file.store_string(JSON.stringify(data, "\t"))
	write_file.close()
	return true
