@tool
extends SceneTree

const WORLD_SCENE_PATH: String = "res://scenes/world/World.tscn"
const PREVIEW_DIR: String = "res://build/preview"


func _init() -> void:
	_ensure_dir(PREVIEW_DIR)
	call_deferred("_run_renders")


func _run_renders() -> void:
	var world_packed: PackedScene = load(WORLD_SCENE_PATH) as PackedScene
	if world_packed == null:
		push_error("render_preview: failed to load %s" % WORLD_SCENE_PATH)
		quit(1)
		return

	var world_root: Node3D = world_packed.instantiate() as Node3D
	if world_root == null:
		quit(1)
		return

	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	vp.add_child(world_root)

	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 42.0
	cam.near = 0.1
	cam.far = 200.0
	cam.current = true
	vp.add_child(cam)

	var views: Dictionary = {
		"top_down.png": [Vector3(0, 45, 0), Vector3.ZERO, Vector3(0, 0, -1)],
		"iso_ne.png": [Vector3(30, 30, -30), Vector3.ZERO, Vector3.UP],
		"iso_nw.png": [Vector3(-30, 30, -30), Vector3.ZERO, Vector3.UP],
		"iso_se.png": [Vector3(30, 30, 30), Vector3.ZERO, Vector3.UP],
		"iso_sw.png": [Vector3(-30, 30, 30), Vector3.ZERO, Vector3.UP],
	}

	for file_name: String in views.keys():
		var cfg: Array = views[file_name] as Array
		cam.look_at_from_position(cfg[0] as Vector3, cfg[1] as Vector3, cfg[2] as Vector3)
		await process_frame
		await process_frame
		_save_viewport(vp, PREVIEW_DIR.path_join(file_name))

	debug_collisions_hint = true
	cam.look_at_from_position(Vector3(0, 45, 0), Vector3.ZERO, Vector3(0, 0, -1))
	await process_frame
	await process_frame
	_save_viewport(vp, PREVIEW_DIR.path_join("collision_debug.png"))

	vp.queue_free()
	print("render_preview: finished saving previews to %s" % PREVIEW_DIR)
	quit(0)


func _save_viewport(vp: SubViewport, out_path: String) -> void:
	var tex: ViewportTexture = vp.get_texture()
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return
	img.save_png(ProjectSettings.globalize_path(out_path))


func _ensure_dir(res_dir: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(res_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)
