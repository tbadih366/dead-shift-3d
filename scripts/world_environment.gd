@tool
extends WorldEnvironment

var _env: Environment
var _ambient_energy := 0.29
var _adj_brightness := 0.92
var _adj_contrast := 1.0
var _adj_saturation := 0.38
var _fog_density := 0.0036
var _fog_color := Color(0.006, 0.008, 0.014)
var _fog_depth_begin := 1.0
var _fog_depth_end := 26.0
var _fog_aerial := 0.32
var _ambient_color := Color(0.14, 0.18, 0.25)
var _blackout_ambient_color := Color(0.08, 0.05, 0.06)

func _enter_tree() -> void:
	_ensure_environment()

func _ready() -> void:
	_ensure_environment()

func _ensure_environment() -> void:
	if _env == null:
		_env = Environment.new()
	_set_env_prop("background_mode", Environment.BG_COLOR)
	_set_env_prop("background_color", Color(0.002, 0.003, 0.01))

	_set_env_prop("ambient_light_source", Environment.AMBIENT_SOURCE_COLOR)
	_set_env_prop("ambient_light_color", _ambient_color)
	_set_env_prop("ambient_light_energy", _ambient_energy)

	_set_env_prop("tonemap_mode", Environment.TONE_MAPPER_ACES)
	_set_env_prop("adjustment_enabled", true)
	_set_env_prop("adjustment_brightness", _adj_brightness)
	_set_env_prop("adjustment_contrast", _adj_contrast)
	_set_env_prop("adjustment_saturation", _adj_saturation)

	_set_env_prop("ssao_enabled", true)
	_set_env_prop("ssao_radius", 1.5)
	_set_env_prop("ssao_intensity", 1.8)

	_set_env_prop("ssil_enabled", true)
	_set_env_prop("ssil_radius", 3.0)
	_set_env_prop("ssil_intensity", 0.45)

	_set_env_prop("glow_enabled", true)
	_set_env_prop("glow_normalized", true)
	_set_env_prop("glow_intensity", 0.16)
	_set_env_prop("glow_strength", 0.5)
	_set_env_prop("glow_bloom", 0.08)
	_set_env_prop("glow_hdr_threshold", 0.85)

	_set_env_prop("fog_enabled", true)
	_set_env_prop("fog_density", _fog_density)
	_set_env_prop("fog_light_color", _fog_color)
	_set_env_prop("fog_aerial_perspective", _fog_aerial)
	_set_env_prop("fog_depth_begin", _fog_depth_begin)
	_set_env_prop("fog_depth_end", _fog_depth_end)

	if environment != _env:
		environment = _env

func _set_env_prop(prop_name: StringName, value: Variant) -> void:
	if _env == null:
		return
	for prop in _env.get_property_list():
		if StringName(prop.name) == prop_name:
			_env.set(prop_name, value)
			return

func set_blackout_mode(active: bool) -> void:
	if _env == null:
		return
	if active:
		_set_env_prop("ambient_light_energy", 0.06)
		_set_env_prop("ambient_light_color", _blackout_ambient_color)
		_set_env_prop("adjustment_brightness", 0.46)
		_set_env_prop("adjustment_contrast", 1.45)
		_set_env_prop("adjustment_saturation", 0.28)
		_set_env_prop("fog_density", 0.0055)
		_set_env_prop("fog_light_color", Color(0.002, 0.002, 0.006))
		_set_env_prop("fog_depth_begin", 2.0)
		_set_env_prop("fog_depth_end", 22.0)
	else:
		_set_env_prop("ambient_light_energy", _ambient_energy)
		_set_env_prop("ambient_light_color", _ambient_color)
		_set_env_prop("adjustment_brightness", _adj_brightness)
		_set_env_prop("adjustment_contrast", _adj_contrast)
		_set_env_prop("adjustment_saturation", _adj_saturation)
		_set_env_prop("fog_density", _fog_density)
		_set_env_prop("fog_light_color", _fog_color)
		_set_env_prop("fog_depth_begin", _fog_depth_begin)
		_set_env_prop("fog_depth_end", _fog_depth_end)
		_set_env_prop("fog_aerial_perspective", _fog_aerial)
