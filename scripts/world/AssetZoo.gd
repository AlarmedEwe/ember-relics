@tool
extends Node3D

@export var assets_root: String = "res://assets"
@export var columns: int = 12
@export var cell_spacing: float = 4.5
@export var pack_spacing: float = 10.0
@export var build_on_ready: bool = true
@export var rebuild_now: bool = false:
	set(value):
		if value:
			rebuild_zoo()
		rebuild_now = false

const SUPPORTED_EXTENSIONS: Array[String] = ["gltf", "glb", "fbx", "obj"]

var _container: Node3D = null


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if build_on_ready:
		rebuild_zoo()


func rebuild_zoo() -> void:
	if _container != null and is_instance_valid(_container):
		_container.queue_free()
		_container = null

	var existing: Node = get_node_or_null("ZooContainer")
	if existing != null:
		existing.queue_free()

	_container = Node3D.new()
	_container.name = "ZooContainer"
	add_child(_container)

	var packs: Dictionary = _collect_assets_by_pack(assets_root)
	var pack_names: Array = packs.keys()
	pack_names.sort()

	var current_z: float = 0.0

	for pack_name_var: Variant in pack_names:
		var pack_name: String = str(pack_name_var)
		var asset_paths: Array = packs[pack_name]
		asset_paths.sort()

		var pack_node: Node3D = Node3D.new()
		pack_node.name = pack_name.capitalize().replace(" ", "")
		pack_node.position = Vector3(0.0, 0.0, current_z)
		_container.add_child(pack_node)

		var header: Label3D = Label3D.new()
		header.text = "%s (%d)" % [pack_name.to_upper(), asset_paths.size()]
		header.font_size = 96
		header.pixel_size = 0.02
		header.position = Vector3(0.0, 2.5, -2.5)
		header.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		header.modulate = Color(1.0, 0.85, 0.4)
		pack_node.add_child(header)

		var row_count: int = int(ceil(float(asset_paths.size()) / float(maxi(columns, 1))))

		for i: int in range(asset_paths.size()):
			var asset_path: String = str(asset_paths[i])
			var col: int = i % maxi(columns, 1)
			var row: int = i / maxi(columns, 1)

			var cell_pos: Vector3 = Vector3(float(col) * cell_spacing, 0.0, float(row) * cell_spacing)
			_spawn_asset_cell(pack_node, asset_path, cell_pos)

		current_z += float(row_count) * cell_spacing + pack_spacing


func _spawn_asset_cell(parent: Node3D, asset_path: String, cell_pos: Vector3) -> void:
	var cell: Node3D = Node3D.new()
	var file_name: String = asset_path.get_file().get_basename()
	cell.name = file_name
	cell.position = cell_pos
	parent.add_child(cell)

	var packed: Resource = load(asset_path)
	if packed is PackedScene:
		var instance: Node = (packed as PackedScene).instantiate()
		cell.add_child(instance)
	elif packed is Mesh:
		var mesh_instance: MeshInstance3D = MeshInstance3D.new()
		mesh_instance.mesh = packed as Mesh
		cell.add_child(mesh_instance)

	var label: Label3D = Label3D.new()
	label.text = file_name
	label.font_size = 32
	label.pixel_size = 0.01
	label.position = Vector3(0.0, 0.15, cell_spacing * 0.38)
	label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	label.modulate = Color(0.9, 0.9, 0.9)
	cell.add_child(label)


func _collect_assets_by_pack(root_path: String) -> Dictionary:
	var packs: Dictionary = {}
	var dir: DirAccess = DirAccess.open(root_path)
	if dir == null:
		push_warning("AssetZoo: Could not open directory: " + root_path)
		return packs

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full_path: String = root_path.path_join(entry)
			if dir.current_is_dir():
				var found: Array[String] = []
				_scan_recursive(full_path, found)
				if not found.is_empty():
					packs[entry] = found
			else:
				var ext: String = entry.get_extension().to_lower()
				if ext in SUPPORTED_EXTENSIONS:
					if not packs.has("root"):
						packs["root"] = []
					(packs["root"] as Array).append(full_path)
		entry = dir.get_next()
	dir.list_dir_end()

	return packs


func _scan_recursive(dir_path: String, results: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full_path: String = dir_path.path_join(entry)
			if dir.current_is_dir():
				_scan_recursive(full_path, results)
			else:
				var ext: String = entry.get_extension().to_lower()
				if ext in SUPPORTED_EXTENSIONS:
					results.append(full_path)
		entry = dir.get_next()
	dir.list_dir_end()
