extends WorldEnvironment

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.005, 0.005, 0.015)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.28, 0.34)
	env.ambient_light_energy = 0.48

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.82

	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.5
	env.ssil_enabled = true
	env.ssil_radius = 2.8
	env.ssil_intensity = 0.4

	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.24
	env.glow_strength = 0.6
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 0.92

	env.fog_enabled = true
	env.fog_density = 0.0008
	env.fog_light_color = Color(0.01, 0.01, 0.02)
	env.fog_aerial_perspective = 0.05
	env.fog_depth_begin = 12.0
	env.fog_depth_end = 80.0

	environment = env
