class_name PlayerController
extends Node3D

## 1인칭 카메라 + 횃불 조명 및 그리드 논리 기반 WASD/상호작용 컨트롤러.

signal state_changed(new_grid_pos: Vector2i, new_facing: int)

const COLOR_DOOR: Color = Color(0.88, 0.76, 0.58)
const COLOR_SYSTEM: Color = Color(0.75, 0.82, 0.90)

@export var game_state: GameState
@export var dungeon_builder: DungeonBuilder
@export var event_manager: EventManager
@export var combat_manager: CombatManager
@export var message_log: MessageLogUI
@export var hud_label: Label
@export_range(0.05, 0.5, 0.01) var move_duration: float = 0.16
@export_range(0.05, 0.3, 0.01) var bump_duration: float = 0.12
@export_range(0.02, 0.4, 0.01) var bump_distance: float = 0.12
@export var enable_random_encounter: bool = true
@export_range(0.0, 1.0, 0.01) var encounter_rate: float = 0.15

var grid_pos: Vector2i = MapData.START_GRID_POS
var facing: int = MapData.START_FACING
var is_moving: bool = false

var _tile_size: float = 2.0
var _wall_height: float = 2.2
var _blocked_action: StringName = &""
var _shake_tween: Tween

@onready var camera: Camera3D = $Camera3D
@onready var torch_light: OmniLight3D = $TorchLight


func _ready() -> void:
	if dungeon_builder != null:
		_tile_size = dungeon_builder.tile_size
		_wall_height = dungeon_builder.wall_height

	var floor_id: int = _get_current_floor()
	grid_pos = MapData.get_floor_start_pos(floor_id)
	facing = MapData.get_floor_start_facing(floor_id)

	_setup_camera_and_light()
	_snap_transform()

	if game_state != null:
		if not game_state.mode_changed.is_connected(_on_mode_changed):
			game_state.mode_changed.connect(_on_mode_changed)
		if not game_state.is_in_town():
			game_state.mark_explored(floor_id, grid_pos)

	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)

	_sync_dungeon_hud_visibility()
	_update_hud()

	if message_log != null and (game_state == null or not game_state.is_in_town()):
		message_log.add_message(
			LocalizationManager.t("EVENT_ENTER_FLOOR", {"floor": MapData.get_floor_name(floor_id)}),
			COLOR_SYSTEM
		)


func enter_dungeon(floor_id: int = MapData.START_FLOOR) -> void:
	if game_state != null:
		game_state.set_floor(floor_id)

	if dungeon_builder != null and dungeon_builder.current_built_floor != floor_id:
		dungeon_builder.build_floor(floor_id)

	teleport_to(
		MapData.get_floor_start_pos(floor_id),
		MapData.get_floor_start_facing(floor_id)
	)

	if game_state != null:
		game_state.set_mode(GameState.Mode.EXPLORE)

	if message_log != null:
		message_log.add_message(
			LocalizationManager.t("EVENT_ENTER_FLOOR", {"floor": MapData.get_floor_name(floor_id)}),
			COLOR_SYSTEM
		)


func _on_mode_changed(_new_mode: GameState.Mode) -> void:
	_sync_dungeon_hud_visibility()


func _on_locale_changed(_new_locale: String) -> void:
	_update_hud()


func _sync_dungeon_hud_visibility() -> void:
	var show_dungeon_ui: bool = (
		game_state == null
		or (
			not game_state.is_in_town()
			and game_state.current_mode != GameState.Mode.COMBAT
			and game_state.current_mode != GameState.Mode.CAMP
		)
	)
	if hud_label != null:
		hud_label.visible = show_dungeon_ui
	if message_log != null:
		message_log.visible = show_dungeon_ui


func _process(_delta: float) -> void:
	if _blocked_action != &"" and not Input.is_action_pressed(_blocked_action):
		_blocked_action = &""

	if game_state != null and (game_state.is_transitioning or not game_state.is_exploring()):
		return

	if is_moving:
		return

	if Input.is_action_just_pressed(&"interact"):
		_try_interact()
	elif Input.is_action_pressed(&"move_forward"):
		_try_move(1, &"move_forward")
	elif Input.is_action_pressed(&"move_backward"):
		_try_move(-1, &"move_backward")
	elif Input.is_action_pressed(&"turn_left"):
		_turn(-1)
	elif Input.is_action_pressed(&"turn_right"):
		_turn(1)


func teleport_to(target_pos: Vector2i, target_facing: int) -> void:
	grid_pos = target_pos
	facing = posmod(target_facing, 4)
	is_moving = false
	_blocked_action = &""

	_snap_transform()

	if game_state != null:
		game_state.mark_explored(_get_current_floor(), grid_pos)

	_update_hud()


func play_screen_shake(intensity: float = 0.08, duration: float = 0.22) -> void:
	if camera == null:
		return

	if _shake_tween != null and _shake_tween.is_running():
		_shake_tween.kill()

	var base_cam_pos: Vector3 = Vector3(0.0, _wall_height * 0.52, 0.0)
	camera.position = base_cam_pos
	var step_dur: float = maxf(0.02, duration / 4.0)

	_shake_tween = create_tween()
	_shake_tween.tween_property(camera, "position", base_cam_pos + Vector3(-intensity, intensity * 0.4, 0.0), step_dur)
	_shake_tween.tween_property(camera, "position", base_cam_pos + Vector3(intensity, -intensity * 0.4, 0.0), step_dur)
	_shake_tween.tween_property(camera, "position", base_cam_pos + Vector3(-intensity * 0.5, -intensity * 0.2, 0.0), step_dur)
	_shake_tween.tween_property(camera, "position", base_cam_pos, step_dur)


