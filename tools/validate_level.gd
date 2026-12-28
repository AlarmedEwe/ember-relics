@tool
extends SceneTree

const WORLD_SCENE_PATH: String = "res://scenes/world/World.tscn"
const LAYOUT_PATH: String = "res://levels/ArenaLayout_01.json"
const MANIFEST_PATH: String = "res://build/asset_manifest.json"
const REPORT_PATH: String = "res://build/validation_report.json"
const PLAYER_RADIUS: float = 0.35
const MIN_CLEAR_FACTOR: float = 2.5
const MAX_OVERLAP_M: float = 0.02
const WALL_ASSET_PATH: String = "res://assets/medieval_village/glTF/Wall_UnevenBrick_Straight.gltf"
const ARCH_ASSET_PATH: String = "res://assets/medieval_village/glTF/Wall_Arch.gltf"
const BRIDGE_ASSET_PATH: String = "res://assets/medieval_village/glTF/Floor_WoodDark.gltf"


func _init() -> void:
	var world_packed: PackedScene = load(WORLD_SCENE_PATH) as PackedScene
	if world_packed == null:
		push_error("validate_level: failed to load %s" % WORLD_SCENE_PATH)
		quit(1)
		return

	var world_root: Node3D = world_packed.instantiate() as Node3D
	if world_root == null:
		push_error("validate_level: World root is not Node3D")
		quit(1)
		return

	var layout: Dictionary = _load_json(LAYOUT_PATH)
	var manifest: Dictionary = _load_json(MANIFEST_PATH)
	var orphan_or_error_nodes: Array[String] = []
	var collisions_without_mesh: Array[String] = []
	var meshes_without_collision: Array[String] = []
	var aabb_overlaps: Array[Dictionary] = []

	if world_root.get_node_or_null("RuinsBlockout") != null:
		orphan_or_error_nodes.append("RuinsBlockout")

	_check_nodes(world_root, world_root, orphan_or_error_nodes, collisions_without_mesh, meshes_without_collision)
	_check_module_overlaps(world_root, aabb_overlaps)
	var clearance: Dictionary = _check_clearance(layout, manifest)
	var connectivity: Dictionary = _check_connectivity(layout)
	var corner_fit: Dictionary = _check_perimeter_corners(world_root, layout, manifest)
	var isolated_walls: Dictionary = _check_isolated_walls(layout)

	world_root.free()

	var passed: bool = (
		orphan_or_error_nodes.is_empty()
		and aabb_overlaps.is_empty()
		and bool(clearance.get("passed", false))
		and bool(connectivity.get("all_reachable", false))
		and bool(corner_fit.get("passed", false))
		and bool(isolated_walls.get("passed", false))
	)

	var report: Dictionary = {
		"world_scene": WORLD_SCENE_PATH,
		"layout": LAYOUT_PATH,
		"orphan_or_error_nodes": orphan_or_error_nodes,
		"collisions_without_mesh": collisions_without_mesh,
		"meshes_without_collision": meshes_without_collision,
		"aabb_overlaps": aabb_overlaps,
		"clearance": clearance,
		"connectivity": connectivity,
		"corner_fit": corner_fit,
		"isolated_walls": isolated_walls,
		"passed": passed,
	}

	_ensure_dir(REPORT_PATH.get_base_dir())
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("validate_level: failed to write %s" % REPORT_PATH)
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t"))
	file.close()

	print("validate_level: wrote %s (passed=%s)" % [REPORT_PATH, str(report["passed"])])
	quit(0 if passed else 1)


func _load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed as Dictionary if parsed is Dictionary else {}


