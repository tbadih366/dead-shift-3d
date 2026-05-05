extends Node3D
## Opening chapter: cutscene, tasks, customer, break-in, three endings.

const NPC_SCENE := preload("res://scenes/npc_patrol.tscn")

enum Stage {
	OPENING,
	FIRST_TASK,
	PHONE_CALL,
	CUSTOMER_ARRIVING,
	MEET_CUSTOMER,
	CUSTOMER_CUTSCENE,
	AFTER_CUSTOMER,
	NORA_STORY,
	STOCKROOM_HOOK,
	STOCKROOM_REVEAL,
	STOCKROOM_SEARCH,
	RETURN_TO_NORA,
	LOCKDOWN_TALK,
	POWER_OUTAGE,
	ENDING_CHOICE,
	ENDING_A_BARRICADE,
	ENDING_B_HUNT,
	ENDING_C_RUN,
	ENDING_RESOLVED,
}

@onready var _player = $Player
@onready var _dialogue: DialoguePanel = $DialogueLayer
@onready var _level = $LevelDressing

var _customer = null
var _stage := Stage.OPENING
var _busy := false
var _restock_supply_taken := false
var _stockroom_pinged := false
var _stockroom_revealed := false
var _stockroom_searched := false
var _stockroom_clues_found := 0
var _lockdown_done := false
var _power_restored := false
var _breaker_steps_done := 0
var _sword_acquired := false

func _ready() -> void:
	_player.interact_pressed.connect(_on_interact_pressed)
	if _player.has_signal("sword_swung"):
		_player.sword_swung.connect(_on_sword_swung)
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
	# Hard safety: never leave player stuck in opening lock.
	_player.reset_view_model_pose()
	_player.set_camera_roll(0.0)
	_player.set_can_look(true)
	_player.set_can_move(true)

func _process(_delta: float) -> void:
	if _busy:
		return
	if not _sword_acquired and _level.sword_marker != null and _is_near(_level.sword_marker.global_position, 3.4):
		if _stage != Stage.ENDING_RESOLVED:
			_update_prompt(_level.sword_marker.global_position, 3.4, "Grab side sword (press E)")
			return
	match _stage:
		Stage.FIRST_TASK:
			if not _restock_supply_taken:
				_update_prompt(_level.stockroom_marker.global_position, 1.8, "Grab restock tote from stockroom")
			else:
				_update_prompt(_level.stocking_marker.global_position, 1.5, "Restock middle burn-care shelf")
		Stage.PHONE_CALL:
			pass
		Stage.CUSTOMER_ARRIVING:
			_update_prompt(_level.counter_marker.global_position, 2.2, "Get behind the counter")
			if _is_near(_level.counter_marker.global_position, 2.2):
				_start_customer_arrival_sequence()
		Stage.MEET_CUSTOMER:
			_update_prompt(_level.customer_target.global_position, 4.6, "Talk to Nora")
			_try_auto_talk_customer()
		Stage.AFTER_CUSTOMER:
			_update_prompt(_level.counter_marker.global_position, 1.8, "Grab trauma kit")
		Stage.NORA_STORY:
			_update_prompt(_level.customer_target.global_position, 2.4, "Talk to Nora")
		Stage.STOCKROOM_HOOK, Stage.STOCKROOM_REVEAL:
			_update_prompt(_level.stockroom_door_marker.global_position, 1.8, "Check stock door")
		Stage.STOCKROOM_SEARCH:
			var clue := _current_stockroom_clue_marker()
			if clue != null:
				_update_prompt(clue.global_position, 2.0, "Inspect clue %d/3" % (_stockroom_clues_found + 1))
		Stage.RETURN_TO_NORA:
			_update_prompt(_level.customer_target.global_position, 2.0, "Go back to Nora")
		Stage.LOCKDOWN_TALK:
			_update_prompt(_level.counter_marker.global_position, 2.0, "Lock the front door")
		Stage.POWER_OUTAGE:
			_update_prompt(_level.breaker_marker.global_position, 3.0, "Restore power at the breaker")
		Stage.ENDING_CHOICE:
			_update_ending_choice_prompt()
		_:
			_dialogue.set_prompt("")

func _on_interact_pressed() -> void:
	if _busy:
		return
	if await _try_pickup_sword():
		return
	match _stage:
		Stage.FIRST_TASK:
			_handle_first_task()
		Stage.MEET_CUSTOMER:
			_handle_customer_cutscene()
		Stage.AFTER_CUSTOMER:
			_handle_after_customer()
		Stage.NORA_STORY:
			_handle_nora_story()
		Stage.STOCKROOM_HOOK:
			_handle_stockroom_hook()
		Stage.STOCKROOM_REVEAL:
			_handle_stockroom_reveal()
		Stage.STOCKROOM_SEARCH:
			_handle_stockroom_search()
		Stage.RETURN_TO_NORA:
			_handle_return_to_nora()
		Stage.LOCKDOWN_TALK:
			_handle_lockdown()
		Stage.POWER_OUTAGE:
			_handle_power_outage()
		Stage.ENDING_CHOICE:
			await _handle_ending_choice()

# --- OPENING ---

func _run_opening_cutscene() -> void:
	_busy = true
	var base_yaw: float = _player.rotation.y
	_player.set_cutscene_look(base_yaw, deg_to_rad(-6.0), 0.0)
	_player.set_bandage_visible(false)
	_dialogue.play_cough()
	await _dialogue.show_notice("A raw bite mark burns across your hand.", 0.82, "corrupt")
	await _animate_hand_focus(1.0, base_yaw)
	_dialogue.play_cough()
	await _dialogue.show_notice("You wrap the hand tight with a fresh bandage.", 0.78, "tense")
	_player.set_bandage_visible(true)
	await _dialogue.present_sequence([
		_line("MISSED CALL // MAYA", "Rook. If that's your blood on my mat again, you're mopping before sunrise.", "memory", "radio"),
	], false)
	await _dialogue.present_sequence([
		_line("ROOK", "She can tell it's me from the limp.", "normal", "rook"),
		_line("ROOK", "Oh no.", "corrupt", "corrupt"),
		_line("ROOK", "Bandage's hot. Hand's gone numb in the fingers.", "corrupt", "corrupt"),
		_line("ROOK", "Unlock the door. Keep smiling. Sell people what they need.", "tense", "rook"),
		_line("ROOK", "That's the job until the job kills you.", "tense", "rook"),
	], false)
	await _dialogue.show_notice("Hide the hand. Open the store. Make it to morning.", 1.35, "tense")
	_player.reset_view_model_pose()
	_player.set_cutscene_look(base_yaw, deg_to_rad(2.0), 0.0)
	_busy = false

# --- FIRST TASK ---

func _begin_first_task() -> void:
	_stage = Stage.FIRST_TASK
	_dialogue.show_hud(true)
	_dialogue.set_objective("Restock the middle aisle shelf")
	_dialogue.set_status("Step 1/10 — grab supply tote from stockroom, then fill middle aisle shelf")
	_dialogue.set_tape_profile("mild")
	_player.show_injured_hand(false)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.stockroom_marker)

func _handle_first_task() -> void:
	if not _restock_supply_taken:
		if not _is_near(_level.stockroom_marker.global_position, 2.8):
			return
		_busy = true
		_player.set_can_move(false)
		_dialogue.set_prompt("")
		_level.clear_guide_target()
		await _dialogue.fade_to_black(0.35)
		await get_tree().create_timer(0.18).timeout
		await _level.pickup_restock_supply()
		await _dialogue.fade_from_black(0.4)
		await _dialogue.show_notice("You slip into the stockroom, grab a tote, and step back out.", 1.35, "tense")
		await _dialogue.show_notice("The back room is wrecked. Broken glass, damp footprints, cold air.", 1.45, "corrupt")
		_player.show_injured_hand(true)
		await _animate_supply_carry(1.05)
		_player.show_injured_hand(false)
		_player.reset_view_model_pose()
		await _dialogue.present_sequence([
			_line("ROOK", "Great. Back room smells like rust and wet cardboard.", "tense", "rook"),
			_line("ROOK", "Fill the middle aisle shelf and keep moving.", "normal", "rook"),
		], false)
		_restock_supply_taken = true
		_dialogue.set_objective("Restock the middle aisle shelf")
		_dialogue.set_status("Step 1/10 — fill the middle shelf from stockroom supply")
		_level.set_guide_target(_level.stocking_marker)
		_player.set_can_move(true)
		_busy = false
		return

	if not _is_near(_level.stocking_marker.global_position, 2.1):
		return
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	_level.restock_burn_care_display()
	await _dialogue.show_notice("You stock the middle aisle shelf from the tote.", 1.8, "normal")
	await _dialogue.present_sequence([
		_line("ROOK", "There. Shelf's actually stocked now.", "normal", "rook"),
		_line("ROOK", "If Maya asks, this is all we had left in back.", "normal", "rook"),
		_line("ROOK", "Nobody survives nights like this without improvising.", "memory", "rook"),
	], false)
	_stage = Stage.PHONE_CALL
	_dialogue.set_objective("Answer Maya's call")
	_dialogue.set_status("Step 2/10 — listen, then get behind the counter")
	await _run_phone_call()

