@tool
extends SceneTree

const MANIFEST_PATH: String = "res://build/asset_manifest.json"
const ZOO_SCENE_PATH: String = "res://scenes/world/AssetZoo.tscn"
const REPORT_PATH: String = "res://build/asset_zoo_report.json"

const EXTRA_SCENES: Array[String] = [
	"res://scenes/world/PitHazard.tscn",
]


func _init() -> void:
	var manifest: Dictionary = _load_json(MANIFEST_PATH)
	if manifest.is_empty():
		push_error("build_asset_zoo: failed to load %s" % MANIFEST_PATH)
		quit(1)
		return

	var assets: Array = manifest.get("assets", []) as Array
	var grouped: Dictionary = {
		"modular_ruins": [],
		"fantasy_props": [],
		"medieval_village": [],
		"scenes": [],
	}

	var missing_assets: Array[String] = []
	var pivots_outside_y0: Array[Dictionary] = []
	var errors_warnings: Array[String] = []

	for item_var: Variant in assets:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var as Dictionary
		var path: String = str(item.get("path", ""))
		if path.is_empty():
			continue

		var pivot_arr: Array = item.get("pivot_offset", [0.0, 0.0, 0.0]) as Array
		var py: float = float(pivot_arr[1]) if pivot_arr.size() >= 2 else 0.0
		if absf(py) > 0.001:
			pivots_outside_y0.append({
				"path": path,
				"pivot_offset_y": py,
			})

		if path.find("modular_ruins") != -1:
			(grouped["modular_ruins"] as Array).append(item)
		elif path.find("fantasy_props") != -1:
			(grouped["fantasy_props"] as Array).append(item)
		elif path.find("medieval_village") != -1:
			(grouped["medieval_village"] as Array).append(item)

	for scene_path: String in EXTRA_SCENES:
		(grouped["scenes"] as Array).append({
			"path": scene_path,
			"size_xyz": [4.0, 2.0, 4.0],
			"pivot_offset": [0.0, 0.0, 0.0],
		})

	if (grouped["modular_ruins"] as Array).is_empty():
		errors_warnings.append("Warning: modular_ruins has 0 glTF/GLB entries in asset_manifest.json.")

	var zoo_root: Node3D = Node3D.new()
	zoo_root.name = "AssetZoo"

	var env_node: WorldEnvironment = WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.13, 0.16, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.6, 1.0)
	env.ambient_light_energy = 0.8
	env_node.environment = env
	zoo_root.add_child(env_node)
	env_node.owner = zoo_root

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "DirectionalLight3D"
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	sun.light_energy = 1.2
	zoo_root.add_child(sun)
	sun.owner = zoo_root

	var category_order: Array[String] = ["modular_ruins", "fantasy_props", "medieval_village", "scenes"]
	var z_cursor: float = 0.0
	var max_x_extent: float = 10.0

	for cat_name: String in category_order:
		var items: Array = grouped[cat_name] as Array
		var cat_node: Node3D = Node3D.new()
		cat_node.name = cat_name.capitalize().replace(" ", "")
		zoo_root.add_child(cat_node)
		cat_node.owner = zoo_root

		if items.is_empty():
			continue

		var max_axis: float = 1.0
		for item_var: Variant in items:
			var item: Dictionary = item_var as Dictionary
			var sz: Array = item.get("size_xyz", [1.0, 1.0, 1.0]) as Array
			if sz.size() >= 3:
				max_axis = maxf(max_axis, maxf(float(sz[0]), maxf(float(sz[1]), float(sz[2]))))

		var spacing: float = 2.0 * max_axis + 1.5
		var cols: int = maxi(1, int(ceil(sqrt(float(items.size())))))
		var rows: int = int(ceil(float(items.size()) / float(cols)))

		for i: int in range(items.size()):
			var item: Dictionary = items[i] as Dictionary
			var path: String = str(item.get("path", ""))
			var sz: Array = item.get("size_xyz", [1.0, 1.0, 1.0]) as Array
			var pivot_arr: Array = item.get("pivot_offset", [0.0, 0.0, 0.0]) as Array
			var py: float = float(pivot_arr[1]) if pivot_arr.size() >= 2 else 0.0

			var col: int = i % cols
			var row: int = i / cols
			var pos: Vector3 = Vector3(float(col) * spacing, py, z_cursor + float(row) * spacing)
			max_x_extent = maxf(max_x_extent, float(col) * spacing)

			var packed: PackedScene = load(path) as PackedScene
			if packed == null:
				missing_assets.append(path)
				if errors_warnings.size() < 3:
					errors_warnings.append("Error: failed to load %s" % path)
				continue

			var inst: Node = packed.instantiate()
			if inst is Node3D:
				var inst3d: Node3D = inst as Node3D
				inst3d.name = path.get_file().get_basename()
				inst3d.position = pos
				cat_node.add_child(inst3d)
				inst3d.owner = zoo_root

				var lbl: Label3D = Label3D.new()
				lbl.name = "Label3D"
				lbl.text = "%s\nscale: %.2f\n%.2fx%.2fx%.2f" % [
					inst3d.name,
					inst3d.scale.x,
					float(sz[0]),
					float(sz[1]),
					float(sz[2]),
				]
				lbl.pixel_size = 0.015
				lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				lbl.position = Vector3(0.0, float(sz[1]) + 0.6, 0.0)
				inst3d.add_child(lbl)
				lbl.owner = zoo_root
			else:
				inst.free()
				if errors_warnings.size() < 3:
					errors_warnings.append("Warning: %s root is not Node3D" % path)

		z_cursor += float(rows) * spacing + 4.0

	var center: Vector3 = Vector3(max_x_extent * 0.5, 0.0, z_cursor * 0.5)
	var span: float = maxf(max_x_extent, z_cursor)
	var cam: Camera3D = Camera3D.new()
	cam.name = "ZooCamera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = span * 0.9
	cam.rotation_degrees = Vector3(-45.0, 45.0, 0.0)
	var forward: Vector3 = -cam.transform.basis.z
	cam.position = center - forward * (span * 0.8 + 20.0)
	cam.current = true
	zoo_root.add_child(cam)
	cam.owner = zoo_root

	var out_packed: PackedScene = PackedScene.new()
	var pack_err: Error = out_packed.pack(zoo_root)
	if pack_err != OK:
		push_error("build_asset_zoo: pack failed (err=%d)" % pack_err)
		zoo_root.free()
		quit(1)
		return

	var save_err: Error = ResourceSaver.save(out_packed, ZOO_SCENE_PATH)
	zoo_root.free()
	if save_err != OK:
		push_error("build_asset_zoo: save failed (err=%d)" % save_err)
		quit(1)
		return

	var report: Dictionary = {
		"total_assets": assets.size() + EXTRA_SCENES.size(),
		"categories": {
			"modular_ruins": (grouped["modular_ruins"] as Array).size(),
			"fantasy_props": (grouped["fantasy_props"] as Array).size(),
			"medieval_village": (grouped["medieval_village"] as Array).size(),
			"scenes": (grouped["scenes"] as Array).size(),
		},
		"missing_assets": missing_assets,
		"pivots_outside_y0": pivots_outside_y0,
		"top_errors_warnings": errors_warnings.slice(0, 3),
	}
	_save_json(REPORT_PATH, report)
	print("build_asset_zoo: generated %s and %s" % [ZOO_SCENE_PATH, REPORT_PATH])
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


func _save_json(path: String, data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
