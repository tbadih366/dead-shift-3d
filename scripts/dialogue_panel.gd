extends CanvasLayer
class_name DialoguePanel
## Cinematic subtitle HUD with manual advance for blocking dialogue.

@onready var _post_fx: ColorRect = $SafeRoot/PostFX
@onready var _fade: ColorRect = $SafeRoot/Fade
@onready var _objective_wrap: Control = $SafeRoot/TopRight
@onready var _objective: Label = $SafeRoot/TopRight/Objective
@onready var _status: Label = $SafeRoot/TopRight/Status
@onready var _prompt: Label = $SafeRoot/BottomStack/Prompt
@onready var _notice_layer: Control = $SafeRoot/NoticeLayer
@onready var _notice: Label = $SafeRoot/NoticeLayer/Notice
@onready var _caption_root: Control = $SafeRoot/BottomStack/CaptionBlock
@onready var _caption_border: Panel = $SafeRoot/BottomStack/CaptionBlock/Border
@onready var _caption_name: Label = $SafeRoot/BottomStack/CaptionBlock/Frame/TextStack/Nameplate
@onready var _caption_body: Label = $SafeRoot/BottomStack/CaptionBlock/Frame/TextStack/Body
@onready var _radio_root: Control = $SafeRoot/RadioBlock
@onready var _radio_name: Label = $SafeRoot/RadioBlock/Frame/TextStack/Nameplate
@onready var _radio_body: Label = $SafeRoot/RadioBlock/Frame/TextStack/Body
@onready var _audio: AudioStreamPlayer = $AudioStreamPlayer

var _generator: AudioStreamGenerator
var _playback: AudioStreamGeneratorPlayback
var _bleep_phase := 0.0
var _skip_type := false
var _typing := false
var _waiting_advance := false
var _advance_requested := false
var _presenting_sequence := false
var _presenting_notice := false
var _notice_tween: Tween
var _hud_enabled := false
var _force_auto_advance := false
var _last_break_in_sfx_ms := -10000
var _last_glass_sfx_ms := -10000

func _ready() -> void:
	_apply_hud_layout()
	_apply_caption_border_style()
	_apply_retro_font()
	_enforce_text_bounds()
	_caption_root.visible = false
	_radio_root.visible = false
	_notice.visible = false
	_prompt.visible = false
	_fade.visible = false
	show_hud(false)
	_setup_audio()
	set_tape_profile("intro")

func _setup_audio() -> void:
	_generator = AudioStreamGenerator.new()
	_generator.mix_rate = 22050.0
	_generator.buffer_length = 0.15
	_audio.stream = _generator
	_audio.play()
	_playback = _audio.get_stream_playback()

func show_hud(value: bool) -> void:
	_hud_enabled = value
	_update_hud_visibility()

func set_force_auto_advance(value: bool) -> void:
	_force_auto_advance = value

func set_objective(text: String) -> void:
	_objective.text = text
	_update_hud_visibility()

func set_status(text: String) -> void:
	_status.text = text
	_update_hud_visibility()

func set_prompt(text: String) -> void:
	_prompt.text = text
	_prompt.visible = not text.is_empty()

func show_notice(text: String, duration := 2.1, effect := "tense") -> void:
	await _wait_for_ui_idle()
	_presenting_notice = true
	_objective_wrap.visible = false
	_prompt.visible = false
	if _notice_tween != null and _notice_tween.is_running():
		_notice_tween.kill()
	_notice.text = text
	_apply_label_style(_notice, effect, true)
	_notice.visible = true
	_notice.modulate = Color(1, 1, 1, 0)
	_notice_tween = create_tween()
	_notice_tween.tween_property(_notice, "modulate", Color(1, 1, 1, 1), 0.22)
	_notice_tween.tween_interval(duration)
	_notice_tween.tween_property(_notice, "modulate", Color(1, 1, 1, 0), 0.38)
	await _notice_tween.finished
	_notice.visible = false
	_presenting_notice = false
	_update_hud_visibility()

func fade_from_black(duration := 1.0) -> void:
	_fade.visible = true
	_fade.modulate = Color(0, 0, 0, 1)
	var tween := create_tween()
	tween.tween_property(_fade, "modulate", Color(0, 0, 0, 0), duration)
	await tween.finished
	_fade.visible = false

func fade_to_black(duration := 1.0) -> void:
	_fade.visible = true
	_fade.modulate = Color(0, 0, 0, 0)
	var tween := create_tween()
	tween.tween_property(_fade, "modulate", Color(0, 0, 0, 1), duration)
	await tween.finished

