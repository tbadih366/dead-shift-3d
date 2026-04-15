extends Node3D
## Opening chapter: cutscene, first task, first customer.

const NPC_SCENE := preload("res://scenes/npc_patrol.tscn")

enum Stage {
	OPENING,
	FIRST_TASK,
	CUSTOMER_ARRIVING,
	MEET_CUSTOMER,
	CUSTOMER_CUTSCENE,
	AFTER_CUSTOMER,
	STOCKROOM_HOOK,
	STOCKROOM_REVEAL,
	RETURN_TO_NORA,
}

@onready var _player = $Player
@onready var _dialogue: DialoguePanel = $DialogueLayer
@onready var _level = $LevelDressing

var _customer = null
var _stage := Stage.OPENING
var _busy := false
var _stockroom_pinged := false
var _stockroom_revealed := false

func _ready() -> void:
	_player.interact_pressed.connect(_on_interact_pressed)
	_player.capture_mouse()
	_player.set_can_move(false)
	_player.set_can_look(false)
	_player.show_injured_hand(true)
	_player.global_position = _level.intro_inside_marker.global_position
	_player.set_cutscene_look(0.0, deg_to_rad(-6.0), 0.0)
	_dialogue.set_tape_profile("intro")
	await _dialogue.fade_from_black(0.7)
	await _run_opening_cutscene()
	_begin_first_task()

func _process(_delta: float) -> void:
	if _busy:
		return
	match _stage:
		Stage.FIRST_TASK:
			_update_prompt(_level.stocking_marker.global_position, 1.5, "Restock burn-care rack")
		Stage.MEET_CUSTOMER:
			_update_prompt(_level.customer_target.global_position, 3.4, "Talk to Nora")
			_try_auto_talk_customer()
		Stage.AFTER_CUSTOMER:
			_update_prompt(_level.counter_marker.global_position, 1.45, "Grab trauma kit")
		Stage.STOCKROOM_HOOK, Stage.STOCKROOM_REVEAL:
			_update_prompt(_level.stockroom_marker.global_position, 1.45, "Check stock door")
		Stage.RETURN_TO_NORA:
			_update_prompt(_level.customer_target.global_position, 1.6, "Go back to Nora")
		_:
			_dialogue.set_prompt("")

func _on_interact_pressed() -> void:
	if _busy:
		return
	match _stage:
		Stage.FIRST_TASK:
			_handle_first_task()
		Stage.MEET_CUSTOMER:
			_handle_customer_cutscene()
		Stage.AFTER_CUSTOMER:
			_handle_after_customer()
		Stage.STOCKROOM_HOOK:
			_handle_stockroom_hook()
		Stage.STOCKROOM_REVEAL:
			_handle_stockroom_reveal()
		Stage.RETURN_TO_NORA:
			_handle_return_to_nora()

func _run_opening_cutscene() -> void:
	_busy = true
	var base_yaw: float = _player.rotation.y + PI
	_player.set_cutscene_look(base_yaw, deg_to_rad(-6.0), 0.0)
	await _animate_blood_drip(1.0, base_yaw)
	await _dialogue.show_notice("Blood drips from your hand onto the tile.", 1.25, "corrupt")
	await _animate_hand_focus(1.0, base_yaw)
	await _dialogue.present_sequence([
		_line("MISSED CALL // MAYA", "Rook. If that's your blood on my mat again, you're mopping before sunrise.", "memory", "radio"),
	], false)
	await _dialogue.present_sequence([
		_line("ROOK", "She can tell it's me from the limp.", "normal", "rook"),
		_line("ROOK", "Oh no.", "corrupt", "corrupt"),
		_line("ROOK", "Bandage's hot. Hand's gone numb in the fingers.", "corrupt", "corrupt"),
		_line("ROOK", "Unlock the door. Keep smiling. Sell people what they need.", "tense", "rook"),
		_line("ROOK", "That's the job until the job kills you.", "tense", "rook"),
	], true)
	await _dialogue.show_notice("Hide the hand. Open the store. Make it to morning.", 2.15, "tense")
	_busy = false

