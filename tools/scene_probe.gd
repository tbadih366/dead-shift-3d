extends SceneTree
## Scene sanity probe for stockroom artifacts, required markers, and physics props.
## Run: godot --headless --path . -s res://tools/scene_probe.gd

const LEVEL_SCRIPT := "res://scripts/level_dressing.gd"
const REQUIRED_LEVEL_MEMBERS := [
	"stocking_marker",
	"stockroom_marker",
	"stockroom_door_marker",
	"counter_marker",
	"customer_target",
	"intro_inside_marker",
	"escape_car_camera_marker",
	"escape_car_look_marker",
	"ending_choice_exit",
	"stock_clue_marker_a",
	"stock_clue_marker_b",
	"stock_clue_marker_c",
	"breaker_marker",
	"sword_marker",
	"front_door_glass",
	"stockroom_door",
]

func _init() -> void:
	var level_script := load(LEVEL_SCRIPT)
	if level_script == null:
		push_error("scene_probe: failed to load %s" % LEVEL_SCRIPT)
		quit(1)
		return
	var level := Node3D.new()
	level.name = "LevelDressing"
	level.set_script(level_script)
	get_root().add_child(level)
	await process_frame
	await process_frame
	if level.has_method("show_escape_car_scene"):
		level.show_escape_car_scene(true)
	if level.has_method("show_car_jumpscare"):
		await level.show_car_jumpscare(0.05)
	if level.has_method("show_escape_car_scene"):
		level.show_escape_car_scene(false)

	var fail := false
	for key in REQUIRED_LEVEL_MEMBERS:
		var value: Variant = level.get(key)
		if value == null:
			push_error("scene_probe: missing required LevelDressing member %s" % key)
			fail = true

	var suspicious: Array[String] = []
	var stockroom_hits: Array[String] = []
	var dynamic_body_count := _count_dynamic_bodies(level)
	_collect_mesh_hits(level, suspicious, stockroom_hits)

	print("scene_probe: suspicious_thin_dark_meshes=%d" % suspicious.size())
	for line in suspicious:
		print(line)
	print("scene_probe: stockroom_meshes=%d" % stockroom_hits.size())
	print("scene_probe: dynamic_rigid_bodies=%d" % dynamic_body_count)
	if suspicious.size() > 0:
		fail = true
	if dynamic_body_count < 12:
		push_error("scene_probe: expected at least 12 gravity-enabled prop bodies")
		fail = true
	get_root().remove_child(level)
	level.free()
	quit(1 if fail else 0)

func _count_dynamic_bodies(node: Node) -> int:
	var total := 0
	if node is RigidBody3D:
		var rb := node as RigidBody3D
		if rb.gravity_scale > 0.0:
			total += 1
	for child in node.get_children():
		total += _count_dynamic_bodies(child)
	return total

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
