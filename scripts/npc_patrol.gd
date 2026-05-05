extends CharacterBody3D
## Repurposed as the opening's stranger customer.

signal arrived

@export var move_speed := 1.85

@onready var _mesh: MeshInstance3D = $VisualRoot/Mesh

var _target_position := Vector3.ZERO
var _active := false
var _stuck_timer := 0.0
var _last_flat_position := Vector2.ZERO
var _using_imported_model := false
var _imported_body_tint := Color(0.26, 0.3, 0.36, 1.0)
var _imported_head_tint := Color(0.42, 0.44, 0.48, 1.0)
const GRAVITY := 16.0
const IMPORTED_NORA_CANDIDATES := [
	"res://assets/models/characters/nora.glb",
	"res://assets/models/characters/nora.gltf",
	"res://assets/models/characters/nora.tscn",
	"res://assets/models/characters/nora.obj",
	"res://assets/models/nora.glb",
	"res://assets/models/nora.gltf",
	"res://assets/models/nora.tscn",
	"res://assets/models/nora.obj",
	"res://assets/models/character_female.glb",
	"res://assets/models/character_female.gltf",
	"res://assets/models/character_female.tscn",
	"res://assets/models/character_female.obj",
]

func _ready() -> void:
	_target_position = global_position
	_last_flat_position = Vector2(global_position.x, global_position.z)
	# Nora model forward was reversed; flip visual root to face correctly.
	($VisualRoot as Node3D).rotation_degrees.y = 180.0
	_using_imported_model = _try_use_imported_nora_model()
	if not _using_imported_model:
		_build_style_details()

func set_palette(body: Color, head: Color) -> void:
	if _using_imported_model:
		_imported_body_tint = body.lightened(0.08)
		_imported_head_tint = head.lightened(0.06)
		_restyle_imported_nora($VisualRoot)
		return
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body
	body_mat.roughness = 0.82
	_mesh.set_surface_override_material(0, body_mat)
	if has_node("VisualRoot/Head"):
		var head_mesh: MeshInstance3D = $VisualRoot/Head
		var head_mat := StandardMaterial3D.new()
		head_mat.albedo_color = head
		head_mat.roughness = 0.74
		head_mesh.set_surface_override_material(0, head_mat)
		var hood := get_node_or_null("VisualRoot/Hood") as MeshInstance3D
		if hood != null:
			var hood_mat := StandardMaterial3D.new()
			hood_mat.albedo_color = body.darkened(0.15)
			hood_mat.roughness = 0.88
			hood_mat.metallic = 0.05
			hood.set_surface_override_material(0, hood_mat)

func _try_use_imported_nora_model() -> bool:
	var root := $VisualRoot as Node3D
	var found_any := false
	var candidates := IMPORTED_NORA_CANDIDATES.duplicate()
	candidates.append_array(_discover_model_candidates(["nora", "woman", "female", "girl", "character", "human", "npc"]))
	for path in candidates:
		if not ResourceLoader.exists(path):
			continue
		found_any = true
		var scene_res := load(path)
		if scene_res is Mesh:
			for child in root.get_children():
				if child is Node3D:
					child.visible = false
			var imported_mesh := MeshInstance3D.new()
			imported_mesh.name = "ImportedNoraMesh"
			imported_mesh.mesh = scene_res as Mesh
			imported_mesh.scale = Vector3.ONE * 1.05
			_restyle_imported_nora(imported_mesh)
			root.add_child(imported_mesh)
			push_warning("Nora imported from mesh: %s" % path)
			return true
		if scene_res is PackedScene:
			for child in root.get_children():
				if child is Node3D:
					child.visible = false
			var imported := (scene_res as PackedScene).instantiate()
			if imported is Node3D:
				if not _is_high_fidelity_import(imported):
					# Reject ultra-simple dark capsule stand-ins; keep richer built-in Nora instead.
					for child in root.get_children():
						if child is Node3D:
							child.visible = true
					push_warning("Rejected low-detail Nora import: %s" % path)
					continue
				imported.name = "ImportedNora"
				root.add_child(imported)
				var imported_node := imported as Node3D
				imported_node.position = Vector3(0.0, 0.0, 0.0)
				imported_node.rotation = Vector3.ZERO
				imported_node.scale = Vector3.ONE * 1.05
				_restyle_imported_nora(imported_node)
				push_warning("Nora imported from scene: %s" % path)
				return true
	if not found_any:
		push_warning("No Nora asset found. Drop one at: %s" % ", ".join(IMPORTED_NORA_CANDIDATES))
	return false

func _is_high_fidelity_import(node: Node) -> bool:
	var mesh_count := _count_mesh_instances(node)
	# Require a substantial mesh count to reject primitive blob stand-ins.
	# This intentionally favors the built-in Nora rig over low-detail imports.
	return mesh_count >= 18

func _count_mesh_instances(node: Node) -> int:
	var total := 1 if node is MeshInstance3D else 0
	for child in node.get_children():
		total += _count_mesh_instances(child)
	return total

func _discover_model_candidates(keywords: Array[String]) -> Array[String]:
	var out: Array[String] = []
	_walk_model_paths("res://assets/models", keywords, out)
	return out

