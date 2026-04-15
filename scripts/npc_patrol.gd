extends CharacterBody3D
## Repurposed as the opening's stranger customer.

signal arrived

@export var move_speed := 1.85

@onready var _mesh: MeshInstance3D = $Mesh

var _target_position := Vector3.ZERO
var _active := false
var _stuck_timer := 0.0
var _last_flat_position := Vector2.ZERO
const GRAVITY := 16.0

func _ready() -> void:
	_target_position = global_position
	_last_flat_position = Vector2(global_position.x, global_position.z)

func set_palette(body: Color, head: Color) -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body
	body_mat.roughness = 0.82
	_mesh.set_surface_override_material(0, body_mat)
	if has_node("Head"):
		var head_mesh: MeshInstance3D = $Head
		var head_mat := StandardMaterial3D.new()
		head_mat.albedo_color = head
		head_mat.roughness = 0.74
		head_mesh.set_surface_override_material(0, head_mat)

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
