class_name DungeonBuilder
extends Node3D

## MapData를 읽어 SurfaceTool + ArrayMesh로 보이는 면만(Face Culling) 절차적 생성한다.
## FloorMesh, CeilingMesh, WallMesh, DoorMesh 및 계단/이벤트 바닥 표식 메시를 구성하며,
## res://assets/textures/ 폴더의 텍스처가 있으면 자동 적용하고 없으면 폴백 색상으로 렌더링한다.

const WALL_TEXTURE_PATH: String = "res://assets/textures/wall.png"
const FLOOR_TEXTURE_PATH: String = "res://assets/textures/floor.png"
const CEILING_TEXTURE_PATH: String = "res://assets/textures/ceiling.png"
const DOOR_TEXTURE_PATH: String = "res://assets/textures/door.png"

const WALL_FALLBACK_COLOR: Color = Color(0.35, 0.37, 0.42)
const FLOOR_FALLBACK_COLOR: Color = Color(0.22, 0.20, 0.18)
const CEILING_FALLBACK_COLOR: Color = Color(0.14, 0.14, 0.17)
const DOOR_FALLBACK_COLOR: Color = Color(0.32, 0.22, 0.14)

const STAIRS_DOWN_COLOR: Color = Color(0.24, 0.54, 0.72)
const STAIRS_UP_COLOR: Color = Color(0.76, 0.62, 0.26)
const EVENT_MARKER_COLOR: Color = Color(0.26, 0.64, 0.40)

const GENERATED_MESH_NAMES: Array[String] = [
	"FloorMesh",
	"CeilingMesh",
	"WallMesh",
	"DoorMesh",
	"StairsDownMesh",
	"StairsUpMesh",
	"EventMarkerMesh",
]

@export var game_state: GameState
@export_range(0.5, 10.0, 0.1) var tile_size: float = 2.0
@export_range(1.0, 10.0, 0.1) var wall_height: float = 2.2
@export var use_pixel_filter: bool = true

var current_built_floor: int = MapData.START_FLOOR

var floor_mesh_instance: MeshInstance3D
var ceiling_mesh_instance: MeshInstance3D
var wall_mesh_instance: MeshInstance3D
var door_mesh_instance: MeshInstance3D
var stairs_down_mesh_instance: MeshInstance3D
var stairs_up_mesh_instance: MeshInstance3D
var event_marker_mesh_instance: MeshInstance3D


func _ready() -> void:
	var initial_floor: int = game_state.current_floor if game_state != null else MapData.START_FLOOR
	build_floor(initial_floor)


func build_dungeon() -> void:
	build_floor(current_built_floor)


