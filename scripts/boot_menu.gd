extends Control
## Clean title screen with a subtle pulse.

@onready var _button: Button = $Center/VBox/OpenButton
@onready var _title: Label = $Center/VBox/Title

var _time := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_button.pressed.connect(_open_game)

func _process(delta: float) -> void:
	_time += delta
	_title.modulate = Color(1.0, 0.95 - sin(_time * 1.2) * 0.02, 0.93 - sin(_time * 1.2) * 0.02, 1.0)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.keycode == KEY_ENTER:
		_toggle_fullscreen()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ENTER:
		_open_game()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()

func _open_game() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _toggle_fullscreen() -> void:
	var w := get_window()
	if w.mode == Window.MODE_FULLSCREEN:
		w.mode = Window.MODE_WINDOWED
	else:
		w.mode = Window.MODE_FULLSCREEN