func _check_nodes(
	node: Node,
	root: Node,
	orphans: Array[String],
	col_no_mesh: Array[String],
	mesh_no_col: Array[String]
) -> void:
	var rel_path: String = str(root.get_path_to(node))
	if node.name.begins_with("Arch_NW") or (node.get_script() == null and node.name == ""):
		orphans.append(rel_path)

	if node is StaticBody3D:
		var parent_node: Node = node.get_parent()
		if parent_node != null and parent_node.name != "GeneratedArena" and not _has_mesh_descendant(parent_node):
			col_no_mesh.append(rel_path)

	if node is MeshInstance3D:
		var parent_node: Node = node.get_parent()
		if parent_node != null and not parent_node.name.begins_with("Mesh") and not _has_collision_descendant(parent_node):
			if node.name != "PropsMultiMesh":
				mesh_no_col.append(rel_path)

	for child: Node in node.get_children():
		_check_nodes(child, root, orphans, col_no_mesh, mesh_no_col)


func _has_mesh_descendant(node: Node) -> bool:
	if node is MeshInstance3D:
		return true
	for child: Node in node.get_children():
		if _has_mesh_descendant(child):
			return true
	return false


func _has_collision_descendant(node: Node) -> bool:
	if node is CollisionShape3D or node is CSGShape3D:
		return true
	for child: Node in node.get_children():
		if _has_collision_descendant(child):
			return true
	return false


func _check_module_overlaps(world_root: Node3D, out_overlaps: Array[Dictionary]) -> void:
	var modules_node: Node = world_root.get_node_or_null("GeneratedArena/Modules")
	if modules_node == null:
		return

	var bounds_list: Array[Dictionary] = []
	for child: Node in modules_node.get_children():
		if child is Node3D:
			var aabb: AABB = _get_node_aabb(child as Node3D)
			if aabb.size != Vector3.ZERO:
				bounds_list.append({"name": child.name, "aabb": aabb})

	for i: int in range(bounds_list.size()):
		for j: int in range(i + 1, bounds_list.size()):
			var a: AABB = bounds_list[i]["aabb"] as AABB
			var b: AABB = bounds_list[j]["aabb"] as AABB
			if a.intersects(b):
				var inter: AABB = a.intersection(b)
				var min_axis: float = minf(inter.size.x, minf(inter.size.y, inter.size.z))
				var max_axis: float = maxf(inter.size.x, maxf(inter.size.y, inter.size.z))
				if min_axis > MAX_OVERLAP_M:
					var vol: float = inter.size.x * inter.size.y * inter.size.z
					out_overlaps.append({
						"a": bounds_list[i]["name"],
						"b": bounds_list[j]["name"],
						"max_overlap_m": snappedf(max_axis, 0.001),
						"min_overlap_m": snappedf(min_axis, 0.001),
						"overlap_volume": snappedf(vol, 0.001),
					})


func _get_node_aabb(node: Node3D) -> AABB:
	var state: Dictionary = {"has": false, "aabb": AABB()}
	_accum_aabb(node, Transform3D(Basis.IDENTITY, node.position), state)
	return state["aabb"] as AABB if bool(state["has"]) else AABB()


func _accum_aabb(node: Node, xform: Transform3D, state: Dictionary) -> void:
	var cur: Transform3D = xform * (node as Node3D).transform if node is Node3D else xform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var wa: AABB = cur * (node as MeshInstance3D).mesh.get_aabb()
		if not bool(state["has"]):
			state["aabb"] = wa
			state["has"] = true
		else:
			state["aabb"] = (state["aabb"] as AABB).merge(wa)
	for child: Node in node.get_children():
		_accum_aabb(child, cur, state)