# --- PHONE CALL FROM MAYA ---

func _run_phone_call() -> void:
	await _dialogue.show_notice("Your phone buzzes in your pocket.", 1.2, "tense")
	await _dialogue.show_notice("[INCOMING CALL: MAYA]\nYou thumb the screen. It answers.", 1.15, "memory")
	await _dialogue.show_radio_lines([
		_line("MAYA", "You there? Store lights are on. That's good.", "memory", "radio"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "Yeah. I'm here.", "normal", "rook"),
	], false)
	await _dialogue.show_radio_lines([
		_line("MAYA", "How's the hand?", "memory", "radio"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "It's fine.", "normal", "rook"),
	], false)
	await _dialogue.show_radio_lines([
		_line("MAYA", "Liar. Listen, I need you to stay till six. There's a delivery truck coming at four. Sign for it, stack it, secure the back wall panel. I know about that panel.", "memory", "radio"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "You know about the panel.", "tense", "rook"),
		_line("ROOK", "Of course she does. She knows everything that breaks in this place.", "normal", "rook"),
	], false)
	await _dialogue.show_radio_lines([
		_line("MAYA", "And Rook? If someone comes in looking rough — sell them what they need and let them leave. Don't be a hero.", "tense", "radio"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "When am I ever.", "normal", "rook"),
	], false)
	await _dialogue.show_notice("She hangs up. The store feels bigger now.", 1.6, "memory")
	await get_tree().create_timer(0.6).timeout
	await _dialogue.present_sequence([
		_line("ROOK", "Delivery at four. Secure the back panel. Don't be a hero.", "memory", "rook"),
		_line("ROOK", "Maya's rules. Simple enough if you don't think about why she made them.", "normal", "rook"),
	], false)
	await _dialogue.show_notice("The fluorescent tubes hum overhead. Outside, nothing moves.", 1.4, "tense")
	await _level.pulse_lights()
	await get_tree().create_timer(0.5).timeout
	_stage = Stage.CUSTOMER_ARRIVING
	_dialogue.set_objective("Get behind the counter")
	_dialogue.set_status("Step 3/10 — follow the beacon to the register")
	_level.set_guide_target(_level.counter_marker)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

func _start_customer_arrival_sequence() -> void:
	if _busy or _stage != Stage.CUSTOMER_ARRIVING:
		return
	_busy = true
	_player.set_can_move(false)
	_player.set_can_look(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _dialogue.show_notice("Door sensor chirps. Someone's coming in.", 1.2, "tense")
	await _customer_arrival_cutscene()
	await _spawn_customer("NORA", _level.customer_spawn_a.global_position, _level.customer_target.global_position, Color(0.24, 0.28, 0.34, 1), Color(0.76, 0.72, 0.68, 1))
	await _level.close_front_door()
	_dialogue.play_door_chime()
	_stage = Stage.MEET_CUSTOMER
	_dialogue.set_objective("Meet the woman at the front counter")
	_dialogue.set_status("Step 4/10 — look toward Nora; she'll talk when you face her")
	_level.set_guide_target(_level.customer_target)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

# --- CUSTOMER ---

func _handle_customer_cutscene() -> void:
	if not _is_near(_level.customer_target.global_position, 4.6):
		return
	_busy = true
	_stage = Stage.CUSTOMER_CUTSCENE
	_player.set_can_move(false)
	_player.set_can_look(false)
	_player.show_injured_hand(true)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	if _customer != null:
		var customer_face: Vector3 = _player.global_position
		customer_face.y = _customer.global_position.y
		_customer.look_at(customer_face, Vector3.UP)
		_face_target(_customer_focus_point(), deg_to_rad(-3.0), 1.0)
	await _dialogue.present_sequence([
		_line("NORA", "Please tell me you're open.", "tense", "customer"),
		_line("ROOK", "I am if you're buying.", "normal", "rook"),
		_line("NORA", "My brother cooked both hands on a live wire. I need saline, burn cream, gauze. Anything clean.", "tense", "customer"),
		_line("ROOK", "All right. Put the panic down first. Then we count what I still have.", "normal", "rook"),
		_line("NORA", "You always this cold?", "tense", "customer"),
		_line("ROOK", "Only when I need my hands steady.", "normal", "rook"),
	], true)
	_dialogue.set_objective("Grab the trauma kit from behind the counter")
	_dialogue.set_status("Step 5/10 — red kit behind counter; press E at register area")
	_stage = Stage.AFTER_CUSTOMER
	_player.show_injured_hand(false)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.counter_marker)
	_busy = false

# --- TRAUMA KIT ---

func _handle_after_customer() -> void:
	if not _is_near(_level.counter_marker.global_position, 2.0):
		return
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _level.pickup_trauma_kit()
	await _dialogue.present_sequence([
		_line("ROOK", "Last ready-made trauma kit. Heavy for its size.", "tense", "rook"),
		_line("ROOK", "Saline, three gauze rolls, burn gel, tape. Not much but it's clean.", "normal", "rook"),
	], false)
	await _dialogue.show_notice("You set the kit on the counter for Nora.", 1.4, "normal")
	await get_tree().create_timer(0.4).timeout
	await _dialogue.present_sequence([
		_line("ROOK", "That's the last clean kit. After this the shelf is bare.", "tense", "rook"),
		_line("ROOK", "Maya ordered a resupply last week. It hasn't arrived.", "normal", "rook"),
		_line("ROOK", "Nothing arrives on time anymore.", "memory", "rook"),
	], false)
	await _dialogue.show_notice("Nora is examining the contents. Her hands are shaking.", 1.4, "tense")
	_stage = Stage.NORA_STORY
	_dialogue.set_objective("Talk to Nora about her brother")
	_dialogue.set_status("Step 6/10 — Nora at counter; press E when close")
	_level.set_guide_target(_level.customer_target)
	_player.set_can_move(true)
	_busy = false

# --- NORA'S STORY ---

func _handle_nora_story() -> void:
	if not _is_near(_level.customer_target.global_position, 2.4):
		return
	_busy = true
	_player.set_can_move(false)
	_player.set_can_look(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	if _customer != null:
		var customer_face: Vector3 = _player.global_position
		customer_face.y = _customer.global_position.y
		_customer.look_at(customer_face, Vector3.UP)
		_face_target(_customer_focus_point(), deg_to_rad(-3.0), 1.0)
	await _dialogue.present_sequence([
		_line("NORA", "Thank you. I mean it.", "normal", "customer"),
		_line("ROOK", "Don't thank me yet. The burn gel in there might be six months past best.", "normal", "rook"),
		_line("NORA", "Better than nothing. He can't hold a glass right now. Can't feed himself.", "tense", "customer"),
		_line("ROOK", "What happened exactly?", "normal", "rook"),
		_line("NORA", "He was trying to fix the junction box in our building. Landlord won't send anyone. Power's been out for two days on our floor.", "tense", "customer"),
		_line("ROOK", "And he went in bare-handed.", "normal", "rook"),
		_line("NORA", "He thought the breaker was off. It wasn't.", "tense", "customer"),
		_line("ROOK", "Christ.", "corrupt", "corrupt"),
		_line("NORA", "I heard the sound from the hall. Like a cough from the wall.", "tense", "customer"),
	], true)
	await _dialogue.present_sequence([
		_line("ROOK", "You should take him to County General.", "normal", "rook"),
		_line("NORA", "County closed the burn ward last month. Nearest is St. Amos, forty minutes if the roads are clear.", "tense", "customer"),
		_line("ROOK", "Then go now. Don't wait for morning.", "tense", "rook"),
		_line("NORA", "I will. I just — I needed to know he'd survive the drive.", "tense", "customer"),
	], true)
	_dialogue.play_break_in_hit()
	await _dialogue.show_notice("Something heavy SLAMS into the back of the store.", 1.8, "corrupt")
	await get_tree().create_timer(0.4).timeout
	_dialogue.play_break_in_hit()
	await _dialogue.show_notice("A SECOND hit. Metal screaming against metal.", 1.5, "corrupt")
	_dialogue.play_glass_shatter()
	await _dialogue.show_notice("Glass pops from the stockroom back wall seam.", 1.3, "corrupt")
	await _dialogue.present_sequence([
		_line("NORA", "What the hell was that?", "tense", "customer"),
		_line("ROOK", "Stay here.", "tense", "rook"),
		_line("NORA", "Don't tell me to stay here like I'm a —", "tense", "customer"),
		_line("ROOK", "Stay. Here. I'll check the back.", "corrupt", "rook"),
	], true)
	_stage = Stage.STOCKROOM_HOOK
	_dialogue.set_objective("Check the stockroom door")
	_dialogue.set_status("Step 7/10 — back hall beacon; press E at the door")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.stockroom_door_marker)
	_busy = false

