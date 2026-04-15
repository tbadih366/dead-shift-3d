extends WorldEnvironment
## Retro-horror late-night mood with deeper darkness and analog bloom.

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.015, 0.03)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.24, 0.32)
	env.ambient_light_energy = 0.4

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.9

	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.8
	env.ssil_enabled = true
	env.ssil_radius = 3.2
	env.ssil_intensity = 0.45

	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.33
	env.glow_strength = 0.72
	env.glow_bloom = 0.24
	env.glow_hdr_threshold = 0.88

	env.fog_enabled = true
	env.fog_density = 0.005
	env.fog_light_color = Color(0.18, 0.22, 0.3)
	env.fog_aerial_perspective = 0.23
	env.fog_depth_begin = 3.0
	env.fog_depth_end = 36.0

	environment = env