func _check_connectivity(layout: Dictionary) -> Dictionary:
	var cells: Array = layout.get("cells", []) as Array
	var walkable: Dictionary = {}
	var spawn_key: String = ""
	var altar_key: String = ""
	var relic_keys: Array[String] = []

	for c_var: Variant in cells:
		if not (c_var is Dictionary):
			continue
		var c: Dictionary = c_var as Dictionary
		var cx: int = int(c.get("x", 0))
		var cz: int = int(c.get("z", 0))
		var key: String = "%d,%d" % [cx, cz]
		var ctype: String = str(c.get("type", "floor"))
		if ctype != "pit":
			walkable[key] = Vector2i(cx, cz)
		if ctype == "spawn":
			spawn_key = key
		elif ctype == "altar":
			altar_key = key
		if bool(c.get("relic_slot", false)):
			relic_keys.append(key)

	var visited: Dictionary = {}
	if spawn_key != "" and walkable.has(spawn_key):
		var queue: Array[String] = [spawn_key]
		visited[spawn_key] = true
		while not queue.is_empty():
			var cur_key: String = queue.pop_front()
			var p: Vector2i = walkable[cur_key] as Vector2i
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n_key: String = "%d,%d" % [p.x + dir.x, p.y + dir.y]
				if walkable.has(n_key) and not visited.has(n_key):
					visited[n_key] = true
					queue.append(n_key)

	var unreachable_relics: Array[String] = []
	for rk: String in relic_keys:
		if not visited.has(rk):
			unreachable_relics.append(rk)

	var altar_ok: bool = altar_key != "" and visited.has(altar_key)
	return {
		"spawn": spawn_key,
		"altar": altar_key,
		"altar_reachable": altar_ok,
		"relic_slots_total": relic_keys.size(),
		"unreachable_relic_slots": unreachable_relics,
		"all_reachable": altar_ok and unreachable_relics.is_empty(),
	}


func _check_clearance(layout: Dictionary, manifest: Dictionary) -> Dictionary:
	var min_required: float = PLAYER_RADIUS * MIN_CLEAR_FACTOR
	var cell_size: float = float(layout.get("cell_size", 4.0))
	var wall_thickness: float = 0.4065
	var arch_opening: float = 2.0
	var bridge_width: float = 2.0
	var assets: Array = manifest.get("assets", []) as Array
	for item_var: Variant in assets:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var as Dictionary
		var p: String = str(item.get("path", ""))
		var sz: Array = item.get("size_xyz", []) as Array
		if sz.size() < 3:
			continue
		if p == WALL_ASSET_PATH:
			wall_thickness = float(sz[2])
		elif p == ARCH_ASSET_PATH:
			arch_opening = float(sz[0])
		elif p == BRIDGE_ASSET_PATH:
			bridge_width = float(sz[0])
	var corridor_clear: float = cell_size - (2.0 * wall_thickness)
	return {
		"player_radius": PLAYER_RADIUS,
		"min_required_width": min_required,
		"wall_thickness": wall_thickness,
		"corridor_clear_width": snappedf(corridor_clear, 0.001),
		"arch_opening_width": arch_opening,
		"bridge_width": bridge_width,
		"passed": corridor_clear >= min_required and arch_opening >= min_required and bridge_width >= min_required,
	}


func _check_perimeter_corners(world_root: Node3D, layout: Dictionary, manifest: Dictionary) -> Dictionary:
	var cell_size: float = float(layout.get("cell_size", 4.0))
	var width: int = int(layout.get("width", 9))
	var height: int = int(layout.get("height", 9))
	var half_w: float = float(width) * cell_size * 0.5
	var half_h: float = float(height) * cell_size * 0.5
	var wall_thickness: float = 0.4065
	for item_var: Variant in (manifest.get("assets", []) as Array):
		if item_var is Dictionary and str((item_var as Dictionary).get("path", "")) == WALL_ASSET_PATH:
			var sz: Array = (item_var as Dictionary).get("size_xyz", []) as Array
			if sz.size() >= 3:
				wall_thickness = float(sz[2])
				break

	var tolerance: float = 0.05
	var overhangs: Array[Dictionary] = []
	var modules_root: Node = world_root.get_node_or_null("GeneratedArena/Modules")
	if modules_root != null:
		for child: Node in modules_root.get_children():
			if not (child is Node3D) or not child.name.begins_with("Wall_"):
				continue
			var n3d: Node3D = child as Node3D
			var p: Vector3 = n3d.position
			var half_ext: Vector3 = (n3d.transform.basis * Vector3(1.0, 0.0, wall_thickness * 0.5)).abs()
			if absf(p.x) + half_ext.x > half_w + wall_thickness * 0.5 + tolerance or absf(p.z) + half_ext.z > half_h + wall_thickness * 0.5 + tolerance:
				overhangs.append({"node": child.name, "pos_xz": [snappedf(p.x, 0.01), snappedf(p.z, 0.01)]})
	return {"passed": overhangs.is_empty(), "overhangs": overhangs}