# --- STOCKROOM ---

func _handle_stockroom_hook() -> void:
	if _stockroom_pinged or not _is_near(_level.stockroom_door_marker.global_position, 2.6):
		return
	_stockroom_pinged = true
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _dialogue.glitch_burst(0.28)
	await _dialogue.present_sequence([
		_line("ROOK", "The handle is warm. That's wrong.", "corrupt", "corrupt"),
		_line("ROOK", "Stockroom has no heat. It's always cold back there.", "tense", "rook"),
		_line("ROOK", "Something on the other side. Breathing? No. Settling.", "corrupt", "corrupt"),
	], true)
	_stage = Stage.STOCKROOM_REVEAL
	_dialogue.set_objective("Open the stockroom door")
	_dialogue.set_status("Step 7/10 — press E at the handle")
	_player.set_can_move(true)
	_level.set_guide_target(_level.stockroom_door_marker)
	_busy = false

func _handle_stockroom_reveal() -> void:
	if _stockroom_revealed or not _is_near(_level.stockroom_door_marker.global_position, 2.6):
		return
	_stockroom_revealed = true
	_busy = true
	_player.set_can_move(false)
	_player.set_can_look(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _level.open_stockroom_door()
	await _level.pulse_lights()
	_face_target(_level.stock_clue_marker_a.global_position + Vector3(0.0, 1.2, 0.0), deg_to_rad(-2.0), 1.0)
	_dialogue.play_glass_shatter()
	await _scare_jolt(0.15)
	await _level.show_window_stalker(1.05)
	await _dialogue.show_notice("A face presses against the cracked stockroom back wall.", 1.35, "corrupt")
	# Immediate second pass to feel like an intentional jumpscare beat, not a one-frame pop.
	_dialogue.play_glass_shatter()
	await _scare_jolt(0.22)
	await _level.show_window_stalker(1.15)
	await _dialogue.show_notice("It drags across the frame, watching you, then drops out of sight.", 1.15, "corrupt")
	_dialogue.play_glass_shatter()
	await _scare_jolt(0.16)
	await _level.show_window_stalker(0.9)
	await _dialogue.show_notice("One last look from the back wall. Then nothing.", 1.0, "corrupt")
	await _dialogue.glitch_burst(0.45)
	await _dialogue.present_sequence([
		_line("ROOK", "Door's open.", "tense", "rook"),
		_line("ROOK", "Floor scraped. Cart tipped. Somebody rushed this.", "corrupt", "corrupt"),
	], false)
	await get_tree().create_timer(0.3).timeout
	_dialogue.play_footsteps()
	await _dialogue.show_notice("Your shoes crunch on broken glass.", 1.2, "corrupt")
	await _dialogue.present_sequence([
		_line("ROOK", "Back wall panel is blown inward. Fresh glass everywhere.", "tense", "rook"),
		_line("ROOK", "Cold air and wet footprints. Two sets. They're close.", "corrupt", "corrupt"),
		_line("ROOK", "The lockbox shelf is open. Chain's been cut.", "corrupt", "corrupt"),
		_line("ROOK", "Whoever did this knew exactly where to look.", "tense", "rook"),
	], true)
	await _dialogue.show_notice("A pipe groans somewhere in the ceiling. The emergency light flickers red.", 1.6, "corrupt")
	await _level.pulse_lights()
	_stage = Stage.STOCKROOM_SEARCH
	_stockroom_clues_found = 0
	_dialogue.set_objective("Search the stockroom for clues")
	_dialogue.set_status("Step 8/10 — find 3 clues; beacon moves to each marker")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_current_stockroom_clue_marker())
	_busy = false

func _handle_stockroom_search() -> void:
	if _stockroom_searched:
		return
	var clue := _current_stockroom_clue_marker()
	if clue == null or not _is_near(clue.global_position, 2.2):
		return
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	_stockroom_clues_found += 1
	match _stockroom_clues_found:
		1:
			await _dialogue.present_sequence([
				_line("ROOK", "Blood on the back wall seam. Not mine.", "corrupt", "corrupt"),
				_line("ROOK", "Glass points inward. They came in from outside.", "tense", "rook"),
			], false)
			_dialogue.play_footsteps()
			await _dialogue.show_notice("Faint footsteps echo outside the back wall.", 1.5, "tense")
		2:
			await _dialogue.present_sequence([
				_line("ROOK", "Two sets of boot prints in the dust. One came in, one went out.", "tense", "rook"),
				_line("ROOK", "Heavier prints headed toward the lockbox shelf.", "corrupt", "corrupt"),
			], false)
			_dialogue.play_glass_shatter()
			await _scare_jolt(0.18)
			await _level.show_window_stalker(0.75)
			await _dialogue.show_notice("A shape leans into the cracked wall seam and jerks back out.", 1.2, "corrupt")
		3:
			await _dialogue.present_sequence([
				_line("ROOK", "Cut chain. Empty mount. They took the morphine lockbox.", "corrupt", "corrupt"),
				_line("ROOK", "Maya's going to kill me. If whoever did this doesn't first.", "tense", "rook"),
			], false)
			_dialogue.play_glass_shatter()
			await _scare_jolt(0.24)
			await _level.show_window_stalker(0.9)
			await _dialogue.show_notice("It is back at the wall seam. Closer this time.", 1.0, "corrupt")
		_:
			pass

	if _stockroom_clues_found < 3:
		_dialogue.set_objective("Search the stockroom for clues")
		_dialogue.set_status("Step 8/10 — found %d/3 clues" % _stockroom_clues_found)
		_player.set_can_look(true)
		_player.set_can_move(true)
		_level.set_guide_target(_current_stockroom_clue_marker())
		_busy = false
		return

	_stockroom_searched = true
	await _dialogue.show_notice("A cold draft crawls through the stockroom. The aisle lights dim.", 1.9, "memory")
	_dialogue.play_power_cut()
	await _dialogue.glitch_burst(0.25)
	await _dialogue.show_radio_lines([
		_line("NORA", "Hey! You still alive back there?", "tense", "customer"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "Yeah. Coming.", "normal", "rook"),
		_line("ROOK", "No. Not coming. Deciding.", "corrupt", "corrupt"),
	], false)
	_stage = Stage.RETURN_TO_NORA
	_dialogue.set_objective("Go back to Nora")
	_dialogue.set_status("Step 9/10 — front counter; press E beside Nora")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.customer_target)
	_busy = false

func _current_stockroom_clue_marker() -> Node3D:
	match _stockroom_clues_found:
		0:
			return _level.stock_clue_marker_a
		1:
			return _level.stock_clue_marker_b
		2:
			return _level.stock_clue_marker_c
		_:
			return null

# --- RETURN & LOCKDOWN ---

