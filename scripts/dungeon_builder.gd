class_name DungeonBuilder
extends Node3D

## MapData와 BiomeConfig를 읽어 SurfaceTool + ArrayMesh로 보이는 면만(Face Culling) 절차적 생성한다.
## - 실내 바이옴(dungeon): FloorMesh, CeilingMesh, WallMesh, DoorMesh + 기존 경로 하위 호환
## - 야외 바이옴(forest 등): 천장 생략, 벽 높이 완화, 나무줄기(TrunkMultiMesh), 수관 알파 카드(FoliageMultiMesh),
##   햇살 빛줄기(GodRayMesh) 또는 외부 3D 프롭(outdoor_prop_scenes: .glb/.tscn) 자동 인스턴싱
## - 고해상도 2D 텍스처 필터(LINEAR_WITH_MIPMAPS_ANISOTROPIC) 기본 적용 및 선택적 노멀맵(*_normal.png) 자동 연결

signal floor_built(floor_id: int, biome_id: String)

const STAIRS_DOWN_COLOR: Color = Color(0.24, 0.54, 0.72)
const STAIRS_UP_COLOR: Color = Color(0.76, 0.62, 0.26)
const EVENT_MARKER_COLOR: Color = Color(0.26, 0.64, 0.40)

const GENERATED_NODE_NAMES: Array[String] = [
	"FloorMesh",
	"CeilingMesh",
	"WallMesh",
	"DoorMesh",
	"StairsDownMesh",
	"StairsUpMesh",
	"EventMarkerMesh",
	"TrunkMultiMesh",
	"FoliageMultiMesh",
	"GodRayMesh",
	"OutdoorProps",
]

@export var game_state: GameState
@export_range(0.5, 10.0, 0.1) var tile_size: float = 2.0
@export_range(1.0, 10.0, 0.1) var wall_height: float = 2.2
@export_range(0.5, 1.2, 0.05) var outdoor_wall_height_scale: float = 0.85
@export var use_pixel_filter: bool = false
@export var enable_god_rays: bool = true
@export var outdoor_prop_scenes: Array[PackedScene] = []

var current_built_floor: int = MapData.START_FLOOR
var current_biome_id: String = BiomeConfig.DEFAULT_BIOME_ID

var floor_mesh_instance: MeshInstance3D
var ceiling_mesh_instance: MeshInstance3D
var wall_mesh_instance: MeshInstance3D
var door_mesh_instance: MeshInstance3D
var stairs_down_mesh_instance: MeshInstance3D
var stairs_up_mesh_instance: MeshInstance3D
var event_marker_mesh_instance: MeshInstance3D
var trunk_multimesh_instance: MultiMeshInstance3D
var foliage_multimesh_instance: MultiMeshInstance3D
var god_ray_mesh_instance: MeshInstance3D
var outdoor_props_root: Node3D


func _ready() -> void:
	var initial_floor: int = game_state.current_floor if game_state != null else MapData.START_FLOOR
	build_floor(initial_floor)


func build_dungeon() -> void:
	build_floor(current_built_floor)