func build_floor(floor_id: int) -> void:
	if not MapData.has_floor(floor_id):
		push_warning("DungeonBuilder: 존재하지 않는 층 ID입니다: %d" % floor_id)
		return

	current_built_floor = floor_id
	_clear_existing_meshes()

	var floor_st: SurfaceTool = SurfaceTool.new()
	var ceiling_st: SurfaceTool = SurfaceTool.new()
	var wall_st: SurfaceTool = SurfaceTool.new()
	var door_st: SurfaceTool = SurfaceTool.new()
	var stairs_down_st: SurfaceTool = SurfaceTool.new()
	var stairs_up_st: SurfaceTool = SurfaceTool.new()
	var event_marker_st: SurfaceTool = SurfaceTool.new()

	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ceiling_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	door_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs_down_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs_up_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	event_marker_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half: float = tile_size * 0.5
	var h: float = wall_height
	var floor_quads: int = 0
	var ceiling_quads: int = 0
	var wall_quads: int = 0
	var door_quads: int = 0
	var stairs_down_quads: int = 0
	var stairs_up_quads: int = 0
	var event_marker_quads: int = 0

	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var pos: Vector2i = Vector2i(gx, gy)
			if not MapData.is_walkable(pos, floor_id):
				continue

			var cx: float = float(gx) * tile_size
			var cz: float = float(gy) * tile_size

			var x0: float = cx - half
			var x1: float = cx + half
			var z0: float = cz - half
			var z1: float = cz + half

			# 바닥 꼭짓점 (y = 0.0)
			var nw_f: Vector3 = Vector3(x0, 0.0, z0)
			var ne_f: Vector3 = Vector3(x1, 0.0, z0)
			var se_f: Vector3 = Vector3(x1, 0.0, z1)
			var sw_f: Vector3 = Vector3(x0, 0.0, z1)

			# 천장 꼭짓점 (y = wall_height)
			var nw_c: Vector3 = Vector3(x0, h, z0)
			var ne_c: Vector3 = Vector3(x1, h, z0)
			var se_c: Vector3 = Vector3(x1, h, z1)
			var sw_c: Vector3 = Vector3(x0, h, z1)

			# 1. 바닥 쿼드 (노멀 +Y)
			_add_quad(floor_st, nw_f, ne_f, se_f, sw_f, Vector3.UP)
			floor_quads += 1

			# 2. 천장 쿼드 (노멀 -Y)
			_add_quad(ceiling_st, sw_c, se_c, ne_c, nw_c, Vector3.DOWN)
			ceiling_quads += 1

			# 3. 인접 4방향이 벽(1)이거나 맵 범위 밖일 때만 벽면 쿼드 생성
			if MapData.is_wall(Vector2i(gx, gy - 1), floor_id):
				_add_quad(wall_st, nw_c, ne_c, ne_f, nw_f, Vector3.BACK)
				wall_quads += 1

			if MapData.is_wall(Vector2i(gx, gy + 1), floor_id):
				_add_quad(wall_st, se_c, sw_c, sw_f, se_f, Vector3.FORWARD)
				wall_quads += 1

			if MapData.is_wall(Vector2i(gx + 1, gy), floor_id):
				_add_quad(wall_st, ne_c, se_c, se_f, ne_f, Vector3.LEFT)
				wall_quads += 1

			if MapData.is_wall(Vector2i(gx - 1, gy), floor_id):
				_add_quad(wall_st, sw_c, nw_c, nw_f, sw_f, Vector3.RIGHT)
				wall_quads += 1

			# 4. 문(2) 타일인 경우 인접 벽 방향에 맞춰 타일 중앙에 양면 얇은 문짝 생성
			if MapData.is_door(pos, floor_id):
				door_quads += _add_door_geometry(door_st, pos, floor_id, cx, cz, x0, x1, z0, z1, h)

	# 5. 층별 이벤트(계단 단차 / 상호작용 표식) 바닥 메시 생성
	var events: Dictionary = MapData.get_floor_events(floor_id)
	for ev_pos: Vector2i in events.keys():
		if not MapData.is_walkable(ev_pos, floor_id):
			continue
		var ev: Dictionary = events[ev_pos]
		var ev_type: String = String(ev.get("type", ""))
		var cx: float = float(ev_pos.x) * tile_size
		var cz: float = float(ev_pos.y) * tile_size

		if ev_type == "stairs":
			var ev_data: Dictionary = ev.get("data", {})
			var is_up: bool = String(ev_data.get("direction", "down")) == "up"
			if is_up:
				stairs_up_quads += _add_stairs_marker(stairs_up_st, cx, cz)
			else:
				stairs_down_quads += _add_stairs_marker(stairs_down_st, cx, cz)
		elif ev_type == "town_exit":
			stairs_up_quads += _add_stairs_marker(stairs_up_st, cx, cz)
		elif String(ev.get("trigger", "")) == "on_interact":
			event_marker_quads += _add_event_plinth_marker(event_marker_st, cx, cz)

	var floor_mat: StandardMaterial3D = _create_surface_material(
		[FLOOR_TEXTURE_PATH],
		FLOOR_FALLBACK_COLOR
	)
	var ceiling_mat: StandardMaterial3D = _create_surface_material(
		[CEILING_TEXTURE_PATH, FLOOR_TEXTURE_PATH],
		CEILING_FALLBACK_COLOR
	)
	var wall_mat: StandardMaterial3D = _create_surface_material(
		[WALL_TEXTURE_PATH],
		WALL_FALLBACK_COLOR
	)
	var door_mat: StandardMaterial3D = _create_surface_material(
		[DOOR_TEXTURE_PATH],
		DOOR_FALLBACK_COLOR
	)
	var stairs_down_mat: StandardMaterial3D = _create_solid_material(STAIRS_DOWN_COLOR)
	var stairs_up_mat: StandardMaterial3D = _create_solid_material(STAIRS_UP_COLOR)
	var event_marker_mat: StandardMaterial3D = _create_solid_material(EVENT_MARKER_COLOR)

	floor_mesh_instance = _finalize_mesh_node("FloorMesh", floor_st, floor_quads, floor_mat)
	ceiling_mesh_instance = _finalize_mesh_node("CeilingMesh", ceiling_st, ceiling_quads, ceiling_mat)
	wall_mesh_instance = _finalize_mesh_node("WallMesh", wall_st, wall_quads, wall_mat)
	door_mesh_instance = _finalize_mesh_node("DoorMesh", door_st, door_quads, door_mat)
	stairs_down_mesh_instance = _finalize_mesh_node("StairsDownMesh", stairs_down_st, stairs_down_quads, stairs_down_mat)
	stairs_up_mesh_instance = _finalize_mesh_node("StairsUpMesh", stairs_up_st, stairs_up_quads, stairs_up_mat)
	event_marker_mesh_instance = _finalize_mesh_node("EventMarkerMesh", event_marker_st, event_marker_quads, event_marker_mat)


