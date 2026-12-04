class_name AutoMapUI
extends Control

## Control._draw() 기반 20x20 오토맵 렌더러 및 M 키 표시/숨김 토글.
## 방문한 타일(explored_tiles)과 상하좌우 1칸 인접 타일만 밝히며,
## 벽, 통로, 문, 계단, 이벤트, 플레이어 위치 및 시선 방향을 구분해 표시한다.

@export var game_state: GameState
@export var player_controller: PlayerController
@export_range(4.0, 20.0, 1.0) var cell_size: float = 10.0
@export var padding: float = 10.0
@export var header_height: float = 22.0

const BG_COLOR: Color = Color(0.05, 0.06, 0.09, 0.80)
const BORDER_COLOR: Color = Color(0.42, 0.45, 0.52, 0.90)
const WALL_COLOR: Color = Color(0.24, 0.26, 0.31, 0.95)
const FLOOR_COLOR: Color = Color(0.56, 0.58, 0.62, 0.95)
const DOOR_COLOR: Color = Color(0.64, 0.40, 0.18, 1.0)
const STAIRS_DOWN_COLOR: Color = Color(0.35, 0.82, 1.0, 1.0)
const STAIRS_UP_COLOR: Color = Color(1.0, 0.86, 0.30, 1.0)
const EVENT_DOT_COLOR: Color = Color(0.28, 0.92, 0.44, 1.0)
const PLAYER_COLOR: Color = Color(1.0, 0.35, 0.28, 1.0)
const PLAYER_OUTLINE_COLOR: Color = Color(1.0, 0.96, 0.80, 1.0)

@onready var title_label: Label = get_node_or_null("TitleLabel") as Label
var _user_visible: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_panel_size()

	if game_state != null:
		if not game_state.map_updated.is_connected(_on_map_changed):
			game_state.map_updated.connect(_on_map_changed)
		if not game_state.floor_changed.is_connected(_on_floor_changed):
			game_state.floor_changed.connect(_on_floor_changed)
		if not game_state.mode_changed.is_connected(_on_mode_changed):
			game_state.mode_changed.connect(_on_mode_changed)

	if player_controller != null:
		if not player_controller.state_changed.is_connected(_on_player_state_changed):
			player_controller.state_changed.connect(_on_player_state_changed)

	_sync_visibility()
	_update_title()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if game_state != null and (
		game_state.is_in_town()
		or game_state.current_mode == GameState.Mode.COMBAT
		or game_state.current_mode == GameState.Mode.CAMP
	):
		return
	if event.is_action_pressed(&"toggle_map") and not event.is_echo():
		toggle_visibility()
		get_viewport().set_input_as_handled()


func toggle_visibility() -> void:
	_user_visible = not _user_visible
	_sync_visibility()
	if visible:
		queue_redraw()


func _sync_visibility() -> void:
	var hidden_mode: bool = (
		game_state != null
		and (
			game_state.is_in_town()
			or game_state.current_mode == GameState.Mode.COMBAT
			or game_state.current_mode == GameState.Mode.CAMP
		)
	)
	visible = (not hidden_mode) and _user_visible


func _on_mode_changed(_new_mode: GameState.Mode) -> void:
	_sync_visibility()
	if visible:
		queue_redraw()


func _update_panel_size() -> void:
	var grid_w: float = float(MapData.MAP_WIDTH) * cell_size
	var grid_h: float = float(MapData.MAP_HEIGHT) * cell_size
	custom_minimum_size = Vector2(grid_w + padding * 2.0, header_height + grid_h + padding * 2.0)


func _update_title() -> void:
	if title_label == null:
		return
	var floor_id: int = game_state.current_floor if game_state != null else MapData.START_FLOOR
	title_label.text = "MAP - %s [M]" % MapData.get_floor_short_name(floor_id)


func _on_map_changed() -> void:
	_update_title()
	queue_redraw()


func _on_floor_changed(_new_floor: int) -> void:
	_update_title()
	queue_redraw()


