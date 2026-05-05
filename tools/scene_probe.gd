extends SceneTree
## Geometry sanity probe for stockroom visual artifacts.
## Run: godot --headless --path . -s res://tools/scene_probe.gd

const MAIN_SCENE := "res://scenes/main.tscn"

func _init() -> void:
	var packed := load(MAIN_SCENE)
	if packed == null or not (packed is PackedScene):
		push_error("scene_probe: failed to load %s" % MAIN_SCENE)
		quit(1)
		return
	var root := (packed as PackedScene).instantiate()
	get_root().add_child(root)
	await process_frame
	await process_frame

	var suspicious: Array[String] = []
	var stockroom_hits: Array[String] = []
	_collect_mesh_hits(root, suspicious, stockroom_hits)

	print("scene_probe: suspicious_thin_dark_meshes=%d" % suspicious.size())
	for line in suspicious:
		print(line)
	print("scene_probe: stockroom_meshes=%d" % stockroom_hits.size())
	for line in stockroom_hits:
		print(line)
	quit(0)

func _collect_mesh_hits(node: Node, suspicious: Array[String], stockroom_hits: Array[String]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var a := mi.mesh.get_aabb()
			var size := a.size.abs()
			var max_dim := maxf(size.x, maxf(size.y, size.z))
			var min_dim := minf(size.x, minf(size.y, size.z))
			var gp := mi.global_position
			var name_l := mi.name.to_lower()
			var mat := mi.get_active_material(0)
			var dark_alpha := false
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				var c := sm.albedo_color
				dark_alpha = c.a < 0.55 and c.r < 0.2 and c.g < 0.2 and c.b < 0.24
			var near_stockroom := gp.z < -5.0 and gp.x > 0.4 and gp.x < 6.8
			if near_stockroom:
				stockroom_hits.append("mesh=%s pos=%s size=%s" % [mi.name, str(gp), str(size)])
			var thin_panel := max_dim > 1.4 and min_dim < 0.08
			if near_stockroom and thin_panel and (dark_alpha or name_l.find("depth") != -1):
				suspicious.append("suspicious mesh=%s pos=%s size=%s" % [mi.name, str(gp), str(size)])
	for child in node.get_children():
		_collect_mesh_hits(child, suspicious, stockroom_hits)
