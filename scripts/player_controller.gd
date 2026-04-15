extends CharacterBody3D
## First-person controller with cutscene control and a visible injured hand rig.

signal interact_pressed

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

var _can_move := false
var _can_look := true
var _look_pitch := 0.0
var _bob_time := 0.0
var _head_origin := Vector3.ZERO
var _view_model_origin := Vector3.ZERO
var _view_model_rotation_origin := Vector3.ZERO

func _ready() -> void:
	_head_origin = _head.position
	_view_model_origin = _view_model.position
	_view_model_rotation_origin = _view_model.rotation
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
	_view_model.visible = value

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
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	if _can_move and planar_speed > 0.08:
		var sway := sin(_bob_time) * 0.006
		var lift := cos(_bob_time * 0.5) * 0.004
		_view_model.position = _view_model.position.lerp(_view_model_origin + Vector3(sway, lift, 0.0), minf(1.0, delta * 8.0))
	else:
		_view_model.position = _view_model.position.lerp(_view_model_origin, minf(1.0, delta * 8.0))
