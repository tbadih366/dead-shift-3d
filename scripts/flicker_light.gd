extends SpotLight3D
## Subtle industrial flicker — sells “failing infrastructure”.

@export var speed := 2.7
@export var amount := 0.22

var _base_energy := 1.0

func _ready() -> void:
	_base_energy = light_energy

func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 * speed
	var n := sin(t * 3.1) * 0.5 + sin(t * 7.7) * 0.25 + sin(t * 13.2) * 0.12
	light_energy = _base_energy + n * amount