func _begin_first_task() -> void:
	_stage = Stage.FIRST_TASK
	_dialogue.show_hud(true)
	_dialogue.set_objective("Restock the burn-care rack")
	_dialogue.set_status("Look for the glowing marker by the front coolers")
	_dialogue.set_tape_profile("mild")
	_player.show_injured_hand(false)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.stocking_marker)

func _handle_first_task() -> void:
	if not _is_near(_level.stocking_marker.global_position, 2.1):
		return
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _dialogue.show_notice("You straighten the burn kits and saline pouches with one good hand.", 1.8, "normal")
	await _dialogue.present_sequence([
		_line("ROOK", "There. Good enough for somebody in a hurry.", "normal", "rook"),
	], false)
	await _customer_arrival_cutscene()
	_stage = Stage.CUSTOMER_ARRIVING
	_player.set_can_move(false)
	_player.set_can_look(false)
	await _spawn_customer("NORA", _level.customer_spawn_a.global_position, _level.customer_target.global_position, Color(0.24, 0.28, 0.34, 1), Color(0.76, 0.72, 0.68, 1))
	_stage = Stage.MEET_CUSTOMER
	_dialogue.set_objective("Meet the woman at the front counter")
	_dialogue.set_status("Go to the counter")
	_level.set_guide_target(_level.customer_target)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

func _handle_customer_cutscene() -> void:
	if not _is_near(_level.customer_target.global_position, 3.4):
		return
	_busy = true
	_stage = Stage.CUSTOMER_CUTSCENE
	_player.set_can_move(false)
	_player.set_can_look(false)
	_player.show_injured_hand(true)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	if _customer != null:
		_face_target(_customer.global_position, deg_to_rad(-3.0), 1.0)
	await _dialogue.present_sequence([
		_line("NORA", "Please tell me you're open.", "tense", "customer"),
		_line("ROOK", "I am if you're buying.", "normal", "rook"),
		_line("NORA", "My brother cooked both hands on a live wire. I need saline, burn cream, gauze. Anything clean.", "tense", "customer"),
		_line("ROOK", "All right. Put the panic down first. Then we count what I still have.", "normal", "rook"),
		_line("NORA", "You always this cold?", "tense", "customer"),
		_line("ROOK", "Only when I need my hands steady.", "normal", "rook"),
	], true)
	_dialogue.set_objective("Pull a trauma kit from under the counter")
	_dialogue.set_status("Look under the counter")
	_stage = Stage.AFTER_CUSTOMER
	_player.show_injured_hand(false)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.counter_marker)
	_busy = false

func _handle_after_customer() -> void:
	if not _is_near(_level.counter_marker.global_position, 2.0):
		return
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _dialogue.present_sequence([
		_line("ROOK", "Last ready-made trauma kit in the store.", "tense", "rook"),
		_line("NORA", "Then don't make me watch you change your mind.", "tense", "customer"),
		_line("ROOK", "Wasn't planning to.", "normal", "rook"),
	], false)
	_dialogue.play_break_in_hit()
	await _dialogue.show_notice("Something heavy SLAMS into the back door.", 1.8, "corrupt")
	await _dialogue.show_notice("Metal screams. Then a second hit, closer.", 1.35, "corrupt")
	_stage = Stage.STOCKROOM_HOOK
	_dialogue.set_objective("Check the stockroom door")
	_dialogue.set_status("Follow the marker into the back hall")
	_player.set_can_move(true)
	_level.set_guide_target(_level.stockroom_marker)
	_busy = false