func _setup_camera_and_light() -> void:
	var eye_height: float = _wall_height * 0.52

	if camera != null:
		camera.position = Vector3(0.0, eye_height, 0.0)
		camera.fov = 75.0
		camera.near = 0.05
		camera.current = true

	if torch_light != null:
		torch_light.position = Vector3(0.0, eye_height, 0.0)


func _try_interact() -> void:
	if game_state != null and game_state.is_transitioning:
		return

	var floor_id: int = _get_current_floor()
	var front_pos: Vector2i = grid_pos + MapData.get_direction_vector(facing)

	# 1. 현재 밟고 있는 타일의 on_interact 이벤트 우선 확인
	if event_manager != null and event_manager.try_trigger(floor_id, grid_pos, "on_interact"):
		return

	# 2. 바로 앞 1칸 타일의 on_interact 이벤트 확인
	if event_manager != null and event_manager.try_trigger(floor_id, front_pos, "on_interact"):
		return

	# 3. 둘 다 없고 바로 앞이 문(2)이면 전진과 동일하게 문을 열고 통과
	if MapData.is_door(front_pos, floor_id):
		_try_move(1, &"move_forward")


func _try_move(step_sign: int, action_name: StringName) -> void:
	var floor_id: int = _get_current_floor()
	var dir_vec: Vector2i = MapData.get_direction_vector(facing) * step_sign
	var target_grid: Vector2i = grid_pos + dir_vec

	if not MapData.is_walkable(target_grid, floor_id):
		if _blocked_action != action_name:
			_blocked_action = action_name
			_play_wall_bump(step_sign)
		return

	if event_manager != null and not event_manager.can_enter_tile(floor_id, target_grid):
		if _blocked_action != action_name:
			_blocked_action = action_name
			_play_wall_bump(step_sign)
			event_manager.try_trigger(floor_id, target_grid, "on_bump")
		return

	_blocked_action = &""
	is_moving = true
	grid_pos = target_grid
	_update_hud()

	var target_world: Vector3 = MapData.grid_to_world(grid_pos, _tile_size, 0.0)
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", target_world, move_duration)
	tween.finished.connect(_on_move_finished)


func _turn(turn_step: int) -> void:
	# turn_step: -1 = 왼쪽 90도 (+PI/2), +1 = 오른쪽 90도 (-PI/2)
	_blocked_action = &""
	is_moving = true

	if turn_step < 0:
		facing = (facing + 3) % 4
	else:
		facing = (facing + 1) % 4

	_update_hud()

	var delta_yaw: float = -float(turn_step) * (PI * 0.5)
	var target_yaw: float = rotation.y + delta_yaw

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation:y", target_yaw, move_duration)
	tween.finished.connect(_on_turn_finished)


func _play_wall_bump(step_sign: int) -> void:
	if camera == null:
		return

	is_moving = true
	var base_cam_pos: Vector3 = Vector3(0.0, _wall_height * 0.52, 0.0)
	# 카메라 로컬 좌표 기준 전방은 -Z, 후방은 +Z
	var nudge_offset: Vector3 = Vector3(0.0, -0.02, -float(step_sign) * bump_distance)
	var half_dur: float = bump_duration * 0.5

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(camera, "position", base_cam_pos + nudge_offset, half_dur)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(camera, "position", base_cam_pos, half_dur)
	tween.finished.connect(_on_bump_finished)


func _on_move_finished() -> void:
	_snap_transform()
	is_moving = false

	var floor_id: int = _get_current_floor()
	if game_state != null:
		game_state.mark_explored(floor_id, grid_pos)

	if MapData.is_door(grid_pos, floor_id) and message_log != null:
		message_log.add_message(LocalizationManager.t("EVENT_DOOR_OPEN"), COLOR_DOOR)

	var event_triggered: bool = false
	if event_manager != null:
		event_triggered = event_manager.try_trigger(floor_id, grid_pos, "on_enter")

	if not event_triggered and enable_random_encounter and combat_manager != null:
		if game_state == null or (game_state.is_exploring() and not game_state.is_transitioning):
			if randf() < encounter_rate:
				combat_manager.start_random_combat()


func _on_turn_finished() -> void:
	_snap_transform()
	is_moving = false


func _on_bump_finished() -> void:
	if camera != null:
		camera.position = Vector3(0.0, _wall_height * 0.52, 0.0)
	is_moving = false


func _snap_transform() -> void:
	position = MapData.grid_to_world(grid_pos, _tile_size, 0.0)
	rotation = Vector3(0.0, _facing_to_yaw(facing), 0.0)


func _facing_to_yaw(dir: int) -> float:
	# 0: N(-Z) = 0, 1: E(+X) = -PI/2, 2: S(+Z) = -PI, 3: W(-X) = +PI/2
	return wrapf(-float(posmod(dir, 4)) * (PI * 0.5), -PI, PI)


func _get_current_floor() -> int:
	return game_state.current_floor if game_state != null else MapData.START_FLOOR


func _update_hud() -> void:
	var floor_short: String = MapData.get_floor_short_name(_get_current_floor())
	var dir_name: String = MapData.get_direction_name(facing)
	if hud_label != null:
		var camp_hint: String = LocalizationManager.t("UI_HINT_CAMP") if LocalizationManager != null else "C: 캠프"
		hud_label.text = "%s | POS: (%d, %d) | DIR: %s | %s" % [floor_short, grid_pos.x, grid_pos.y, dir_name, camp_hint]
	state_changed.emit(grid_pos, facing)