func _handle_return_to_nora() -> void:
	if not _is_near(_level.customer_target.global_position, 2.0):
		return
	_busy = true
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	if _customer != null:
		var customer_face: Vector3 = _player.global_position
		customer_face.y = _customer.global_position.y
		_customer.look_at(customer_face, Vector3.UP)
		_face_target(_customer_focus_point(), deg_to_rad(-3.0), 1.0)
	await _dialogue.present_sequence([
		_line("NORA", "You look pale.", "tense", "customer"),
		_line("ROOK", "Back wall panel's been forced open. Someone broke in through the stockroom.", "normal", "rook"),
		_line("NORA", "Broke in? While we're standing here?", "tense", "customer"),
		_line("ROOK", "While I was out front talking to you. They knew the layout.", "tense", "rook"),
		_line("NORA", "What did they take?", "tense", "customer"),
		_line("ROOK", "Morphine. The whole supply.", "corrupt", "rook"),
		_line("NORA", "Jesus. Are they still in the building?", "tense", "customer"),
		_line("ROOK", "Boot prints say they left. But the prints were fresh.", "tense", "rook"),
		_line("NORA", "So they could come back.", "tense", "customer"),
		_line("ROOK", "Yeah.", "corrupt", "corrupt"),
	], true)
	await _dialogue.show_notice("The fluorescent lights flicker. Outside, nothing moves.", 1.6, "tense")
	await _level.pulse_lights()
	await get_tree().create_timer(0.5).timeout
	_dialogue.play_footsteps()
	await _dialogue.show_notice("Something scrapes along the outside wall. Then stops.", 1.4, "corrupt")
	await _dialogue.present_sequence([
		_line("NORA", "Did you hear that?", "tense", "customer"),
		_line("ROOK", "Yeah.", "tense", "rook"),
	], false)
	await get_tree().create_timer(0.3).timeout
	await _level.show_outside_watcher(0.7)
	await _dialogue.show_notice("A shadow crosses the front glass.", 1.2, "corrupt")
	await _dialogue.present_sequence([
		_line("NORA", "They're still out there.", "tense", "customer"),
		_line("ROOK", "They never left.", "corrupt", "corrupt"),
		_line("NORA", "What do we do?", "tense", "customer"),
		_line("ROOK", "We have options. None of them good.", "tense", "rook"),
		_line("NORA", "Give me the bad options then.", "tense", "customer"),
	], true)
	_stage = Stage.LOCKDOWN_TALK
	_dialogue.set_objective("Lock the front door")
	_dialogue.set_status("Step 9/10 — register area; press E to throw the deadbolt")
	_level.set_guide_target(_level.counter_marker)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

func _handle_lockdown() -> void:
	if _lockdown_done or not _is_near(_level.counter_marker.global_position, 2.0):
		return
	_lockdown_done = true
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _dialogue.show_notice("You flip the deadbolt on the front door.", 1.2, "normal")
	await _level.close_front_door()
	_dialogue.play_door_chime()
	await _dialogue.present_sequence([
		_line("ROOK", "Door's locked. That buys us maybe ten minutes if they come back hard.", "tense", "rook"),
		_line("ROOK", "Three ways this goes.", "tense", "rook"),
		_line("ROOK", "One — we barricade here and wait for morning. Safe but trapped.", "normal", "rook"),
		_line("ROOK", "Two — I go back into the stockroom and follow those boot prints. Find out who we're dealing with.", "corrupt", "rook"),
		_line("ROOK", "Three — we take your brother's kit and run. Street. Car. Gone.", "memory", "rook"),
	], true)
	await _dialogue.present_sequence([
		_line("NORA", "What do you want to do?", "tense", "customer"),
		_line("ROOK", "I want to go home. That's not one of the options.", "normal", "rook"),
	], true)
	_dialogue.play_power_cut()
	_level.set_power_blackout(true)
	await _dialogue.show_notice("Everything cuts out.", 0.9, "corrupt")
	await _dialogue.glitch_burst(0.24)
	await _dialogue.show_notice("A shape rushes your face out of the dark.", 0.72, "corrupt")
	await _scare_jolt(0.34)
	await _dialogue.glitch_burst(0.35)
	await _dialogue.show_notice("The store drops into black silence.", 1.2, "corrupt")
	await get_tree().create_timer(0.4).timeout
	await _dialogue.show_radio_lines([
		_line("NORA", "Rook?", "tense", "customer"),
	])
	await get_tree().create_timer(0.3).timeout
	await _dialogue.show_radio_lines([
		_line("NORA", "Rook, where are you?!", "tense", "customer"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "I'm here. Stay by the counter.", "tense", "rook"),
		_line("ROOK", "Don't move. I need to find the breaker.", "tense", "rook"),
	], false)
	# Hard blackout jumpscare beat: force the player to the front glass and hit with
	# watcher + impact + glitch in quick succession.
	_face_target(_level.ending_choice_exit.global_position + Vector3(0.0, 1.3, 1.0), deg_to_rad(-1.5), 1.0)
	_dialogue.play_glass_shatter()
	await _scare_jolt(0.22)
	await _level.show_outside_watcher(1.18)
	await _dialogue.show_notice("It stops at the front glass. Looking straight at you.", 1.2, "corrupt")
	_dialogue.play_break_in_hit()
	await _dialogue.glitch_burst(0.48)
	await _scare_jolt(0.28)
	await _dialogue.show_notice("Then it's gone. Like it was never there.", 0.95, "corrupt")
	_dialogue.play_footsteps()
	await _dialogue.show_notice("Fast footsteps scrape outside the stockroom wall.", 1.4, "corrupt")
	await _level.show_outside_watcher(0.9)
	await _dialogue.show_notice("A silhouette crosses the front windows.", 1.05, "corrupt")
	_dialogue.play_break_in_hit()
	await _scare_jolt(0.15)
	await _dialogue.show_notice("BANG. Something hits the back door.", 1.0, "corrupt")
	await _dialogue.present_sequence([
		_line("ROOK", "They're testing the exits. We're running out of time.", "corrupt", "corrupt"),
	], false)
	_stage = Stage.POWER_OUTAGE
	_breaker_steps_done = 0
	_dialogue.set_objective("Restore the power")
	_dialogue.set_status("Step 10/10 — reset breaker switches (0/3)")
	await _dialogue.show_notice("Follow the red marker beacon to the breaker panel.", 1.25, "tense")
	_level.set_guide_target(_level.breaker_marker)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

func _handle_power_outage() -> void:
	if _power_restored or not _is_near(_level.breaker_marker.global_position, 2.5):
		return
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	var remaining := 0
	if _level.has_method("advance_breaker_reset_step"):
		remaining = _level.advance_breaker_reset_step()
	_breaker_steps_done = 3 - remaining
	_dialogue.set_status("Step 10/10 — reset breaker switches (%d/3)" % _breaker_steps_done)
	if remaining > 0:
		await _dialogue.show_notice("You flip switch %d/3. Two more clicks in the panel." % _breaker_steps_done, 1.0, "tense")
		_player.set_can_move(true)
		_busy = false
		return
	_power_restored = true
	_level.clear_guide_target()
	await _dialogue.show_notice("Final switch snaps up. Power relays thud in the wall.", 1.25, "tense")
	_level.set_power_blackout(false)
	await _level.pulse_lights()
	await _dialogue.show_notice("The lights stutter back on. Harsh. Buzzing.", 1.4, "tense")
	_dialogue.set_horror_post(true)
	_dialogue.play_blackout_sting()
	await _dialogue.show_notice("Power SURGES. The room drops dark for a heartbeat.", 0.78, "corrupt")
	await _scare_jolt(0.24)
	await _level.show_outside_watcher(1.22)
	_dialogue.play_glass_shatter()
	await _dialogue.show_notice("A face slams up against the front glass in the dark.", 0.88, "corrupt")
	_dialogue.set_horror_post(false)
	_dialogue.play_break_in_hit()
	await _scare_jolt(0.12)
	await _dialogue.show_notice("A bang at the back door. Then silence.", 1.3, "corrupt")
	await get_tree().create_timer(0.4).timeout
	await _dialogue.present_sequence([
		_line("ROOK", "Lights are on. That means they can see us.", "corrupt", "corrupt"),
		_line("ROOK", "But we can see them too.", "tense", "rook"),
	], false)
	await _dialogue.show_radio_lines([
		_line("NORA", "Please tell me that was you.", "tense", "customer"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "It was me. Power's back.", "normal", "rook"),
		_line("NORA", "Thank God. Now what?", "tense", "customer"),
		_line("ROOK", "No more options. We run now.", "tense", "rook"),
		_line("ROOK", "Front door. Stay on me.", "memory", "rook"),
	], true)
	await _dialogue.show_notice("The store feels smaller now. Every shadow has weight.", 1.8, "tense")
	await get_tree().create_timer(0.3).timeout
	await _dialogue.show_notice("RUN. NOW.", 0.9, "corrupt")
	_level.set_ending_choice_hints_visible(false)
	await _resolve_ending_run()
	return

# --- ENDING CHOICE ---

const ENDING_CHOICE_RADIUS := 2.2
const _ENDING_BARRICADE := 0
const _ENDING_HUNT := 1
const _ENDING_RUN := 2