func _handle_stockroom_hook() -> void:
	if _stockroom_pinged or not _is_near(_level.stockroom_marker.global_position, 2.0):
		return
	_stockroom_pinged = true
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _dialogue.glitch_burst(0.28)
	await _dialogue.present_sequence([
		_line("ROOK", "That wasn't the pipes.", "corrupt", "corrupt"),
		_line("NORA", "You got someone in back?", "tense", "customer"),
		_line("ROOK", "If I did, they weren't supposed to move.", "tense", "rook"),
	], true)
	_stage = Stage.STOCKROOM_REVEAL
	_dialogue.set_objective("Open the stockroom door")
	_dialogue.set_status("Press E at the handle")
	_player.set_can_move(true)
	_level.set_guide_target(_level.stockroom_marker)
	_busy = false

func _handle_stockroom_reveal() -> void:
	if _stockroom_revealed or not _is_near(_level.stockroom_marker.global_position, 2.0):
		return
	_stockroom_revealed = true
	_busy = true
	_player.set_can_move(false)
	_player.set_can_look(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _level.open_stockroom_door()
	await _level.pulse_lights()
	await _dialogue.glitch_burst(0.45)
	await _dialogue.present_sequence([
		_line("ROOK", "Come on. Open.", "tense", "rook"),
		_line("ROOK", "Latch slips. Something scraped this floor hard.", "corrupt", "corrupt"),
		_line("ROOK", "Cart's over. Window's cracked. Cold air all over the room.", "tense", "rook"),
		_line("ROOK", "Somebody came through here and didn't use the front door.", "corrupt", "corrupt"),
	], true)
	await _dialogue.show_notice("A cold draft crawls through the stockroom and the aisle lights dim.", 1.9, "memory")
	await _dialogue.show_radio_lines([
		_line("NORA", "Hey. You still alive back there?", "tense", "customer"),
	])
	_stage = Stage.RETURN_TO_NORA
	_dialogue.set_objective("Go back to Nora")
	_dialogue.set_status("Return to the front counter")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.customer_target)
	_busy = false

func _handle_return_to_nora() -> void:
	if not _is_near(_level.customer_target.global_position, 2.0):
		return
	_busy = true
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	await _dialogue.present_sequence([
		_line("NORA", "You look pale.", "tense", "customer"),
		_line("ROOK", "Back window's been forced. Somebody was in my stockroom.", "normal", "rook"),
		_line("NORA", "And you're still standing here selling bandages?", "tense", "customer"),
		_line("ROOK", "You need the kit. I need to know what walked off with my night.", "tense", "rook"),
		_line("NORA", "That wasn't just a walk-off. That was someone trying the door.", "tense", "customer"),
		_line("ROOK", "Then we lock up and make the next five minutes count.", "tense", "rook"),
	], true)
	await _dialogue.show_notice("CHAPTER 1 COMPLETE - THE KNOCKING DOESN'T STOP", 2.3, "tense")
	_dialogue.set_objective("Next: first supply choice, Nora's brother, and the truth in back")
	_dialogue.set_status("OPENING CHAPTER COMPLETE")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

func _spawn_customer(_display_name: String, spawn_pos: Vector3, target_pos: Vector3, body: Color, head: Color) -> void:
	if _customer != null:
		_customer.queue_free()
	var npc = NPC_SCENE.instantiate()
	add_child(npc)
	npc.position = spawn_pos
	npc.set_palette(body, head)
	_customer = npc
	await get_tree().process_frame
	npc.walk_to(target_pos)
	while is_instance_valid(npc) and npc.global_position.distance_to(target_pos) > 0.2:
		_face_target(_level.customer_spawn_a.global_position, deg_to_rad(-3.0), 0.16)
		await get_tree().process_frame
	await npc.arrived

func _try_auto_talk_customer() -> void:
	if _customer == null:
		return
	var to_customer: Vector3 = _customer.global_position - _player.global_position
	to_customer.y = 0.0
	var dist: float = to_customer.length()
	if dist > 4.2:
		return
	var facing: Vector3 = -_player.transform.basis.z
	facing.y = 0.0
	var look_dot: float = facing.normalized().dot(to_customer.normalized())
	if look_dot >= 0.82:
		_handle_customer_cutscene()