func _clear_existing_meshes() -> void:
	for mesh_name: String in GENERATED_MESH_NAMES:
		var existing: Node = get_node_or_null(mesh_name)
		if existing != null:
			remove_child(existing)
			existing.queue_free()


func _add_door_geometry(
	st: SurfaceTool,
	pos: Vector2i,
	floor_id: int,
	cx: float,
	cz: float,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	h: float
) -> int:
	var ns_walls: int = (
		int(MapData.is_wall(Vector2i(pos.x, pos.y - 1), floor_id))
		+ int(MapData.is_wall(Vector2i(pos.x, pos.y + 1), floor_id))
	)
	var ew_walls: int = (
		int(MapData.is_wall(Vector2i(pos.x - 1, pos.y), floor_id))
		+ int(MapData.is_wall(Vector2i(pos.x + 1, pos.y), floor_id))
	)

	var half_thick: float = minf(0.06, tile_size * 0.05)

	if ns_walls >= ew_walls:
		# 북·남이 벽 → 동·서 통로를 가로지르는 문 (Z축으로 펼쳐지고 -X, +X 양면을 향함)
		var xl: float = cx - half_thick
		var xr: float = cx + half_thick
		# 서쪽(-X)을 향하는 면
		_add_quad(
			st,
			Vector3(xl, h, z0),
			Vector3(xl, h, z1),
			Vector3(xl, 0.0, z1),
			Vector3(xl, 0.0, z0),
			Vector3.LEFT
		)
		# 동쪽(+X)을 향하는 면
		_add_quad(
			st,
			Vector3(xr, h, z1),
			Vector3(xr, h, z0),
			Vector3(xr, 0.0, z0),
			Vector3(xr, 0.0, z1),
			Vector3.RIGHT
		)
	else:
		# 동·서가 벽 → 북·남 통로를 가로지르는 문 (X축으로 펼쳐지고 -Z, +Z 양면을 향함)
		var zn: float = cz - half_thick
		var zs: float = cz + half_thick
		# 북쪽(-Z)을 향하는 면
		_add_quad(
			st,
			Vector3(x1, h, zn),
			Vector3(x0, h, zn),
			Vector3(x0, 0.0, zn),
			Vector3(x1, 0.0, zn),
			Vector3.FORWARD
		)
		# 남쪽(+Z)을 향하는 면
		_add_quad(
			st,
			Vector3(x0, h, zs),
			Vector3(x1, h, zs),
			Vector3(x1, 0.0, zs),
			Vector3(x0, 0.0, zs),
			Vector3.BACK
		)

	return 2


