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
var _stockroom_pinged := false
var _stockroom_revealed := false
var _stockroom_searched := false
var _lockdown_done := false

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
		Stage.PHONE_CALL:
			pass
		Stage.MEET_CUSTOMER:
			_update_prompt(_level.customer_target.global_position, 3.4, "Talk to Nora")
			_try_auto_talk_customer()
		Stage.AFTER_CUSTOMER:
			_update_prompt(_level.counter_marker.global_position, 1.8, "Grab trauma kit")
		Stage.NORA_STORY:
			_update_prompt(_level.customer_target.global_position, 2.4, "Talk to Nora")
		Stage.STOCKROOM_HOOK, Stage.STOCKROOM_REVEAL:
			_update_prompt(_level.stockroom_marker.global_position, 1.8, "Check stock door")
		Stage.STOCKROOM_SEARCH:
			_update_prompt(_level.stockroom_marker.global_position, 2.4, "Search the stockroom")
		Stage.RETURN_TO_NORA:
			_update_prompt(_level.customer_target.global_position, 2.0, "Go back to Nora")
		Stage.LOCKDOWN_TALK:
			_update_prompt(_level.counter_marker.global_position, 2.0, "Lock the front door")
		Stage.ENDING_CHOICE:
			_update_ending_choice_prompt()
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
		Stage.ENDING_CHOICE:
			_handle_ending_choice()

# --- OPENING ---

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

# --- FIRST TASK ---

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
		_line("ROOK", "Half the stock is expired. The other half is barely in date.", "normal", "rook"),
		_line("ROOK", "Maya would say that's a feature. 'Desperation doesn't read labels.'", "memory", "rook"),
	], false)
	_stage = Stage.PHONE_CALL
	await _run_phone_call()

# --- PHONE CALL FROM MAYA ---

func _run_phone_call() -> void:
	await _dialogue.show_notice("Your phone buzzes in your pocket.", 1.2, "tense")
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
		_line("MAYA", "Liar. Listen, I need you to stay till six. There's a delivery truck coming at four. Sign for it, stack it, close the back window. I know about the window.", "memory", "radio"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "You know about the window.", "tense", "rook"),
		_line("ROOK", "Of course she does. She knows everything that breaks in this place.", "normal", "rook"),
	], false)
	await _dialogue.show_radio_lines([
		_line("MAYA", "And Rook? If someone comes in looking rough — sell them what they need and let them leave. Don't be a hero.", "tense", "radio"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "When am I ever.", "normal", "rook"),
	], false)
	await _dialogue.show_notice("She hangs up. The store feels bigger now.", 1.6, "memory")
	await _customer_arrival_cutscene()
	_stage = Stage.CUSTOMER_ARRIVING
	_player.set_can_move(false)
	_player.set_can_look(false)
	await _spawn_customer("NORA", _level.customer_spawn_a.global_position, _level.customer_target.global_position, Color(0.24, 0.28, 0.34, 1), Color(0.76, 0.72, 0.68, 1))
	_stage = Stage.MEET_CUSTOMER
	_dialogue.set_objective("Meet the woman at the front counter")
	_dialogue.set_status("Walk to her")
	_level.set_guide_target(_level.customer_target)
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

# --- CUSTOMER ---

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
	_dialogue.set_objective("Grab the trauma kit from behind the counter")
	_dialogue.set_status("Look for the red box on the counter shelf")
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
	_stage = Stage.NORA_STORY
	_dialogue.set_objective("Talk to Nora about her brother")
	_dialogue.set_status("Go to Nora at the counter")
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
		_face_target(_customer.global_position, deg_to_rad(-3.0), 1.0)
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
	await _dialogue.present_sequence([
		_line("NORA", "What the hell was that?", "tense", "customer"),
		_line("ROOK", "Stay here.", "tense", "rook"),
		_line("NORA", "Don't tell me to stay here like I'm a —", "tense", "customer"),
		_line("ROOK", "Stay. Here. I'll check the back.", "corrupt", "rook"),
	], true)
	_stage = Stage.STOCKROOM_HOOK
	_dialogue.set_objective("Check the stockroom door")
	_dialogue.set_status("Follow the marker to the back hall")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.stockroom_marker)
	_busy = false

