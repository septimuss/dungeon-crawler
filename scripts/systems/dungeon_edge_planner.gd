class_name DungeonEdgePlanner
extends RefCounted

## 야외 바이옴(숲 등)의 노출 벽면·외각/내각 모서리·벽 칸 단위 나무·벽면 소형 프롭 배치를 계산하는 순수 결정론적 플래너.
## - MapData의 20x20 그리드와 이벤트 예약 좌표를 직접 참조하여 벽면 앵커/정면 Transform3D,
##   5x5 구역 분류, 외각 모서리(outer_corners), 내각 코너 플래그(inner_corner_left/right),
##   문/이벤트 예약 칸 및 min_event_clearance 침범 배제, 벽 칸당 최대 1나무 선택,
##   인접 줄기 최소 간격 검사, 벽 하단 소형 프롭(edge_props) 부착점을 산출한다.
## - 씬 노드나 렌더링 리소스에 의존하지 않는 순수 RefCounted 계산기이다.

const SEED_VERSION: int = 1
const DEFAULT_TILE_SIZE: float = 2.0
const DEFAULT_REGION_SIZE: int = 5
const DEFAULT_TREE_DENSITY_PCT: int = 52
const DEFAULT_MIN_TREE_SPACING: float = 1.2
const DEFAULT_MIN_EVENT_CLEARANCE: float = 0.85
const DEFAULT_BASE_PROP_DENSITY_PCT: int = 38


static func seed_for(floor_id: int, p: Vector2i, facing: int, salt: int) -> int:
	return hash([SEED_VERSION, floor_id, p.x, p.y, facing, salt]) & 0x7fffffff


