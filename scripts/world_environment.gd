extends WorldEnvironment

var _env: Environment
var _ambient_energy := 0.55
var _adj_brightness := 1.0
var _adj_contrast := 1.12
var _adj_saturation := 0.72
var _fog_density := 0.0011
var _fog_color := Color(0.008, 0.008, 0.016)
var _fog_depth_begin := 5.0
var _fog_depth_end := 52.0
var _fog_aerial := 0.11

func _ready() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.003, 0.003, 0.012)

	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.2, 0.24, 0.3)
	_env.ambient_light_energy = _ambient_energy

	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.adjustment_enabled = true
	_env.adjustment_brightness = _adj_brightness
	_env.adjustment_contrast = _adj_contrast
	_env.adjustment_saturation = _adj_saturation

	_env.ssao_enabled = true
	_env.ssao_radius = 1.5
	_env.ssao_intensity = 1.8

	_env.ssil_enabled = true
	_env.ssil_radius = 3.0
	_env.ssil_intensity = 0.45

	_env.glow_enabled = true
	_env.glow_normalized = true
	_env.glow_intensity = 0.28
	_env.glow_strength = 0.7
	_env.glow_bloom = 0.2
	_env.glow_hdr_threshold = 0.85

	_env.fog_enabled = true
	_env.fog_density = _fog_density
	_env.fog_light_color = _fog_color
	_env.fog_aerial_perspective = _fog_aerial
	_env.fog_depth_begin = _fog_depth_begin
	_env.fog_depth_end = _fog_depth_end

	environment = _env


func set_blackout_mode(active: bool) -> void:
	if _env == null:
		return
	if active:
		_env.ambient_light_energy = 0.06
		_env.ambient_light_color = Color(0.08, 0.05, 0.06)
		_env.adjustment_brightness = 0.52
		_env.adjustment_contrast = 1.38
		_env.adjustment_saturation = 0.28
		_env.fog_density = 0.0032
		_env.fog_light_color = Color(0.002, 0.002, 0.006)
		_env.fog_depth_begin = 6.0
		_env.fog_depth_end = 42.0
	else:
		_env.ambient_light_energy = _ambient_energy
		_env.ambient_light_color = Color(0.2, 0.24, 0.3)
		_env.adjustment_brightness = _adj_brightness
		_env.adjustment_contrast = _adj_contrast
		_env.adjustment_saturation = _adj_saturation
		_env.fog_density = _fog_density
		_env.fog_light_color = _fog_color
		_env.fog_depth_begin = _fog_depth_begin
		_env.fog_depth_end = _fog_depth_end
		_env.fog_aerial_perspective = _fog_aerial