# --- STOCKROOM ---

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
		_line("ROOK", "The handle is warm. That's wrong.", "corrupt", "corrupt"),
		_line("ROOK", "Stockroom has no heat. It's always cold back there.", "tense", "rook"),
		_line("ROOK", "Something on the other side. Breathing? No. Settling.", "corrupt", "corrupt"),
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
		_line("ROOK", "Latch slips. The floor's been scraped.", "corrupt", "corrupt"),
		_line("ROOK", "Cart's on its side. Crates scattered. Window's cracked from outside.", "tense", "rook"),
		_line("ROOK", "Cold air pouring in. Somebody came through here.", "corrupt", "corrupt"),
		_line("ROOK", "And they didn't use the front door.", "tense", "rook"),
	], true)
	_stage = Stage.STOCKROOM_SEARCH
	_dialogue.set_objective("Search the stockroom for clues")
	_dialogue.set_status("Walk inside and look around")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.stockroom_marker)
	_busy = false

func _handle_stockroom_search() -> void:
	if _stockroom_searched or not _is_near(_level.stockroom_marker.global_position, 3.0):
		return
	_stockroom_searched = true
	_busy = true
	_player.set_can_move(false)
	_dialogue.set_prompt("")
	_level.clear_guide_target()
	await _dialogue.present_sequence([
		_line("ROOK", "Blood on the windowsill. Not mine.", "corrupt", "corrupt"),
		_line("ROOK", "Two sets of boot prints in the dust. One came in, one went out.", "tense", "rook"),
		_line("ROOK", "They took the morphine lockbox. The whole thing. Cut the chain.", "corrupt", "corrupt"),
		_line("ROOK", "Maya's going to kill me. If whoever did this doesn't first.", "tense", "rook"),
	], false)
	await _dialogue.show_notice("A cold draft crawls through the stockroom. The aisle lights dim.", 1.9, "memory")
	await _dialogue.show_radio_lines([
		_line("NORA", "Hey! You still alive back there?", "tense", "customer"),
	])
	await _dialogue.present_sequence([
		_line("ROOK", "Yeah. Coming.", "normal", "rook"),
		_line("ROOK", "No. Not coming. Deciding.", "corrupt", "corrupt"),
	], false)
	_stage = Stage.RETURN_TO_NORA
	_dialogue.set_objective("Go back to Nora")
	_dialogue.set_status("Return to the front counter")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_level.set_guide_target(_level.customer_target)
	_busy = false

# --- RETURN & LOCKDOWN ---

