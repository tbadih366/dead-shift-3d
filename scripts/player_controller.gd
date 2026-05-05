extends CharacterBody3D
## First-person controller with cutscene control and a visible injured hand rig.

signal interact_pressed
signal sword_swung(origin: Vector3, direction: Vector3)

const WALK_SPEED := 4.4
const SPRINT_SPEED := 5.8
const ACCEL := 16.0
const DECEL := 18.0
const GRAVITY := 18.0
const MOUSE_SENS := 0.0021
const BOB_FREQ := 7.0
const BOB_AMP := 0.02

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _view_model: Node3D = $Head/Camera3D/ViewModel
@onready var _forearm_mesh: MeshInstance3D = $Head/Camera3D/ViewModel/Forearm
@onready var _hand_mesh: MeshInstance3D = $Head/Camera3D/ViewModel/Hand
@onready var _bandage_mesh: MeshInstance3D = $Head/Camera3D/ViewModel/Bandage
@onready var _blood_mesh: MeshInstance3D = $Head/Camera3D/ViewModel/Blood

var _can_move := false
var _can_look := true
var _look_pitch := 0.0
var _bob_time := 0.0
var _head_origin := Vector3.ZERO
var _view_model_origin := Vector3.ZERO
var _view_model_rotation_origin := Vector3.ZERO
var _blood_time := 0.0
var _using_imported_hands := false
var _imported_hands_root: Node3D
var _bandage_visible_state := true
var _has_sword := false
var _sword_swinging := false
var _sword_root: Node3D
var _sword_rest_pos := Vector3(0.16, -0.12, -0.22)
var _sword_rest_rot := Vector3(deg_to_rad(-16.0), deg_to_rad(26.0), deg_to_rad(8.0))
var _camera_default_fov := 75.0
var _camera_default_far := 62.0
const IMPORTED_HANDS_CANDIDATES := [
	"res://assets/models/characters/rook_hands.glb",
	"res://assets/models/characters/rook_hands.gltf",
	"res://assets/models/characters/rook_hands.tscn",
	"res://assets/models/rook_hands.glb",
	"res://assets/models/rook_hands.gltf",
	"res://assets/models/rook_hands.tscn",
	"res://assets/models/hands.glb",
	"res://assets/models/hands.gltf",
	"res://assets/models/hands.tscn",
	"res://assets/models/characters/rook_hands.obj",
	"res://assets/models/rook_hands.obj",
	"res://assets/models/hands.obj",
]

func _ready() -> void:
	_head_origin = _head.position
	_view_model_origin = _view_model.position
	_view_model_rotation_origin = _view_model.rotation
	print("gravity_check: player=", GRAVITY, " npc=16.0")
	# Clamp draw distance so far geometry fades out into fog faster.
	_camera.far = 62.0
	_camera_default_fov = _camera.fov
	_camera_default_far = _camera.far
	_using_imported_hands = _try_use_imported_hands()
	if not _using_imported_hands:
		_setup_bite_mark_material()
	else:
		_update_imported_hand_state()
	capture_mouse()

func capture_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func release_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func set_can_move(value: bool) -> void:
	_can_move = value
	if not value:
		velocity.x = 0.0
		velocity.z = 0.0

func set_can_look(value: bool) -> void:
	_can_look = value

func show_injured_hand(value: bool) -> void:
	# Keep the sword visible after pickup even when the injured-hand mesh is hidden.
	_view_model.visible = value or _has_sword
	if _using_imported_hands:
		if _imported_hands_root != null:
			_imported_hands_root.visible = value
		if _sword_root != null:
			_sword_root.visible = _has_sword
		return
	if _blood_mesh != null:
		_blood_mesh.visible = value
	if _bandage_mesh != null:
		_bandage_mesh.visible = value
	if _sword_root != null:
		_sword_root.visible = _has_sword

func set_bandage_visible(value: bool) -> void:
	_bandage_visible_state = value
	if _using_imported_hands:
		_update_imported_hand_state()
		return
	if _bandage_mesh != null:
		_bandage_mesh.visible = value

func set_view_model_pose(pos_offset: Vector3, rot_offset: Vector3) -> void:
	_view_model.position = _view_model_origin + pos_offset
	_view_model.rotation = _view_model_rotation_origin + rot_offset

func reset_view_model_pose() -> void:
	_view_model.position = _view_model_origin
	_view_model.rotation = _view_model_rotation_origin

func set_cutscene_look(yaw: float, pitch: float, roll := 0.0) -> void:
	rotation.y = yaw
	_look_pitch = pitch
	_head.rotation.x = pitch
	_camera.rotation.z = roll

func set_camera_roll(roll: float) -> void:
	_camera.rotation.z = roll

func get_view_camera() -> Camera3D:
	return _camera

func get_current_pitch() -> float:
	return _look_pitch

func set_lens_profile(fov: float, far_distance: float) -> void:
	_camera.fov = fov
	_camera.far = far_distance

func restore_lens_profile() -> void:
	_camera.fov = _camera_default_fov
	_camera.far = _camera_default_far