static func generate(
	floor_id: int,
	tile_size: float = DEFAULT_TILE_SIZE,
	region_size: int = DEFAULT_REGION_SIZE,
	tree_density_pct: int = DEFAULT_TREE_DENSITY_PCT,
	min_tree_spacing: float = DEFAULT_MIN_TREE_SPACING,
	reserved_cells: Array[Vector2i] = [],
	wall_variant_count: int = 1,
	tree_variant_count: int = 1,
	outer_corner_variant_count: int = 1,
	base_prop_density_pct: int = DEFAULT_BASE_PROP_DENSITY_PCT,
	base_prop_variant_count: int = 1,
	min_event_clearance: float = DEFAULT_MIN_EVENT_CLEARANCE,
	edge_prop_height_offset: float = 0.0,
	enable_vault_ribs: bool = false,
	vault_rib_stride: int = 2,
	vault_rib_variant_count: int = 1
) -> Dictionary:
	var ground: Array[Vector2i] = []
	var edges: Array[Dictionary] = []
	var grate_walls: Array[Dictionary] = []
	var trees: Array[Dictionary] = []
	var outer_corners: Array[Dictionary] = []
	var edge_props: Array[Dictionary] = []
	var vault_ribs: Array[Dictionary] = []
	var counts: Dictionary = {}
	var edge_lookup: Dictionary = {}
	var wall_overrides: Dictionary = MapData.get_floor_wall_overrides(floor_id)

	# 1. 예약 칸 수집 (호출자 전달 reserved_cells + MapData extra_reserved_cells + 층 이벤트 좌표)
	var reserved_set: Dictionary = {}
	for cell_pos: Vector2i in reserved_cells:
		reserved_set[cell_pos] = true

	for extra_pos: Vector2i in MapData.get_floor_extra_reserved_cells(floor_id):
		reserved_set[extra_pos] = true

	var floor_events: Dictionary = MapData.get_floor_events(floor_id)
	for ev_key: Variant in floor_events.keys():
		if ev_key is Vector2i:
			reserved_set[ev_key as Vector2i] = true

	var reserved: Array[Vector2i] = []
	for key: Variant in reserved_set.keys():
		if key is Vector2i:
			reserved.append(key as Vector2i)
	reserved.sort_custom(_compare_grid_pos)

	# 1b. 확장 클리어런스 대상(예약 칸 + 문 타일) 사전 수집
	var clearance_set: Dictionary = reserved_set.duplicate()
	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var cp: Vector2i = Vector2i(gx, gy)
			if MapData.get_tile(cp, floor_id) == MapData.TILE_DOOR:
				clearance_set[cp] = true

	var clearance_targets: Array[Vector2i] = []
	for key: Variant in clearance_set.keys():
		if key is Vector2i:
			clearance_targets.append(key as Vector2i)
	clearance_targets.sort_custom(_compare_grid_pos)

	var safe_region: int = maxi(region_size, 1)
	var safe_wall_variants: int = maxi(wall_variant_count, 1)
	var safe_tree_variants: int = maxi(tree_variant_count, 1)
	var safe_outer_corner_variants: int = maxi(outer_corner_variant_count, 1)
	var safe_base_prop_variants: int = maxi(base_prop_variant_count, 1)
	var safe_vault_rib_variants: int = maxi(vault_rib_variant_count, 1)
	var safe_vault_stride: int = maxi(vault_rib_stride, 1)
	var clamped_prop_density: int = clampi(base_prop_density_pct, 0, 100)
	var half_tile: float = tile_size * 0.5
	var clearance_radius: float = half_tile + maxf(min_event_clearance, 0.0)

	var best_tree_candidate_by_wall: Dictionary = {}
	var best_tree_score_by_wall: Dictionary = {}

	# 2. 이동 가능 칸 순회 및 노출 벽면·내각 플래그·하단 소형 프롭 부착점 산출
	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var p: Vector2i = Vector2i(gx, gy)
			var cell: int = MapData.get_tile(p, floor_id)
			if cell == MapData.TILE_WALL:
				continue

			ground.append(p)
			var excluded_for_tree: bool = (cell == MapData.TILE_DOOR) or reserved_set.has(p)

			# 아치 볼트 리브 배치(SPEC-27): 문이 아닌 양벽 통로 타일에 결정론적 stride 간격으로 산출
			if enable_vault_ribs and cell != MapData.TILE_DOOR and ((gx + gy) % safe_vault_stride == 0):
				var ns_walls: bool = (
					MapData.is_wall(Vector2i(gx, gy - 1), floor_id)
					and MapData.is_wall(Vector2i(gx, gy + 1), floor_id)
				)
				var ew_walls: bool = (
					MapData.is_wall(Vector2i(gx - 1, gy), floor_id)
					and MapData.is_wall(Vector2i(gx + 1, gy), floor_id)
				)
				var has_rib: bool = false
				var rib_rot_y: float = 0.0
				if ns_walls and not ew_walls:
					has_rib = true
					rib_rot_y = PI * 0.5
				elif ew_walls and not ns_walls:
					has_rib = true
					rib_rot_y = 0.0
				if has_rib:
					var rib_area: Vector2i = Vector2i(
						floori(float(p.x) / float(safe_region)),
						floori(float(p.y) / float(safe_region))
					)
					var rib_xf: Transform3D = Transform3D(
						Basis(Vector3.UP, rib_rot_y),
						MapData.grid_to_world(p, tile_size, 0.0)
					)
					var rib_variant: int = seed_for(floor_id, p, 0, 263) % safe_vault_rib_variants
					vault_ribs.append({
						"p": p,
						"rot_y": rib_rot_y,
						"xf": rib_xf,
						"area": rib_area,
						"variant": rib_variant,
					})

			for i: int in range(MapData.DIR_VECTORS.size()):
				var d: Vector2i = MapData.DIR_VECTORS[i]
				var wall: Vector2i = p + d
				if not MapData.is_wall(wall, floor_id):
					continue

				var toward_wall: Vector3 = Vector3(float(d.x), 0.0, float(d.y))
				var front: Vector3 = -toward_wall
				var anchor: Vector3 = MapData.grid_to_world(p, tile_size) + toward_wall * half_tile
				var frame: Transform3D = Transform3D(Basis.looking_at(front, Vector3.UP), anchor)
				var area: Vector2i = Vector2i(
					floori(float(p.x) / float(safe_region)),
					floori(float(p.y) / float(safe_region))
				)
				var edge_key: Vector3i = Vector3i(p.x, p.y, i)
				var wall_override_kind: String = String(wall_overrides.get(edge_key, "")).strip_edges().to_lower()
				var is_grate_wall: bool = (wall_override_kind == "grate")
				var wall_variant: int = 0 if is_grate_wall else (seed_for(floor_id, p, i, 17) % safe_wall_variants)

				# 내각 모서리 판별: 통로에서 벽을 바라볼 때 좌/우 인접 칸이 벽인지 기록
				var left_d: Vector2i = MapData.DIR_VECTORS[(i + 3) % 4]
				var right_d: Vector2i = MapData.DIR_VECTORS[(i + 1) % 4]
				var inner_corner_left: bool = MapData.is_wall(p + left_d, floor_id)
				var inner_corner_right: bool = MapData.is_wall(p + right_d, floor_id)

				var edge: Dictionary = {
					"p": p,
					"wall": wall,
					"dir": i,
					"xf": frame,
					"area": area,
					"variant": wall_variant,
					"edge_key": edge_key,
					"inner_corner_left": inner_corner_left,
					"inner_corner_right": inner_corner_right,
				}
				if is_grate_wall:
					edge["wall_override"] = "grate"
					grate_walls.append(edge)
				else:
					edges.append(edge)
				edge_lookup[edge_key] = true
				counts[wall] = int(counts.get(wall, 0)) + 1

				if not excluded_for_tree and not is_grate_wall:
					# 벽면 프롭 부착점 (바닥 프롭: Y=0, 통로 돌출 0.10~0.25m / 벽걸이 프롭: Y=edge_prop_height_offset, 벽면 밀착 Z=-0.06m)
					if clamped_prop_density > 0 and (seed_for(floor_id, p, i, 211) % 100 < clamped_prop_density):
						var rx_norm: float = float(seed_for(floor_id, p, i, 223) % 10001) / 10000.0
						var rz_norm: float = float(seed_for(floor_id, p, i, 227) % 10001) / 10000.0
						var jitter_x: float = lerpf(-0.55, 0.55, rx_norm)
						var prop_y: float = maxf(edge_prop_height_offset, 0.0)
						var jitter_z: float = 0.06 if prop_y > 0.0 else lerpf(0.10, 0.25, rz_norm)
						var prop_xf: Transform3D = frame.translated_local(Vector3(jitter_x, prop_y, -jitter_z))
						var prop_variant: int = seed_for(floor_id, p, i, 229) % safe_base_prop_variants
						edge_props.append({
							"p": p,
							"wall": wall,
							"dir": i,
							"xf": prop_xf,
							"area": area,
							"variant": prop_variant,
							"edge_key": edge_key,
						})

					# 확장 예약 클리어런스 검사 (인접 나무 돌출 방향이 문/예약 칸을 향할 때 배제)
					var blocked_by_clearance: bool = false
					if min_event_clearance > 0.0 and not clearance_targets.is_empty():
						var origin_2d: Vector2 = Vector2(anchor.x, anchor.z)
						var front_2d: Vector2 = Vector2(front.x, front.z)
						for prot_pos: Vector2i in clearance_targets:
							var prot_world: Vector3 = MapData.grid_to_world(prot_pos, tile_size)
							var to_prot: Vector2 = Vector2(prot_world.x, prot_world.z) - origin_2d
							if to_prot.length() < clearance_radius and to_prot.dot(front_2d) > 0.0:
								blocked_by_clearance = true
								break

					if not blocked_by_clearance:
						var cand_score: int = seed_for(floor_id, p, i, 42)
						if (
							not best_tree_candidate_by_wall.has(wall)
							or cand_score < int(best_tree_score_by_wall[wall])
						):
							best_tree_score_by_wall[wall] = cand_score
							best_tree_candidate_by_wall[wall] = edge

	# 3. 외각 모서리(outer_corners) 산출 — 직교 인접 두 면이 모두 통로에 노출된 벽 칸의 꼭짓점
	var exposed_walls: Array[Vector2i] = []
	for wall_key: Variant in counts.keys():
		if wall_key is Vector2i:
			exposed_walls.append(wall_key as Vector2i)
	exposed_walls.sort_custom(_compare_grid_pos)

	for wall: Vector2i in exposed_walls:
		for corner_id: int in range(4):
			var d1: Vector2i = MapData.DIR_VECTORS[corner_id]
			var d2: Vector2i = MapData.DIR_VECTORS[(corner_id + 1) % 4]
			if MapData.is_walkable(wall + d1, floor_id) and MapData.is_walkable(wall + d2, floor_id):
				var corner_dir: Vector3 = Vector3(float(d1.x + d2.x), 0.0, float(d1.y + d2.y))
				var c_anchor: Vector3 = MapData.grid_to_world(wall, tile_size) + corner_dir * half_tile
				var c_front: Vector3 = corner_dir.normalized()
				var c_frame: Transform3D = Transform3D(Basis.looking_at(c_front, Vector3.UP), c_anchor)
				var c_area: Vector2i = Vector2i(
					floori(float(wall.x) / float(safe_region)),
					floori(float(wall.y) / float(safe_region))
				)
				var c_variant: int = seed_for(floor_id, wall, corner_id, 173) % safe_outer_corner_variants
				outer_corners.append({
					"wall": wall,
					"corner_id": corner_id,
					"xf": c_frame,
					"area": c_area,
					"variant": c_variant,
				})

	# 4. 벽 칸당 최대 1개 승자 후보를 결정론적 (wall.y, wall.x) 순으로 밀도·최소 간격 필터링
	var candidate_walls: Array[Vector2i] = []
	for wall_key: Variant in best_tree_candidate_by_wall.keys():
		if wall_key is Vector2i:
			candidate_walls.append(wall_key as Vector2i)
	candidate_walls.sort_custom(_compare_grid_pos)

	var clamped_density: int = clampi(tree_density_pct, 0, 100)
	for wall: Vector2i in candidate_walls:
		if seed_for(floor_id, wall, 0, 97) % 100 >= clamped_density:
			continue

		var winner: Dictionary = best_tree_candidate_by_wall[wall] as Dictionary
		var cand_xf: Transform3D = winner["xf"] as Transform3D
		var cand_2d: Vector2 = Vector2(cand_xf.origin.x, cand_xf.origin.z)

		var spacing_ok: bool = true
		for accepted: Dictionary in trees:
			var acc_xf: Transform3D = accepted["xf"] as Transform3D
			var acc_2d: Vector2 = Vector2(acc_xf.origin.x, acc_xf.origin.z)
			if cand_2d.distance_to(acc_2d) < min_tree_spacing:
				spacing_ok = false
				break

		if not spacing_ok:
			continue

		var tree_entry: Dictionary = winner.duplicate()
		tree_entry["variant"] = seed_for(floor_id, wall, int(winner["dir"]), 131) % safe_tree_variants
		trees.append(tree_entry)

	return {
		"ground": ground,
		"edges": edges,
		"grate_walls": grate_walls,
		"trees": trees,
		"outer_corners": outer_corners,
		"edge_props": edge_props,
		"vault_ribs": vault_ribs,
		"counts": counts,
		"reserved": reserved,
		"edge_lookup": edge_lookup,
	}


static func _compare_grid_pos(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x