func _nearest_ending_choice() -> int:
	var p: Vector3 = _player.global_position
	var entries: Array[Array] = [
		[p.distance_to(_level.ending_choice_counter.global_position), _ENDING_BARRICADE],
		[p.distance_to(_level.ending_choice_stockroom.global_position), _ENDING_HUNT],
		[p.distance_to(_level.ending_choice_exit.global_position), _ENDING_RUN],
	]
	var close: Array[Array] = []
	for e in entries:
		if float(e[0]) <= ENDING_CHOICE_RADIUS:
			close.append(e)
	if close.is_empty():
		return -1
	close.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return int(close[0][1])

func _update_ending_choice_prompt() -> void:
	match _nearest_ending_choice():
		_ENDING_BARRICADE:
			_dialogue.set_prompt("Press E — Barricade")
		_ENDING_HUNT:
			_dialogue.set_prompt("Press E — Hunt")
		_ENDING_RUN:
			_dialogue.set_prompt("Press E — Run")
		_:
			_dialogue.set_prompt("Orange: barricade • Blue: hunt • Green: run — stand on a tile, press E")

func _handle_ending_choice() -> void:
	var choice := _nearest_ending_choice()
	if choice < 0:
		return
	_busy = true
	_dialogue.set_prompt("")
	_level.set_ending_choice_hints_visible(false)
	_level.clear_guide_target()
	_dialogue.set_force_auto_advance(true)
	match choice:
		_ENDING_BARRICADE:
			await _resolve_ending_barricade()
		_ENDING_HUNT:
			await _resolve_ending_hunt()
		_ENDING_RUN:
			await _resolve_ending_run()

# --- ENDING A: BARRICADE ---

func _resolve_ending_barricade() -> void:
	_busy = true
	_stage = Stage.ENDING_A_BARRICADE
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	_dialogue.set_tape_profile("intro")

	# --- Decision ---
	await _dialogue.present_sequence([
		_line("ROOK", "We barricade. Stack the shelving against the back. Block the stockroom door.", "tense", "rook"),
		_line("NORA", "And then what?", "tense", "customer"),
		_line("ROOK", "We wait. Six AM, Maya's truck arrives. Daylight. Witnesses.", "normal", "rook"),
		_line("NORA", "That's four hours.", "tense", "customer"),
		_line("ROOK", "I've worked worse shifts.", "normal", "rook"),
	], true)

	# --- Building the barricade ---
	await _dialogue.show_notice("You drag the stockroom cart against the back door.", 1.4, "normal")
	_dialogue.play_break_in_hit()
	await get_tree().create_timer(0.3).timeout
	await _dialogue.show_notice("Metal screeches against tile. The cart is heavier than it looks.", 1.2, "tense")
	await _dialogue.show_notice("Nora stacks crates behind it without being asked.", 1.4, "normal")
	await get_tree().create_timer(0.3).timeout
	await _dialogue.present_sequence([
		_line("ROOK", "Good. Push the second shelf sideways. Against the door frame.", "tense", "rook"),
		_line("NORA", "Done. What about that back wall seam?", "tense", "customer"),
		_line("ROOK", "Too tight to crawl clean. We block what we can.", "normal", "rook"),
	], false)
	await _dialogue.show_notice("The barricade isn't pretty but it's solid.", 1.4, "normal")

	# --- The wait begins ---
	await _dialogue.fade_to_black(0.6)
	await get_tree().create_timer(0.6).timeout
	await _dialogue.show_notice("2:14 AM", 1.4, "memory")
	await _dialogue.fade_from_black(0.6)
	await _level.pulse_lights()
	await _dialogue.present_sequence([
		_line("NORA", "You do this a lot? Stay in places that want to eat you?", "tense", "customer"),
		_line("ROOK", "Every night.", "normal", "rook"),
		_line("NORA", "Then you're either brave or broken.", "memory", "customer"),
		_line("ROOK", "Little of both.", "normal", "rook"),
	], true)
	await _dialogue.present_sequence([
		_line("NORA", "What happened to your hand?", "tense", "customer"),
		_line("ROOK", "Dog bite.", "normal", "rook"),
		_line("NORA", "That's not a dog bite.", "tense", "customer"),
		_line("ROOK", "No. It's not.", "corrupt", "rook"),
	], true)
	await _dialogue.show_notice("You don't explain. She doesn't push.", 1.4, "memory")

	# --- 3:47 AM ---
	await _dialogue.fade_to_black(0.5)
	await get_tree().create_timer(0.5).timeout
	await _dialogue.show_notice("3:47 AM", 1.4, "memory")
	await _dialogue.fade_from_black(0.5)
	_dialogue.play_footsteps()
	await _dialogue.show_notice("A scraping sound from the back wall.", 1.4, "corrupt")
	await _dialogue.glitch_burst(0.3)
	_dialogue.play_break_in_hit()
	await _scare_jolt(0.18)
	await _dialogue.show_notice("Something HEAVY pushes against the barricade.", 1.2, "corrupt")
	await _dialogue.present_sequence([
		_line("ROOK", "They're testing the barricade.", "corrupt", "corrupt"),
		_line("NORA", "It's holding.", "tense", "customer"),
		_line("ROOK", "For now.", "corrupt", "rook"),
	], true)
	await _level.show_window_stalker(0.75)
	await _dialogue.show_notice("A face appears at the stockroom wall seam. Watching.", 1.2, "corrupt")
	await _dialogue.present_sequence([
		_line("ROOK", "Don't look at that seam.", "corrupt", "corrupt"),
		_line("NORA", "Why?", "tense", "customer"),
		_line("ROOK", "Because if you look, they know you're afraid.", "tense", "rook"),
	], false)
	_dialogue.play_break_in_hit()
	await _scare_jolt(0.15)
	await _dialogue.show_notice("Another hit. The crates shift an inch.", 1.2, "corrupt")
	await _dialogue.present_sequence([
		_line("ROOK", "Hold the shelf.", "tense", "rook"),
		_line("NORA", "I am holding it!", "tense", "customer"),
	], false)
	await get_tree().create_timer(0.6).timeout
	await _dialogue.show_notice("Silence. They stopped.", 1.2, "tense")
	await _dialogue.present_sequence([
		_line("NORA", "Did they give up?", "tense", "customer"),
		_line("ROOK", "No. They're deciding if we're worth the effort.", "corrupt", "rook"),
	], true)

	# --- 4:12 AM ---
	await _dialogue.fade_to_black(0.5)
	await get_tree().create_timer(0.5).timeout
	await _dialogue.show_notice("4:12 AM", 1.4, "memory")
	await _dialogue.fade_from_black(0.5)
	await _dialogue.show_notice("The sounds have stopped. The store goes quiet.", 1.6, "memory")
	await _dialogue.present_sequence([
		_line("ROOK", "Haven't heard anything for twenty minutes.", "tense", "rook"),
		_line("NORA", "Is it over?", "tense", "customer"),
		_line("ROOK", "The night shift is never over. It just changes shape.", "memory", "rook"),
	], true)
	await _dialogue.show_notice("Nora sits on the floor, back against the counter. You stay standing.", 1.6, "memory")
	await _dialogue.present_sequence([
		_line("NORA", "Tell me something. Anything. I can't sit here in the quiet.", "memory", "customer"),
		_line("ROOK", "I used to work mornings. Deli counter two blocks south.", "memory", "rook"),
		_line("NORA", "What happened?", "memory", "customer"),
		_line("ROOK", "It burned down. I needed a job. Maya needed someone who didn't ask questions.", "memory", "rook"),
		_line("NORA", "Do you ever ask questions?", "memory", "customer"),
		_line("ROOK", "Every night. Never out loud.", "memory", "rook"),
	], true)

	# --- 5:20 AM ---
	await _dialogue.fade_to_black(0.5)
	await get_tree().create_timer(0.5).timeout
	await _dialogue.show_notice("5:20 AM", 1.4, "memory")
	await _dialogue.fade_from_black(0.5)
	await _dialogue.present_sequence([
		_line("NORA", "You're bleeding again.", "tense", "customer"),
		_line("ROOK", "I know.", "normal", "rook"),
		_line("NORA", "There's still gauze in that kit. Let me.", "memory", "customer"),
		_line("ROOK", "You came in here for your brother. Not for me.", "normal", "rook"),
		_line("NORA", "And now I'm here for both of you. Hold still.", "memory", "customer"),
	], true)
	_player.show_injured_hand(true)
	await _animate_hand_focus(1.5)
	await _dialogue.show_notice("She wraps your hand. Careful. Steady. Not afraid.", 2.0, "memory")
	await _dialogue.show_notice("Her fingers are warm against the gauze.", 1.4, "memory")
	_player.show_injured_hand(false)
	_player.reset_view_model_pose()
	await _dialogue.present_sequence([
		_line("ROOK", "Thank you.", "normal", "rook"),
		_line("NORA", "Don't thank me. Thank Maya for stocking clean gauze.", "memory", "customer"),
		_line("ROOK", "She doesn't stock it for me.", "normal", "rook"),
		_line("NORA", "Maybe she should.", "memory", "customer"),
	], true)

	# --- 5:58 AM - Dawn ---
	await _dialogue.fade_to_black(0.6)
	await get_tree().create_timer(0.6).timeout
	await _dialogue.show_notice("5:58 AM", 1.6, "memory")
	await _dialogue.fade_from_black(0.8)
	await _level.pulse_lights()
	await _dialogue.show_notice("Headlights sweep across the parking lot.", 1.8, "memory")
	await _dialogue.present_sequence([
		_line("ROOK", "That's Maya's truck.", "normal", "rook"),
		_line("NORA", "We made it?", "tense", "customer"),
		_line("ROOK", "We made it.", "normal", "rook"),
	], true)
	await _dialogue.show_notice("Something you haven't felt in a long time: relief.", 1.8, "memory")
	await _dialogue.present_sequence([
		_line("NORA", "I need to go. Eli's waiting.", "tense", "customer"),
		_line("ROOK", "Go. Take the kit. And take the side streets — they're faster this hour.", "normal", "rook"),
		_line("NORA", "You know the roads?", "memory", "customer"),
		_line("ROOK", "I know everything about this neighborhood. It's all I have.", "memory", "rook"),
	], true)
	await _dialogue.show_notice("She pauses at the door. Turns back one last time.", 1.6, "memory")
	await _dialogue.present_sequence([
		_line("NORA", "Rook.", "memory", "customer"),
		_line("ROOK", "Yeah.", "normal", "rook"),
		_line("NORA", "The hand. Get it looked at. For real.", "memory", "customer"),
		_line("ROOK", "I will.", "normal", "rook"),
		_line("NORA", "Liar.", "memory", "customer"),
		_line("ROOK", "...", "normal", "rook"),
		_line("ROOK", "Yeah.", "memory", "rook"),
	], true)
	await _dialogue.show_notice("The door chime sounds. She's gone.", 1.4, "memory")
	_dialogue.play_door_chime()
	await get_tree().create_timer(0.5).timeout
	await _dialogue.show_notice("Morning light edges through the storefront glass.", 1.8, "memory")
	await _dialogue.show_notice("The shelves are still standing. The barricade held.", 1.6, "memory")
	await _dialogue.present_sequence([
		_line("ROOK", "Shift's over.", "normal", "rook"),
		_line("ROOK", "But you already knew that.", "memory", "rook"),
	], false)
	await _ending_cinematic("ENDING A: HOLD THE LINE",
		"Rook survived the night. The morphine is still gone.\nBut the door held. And sometimes that's all you get.",
		"ENDING A — HOLD THE LINE")