func set_tape_profile(profile: String) -> void:
	var mat := _post_fx.material as ShaderMaterial
	if mat == null:
		return
	_post_fx.visible = true
	match profile:
		"intro":
			_set_post_param(mat, "scanline_strength", 0.05)
			_set_post_param(mat, "noise_strength", 0.02)
			_set_post_param(mat, "warp_strength", 0.00004)
			_set_post_param(mat, "bleed_strength", 0.00024)
			_set_post_param(mat, "vignette_strength", 0.22)
			_set_post_param(mat, "jitter_strength", 0.00008)
			_set_post_param(mat, "blackout_mix", 0.0)
		"mild":
			# Outdoor readability: keep storm visible while retaining tape texture.
			_set_post_param(mat, "scanline_strength", 0.034)
			_set_post_param(mat, "noise_strength", 0.013)
			_set_post_param(mat, "warp_strength", 0.00002)
			_set_post_param(mat, "bleed_strength", 0.00012)
			_set_post_param(mat, "vignette_strength", 0.16)
			_set_post_param(mat, "jitter_strength", 0.00004)
			_set_post_param(mat, "blackout_mix", 0.0)
		"spike":
			# Indoor stress beats: stronger aberration and instability.
			_set_post_param(mat, "scanline_strength", 0.07)
			_set_post_param(mat, "noise_strength", 0.03)
			_set_post_param(mat, "warp_strength", 0.00022)
			_set_post_param(mat, "bleed_strength", 0.0007)
			_set_post_param(mat, "vignette_strength", 0.34)
			_set_post_param(mat, "jitter_strength", 0.00024)
			_set_post_param(mat, "blackout_mix", 0.0)
		"panic":
			# Final scares: claustrophobic VHS crush without fully hiding the action.
			_set_post_param(mat, "scanline_strength", 0.11)
			_set_post_param(mat, "noise_strength", 0.06)
			_set_post_param(mat, "warp_strength", 0.00038)
			_set_post_param(mat, "bleed_strength", 0.0012)
			_set_post_param(mat, "vignette_strength", 0.58)
			_set_post_param(mat, "jitter_strength", 0.00052)
			_set_post_param(mat, "blackout_mix", 0.16)

func glitch_burst(duration := 0.35) -> void:
	set_tape_profile("spike")
	await get_tree().create_timer(duration).timeout
	set_tape_profile("mild")

func set_horror_post(active: bool) -> void:
	var mat := _post_fx.material as ShaderMaterial
	if mat == null:
		return
	_post_fx.visible = true
	if active:
		_set_post_param(mat, "blackout_mix", 0.82)
		_set_post_param(mat, "vignette_strength", 0.78)
		_set_post_param(mat, "noise_strength", 0.056)
		_set_post_param(mat, "scanline_strength", 0.086)
		_set_post_param(mat, "jitter_strength", 0.00038)
		_set_post_param(mat, "warp_strength", 0.00018)
		_set_post_param(mat, "bleed_strength", 0.00058)
	else:
		set_tape_profile("mild")

func _set_post_param(mat: ShaderMaterial, param: StringName, value: Variant) -> void:
	if mat == null:
		return
	var sh := mat.shader
	if sh == null:
		return
	for uniform in sh.get_shader_uniform_list():
		if StringName(uniform.name) == param:
			mat.set_shader_parameter(param, value)
			return

func play_blackout_sting() -> void:
	if _playback == null:
		return
	_push_tone(55.0, 0.22, 0.16)
	_push_tone(38.0, 0.18, 0.14)
	_push_tone(92.0, 0.08, 0.1)

func play_blackout_tick() -> void:
	if _playback == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_push_tone(70.0 + rng.randf_range(0.0, 40.0), 0.06 + rng.randf_range(0.0, 0.05), 0.11 + rng.randf_range(0.0, 0.06))
	if rng.randf() < 0.45:
		_push_tone(180.0 + rng.randf_range(0.0, 220.0), 0.02, 0.05)

func present_sequence(lines: Array, blocking := true) -> void:
	await _wait_for_ui_idle()
	_presenting_sequence = true
	_objective_wrap.visible = false
	_prompt.visible = false
	var use_blocking := blocking and not _force_auto_advance
	var root := _caption_root
	root.visible = true
	for line_data in lines:
		await _present_line(line_data, use_blocking, root, _caption_name, _caption_body)
		if use_blocking:
			await _wait_for_advance()
		else:
			await _hold_for(line_data.get("hold", 1.4))
	root.visible = false
	_presenting_sequence = false
	_update_hud_visibility()

