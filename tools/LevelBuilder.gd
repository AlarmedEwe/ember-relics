@tool
extends SceneTree

const LAYOUT_PATH: String = "res://levels/ArenaLayout_01.json"
const MANIFEST_PATH: String = "res://build/asset_manifest.json"
const WORLD_SCENE_PATH: String = "res://scenes/world/World.tscn"

const WALL_MODULE_SCENE: PackedScene = preload("res://scenes/modules/WallModule.tscn")
const ARCH_MODULE_SCENE: PackedScene = preload("res://scenes/modules/ArchModule.tscn")
const BRIDGE_MODULE_SCENE: PackedScene = preload("res://scenes/modules/BridgeModule.tscn")
const PROP_TORCH_SCENE: PackedScene = preload("res://assets/fantasy_props/Exports/glTF/Torch_Metal.gltf")


const PLAYER_RADIUS: float = 0.35
const MIN_CLEAR_FACTOR: float = 2.5
const WALL_ASSET_PATH: String = "res://assets/medieval_village/glTF/Wall_UnevenBrick_Straight.gltf"
const ARCH_ASSET_PATH: String = "res://assets/medieval_village/glTF/Wall_Arch.gltf"
const BRIDGE_ASSET_PATH: String = "res://assets/medieval_village/glTF/Floor_WoodDark.gltf"


func _init() -> void:
	var layout: Dictionary = _load_json(LAYOUT_PATH)
	var manifest: Dictionary = _load_json(MANIFEST_PATH)
	if layout.is_empty() or manifest.is_empty():
		push_error("LevelBuilder: failed to load layout or asset manifest.")
		quit(1)
		return

	var metrics: Dictionary = _read_manifest_metrics(manifest)
	var min_clear_width: float = PLAYER_RADIUS * MIN_CLEAR_FACTOR
	var cell_size: float = float(layout.get("cell_size", 4.0))
	var wall_thickness: float = float(metrics.get("wall_thickness", 0.4065))
	var arch_opening: float = float(metrics.get("arch_opening", 2.0))
	var bridge_width: float = float(metrics.get("bridge_width", 2.0))
	var corridor_clear: float = cell_size - (2.0 * wall_thickness)
	if corridor_clear < min_clear_width or arch_opening < min_clear_width or bridge_width < min_clear_width:
		push_error("LevelBuilder: blocked build! Clear width below %.3fm (corridor=%.3f, arch=%.3f, bridge=%.3f)" % [min_clear_width, corridor_clear, arch_opening, bridge_width])
		quit(1)
		return

	var world_packed: PackedScene = load(WORLD_SCENE_PATH) as PackedScene
	if world_packed == null:
		push_error("LevelBuilder: failed to load %s" % WORLD_SCENE_PATH)
		quit(1)
		return

	var world_root: Node3D = world_packed.instantiate() as Node3D
	if world_root == null:
		push_error("LevelBuilder: World root is not Node3D.")
		quit(1)
		return

	var old_ruins: Node = world_root.get_node_or_null("RuinsBlockout")
	if old_ruins != null:
		world_root.remove_child(old_ruins)
		old_ruins.free()

	var old_floor: Node = world_root.get_node_or_null("Floor")
	if old_floor != null:
		world_root.remove_child(old_floor)
		old_floor.free()

	var old_generated: Node = world_root.get_node_or_null("GeneratedArena")
	if old_generated != null:
		world_root.remove_child(old_generated)
		old_generated.free()

	var generated: Node3D = Node3D.new()
	generated.name = "GeneratedArena"
	world_root.add_child(generated)
	generated.owner = world_root

	_build_arena_volume(generated, world_root, layout)
	_build_modules(generated, world_root, layout)
	_build_multimesh_props(generated, world_root, layout, manifest)

	var out_packed: PackedScene = PackedScene.new()
	var pack_err: Error = out_packed.pack(world_root)
	if pack_err != OK:
		push_error("LevelBuilder: failed to pack World.tscn (err=%d)" % pack_err)
		world_root.free()
		quit(1)
		return

	var save_err: Error = ResourceSaver.save(out_packed, WORLD_SCENE_PATH)
	world_root.free()
	if save_err != OK:
		push_error("LevelBuilder: failed to save World.tscn (err=%d)" % save_err)
		quit(1)
		return

	print("LevelBuilder: regenerated GeneratedArena in %s" % WORLD_SCENE_PATH)
	quit(0)


func _load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _cell_world_pos(x: int, z: int, width: int, height: int, cell_size: float, elevation: float) -> Vector3:
	var ox: float = (float(x) - float(width - 1) * 0.5) * cell_size
	var oz: float = (float(z) - float(height - 1) * 0.5) * cell_size
	return Vector3(ox, elevation, oz)