func _walk_model_paths(root: String, keywords: Array[String], out: Array[String]) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	dir.list_dir_begin()
	while true:
		var name := dir.get_next()
		if name.is_empty():
			break
		if name.begins_with("."):
			continue
		var full := root.path_join(name)
		if dir.current_is_dir():
			_walk_model_paths(full, keywords, out)
			continue
		var lower := name.to_lower()
		var ext_ok := lower.ends_with(".glb") or lower.ends_with(".gltf") or lower.ends_with(".tscn") or lower.ends_with(".obj")
		if not ext_ok:
			continue
		for kw in keywords:
			if lower.find(kw) != -1:
				out.append(full)
				break
	dir.list_dir_end()

func _build_style_details() -> void:
	if not has_node("VisualRoot/Head"):
		return
	var head := $VisualRoot/Head as MeshInstance3D
	var root := $VisualRoot as Node3D
	var hair := MeshInstance3D.new()
	hair.name = "HairCap"
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.18
	hair_mesh.height = 0.18
	hair.mesh = hair_mesh
	hair.position = head.position + Vector3(0.0, 0.09, -0.03)
	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.11, 0.1, 0.1, 1.0)
	hair_mat.roughness = 0.9
	hair.material_override = hair_mat
	root.add_child(hair)

	# Cleaner coat line detail so fallback Nora looks less placeholder.
	var trim := MeshInstance3D.new()
	trim.name = "CoatTrim"
	var trim_mesh := CapsuleMesh.new()
	trim_mesh.radius = 0.032
	trim_mesh.height = 0.54
	trim.mesh = trim_mesh
	trim.position = Vector3(0.0, 1.02, 0.175)
	trim.rotation_degrees.z = 90.0
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.68, 0.18, 0.16, 1.0)
	trim_mat.roughness = 0.84
	trim.material_override = trim_mat
	root.add_child(trim)

	# Faceless mask: keep her uncanny without human facial detail.
	for eye_x in [-0.045, 0.045]:
		var eye := MeshInstance3D.new()
		eye.name = "Eye_%s" % str(eye_x)
		var em := SphereMesh.new()
		em.radius = 0.016
		em.height = 0.032
		eye.mesh = em
		eye.position = head.position + Vector3(eye_x, 0.015, 0.138)
		var emat := StandardMaterial3D.new()
		emat.albedo_color = Color(0.84, 0.84, 0.82, 1.0)
		emat.roughness = 0.35
		eye.material_override = emat
		root.add_child(eye)
	var mouth := MeshInstance3D.new()
	mouth.name = "MouthLine"
	var mm := BoxMesh.new()
	mm.size = Vector3(0.06, 0.006, 0.01)
	mouth.mesh = mm
	mouth.position = head.position + Vector3(0.0, -0.035, 0.14)
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.24, 0.14, 0.14, 1.0)
	mmat.roughness = 0.7
	mouth.material_override = mmat
	root.add_child(mouth)

func _restyle_imported_nora(root: Node) -> void:
	# Normalize very dark third-party Nora assets so they read as a character, not a black blob.
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var src := mi.get_active_material(i) as StandardMaterial3D
				var mat := StandardMaterial3D.new()
				if src != null:
					mat.albedo_color = src.albedo_color
					mat.roughness = src.roughness
					mat.metallic = src.metallic
				# Lift near-black tones into readable charcoal with a subtle rim.
				var c := mat.albedo_color
				var lum := (c.r + c.g + c.b) / 3.0
				if lum < 0.18:
					mat.albedo_color = _imported_body_tint
					mat.roughness = maxf(mat.roughness, 0.82)
				var node_name := String(root.name).to_lower()
				if node_name.find("head") != -1:
					mat.albedo_color = _imported_head_tint
				elif node_name.find("coat") != -1 or node_name.find("body") != -1:
					mat.albedo_color = _imported_body_tint
				mat.emission_enabled = true
				mat.emission = Color(0.06, 0.08, 0.1)
				mat.emission_energy_multiplier = 0.12
				mi.set_surface_override_material(i, mat)
	# Hide explicit face-mask meshes so Nora doesn't read as a floating black orb at distance.
	if root is MeshInstance3D and String(root.name).to_lower().find("mask") != -1:
		(root as MeshInstance3D).visible = false
	for child in root.get_children():
		_restyle_imported_nora(child)

func walk_to(target: Vector3) -> void:
	_target_position = target
	_active = true
	_stuck_timer = 0.0
	_last_flat_position = Vector2(global_position.x, global_position.z)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	if _active:
		var to_target := _target_position - global_position
		to_target.y = 0.0
		if to_target.length() < 0.12:
			_active = false
			_stuck_timer = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
			arrived.emit()
		else:
			var dir := to_target.normalized()
			look_at(global_position + dir, Vector3.UP)
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			var current_flat := Vector2(global_position.x, global_position.z)
			var moved := current_flat.distance_to(_last_flat_position)
			_stuck_timer = _stuck_timer + delta if moved < 0.015 else 0.0
			_last_flat_position = current_flat
			if _stuck_timer >= 1.25:
				global_position = _target_position
				velocity.x = 0.0
				velocity.z = 0.0
				_active = false
				_stuck_timer = 0.0
				arrived.emit()
	else:
		velocity.x = move_toward(velocity.x, 0.0, delta * 6.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 6.0)

	move_and_slide()