# --- ENDING B: HUNT ---

func _resolve_ending_hunt() -> void:
	_busy = true
	_stage = Stage.ENDING_B_HUNT
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	_dialogue.set_tape_profile("spike")

	# --- Decision ---
	await _dialogue.present_sequence([
		_line("ROOK", "I'm going back in. Whoever took from me left a trail.", "corrupt", "corrupt"),
		_line("NORA", "You're insane.", "tense", "customer"),
		_line("ROOK", "Maybe. But I'm not letting someone walk out of my store with hospital-grade morphine and come back for more.", "tense", "rook"),
		_line("NORA", "Then I'm calling the police.", "tense", "customer"),
		_line("ROOK", "No signal in here. Try outside. And lock the front door behind me.", "corrupt", "rook"),
	], true)

	# --- Into the stockroom ---
	await _dialogue.fade_to_black(0.4)
	await get_tree().create_timer(0.3).timeout
	await _dialogue.fade_from_black(0.4)
	await _dialogue.show_notice("You step back into the stockroom. The cold air hits you.", 1.4, "corrupt")
	await _dialogue.glitch_burst(0.35)
	_dialogue.play_footsteps()
	await _dialogue.present_sequence([
		_line("ROOK", "Boot prints. Two sets. They went out through the back service door.", "corrupt", "corrupt"),
		_line("ROOK", "Glass on the outside. They broke in from the alley.", "tense", "rook"),
		_line("ROOK", "Fresh scrape marks on the dumpster. They used it as a step.", "corrupt", "corrupt"),
	], false)
	await _dialogue.show_notice("The back service door hangs open to the alley. Rain is coming in.", 1.4, "tense")
	await _dialogue.present_sequence([
		_line("ROOK", "I could just close that service door. Board it up. Wait for Maya.", "normal", "rook"),
		_line("ROOK", "But they'll come back. People who steal morphine always come back.", "corrupt", "corrupt"),
	], false)

	# --- Climbing out ---
	await _dialogue.show_notice("You grip the service door frame with your bad hand.", 1.4, "tense")
	_player.show_injured_hand(true)
	await _animate_hand_focus(1.0)
	await _dialogue.show_notice("Pain. Bright and hot. You climb anyway.", 1.2, "corrupt")
	_player.show_injured_hand(false)
	_player.reset_view_model_pose()
	await _dialogue.fade_to_black(0.4)
	await get_tree().create_timer(0.3).timeout
	await _dialogue.fade_from_black(0.5)
	await _dialogue.show_notice("The back alley. 2 AM. Rain and rust.", 1.4, "corrupt")

	# --- The alley ---
	await _dialogue.present_sequence([
		_line("ROOK", "Night air. Wet asphalt. The smell of rust and rain.", "tense", "rook"),
		_line("ROOK", "Boot prints in the puddles. Two sets heading east.", "corrupt", "corrupt"),
	], false)
	await _dialogue.glitch_burst(0.25)
	_dialogue.play_footsteps()
	await _dialogue.show_notice("Footsteps ahead. Around the dumpsters.", 1.2, "corrupt")
	await _dialogue.present_sequence([
		_line("ROOK", "There. Two figures at the end of the alley.", "corrupt", "corrupt"),
		_line("ROOK", "They see me.", "corrupt", "corrupt"),
	], false)
	await _scare_jolt(0.15)
	await _dialogue.show_notice("One of them drops a bag. A lockbox clatters onto wet concrete.", 1.4, "tense")
	await _dialogue.present_sequence([
		_line("ROOK", "They run.", "corrupt", "corrupt"),
	], false)
	await get_tree().create_timer(0.4).timeout
	await _dialogue.present_sequence([
		_line("ROOK", "I don't chase.", "normal", "rook"),
		_line("ROOK", "I've chased people before. It never ends well for either side.", "memory", "rook"),
		_line("ROOK", "I pick up the box.", "normal", "rook"),
	], false)
	await _dialogue.show_notice("The morphine lockbox. Every vial intact. Heavy in your hands.", 1.6, "tense")
	await _dialogue.present_sequence([
		_line("ROOK", "They packed it in a gym bag. Amateur hour.", "corrupt", "corrupt"),
		_line("ROOK", "Junkies, probably. Desperate ones.", "tense", "rook"),
		_line("ROOK", "I almost feel sorry for them. Almost.", "corrupt", "rook"),
	], false)

	# --- Back inside ---
	await _dialogue.show_notice("Rain soaks through your shirt as you climb back inside.", 1.4, "tense")
	await _dialogue.fade_to_black(0.4)
	await get_tree().create_timer(0.3).timeout
	await _dialogue.fade_from_black(0.4)
	await _dialogue.show_notice("Nora is standing in the stockroom doorway.", 1.4, "tense")
	await _dialogue.present_sequence([
		_line("NORA", "You found it?", "tense", "customer"),
		_line("ROOK", "They dropped it when they saw me.", "normal", "rook"),
		_line("NORA", "You could have been killed.", "tense", "customer"),
		_line("ROOK", "Could have been. Wasn't.", "normal", "rook"),
		_line("NORA", "That's not comforting.", "tense", "customer"),
		_line("ROOK", "It wasn't meant to be.", "corrupt", "rook"),
	], true)

	# --- Aftermath ---
	await _dialogue.present_sequence([
		_line("ROOK", "Take the trauma kit. Go to your brother.", "normal", "rook"),
		_line("NORA", "What about you?", "memory", "customer"),
		_line("ROOK", "I'll lock the morphine in the back office. File a report in the morning.", "normal", "rook"),
		_line("NORA", "You're not calling the police now?", "tense", "customer"),
		_line("ROOK", "Cops in this neighborhood at two AM? They'll search me before they search for the thieves.", "corrupt", "rook"),
		_line("NORA", "That's... bleak.", "memory", "customer"),
		_line("ROOK", "That's Tuesday.", "normal", "rook"),
	], true)
	await _dialogue.show_notice("Nora takes the kit. Pauses at the stockroom door.", 1.4, "memory")
	await _dialogue.present_sequence([
		_line("NORA", "What happened to your hand?", "tense", "customer"),
		_line("ROOK", "Long story.", "normal", "rook"),
		_line("NORA", "I've got time.", "memory", "customer"),
		_line("ROOK", "No you don't. Your brother's waiting.", "normal", "rook"),
	], true)
	await _dialogue.show_notice("She looks like she wants to argue. She doesn't.", 1.4, "memory")
	await _dialogue.present_sequence([
		_line("NORA", "Rook? You're not a bad person. Don't let this place make you think you are.", "memory", "customer"),
		_line("ROOK", "...", "normal", "rook"),
		_line("ROOK", "Get home safe, Nora.", "memory", "rook"),
	], true)
	_dialogue.play_door_chime()
	await _dialogue.show_notice("The door chime sounds. Then silence.", 1.4, "memory")
	await get_tree().create_timer(0.5).timeout
	await _dialogue.show_notice("You lock the morphine box in the office drawer.", 1.4, "normal")
	await _dialogue.show_notice("Then you sit behind the register and wait for the sun.", 1.6, "memory")
	await _dialogue.present_sequence([
		_line("ROOK", "They'll come back. Different faces, same desperation.", "corrupt", "rook"),
		_line("ROOK", "But tonight I didn't lose anything.", "normal", "rook"),
		_line("ROOK", "That's worth something.", "memory", "rook"),
	], false)
	await _ending_cinematic("ENDING B: DOWN THE BACK HALL",
		"Rook recovered the morphine. The thieves are still out there.\nBut tonight, nothing was lost. And that's more than most nights.",
		"ENDING B — DOWN THE BACK HALL")

