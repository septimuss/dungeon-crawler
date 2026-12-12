extends SceneTree

## SPEC-23 숲 바이옴(Floor 3) 구역 크기(4x4 / 5x5 / 20x20) 프로파일링 및 5회 왕복 누수 계측 러너.
## 실행: godot --headless --path . --script res://tools/profile_forest_regions.gd

const REGION_SIZES: Array[int] = [4, 5, 20]
const ROUNDTRIP_COUNT: int = 5
const LAYER_GROUPS: Array[String] = [
	"ModularWalls",
	"ModularCorners",
	"ModularTrees",
	"ModularEdgeProps",
	"ModularBankFoliage",
	"ModularCanopy",
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== SPEC-23 Forest Region Size Profiler (Floor 3, Forward+ Modular Pipeline) ===")

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	# 에셋 캐시 워밍업(디스크 I/O 제외 순수 배치·빌드 시간 계측)
	builder.build_floor(MapData.FOREST_FLOOR)
	await process_frame

	print("")
	print("| Region | build_ms | Outdoor MMI Batches | Layer Batches (W/C/T/P/BF) | Total Instances | Est. Triangles |")
	print("| :--- | ---: | ---: | :--- | ---: | ---: |")

	var baseline_instances: int = -1
	var instance_mismatch: bool = false

	for region_size: int in REGION_SIZES:
		var cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
		cfg.edge_region_size = region_size
		builder.set_biome_modular_override("forest", cfg)

		var t0: int = Time.get_ticks_usec()
		builder.build_floor(MapData.FOREST_FLOOR)
		var build_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0

		var stats: Dictionary = _collect_stats(builder)
		var total_inst: int = int(stats["total_instances"])
		if baseline_instances < 0:
			baseline_instances = total_inst
		elif total_inst != baseline_instances:
			instance_mismatch = true

		var layer_b: Dictionary = stats["layer_batches"] as Dictionary
		var breakdown: String = "%d / %d / %d / %d / %d" % [
			int(layer_b.get("ModularWalls", 0)),
			int(layer_b.get("ModularCorners", 0)),
			int(layer_b.get("ModularTrees", 0)),
			int(layer_b.get("ModularEdgeProps", 0)),
			int(layer_b.get("ModularBankFoliage", 0)),
		]
		var label: String = "%dx%d" % [region_size, region_size]
		print(
			"| %s | %.2f | %d | %s | %d | %d |"
			% [
				label,
				build_ms,
				int(stats["outdoor_batches"]),
				breakdown,
				total_inst,
				int(stats["est_triangles"]),
			]
		)

	# 5x5 기준 5회 연속 왕복(Floor 3 -> 1 -> 3) 노드·ObjectDB 고아 누수 검증
	print("")
	print("--- 5x Round-Trip Leak Verification (region_size=5, Floor 3 <-> Floor 1) ---")
	builder.clear_biome_modular_overrides()
	builder.build_floor(MapData.FOREST_FLOOR)
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var children_before: int = builder.get_child_count()
	var outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)

	for _i: int in range(ROUNDTRIP_COUNT):
		builder.build_floor(MapData.START_FLOOR)
		builder.build_floor(MapData.FOREST_FLOOR)

	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var children_after: int = builder.get_child_count()
	var outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	var orphan_delta: int = orphan_after - orphan_before

	print(
		"After %dx round-trips: builder_children=%d (expected %d), outdoor_nodes=%d (expected %d), orphan_delta=%d"
		% [ROUNDTRIP_COUNT, children_after, children_before, outdoor_after, outdoor_before, orphan_delta]
	)

	builder.queue_free()
	await process_frame

	var failed: bool = (
		instance_mismatch
		or orphan_delta != 0
		or children_after != children_before
		or outdoor_after != outdoor_before
	)
	if failed:
		printerr("FAIL: Region profiler detected instance mismatch or node/ObjectDB leak.")
		quit(1)
	else:
		print("OK: Region profiling and 5x round-trip leak verification passed (0 leaks).")
		quit(0)


func _collect_stats(builder: DungeonBuilder) -> Dictionary:
	var outdoor_batches: int = 0
	var total_instances: int = 0
	var est_triangles: int = 0
	var layer_batches: Dictionary = {}

	if builder.outdoor_props_root != null:
		for group_name: String in LAYER_GROUPS:
			var group_node: Node = builder.outdoor_props_root.get_node_or_null(group_name)
			var g_batches: int = 0
			if group_node != null:
				for child: Node in group_node.get_children():
					if child is MultiMeshInstance3D:
						var mm: MultiMesh = (child as MultiMeshInstance3D).multimesh
						if mm == null:
							continue
						g_batches += 1
						outdoor_batches += 1
						total_instances += mm.instance_count
						if mm.mesh != null:
							est_triangles += mm.instance_count * (mm.mesh.get_faces().size() / 3)
			layer_batches[group_name] = g_batches

	if builder.foliage_multimesh_instance != null and builder.foliage_multimesh_instance.multimesh != null:
		var fmm: MultiMesh = builder.foliage_multimesh_instance.multimesh
		total_instances += fmm.instance_count
		if fmm.mesh != null:
			est_triangles += fmm.instance_count * (fmm.mesh.get_faces().size() / 3)

	return {
		"outdoor_batches": outdoor_batches,
		"total_instances": total_instances,
		"est_triangles": est_triangles,
		"layer_batches": layer_batches,
	}


func _count_subtree_nodes(node: Node) -> int:
	if node == null:
		return 0
	var total: int = 1
	for child: Node in node.get_children():
		total += _count_subtree_nodes(child)
	return total
