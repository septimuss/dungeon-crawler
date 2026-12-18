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

const PROP_PBR_WOOD_PATH: String = "res://assets/textures/props/pbr_2k/wood"
const PROP_PBR_METAL_PATH: String = "res://assets/textures/props/pbr_2k/metal"
const PROP_PBR_TERRACOTTA_PATH: String = "res://assets/textures/props/pbr_2k/terracotta"
const PROP_PBR_DEFAULT_STONE_PATH: String = "res://assets/textures/dungeon/pbr_2k/trim"
const PROP_PBR_SKIP_KEYWORDS: Array[String] = [
	"water",
	"glow",
	"emissive",
	"interior",
	"cavity",
	"shadow",
	"wood_dark",
]
const PROP_PBR_WOOD_KEYWORDS: Array[String] = ["wood", "plank", "oak", "timber"]
const PROP_PBR_METAL_KEYWORDS: Array[String] = ["iron", "metal", "bronze", "brass", "lock", "band", "chain", "steel"]
const PROP_PBR_TERRACOTTA_KEYWORDS: Array[String] = ["clay", "terracotta", "ceramic", "pottery", "urn"]
const PROP_PBR_STONE_KEYWORDS: Array[String] = [
	"stone",
	"rock",
	"plaque",
	"tablet",
	"basin",
	"medallion",
	"relief",
	"carved",
	"marble",
	"trim",
	"dry",
]

const GENERATED_NODE_NAMES: Array[String] = [
	"FloorMesh",
	"SwampFloorMesh",
	"WaterFloorMesh",
	"ArenaSandFloorMesh",
	"CeilingMesh",
	"WallMesh",
	"DoorMesh",
	"DoorLintelMesh",
	"StairsDownMesh",
	"StairsUpMesh",
	"EventMarkerMesh",
	"TrunkMultiMesh",
	"FoliageMultiMesh",
	"GodRayMesh",
	"OutdoorProps",
	"EventProps",
	"DecorProps",
	"LanternLights",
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
var last_default_floor_quad_count: int = 0
var last_swamp_floor_quad_count: int = 0
var last_water_floor_quad_count: int = 0
var last_arena_sand_floor_quad_count: int = 0
var last_wall_quad_count: int = 0
var last_door_height: float = 0.0
var last_modular_plan: Dictionary = {}
var last_canopy_transforms: Array[Transform3D] = []
var last_event_marker_positions: Array[Vector2i] = []

var _biome_modular_overrides: Dictionary = {}
var _modular_wall_mesh_overrides: Array[Mesh] = []
var _modular_tree_mesh_overrides: Array[Mesh] = []
var _modular_corner_mesh_overrides: Array[Mesh] = []
var _modular_canopy_mesh_overrides: Array[Mesh] = []
var _modular_base_prop_mesh_overrides: Array[Mesh] = []
var _modular_vault_rib_mesh_overrides: Array[Mesh] = []
var _event_prop_nodes: Dictionary = {}
var _event_prop_meta: Dictionary = {}
var _decor_prop_nodes: Dictionary = {}
var _prop_pbr_cache: Dictionary = {}
var _current_biome_trim_pbr_path: String = ""
var _local_asset_registry: AssetRegistry = null

var floor_mesh_instance: MeshInstance3D
var swamp_floor_mesh_instance: MeshInstance3D
var water_floor_mesh_instance: MeshInstance3D
var arena_sand_floor_mesh_instance: MeshInstance3D
var ceiling_mesh_instance: MeshInstance3D
var wall_mesh_instance: MeshInstance3D
var door_mesh_instance: MeshInstance3D
var door_lintel_mesh_instance: MeshInstance3D
var stairs_down_mesh_instance: MeshInstance3D
var stairs_up_mesh_instance: MeshInstance3D
var event_marker_mesh_instance: MeshInstance3D
var trunk_multimesh_instance: MultiMeshInstance3D
var foliage_multimesh_instance: MultiMeshInstance3D
var god_ray_mesh_instance: MeshInstance3D
var outdoor_props_root: Node3D
var event_props_root: Node3D
var decor_props_root: Node3D
var lantern_lights_root: Node3D


func _ready() -> void:
	var initial_floor: int = game_state.current_floor if game_state != null else MapData.START_FLOOR
	build_floor(initial_floor)


func _exit_tree() -> void:
	_prop_pbr_cache.clear()
	if _local_asset_registry != null:
		_local_asset_registry.clear_cache()


func set_biome_modular_override(biome_id: String, config: BiomeConfig) -> void:
	if biome_id.is_empty():
		return
	if config == null:
		_biome_modular_overrides.erase(biome_id)
	else:
		_biome_modular_overrides[biome_id] = config


func clear_biome_modular_overrides() -> void:
	_biome_modular_overrides.clear()


func set_modular_mesh_overrides(wall_meshes: Array[Mesh], tree_meshes: Array[Mesh] = []) -> void:
	_modular_wall_mesh_overrides = wall_meshes.duplicate()
	_modular_tree_mesh_overrides = tree_meshes.duplicate()


func set_modular_detail_mesh_overrides(
	corner_meshes: Array[Mesh] = [],
	canopy_meshes: Array[Mesh] = [],
	base_prop_meshes: Array[Mesh] = []
) -> void:
	_modular_corner_mesh_overrides = corner_meshes.duplicate()
	_modular_canopy_mesh_overrides = canopy_meshes.duplicate()
	_modular_base_prop_mesh_overrides = base_prop_meshes.duplicate()


func clear_modular_mesh_overrides() -> void:
	_modular_wall_mesh_overrides.clear()
	_modular_tree_mesh_overrides.clear()
	_modular_corner_mesh_overrides.clear()
	_modular_canopy_mesh_overrides.clear()
	_modular_base_prop_mesh_overrides.clear()
	_modular_vault_rib_mesh_overrides.clear()


func get_event_prop_node(event_id: String) -> Node3D:
	if _event_prop_nodes.has(event_id):
		var node: Variant = _event_prop_nodes[event_id]
		if is_instance_valid(node) and node is Node3D:
			return node as Node3D
	return null


func get_decor_prop_node(decor_id: String) -> Node3D:
	if _decor_prop_nodes.has(decor_id):
		var node: Variant = _decor_prop_nodes[decor_id]
		if is_instance_valid(node) and node is Node3D:
			return node as Node3D
	return null


func set_event_prop_visible(event_id: String, is_visible: bool) -> void:
	var node: Node3D = get_event_prop_node(event_id)
	if node != null:
		node.visible = is_visible


func set_event_prop_state(event_id: String, state_name: String) -> void:
	var holder: Node3D = get_event_prop_node(event_id)
	if holder == null or not _event_prop_meta.has(event_id):
		return
	var meta: Dictionary = _event_prop_meta[event_id] as Dictionary
	if not meta.has("state_scenes"):
		return
	var state_scenes: Dictionary = meta["state_scenes"] as Dictionary
	var world_base: Vector3 = meta.get("world_base", holder.position) as Vector3
	_apply_state_scene_to_holder(holder, state_scenes, state_name, world_base)
	meta["current_state"] = state_name


func sync_triggered_event_props(triggered_ids: Dictionary) -> void:
	for ev_id_key: Variant in _event_prop_meta.keys():
		var ev_id: String = String(ev_id_key)
		var meta: Dictionary = _event_prop_meta[ev_id_key] as Dictionary
		if not bool(meta.get("hide_when_triggered", false)):
			continue
		var is_triggered: bool = bool(triggered_ids.get(ev_id, false))
		set_event_prop_visible(ev_id, not is_triggered)


func sync_event_prop_states(triggered_ids: Dictionary, event_states: Dictionary) -> void:
	for ev_id_key: Variant in _event_prop_meta.keys():
		var ev_id: String = String(ev_id_key)
		var meta: Dictionary = _event_prop_meta[ev_id_key] as Dictionary
		if meta.has("state_scenes"):
			var target_state: String = String(event_states.get(ev_id, "default")).strip_edges()
			if target_state.is_empty():
				target_state = "default"
			set_event_prop_state(ev_id, target_state)
	sync_triggered_event_props(triggered_ids)


func clear_dungeon() -> void:
	_clear_existing_meshes()


## SPEC-29: 수동 장식(DecorProps) 9종 고정 앵커의 타일 로컬 Transform3D를 계산한다.
## 로컬 -Z가 통로 정면을 향하는 프로젝트 3D 모듈 규약을 따른다.
static func resolve_decor_anchor_transform(anchor: String, tile_sz: float = 2.0) -> Transform3D:
	var half: float = tile_sz * 0.5
	const WALL_MARGIN: float = 0.04
	const CORNER_INSET: float = 0.25
	var wall_d: float = half - WALL_MARGIN
	var corner_d: float = half - CORNER_INSET

	var clean: String = anchor.strip_edges().to_lower()
	var offset: Vector3 = Vector3.ZERO
	var rot_y_deg: float = 0.0

	match clean:
		"north_wall":
			offset = Vector3(0.0, 0.0, -wall_d)
			rot_y_deg = 180.0
		"south_wall":
			offset = Vector3(0.0, 0.0, wall_d)
			rot_y_deg = 0.0
		"east_wall":
			offset = Vector3(wall_d, 0.0, 0.0)
			rot_y_deg = 90.0
		"west_wall":
			offset = Vector3(-wall_d, 0.0, 0.0)
			rot_y_deg = -90.0
		"ne_corner":
			offset = Vector3(corner_d, 0.0, -corner_d)
			rot_y_deg = 135.0
		"nw_corner":
			offset = Vector3(-corner_d, 0.0, -corner_d)
			rot_y_deg = -135.0
		"se_corner":
			offset = Vector3(corner_d, 0.0, corner_d)
			rot_y_deg = 45.0
		"sw_corner":
			offset = Vector3(-corner_d, 0.0, corner_d)
			rot_y_deg = -45.0
		_:
			offset = Vector3.ZERO
			rot_y_deg = 0.0

	return Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y_deg)), offset)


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

	var modular_cfg: BiomeConfig = _resolve_modular_edge_config(resolved_biome_id, biome)
	_current_biome_trim_pbr_path = modular_cfg.pbr_trim_base_path.strip_edges()
	var use_modular_edges: bool = modular_cfg.use_modular_edges
	var modular_wall_meshes: Array[Mesh] = []
	var modular_grate_wall_mesh: Mesh = null
	var modular_tree_meshes: Array[Mesh] = []
	var modular_corner_meshes: Array[Mesh] = []
	var modular_canopy_meshes: Array[Mesh] = []
	var modular_base_prop_meshes: Array[Mesh] = []
	var modular_vault_rib_meshes: Array[Mesh] = []
	var modular_plan: Dictionary = {}
	var modular_edge_lookup: Dictionary = {}

	if use_modular_edges:
		if modular_cfg.enable_modular_walls:
			modular_wall_meshes = _resolve_module_meshes(modular_cfg.modular_wall_paths, _modular_wall_mesh_overrides)
			if not modular_cfg.modular_grate_wall_path.is_empty():
				modular_grate_wall_mesh = _get_asset_registry().load_static_module_mesh(modular_cfg.modular_grate_wall_path)
		if modular_cfg.enable_modular_trees:
			modular_tree_meshes = _resolve_module_meshes(modular_cfg.modular_tree_paths, _modular_tree_mesh_overrides)
		if modular_cfg.enable_modular_corners:
			modular_corner_meshes = _resolve_module_meshes(modular_cfg.modular_outer_corner_paths, _modular_corner_mesh_overrides)
		if modular_cfg.enable_modular_trees:
			modular_canopy_meshes = _resolve_module_meshes(modular_cfg.modular_canopy_paths, _modular_canopy_mesh_overrides)
		if modular_cfg.enable_modular_edge_props:
			modular_base_prop_meshes = _resolve_module_meshes(modular_cfg.modular_base_prop_paths, _modular_base_prop_mesh_overrides)
		if modular_cfg.enable_modular_vault_ribs:
			modular_vault_rib_meshes = _resolve_module_meshes(modular_cfg.modular_vault_rib_paths, _modular_vault_rib_mesh_overrides)
		var extra_reserved: Array[Vector2i] = MapData.get_floor_extra_reserved_cells(floor_id)
		modular_plan = DungeonEdgePlanner.generate(
			floor_id,
			tile_size,
			modular_cfg.edge_region_size,
			modular_cfg.modular_tree_density_pct,
			modular_cfg.modular_tree_min_spacing,
			extra_reserved,
			maxi(modular_wall_meshes.size(), 1),
			maxi(modular_tree_meshes.size(), 1),
			maxi(modular_corner_meshes.size(), 1),
			modular_cfg.modular_base_prop_density_pct,
			maxi(modular_base_prop_meshes.size(), 1),
			DungeonEdgePlanner.DEFAULT_MIN_EVENT_CLEARANCE,
			modular_cfg.modular_edge_prop_height_offset,
			modular_cfg.enable_modular_vault_ribs,
			modular_cfg.vault_rib_stride,
			maxi(modular_vault_rib_meshes.size(), 1)
		)
		last_modular_plan = modular_plan
		if modular_cfg.enable_modular_walls and not modular_wall_meshes.is_empty():
			modular_edge_lookup = modular_plan.get("edge_lookup", {}) as Dictionary

	var floor_st: SurfaceTool = SurfaceTool.new()
	var swamp_floor_st: SurfaceTool = SurfaceTool.new()
	var water_floor_st: SurfaceTool = SurfaceTool.new()
	var arena_sand_floor_st: SurfaceTool = SurfaceTool.new()
	var ceiling_st: SurfaceTool = SurfaceTool.new()
	var wall_st: SurfaceTool = SurfaceTool.new()
	var door_st: SurfaceTool = SurfaceTool.new()
	var door_lintel_st: SurfaceTool = SurfaceTool.new()
	var stairs_down_st: SurfaceTool = SurfaceTool.new()
	var stairs_up_st: SurfaceTool = SurfaceTool.new()
	var event_marker_st: SurfaceTool = SurfaceTool.new()

	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	swamp_floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	water_floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	arena_sand_floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not is_outdoor:
		ceiling_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	door_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	door_lintel_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs_down_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	stairs_up_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	event_marker_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half: float = tile_size * 0.5
	var outdoor_wall_height: float = wall_height * outdoor_wall_height_scale
	var indoor_wall_height: float = maxf(modular_cfg.indoor_ceiling_height, wall_height)
	var wall_h: float = outdoor_wall_height if is_outdoor else indoor_wall_height
	var door_height: float = wall_height * float(biome.get("wall_height_scale", 1.0)) if is_outdoor else wall_height
	last_door_height = door_height
	var floor_quads: int = 0
	var swamp_floor_quads: int = 0
	var water_floor_quads: int = 0
	var arena_sand_floor_quads: int = 0
	var swamp_cells: Array[Vector2i] = []
	var ceiling_quads: int = 0
	var wall_quads: int = 0
	var door_quads: int = 0
	var door_lintel_quads: int = 0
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

			# 벽 상단 / 천장 꼭짓점 (y = wall_h)
			var nw_c: Vector3 = Vector3(x0, wall_h, z0)
			var ne_c: Vector3 = Vector3(x1, wall_h, z0)
			var se_c: Vector3 = Vector3(x1, wall_h, z1)
			var sw_c: Vector3 = Vector3(x0, wall_h, z1)

			# 1. 바닥 쿼드 (노멀 +Y) — "swamp" / "water" / "arena_sand" 태그는 전용 바닥 메시로 완전 분리(동일 평면 중복 0개)
			var surface_tag: String = MapData.get_surface_tag(pos, floor_id)
			if surface_tag == "swamp":
				_add_quad(swamp_floor_st, nw_f, ne_f, se_f, sw_f, Vector3.UP)
				swamp_floor_quads += 1
				swamp_cells.append(pos)
			elif surface_tag == "water":
				_add_quad(water_floor_st, nw_f, ne_f, se_f, sw_f, Vector3.UP)
				water_floor_quads += 1
			elif surface_tag == "arena_sand":
				_add_quad(arena_sand_floor_st, nw_f, ne_f, se_f, sw_f, Vector3.UP)
				arena_sand_floor_quads += 1
			else:
				_add_quad(floor_st, nw_f, ne_f, se_f, sw_f, Vector3.UP)
				floor_quads += 1

			# 2. 천장 쿼드 (실내 바이옴에서만 생성, 야외 시 하늘 개방; enable_arched_ceiling=true 시 배럴/교차 볼트 아치)
			if not is_outdoor:
				if modular_cfg.enable_arched_ceiling:
					ceiling_quads += _add_arched_ceiling_tile(
						ceiling_st,
						pos,
						floor_id,
						cx,
						cz,
						wall_h,
						modular_cfg.arched_ceiling_spring_y,
						modular_cfg.arched_ceiling_segments
					)
				else:
					_add_quad(ceiling_st, sw_c, se_c, ne_c, nw_c, Vector3.DOWN)
					ceiling_quads += 1

			# 3. 인접 4방향이 벽(1)이거나 맵 범위 밖일 때만 벽면 쿼드 생성 (모듈 벽 활성 시 해당 노출면 생략)
			if MapData.is_wall(Vector2i(gx, gy - 1), floor_id) and not modular_edge_lookup.has(Vector3i(gx, gy, 0)):
				_add_quad(wall_st, nw_c, ne_c, ne_f, nw_f, Vector3.BACK)
				wall_quads += 1

			if MapData.is_wall(Vector2i(gx, gy + 1), floor_id) and not modular_edge_lookup.has(Vector3i(gx, gy, 2)):
				_add_quad(wall_st, se_c, sw_c, sw_f, se_f, Vector3.FORWARD)
				wall_quads += 1

			if MapData.is_wall(Vector2i(gx + 1, gy), floor_id) and not modular_edge_lookup.has(Vector3i(gx, gy, 1)):
				_add_quad(wall_st, ne_c, se_c, se_f, ne_f, Vector3.LEFT)
				wall_quads += 1

			if MapData.is_wall(Vector2i(gx - 1, gy), floor_id) and not modular_edge_lookup.has(Vector3i(gx, gy, 3)):
				_add_quad(wall_st, sw_c, nw_c, nw_f, sw_f, Vector3.RIGHT)
				wall_quads += 1

			# 4. 문(2) 타일인 경우 인접 벽 방향에 맞춰 타일 중앙에 양면 얇은 문짝 생성 (door_height 독립 유지)
			if MapData.is_door(pos, floor_id):
				door_quads += _add_door_geometry(door_st, pos, floor_id, cx, cz, x0, x1, z0, z1, door_height)
				if not is_outdoor and wall_h > door_height + 0.001:
					door_lintel_quads += _add_door_lintel_geometry(
						door_lintel_st, pos, floor_id, cx, cz, x0, x1, z0, z1, door_height, wall_h
					)

	last_default_floor_quad_count = floor_quads
	last_swamp_floor_quad_count = swamp_floor_quads
	last_water_floor_quad_count = water_floor_quads
	last_arena_sand_floor_quad_count = arena_sand_floor_quads
	last_wall_quad_count = wall_quads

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
			if not _will_spawn_3d_event_prop(ev):
				event_marker_quads += _add_event_plinth_marker(event_marker_st, cx, cz)
				last_event_marker_positions.append(ev_pos)

	var floor_mat: StandardMaterial3D = _resolve_pbr_floor_material(modular_cfg)
	if floor_mat == null:
		floor_mat = _create_biome_material(resolved_biome_id, "floor")
	var wall_mat: StandardMaterial3D = _create_biome_material(resolved_biome_id, "wall")
	var door_mat: StandardMaterial3D = _create_biome_material(resolved_biome_id, "door")
	var stairs_down_mat: StandardMaterial3D = _create_solid_material(STAIRS_DOWN_COLOR)
	var stairs_up_mat: StandardMaterial3D = _create_solid_material(STAIRS_UP_COLOR)
	var event_marker_mat: StandardMaterial3D = _create_solid_material(EVENT_MARKER_COLOR)

	floor_mesh_instance = _finalize_mesh_node("FloorMesh", floor_st, floor_quads, floor_mat)
	if swamp_floor_quads > 0:
		var swamp_mat: StandardMaterial3D = _create_swamp_floor_material(resolved_biome_id, modular_cfg)
		swamp_floor_mesh_instance = _finalize_mesh_node("SwampFloorMesh", swamp_floor_st, swamp_floor_quads, swamp_mat)
	else:
		swamp_floor_mesh_instance = null
	if water_floor_quads > 0:
		var water_mat: StandardMaterial3D = _create_water_floor_material(resolved_biome_id, modular_cfg)
		water_floor_mesh_instance = _finalize_mesh_node("WaterFloorMesh", water_floor_st, water_floor_quads, water_mat)
	else:
		water_floor_mesh_instance = null
	if arena_sand_floor_quads > 0:
		var sand_mat: StandardMaterial3D = _resolve_pbr_sand_material(modular_cfg)
		if sand_mat == null:
			sand_mat = _create_biome_material(resolved_biome_id, "floor")
		arena_sand_floor_mesh_instance = _finalize_mesh_node("ArenaSandFloorMesh", arena_sand_floor_st, arena_sand_floor_quads, sand_mat)
	else:
		arena_sand_floor_mesh_instance = null
	if not is_outdoor:
		var ceiling_mat: StandardMaterial3D = _resolve_pbr_ceiling_material(modular_cfg)
		if ceiling_mat == null:
			ceiling_mat = _resolve_pbr_wall_rock_material(modular_cfg)
		if ceiling_mat == null:
			ceiling_mat = _create_biome_material(resolved_biome_id, "ceiling")
		ceiling_mesh_instance = _finalize_mesh_node("CeilingMesh", ceiling_st, ceiling_quads, ceiling_mat)
	else:
		ceiling_mesh_instance = null
	wall_mesh_instance = _finalize_mesh_node("WallMesh", wall_st, wall_quads, wall_mat)
	door_mesh_instance = _finalize_mesh_node("DoorMesh", door_st, door_quads, door_mat)
	if door_lintel_quads > 0:
		var lintel_mat: StandardMaterial3D = _resolve_pbr_trim_material(modular_cfg)
		if lintel_mat == null:
			lintel_mat = _resolve_pbr_wall_rock_material(modular_cfg)
		if lintel_mat == null:
			lintel_mat = wall_mat
		door_lintel_mesh_instance = _finalize_mesh_node("DoorLintelMesh", door_lintel_st, door_lintel_quads, lintel_mat)
	else:
		door_lintel_mesh_instance = null
	stairs_down_mesh_instance = _finalize_mesh_node("StairsDownMesh", stairs_down_st, stairs_down_quads, stairs_down_mat)
	stairs_up_mesh_instance = _finalize_mesh_node("StairsUpMesh", stairs_up_st, stairs_up_quads, stairs_up_mat)
	event_marker_mesh_instance = _finalize_mesh_node("EventMarkerMesh", event_marker_st, event_marker_quads, event_marker_mat)

	# 6. 야외 바이옴 전용 숲 프롭 / 모듈형 3D 경계·디테일 레이어 / 외부 3D 프롭 / 햇살 빛줄기 생성
	if is_outdoor:
		if use_modular_edges:
			_build_modular_outdoor_layer(
				floor_id,
				resolved_biome_id,
				biome,
				modular_cfg,
				modular_plan,
				modular_wall_meshes,
				modular_tree_meshes,
				modular_corner_meshes,
				modular_canopy_meshes,
				modular_base_prop_meshes,
				modular_vault_rib_meshes,
				swamp_cells,
				modular_grate_wall_mesh
			)
		else:
			_build_outdoor_layer(floor_id, resolved_biome_id, biome)
	elif use_modular_edges:
		_build_modular_props_container(
			floor_id,
			modular_cfg,
			modular_plan,
			modular_wall_meshes,
			modular_tree_meshes,
			modular_corner_meshes,
			modular_canopy_meshes,
			modular_base_prop_meshes,
			modular_vault_rib_meshes,
			modular_grate_wall_mesh
		)
		if modular_cfg.lantern_lights_enabled:
			_build_lantern_lights(floor_id, modular_cfg, modular_plan, not modular_base_prop_meshes.is_empty())
		if not swamp_cells.is_empty():
			_build_swamp_surface_effects(swamp_cells, modular_cfg)

	# 7. 실내·실외 공통 이벤트 3D 오브젝트(EventProps) 및 수동 장식(DecorProps) 생성 + 상태 복원
	_build_event_props(floor_id)
	_build_decor_props(floor_id)
	if game_state != null:
		sync_event_prop_states(game_state.triggered_events, game_state.event_states)

	floor_built.emit(floor_id, resolved_biome_id)


