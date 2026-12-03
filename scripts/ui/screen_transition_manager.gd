class_name ScreenTransitionManager
extends CanvasLayer

## 데이터 드리븐 다이아몬드 화면 전환 매니저.
## - StringName ID 기반 TransitionPreset 레지스트리로 호출부와 연출 정의를 분리한다.
## - 미등록 ID 또는 enabled == false 프리셋 호출 시 크래시 없이 on_midpoint를 즉시 실행한다.
## - 셰이더 누락/로드 실패 시 ColorRect.modulate.a 단순 페이드로 자동 폴백한다.
## - 전환 중 GameState.is_transitioning 및 ColorRect.MOUSE_FILTER_STOP으로 모든 입력을 차단한다.

signal transition_started(transition_id: StringName)
signal transition_midpoint(transition_id: StringName)
signal transition_finished(transition_id: StringName)

const DEFAULT_LAYER_INDEX: int = 120
const DEFAULT_SHADER_PATH: String = "res://vfx/shaders/diamond_transition.gdshader"
const DEFAULT_PRESETS_DIR: String = "res://resources/transitions"

@export var game_state: GameState
@export var default_preset: TransitionPreset
@export var presets: Array[TransitionPreset] = []
@export var default_shader: Shader
@export var default_shader_path: String = DEFAULT_SHADER_PATH
@export var fallback_to_default: bool = false
@export var auto_load_from_dir_when_empty: bool = true
@export var presets_dir: String = DEFAULT_PRESETS_DIR

@onready var _overlay: ColorRect = get_node_or_null("Overlay") as ColorRect

var _registry: Dictionary = {}
var _is_transitioning: bool = false
var _active_tween: Tween = null
var _shader_material: ShaderMaterial = null
var _using_shader_fallback: bool = false


func _ready() -> void:
	layer = DEFAULT_LAYER_INDEX
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_overlay()
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.color = Color.WHITE
	rebuild_registry()


func _input(event: InputEvent) -> void:
	if not _is_transitioning:
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		get_viewport().set_input_as_handled()


func rebuild_registry() -> void:
	_registry.clear()

	if not presets.is_empty():
		for preset: TransitionPreset in presets:
			if preset != null and preset.id != &"":
				_registry[preset.id] = preset
		return

	if not auto_load_from_dir_when_empty or presets_dir.is_empty():
		return

	var dir: DirAccess = DirAccess.open(presets_dir)
	if dir == null:
		return

	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var full_path: String = "%s/%s" % [presets_dir, file_name]
			if ResourceLoader.exists(full_path):
				var loaded: Resource = load(full_path)
				if loaded is TransitionPreset:
					var preset: TransitionPreset = loaded as TransitionPreset
					if preset.id == &"default":
						if default_preset == null:
							default_preset = preset
					elif preset.id != &"":
						_registry[preset.id] = preset
		file_name = dir.get_next()
	dir.list_dir_end()


func register_preset(preset: TransitionPreset) -> void:
	if preset == null or preset.id == &"":
		return
	_registry[preset.id] = preset


func unregister_preset(transition_id: StringName) -> void:
	_registry.erase(transition_id)


func has_preset(transition_id: StringName) -> bool:
	return _registry.has(transition_id)


func get_preset(transition_id: StringName) -> TransitionPreset:
	if _registry.has(transition_id):
		return _registry[transition_id] as TransitionPreset
	return null


func get_registered_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: Variant in _registry.keys():
		ids.append(key as StringName)
	ids.sort()
	return ids


func is_transitioning() -> bool:
	return _is_transitioning


func is_using_shader_fallback() -> bool:
	return _using_shader_fallback


func get_overlay() -> ColorRect:
	_ensure_overlay()
	return _overlay