func _add_stairs_marker(st: SurfaceTool, cx: float, cz: float) -> int:
	# 3단 계단 단차 표식을 타일 바닥 중앙에 배치 (카메라 클리핑 방지용 낮은 높이)
	var quads: int = 0
	var width_half: float = tile_size * 0.34
	var depth_total: float = tile_size * 0.68
	var z_start: float = cz - depth_total * 0.5
	var step_count: int = 3
	var step_depth: float = depth_total / float(step_count)
	var step_height: float = 0.11

	for i: int in range(step_count):
		var z0: float = z_start + float(i) * step_depth
		var z1: float = z0 + step_depth
		var y1: float = float(i + 1) * step_height
		quads += _add_box_no_bottom(
			st,
			Vector3(cx - width_half, 0.0, z0),
			Vector3(cx + width_half, y1, z1)
		)

	return quads


func _add_event_plinth_marker(st: SurfaceTool, cx: float, cz: float) -> int:
	# 상호작용 가능한 바닥 표식(석판/이벤트 타일 시각 힌트)
	var r: float = tile_size * 0.24
	return _add_box_no_bottom(
		st,
		Vector3(cx - r, 0.0, cz - r),
		Vector3(cx + r, 0.06, cz + r)
	)


func _add_box_no_bottom(st: SurfaceTool, min_p: Vector3, max_p: Vector3) -> int:
	var x0: float = min_p.x
	var y0: float = min_p.y
	var z0: float = min_p.z
	var x1: float = max_p.x
	var y1: float = max_p.y
	var z1: float = max_p.z

	# 상단 (+Y)
	_add_quad(st, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP)
	# 북측 (-Z)
	_add_quad(st, Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3.FORWARD)
	# 남측 (+Z)
	_add_quad(st, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3.BACK)
	# 동측 (+X)
	_add_quad(st, Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3.RIGHT)
	# 서측 (-X)
	_add_quad(st, Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3.LEFT)

	return 5


func _add_quad(
	st: SurfaceTool,
	tl: Vector3,
	tr: Vector3,
	br: Vector3,
	bl: Vector3,
	normal: Vector3
) -> void:
	# Godot 4 front-face winding: 시계 방향(CW) (tl -> tr -> br, tl -> br -> bl)
	const UV_TL: Vector2 = Vector2(0.0, 0.0)
	const UV_TR: Vector2 = Vector2(1.0, 0.0)
	const UV_BR: Vector2 = Vector2(1.0, 1.0)
	const UV_BL: Vector2 = Vector2(0.0, 1.0)

	# Triangle 1: tl -> tr -> br
	st.set_normal(normal)
	st.set_uv(UV_TL)
	st.add_vertex(tl)

	st.set_normal(normal)
	st.set_uv(UV_TR)
	st.add_vertex(tr)

	st.set_normal(normal)
	st.set_uv(UV_BR)
	st.add_vertex(br)

	# Triangle 2: tl -> br -> bl
	st.set_normal(normal)
	st.set_uv(UV_TL)
	st.add_vertex(tl)

	st.set_normal(normal)
	st.set_uv(UV_BR)
	st.add_vertex(br)

	st.set_normal(normal)
	st.set_uv(UV_BL)
	st.add_vertex(bl)


func _finalize_mesh_node(
	node_name: String,
	st: SurfaceTool,
	quad_count: int,
	material: StandardMaterial3D
) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = node_name

	if quad_count > 0:
		st.index()
		var array_mesh: ArrayMesh = st.commit()
		mesh_instance.mesh = array_mesh
		mesh_instance.material_override = material

	add_child(mesh_instance)
	return mesh_instance


func _create_surface_material(
	texture_paths: Array[String],
	fallback_color: Color
) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.roughness = 0.9
	material.metallic = 0.0

	if use_pixel_filter:
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	else:
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var loaded_texture: Texture2D = _load_first_available_texture(texture_paths)
	if loaded_texture != null:
		material.albedo_texture = loaded_texture
		material.albedo_color = Color.WHITE
	else:
		material.albedo_color = fallback_color

	return material


func _create_solid_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	material.metallic = 0.0
	return material


func _load_first_available_texture(paths: Array[String]) -> Texture2D:
	for path: String in paths:
		if ResourceLoader.exists(path):
			var resource: Resource = load(path)
			if resource is Texture2D:
				return resource as Texture2D
		elif FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				return ImageTexture.create_from_image(img)
	return null
