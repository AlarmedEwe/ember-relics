@tool
extends SceneTree

const ZOO_SCENE_PATH: String = "res://scenes/world/AssetZoo.tscn"
const OUT_DIR: String = "res://build/preview"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var packed: PackedScene = load(ZOO_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("render_zoo: failed to load %s" % ZOO_SCENE_PATH)
		quit(1)
		return

	var root_node: Node3D = packed.instantiate() as Node3D
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	get_root().add_child(vp)
	vp.add_child(root_node)

	await process_frame
	await process_frame

	var tex: ViewportTexture = vp.get_texture()
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			img.save_png("%s/zoo_iso.png" % OUT_DIR)
			print("render_zoo: saved %s/zoo_iso.png" % OUT_DIR)
		else:
			print("render_zoo: image is null/empty (headless dummy renderer).")
	else:
		print("render_zoo: viewport texture is null.")

	vp.queue_free()
	quit(0)