## transition_id에 해당하는 프리셋으로 화면을 닫고 -> on_midpoint 실행 -> 화면을 연다.
## 프리셋이 없거나 enabled == false이면 연출 없이 on_midpoint만 즉시 실행한다.
func play(transition_id: StringName, on_midpoint: Callable) -> void:
	if _is_transitioning:
		push_warning("ScreenTransitionManager: 이미 전환 중입니다. 중복 호출 무시됨: '%s'" % String(transition_id))
		return

	var preset: TransitionPreset = _resolve_preset(transition_id)
	if preset == null or not preset.enabled:
		if on_midpoint.is_valid():
			await on_midpoint.call()
		return

	_is_transitioning = true
	_set_game_state_transitioning(true)
	_prepare_overlay(preset)
	transition_started.emit(transition_id)

	# 1. Close 단계 (progress: 0.0 -> 1.0)
	var close_dur: float = maxf(0.01, preset.close_duration)
	await _run_progress_tween(0.0, 1.0, close_dur, preset.trans_type, preset.ease_type)
	if not is_inside_tree():
		_finish_transition_state()
		return
	_apply_progress(1.0)

	# 2. Midpoint 실행 (동기 함수 및 코루틴 모두 지원)
	transition_midpoint.emit(transition_id)
	if on_midpoint.is_valid():
		await on_midpoint.call()
	if not is_inside_tree():
		_finish_transition_state()
		return

	# 3. Hold 단계 (최소 1 process_frame 대기 + hold_duration으로 3D/UI 첫 프레임 안정화)
	await get_tree().process_frame
	if not is_inside_tree():
		_finish_transition_state()
		return
	if preset.hold_duration > 0.0:
		await get_tree().create_timer(preset.hold_duration, true).timeout
		if not is_inside_tree():
			_finish_transition_state()
			return

	# 4. Open 단계
	var open_dur: float = maxf(0.01, preset.open_duration)
	if _using_shader_fallback:
		await _run_progress_tween(1.0, 0.0, open_dur, preset.trans_type, preset.ease_type)
	elif preset.reverse_reveal:
		if _shader_material != null:
			_shader_material.set_shader_parameter(&"is_revealing", true)
		_apply_progress(0.0)
		await _run_progress_tween(0.0, 1.0, open_dur, preset.trans_type, preset.ease_type)
	else:
		if _shader_material != null:
			_shader_material.set_shader_parameter(&"is_revealing", false)
		_apply_progress(1.0)
		await _run_progress_tween(1.0, 0.0, open_dur, preset.trans_type, preset.ease_type)

	if not is_inside_tree():
		_finish_transition_state()
		return

	_finish_transition_state()
	transition_finished.emit(transition_id)


func _resolve_preset(transition_id: StringName) -> TransitionPreset:
	if _registry.has(transition_id):
		return _registry[transition_id] as TransitionPreset
	if fallback_to_default and default_preset != null:
		return default_preset
	return null


func _resolve_shader(preset: TransitionPreset) -> Shader:
	if preset != null and preset.custom_shader != null:
		return preset.custom_shader
	if default_shader != null:
		return default_shader
	if not default_shader_path.is_empty() and ResourceLoader.exists(default_shader_path):
		var loaded: Resource = load(default_shader_path)
		if loaded is Shader:
			default_shader = loaded as Shader
			return default_shader
	return null


func _ensure_overlay() -> void:
	if _overlay != null:
		return
	_overlay = get_node_or_null("Overlay") as ColorRect
	if _overlay == null:
		_overlay = ColorRect.new()
		_overlay.name = "Overlay"
		_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_overlay.color = Color.WHITE
		_overlay.visible = false
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_overlay)


func _prepare_overlay(preset: TransitionPreset) -> void:
	_ensure_overlay()
	_overlay.visible = true
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var shader_to_use: Shader = _resolve_shader(preset)
	if shader_to_use != null:
		_using_shader_fallback = false
		if _shader_material == null:
			_shader_material = ShaderMaterial.new()
		if _shader_material.shader != shader_to_use:
			_shader_material.shader = shader_to_use
		_overlay.material = _shader_material
		_overlay.color = Color.WHITE
		_overlay.modulate = Color.WHITE

		var dir_vec: Vector2 = preset.sweep_direction
		if dir_vec.length_squared() < 0.0001:
			dir_vec = Vector2(1.0, 1.0)

		_shader_material.set_shader_parameter(&"fill_color", preset.fill_color)
		_shader_material.set_shader_parameter(&"diamond_pixel_size", preset.diamond_pixel_size)
		_shader_material.set_shader_parameter(&"sweep_direction", dir_vec)
		_shader_material.set_shader_parameter(&"edge_feather", preset.edge_feather)
		_shader_material.set_shader_parameter(&"is_revealing", false)
		_shader_material.set_shader_parameter(&"progress", 0.0)
	else:
		_using_shader_fallback = true
		_overlay.material = null
		_overlay.color = preset.fill_color
		_overlay.modulate = Color(1.0, 1.0, 1.0, 0.0)


func _run_progress_tween(
	from_val: float,
	to_val: float,
	duration: float,
	trans_type: Tween.TransitionType,
	ease_type: Tween.EaseType
) -> void:
	if _active_tween != null and _active_tween.is_running():
		_active_tween.kill()

	_apply_progress(from_val)
	_active_tween = create_tween()
	_active_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_tween.set_trans(trans_type)
	_active_tween.set_ease(ease_type)
	_active_tween.tween_method(_apply_progress, from_val, to_val, duration)
	await _active_tween.finished
	_active_tween = null


func _apply_progress(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	if _using_shader_fallback:
		if _overlay != null:
			_overlay.modulate.a = clamped
	elif _shader_material != null:
		_shader_material.set_shader_parameter(&"progress", clamped)


func _finish_transition_state() -> void:
	if _active_tween != null and _active_tween.is_running():
		_active_tween.kill()
	_active_tween = null

	if _overlay != null:
		_overlay.visible = false
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.modulate = Color.WHITE

	_is_transitioning = false
	_set_game_state_transitioning(false)


func _set_game_state_transitioning(active: bool) -> void:
	if game_state != null:
		game_state.set_transitioning(active)