# --- ENDING C: RUN ---

func _resolve_ending_run() -> void:
	_busy = true
	_stage = Stage.ENDING_C_RUN
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	_dialogue.set_tape_profile("intro")

	# --- Decision ---
	await _dialogue.present_sequence([
		_line("ROOK", "We leave. Now. Grab the kit.", "tense", "rook"),
		_line("NORA", "What about the store?", "tense", "customer"),
		_line("ROOK", "This place can keep the shelves. I'm not dying in it.", "normal", "rook"),
		_line("NORA", "Your boss won't see it that way.", "tense", "customer"),
		_line("ROOK", "She can fire me at sunrise if she wants. I still need to see sunrise.", "tense", "rook"),
	], true)

	# --- Stalker at the window ---
	_dialogue.play_glass_shatter()
	await _dialogue.show_notice("Cracked stockroom back wall. Something watches you.", 1.0, "corrupt")
	var win_look: Vector3 = _level.get_stockroom_window_look_point()
	await _brief_glance_at(win_look, 0.38, deg_to_rad(-4.0))
	await _level.show_window_stalker(1.0)
	await _dialogue.show_notice("It jerks like it just realized you chose RUN.", 0.85, "corrupt")
	await _dialogue.glitch_burst(0.25)
	_dialogue.play_break_in_hit()
	await _scare_jolt(0.18)
	await _dialogue.show_notice("Then: BANG from the back door.", 0.85, "corrupt")
	await _dialogue.glitch_burst(0.22)
	await _scare_jolt(0.12)
	await _dialogue.present_sequence([
		_line("NORA", "Oh God. They're right there.", "tense", "customer"),
		_line("ROOK", "I see them. Stay behind me.", "tense", "rook"),
	], false)

	# --- Run to the front and break out ---
	await _dialogue.show_notice("Hands on the deadbolt. Move.", 0.75, "tense")
	_level.unlock_front_door()
	await _level.open_front_door()
	_dialogue.play_door_chime()
	await _dialogue.show_notice("The lock gives. Door slides open.", 0.75, "memory")
	_dialogue.play_break_in_hit()
	await _scare_jolt(0.18)
	await _dialogue.show_notice("BANG behind you. They're at the stockroom.", 0.9, "corrupt")
	await _dialogue.present_sequence([
		_line("NORA", "It's open! Go!", "tense", "customer"),
		_line("ROOK", "Move. Don't look back.", "corrupt", "rook"),
	], true)
	await _dialogue.show_notice("You shoulder the door and force it open together.", 0.9, "tense")
	await _dialogue.fade_to_black(0.45)
	await get_tree().create_timer(0.25).timeout
	await _dialogue.fade_from_black(0.45)
	await _dialogue.show_notice("Rain. Streetlight. You made it outside.", 1.1, "memory")
	await _car_scene_cinematic()
	await _ending_cinematic("ENDING: RUN",
		"Rook and Nora break out before the store closes in.\nFor once, survival means leaving.",
		"ENDING — RUN")

# --- UTILITY ---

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
	var wait_t := 0.0
	while is_instance_valid(npc) and npc.global_position.distance_to(target_pos) > 0.2 and wait_t < 8.0:
		_face_target(_level.customer_spawn_a.global_position, deg_to_rad(-3.0), 0.16)
		wait_t += get_process_delta_time()
		await get_tree().process_frame
	if is_instance_valid(npc) and npc.global_position.distance_to(target_pos) > 0.2:
		npc.global_position = target_pos
	if is_instance_valid(npc):
		var face_to: Vector3 = _player.global_position
		face_to.y = npc.global_position.y
		npc.look_at(face_to, Vector3.UP)

func _try_auto_talk_customer() -> void:
	if _customer == null:
		return
	var to_customer: Vector3 = _customer.global_position - _player.global_position
	to_customer.y = 0.0
	if to_customer.length() < 0.001:
		return
	var facing: Vector3 = -_player.transform.basis.z
	facing.y = 0.0
	var look_dot: float = facing.normalized().dot(to_customer.normalized())
	if look_dot >= 0.55:
		_handle_customer_cutscene()

func _customer_arrival_cutscene() -> void:
	_player.set_can_look(false)
	await _level.open_front_door()
	_dialogue.play_door_chime()
	await _dialogue.show_notice("The door chime cuts through the quiet.", 1.4, "tense")
	var door_focus: Vector3 = _level.customer_spawn_a.global_position
	var elapsed := 0.0
	var duration := 0.95
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		_face_target(door_focus, deg_to_rad(-3.0), t)
		elapsed += get_process_delta_time()
		await get_tree().process_frame
	_face_target(door_focus, deg_to_rad(-3.0), 1.0)
	await get_tree().create_timer(0.55).timeout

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

func _customer_focus_point() -> Vector3:
	if _customer == null:
		return _level.customer_target.global_position + Vector3(0.0, 1.45, 0.0)
	return _customer.global_position + Vector3(0.0, 1.45, 0.0)

func _scare_jolt(duration: float) -> void:
	var elapsed := 0.0
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var pulse := sin(t * PI * 4.0)
		_player.set_camera_roll(deg_to_rad(pulse * 1.8))
		elapsed += get_process_delta_time()
		await get_tree().process_frame
	_player.set_camera_roll(0.0)

func _brief_glance_at(target: Vector3, duration: float, pitch := deg_to_rad(-3.0)) -> void:
	var elapsed := 0.0
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		_face_target(target, pitch, t)
		elapsed += get_process_delta_time()
		await get_tree().process_frame

func _animate_run_in(start: Vector3, finish: Vector3, duration: float, yaw_base: float) -> void:
	var start_yaw: float = _player.rotation.y
	var elapsed := 0.0
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 2.2)
		var stride := sin(t * TAU * 2.4)
		var yaw_mix: float = lerp_angle(start_yaw, yaw_base, eased)
		_player.global_position = start.lerp(finish, eased)
		_player.set_view_model_pose(
			Vector3(0.04 + stride * 0.004, -0.08 + abs(stride) * 0.004, -0.01),
			Vector3(stride * 0.008, 0.0, stride * 0.01)
		)
		_player.set_cutscene_look(yaw_mix, deg_to_rad(2.0 + stride * 0.3), deg_to_rad(stride * 0.2))
		elapsed += get_process_delta_time()
		await get_tree().process_frame
	_player.global_position = finish
	_player.reset_view_model_pose()
	_player.set_cutscene_look(yaw_base, deg_to_rad(2.0), 0.0)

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

