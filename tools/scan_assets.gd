@tool
extends SceneTree

const SCAN_DIRS: Array[String] = [
	"res://assets/modular_ruins",
	"res://assets/fantasy_props",
	"res://assets/medieval_village",
]
const OUTPUT_PATH: String = "res://build/asset_manifest.json"


func _init() -> void:
	var asset_paths: Array[String] = []
	for dir_path: String in SCAN_DIRS:
		_collect_assets(dir_path, asset_paths)
	asset_paths.sort()

	var entries: Array[Dictionary] = []
	for asset_path: String in asset_paths:
		var entry: Dictionary = _inspect_asset(asset_path)
		if not entry.is_empty():
			entries.append(entry)

	_ensure_output_dir()
	var manifest: Dictionary = {
		"version": 1,
		"asset_count": entries.size(),
		"assets": entries,
	}

	var file: FileAccess = FileAccess.open(OUTPUT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open output file: %s" % OUTPUT_PATH)
		quit(1)
		return

	file.store_string(JSON.stringify(manifest, "\t"))
	file.close()
	print("Generated %s with %d assets." % [OUTPUT_PATH, entries.size()])
	quit(0)


func _collect_assets(dir_path: String, out_paths: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		push_warning("Directory not found: %s" % dir_path)
		return

	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not file_name.begins_with("."):
			var full_path: String = dir_path.path_join(file_name)
			if dir.current_is_dir():
				_collect_assets(full_path, out_paths)
			else:
				var ext: String = file_name.get_extension().to_lower()
				if ext == "glb" or ext == "gltf":
					out_paths.append(full_path)
		file_name = dir.get_next()
	dir.list_dir_end()


func _inspect_asset(asset_path: String) -> Dictionary:
	var packed: PackedScene = load(asset_path) as PackedScene
	if packed == null:
		push_warning("Could not load PackedScene: %s" % asset_path)
		return {}

	var instance: Node = packed.instantiate()
	if instance == null:
		return {}

	var bounds_state: Dictionary = {"has_bounds": false, "aabb": AABB()}
	_accumulate_aabb(instance, Transform3D.IDENTITY, bounds_state)
	instance.free()

	if not bool(bounds_state["has_bounds"]):
		return {}

	var aabb: AABB = bounds_state["aabb"] as AABB
	var size: Vector3 = aabb.size
	var center: Vector3 = aabb.get_center()
	var pivot_offset: Vector3 = Vector3(-center.x, -aabb.position.y, -center.z)

	var snap_x: float = _snap_step(size.x)
	var snap_y: float = _snap_step(size.y)
	var snap_z: float = _snap_step(size.z)

	return {
		"path": asset_path,
		"size_xyz": [_round4(size.x), _round4(size.y), _round4(size.z)],
		"pivot_offset": [_round4(pivot_offset.x), _round4(pivot_offset.y), _round4(pivot_offset.z)],
		"default_yaw_facing": 0.0,
		"snap_modules": {
			"x": snap_x,
			"y": snap_y,
			"z": snap_z,
		},
	}


func _accumulate_aabb(node: Node, parent_xform: Transform3D, state: Dictionary) -> void:
	var current_xform: Transform3D = parent_xform
	if node is Node3D:
		current_xform = parent_xform * (node as Node3D).transform

	if node is MeshInstance3D:
		var mesh_inst: MeshInstance3D = node as MeshInstance3D
		if mesh_inst.mesh != null:
			var local_aabb: AABB = mesh_inst.mesh.get_aabb()
			var world_aabb: AABB = current_xform * local_aabb
			if not bool(state["has_bounds"]):
				state["aabb"] = world_aabb
				state["has_bounds"] = true
			else:
				state["aabb"] = (state["aabb"] as AABB).merge(world_aabb)

	for child: Node in node.get_children():
		_accumulate_aabb(child, current_xform, state)


func _snap_step(value: float) -> float:
	if value <= 0.0:
		return 0.0
	return _round4(maxf(0.5, snappedf(value, 0.5)))


func _round4(value: float) -> float:
	return snappedf(value, 0.0001)


func _ensure_output_dir() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(OUTPUT_PATH.get_base_dir())
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)