func has_sword() -> bool:
	return _has_sword

func give_sword() -> void:
	if _has_sword:
		return
	_has_sword = true
	_ensure_sword_model()
	_view_model.visible = true
	if _sword_root != null:
		_sword_root.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _can_look:
		rotate_y(-event.relative.x * MOUSE_SENS)
		_look_pitch = clampf(_look_pitch - event.relative.y * MOUSE_SENS, deg_to_rad(-55.0), deg_to_rad(55.0))
		_head.rotation.x = _look_pitch
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.alt_pressed and event.keycode == KEY_ENTER:
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if event.keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				release_mouse()
			else:
				capture_mouse()
			return
		if event.keycode == KEY_E and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			interact_pressed.emit()
	if event is InputEventMouseButton and event.pressed and not event.is_echo():
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _can_move and _has_sword and not _sword_swinging:
			_start_sword_swing()
			var cam_basis := _camera.global_transform.basis
			var dir := -cam_basis.z.normalized()
			sword_swung.emit(_camera.global_position, dir)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var input_vec := Vector2.ZERO
	if _can_move and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			input_vec.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			input_vec.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			input_vec.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			input_vec.y += 1.0
		input_vec = input_vec.normalized()

	var move_dir := (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	var target_speed := SPRINT_SPEED if _can_move and Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
	var target_velocity := move_dir * target_speed
	var response := ACCEL if input_vec != Vector2.ZERO else DECEL

	velocity.x = move_toward(velocity.x, target_velocity.x, response * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, response * delta)

	move_and_slide()
	_update_head_bob(delta)
	_update_view_model(delta)

func _update_head_bob(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	if planar_speed > 0.12 and is_on_floor() and _can_move:
		_bob_time += delta * BOB_FREQ * clampf(planar_speed / SPRINT_SPEED, 0.65, 1.2)
		_head.position = _head_origin + Vector3(
			cos(_bob_time * 0.5) * BOB_AMP * 0.35,
			sin(_bob_time) * BOB_AMP,
			0.0
		)
	else:
		_bob_time = 0.0
		_head.position = _head.position.lerp(_head_origin, minf(1.0, delta * 8.0))

func _update_view_model(delta: float) -> void:
	if not _view_model.visible:
		return
	if _sword_root != null:
		_sword_root.visible = _has_sword
	if _using_imported_hands:
		var planar_speed_imported := Vector2(velocity.x, velocity.z).length()
		if _can_move and planar_speed_imported > 0.08:
			var sway_imported := sin(_bob_time) * 0.006
			var lift_imported := cos(_bob_time * 0.5) * 0.004
			_view_model.position = _view_model.position.lerp(_view_model_origin + Vector3(sway_imported, lift_imported, 0.0), minf(1.0, delta * 8.0))
		else:
			_view_model.position = _view_model.position.lerp(_view_model_origin, minf(1.0, delta * 8.0))
		return
	_blood_time += delta
	if _blood_mesh != null:
		var blood_mat := _blood_mesh.get_active_material(0)
		if blood_mat is StandardMaterial3D:
			var smat := blood_mat as StandardMaterial3D
			smat.emission_energy_multiplier = 0.35 + 0.12 * (sin(_blood_time * 3.8) * 0.5 + 0.5)
		# Keep the wound readable but stable: no dripping particles.
		_blood_mesh.scale = Vector3(1.0, 1.0, 1.0)
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	if _can_move and planar_speed > 0.08:
		var sway := sin(_bob_time) * 0.006
		var lift := cos(_bob_time * 0.5) * 0.004
		_view_model.position = _view_model.position.lerp(_view_model_origin + Vector3(sway, lift, 0.0), minf(1.0, delta * 8.0))
	else:
		_view_model.position = _view_model.position.lerp(_view_model_origin, minf(1.0, delta * 8.0))
	if _has_sword and not _sword_swinging and _sword_root != null:
		_sword_root.position = _sword_root.position.lerp(_sword_rest_pos, minf(1.0, delta * 10.0))
		_sword_root.rotation = _sword_root.rotation.lerp(_sword_rest_rot, minf(1.0, delta * 10.0))

func _setup_bite_mark_material() -> void:
	if _blood_mesh == null:
		return
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Two crescent arcs and puncture dots to read as a bite mark.
	for y in range(128):
		for x in range(128):
			var dx := float(x - 64)
			var dy := float(y - 64)
			var d1 := absf(sqrt((dx + 12.0) * (dx + 12.0) + (dy + 4.0) * (dy + 4.0)) - 22.0)
			var d2 := absf(sqrt((dx - 12.0) * (dx - 12.0) + (dy - 4.0) * (dy - 4.0)) - 22.0)
			var punct_a := sqrt((dx + 19.0) * (dx + 19.0) + (dy + 2.0) * (dy + 2.0))
			var punct_b := sqrt((dx - 19.0) * (dx - 19.0) + (dy - 2.0) * (dy - 2.0))
			var a := 0.0
			if d1 < 2.2 or d2 < 2.2:
				a = 0.75
			if punct_a < 3.6 or punct_b < 3.6:
				a = 0.95
			if a > 0.0:
				img.set_pixel(x, y, Color(0.68, 0.04, 0.04, minf(1.0, a + 0.16)))
	var tex := ImageTexture.create_from_image(img)
	var mat := _blood_mesh.get_active_material(0)
	if mat is StandardMaterial3D:
		var smat := mat as StandardMaterial3D
		smat.albedo_texture = tex
		smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.emission_enabled = true
		smat.emission = Color(0.45, 0.02, 0.02)
		smat.emission_energy_multiplier = 0.42
		_blood_mesh.scale = Vector3(1.14, 1.14, 1.14)

func _try_use_imported_hands() -> bool:
	var found_any := false
	var candidates := IMPORTED_HANDS_CANDIDATES.duplicate()
	candidates.append_array(_discover_model_candidates(["hand", "hands", "arm", "glove", "forearm"]))
	for path in candidates:
		if not ResourceLoader.exists(path):
			continue
		found_any = true
		var scene_res := load(path)
		if scene_res is Mesh:
			_hide_default_hand_parts()
			var mi := MeshInstance3D.new()
			mi.name = "ImportedHandsMesh"
			mi.mesh = scene_res as Mesh
			mi.position = Vector3.ZERO
			mi.rotation = Vector3.ZERO
			mi.scale = Vector3.ONE
			_view_model.add_child(mi)
			_imported_hands_root = mi
			print("Hands imported from mesh: %s" % path)
			return true
		if scene_res is PackedScene:
			_hide_default_hand_parts()
			var imported := (scene_res as PackedScene).instantiate()
			if imported is Node3D:
				imported.name = "ImportedHands"
				_view_model.add_child(imported)
				var imported_node := imported as Node3D
				imported_node.position = Vector3.ZERO
				imported_node.rotation = Vector3.ZERO
				imported_node.scale = Vector3.ONE
				_imported_hands_root = imported_node
				print("Hands imported from scene: %s" % path)
				return true
	if not found_any:
		push_warning("No hand asset found. Drop a model at: %s" % ", ".join(IMPORTED_HANDS_CANDIDATES))
	return false

func _update_imported_hand_state() -> void:
	if _imported_hands_root == null:
		return
	var bite := _imported_hands_root.get_node_or_null("BiteMark") as Node3D
	var bandage := _imported_hands_root.get_node_or_null("Bandage") as Node3D
	if bite != null:
		bite.visible = not _bandage_visible_state
	if bandage != null:
		bandage.visible = _bandage_visible_state

func _discover_model_candidates(keywords: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var roots := ["res://assets/models"]
	for root in roots:
		_walk_model_paths(root, keywords, out)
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

func _hide_default_hand_parts() -> void:
	if _forearm_mesh != null:
		_forearm_mesh.visible = false
	if _hand_mesh != null:
		_hand_mesh.visible = false
	if _blood_mesh != null:
		_blood_mesh.visible = false
	if _bandage_mesh != null:
		_bandage_mesh.visible = false

func _ensure_sword_model() -> void:
	if _sword_root != null:
		return
	var root := Node3D.new()
	root.name = "SwordViewModel"
	root.position = _sword_rest_pos
	root.rotation = _sword_rest_rot
	# Blade
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.88, 0.015)
	blade.mesh = bm
	blade.position = Vector3(0.0, 0.42, 0.0)
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.78, 0.82, 0.9)
	blade_mat.roughness = 0.25
	blade_mat.metallic = 0.65
	blade.material_override = blade_mat
	root.add_child(blade)
	# Guard
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.16, 0.03, 0.04)
	guard.mesh = gm
	guard.position = Vector3(0.0, 0.02, 0.0)
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.3, 0.3, 0.34)
	guard_mat.roughness = 0.45
	guard_mat.metallic = 0.5
	guard.material_override = guard_mat
	root.add_child(guard)
	# Grip
	var grip := MeshInstance3D.new()
	var gp := CylinderMesh.new()
	gp.top_radius = 0.02
	gp.bottom_radius = 0.024
	gp.height = 0.2
	grip.mesh = gp
	grip.position = Vector3(0.0, -0.11, 0.0)
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.18, 0.1, 0.06)
	grip_mat.roughness = 0.88
	grip.material_override = grip_mat
	root.add_child(grip)
	_view_model.add_child(root)
	_sword_root = root
	_sword_root.visible = false

func _start_sword_swing() -> void:
	if _sword_root == null:
		return
	_sword_swinging = true
	var tw := create_tween()
	tw.tween_property(_sword_root, "rotation", Vector3(deg_to_rad(16.0), deg_to_rad(-48.0), deg_to_rad(-36.0)), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_sword_root, "position", Vector3(0.22, -0.02, -0.17), 0.09)
	tw.tween_property(_sword_root, "rotation", _sword_rest_rot, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_sword_root, "position", _sword_rest_pos, 0.16)
	tw.finished.connect(func() -> void:
		_sword_swinging = false
	)