func _build_arena_volume(parent: Node3D, owner_root: Node, layout: Dictionary) -> void:
	var cell_size: float = float(layout.get("cell_size", 4.0))
	var width: int = int(layout.get("width", 9))
	var height: int = int(layout.get("height", 9))
	var cells: Array = layout.get("cells", []) as Array

	var combiner: CSGCombiner3D = CSGCombiner3D.new()
	combiner.name = "ArenaVolume"
	combiner.use_collision = true
	parent.add_child(combiner)
	combiner.owner = owner_root

	var base_floor: CSGBox3D = CSGBox3D.new()
	base_floor.name = "BaseSlab"
	base_floor.size = Vector3(float(width) * cell_size, 1.0, float(height) * cell_size)
	base_floor.position = Vector3(0.0, -0.5, 0.0)
	combiner.add_child(base_floor)
	base_floor.owner = owner_root

	for cell_var: Variant in cells:
		if not (cell_var is Dictionary):
			continue
		var cell: Dictionary = cell_var as Dictionary
		if str(cell.get("type", "")) != "pit":
			continue
		var cx: int = int(cell.get("x", 0))
		var cz: int = int(cell.get("z", 0))
		var pit_cut: CSGBox3D = CSGBox3D.new()
		pit_cut.name = "Pit_%d_%d" % [cx, cz]
		pit_cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		pit_cut.size = Vector3(cell_size, 2.0, cell_size)
		pit_cut.position = _cell_world_pos(cx, cz, width, height, cell_size, -0.5)
		combiner.add_child(pit_cut)
		pit_cut.owner = owner_root


	var altar_trans: Dictionary = layout.get("altar_elevation_transition", {}) as Dictionary
	if not altar_trans.is_empty():
		var ac: Array = altar_trans.get("altar_cell", [4, 4]) as Array
		var ax: int = int(ac[0])
		var az: int = int(ac[1])
		var step_elev: float = float(altar_trans.get("step_elevation", 0.25))
		var target_elev: float = float(altar_trans.get("target_elevation", 0.5))
		var step_box: CSGBox3D = CSGBox3D.new()
		step_box.name = "AltarStepPlinth"
		step_box.operation = CSGShape3D.OPERATION_UNION
		step_box.size = Vector3(cell_size + 1.0, step_elev, cell_size + 1.0)
		step_box.position = _cell_world_pos(ax, az, width, height, cell_size, step_elev * 0.5)
		combiner.add_child(step_box)
		step_box.owner = owner_root

		var top_box: CSGBox3D = CSGBox3D.new()
		top_box.name = "AltarTopPlinth"
		top_box.operation = CSGShape3D.OPERATION_UNION
		top_box.size = Vector3(cell_size * 0.75, target_elev - step_elev, cell_size * 0.75)
		top_box.position = _cell_world_pos(ax, az, width, height, cell_size, step_elev + (target_elev - step_elev) * 0.5)
		combiner.add_child(top_box)
		top_box.owner = owner_root


func _build_modules(parent: Node3D, owner_root: Node, layout: Dictionary) -> void:
	var cell_size: float = float(layout.get("cell_size", 4.0))
	var width: int = int(layout.get("width", 9))
	var height: int = int(layout.get("height", 9))
	var cells: Array = layout.get("cells", []) as Array

	var modules_root: Node3D = Node3D.new()
	modules_root.name = "Modules"
	parent.add_child(modules_root)
	modules_root.owner = owner_root

	for cell_var: Variant in cells:
		if not (cell_var is Dictionary):
			continue
		var cell: Dictionary = cell_var as Dictionary
		var cx: int = int(cell.get("x", 0))
		var cz: int = int(cell.get("z", 0))
		var ctype: String = str(cell.get("type", "floor"))
		var elev: float = float(cell.get("elevation", 0.0))
		var wall_mask: int = int(cell.get("wall_mask", 0))
		var arch_mask: int = int(cell.get("arch_mask", 0))
		var center: Vector3 = _cell_world_pos(cx, cz, width, height, cell_size, elev)

		if ctype == "bridge_ns":
			_spawn_chained_bridge(modules_root, owner_root, center, 0.0, cx, cz)
		elif ctype == "bridge_ew":
			_spawn_chained_bridge(modules_root, owner_root, center, PI * 0.5, cx, cz)

		if (wall_mask & 1) != 0:
			_spawn_wall_pair(modules_root, owner_root, center + Vector3(0, 0, -cell_size * 0.5), 0.0, "N_%d_%d" % [cx, cz], (arch_mask & 1) != 0)
		if (wall_mask & 4) != 0:
			_spawn_wall_pair(modules_root, owner_root, center + Vector3(0, 0, cell_size * 0.5), PI, "S_%d_%d" % [cx, cz], (arch_mask & 4) != 0)
		if (wall_mask & 2) != 0:
			_spawn_wall_pair(modules_root, owner_root, center + Vector3(cell_size * 0.5, 0, 0), -PI * 0.5, "E_%d_%d" % [cx, cz], (arch_mask & 2) != 0)
		if (wall_mask & 8) != 0:
			_spawn_wall_pair(modules_root, owner_root, center + Vector3(-cell_size * 0.5, 0, 0), PI * 0.5, "W_%d_%d" % [cx, cz], (arch_mask & 8) != 0)