func _clear_existing_meshes() -> void:
	for node_name: String in GENERATED_NODE_NAMES:
		var existing: Node = get_node_or_null(node_name)
		if existing != null:
			remove_child(existing)
			existing.free()

	floor_mesh_instance = null
	swamp_floor_mesh_instance = null
	water_floor_mesh_instance = null
	arena_sand_floor_mesh_instance = null
	ceiling_mesh_instance = null
	wall_mesh_instance = null
	door_mesh_instance = null
	door_lintel_mesh_instance = null
	stairs_down_mesh_instance = null
	stairs_up_mesh_instance = null
	event_marker_mesh_instance = null
	trunk_multimesh_instance = null
	foliage_multimesh_instance = null
	god_ray_mesh_instance = null
	outdoor_props_root = null
	event_props_root = null
	decor_props_root = null
	lantern_lights_root = null
	last_default_floor_quad_count = 0
	last_swamp_floor_quad_count = 0
	last_water_floor_quad_count = 0
	last_arena_sand_floor_quad_count = 0
	last_wall_quad_count = 0
	last_door_height = 0.0
	last_modular_plan = {}
	last_canopy_transforms.clear()
	last_event_marker_positions.clear()
	_event_prop_nodes.clear()
	_event_prop_meta.clear()
	_decor_prop_nodes.clear()
	_prop_pbr_cache.clear()


func _resolve_modular_edge_config(biome_id: String, biome: Dictionary) -> BiomeConfig:
	if _biome_modular_overrides.has(biome_id):
		var override_cfg: Variant = _biome_modular_overrides[biome_id]
		if override_cfg is BiomeConfig:
			return override_cfg as BiomeConfig
	return BiomeConfig.from_biome_dict(biome)


func _get_asset_registry() -> AssetRegistry:
	if game_state != null and game_state.asset_registry != null:
		return game_state.asset_registry
	if _local_asset_registry == null:
		_local_asset_registry = AssetRegistry.new()
		_local_asset_registry.use_pixel_filter = use_pixel_filter
	return _local_asset_registry


func _resolve_pbr_floor_material(modular_cfg: BiomeConfig) -> StandardMaterial3D:
	if modular_cfg == null or modular_cfg.pbr_floor_base_path.is_empty():
		return null
	return _get_asset_registry().load_pbr_material({
		"base_path": modular_cfg.pbr_floor_base_path,
		"normal_scale": modular_cfg.pbr_normal_scale,
		"triplanar": false,
		"uv1_scale": Vector3.ONE,
		"cull_mode": BaseMaterial3D.CULL_DISABLED,
	})