func build_floor(floor_id: int) -> void:
	if not MapData.has_floor(floor_id):
		push_warning("DungeonBuilder: 존재하지 않는 층 ID입니다: %d" % floor_id)
		return

	var biome_id: String = MapData.get_floor_biome(floor_id)
	var biome: Dictionary = BiomeConfig.get_biome(biome_id)
	var resolved_biome_id: String = String(biome.get("id", BiomeConfig.DEFAULT_BIOME_ID))
	var is_outdoor: bool = bool(biome.get("is_outdoor", false))

	current_built_floor = floor_id
	current_biome_id = resolved_biome_id
	_clear_existing_meshes()

	var floor_st: SurfaceTool = SurfaceTool.new()
	var ceiling_st: SurfaceTool = SurfaceTool.new()
	var wall_st: SurfaceTool = SurfaceTool.new()
	var door_st: SurfaceTool = SurfaceTool.new()
	var stairs_down_st: SurfaceTool = SurfaceTool.new()
	var stairs_up_st: SurfaceTool = SurfaceTool.new()
	var event_marker_st: SurfaceTool = SurfaceTool.new()

	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not is_outdoor:
		ceiling_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	door_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs_down_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs_up_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	event_marker_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half: float = tile_size * 0.5
	var h: float = wall_height * outdoor_wall_height_scale if is_outdoor else wall_height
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

			# 벽 상단 / 천장 꼭짓점 (y = h)
			var nw_c: Vector3 = Vector3(x0, h, z0)
			var ne_c: Vector3 = Vector3(x1, h, z0)
			var se_c: Vector3 = Vector3(x1, h, z1)
			var sw_c: Vector3 = Vector3(x0, h, z1)

			# 1. 바닥 쿼드 (노멀 +Y)
			_add_quad(floor_st, nw_f, ne_f, se_f, sw_f, Vector3.UP)
			floor_quads += 1

			# 2. 천장 쿼드 (실내 바이옴에서만 생성, 야외 시 하늘 개방)
			if not is_outdoor:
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

	var floor_mat: StandardMaterial3D = _create_biome_material(resolved_biome_id, "floor")
	var wall_mat: StandardMaterial3D = _create_biome_material(resolved_biome_id, "wall")
	var door_mat: StandardMaterial3D = _create_biome_material(resolved_biome_id, "door")
	var stairs_down_mat: StandardMaterial3D = _create_solid_material(STAIRS_DOWN_COLOR)
	var stairs_up_mat: StandardMaterial3D = _create_solid_material(STAIRS_UP_COLOR)
	var event_marker_mat: StandardMaterial3D = _create_solid_material(EVENT_MARKER_COLOR)

	floor_mesh_instance = _finalize_mesh_node("FloorMesh", floor_st, floor_quads, floor_mat)
	if not is_outdoor:
		var ceiling_mat: StandardMaterial3D = _create_biome_material(resolved_biome_id, "ceiling")
		ceiling_mesh_instance = _finalize_mesh_node("CeilingMesh", ceiling_st, ceiling_quads, ceiling_mat)
	else:
		ceiling_mesh_instance = null
	wall_mesh_instance = _finalize_mesh_node("WallMesh", wall_st, wall_quads, wall_mat)
	door_mesh_instance = _finalize_mesh_node("DoorMesh", door_st, door_quads, door_mat)
	stairs_down_mesh_instance = _finalize_mesh_node("StairsDownMesh", stairs_down_st, stairs_down_quads, stairs_down_mat)
	stairs_up_mesh_instance = _finalize_mesh_node("StairsUpMesh", stairs_up_st, stairs_up_quads, stairs_up_mat)
	event_marker_mesh_instance = _finalize_mesh_node("EventMarkerMesh", event_marker_st, event_marker_quads, event_marker_mat)

	# 6. 야외 바이옴 전용 숲 프롭 / 외부 3D 프롭 / 햇살 빛줄기 생성
	if is_outdoor:
		_build_outdoor_layer(floor_id, resolved_biome_id, biome)

	floor_built.emit(floor_id, resolved_biome_id)


func _clear_existing_meshes() -> void:
	for node_name: String in GENERATED_NODE_NAMES:
		var existing: Node = get_node_or_null(node_name)
		if existing != null:
			remove_child(existing)
			existing.queue_free()

	floor_mesh_instance = null
	ceiling_mesh_instance = null
	wall_mesh_instance = null
	door_mesh_instance = null
	stairs_down_mesh_instance = null
	stairs_up_mesh_instance = null
	event_marker_mesh_instance = null
	trunk_multimesh_instance = null
	foliage_multimesh_instance = null
	god_ray_mesh_instance = null
	outdoor_props_root = null


func _build_outdoor_layer(floor_id: int, biome_id: String, biome: Dictionary) -> void:
	var valid_prop_scenes: Array[PackedScene] = _get_valid_outdoor_prop_scenes()
	if not valid_prop_scenes.is_empty():
		_build_external_outdoor_props(floor_id, valid_prop_scenes)
	else:
		_build_procedural_forest_props(floor_id, biome_id)

	if enable_god_rays:
		_build_god_rays(floor_id, biome)