func show_radio_lines(lines: Array) -> void:
	await _wait_for_ui_idle()
	_presenting_sequence = true
	_objective_wrap.visible = false
	_prompt.visible = false
	var root := _radio_root
	root.visible = true
	for line_data in lines:
		await _present_line(line_data, false, root, _radio_name, _radio_body)
		await _hold_for(line_data.get("hold", 1.4))
	root.visible = false
	_presenting_sequence = false
	_update_hud_visibility()

func play_door_chime() -> void:
	if _playback == null:
		return
	_push_tone(1046.0, 0.07, 0.09)
	_push_tone(1318.0, 0.09, 0.08)

func play_break_in_hit() -> void:
	if _playback == null:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_break_in_sfx_ms < 180:
		return
	_last_break_in_sfx_ms = now_ms
	_push_tone(92.0, 0.12, 0.16)
	_push_tone(68.0, 0.09, 0.18)
	_push_tone(124.0, 0.08, 0.12)

func play_glass_shatter() -> void:
	if _playback == null:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_glass_sfx_ms < 240:
		return
	_last_glass_sfx_ms = now_ms
	_push_tone(1880.0, 0.03, 0.08)
	_push_tone(1320.0, 0.03, 0.08)
	_push_tone(920.0, 0.04, 0.07)
	_push_tone(260.0, 0.07, 0.14)

func play_power_cut() -> void:
	if _playback == null:
		return
	_push_tone(120.0, 0.18, 0.14)
	_push_tone(76.0, 0.16, 0.12)

func play_footsteps() -> void:
	if _playback == null:
		return
	for _i in range(4):
		_push_tone(95.0, 0.045, 0.11)
		_push_tone(62.0, 0.03, 0.09)

func play_cough() -> void:
	if _playback == null:
		return
	_push_tone(210.0, 0.06, 0.13)
	_push_tone(120.0, 0.1, 0.18)
	_push_tone(85.0, 0.08, 0.14)

func _input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventMouseButton and event.pressed:
		pressed = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_E or event.keycode == KEY_SPACE:
			pressed = true
	elif event.is_action_pressed("ui_accept"):
		pressed = true
	if not pressed:
		return
	if _typing:
		_skip_type = true
	elif _waiting_advance:
		_advance_requested = true

func _present_line(line_data: Dictionary, blocking: bool, root: Control, name_label: Label, body_label: Label) -> void:
	var effect: String = line_data.get("effect", "normal")
	var bleep: String = line_data.get("bleep", "rook")
	var text: String = line_data.get("text", "")
	name_label.text = line_data.get("speaker", "")
	body_label.text = text
	body_label.visible_characters = 0
	_apply_label_style(name_label, effect, false)
	_apply_label_style(body_label, effect, false)
	_skip_type = false
	_typing = true
	await _animate_in(root)
	for i in range(text.length()):
		if _skip_type:
			body_label.visible_characters = -1
			break
		body_label.visible_characters = i + 1
		var next_char := text[i]
		if not next_char.strip_edges().is_empty():
			_emit_bleep(bleep)
		await get_tree().create_timer(line_data.get("speed", _type_delay(effect))).timeout
	_typing = false
	body_label.visible_characters = -1

func _wait_for_advance() -> void:
	_waiting_advance = true
	_advance_requested = false
	while not _advance_requested:
		await get_tree().process_frame
	_waiting_advance = false

func _hold_for(duration: float) -> void:
	var elapsed := 0.0
	while elapsed < duration:
		await get_tree().process_frame
		elapsed += get_process_delta_time()

func _wait_for_ui_idle() -> void:
	while _presenting_sequence or _presenting_notice:
		await get_tree().process_frame

func _apply_hud_layout() -> void:
	_objective_wrap.anchor_left = 0.5
	_objective_wrap.anchor_right = 0.5
	_objective_wrap.anchor_top = 1.0
	_objective_wrap.anchor_bottom = 1.0
	_objective_wrap.offset_left = -400.0
	_objective_wrap.offset_right = 400.0
	_objective_wrap.offset_top = -140.0
	_objective_wrap.offset_bottom = -44.0

	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size.x = 720
	_status.custom_minimum_size.x = 720

	_radio_root.anchor_left = 0.5
	_radio_root.anchor_right = 0.5
	_radio_root.anchor_top = 1.0
	_radio_root.anchor_bottom = 1.0
	_radio_root.offset_left = -460.0
	_radio_root.offset_right = 460.0
	_radio_root.offset_top = -250.0
	_radio_root.offset_bottom = -40.0

	_notice_layer.anchor_left = 0.5
	_notice_layer.anchor_right = 0.5
	_notice_layer.anchor_top = 1.0
	_notice_layer.anchor_bottom = 1.0
	_notice_layer.offset_left = -500.0
	_notice_layer.offset_right = 500.0
	_notice_layer.offset_top = -188.0
	_notice_layer.offset_bottom = -42.0