func _resolve_pbr_wall_rock_material(modular_cfg: BiomeConfig) -> StandardMaterial3D:
	if modular_cfg == null or modular_cfg.pbr_wall_rock_base_path.is_empty():
		return null
	return _get_asset_registry().load_pbr_material({
		"base_path": modular_cfg.pbr_wall_rock_base_path,
		"normal_scale": modular_cfg.pbr_normal_scale,
		"use_triplanar": modular_cfg.pbr_wall_use_triplanar,
		"triplanar_scale": modular_cfg.pbr_wall_rock_scale,
		"triplanar_sharpness": modular_cfg.pbr_rock_triplanar_sharpness,
		"uv1_scale": Vector3.ONE,
		"cull_mode": BaseMaterial3D.CULL_DISABLED,
	})


func _resolve_pbr_ceiling_material(modular_cfg: BiomeConfig) -> StandardMaterial3D:
	if modular_cfg == null or modular_cfg.pbr_ceiling_base_path.is_empty():
		return null
	return _get_asset_registry().load_pbr_material({
		"base_path": modular_cfg.pbr_ceiling_base_path,
		"normal_scale": modular_cfg.pbr_normal_scale,
		"use_triplanar": false,
		"uv1_scale": Vector3.ONE,
		"cull_mode": BaseMaterial3D.CULL_DISABLED,
	})


func _resolve_pbr_trim_material(modular_cfg: BiomeConfig) -> StandardMaterial3D:
	if modular_cfg == null or modular_cfg.pbr_trim_base_path.is_empty():
		return null
	return _get_asset_registry().load_pbr_material({
		"base_path": modular_cfg.pbr_trim_base_path,
		"normal_scale": modular_cfg.pbr_normal_scale,
		"use_triplanar": false,
		"uv1_scale": Vector3.ONE,
		"cull_mode": BaseMaterial3D.CULL_DISABLED,
	})


func _resolve_pbr_grate_material(modular_cfg: BiomeConfig) -> StandardMaterial3D:
	if modular_cfg == null or modular_cfg.pbr_grate_base_path.is_empty():
		return null
	return _get_asset_registry().load_pbr_material({
		"base_path": modular_cfg.pbr_grate_base_path,
		"normal_scale": modular_cfg.pbr_normal_scale,
		"use_triplanar": false,
		"uv1_scale": Vector3.ONE,
		"metallic": 0.64,
		"cull_mode": BaseMaterial3D.CULL_DISABLED,
	})


func _resolve_pbr_sand_material(modular_cfg: BiomeConfig) -> StandardMaterial3D:
	if modular_cfg == null or modular_cfg.pbr_sand_base_path.is_empty():
		return null
	return _get_asset_registry().load_pbr_material({
		"base_path": modular_cfg.pbr_sand_base_path,
		"normal_scale": modular_cfg.pbr_normal_scale,
		"use_triplanar": false,
		"uv1_scale": Vector3.ONE,
		"metallic": 0.0,
		"cull_mode": BaseMaterial3D.CULL_DISABLED,
	})


func _resolve_pbr_tree_bark_material(modular_cfg: BiomeConfig) -> StandardMaterial3D:
	if modular_cfg == null or modular_cfg.pbr_tree_bark_base_path.is_empty():
		return null
	return _get_asset_registry().load_pbr_material({
		"base_path": modular_cfg.pbr_tree_bark_base_path,
		"normal_scale": modular_cfg.pbr_normal_scale,
		"triplanar": false,
		"uv1_scale": Vector3(modular_cfg.pbr_bark_uv_scale.x, modular_cfg.pbr_bark_uv_scale.y, 1.0),
		"cull_mode": BaseMaterial3D.CULL_DISABLED,
	})


func _resolve_module_meshes(paths: PackedStringArray, overrides: Array[Mesh]) -> Array[Mesh]:
	var result: Array[Mesh] = []
	if not overrides.is_empty():
		for m: Mesh in overrides:
			if m != null:
				result.append(m)
		return result

	if paths.is_empty():
		return result

	var registry: AssetRegistry = _get_asset_registry()
	for path: String in paths:
		var loaded: Mesh = registry.load_static_module_mesh(path)
		if loaded != null:
			result.append(loaded)
	return result


func _ensure_outdoor_props_root() -> Node3D:
	if outdoor_props_root != null and is_instance_valid(outdoor_props_root):
		return outdoor_props_root
	var root: Node3D = Node3D.new()
	root.name = "OutdoorProps"
	add_child(root)
	outdoor_props_root = root
	return root


func _ensure_event_props_root() -> Node3D:
	if event_props_root != null and is_instance_valid(event_props_root):
		return event_props_root
	var root: Node3D = Node3D.new()
	root.name = "EventProps"
	add_child(root)
	event_props_root = root
	return root


func _ensure_decor_props_root() -> Node3D:
	if decor_props_root != null and is_instance_valid(decor_props_root):
		return decor_props_root
	var root: Node3D = Node3D.new()
	root.name = "DecorProps"
	add_child(root)
	decor_props_root = root
	return root


func _build_modular_outdoor_layer(
	floor_id: int,
	biome_id: String,
	biome: Dictionary,
	modular_cfg: BiomeConfig,
	modular_plan: Dictionary,
	wall_meshes: Array[Mesh],
	tree_meshes: Array[Mesh],
	corner_meshes: Array[Mesh],
	canopy_meshes: Array[Mesh],
	base_prop_meshes: Array[Mesh],
	vault_rib_meshes: Array[Mesh],
	swamp_cells: Array[Vector2i],
	grate_wall_mesh: Mesh = null
) -> void:
	_build_modular_props_container(
		floor_id,
		modular_cfg,
		modular_plan,
		wall_meshes,
		tree_meshes,
		corner_meshes,
		canopy_meshes,
		base_prop_meshes,
		vault_rib_meshes,
		grate_wall_mesh
	)
	if modular_cfg.lantern_lights_enabled:
		_build_lantern_lights(floor_id, modular_cfg, modular_plan, not base_prop_meshes.is_empty())

	var has_modular_trees: bool = modular_cfg.enable_modular_trees and (not tree_meshes.is_empty())
	if not has_modular_trees:
		if modular_cfg.enable_modular_trees and modular_cfg.enable_procedural_tree_fallback:
			_build_procedural_trunks(floor_id, biome_id)
		if modular_cfg.enable_procedural_canopy:
			_build_procedural_canopy(floor_id, biome_id)
	elif canopy_meshes.is_empty() and modular_cfg.enable_procedural_canopy and modular_cfg.keep_procedural_canopy_with_modular_trees:
		var planned_trees: Array = modular_plan.get("trees", []) as Array
		_build_procedural_canopy_for_trees(biome_id, planned_trees, tree_meshes, modular_cfg)

	if modular_cfg.modular_bank_foliage_enabled:
		_build_modular_bank_foliage(floor_id, biome_id, modular_cfg, modular_plan)

	if not swamp_cells.is_empty():
		_build_swamp_surface_effects(swamp_cells, modular_cfg)

	if enable_god_rays:
		_build_god_rays(floor_id, biome)


func _build_modular_props_container(
	floor_id: int,
	modular_cfg: BiomeConfig,
	modular_plan: Dictionary,
	wall_meshes: Array[Mesh],
	tree_meshes: Array[Mesh],
	corner_meshes: Array[Mesh],
	canopy_meshes: Array[Mesh],
	base_prop_meshes: Array[Mesh],
	vault_rib_meshes: Array[Mesh] = [],
	grate_wall_mesh: Mesh = null
) -> void:
	var has_modular_canopy: bool = (not tree_meshes.is_empty()) and (not canopy_meshes.is_empty())
	var vault_ribs: Array = modular_plan.get("vault_ribs", []) as Array
	var has_vault_ribs: bool = (not vault_rib_meshes.is_empty()) and (not vault_ribs.is_empty())
	var grate_walls: Array = modular_plan.get("grate_walls", []) as Array
	var has_grate_walls: bool = (grate_wall_mesh != null) and (not grate_walls.is_empty())
	if (
		wall_meshes.is_empty()
		and tree_meshes.is_empty()
		and corner_meshes.is_empty()
		and base_prop_meshes.is_empty()
		and not has_modular_canopy
		and not has_vault_ribs
		and not has_grate_walls
	):
		return

	var root: Node3D = _ensure_outdoor_props_root()
	var rock_pbr_mat: StandardMaterial3D = _resolve_pbr_wall_rock_material(modular_cfg)
	var trim_pbr_mat: StandardMaterial3D = _resolve_pbr_trim_material(modular_cfg)
	var arch_trim_mat: StandardMaterial3D = trim_pbr_mat if trim_pbr_mat != null else rock_pbr_mat
	var grate_pbr_mat: StandardMaterial3D = _resolve_pbr_grate_material(modular_cfg)
	var bark_pbr_mat: StandardMaterial3D = _resolve_pbr_tree_bark_material(modular_cfg)

	if not wall_meshes.is_empty():
		var walls_root: Node3D = Node3D.new()
		walls_root.name = "ModularWalls"
		root.add_child(walls_root)
		var edges: Array = (modular_plan.get("edges", []) as Array).duplicate()
		if not has_grate_walls and not grate_walls.is_empty():
			edges.append_array(grate_walls)
		_populate_modular_multimeshes(walls_root, edges, wall_meshes, rock_pbr_mat, trim_pbr_mat)

	if has_grate_walls:
		var grate_root: Node3D = Node3D.new()
		grate_root.name = "ModularGrateWalls"
		root.add_child(grate_root)
		var styled_grate_mesh: Mesh = _build_keyword_pbr_mesh(
			grate_wall_mesh,
			rock_pbr_mat,
			arch_trim_mat,
			grate_pbr_mat
		)
		_populate_modular_multimeshes(grate_root, grate_walls, [styled_grate_mesh] as Array[Mesh])

	if not tree_meshes.is_empty():
		var trees_root: Node3D = Node3D.new()
		trees_root.name = "ModularTrees"
		root.add_child(trees_root)
		var trees: Array = modular_plan.get("trees", []) as Array
		_populate_modular_multimeshes(trees_root, trees, tree_meshes, bark_pbr_mat)

	if not corner_meshes.is_empty():
		var corners_root: Node3D = Node3D.new()
		corners_root.name = "ModularCorners"
		root.add_child(corners_root)
		var corners: Array = modular_plan.get("outer_corners", []) as Array
		_populate_modular_multimeshes(corners_root, corners, corner_meshes, arch_trim_mat)

	if has_modular_canopy:
		var canopy_root: Node3D = Node3D.new()
		canopy_root.name = "ModularCanopy"
		root.add_child(canopy_root)
		var trees: Array = modular_plan.get("trees", []) as Array
		var canopy_items: Array = _build_modular_canopy_items(floor_id, trees, tree_meshes, canopy_meshes, modular_cfg)
		_populate_modular_multimeshes(canopy_root, canopy_items, canopy_meshes)

	if not base_prop_meshes.is_empty():
		var props_root: Node3D = Node3D.new()
		props_root.name = "ModularEdgeProps"
		root.add_child(props_root)
		var edge_props: Array = modular_plan.get("edge_props", []) as Array
		_populate_modular_multimeshes(props_root, edge_props, base_prop_meshes)

	if has_vault_ribs:
		var vault_root: Node3D = Node3D.new()
		vault_root.name = "ModularVaultRibs"
		root.add_child(vault_root)
		_populate_modular_multimeshes(vault_root, vault_ribs, vault_rib_meshes, arch_trim_mat)


func _build_keyword_pbr_mesh(
	source_mesh: Mesh,
	rock_mat: Material,
	trim_mat: Material,
	grate_mat: Material
) -> Mesh:
	if source_mesh == null:
		return null
	var dup_mesh: Mesh = source_mesh.duplicate() as Mesh
	if dup_mesh == null:
		return source_mesh
	for s_idx: int in range(dup_mesh.get_surface_count()):
		var orig_mat: Material = dup_mesh.surface_get_material(s_idx)
		var mat_name: String = orig_mat.resource_name.strip_edges().to_lower() if orig_mat != null else ""
		if _contains_any_keyword(mat_name, ["glow", "interior", "cavity"]):
			continue
		if _contains_any_keyword(mat_name, ["iron", "grate", "bar"]):
			if grate_mat != null:
				dup_mesh.surface_set_material(s_idx, grate_mat)
		elif _contains_any_keyword(mat_name, ["trim", "frame"]):
			if trim_mat != null:
				dup_mesh.surface_set_material(s_idx, trim_mat)
			elif rock_mat != null:
				dup_mesh.surface_set_material(s_idx, rock_mat)
		else:
			if rock_mat != null:
				dup_mesh.surface_set_material(s_idx, rock_mat)
	return dup_mesh


func _build_lantern_lights(
	floor_id: int,
	modular_cfg: BiomeConfig,
	modular_plan: Dictionary,
	has_edge_prop_meshes: bool = true
) -> void:
	var max_count: int = clampi(modular_cfg.lantern_light_max_count, 0, 64)
	if max_count <= 0:
		return

	var lights_root: Node3D = Node3D.new()
	lights_root.name = "LanternLights"
	var spawned: int = 0

	if has_edge_prop_meshes:
		var edge_props: Array = modular_plan.get("edge_props", []) as Array
		if edge_props.is_empty():
			lights_root.free()
			return

		var stride: int = maxi(modular_cfg.lantern_light_stride, 1)
		for idx: int in range(edge_props.size()):
			if idx % stride != 0:
				continue
			if spawned >= max_count:
				break
			var ep_raw: Variant = edge_props[idx]
			if not (ep_raw is Dictionary):
				continue
			var ep_xf: Transform3D = (ep_raw as Dictionary).get("xf", Transform3D.IDENTITY) as Transform3D
			var light_pos: Vector3 = ep_xf * Vector3(0.0, 0.02, -0.18)
			_spawn_lantern_omni(
				lights_root,
				spawned,
				light_pos,
				modular_cfg.lantern_light_color,
				modular_cfg.lantern_light_energy,
				modular_cfg.lantern_light_range
			)
			spawned += 1
	else:
		spawned = _populate_wall_based_lantern_lights(floor_id, lights_root, modular_cfg, modular_plan, max_count)

	if spawned == 0:
		lights_root.free()
		return

	add_child(lights_root)
	lantern_lights_root = lights_root