func _animate_supply_carry(duration: float) -> void:
	var elapsed := 0.0
	var yaw_base: float = _player.rotation.y
	while elapsed < duration:
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var stride := sin(t * TAU * 2.8)
		var sway := stride * 0.02
		var lift := sin(t * PI) * 0.02
		_player.set_view_model_pose(
			Vector3(0.12 + sway, -0.012 + lift, -0.215 + absf(stride) * 0.008),
			Vector3(0.074 + lift * 1.2, 0.0, -0.052 + sway * 1.05)
		)
		_player.set_cutscene_look(yaw_base, deg_to_rad(8.0 + lift * 120.0), deg_to_rad(sway * 55.0))
		elapsed += get_process_delta_time()
		await get_tree().process_frame

func _ending_cinematic(title: String, summary: String, status_text: String) -> void:
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	_dialogue.set_tape_profile("spike")

	# Final scare beat before the end card
	var run_ending := status_text == "ENDING — RUN"
	if run_ending:
		_dialogue.set_tape_profile("panic")
		await _scare_jolt(0.2)
		_dialogue.play_break_in_hit()
		await _level.show_car_jumpscare(0.95)
		await _dialogue.glitch_burst(0.5)
		await _dialogue.show_notice("The windshield blooms with a wet handprint.", 0.85, "corrupt")
		await _scare_jolt(0.28)
		await _dialogue.show_notice("Nora screams. The road keeps moving.", 1.15, "corrupt")
	else:
		await _scare_jolt(0.2)
		await _dialogue.glitch_burst(0.55)
		_dialogue.play_glass_shatter()
		await _level.show_outside_watcher(0.95)
		await _dialogue.show_notice("The lights dip again. A face is inches from the glass.", 0.8, "corrupt")
		await _scare_jolt(0.3)
		await _dialogue.show_notice("A silhouette watches from the glass. Then it's gone.", 1.25, "corrupt")

	# Slow fade to black
	_dialogue.set_tape_profile("intro")
	var cam_elapsed := 0.0
	var cam_dur := 2.5
	var start_pitch: float = _player.get_current_pitch()
	while cam_elapsed < cam_dur:
		var t := clampf(cam_elapsed / cam_dur, 0.0, 1.0)
		var eased := sin(t * PI * 0.5)
		_player.set_cutscene_look(
			_player.rotation.y,
			lerpf(start_pitch, deg_to_rad(12.0), eased),
			deg_to_rad(sin(t * PI * 2.0) * 1.5)
		)
		cam_elapsed += get_process_delta_time()
		await get_tree().process_frame
	_player.set_camera_roll(0.0)

	# Title card
	await _dialogue.fade_to_black(1.2)
	await get_tree().create_timer(0.8).timeout
	await _dialogue.show_notice(title, 3.5, "corrupt")
	await get_tree().create_timer(0.4).timeout
	await _dialogue.show_notice(summary, 4.5, "memory")
	await get_tree().create_timer(0.6).timeout

	# Final beat
	await _dialogue.show_notice("TO WHOEVER IS WATCHING: DON'T LOOK OUTSIDE.", 2.2, "corrupt")
	await get_tree().create_timer(0.6).timeout

	# Credits sequence
	await _dialogue.show_notice("D  E  A  D     S  H  I  F  T", 3.0, "memory")
	await get_tree().create_timer(0.5).timeout
	await _dialogue.show_notice("A night shift survival story", 2.2, "normal")
	await get_tree().create_timer(0.4).timeout
	await _dialogue.show_notice("Written and designed in Godot 4", 2.0, "normal")
	await get_tree().create_timer(0.4).timeout
	await _dialogue.show_notice(status_text, 2.5, "memory")
	await get_tree().create_timer(0.8).timeout

	# Epilogue tease
	await _dialogue.show_notice("Maya's phone rings at 6:02 AM.\nNo one answers.", 3.0, "corrupt")
	await get_tree().create_timer(1.0).timeout
	await _dialogue.show_notice("Thank you for playing.", 2.5, "memory")
	await get_tree().create_timer(1.0).timeout

	# Return to menu state
	_dialogue.set_objective(status_text)
	_dialogue.set_status("Press ESC to quit  •  Thanks for playing Dead Shift")
	_dialogue.set_force_auto_advance(false)
	_stage = Stage.ENDING_RESOLVED
	if _player.has_method("restore_lens_profile"):
		_player.restore_lens_profile()
	if _level.has_method("set_escape_cinematic_mode"):
		_level.set_escape_cinematic_mode(false)
	_player.set_can_look(true)
	_player.set_can_move(true)
	await _dialogue.fade_from_black(1.5)
	_dialogue.show_hud(true)
	_busy = false

func _try_pickup_sword() -> bool:
	if _sword_acquired:
		return false
	if _level == null or _level.sword_marker == null:
		return false
	if not _is_near(_level.sword_marker.global_position, 3.6):
		return false
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	await _level.pickup_easter_sword()
	if _player.has_method("give_sword"):
		_player.give_sword()
	_sword_acquired = true
	await _dialogue.show_notice("EASTER EGG: You found a stockroom sword.", 1.1, "memory")
	await _dialogue.show_notice("Left-click to swing. Cut trees and smash props.", 1.1, "tense")
	_player.set_can_move(true)
	_busy = false
	return true

func _on_sword_swung(origin: Vector3, direction: Vector3) -> void:
	if _level == null or not _level.has_method("try_sword_hit"):
		return
	var hit: bool = _level.try_sword_hit(origin, direction)
	if hit and _dialogue != null:
		_dialogue.play_break_in_hit()

func _car_scene_cinematic() -> void:
	_player.set_can_move(false)
	_player.set_can_look(false)
	await _dialogue.fade_to_black(0.5)
	if _level.has_method("show_escape_car_scene"):
		_level.show_escape_car_scene(true)
	if _level.has_method("set_escape_cinematic_mode"):
		_level.set_escape_cinematic_mode(true)
	if _player.has_method("set_lens_profile"):
		_player.set_lens_profile(54.0, 14.0)
	if _level.has_method("get_escape_car_camera_position"):
		_player.global_position = _level.get_escape_car_camera_position()
	if _level.has_method("get_escape_car_look_point"):
		_face_target(_level.get_escape_car_look_point(), deg_to_rad(1.0), 1.0)
	_dialogue.set_tape_profile("panic")
	await get_tree().create_timer(0.25).timeout
	await _dialogue.fade_from_black(0.7)
	await _dialogue.show_notice("You come to in the passenger seat.", 1.0, "memory")
	await _dialogue.show_notice("The store is a smear behind wet glass.", 1.15, "memory")
	await _dialogue.present_sequence([
		_line("NORA", "Rook, keep your eyes open. Please.", "tense", "customer", 0.78),
		_line("ROOK", "I'm here. Drive.", "normal", "rook", 0.58),
	], false)
	await _dialogue.show_notice("The road narrows to headlights, rain, and tape static.", 1.15, "corrupt")
	# Claustrophobic camera sway: the car feels moving, but the player stays anchored in the seat.
	var sway_elapsed := 0.0
	var sway_dur := 1.8
	var yaw_base: float = _player.rotation.y
	while sway_elapsed < sway_dur:
		var t := clampf(sway_elapsed / sway_dur, 0.0, 1.0)
		var roll := sin(t * TAU * 2.2) * 1.35
		var pitch := 1.0 + sin(t * PI * 2.0) * 1.1
		var yaw := yaw_base + deg_to_rad(sin(t * TAU * 1.4) * 0.8)
		_player.set_cutscene_look(yaw, deg_to_rad(pitch), deg_to_rad(roll))
		sway_elapsed += get_process_delta_time()
		await get_tree().process_frame
	_player.set_camera_roll(0.0)
	_dialogue.play_footsteps()
	await _dialogue.show_notice("Something runs beside the car without footsteps.", 0.95, "corrupt")
	_dialogue.play_break_in_hit()
	await _level.show_car_jumpscare(0.78)
	await _dialogue.glitch_burst(0.42)
	await _scare_jolt(0.22)
	await _dialogue.show_notice("Nora swerves. The thing peels off into the rain.", 1.05, "corrupt")
	await _dialogue.show_notice("Hospital lights burn through the storm.", 1.0, "memory")
	await _dialogue.fade_to_black(0.45)
	await get_tree().create_timer(0.2).timeout
	await _dialogue.fade_from_black(0.45)

func _line(speaker: String, text: String, effect := "normal", bleep := "rook", hold := 0.82, speed := 0.0) -> Dictionary:
	var line := {
		"speaker": speaker,
		"text": text,
		"effect": effect,
		"bleep": bleep,
		"hold": hold,
	}
	if speed > 0.0:
		line["speed"] = speed
	return line