func _spawn_chained_bridge(parent: Node3D, owner_root: Node, center: Vector3, yaw: float, cx: int, cz: int) -> void:
	var first: Node3D = BRIDGE_MODULE_SCENE.instantiate() as Node3D
	first.name = "Bridge_%d_%d_A" % [cx, cz]
	first.position = center
	first.rotation.y = yaw
	parent.add_child(first)
	first.owner = owner_root

	var snap_s: Marker3D = first.get_node_or_null("Snap_S") as Marker3D
	var second: Node3D = BRIDGE_MODULE_SCENE.instantiate() as Node3D
	second.name = "Bridge_%d_%d_B" % [cx, cz]
	second.rotation.y = yaw
	parent.add_child(second)
	second.owner = owner_root

	if snap_s != null:
		var snap_n: Marker3D = second.get_node_or_null("Snap_N") as Marker3D
		var n_offset: Vector3 = snap_n.position if snap_n != null else Vector3.ZERO
		second.position = first.position + (first.transform.basis * snap_s.position) - (second.transform.basis * n_offset)
	else:
		second.position = center + Vector3(0, 0, 2.0).rotated(Vector3.UP, yaw)


func _spawn_wall_pair(parent: Node3D, owner_root: Node, origin: Vector3, yaw: float, tag: String, is_arch: bool = false) -> void:
	var first_scene: PackedScene = ARCH_MODULE_SCENE if is_arch else WALL_MODULE_SCENE
	var first: Node3D = first_scene.instantiate() as Node3D
	first.name = "Wall_%s_A" % tag
	first.rotation.y = yaw
	var snap_e: Marker3D = first.get_node_or_null("Snap_E") as Marker3D
	var half_offset: Vector3 = (first.transform.basis * snap_e.position) if snap_e != null else (first.transform.basis * Vector3(1.0, 0, 0))
	first.position = origin - half_offset
	parent.add_child(first)
	first.owner = owner_root

	var second: Node3D = WALL_MODULE_SCENE.instantiate() as Node3D
	second.name = "Wall_%s_B" % tag
	second.rotation.y = yaw
	parent.add_child(second)
	second.owner = owner_root

	if snap_e != null:
		var snap_w: Marker3D = second.get_node_or_null("Snap_W") as Marker3D
		var w_offset: Vector3 = snap_w.position if snap_w != null else Vector3.ZERO
		second.position = first.position + (first.transform.basis * snap_e.position) - (second.transform.basis * w_offset)


func _build_multimesh_props(parent: Node3D, owner_root: Node, layout: Dictionary, _manifest: Dictionary) -> void:
	var prop_root: Node = PROP_TORCH_SCENE.instantiate()
	var prop_mesh: Mesh = _find_first_mesh(prop_root)
	prop_root.free()
	if prop_mesh == null:
		return

	var cell_size: float = float(layout.get("cell_size", 4.0))
	var width: int = int(layout.get("width", 9))
	var height: int = int(layout.get("height", 9))
	var cells: Array = layout.get("cells", []) as Array

	var positions: Array[Vector3] = []
	for cell_var: Variant in cells:
		if not (cell_var is Dictionary):
			continue
		var cell: Dictionary = cell_var as Dictionary
		if bool(cell.get("relic_slot", false)):
			var cx: int = int(cell.get("x", 0))
			var cz: int = int(cell.get("z", 0))
			var elev: float = float(cell.get("elevation", 0.0))
			positions.append(_cell_world_pos(cx, cz, width, height, cell_size, elev) + Vector3(0.8, 0.0, 0.8))

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = prop_mesh
	mm.instance_count = positions.size()
	for i: int in range(positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "PropsMultiMesh"
	mmi.multimesh = mm
	parent.add_child(mmi)
	mmi.owner = owner_root


func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	for child: Node in node.get_children():
		var m: Mesh = _find_first_mesh(child)
		if m != null:
			return m
	return null


func _read_manifest_metrics(manifest: Dictionary) -> Dictionary:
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
	return {
		"wall_thickness": wall_thickness,
		"arch_opening": arch_opening,
		"bridge_width": bridge_width,
	}