func _spawn_lantern_omni(
	parent: Node3D,
	index: int,
	light_pos: Vector3,
	color: Color,
	energy: float,
	omni_range: float,
	attenuation: float = 1.35
) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "LanternLight_%02d" % index
	light.position = light_pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = omni_range
	light.omni_attenuation = attenuation
	light.shadow_enabled = false
	parent.add_child(light)


func _is_light_position_clear(cand: Vector3, placed: Array[Vector3], min_dist: float = 0.5) -> bool:
	for existing: Vector3 in placed:
		if existing.distance_to(cand) < min_dist:
			return false
	return true


func _is_straight_corridor_tile(p: Vector2i, floor_id: int) -> int:
	# 1 = N-S 통로 (동·서 벽), 2 = E-W 통로 (북·남 벽), 0 = 교차부/홀/기타
	var ns_walls: bool = (
		MapData.is_wall(Vector2i(p.x, p.y - 1), floor_id)
		and MapData.is_wall(Vector2i(p.x, p.y + 1), floor_id)
	)
	var ew_walls: bool = (
		MapData.is_wall(Vector2i(p.x - 1, p.y), floor_id)
		and MapData.is_wall(Vector2i(p.x + 1, p.y), floor_id)
	)
	if ew_walls and not ns_walls:
		return 1
	if ns_walls and not ew_walls:
		return 2
	return 0


func _tile_or_neighbor_has_surface_tag(p: Vector2i, floor_id: int, target_tag: String) -> bool:
	if MapData.get_surface_tag(p, floor_id) == target_tag:
		return true
	for d: Vector2i in MapData.DIR_VECTORS:
		if MapData.get_surface_tag(p + d, floor_id) == target_tag:
			return true
	return false


func _populate_wall_based_lantern_lights(
	floor_id: int,
	lights_root: Node3D,
	modular_cfg: BiomeConfig,
	modular_plan: Dictionary,
	max_count: int
) -> int:
	var placed: Array[Vector3] = []
	var spawned: int = 0
	var half: float = tile_size * 0.5
	var inset: float = clampf(modular_cfg.lantern_light_corridor_inset, 0.05, half - 0.05)
	var wall_offset: float = half - inset
	var light_y: float = modular_cfg.lantern_light_height
	var stride: int = maxi(modular_cfg.lantern_light_stride, 1)
	var ground: Array = modular_plan.get("ground", []) as Array
	var entrance_tiles: Dictionary = {}
	var entrance_parity: int = -1

	# 1. 모래 입구 강조 광원 2개 우선 배정 (arena_sand 영역 진입 열린 경계 좌우 벽)
	if modular_cfg.lantern_light_entrance_energy > 0.0:
		for cell_raw: Variant in ground:
			if spawned >= max_count:
				break
			if not (cell_raw is Vector2i):
				continue
			var p: Vector2i = cell_raw as Vector2i
			var corr_axis: int = _is_straight_corridor_tile(p, floor_id)
			if corr_axis == 0:
				continue
			var open_dirs: Array[Vector2i] = []
			if corr_axis == 1:
				open_dirs = [Vector2i(0, -1), Vector2i(0, 1)]
			else:
				open_dirs = [Vector2i(-1, 0), Vector2i(1, 0)]
			var is_sand_entrance: bool = false
			for od: Vector2i in open_dirs:
				var nb: Vector2i = p + od
				if not MapData.is_walkable(nb, floor_id):
					continue
				if _is_straight_corridor_tile(nb, floor_id) == 0 and _tile_or_neighbor_has_surface_tag(nb, floor_id, "arena_sand"):
					is_sand_entrance = true
					break
			if not is_sand_entrance:
				continue

			entrance_tiles[p] = true
			if entrance_parity < 0:
				entrance_parity = posmod(p.x + p.y, stride)
			var wc: Vector3 = MapData.grid_to_world(p, tile_size, 0.0)
			var pair_positions: Array[Vector3] = []
			if corr_axis == 1:
				pair_positions.append(Vector3(wc.x - wall_offset, light_y, wc.z))
				pair_positions.append(Vector3(wc.x + wall_offset, light_y, wc.z))
			else:
				pair_positions.append(Vector3(wc.x, light_y, wc.z - wall_offset))
				pair_positions.append(Vector3(wc.x, light_y, wc.z + wall_offset))
			for lpos: Vector3 in pair_positions:
				if spawned >= max_count:
					break
				if not _is_light_position_clear(lpos, placed, 0.5):
					continue
				_spawn_lantern_omni(
					lights_root,
					spawned,
					lpos,
					modular_cfg.lantern_light_color,
					modular_cfg.lantern_light_entrance_energy,
					modular_cfg.lantern_light_entrance_range,
					0.95
				)
				placed.append(lpos)
				spawned += 1

	# 2. 직선 통로 벽면 0.32m 안쪽, 4.0m(stride=2) 간격 좌우 교대 배치
	var corridor_parity: int = entrance_parity if entrance_parity >= 0 else 0
	var alt_side: int = 0
	for cell_raw: Variant in ground:
		if spawned >= max_count:
			break
		if not (cell_raw is Vector2i):
			continue
		var p: Vector2i = cell_raw as Vector2i
		if entrance_tiles.has(p):
			continue
		var corr_axis: int = _is_straight_corridor_tile(p, floor_id)
		if corr_axis == 0:
			continue
		if posmod(p.x + p.y, stride) != corridor_parity:
			continue
		var wc: Vector3 = MapData.grid_to_world(p, tile_size, 0.0)
		var side_sign: float = -1.0 if (alt_side % 2 == 0) else 1.0
		var lpos: Vector3 = (
			Vector3(wc.x + side_sign * wall_offset, light_y, wc.z)
			if corr_axis == 1
			else Vector3(wc.x, light_y, wc.z + side_sign * wall_offset)
		)
		alt_side += 1
		if not _is_light_position_clear(lpos, placed, 0.5):
			continue
		_spawn_lantern_omni(
			lights_root,
			spawned,
			lpos,
			modular_cfg.lantern_light_color,
			modular_cfg.lantern_light_energy,
			modular_cfg.lantern_light_range,
			0.95
		)
		placed.append(lpos)
		spawned += 1

	# 3. 경기장 모래 구역(arena_sand) 상단 조명 (아치 너머 밝은 모래 바닥 시선 유도, 예산 내 배치)
	var sand_cells: Array[Vector2i] = []
	for cell_raw: Variant in ground:
		if cell_raw is Vector2i and MapData.get_surface_tag(cell_raw as Vector2i, floor_id) == "arena_sand":
			sand_cells.append(cell_raw as Vector2i)
	if not sand_cells.is_empty():
		var sand_y: float = maxf(modular_cfg.indoor_ceiling_height - 0.36, light_y)
		for sp: Vector2i in sand_cells:
			if spawned >= max_count:
				break
			if posmod(sp.x, 2) != 1 or posmod(sp.y, 2) != 0:
				continue
			var swc: Vector3 = MapData.grid_to_world(sp, tile_size, 0.0)
			var spos: Vector3 = Vector3(swc.x, sand_y, swc.z)
			if not _is_light_position_clear(spos, placed, 1.8):
				continue
			_spawn_lantern_omni(
				lights_root,
				spawned,
				spos,
				modular_cfg.lantern_light_color,
				modular_cfg.lantern_light_energy,
				modular_cfg.lantern_light_range,
				0.85
			)
			placed.append(spos)
			spawned += 1

	# 4. 경기장 홀 외곽 벽면 보조 국소 광원 (입구 인접 제외, stride 간격, 총합 max_count 이하)
	var all_edges: Array = modular_plan.get("edges", []) as Array
	for edge_raw: Variant in all_edges:
		if spawned >= max_count:
			break
		if not (edge_raw is Dictionary):
			continue
		var edge: Dictionary = edge_raw as Dictionary
		var p: Vector2i = edge.get("p", Vector2i.ZERO) as Vector2i
		if entrance_tiles.has(p) or _is_straight_corridor_tile(p, floor_id) != 0:
			continue
		if posmod(p.x + p.y, stride) != 0:
			continue
		var xf: Transform3D = edge.get("xf", Transform3D.IDENTITY) as Transform3D
		var lpos: Vector3 = xf * Vector3(0.0, light_y, -inset)
		if not _is_light_position_clear(lpos, placed, 2.2):
			continue
		_spawn_lantern_omni(
			lights_root,
			spawned,
			lpos,
			modular_cfg.lantern_light_color,
			modular_cfg.lantern_light_energy,
			modular_cfg.lantern_light_range,
			0.95
		)
		placed.append(lpos)
		spawned += 1

	return spawned


func _compute_canopy_y_for_tree(
	tree_item: Dictionary,
	tree_meshes: Array[Mesh],
	modular_cfg: BiomeConfig
) -> float:
	if modular_cfg.modular_canopy_height_offset > 0.0:
		return maxf(modular_cfg.modular_canopy_height_offset, 2.55)
	var mesh_count: int = tree_meshes.size()
	var variant_idx: int = posmod(int(tree_item.get("variant", 0)), maxi(mesh_count, 1))
	var ref_mesh: Mesh = tree_meshes[variant_idx] if variant_idx < mesh_count else null
	var top_y: float = ref_mesh.get_aabb().end.y if ref_mesh != null else 4.2
	return clampf(top_y * 0.72, 2.55, 3.8)


func _is_multi_prop_event(ev: Dictionary) -> bool:
	var raw_props: Variant = ev.get("props", null)
	return raw_props is Array and not (raw_props as Array).is_empty()


func _has_state_scenes(ev: Dictionary) -> bool:
	var raw_ss: Variant = ev.get("state_scenes", null)
	return raw_ss is Dictionary and not (raw_ss as Dictionary).is_empty()


func _normalize_state_scene_entry(raw: Variant) -> Dictionary:
	if raw == null:
		return {}
	if raw is String:
		var path_str: String = (raw as String).strip_edges()
		if path_str.is_empty():
			return {}
		return {"prop_scene": path_str}
	if raw is Dictionary:
		return raw as Dictionary
	return {}


func _resolve_state_scene_spec(state_scenes: Dictionary, state_name: String) -> Dictionary:
	if state_scenes.has(state_name):
		return _normalize_state_scene_entry(state_scenes[state_name])
	if state_scenes.has("default"):
		return _normalize_state_scene_entry(state_scenes["default"])
	return {}