func _get_valid_outdoor_prop_scenes() -> Array[PackedScene]:
	var valid: Array[PackedScene] = []
	for scene: PackedScene in outdoor_prop_scenes:
		if scene != null:
			valid.append(scene)
	return valid


func _collect_visible_wall_tiles(floor_id: int) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var pos: Vector2i = Vector2i(gx, gy)
			if not MapData.is_wall(pos, floor_id):
				continue
			if _is_adjacent_to_walkable(pos, floor_id):
				tiles.append(pos)
	return tiles


func _is_adjacent_to_walkable(pos: Vector2i, floor_id: int) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			if MapData.is_walkable(Vector2i(pos.x + dx, pos.y + dy), floor_id):
				return true
	return false


func _get_walkable_pull_vector(pos: Vector2i, floor_id: int) -> Vector2:
	var pull: Vector2 = Vector2.ZERO
	for dir: Vector2i in MapData.DIR_VECTORS:
		if MapData.is_walkable(pos + dir, floor_id):
			pull += Vector2(float(dir.x), float(dir.y))
	if pull.length_squared() > 0.001:
		return pull.normalized()
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 or dy == 0:
				continue
			if MapData.is_walkable(Vector2i(pos.x + dx, pos.y + dy), floor_id):
				pull += Vector2(float(dx), float(dy))
	return pull.normalized() if pull.length_squared() > 0.001 else Vector2.ZERO


func _build_external_outdoor_props(floor_id: int, prop_scenes: Array[PackedScene]) -> void:
	var wall_tiles: Array[Vector2i] = _collect_visible_wall_tiles(floor_id)
	if wall_tiles.is_empty():
		return

	var root: Node3D = Node3D.new()
	root.name = "OutdoorProps"
	add_child(root)
	outdoor_props_root = root

	var count: int = prop_scenes.size()
	for pos: Vector2i in wall_tiles:
		var scene_idx: int = _hash_int(pos.x, pos.y, 101) % count
		var scene: PackedScene = prop_scenes[scene_idx]
		var instance: Node = scene.instantiate()
		if instance == null:
			continue
		instance.name = "Prop_%d_%d" % [pos.x, pos.y]

		if instance is Node3D:
			var prop_3d: Node3D = instance as Node3D
			var world_pos: Vector3 = MapData.grid_to_world(pos, tile_size, 0.0)
			var quarter_turns: int = _hash_int(pos.x, pos.y, 202) % 4
			var yaw: float = float(quarter_turns) * (PI * 0.5)
			var scale_factor: float = lerpf(0.92, 1.08, _hash_float(pos.x, pos.y, 303))

			prop_3d.position = world_pos
			prop_3d.rotation = Vector3(0.0, yaw, 0.0)
			prop_3d.scale = Vector3.ONE * scale_factor

		root.add_child(instance)


