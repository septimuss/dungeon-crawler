class_name PlayerController
extends Node3D

## 1인칭 카메라 + 횃불 조명 및 그리드 논리 기반 WASD 이동 컨트롤러.

signal state_changed(new_grid_pos: Vector2i, new_facing: int)

@export var dungeon_builder: DungeonBuilder
@export var hud_label: Label
@export_range(0.05, 0.5, 0.01) var move_duration: float = 0.16
@export_range(0.05, 0.3, 0.01) var bump_duration: float = 0.12
@export_range(0.02, 0.4, 0.01) var bump_distance: float = 0.12

var grid_pos: Vector2i = MapData.START_GRID_POS
var facing: int = MapData.START_FACING
var is_moving: bool = false

var _tile_size: float = 2.0
var _wall_height: float = 2.2
var _blocked_action: StringName = &""

@onready var camera: Camera3D = $Camera3D
@onready var torch_light: OmniLight3D = $TorchLight


func _ready() -> void:
	if dungeon_builder != null:
		_tile_size = dungeon_builder.tile_size
		_wall_height = dungeon_builder.wall_height

	_setup_camera_and_light()
	_snap_transform()
	_update_hud()


func _process(_delta: float) -> void:
	if _blocked_action != &"" and not Input.is_action_pressed(_blocked_action):
		_blocked_action = &""

	if is_moving:
		return

	if Input.is_action_pressed(&"move_forward"):
		_try_move(1, &"move_forward")
	elif Input.is_action_pressed(&"move_backward"):
		_try_move(-1, &"move_backward")
	elif Input.is_action_pressed(&"turn_left"):
		_turn(-1)
	elif Input.is_action_pressed(&"turn_right"):
		_turn(1)


func _setup_camera_and_light() -> void:
	var eye_height: float = _wall_height * 0.52

	if camera != null:
		camera.position = Vector3(0.0, eye_height, 0.0)
		camera.fov = 75.0
		camera.near = 0.05
		camera.current = true

	if torch_light != null:
		torch_light.position = Vector3(0.0, eye_height, 0.0)


func _try_move(step_sign: int, action_name: StringName) -> void:
	var dir_vec: Vector2i = MapData.get_direction_vector(facing) * step_sign
	var target_grid: Vector2i = grid_pos + dir_vec

	if not MapData.is_walkable(target_grid):
		if _blocked_action != action_name:
			_blocked_action = action_name
			_play_wall_bump(step_sign)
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
	tween.finished.connect(_on_action_finished)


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
	tween.finished.connect(_on_action_finished)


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


func _on_action_finished() -> void:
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


func _update_hud() -> void:
	var dir_name: String = MapData.get_direction_name(facing)
	if hud_label != null:
		hud_label.text = "POS: (%d, %d) | DIR: %s" % [grid_pos.x, grid_pos.y, dir_name]
	state_changed.emit(grid_pos, facing)