func _collect_event_prop_entries(ev: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _has_state_scenes(ev):
		var ss: Dictionary = ev.get("state_scenes", {}) as Dictionary
		var ev_id: String = String(ev.get("id", "")).strip_edges()
		var cur_state: String = game_state.get_event_state(ev_id, "default") if (game_state != null and not ev_id.is_empty()) else "default"
		var spec: Dictionary = _resolve_state_scene_spec(ss, cur_state)
		if not spec.is_empty():
			entries.append(spec)
		return entries
	if _is_multi_prop_event(ev):
		var raw_arr: Array = ev.get("props", []) as Array
		for item: Variant in raw_arr:
			if item is Dictionary:
				entries.append(item as Dictionary)
		return entries

	var prop_scene_path: String = String(ev.get("prop_scene", "")).strip_edges()
	var prop_fallback: String = String(ev.get("prop_fallback", "")).strip_edges()
	if not prop_scene_path.is_empty() or not prop_fallback.is_empty():
		entries.append(ev)
	return entries


func _will_entry_spawn_3d_prop(entry: Dictionary, registry: AssetRegistry) -> bool:
	var prop_scene_path: String = String(entry.get("prop_scene", "")).strip_edges()
	var prop_fallback: String = String(entry.get("prop_fallback", "")).strip_edges()
	if prop_scene_path.is_empty() and prop_fallback.is_empty():
		return false
	if not prop_scene_path.is_empty():
		if registry.load_prop_scene(prop_scene_path) != null:
			return true
	return prop_fallback == "glow_flower"


func _will_spawn_3d_event_prop(ev: Dictionary) -> bool:
	var entries: Array[Dictionary] = _collect_event_prop_entries(ev)
	if entries.is_empty():
		return false
	var registry: AssetRegistry = _get_asset_registry()
	for entry: Dictionary in entries:
		if _will_entry_spawn_3d_prop(entry, registry):
			return true
	return false


func _build_modular_bank_foliage(
	floor_id: int,
	biome_id: String,
	modular_cfg: BiomeConfig,
	modular_plan: Dictionary
) -> void:
	var density_pct: int = clampi(modular_cfg.modular_bank_foliage_density_pct, 0, 100)
	if density_pct <= 0:
		return

	var tex_paths: Array[String] = BiomeConfig.get_texture_paths(biome_id, "foliage")
	var loaded_info: Dictionary = _load_first_available_texture_info(tex_paths)
	var foliage_tex: Texture2D = loaded_info.get("texture", null) as Texture2D
	if foliage_tex == null:
		return

	var reserved_set: Dictionary = {}
	for r_raw: Variant in (modular_plan.get("reserved", []) as Array):
		if r_raw is Vector2i:
			reserved_set[r_raw as Vector2i] = true

	var edges: Array = modular_plan.get("edges", []) as Array
	var items: Array = []

	for edge_raw: Variant in edges:
		if not (edge_raw is Dictionary):
			continue
		var edge: Dictionary = edge_raw as Dictionary
		var p: Vector2i = edge.get("p", Vector2i.ZERO) as Vector2i
		var dir_idx: int = int(edge.get("dir", 0))
		if MapData.is_door(p, floor_id) or reserved_set.has(p):
			continue
		if DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 307) % 100 >= density_pct:
			continue

		var edge_xf: Transform3D = edge.get("xf", Transform3D.IDENTITY) as Transform3D
		var area: Vector2i = edge.get("area", Vector2i.ZERO) as Vector2i

		# 1. 벽 윗선(Y = 1.52~1.72m) 덤불 알파 컷아웃 카드 1~2장
		var top_count: int = 2 if (DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 311) % 100 < 55) else 1
		for k: int in range(top_count):
			var hx: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 313 + k * 19) % 10001) / 10000.0
			var hy: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 317 + k * 19) % 10001) / 10000.0
			var hz: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 331 + k * 19) % 10001) / 10000.0
			var ht: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 337 + k * 19) % 10001) / 10000.0
			var hs: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 347 + k * 19) % 10001) / 10000.0

			var lx: float = lerpf(-0.65, 0.65, hx)
			var ly: float = lerpf(1.52, 1.72, hy)
			var lz: float = -lerpf(0.08, 0.18, hz)
			var tilt_x: float = lerpf(-0.314, 0.314, ht) # ±18 deg
			var yaw_y: float = lerpf(-0.38, 0.38, hs)
			var card_s: float = lerpf(0.85, 1.22, hs)
			var local_basis: Basis = Basis.from_euler(Vector3(tilt_x, yaw_y, 0.0)).scaled(Vector3(card_s, card_s * 0.92, 1.0))
			var world_xf: Transform3D = edge_xf * Transform3D(local_basis, Vector3(lx, ly, lz))
			items.append({
				"area": area,
				"variant": 0,
				"xf": world_xf,
			})

		# 2. 벽 밑동(Y = 0.14~0.24m, 통로 돌출 <= 0.30m) 풀/덤불 카드 1장
		var bx: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 353) % 10001) / 10000.0
		var by: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 359) % 10001) / 10000.0
		var bz: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 367) % 10001) / 10000.0
		var bs: float = float(DungeonEdgePlanner.seed_for(floor_id, p, dir_idx, 373) % 10001) / 10000.0

		var base_lx: float = lerpf(-0.60, 0.60, bx)
		var base_ly: float = lerpf(0.14, 0.24, by)
		var base_lz: float = -lerpf(0.18, 0.28, bz)
		var base_yaw: float = lerpf(-0.32, 0.32, bs)
		var base_pitch: float = lerpf(0.14, 0.28, by)
		var base_basis: Basis = Basis.from_euler(Vector3(base_pitch, base_yaw, 0.0)).scaled(
			Vector3(lerpf(0.72, 1.02, bs), lerpf(0.42, 0.62, by), 1.0)
		)
		var base_world_xf: Transform3D = edge_xf * Transform3D(base_basis, Vector3(base_lx, base_ly, base_lz))
		items.append({
			"area": area,
			"variant": 0,
			"xf": base_world_xf,
		})

	if items.is_empty():
		return

	var foliage_mat: StandardMaterial3D = StandardMaterial3D.new()
	foliage_mat.albedo_texture = foliage_tex
	foliage_mat.albedo_color = Color(0.86, 0.94, 0.82, 1.0)
	foliage_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	foliage_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	foliage_mat.alpha_scissor_threshold = 0.48
	foliage_mat.roughness = 0.90
	foliage_mat.metallic = 0.0
	if use_pixel_filter:
		foliage_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	else:
		foliage_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var bank_foliage_mesh: QuadMesh = QuadMesh.new()
	bank_foliage_mesh.size = Vector2(0.88, 0.68)
	bank_foliage_mesh.material = foliage_mat

	var root: Node3D = _ensure_outdoor_props_root()
	var bf_root: Node3D = Node3D.new()
	bf_root.name = "ModularBankFoliage"
	root.add_child(bf_root)
	_populate_modular_multimeshes(bf_root, items, [bank_foliage_mesh] as Array[Mesh])


func _build_modular_canopy_items(
	floor_id: int,
	trees: Array,
	tree_meshes: Array[Mesh],
	canopy_meshes: Array[Mesh],
	modular_cfg: BiomeConfig
) -> Array:
	var items: Array = []
	var canopy_count: int = maxi(canopy_meshes.size(), 1)
	for tree_raw: Variant in trees:
		if not (tree_raw is Dictionary):
			continue
		var t: Dictionary = tree_raw as Dictionary
		var wall: Vector2i = t.get("wall", Vector2i.ZERO) as Vector2i
		var dir_idx: int = int(t.get("dir", 0))
		var xf: Transform3D = t.get("xf", Transform3D.IDENTITY) as Transform3D
		var canopy_y: float = _compute_canopy_y_for_tree(t, tree_meshes, modular_cfg)
		var c_xf: Transform3D = Transform3D(xf.basis, Vector3(xf.origin.x, canopy_y, xf.origin.z))
		var c_variant: int = DungeonEdgePlanner.seed_for(floor_id, wall, dir_idx, 193) % canopy_count
		items.append({
			"area": t.get("area", Vector2i.ZERO) as Vector2i,
			"variant": c_variant,
			"xf": c_xf,
		})
	return items


func _build_event_props(floor_id: int) -> void:
	var events: Dictionary = MapData.get_floor_events(floor_id)
	if events.is_empty():
		return

	var sorted_positions: Array[Vector2i] = []
	for ev_key: Variant in events.keys():
		if ev_key is Vector2i:
			sorted_positions.append(ev_key as Vector2i)
	sorted_positions.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x
	)

	var registry: AssetRegistry = _get_asset_registry()

	for ev_pos: Vector2i in sorted_positions:
		var ev: Dictionary = events[ev_pos] as Dictionary
		var has_state_scenes: bool = _has_state_scenes(ev)
		var entries: Array[Dictionary] = _collect_event_prop_entries(ev)
		if not has_state_scenes and entries.is_empty():
			continue

		var ev_id: String = String(ev.get("id", "event_%d_%d" % [ev_pos.x, ev_pos.y])).strip_edges()
		if ev_id.is_empty():
			ev_id = "event_%d_%d" % [ev_pos.x, ev_pos.y]

		var world_base: Vector3 = MapData.grid_to_world(ev_pos, tile_size, 0.0)
		var holder: Node3D = Node3D.new()
		holder.name = ev_id
		var spawned_any: bool = false

		if has_state_scenes:
			var ss: Dictionary = (ev.get("state_scenes", {}) as Dictionary).duplicate(true)
			var init_state: String = game_state.get_event_state(ev_id, "default") if game_state != null else "default"
			var root: Node3D = _ensure_event_props_root()
			root.add_child(holder)
			_event_prop_nodes[ev_id] = holder
			_event_prop_meta[ev_id] = {
				"hide_when_triggered": bool(ev.get("hide_when_triggered", false)),
				"state_scenes": ss,
				"world_base": world_base,
				"current_state": init_state,
			}
			_apply_state_scene_to_holder(holder, ss, init_state, world_base)
			continue

		if _is_multi_prop_event(ev):
			holder.position = world_base
			for idx: int in range(entries.size()):
				var entry: Dictionary = entries[idx]
				var prop_scene_path: String = String(entry.get("prop_scene", "")).strip_edges()
				var prop_fallback: String = String(entry.get("prop_fallback", "")).strip_edges()
				var packed: PackedScene = registry.load_prop_scene(prop_scene_path) if not prop_scene_path.is_empty() else null
				if packed == null and prop_fallback != "glow_flower":
					continue

				var sub_holder: Node3D = Node3D.new()
				var sub_name: String = String(entry.get("name", "")).strip_edges()
				if sub_name.is_empty():
					sub_name = "prop_%d" % idx
				sub_holder.name = sub_name
				_apply_event_prop_transform(sub_holder, entry, Vector3.ZERO)
				_populate_event_prop_holder(sub_holder, entry, packed)
				holder.add_child(sub_holder)
				spawned_any = true
		else:
			var entry: Dictionary = entries[0]
			var prop_scene_path: String = String(entry.get("prop_scene", "")).strip_edges()
			var prop_fallback: String = String(entry.get("prop_fallback", "")).strip_edges()
			var packed: PackedScene = registry.load_prop_scene(prop_scene_path) if not prop_scene_path.is_empty() else null
			if packed != null or prop_fallback == "glow_flower":
				_apply_event_prop_transform(holder, entry, world_base)
				_populate_event_prop_holder(holder, entry, packed)
				spawned_any = true

		if not spawned_any:
			holder.free()
			continue

		var root: Node3D = _ensure_event_props_root()
		root.add_child(holder)
		_event_prop_nodes[ev_id] = holder
		_event_prop_meta[ev_id] = {
			"hide_when_triggered": bool(ev.get("hide_when_triggered", false)),
			"world_base": world_base,
		}


func _clear_node_children_immediate(node: Node) -> void:
	while node.get_child_count() > 0:
		var ch: Node = node.get_child(node.get_child_count() - 1)
		node.remove_child(ch)
		ch.free()


func _apply_state_scene_to_holder(
	holder: Node3D,
	state_scenes: Dictionary,
	state_name: String,
	world_base: Vector3
) -> void:
	_clear_node_children_immediate(holder)
	holder.position = world_base
	holder.rotation_degrees = Vector3.ZERO
	holder.scale = Vector3.ONE

	var entry: Dictionary = _resolve_state_scene_spec(state_scenes, state_name)
	if entry.is_empty():
		holder.visible = false
		return

	var prop_scene_path: String = String(entry.get("prop_scene", "")).strip_edges()
	var prop_fallback: String = String(entry.get("prop_fallback", "")).strip_edges()
	var registry: AssetRegistry = _get_asset_registry()
	var packed: PackedScene = registry.load_prop_scene(prop_scene_path) if not prop_scene_path.is_empty() else null
	if packed == null and prop_fallback != "glow_flower":
		holder.visible = false
		return

	_apply_event_prop_transform(holder, entry, world_base)
	_populate_event_prop_holder(holder, entry, packed)
	holder.visible = true


func _build_decor_props(floor_id: int) -> void:
	var decor_list: Array[Dictionary] = MapData.get_floor_decor_props(floor_id)
	if decor_list.is_empty():
		return

	var registry: AssetRegistry = _get_asset_registry()
	for idx: int in range(decor_list.size()):
		var entry: Dictionary = decor_list[idx]
		var raw_pos: Variant = entry.get("pos", null)
		if not (raw_pos is Vector2i):
			continue
		var grid_pos: Vector2i = raw_pos as Vector2i

		var prop_scene_path: String = String(entry.get("prop_scene", "")).strip_edges()
		var prop_fallback: String = String(entry.get("prop_fallback", "")).strip_edges()
		var packed: PackedScene = registry.load_prop_scene(prop_scene_path) if not prop_scene_path.is_empty() else null
		if packed == null and prop_fallback != "glow_flower":
			continue

		var decor_id: String = String(entry.get("id", "")).strip_edges()
		if decor_id.is_empty():
			decor_id = "decor_%d_%d_%d" % [grid_pos.x, grid_pos.y, idx]

		var anchor_name: String = String(entry.get("anchor", "center"))
		var anchor_xf: Transform3D = resolve_decor_anchor_transform(anchor_name, tile_size)
		var world_base: Vector3 = MapData.grid_to_world(grid_pos, tile_size, 0.0)

		var raw_offset: Variant = entry.get("prop_offset", Vector3.ZERO)
		var local_offset: Vector3 = raw_offset as Vector3 if raw_offset is Vector3 else Vector3.ZERO
		var raw_rot: Variant = entry.get("prop_rotation_degrees", Vector3.ZERO)
		var extra_rot: Vector3 = raw_rot as Vector3 if raw_rot is Vector3 else Vector3.ZERO
		var anchor_yaw_deg: float = rad_to_deg(anchor_xf.basis.get_euler().y)

		var holder: Node3D = Node3D.new()
		holder.name = decor_id
		holder.position = world_base + (anchor_xf * local_offset)
		holder.rotation_degrees = Vector3(extra_rot.x, anchor_yaw_deg + extra_rot.y, extra_rot.z)

		var raw_scale: Variant = entry.get("prop_scale", Vector3.ONE)
		if raw_scale is Vector3:
			holder.scale = raw_scale as Vector3
		elif raw_scale is float or raw_scale is int:
			holder.scale = Vector3.ONE * float(raw_scale)

		if packed != null:
			var inst: Node = packed.instantiate()
			if inst != null:
				_apply_prop_pbr_overrides(inst)
				holder.add_child(inst)
			var light_energy: float = float(entry.get("prop_light_energy", 0.0))
			if light_energy > 0.0:
				var raw_col: Variant = entry.get("prop_light_color", Color(1.0, 0.85, 0.6, 1.0))
				var glow_col: Color = raw_col as Color if raw_col is Color else Color(1.0, 0.85, 0.6, 1.0)
				var glow_light: OmniLight3D = OmniLight3D.new()
				glow_light.name = "DecorPropLight"
				glow_light.position = Vector3(0.0, 0.5, -0.10)
				glow_light.light_color = glow_col
				glow_light.light_energy = light_energy
				glow_light.omni_range = float(entry.get("prop_light_range", 3.0))
				glow_light.shadow_enabled = false
				holder.add_child(glow_light)
		else:
			_build_glow_flower_fallback(holder, entry)

		var root: Node3D = _ensure_decor_props_root()
		root.add_child(holder)
		_decor_prop_nodes[decor_id] = holder