func _check_isolated_walls(layout: Dictionary) -> Dictionary:
	var width: int = int(layout.get("width", 9))
	var height: int = int(layout.get("height", 9))
	var grid: Dictionary = {}
	for cell_var: Variant in (layout.get("cells", []) as Array):
		if cell_var is Dictionary:
			var c: Dictionary = cell_var as Dictionary
			grid[Vector2i(int(c.get("x", 0)), int(c.get("z", 0)))] = c

	var isolated: Array[Dictionary] = []
	for pos_var: Variant in grid.keys():
		var pos: Vector2i = pos_var as Vector2i
		var wm: int = int((grid[pos] as Dictionary).get("wall_mask", 0))
		# Check internal E/W/N/S edges (exclude outer perimeter)
		if (wm & 2) != 0 and pos.x < width - 1:
			var has_n: bool = pos.y == 0 or (grid.has(pos + Vector2i(0, -1)) and (int((grid[pos + Vector2i(0, -1)] as Dictionary).get("wall_mask", 0)) & 2) != 0)
			var has_s: bool = pos.y == height - 1 or (grid.has(pos + Vector2i(0, 1)) and (int((grid[pos + Vector2i(0, 1)] as Dictionary).get("wall_mask", 0)) & 2) != 0)
			if not has_n and not has_s:
				isolated.append({"cell": [pos.x, pos.y], "edge": "E"})
		if (wm & 8) != 0 and pos.x > 0:
			var has_n2: bool = pos.y == 0 or (grid.has(pos + Vector2i(0, -1)) and (int((grid[pos + Vector2i(0, -1)] as Dictionary).get("wall_mask", 0)) & 8) != 0)
			var has_s2: bool = pos.y == height - 1 or (grid.has(pos + Vector2i(0, 1)) and (int((grid[pos + Vector2i(0, 1)] as Dictionary).get("wall_mask", 0)) & 8) != 0)
			if not has_n2 and not has_s2:
				isolated.append({"cell": [pos.x, pos.y], "edge": "W"})
		if (wm & 1) != 0 and pos.y > 0:
			var has_w: bool = pos.x == 0 or (grid.has(pos + Vector2i(-1, 0)) and (int((grid[pos + Vector2i(-1, 0)] as Dictionary).get("wall_mask", 0)) & 1) != 0)
			var has_e: bool = pos.x == width - 1 or (grid.has(pos + Vector2i(1, 0)) and (int((grid[pos + Vector2i(1, 0)] as Dictionary).get("wall_mask", 0)) & 1) != 0)
			if not has_w and not has_e:
				isolated.append({"cell": [pos.x, pos.y], "edge": "N"})
		if (wm & 4) != 0 and pos.y < height - 1:
			var has_w2: bool = pos.x == 0 or (grid.has(pos + Vector2i(-1, 0)) and (int((grid[pos + Vector2i(-1, 0)] as Dictionary).get("wall_mask", 0)) & 4) != 0)
			var has_e2: bool = pos.x == width - 1 or (grid.has(pos + Vector2i(1, 0)) and (int((grid[pos + Vector2i(1, 0)] as Dictionary).get("wall_mask", 0)) & 4) != 0)
			if not has_w2 and not has_e2:
				isolated.append({"cell": [pos.x, pos.y], "edge": "S"})
	return {"passed": isolated.is_empty(), "isolated_segments": isolated}


func _ensure_dir(res_dir: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(res_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)