func _customer_arrival_cutscene() -> void:
	_player.set_can_look(false)
	await _level.open_front_door()
	_dialogue.play_door_chime()
	await _dialogue.show_notice("The door chime cuts through the store.", 1.4, "tense")
	var door_focus: Vector3 = _level.customer_spawn_a.global_position
	var elapsed := 0.0
	var duration := 0.95
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		_face_target(door_focus, deg_to_rad(-3.0), t)
		elapsed += get_process_delta_time()
		await get_tree().process_frame
	_face_target(door_focus, deg_to_rad(-3.0), 1.0)
	await _level.close_front_door()

func _update_prompt(target: Vector3, max_distance: float, text: String) -> void:
	var dist: float = _player.global_position.distance_to(target)
	if dist <= max_distance:
		_dialogue.set_prompt("Press E to %s" % text.to_lower())
	else:
		_dialogue.set_prompt("")

func _is_near(target: Vector3, max_distance: float) -> bool:
	return _player.global_position.distance_to(target) <= max_distance

func _face_target(target: Vector3, pitch: float, blend := 1.0) -> void:
	var to_target: Vector3 = target - _player.global_position
	to_target.y = 0.0
	if to_target.length() < 0.001:
		return
	var desired_yaw: float = atan2(-to_target.x, -to_target.z)
	var current_yaw: float = _player.rotation.y
	var mixed_yaw: float = lerp_angle(current_yaw, desired_yaw, clampf(blend, 0.0, 1.0))
	_player.set_cutscene_look(mixed_yaw, pitch, 0.0)

func _animate_run_in(start: Vector3, finish: Vector3, duration: float) -> void:
	var elapsed := 0.0
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 2.2)
		var stride := sin(t * TAU * 2.4)
		_player.global_position = start.lerp(finish, eased)
		_player.set_view_model_pose(
			Vector3(0.04 + stride * 0.004, -0.08 + abs(stride) * 0.004, -0.01),
			Vector3(stride * 0.008, 0.0, stride * 0.01)
		)
		_player.set_cutscene_look(0.0, deg_to_rad(2.0 + stride * 0.3), deg_to_rad(stride * 0.2))
		elapsed += get_process_delta_time()
		await get_tree().process_frame
	_player.global_position = finish
	_player.reset_view_model_pose()
	_player.set_cutscene_look(0.0, deg_to_rad(2.0), 0.0)

func _animate_hand_focus(duration: float, yaw_base := 0.0) -> void:
	var elapsed := 0.0
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var eased := sin(t * PI * 0.5)
		_player.set_view_model_pose(
			Vector3(0.02 + 0.02 * eased, -0.02 + 0.015 * eased, -0.14 - 0.05 * eased),
			Vector3(0.02 * eased, 0.0, -0.015 * eased)
		)
		_player.set_cutscene_look(yaw_base, deg_to_rad(8.0 + eased * 25.0), deg_to_rad(-eased * 0.4))
		elapsed += get_process_delta_time()
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	_player.reset_view_model_pose()
	_player.set_cutscene_look(yaw_base, deg_to_rad(2.0), 0.0)

func _animate_blood_drip(duration: float, yaw_base: float) -> void:
	var elapsed := 0.0
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var pulse := sin(t * PI * 4.0) * 0.006
		_player.set_view_model_pose(
			Vector3(0.04 + pulse, -0.03 - t * 0.03, -0.16 - t * 0.02),
			Vector3(0.03 + t * 0.01, 0.0, -0.02 - t * 0.012)
		)
		_player.set_cutscene_look(yaw_base, deg_to_rad(10.0 + t * 18.0), deg_to_rad(-0.12))
		elapsed += get_process_delta_time()
		await get_tree().process_frame

func _line(speaker: String, text: String, effect := "normal", bleep := "rook", hold := 1.25) -> Dictionary:
	return {
		"speaker": speaker,
		"text": text,
		"effect": effect,
		"bleep": bleep,
		"hold": hold,
	}