func _apply_event_prop_transform(target: Node3D, entry: Dictionary, base_pos: Vector3) -> void:
	var raw_offset: Variant = entry.get("prop_offset", Vector3.ZERO)
	var prop_offset: Vector3 = raw_offset as Vector3 if raw_offset is Vector3 else Vector3.ZERO
	target.position = base_pos + prop_offset

	var raw_rot: Variant = entry.get("prop_rotation_degrees", Vector3.ZERO)
	if raw_rot is Vector3:
		target.rotation_degrees = raw_rot as Vector3

	var raw_scale: Variant = entry.get("prop_scale", Vector3.ONE)
	if raw_scale is Vector3:
		target.scale = raw_scale as Vector3
	elif raw_scale is float or raw_scale is int:
		target.scale = Vector3.ONE * float(raw_scale)


func _populate_event_prop_holder(holder: Node3D, entry: Dictionary, packed: PackedScene) -> void:
	if packed != null:
		var inst: Node = packed.instantiate()
		if inst != null:
			_apply_prop_pbr_overrides(inst)
			holder.add_child(inst)
		var has_light_spec: bool = entry.has("prop_light_energy") or entry.has("prop_light_color")
		var light_energy: float = float(entry.get("prop_light_energy", 0.65 if has_light_spec else 0.0))
		if light_energy > 0.0:
			var raw_col: Variant = entry.get("prop_light_color", Color(0.270588, 0.780392, 0.850980, 1.0))
			var glow_col: Color = raw_col as Color if raw_col is Color else Color(0.270588, 0.780392, 0.850980, 1.0)
			var glow_light: OmniLight3D = OmniLight3D.new()
			glow_light.name = "EventPropLight"
			glow_light.position = Vector3(0.0, 0.85, -0.10)
			glow_light.light_color = glow_col
			glow_light.light_energy = light_energy
			glow_light.omni_range = float(entry.get("prop_light_range", 3.2))
			glow_light.shadow_enabled = false
			holder.add_child(glow_light)
	else:
		_build_glow_flower_fallback(holder, entry)


## BIOME-01.1: EventProps / DecorProps 인스턴스화 직후 단색(albedo_texture == null) 서페이스에
## 재질명 키워드 기반 2K PBR 오버라이드를 비파괴(set_surface_override_material)로 적용한다.
func _apply_prop_pbr_overrides(root_node: Node) -> void:
	if root_node == null:
		return
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var mesh: Mesh = mi.mesh
			if mesh != null:
				for s: int in range(mesh.get_surface_count()):
					var orig_raw: Material = mesh.surface_get_material(s)
					if not (orig_raw is BaseMaterial3D):
						continue
					var orig_mat: BaseMaterial3D = orig_raw as BaseMaterial3D
					# 자체 임베디드 텍스처(예: forest/event_flower.glb) 또는 발광 재질(수면 등)은 보존
					if orig_mat.albedo_texture != null or orig_mat.emission_enabled:
						continue
					var spec: Dictionary = _resolve_prop_pbr_spec(orig_mat.resource_name)
					if spec.is_empty():
						continue
					var tint: Color = _compute_prop_tint_color(orig_mat.albedo_color)
					var pbr_mat: StandardMaterial3D = _get_or_create_prop_pbr_material(
						String(spec["base_path"]),
						float(spec["metallic"]),
						spec["uv_scale"] as Vector3,
						tint
					)
					if pbr_mat != null:
						mi.set_surface_override_material(s, pbr_mat)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _resolve_prop_pbr_spec(raw_material_name: String) -> Dictionary:
	var mat_name: String = raw_material_name.strip_edges().to_lower()
	if mat_name.is_empty():
		return {}
	if _contains_any_keyword(mat_name, PROP_PBR_SKIP_KEYWORDS):
		return {}
	if _contains_any_keyword(mat_name, PROP_PBR_WOOD_KEYWORDS):
		return {
			"base_path": PROP_PBR_WOOD_PATH,
			"metallic": 0.0,
			"uv_scale": Vector3(1.5, 1.5, 1.5),
		}
	if _contains_any_keyword(mat_name, PROP_PBR_METAL_KEYWORDS):
		return {
			"base_path": PROP_PBR_METAL_PATH,
			"metallic": 0.45,
			"uv_scale": Vector3(1.5, 1.5, 1.5),
		}
	if _contains_any_keyword(mat_name, PROP_PBR_TERRACOTTA_KEYWORDS):
		return {
			"base_path": PROP_PBR_TERRACOTTA_PATH,
			"metallic": 0.0,
			"uv_scale": Vector3(1.5, 1.5, 1.5),
		}
	if _contains_any_keyword(mat_name, PROP_PBR_STONE_KEYWORDS):
		var stone_path: String = (
			_current_biome_trim_pbr_path
			if not _current_biome_trim_pbr_path.is_empty()
			else PROP_PBR_DEFAULT_STONE_PATH
		)
		return {
			"base_path": stone_path,
			"metallic": 0.0,
			"uv_scale": Vector3(1.2, 1.2, 1.2),
		}
	return {}


static func _contains_any_keyword(text: String, keywords: Array[String]) -> bool:
	for kw: String in keywords:
		if text.contains(kw):
			return true
	return false


static func _compute_prop_tint_color(orig_color: Color) -> Color:
	var luma: float = orig_color.r * 0.2126 + orig_color.g * 0.7152 + orig_color.b * 0.0722
	var brightness: float = clampf(0.95 + (luma - 0.64) * 0.75, 0.85, 1.05)
	var max_c: float = maxf(maxf(orig_color.r, orig_color.g), maxf(orig_color.b, 0.001))
	var nr: float = orig_color.r / max_c
	var ng: float = orig_color.g / max_c
	var nb: float = orig_color.b / max_c
	var avg_c: float = maxf((nr + ng + nb) / 3.0, 0.001)
	var rf: float = clampf(brightness * lerpf(1.0, nr / avg_c, 0.25), 0.85, 1.05)
	var gf: float = clampf(brightness * lerpf(1.0, ng / avg_c, 0.25), 0.85, 1.05)
	var bf: float = clampf(brightness * lerpf(1.0, nb / avg_c, 0.25), 0.85, 1.05)
	return Color(rf, gf, bf, 1.0)


func _get_or_create_prop_pbr_material(
	base_path: String,
	metallic_val: float,
	uv_scale: Vector3,
	tint_color: Color
) -> StandardMaterial3D:
	if base_path.is_empty():
		return null
	var cache_key: String = "%s|m=%.2f|uv=%.2f,%.2f,%.2f|c=%.2f,%.2f,%.2f|px=%d" % [
		base_path,
		metallic_val,
		uv_scale.x,
		uv_scale.y,
		uv_scale.z,
		tint_color.r,
		tint_color.g,
		tint_color.b,
		1 if use_pixel_filter else 0,
	]
	if _prop_pbr_cache.has(cache_key):
		var cached: Variant = _prop_pbr_cache[cache_key]
		return cached as StandardMaterial3D if cached is StandardMaterial3D else null

	var base_mat: StandardMaterial3D = _get_asset_registry().load_pbr_material({
		"base_path": base_path,
		"normal_scale": 1.0,
		"use_triplanar": false,
		"uv1_scale": uv_scale,
		"cull_mode": BaseMaterial3D.CULL_BACK,
	})
	if base_mat == null:
		_prop_pbr_cache[cache_key] = null
		return null

	var mat: StandardMaterial3D = base_mat.duplicate() as StandardMaterial3D
	if mat == null:
		return null
	mat.albedo_color = tint_color
	mat.roughness = 1.0
	mat.metallic = metallic_val
	if mat.normal_texture != null:
		mat.normal_enabled = true
		mat.normal_scale = 1.0
	mat.uv1_triplanar = false
	mat.uv1_world_triplanar = false
	mat.uv1_scale = uv_scale
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.texture_filter = (
		BaseMaterial3D.TEXTURE_FILTER_NEAREST if use_pixel_filter
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	)
	_prop_pbr_cache[cache_key] = mat
	return mat


func _build_glow_flower_fallback(holder: Node3D, ev: Dictionary) -> void:
	var raw_col: Variant = ev.get("prop_light_color", Color(0.360784, 0.882353, 0.901961, 1.0))
	var glow_col: Color = raw_col as Color if raw_col is Color else Color(0.360784, 0.882353, 0.901961, 1.0)
	var light_energy: float = float(ev.get("prop_light_energy", 0.85))
	var light_range: float = float(ev.get("prop_light_range", 3.2))

	var stem_mat: StandardMaterial3D = StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.16, 0.36, 0.20, 1.0)
	stem_mat.roughness = 0.85

	# 하단 줄기
	var lower_stem_mesh: CylinderMesh = CylinderMesh.new()
	lower_stem_mesh.radial_segments = 6
	lower_stem_mesh.rings = 1
	lower_stem_mesh.top_radius = 0.025
	lower_stem_mesh.bottom_radius = 0.04
	lower_stem_mesh.height = 0.56
	var lower_stem: MeshInstance3D = MeshInstance3D.new()
	lower_stem.name = "StemLower"
	lower_stem.mesh = lower_stem_mesh
	lower_stem.material_override = stem_mat
	lower_stem.position = Vector3(0.0, 0.27, 0.0)
	lower_stem.rotation_degrees = Vector3(0.0, 0.0, 10.0)
	holder.add_child(lower_stem)

	# 상단 아치형 줄기
	var upper_stem_mesh: CylinderMesh = CylinderMesh.new()
	upper_stem_mesh.radial_segments = 6
	upper_stem_mesh.rings = 1
	upper_stem_mesh.top_radius = 0.016
	upper_stem_mesh.bottom_radius = 0.024
	upper_stem_mesh.height = 0.34
	var upper_stem: MeshInstance3D = MeshInstance3D.new()
	upper_stem.name = "StemUpper"
	upper_stem.mesh = upper_stem_mesh
	upper_stem.material_override = stem_mat
	upper_stem.position = Vector3(-0.08, 0.67, 0.0)
	upper_stem.rotation_degrees = Vector3(0.0, 0.0, 34.0)
	holder.add_child(upper_stem)

	# 발광 종꽃 봉오리
	var bud_mat: StandardMaterial3D = StandardMaterial3D.new()
	bud_mat.albedo_color = glow_col
	bud_mat.emission_enabled = true
	bud_mat.emission = glow_col
	bud_mat.emission_energy_multiplier = 1.6
	bud_mat.roughness = 0.35

	var bud_mesh: SphereMesh = SphereMesh.new()
	bud_mesh.radial_segments = 10
	bud_mesh.rings = 6
	bud_mesh.radius = 0.11
	bud_mesh.height = 0.24
	var bud_node: MeshInstance3D = MeshInstance3D.new()
	bud_node.name = "GlowBud"
	bud_node.mesh = bud_mesh
	bud_node.material_override = bud_mat
	bud_node.position = Vector3(-0.18, 0.74, 0.0)
	holder.add_child(bud_node)

	# 은은한 포인트 라이트
	var glow_light: OmniLight3D = OmniLight3D.new()
	glow_light.name = "GlowLight"
	glow_light.position = Vector3(-0.18, 0.76, 0.0)
	glow_light.light_color = glow_col
	glow_light.light_energy = light_energy
	glow_light.omni_range = light_range
	glow_light.shadow_enabled = false
	holder.add_child(glow_light)


func _build_swamp_surface_effects(swamp_cells: Array[Vector2i], modular_cfg: BiomeConfig) -> void:
	if swamp_cells.is_empty():
		return

	var root: Node3D = _ensure_outdoor_props_root()
	var effects_root: Node3D = Node3D.new()
	effects_root.name = "SurfaceEffects"
	root.add_child(effects_root)

	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF
	var half: float = tile_size * 0.5
	for cell: Vector2i in swamp_cells:
		var w: Vector3 = MapData.grid_to_world(cell, tile_size, 0.0)
		min_x = minf(min_x, w.x - half)
		max_x = maxf(max_x, w.x + half)
		min_z = minf(min_z, w.z - half)
		max_z = maxf(max_z, w.z + half)

	var center: Vector3 = Vector3((min_x + max_x) * 0.5, 0.03, (min_z + max_z) * 0.5)
	var extents: Vector3 = Vector3(
		maxf((max_x - min_x) * 0.45, 0.25),
		0.02,
		maxf((max_z - min_z) * 0.45, 0.25)
	)

	var bubble_mesh: SphereMesh = SphereMesh.new()
	bubble_mesh.radial_segments = 6
	bubble_mesh.rings = 3
	bubble_mesh.radius = 0.04
	bubble_mesh.height = 0.08

	var bubble_mat: StandardMaterial3D = StandardMaterial3D.new()
	bubble_mat.albedo_color = modular_cfg.swamp_floor_color.lightened(0.45)
	bubble_mat.albedo_color.a = 0.65
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.roughness = 0.15
	bubble_mat.emission_enabled = true
	bubble_mat.emission = modular_cfg.swamp_floor_color.lightened(0.25)
	bubble_mat.emission_energy_multiplier = 0.45
	bubble_mesh.material = bubble_mat

	var bubbles: CPUParticles3D = CPUParticles3D.new()
	bubbles.name = "SwampBubbles"
	bubbles.position = center
	bubbles.mesh = bubble_mesh
	bubbles.amount = clampi(swamp_cells.size() * 6, 8, 48)
	bubbles.lifetime = 2.0
	bubbles.preprocess = 0.5
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bubbles.emission_box_extents = extents
	bubbles.direction = Vector3.UP
	bubbles.spread = 15.0
	bubbles.gravity = Vector3(0.0, 0.12, 0.0)
	bubbles.initial_velocity_min = 0.08
	bubbles.initial_velocity_max = 0.22
	bubbles.scale_amount_min = 0.6
	bubbles.scale_amount_max = 1.25
	bubbles.emitting = true
	effects_root.add_child(bubbles)