func _handle_return_to_nora() -> void:
	if not _is_near(_level.customer_target.global_position, 2.0):
		return
	_busy = true
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	if _customer != null:
		_face_target(_customer.global_position, deg_to_rad(-3.0), 1.0)
	await _dialogue.present_sequence([
		_line("NORA", "You look pale.", "tense", "customer"),
		_line("ROOK", "Back window's been forced open. Someone broke in through the stockroom.", "normal", "rook"),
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
	await _dialogue.present_sequence([
		_line("NORA", "What do we do?", "tense", "customer"),
		_line("ROOK", "We have options. None of them good.", "tense", "rook"),
		_line("NORA", "Give me the bad options then.", "tense", "customer"),
	], true)
	_stage = Stage.LOCKDOWN_TALK
	_dialogue.set_objective("Lock the front door")
	_dialogue.set_status("Go to the counter area and press E")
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
	await _dialogue.show_notice("Choose where to go. The store is yours.", 2.0, "tense")
	_stage = Stage.ENDING_CHOICE
	_dialogue.set_objective("Choose your plan")
	_dialogue.set_status("Counter = barricade | Stockroom = hunt | Front door = run")
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

# --- ENDING CHOICE ---

func _update_ending_choice_prompt() -> void:
	var d_counter: float = _player.global_position.distance_to(_level.ending_choice_counter.global_position)
	var d_stock: float = _player.global_position.distance_to(_level.ending_choice_stockroom.global_position)
	var d_exit: float = _player.global_position.distance_to(_level.ending_choice_exit.global_position)
	if d_counter <= 2.0:
		_dialogue.set_prompt("Press E to barricade the counter")
	elif d_stock <= 2.0:
		_dialogue.set_prompt("Press E to hunt through the stockroom")
	elif d_exit <= 2.0:
		_dialogue.set_prompt("Press E to run with Nora")
	else:
		_dialogue.set_prompt("")

func _handle_ending_choice() -> void:
	var d_counter: float = _player.global_position.distance_to(_level.ending_choice_counter.global_position)
	var d_stock: float = _player.global_position.distance_to(_level.ending_choice_stockroom.global_position)
	var d_exit: float = _player.global_position.distance_to(_level.ending_choice_exit.global_position)
	if d_counter <= 2.0:
		await _resolve_ending_barricade()
	elif d_stock <= 2.0:
		await _resolve_ending_hunt()
	elif d_exit <= 2.0:
		await _resolve_ending_run()

# --- ENDING A: BARRICADE ---

func _resolve_ending_barricade() -> void:
	_busy = true
	_stage = Stage.ENDING_A_BARRICADE
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	_dialogue.set_tape_profile("intro")
	await _dialogue.present_sequence([
		_line("ROOK", "We barricade. Stack the shelving against the back. Block the stockroom door.", "tense", "rook"),
		_line("NORA", "And then what?", "tense", "customer"),
		_line("ROOK", "We wait. Six AM, Maya's truck arrives. Daylight. Witnesses.", "normal", "rook"),
		_line("NORA", "That's four hours.", "tense", "customer"),
		_line("ROOK", "I've worked worse shifts.", "normal", "rook"),
	], true)
	await _dialogue.show_notice("You drag the stockroom cart against the back door.", 1.4, "normal")
	await _dialogue.show_notice("Nora stacks crates behind it. Neither of you speaks.", 1.4, "normal")
	await _level.pulse_lights()
	await _dialogue.present_sequence([
		_line("NORA", "You do this a lot? Stay in places that want to eat you?", "tense", "customer"),
		_line("ROOK", "Every night.", "normal", "rook"),
		_line("NORA", "Then you're either brave or broken.", "memory", "customer"),
		_line("ROOK", "Little of both.", "normal", "rook"),
	], true)
	await _dialogue.show_notice("3:47 AM. A scraping sound from the back wall. Then silence.", 2.0, "corrupt")
	await _dialogue.glitch_burst(0.3)
	await _dialogue.present_sequence([
		_line("ROOK", "They're testing the barricade.", "corrupt", "corrupt"),
		_line("NORA", "It's holding.", "tense", "customer"),
		_line("ROOK", "For now.", "corrupt", "rook"),
	], true)
	await _dialogue.show_notice("4:12 AM. The sounds stop. The store goes quiet.", 1.8, "memory")
	await _dialogue.show_notice("5:58 AM. Headlights sweep across the parking lot.", 1.8, "memory")
	await _dialogue.present_sequence([
		_line("ROOK", "That's the truck.", "normal", "rook"),
		_line("NORA", "We made it?", "tense", "customer"),
		_line("ROOK", "We made it.", "normal", "rook"),
		_line("NORA", "I need to go. My brother.", "tense", "customer"),
		_line("ROOK", "Go. Take the kit. Don't come back to this part of town at night.", "normal", "rook"),
		_line("NORA", "You're staying?", "memory", "customer"),
		_line("ROOK", "Someone has to open the store.", "normal", "rook"),
	], true)
	await _dialogue.show_notice("ENDING A: HOLD THE LINE", 2.5, "memory")
	await _dialogue.show_notice("Rook survived the night. The morphine is still gone.\nBut the door held. And that's enough.", 3.0, "memory")
	_dialogue.set_objective("")
	_dialogue.set_status("ENDING A — HOLD THE LINE")
	_stage = Stage.ENDING_RESOLVED
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

# --- ENDING B: HUNT ---

func _resolve_ending_hunt() -> void:
	_busy = true
	_stage = Stage.ENDING_B_HUNT
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	_dialogue.set_tape_profile("spike")
	await _dialogue.present_sequence([
		_line("ROOK", "I'm going back in. Whoever took from me left a trail.", "corrupt", "corrupt"),
		_line("NORA", "You're insane.", "tense", "customer"),
		_line("ROOK", "Maybe. But I'm not letting someone walk out of my store with hospital-grade morphine and come back for more.", "tense", "rook"),
		_line("NORA", "Then I'm calling the police.", "tense", "customer"),
		_line("ROOK", "No signal in here. Try outside.", "corrupt", "rook"),
	], true)
	await _dialogue.show_notice("You step back into the stockroom. The cold air hits you.", 1.6, "corrupt")
	await _dialogue.glitch_burst(0.5)
	await _dialogue.present_sequence([
		_line("ROOK", "Boot prints. Two sets. They went out through the window frame.", "corrupt", "corrupt"),
		_line("ROOK", "Glass on the outside. They broke in from the alley.", "tense", "rook"),
		_line("ROOK", "Fresh scrape marks on the dumpster. They used it as a step.", "corrupt", "corrupt"),
	], false)
	await _dialogue.show_notice("You climb through the broken window into the back alley.", 1.6, "corrupt")
	await _dialogue.present_sequence([
		_line("ROOK", "Night air. Wet asphalt. The smell of rust and rain.", "tense", "rook"),
		_line("ROOK", "Two figures at the end of the alley. They see me.", "corrupt", "corrupt"),
		_line("ROOK", "One drops a bag. The morphine lockbox spills onto the concrete.", "tense", "rook"),
		_line("ROOK", "They run.", "corrupt", "corrupt"),
		_line("ROOK", "I don't chase. I pick up the box.", "normal", "rook"),
	], true)
	await _dialogue.show_notice("ENDING B: DOWN THE BACK HALL", 2.5, "corrupt")
	await _dialogue.show_notice("Rook recovered the morphine. The thieves are still out there.\nBut tonight, nothing was lost.", 3.0, "corrupt")
	_dialogue.set_tape_profile("mild")
	_dialogue.set_objective("")
	_dialogue.set_status("ENDING B — DOWN THE BACK HALL")
	_stage = Stage.ENDING_RESOLVED
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

# --- ENDING C: RUN ---

func _resolve_ending_run() -> void:
	_busy = true
	_stage = Stage.ENDING_C_RUN
	_player.set_can_move(false)
	_player.set_can_look(false)
	_level.clear_guide_target()
	_dialogue.set_tape_profile("intro")
	await _dialogue.present_sequence([
		_line("ROOK", "We leave. Now. Grab the kit.", "tense", "rook"),
		_line("NORA", "What about the store?", "tense", "customer"),
		_line("ROOK", "The store's not worth dying for. Nothing in here is.", "normal", "rook"),
		_line("NORA", "Your boss won't see it that way.", "tense", "customer"),
		_line("ROOK", "My boss can fire me in the morning. First I have to make it to morning.", "tense", "rook"),
	], true)
	await _dialogue.show_notice("You unlock the front door. The night air hits your face.", 1.6, "memory")
	await _dialogue.present_sequence([
		_line("ROOK", "Rain. Of course it's raining.", "normal", "rook"),
		_line("NORA", "My car's on the next block. Come on.", "tense", "customer"),
		_line("ROOK", "Your brother needs that kit.", "normal", "rook"),
		_line("NORA", "And you need to not be here when whoever broke in comes back.", "tense", "customer"),
	], true)
	await _dialogue.show_notice("You step into the rain. The store sign flickers behind you.", 1.6, "memory")
	await _dialogue.present_sequence([
		_line("ROOK", "Six years I've worked this shift. Every night the same.", "memory", "rook"),
		_line("ROOK", "Tonight was different. Tonight I walked out.", "memory", "rook"),
		_line("NORA", "Is that a good thing?", "memory", "customer"),
		_line("ROOK", "Ask me tomorrow.", "normal", "rook"),
	], true)
	await _dialogue.show_notice("ENDING C: NIGHT RUN", 2.5, "memory")
	await _dialogue.show_notice("Rook left the store. Maya will find the mess at sunrise.\nBut Nora's brother will live. And so will Rook.", 3.0, "memory")
	_dialogue.set_objective("")
	_dialogue.set_status("ENDING C — NIGHT RUN")
	_stage = Stage.ENDING_RESOLVED
	_player.set_can_look(true)
	_player.set_can_move(true)
	_busy = false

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