func _on_player_state_changed(_pos: Vector2i, _facing: int) -> void:
	queue_redraw()


func _draw() -> void:
	var panel_rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(panel_rect, BG_COLOR, true)
	draw_rect(panel_rect, BORDER_COLOR, false, 1.5)

	if game_state == null:
		return

	var floor_id: int = game_state.current_floor
	var events: Dictionary = MapData.get_floor_events(floor_id)
	var origin: Vector2 = Vector2(padding, padding + header_height)
	var inset: float = 0.6

	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var pos: Vector2i = Vector2i(gx, gy)
			if not game_state.is_revealed(floor_id, pos):
				continue

			var tile: int = MapData.get_tile(pos, floor_id)
			var cell_pos: Vector2 = origin + Vector2(float(gx) * cell_size, float(gy) * cell_size)
			var cell_rect: Rect2 = Rect2(
				cell_pos + Vector2(inset, inset),
				Vector2(cell_size - inset * 2.0, cell_size - inset * 2.0)
			)

			match tile:
				MapData.TILE_WALL:
					draw_rect(cell_rect, WALL_COLOR, true)
				MapData.TILE_DOOR:
					draw_rect(cell_rect, DOOR_COLOR, true)
				_:
					draw_rect(cell_rect, FLOOR_COLOR, true)

			if events.has(pos):
				var ev: Dictionary = events[pos]
				var ev_type: String = String(ev.get("type", ""))
				var ev_center: Vector2 = cell_pos + Vector2(cell_size * 0.5, cell_size * 0.5)
				if ev_type == "stairs" or ev_type == "town_exit":
					var ev_data: Dictionary = ev.get("data", {})
					var is_up: bool = ev_type == "town_exit" or String(ev_data.get("direction", "down")) == "up"
					var stair_color: Color = STAIRS_UP_COLOR if is_up else STAIRS_DOWN_COLOR
					var stair_rect: Rect2 = Rect2(
						cell_pos + Vector2(2.0, 2.0),
						Vector2(cell_size - 4.0, cell_size - 4.0)
					)
					draw_rect(stair_rect, stair_color, true)
				else:
					var ev_id: String = String(ev.get("id", ""))
					var ev_once: bool = bool(ev.get("once", false))
					if not (ev_once and game_state.has_triggered_event(ev_id)):
						draw_circle(ev_center, maxf(2.0, cell_size * 0.24), EVENT_DOT_COLOR)

	if player_controller != null:
		_draw_player_arrow(origin, player_controller.grid_pos, player_controller.facing)


func _draw_player_arrow(origin: Vector2, grid_pos: Vector2i, facing: int) -> void:
	var center: Vector2 = origin + Vector2(
		(float(grid_pos.x) + 0.5) * cell_size,
		(float(grid_pos.y) + 0.5) * cell_size
	)
	var r: float = cell_size * 0.42
	var forward: Vector2
	var right: Vector2

	match posmod(facing, 4):
		0: # N
			forward = Vector2(0.0, -1.0)
			right = Vector2(1.0, 0.0)
		1: # E
			forward = Vector2(1.0, 0.0)
			right = Vector2(0.0, 1.0)
		2: # S
			forward = Vector2(0.0, 1.0)
			right = Vector2(-1.0, 0.0)
		_: # W
			forward = Vector2(-1.0, 0.0)
			right = Vector2(0.0, -1.0)

	var tip: Vector2 = center + forward * r
	var back_left: Vector2 = center - forward * (r * 0.7) - right * (r * 0.72)
	var back_right: Vector2 = center - forward * (r * 0.7) + right * (r * 0.72)
	var poly: PackedVector2Array = PackedVector2Array([tip, back_right, back_left])

	draw_colored_polygon(poly, PLAYER_COLOR)
	draw_polyline(PackedVector2Array([tip, back_right, back_left, tip]), PLAYER_OUTLINE_COLOR, 1.0, true)