func _create_swamp_floor_material(biome_id: String, modular_cfg: BiomeConfig) -> StandardMaterial3D:
	var mat: StandardMaterial3D = _create_biome_material(biome_id, "floor")
	mat.albedo_color = modular_cfg.swamp_floor_color
	mat.roughness = modular_cfg.swamp_floor_roughness
	mat.metallic = 0.05
	return mat


func _create_water_floor_material(biome_id: String, modular_cfg: BiomeConfig) -> StandardMaterial3D:
	var mat: StandardMaterial3D = _create_biome_material(biome_id, "floor")
	mat.albedo_color = modular_cfg.water_floor_color
	mat.roughness = modular_cfg.water_floor_roughness
	mat.metallic = 0.08
	if modular_cfg.water_floor_emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = modular_cfg.water_floor_emission_color
		mat.emission_energy_multiplier = modular_cfg.water_floor_emission_energy
	return mat


func _populate_modular_multimeshes(
	parent: Node3D,
	items: Array,
	meshes: Array[Mesh],
	material_override: Material = null,
	secondary_material_override: Material = null
) -> void:
	if items.is_empty() or meshes.is_empty():
		return

	var mesh_count: int = meshes.size()
	var grouped: Dictionary = {}
	for item_raw: Variant in items:
		if not (item_raw is Dictionary):
			continue
		var item: Dictionary = item_raw as Dictionary
		var area: Vector2i = item.get("area", Vector2i.ZERO) as Vector2i
		var variant: int = posmod(int(item.get("variant", 0)), mesh_count)
		var xf: Transform3D = item.get("xf", Transform3D.IDENTITY) as Transform3D
		var key: Vector3i = Vector3i(area.x, area.y, variant)
		if not grouped.has(key):
			grouped[key] = []
		(grouped[key] as Array).append(xf)

	var sorted_keys: Array[Vector3i] = []
	for k: Variant in grouped.keys():
		if k is Vector3i:
			sorted_keys.append(k as Vector3i)
	sorted_keys.sort_custom(_compare_region_variant_key)

	var styled_mesh_cache: Dictionary = {}
	for key: Vector3i in sorted_keys:
		var rx: int = key.x
		var ry: int = key.y
		var variant: int = key.z
		var transforms: Array = grouped[key] as Array
		if transforms.is_empty():
			continue

		var mesh: Mesh = meshes[variant]
		if mesh == null:
			continue

		var target_mesh: Mesh = mesh
		var apply_override: Material = material_override
		if material_override != null and secondary_material_override != null and mesh.get_surface_count() > 1:
			if not styled_mesh_cache.has(variant):
				var dup_mesh: Mesh = mesh.duplicate() as Mesh
				if dup_mesh != null:
					dup_mesh.surface_set_material(0, material_override)
					for s_idx: int in range(1, dup_mesh.get_surface_count()):
						dup_mesh.surface_set_material(s_idx, secondary_material_override)
					styled_mesh_cache[variant] = dup_mesh
				else:
					styled_mesh_cache[variant] = mesh
			target_mesh = styled_mesh_cache[variant] as Mesh
			apply_override = null

		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = target_mesh
		mm.instance_count = transforms.size()

		var mesh_aabb: AABB = target_mesh.get_aabb()
		var has_bounds: bool = false
		var bounds: AABB = AABB()
		for i: int in range(transforms.size()):
			var xf: Transform3D = transforms[i] as Transform3D
			mm.set_instance_transform(i, xf)
			var inst_aabb: AABB = xf * mesh_aabb
			if not has_bounds:
				bounds = inst_aabb
				has_bounds = true
			else:
				bounds = bounds.merge(inst_aabb)

		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Area_%d_%d_V%d" % [rx, ry, variant]
		mmi.multimesh = mm
		if apply_override != null:
			mmi.material_override = apply_override
		if has_bounds:
			var padded: AABB = bounds.grow(0.01)
			mm.custom_aabb = padded
			mmi.custom_aabb = padded

		parent.add_child(mmi)


