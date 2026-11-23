class_name DungeonBuilder
extends Node3D

## MapData를 읽어 SurfaceTool + ArrayMesh로 보이는 면만(Face Culling) 절차적 생성한다.
## FloorMesh, CeilingMesh, WallMesh 3개의 MeshInstance3D를 구성하며,
## res://assets/textures/ 폴더의 텍스처가 있으면 자동 적용하고 없으면 폴백 색상으로 렌더링한다.

const WALL_TEXTURE_PATH: String = "res://assets/textures/wall.png"
const FLOOR_TEXTURE_PATH: String = "res://assets/textures/floor.png"
const CEILING_TEXTURE_PATH: String = "res://assets/textures/ceiling.png"

const WALL_FALLBACK_COLOR: Color = Color(0.35, 0.37, 0.42)
const FLOOR_FALLBACK_COLOR: Color = Color(0.22, 0.20, 0.18)
const CEILING_FALLBACK_COLOR: Color = Color(0.14, 0.14, 0.17)

@export_range(0.5, 10.0, 0.1) var tile_size: float = 2.0
@export_range(1.0, 10.0, 0.1) var wall_height: float = 2.2
@export var use_pixel_filter: bool = true

var floor_mesh_instance: MeshInstance3D
var ceiling_mesh_instance: MeshInstance3D
var wall_mesh_instance: MeshInstance3D


func _ready() -> void:
	build_dungeon()


func build_dungeon() -> void:
	_clear_existing_meshes()

	var floor_st: SurfaceTool = SurfaceTool.new()
	var ceiling_st: SurfaceTool = SurfaceTool.new()
	var wall_st: SurfaceTool = SurfaceTool.new()

	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ceiling_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half: float = tile_size * 0.5
	var h: float = wall_height
	var floor_quads: int = 0
	var ceiling_quads: int = 0
	var wall_quads: int = 0

	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var pos: Vector2i = Vector2i(gx, gy)
			if not MapData.is_walkable(pos):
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

			# 3. 인접 4방향이 벽이거나 맵 범위 밖일 때만 벽면 쿼드 생성 (안쪽을 향하는 노멀)
			# 북쪽 (gy - 1, -Z 방향 벽, 노멀 +Z)
			if MapData.is_wall(Vector2i(gx, gy - 1)):
				_add_quad(wall_st, nw_c, ne_c, ne_f, nw_f, Vector3.BACK)
				wall_quads += 1

			# 남쪽 (gy + 1, +Z 방향 벽, 노멀 -Z)
			if MapData.is_wall(Vector2i(gx, gy + 1)):
				_add_quad(wall_st, se_c, sw_c, sw_f, se_f, Vector3.FORWARD)
				wall_quads += 1

			# 동쪽 (gx + 1, +X 방향 벽, 노멀 -X)
			if MapData.is_wall(Vector2i(gx + 1, gy)):
				_add_quad(wall_st, ne_c, se_c, se_f, ne_f, Vector3.LEFT)
				wall_quads += 1

			# 서쪽 (gx - 1, -X 방향 벽, 노멀 +X)
			if MapData.is_wall(Vector2i(gx - 1, gy)):
				_add_quad(wall_st, sw_c, nw_c, nw_f, sw_f, Vector3.RIGHT)
				wall_quads += 1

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

	floor_mesh_instance = _finalize_mesh_node("FloorMesh", floor_st, floor_quads, floor_mat)
	ceiling_mesh_instance = _finalize_mesh_node("CeilingMesh", ceiling_st, ceiling_quads, ceiling_mat)
	wall_mesh_instance = _finalize_mesh_node("WallMesh", wall_st, wall_quads, wall_mat)


func _clear_existing_meshes() -> void:
	for mesh_name: String in ["FloorMesh", "CeilingMesh", "WallMesh"]:
		var existing: Node = get_node_or_null(mesh_name)
		if existing != null:
			remove_child(existing)
			existing.queue_free()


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