func _build_procedural_forest_props(floor_id: int, biome_id: String) -> void:
	var wall_tiles: Array[Vector2i] = _collect_visible_wall_tiles(floor_id)
	if wall_tiles.is_empty():
		return

	var trunk_transforms: Array[Transform3D] = []
	var foliage_transforms: Array[Transform3D] = []
	var trunk_base_height: float = wall_height * 1.9

	for pos: Vector2i in wall_tiles:
		var cx: float = float(pos.x) * tile_size
		var cz: float = float(pos.y) * tile_size
		var pull: Vector2 = _get_walkable_pull_vector(pos, floor_id)

		# 나무줄기를 통로 쪽 벽 가장자리 근처에 자연스럽게 배치 (카메라 클리핑 방지 범위 내)
		var edge_bias: float = lerpf(0.20, 0.34, _hash_float(pos.x, pos.y, 11)) * tile_size
		var jitter_x: float = (_hash_float(pos.x, pos.y, 17) - 0.5) * tile_size * 0.24
		var jitter_z: float = (_hash_float(pos.x, pos.y, 23) - 0.5) * tile_size * 0.24
		var tx: float = cx + pull.x * edge_bias + jitter_x
		var tz: float = cz + pull.y * edge_bias + jitter_z

		var radius_scale: float = lerpf(0.84, 1.15, _hash_float(pos.x, pos.y, 31))
		var height_scale: float = lerpf(0.84, 1.02, _hash_float(pos.x, pos.y, 37))
		var trunk_yaw: float = _hash_float(pos.x, pos.y, 41) * TAU
		var tilt_x: float = (_hash_float(pos.x, pos.y, 43) - 0.5) * 0.08
		var tilt_z: float = (_hash_float(pos.x, pos.y, 47) - 0.5) * 0.08

		var trunk_basis: Basis = Basis.from_euler(Vector3(tilt_x, trunk_yaw, tilt_z))
		trunk_basis = trunk_basis.scaled(Vector3(radius_scale, height_scale, radius_scale))
		var trunk_origin: Vector3 = Vector3(tx, (trunk_base_height * height_scale) * 0.5 - 0.05, tz)
		trunk_transforms.append(Transform3D(trunk_basis, trunk_origin))

		# 수관/덩굴 교차 알파 카드 배치 (y = wall_height * 1.05 ~ 1.65)
		var canopy_pull: float = tile_size * 0.24
		var fx: float = tx + pull.x * canopy_pull
		var fz: float = tz + pull.y * canopy_pull
		var lower_y: float = wall_height * lerpf(1.05, 1.24, _hash_float(pos.x, pos.y, 53))
		var upper_y: float = wall_height * lerpf(1.42, 1.65, _hash_float(pos.x, pos.y, 59))
		var card_scale: float = lerpf(0.96, 1.24, _hash_float(pos.x, pos.y, 61))
		var base_yaw: float = _hash_float(pos.x, pos.y, 67) * TAU

		# 하단 수관(교차 2장: 벽 상단 직각 엣지 완화 + 덩굴 늘어짐)
		for k: int in range(2):
			var yaw: float = base_yaw + float(k) * (PI * 0.5)
			var pitch: float = lerpf(-0.14, 0.14, _hash_float(pos.x, pos.y, 71 + k * 7))
			var f_basis: Basis = Basis.from_euler(Vector3(pitch, yaw, 0.0)).scaled(Vector3.ONE * card_scale)
			foliage_transforms.append(Transform3D(f_basis, Vector3(fx, lower_y, fz)))

		# 상단 캐노피(교차 2장: 나무줄기 꼭대기를 자연스럽게 덮는 숲 실루엣)
		var upper_scale: float = card_scale * lerpf(1.08, 1.32, _hash_float(pos.x, pos.y, 83))
		for k: int in range(2):
			var yaw: float = base_yaw + (PI * 0.25) + float(k) * (PI * 0.5)
			var pitch: float = lerpf(-0.22, 0.22, _hash_float(pos.x, pos.y, 89 + k * 5))
			var f_basis: Basis = Basis.from_euler(Vector3(pitch, yaw, 0.0)).scaled(Vector3.ONE * upper_scale)
			foliage_transforms.append(Transform3D(f_basis, Vector3(tx, upper_y, tz)))

	# 1. TrunkMultiMesh 생성 (팔각 원기둥)
	var trunk_mesh: CylinderMesh = CylinderMesh.new()
	trunk_mesh.radial_segments = 8
	trunk_mesh.rings = 1
	trunk_mesh.height = trunk_base_height
	trunk_mesh.top_radius = tile_size * 0.11
	trunk_mesh.bottom_radius = tile_size * 0.18

	var trunk_mat: StandardMaterial3D = _create_biome_material(biome_id, "trunk")
	trunk_mat.uv1_scale = Vector3(1.0, 2.0, 1.0)
	trunk_mesh.material = trunk_mat

	var trunk_mm: MultiMesh = MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = trunk_mesh
	trunk_mm.instance_count = trunk_transforms.size()
	for i: int in range(trunk_transforms.size()):
		trunk_mm.set_instance_transform(i, trunk_transforms[i])

	var trunk_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	trunk_node.name = "TrunkMultiMesh"
	trunk_node.multimesh = trunk_mm
	add_child(trunk_node)
	trunk_multimesh_instance = trunk_node

	# 2. FoliageMultiMesh 생성 (양면 ALPHA_SCISSOR 교차 QuadMesh)
	var foliage_mesh: QuadMesh = QuadMesh.new()
	foliage_mesh.size = Vector2(tile_size * 1.42, tile_size * 1.15)

	var foliage_mat: StandardMaterial3D = _create_biome_material(biome_id, "foliage")
	foliage_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	foliage_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	foliage_mat.alpha_scissor_threshold = 0.5
	foliage_mat.roughness = 0.95
	foliage_mesh.material = foliage_mat

	var foliage_mm: MultiMesh = MultiMesh.new()
	foliage_mm.transform_format = MultiMesh.TRANSFORM_3D
	foliage_mm.mesh = foliage_mesh
	foliage_mm.instance_count = foliage_transforms.size()
	for i: int in range(foliage_transforms.size()):
		foliage_mm.set_instance_transform(i, foliage_transforms[i])

	var foliage_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	foliage_node.name = "FoliageMultiMesh"
	foliage_node.multimesh = foliage_mm
	add_child(foliage_node)
	foliage_multimesh_instance = foliage_node