static func _compare_region_variant_key(a: Vector3i, b: Vector3i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	if a.x != b.x:
		return a.x < b.x
	return a.z < b.z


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
	_build_procedural_trunks(floor_id, biome_id)
	_build_procedural_canopy(floor_id, biome_id)


func _build_procedural_trunks(floor_id: int, biome_id: String) -> void:
	var wall_tiles: Array[Vector2i] = _collect_visible_wall_tiles(floor_id)
	if wall_tiles.is_empty():
		return

	var trunk_transforms: Array[Transform3D] = []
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

	if trunk_transforms.is_empty():
		return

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


func _build_procedural_canopy(floor_id: int, biome_id: String) -> void:
	var wall_tiles: Array[Vector2i] = _collect_visible_wall_tiles(floor_id)
	if wall_tiles.is_empty():
		return

	var foliage_transforms: Array[Transform3D] = []
	for pos: Vector2i in wall_tiles:
		var cx: float = float(pos.x) * tile_size
		var cz: float = float(pos.y) * tile_size
		var pull: Vector2 = _get_walkable_pull_vector(pos, floor_id)

		var edge_bias: float = lerpf(0.20, 0.34, _hash_float(pos.x, pos.y, 11)) * tile_size
		var jitter_x: float = (_hash_float(pos.x, pos.y, 17) - 0.5) * tile_size * 0.24
		var jitter_z: float = (_hash_float(pos.x, pos.y, 23) - 0.5) * tile_size * 0.24
		var tx: float = cx + pull.x * edge_bias + jitter_x
		var tz: float = cz + pull.y * edge_bias + jitter_z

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

	_finalize_foliage_multimesh(biome_id, foliage_transforms)


func _build_procedural_canopy_for_trees(
	biome_id: String,
	trees: Array,
	tree_meshes: Array[Mesh],
	modular_cfg: BiomeConfig
) -> void:
	if trees.is_empty():
		return

	var cards_per_tree: int = maxi(modular_cfg.modular_canopy_cards_per_tree, 1)
	var scale_mult: float = maxf(modular_cfg.modular_canopy_scale_multiplier, 0.5)
	var inward_max: float = maxf(modular_cfg.modular_canopy_corridor_inward_offset, 0.0)
	var arch_count: int = maxi(cards_per_tree / 2, 1)

	var foliage_transforms: Array[Transform3D] = []
	for tree_raw: Variant in trees:
		if not (tree_raw is Dictionary):
			continue
		var t: Dictionary = tree_raw as Dictionary
		var wall: Vector2i = t.get("wall", Vector2i.ZERO) as Vector2i
		var xf: Transform3D = t.get("xf", Transform3D.IDENTITY) as Transform3D
		var front: Vector3 = (-xf.basis.z).normalized()
		var right: Vector3 = xf.basis.x.normalized()
		var canopy_y: float = _compute_canopy_y_for_tree(t, tree_meshes, modular_cfg)

		var tx: float = xf.origin.x
		var tz: float = xf.origin.z
		var base_scale: float = lerpf(0.92, 1.14, _hash_float(wall.x, wall.y, 61)) * scale_mult
		var base_yaw: float = _hash_float(wall.x, wall.y, 67) * TAU

		for k: int in range(cards_per_tree):
			var h1: float = _hash_float(wall.x, wall.y, 71 + k * 13)
			var h2: float = _hash_float(wall.x, wall.y, 73 + k * 17)
			var h3: float = _hash_float(wall.x, wall.y, 79 + k * 19)
			var h4: float = _hash_float(wall.x, wall.y, 83 + k * 23)

			if k < arch_count:
				# 통로 안쪽(0.20~0.45m)으로 뻗어 머리 위로 울창한 숲 터널 아치를 형성하는 카드
				var inward: float = lerpf(inward_max * 0.45, inward_max, h1)
				var lateral: float = lerpf(-0.42, 0.42, h2)
				var px: float = tx + front.x * inward + right.x * lateral
				var pz: float = tz + front.z * inward + right.z * lateral
				var py: float = maxf(canopy_y + lerpf(-0.12, 0.34, h3), 2.52)

				var yaw: float = base_yaw + float(k) * (PI / float(arch_count)) + lerpf(-0.22, 0.22, h4)
				var pitch: float = lerpf(0.46, 0.88, h1) # 천장 아치형 기울기(하단 시야 1.144m 완전 보존)
				var roll: float = lerpf(-0.18, 0.18, h2)
				var sx: float = base_scale * lerpf(0.95, 1.16, h3)
				var sy: float = base_scale * lerpf(0.68, 0.86, h4)
				var f_basis: Basis = Basis.from_euler(Vector3(pitch, yaw, roll)).scaled(Vector3(sx, sy, 1.0))
				foliage_transforms.append(Transform3D(f_basis, Vector3(px, py, pz)))
			else:
				# 상단 크라운 캐노피(나무 상부를 빈틈없이 덮어 다층 숲 실루엣 완성)
				var crown_idx: int = k - arch_count
				var crown_total: int = maxi(cards_per_tree - arch_count, 1)
				var inward: float = lerpf(-0.08, inward_max * 0.55, h1)
				var lateral: float = lerpf(-0.36, 0.36, h2)
				var px: float = tx + front.x * inward + right.x * lateral
				var pz: float = tz + front.z * inward + right.z * lateral
				var py: float = maxf(canopy_y + lerpf(0.32, 0.96, h3), 2.85)

				var yaw: float = base_yaw + (PI * 0.25) + float(crown_idx) * (PI / float(crown_total)) + lerpf(-0.20, 0.20, h4)
				var pitch: float = lerpf(-0.34, 0.34, h1)
				var roll: float = lerpf(-0.16, 0.16, h2)
				var cs: float = base_scale * lerpf(0.98, 1.22, h3)
				var f_basis: Basis = Basis.from_euler(Vector3(pitch, yaw, roll)).scaled(Vector3(cs, cs * 0.88, 1.0))
				foliage_transforms.append(Transform3D(f_basis, Vector3(px, py, pz)))

	_finalize_foliage_multimesh(biome_id, foliage_transforms)


func _finalize_foliage_multimesh(biome_id: String, foliage_transforms: Array[Transform3D]) -> void:
	if foliage_transforms.is_empty():
		return

	last_canopy_transforms = foliage_transforms.duplicate()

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

	var mesh_aabb: AABB = foliage_mesh.get_aabb()
	var has_bounds: bool = false
	var bounds: AABB = AABB()
	for i: int in range(foliage_transforms.size()):
		var xf: Transform3D = foliage_transforms[i]
		foliage_mm.set_instance_transform(i, xf)
		var inst_aabb: AABB = xf * mesh_aabb
		if not has_bounds:
			bounds = inst_aabb
			has_bounds = true
		else:
			bounds = bounds.merge(inst_aabb)

	var foliage_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	foliage_node.name = "FoliageMultiMesh"
	foliage_node.multimesh = foliage_mm
	foliage_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if has_bounds:
		var padded: AABB = bounds.grow(0.01)
		foliage_mm.custom_aabb = padded
		foliage_node.custom_aabb = padded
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


func _add_door_lintel_geometry(
	st: SurfaceTool,
	pos: Vector2i,
	floor_id: int,
	cx: float,
	cz: float,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	door_h: float,
	ceil_h: float
) -> int:
	# 실내 천장 높이(2.55m) > 문 높이(2.20m)일 때 문 상단(2.20~2.55m) 인방 석재 마감 (틈새 0건)
	var ns_walls: int = (
		int(MapData.is_wall(Vector2i(pos.x, pos.y - 1), floor_id))
		+ int(MapData.is_wall(Vector2i(pos.x, pos.y + 1), floor_id))
	)
	var ew_walls: int = (
		int(MapData.is_wall(Vector2i(pos.x - 1, pos.y), floor_id))
		+ int(MapData.is_wall(Vector2i(pos.x + 1, pos.y), floor_id))
	)
	var half_thick: float = 0.14
	const TRIM_UV_SCALE: float = 0.625
	var face_uv: Vector2 = Vector2(tile_size * TRIM_UV_SCALE, (ceil_h - door_h) * TRIM_UV_SCALE)
	var soffit_uv: Vector2 = Vector2(half_thick * 2.0 * TRIM_UV_SCALE, tile_size * TRIM_UV_SCALE)

	if ns_walls >= ew_walls:
		var xl: float = cx - half_thick
		var xr: float = cx + half_thick
		# 서쪽(-X) 면
		_add_quad(st, Vector3(xl, ceil_h, z0), Vector3(xl, ceil_h, z1), Vector3(xl, door_h, z1), Vector3(xl, door_h, z0), Vector3.LEFT, face_uv)
		# 동쪽(+X) 면
		_add_quad(st, Vector3(xr, ceil_h, z1), Vector3(xr, ceil_h, z0), Vector3(xr, door_h, z0), Vector3(xr, door_h, z1), Vector3.RIGHT, face_uv)
		# 하단 밑면(-Y)
		_add_quad(st, Vector3(xl, door_h, z1), Vector3(xr, door_h, z1), Vector3(xr, door_h, z0), Vector3(xl, door_h, z0), Vector3.DOWN, soffit_uv)
	else:
		var zn: float = cz - half_thick
		var zs: float = cz + half_thick
		# 북쪽(-Z) 면
		_add_quad(st, Vector3(x1, ceil_h, zn), Vector3(x0, ceil_h, zn), Vector3(x0, door_h, zn), Vector3(x1, door_h, zn), Vector3.FORWARD, face_uv)
		# 남쪽(+Z) 면
		_add_quad(st, Vector3(x0, ceil_h, zs), Vector3(x1, ceil_h, zs), Vector3(x1, door_h, zs), Vector3(x0, door_h, zs), Vector3.BACK, face_uv)
		# 하단 밑면(-Y)
		_add_quad(st, Vector3(x0, door_h, zs), Vector3(x1, door_h, zs), Vector3(x1, door_h, zn), Vector3(x0, door_h, zn), Vector3.DOWN, Vector2(tile_size * TRIM_UV_SCALE, half_thick * 2.0 * TRIM_UV_SCALE))
	return 3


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


func _add_arched_ceiling_tile(
	st: SurfaceTool,
	pos: Vector2i,
	floor_id: int,
	cx: float,
	cz: float,
	ceil_h: float,
	spring_y: float,
	segments: int
) -> int:
	var half: float = tile_size * 0.5
	var rise: float = maxf(ceil_h - spring_y, 0.01)
	var segs: int = clampi(segments, 4, 32)
	var uv_unit: float = 2.0

	var ns_walls: bool = (
		MapData.is_wall(Vector2i(pos.x, pos.y - 1), floor_id)
		and MapData.is_wall(Vector2i(pos.x, pos.y + 1), floor_id)
	)
	var ew_walls: bool = (
		MapData.is_wall(Vector2i(pos.x - 1, pos.y), floor_id)
		and MapData.is_wall(Vector2i(pos.x + 1, pos.y), floor_id)
	)

	var offsets: PackedFloat32Array = PackedFloat32Array()
	var heights: PackedFloat32Array = PackedFloat32Array()
	var arcs: PackedFloat32Array = PackedFloat32Array()
	var cos_vals: PackedFloat32Array = PackedFloat32Array()
	var sin_vals: PackedFloat32Array = PackedFloat32Array()
	offsets.resize(segs + 1)
	heights.resize(segs + 1)
	arcs.resize(segs + 1)
	cos_vals.resize(segs + 1)
	sin_vals.resize(segs + 1)

	var cum_arc: float = 0.0
	for i: int in range(segs + 1):
		var theta: float = (PI * float(i)) / float(segs)
		var ct: float = cos(theta)
		var st_v: float = sin(theta)
		var off: float = -half * ct
		var hy: float = spring_y + rise * st_v
		offsets[i] = off
		heights[i] = hy
		cos_vals[i] = ct
		sin_vals[i] = st_v
		if i > 0:
			var dx: float = offsets[i] - offsets[i - 1]
			var dy: float = heights[i] - heights[i - 1]
			cum_arc += sqrt(dx * dx + dy * dy)
		arcs[i] = cum_arc

	# 1. 남북 직선 통로 (동·서 벽): X축 아치 배럴 볼트, Z축 진행
	if ew_walls and not ns_walls:
		var v_prog: float = tile_size / uv_unit
		var z0: float = cz - half
		var z1: float = cz + half
		for i: int in range(segs):
			var n0: Vector3 = Vector3(rise * cos_vals[i], -half * sin_vals[i], 0.0).normalized()
			var n1: Vector3 = Vector3(rise * cos_vals[i + 1], -half * sin_vals[i + 1], 0.0).normalized()
			var u0: float = arcs[i] / uv_unit
			var u1: float = arcs[i + 1] / uv_unit
			var p_sw: Vector3 = Vector3(cx + offsets[i], heights[i], z1)
			var p_se: Vector3 = Vector3(cx + offsets[i + 1], heights[i + 1], z1)
			var p_ne: Vector3 = Vector3(cx + offsets[i + 1], heights[i + 1], z0)
			var p_nw: Vector3 = Vector3(cx + offsets[i], heights[i], z0)
			_add_smooth_tri(st, p_sw, p_se, p_ne, n0, n1, n1, Vector2(u0, v_prog), Vector2(u1, v_prog), Vector2(u1, 0.0))
			_add_smooth_tri(st, p_sw, p_ne, p_nw, n0, n1, n0, Vector2(u0, v_prog), Vector2(u1, 0.0), Vector2(u0, 0.0))
		return segs

	# 2. 동서 직선 통로 (북·남 벽): Z축 아치 배럴 볼트, X축 진행
	if ns_walls and not ew_walls:
		var u_prog: float = tile_size / uv_unit
		var x0: float = cx - half
		var x1: float = cx + half
		for i: int in range(segs):
			var n0: Vector3 = Vector3(0.0, -half * sin_vals[i], rise * cos_vals[i]).normalized()
			var n1: Vector3 = Vector3(0.0, -half * sin_vals[i + 1], rise * cos_vals[i + 1]).normalized()
			var v0: float = arcs[i] / uv_unit
			var v1: float = arcs[i + 1] / uv_unit
			var p_sw: Vector3 = Vector3(x0, heights[i + 1], cz + offsets[i + 1])
			var p_se: Vector3 = Vector3(x1, heights[i + 1], cz + offsets[i + 1])
			var p_ne: Vector3 = Vector3(x1, heights[i], cz + offsets[i])
			var p_nw: Vector3 = Vector3(x0, heights[i], cz + offsets[i])
			_add_smooth_tri(st, p_sw, p_se, p_ne, n1, n1, n0, Vector2(0.0, v1), Vector2(u_prog, v1), Vector2(u_prog, v0))
			_add_smooth_tri(st, p_sw, p_ne, p_nw, n1, n0, n0, Vector2(0.0, v1), Vector2(u_prog, v0), Vector2(0.0, v0))
		return segs

	# 3. 교차부 및 홀 타일: 벽면·직선 통로 접합면만 아치 곡면으로 빈틈없이 연결하고 개방 홀 내부는 2.56m 천장 유지
	var n_wall: bool = MapData.is_wall(Vector2i(pos.x, pos.y - 1), floor_id)
	var s_wall: bool = MapData.is_wall(Vector2i(pos.x, pos.y + 1), floor_id)
	var w_wall: bool = MapData.is_wall(Vector2i(pos.x - 1, pos.y), floor_id)
	var e_wall: bool = MapData.is_wall(Vector2i(pos.x + 1, pos.y), floor_id)

	var n_corr: bool = (not n_wall) and (_is_straight_corridor_tile(Vector2i(pos.x, pos.y - 1), floor_id) == 1)
	var s_corr: bool = (not s_wall) and (_is_straight_corridor_tile(Vector2i(pos.x, pos.y + 1), floor_id) == 1)
	var w_corr: bool = (not w_wall) and (_is_straight_corridor_tile(Vector2i(pos.x - 1, pos.y), floor_id) == 2)
	var e_corr: bool = (not e_wall) and (_is_straight_corridor_tile(Vector2i(pos.x + 1, pos.y), floor_id) == 2)

	if not (n_wall or s_wall or w_wall or e_wall or n_corr or s_corr or w_corr or e_corr):
		var uv_tile: float = tile_size / uv_unit
		_add_quad(
			st,
			Vector3(cx - half, ceil_h, cz + half),
			Vector3(cx + half, ceil_h, cz + half),
			Vector3(cx + half, ceil_h, cz - half),
			Vector3(cx - half, ceil_h, cz - half),
			Vector3.DOWN,
			Vector2(uv_tile, uv_tile)
		)
		return 1

	var half_segs: int = segs / 2
	var grid_y: PackedFloat32Array = PackedFloat32Array()
	var row_stride: int = segs + 1
	grid_y.resize(row_stride * row_stride)

	for j: int in range(row_stride):
		var y_v: float = heights[j]
		for i: int in range(row_stride):
			var y_u: float = heights[i]
			var y_val: float = ceil_h
			if w_wall and i < half_segs:
				y_val = minf(y_val, y_u)
			if e_wall and i > half_segs:
				y_val = minf(y_val, y_u)
			if n_wall and j < half_segs:
				y_val = minf(y_val, y_v)
			if s_wall and j > half_segs:
				y_val = minf(y_val, y_v)
			if n_corr and j < half_segs:
				y_val = minf(y_val, maxf(y_u, y_v))
			if s_corr and j > half_segs:
				y_val = minf(y_val, maxf(y_u, y_v))
			if w_corr and i < half_segs:
				y_val = minf(y_val, maxf(y_u, y_v))
			if e_corr and i > half_segs:
				y_val = minf(y_val, maxf(y_u, y_v))
			grid_y[j * row_stride + i] = y_val

	for j: int in range(segs):
		for i: int in range(segs):
			var p_nw: Vector3 = Vector3(cx + offsets[i], grid_y[j * row_stride + i], cz + offsets[j])
			var p_ne: Vector3 = Vector3(cx + offsets[i + 1], grid_y[j * row_stride + i + 1], cz + offsets[j])
			var p_se: Vector3 = Vector3(cx + offsets[i + 1], grid_y[(j + 1) * row_stride + i + 1], cz + offsets[j + 1])
			var p_sw: Vector3 = Vector3(cx + offsets[i], grid_y[(j + 1) * row_stride + i], cz + offsets[j + 1])

			var use_nw_se_split: bool = (i < half_segs and j < half_segs) or (i >= half_segs and j >= half_segs)
			if use_nw_se_split:
				_emit_vault_tri(st, p_sw, p_se, p_nw, i, j + 1, i + 1, j + 1, i, j, half, uv_unit, offsets, arcs)
				_emit_vault_tri(st, p_nw, p_se, p_ne, i, j, i + 1, j + 1, i + 1, j, half, uv_unit, offsets, arcs)
			else:
				_emit_vault_tri(st, p_sw, p_se, p_ne, i, j + 1, i + 1, j + 1, i + 1, j, half, uv_unit, offsets, arcs)
				_emit_vault_tri(st, p_sw, p_ne, p_nw, i, j + 1, i + 1, j, i, j, half, uv_unit, offsets, arcs)
	return segs * segs


func _emit_vault_tri(
	st: SurfaceTool,
	pa: Vector3,
	pb: Vector3,
	pc: Vector3,
	ia: int,
	ja: int,
	ib: int,
	jb: int,
	ic: int,
	jc: int,
	half: float,
	uv_unit: float,
	offsets: PackedFloat32Array,
	arcs: PackedFloat32Array
) -> void:
	# CW 앞면 법선 = (pc - pa).cross(pb - pa) (실내 천장 하향 법선)
	var face_n: Vector3 = (pc - pa).cross(pb - pa)
	if face_n.length_squared() > 1e-10:
		face_n = face_n.normalized()
	else:
		face_n = Vector3.DOWN

	var use_x_arc: bool = absf(face_n.x) >= absf(face_n.z)
	var uva: Vector2
	var uvb: Vector2
	var uvc: Vector2
	if absf(face_n.x) < 0.05 and absf(face_n.z) < 0.05:
		uva = Vector2((offsets[ia] + half) / uv_unit, (offsets[ja] + half) / uv_unit)
		uvb = Vector2((offsets[ib] + half) / uv_unit, (offsets[jb] + half) / uv_unit)
		uvc = Vector2((offsets[ic] + half) / uv_unit, (offsets[jc] + half) / uv_unit)
	elif use_x_arc:
		uva = Vector2(arcs[ia] / uv_unit, (offsets[ja] + half) / uv_unit)
		uvb = Vector2(arcs[ib] / uv_unit, (offsets[jb] + half) / uv_unit)
		uvc = Vector2(arcs[ic] / uv_unit, (offsets[jc] + half) / uv_unit)
	else:
		uva = Vector2((offsets[ia] + half) / uv_unit, arcs[ja] / uv_unit)
		uvb = Vector2((offsets[ib] + half) / uv_unit, arcs[jb] / uv_unit)
		uvc = Vector2((offsets[ic] + half) / uv_unit, arcs[jc] / uv_unit)

	_add_smooth_tri(st, pa, pb, pc, face_n, face_n, face_n, uva, uvb, uvc)


func _add_smooth_tri(
	st: SurfaceTool,
	pa: Vector3,
	pb: Vector3,
	pc: Vector3,
	na: Vector3,
	nb: Vector3,
	nc: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2
) -> void:
	st.set_normal(na)
	st.set_uv(uva)
	st.add_vertex(pa)

	st.set_normal(nb)
	st.set_uv(uvb)
	st.add_vertex(pb)

	st.set_normal(nc)
	st.set_uv(uvc)
	st.add_vertex(pc)


func _add_quad(
	st: SurfaceTool,
	tl: Vector3,
	tr: Vector3,
	br: Vector3,
	bl: Vector3,
	normal: Vector3,
	uv_extent: Vector2 = Vector2.ONE
) -> void:
	# Godot 4 front-face winding: 시계 방향(CW) (tl -> tr -> br, tl -> br -> bl)
	var uv_tl: Vector2 = Vector2(0.0, 0.0)
	var uv_tr: Vector2 = Vector2(uv_extent.x, 0.0)
	var uv_br: Vector2 = Vector2(uv_extent.x, uv_extent.y)
	var uv_bl: Vector2 = Vector2(0.0, uv_extent.y)

	# Triangle 1: tl -> tr -> br
	st.set_normal(normal)
	st.set_uv(uv_tl)
	st.add_vertex(tl)

	st.set_normal(normal)
	st.set_uv(uv_tr)
	st.add_vertex(tr)

	st.set_normal(normal)
	st.set_uv(uv_br)
	st.add_vertex(br)

	# Triangle 2: tl -> br -> bl
	st.set_normal(normal)
	st.set_uv(uv_tl)
	st.add_vertex(tl)

	st.set_normal(normal)
	st.set_uv(uv_br)
	st.add_vertex(br)

	st.set_normal(normal)
	st.set_uv(uv_bl)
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