func _apply_caption_border_style() -> void:
	if _caption_border == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.01, 0.01, 0.3)
	sb.border_width_left = 2
	sb.border_width_top = 4
	sb.border_width_right = 2
	sb.border_width_bottom = 4
	sb.border_color = Color(0.95, 0.22, 0.18, 0.9)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	sb.shadow_size = 8
	sb.expand_margin_left = 2
	sb.expand_margin_top = 2
	sb.expand_margin_right = 2
	sb.expand_margin_bottom = 2
	_caption_border.add_theme_stylebox_override("panel", sb)

func _enforce_text_bounds() -> void:
	# Keep all text inside boxes across resolutions.
	_caption_root.clip_contents = true
	_radio_root.clip_contents = true
	_notice_layer.clip_contents = true
	_objective_wrap.clip_contents = true

	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_objective.clip_text = true
	_status.clip_text = true
	_prompt.clip_text = true
	_notice.clip_text = true
	_caption_name.clip_text = true
	_caption_body.clip_text = true
	_radio_name.clip_text = true
	_radio_body.clip_text = true

	# Slightly reduce oversized text to prevent panel overflow.
	_caption_body.add_theme_font_size_override("font_size", 30)
	_radio_body.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_font_size_override("font_size", 22)

func _apply_retro_font() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Courier New", "Lucida Console"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	for label in [_objective, _status, _prompt, _notice, _caption_name, _caption_body, _radio_name, _radio_body]:
		label.add_theme_font_override("font", font)

func _update_hud_visibility() -> void:
	var has_text := (not _objective.text.is_empty()) or (not _status.text.is_empty())
	# Keep objective/status visible during dialogue so players never lose track of goals.
	_objective_wrap.visible = _hud_enabled and has_text and (not _presenting_notice)

func _animate_in(root: Control) -> void:
	root.modulate = Color(1, 1, 1, 0)
	var base_y := root.position.y
	root.position.y = base_y + 12.0
	var tween := create_tween()
	tween.tween_property(root, "modulate", Color.WHITE, 0.2)
	tween.parallel().tween_property(root, "position:y", base_y, 0.2)
	await tween.finished

func _apply_label_style(label: Label, effect: String, center := false) -> void:
	label.horizontal_alignment = 1
	match effect:
		"corrupt":
			label.modulate = Color(1.0, 0.8, 0.78, 1)
		"memory":
			label.modulate = Color(0.79, 0.92, 1.0, 1)
		"tense":
			label.modulate = Color(1.0, 0.9, 0.82, 1)
		_:
			label.modulate = Color(0.97, 0.95, 0.91, 1)

func _type_delay(effect: String) -> float:
	match effect:
		"corrupt":
			return 0.018
		"memory":
			return 0.016
		"tense":
			return 0.015
		_:
			return 0.014

func _emit_bleep(profile: String) -> void:
	if _playback == null:
		return
	var frames := 280
	var mix_rate := _generator.mix_rate
	var freq := 560.0
	var gain := 0.04
	match profile:
		"rook":
			freq = 430.0
			gain = 0.045
		"customer":
			freq = 620.0
			gain = 0.038
		"radio":
			freq = 760.0
			gain = 0.032
		"corrupt":
			freq = 260.0
			gain = 0.06
	for i in range(frames):
		var env := 1.0 - float(i) / float(frames)
		var sample := sin(_bleep_phase) * gain * env
		if profile == "corrupt":
			sample += sin(_bleep_phase * 0.35) * gain * 0.55 * env
		_playback.push_frame(Vector2(sample, sample))
		_bleep_phase += TAU * freq / mix_rate

func _push_tone(freq: float, duration: float, gain: float) -> void:
	var frames := int(_generator.mix_rate * duration)
	for i in range(frames):
		var env := sin((float(i) / float(max(frames, 1))) * PI)
		var sample := sin(_bleep_phase) * gain * env
		_playback.push_frame(Vector2(sample, sample))
		_bleep_phase += TAU * freq / _generator.mix_rate