func _build_god_rays(floor_id: int, biome: Dictionary) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ray_count: int = 0
	var ray_height: float = wall_height * 2.2
	var ray_slant: Vector3 = Vector3(0.62, 0.0, 0.36) * (tile_size * 0.55)
	var ray_half_width: float = tile_size * 0.42

	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var pos: Vector2i = Vector2i(gx, gy)
			if MapData.get_tile(pos, floor_id) != MapData.TILE_FLOOR:
				continue

			# 시작 타일 및 바로 앞 1칸은 시야 선명도를 위해 제외하고, 대표 지점 + 소수 통로에만 배치
			if pos == Vector2i(1, 1) or pos == Vector2i(2, 1):
				continue
			var is_featured_spot: bool = (pos == Vector2i(3, 1) or pos == Vector2i(6, 2))
			if not is_featured_spot and _hash_float(gx, gy, 131) >= 0.085:
				continue

			var cx: float = float(gx) * tile_size
			var cz: float = float(gy) * tile_size
			var base_center: Vector3 = Vector3(cx, 0.08, cz)
			var top_center: Vector3 = Vector3(cx, ray_height, cz) + ray_slant

			# 교차 2장의 대각선 빛줄기 리본(좌우·상하단 부드러운 알파 페이드 적용)
			_add_god_ray_ribbon(st, base_center, top_center, Vector3(ray_half_width, 0.0, -ray_half_width * 0.45))
			_add_god_ray_ribbon(st, base_center, top_center, Vector3(ray_half_width * 0.45, 0.0, ray_half_width))
			ray_count += 1

	if ray_count == 0:
		return

	st.index()
	var array_mesh: ArrayMesh = st.commit()

	var ray_mat: StandardMaterial3D = StandardMaterial3D.new()
	ray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ray_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ray_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ray_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ray_mat.albedo_color = biome.get("god_ray_color", Color(1.0, 0.94, 0.72, 0.12))
	ray_mat.vertex_color_use_as_albedo = true

	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = "GodRayMesh"
	mesh_instance.mesh = array_mesh
	mesh_instance.material_override = ray_mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	god_ray_mesh_instance = mesh_instance


func _add_god_ray_ribbon(
	st: SurfaceTool,
	base_center: Vector3,
	top_center: Vector3,
	half_side: Vector3
) -> void:
	# 세로(상하단 0 -> 중단 피크) + 가로(좌우 외곽 0 -> 중앙 1) 2축 소프트 페이드로 사각형 경계 제거
	var t_stops: Array[float] = [0.0, 0.24, 0.72, 1.0]
	var va_stops: Array[float] = [0.0, 0.58, 0.48, 0.0]
	var w_stops: Array[float] = [1.20, 1.0, 0.80, 0.62]
	var u_stops: Array[float] = [-1.0, 0.0, 1.0]
	var ha_stops: Array[float] = [0.0, 1.0, 0.0]

	for i: int in range(3):
		var t0: float = t_stops[i]
		var t1: float = t_stops[i + 1]
		var c0: Vector3 = base_center.lerp(top_center, t0)
		var c1: Vector3 = base_center.lerp(top_center, t1)
		var side0: Vector3 = half_side * w_stops[i]
		var side1: Vector3 = half_side * w_stops[i + 1]

		for j: int in range(2):
			var u0: float = u_stops[j]
			var u1: float = u_stops[j + 1]
			var bl: Vector3 = c0 + side0 * u0
			var br: Vector3 = c0 + side0 * u1
			var tl: Vector3 = c1 + side1 * u0
			var tr: Vector3 = c1 + side1 * u1

			var col_bl: Color = Color(1.0, 1.0, 1.0, va_stops[i] * ha_stops[j])
			var col_br: Color = Color(1.0, 1.0, 1.0, va_stops[i] * ha_stops[j + 1])
			var col_tl: Color = Color(1.0, 1.0, 1.0, va_stops[i + 1] * ha_stops[j])
			var col_tr: Color = Color(1.0, 1.0, 1.0, va_stops[i + 1] * ha_stops[j + 1])

			# Triangle 1: tl -> tr -> br
			st.set_color(col_tl)
			st.set_uv(Vector2((u0 + 1.0) * 0.5, t1))
			st.add_vertex(tl)
			st.set_color(col_tr)
			st.set_uv(Vector2((u1 + 1.0) * 0.5, t1))
			st.add_vertex(tr)
			st.set_color(col_br)
			st.set_uv(Vector2((u1 + 1.0) * 0.5, t0))
			st.add_vertex(br)

			# Triangle 2: tl -> br -> bl
			st.set_color(col_tl)
			st.set_uv(Vector2((u0 + 1.0) * 0.5, t1))
			st.add_vertex(tl)
			st.set_color(col_br)
			st.set_uv(Vector2((u1 + 1.0) * 0.5, t0))
			st.add_vertex(br)
			st.set_color(col_bl)
			st.set_uv(Vector2((u0 + 1.0) * 0.5, t0))
			st.add_vertex(bl)


func _hash_int(gx: int, gy: int, salt: int) -> int:
	var n: int = (gx * 73856093) ^ (gy * 19349663) ^ (salt * 83492791)
	n = ((n >> 13) ^ n) * 1274126177
	n = (n >> 16) ^ n
	return absi(n)


func _hash_float(gx: int, gy: int, salt: int) -> float:
	return float(_hash_int(gx, gy, salt) % 10000) / 10000.0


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
		st.generate_tangents()
		var array_mesh: ArrayMesh = st.commit()
		mesh_instance.mesh = array_mesh
		mesh_instance.material_override = material

	add_child(mesh_instance)
	return mesh_instance


func _create_biome_material(biome_id: String, slot: String) -> StandardMaterial3D:
	var texture_paths: Array[String] = BiomeConfig.get_texture_paths(biome_id, slot)
	var fallback_color: Color = BiomeConfig.get_fallback_color(biome_id, slot)
	return _create_surface_material(texture_paths, fallback_color)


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
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var loaded: Dictionary = _load_first_available_texture_info(texture_paths)
	var loaded_texture: Texture2D = loaded.get("texture", null) as Texture2D
	var loaded_path: String = String(loaded.get("path", ""))

	if loaded_texture != null:
		material.albedo_texture = loaded_texture
		material.albedo_color = Color.WHITE

		# 동일 폴더에 <파일명>_normal.png 가 있으면 노멀맵 자동 연결
		var normal_path: String = BiomeConfig.get_normal_map_path(loaded_path)
		var normal_texture: Texture2D = _load_texture_from_path(normal_path)
		if normal_texture != null:
			material.normal_enabled = true
			material.normal_texture = normal_texture
	else:
		material.albedo_color = fallback_color

	return material


func _create_solid_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	material.metallic = 0.0
	return material


func _load_first_available_texture_info(paths: Array[String]) -> Dictionary:
	for path: String in paths:
		var tex: Texture2D = _load_texture_from_path(path)
		if tex != null:
			return {
				"texture": tex,
				"path": path,
			}
	return {}


func _load_texture_from_path(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var resource: Resource = load(path)
		if resource is Texture2D:
			return resource as Texture2D
	elif FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			if not use_pixel_filter and not img.has_mipmaps():
				img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	return null
