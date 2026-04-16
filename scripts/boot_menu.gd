extends Control
## Clean title screen with a subtle pulse.

@onready var _button: Button = $Center/VBox/OpenButton
@onready var _title: Label = $Center/VBox/Title
@onready var _status: Label = $Center/VBox/LoadStatus
@onready var _bar: ProgressBar = $Center/VBox/LoadBar

var _time := 0.0
var _loading := false
var _boot_idx := 0
var _boot_lines: Array[String] = [
	"Checking world environment...",
	"Scanning installed asset packs...",
	"Priming weather and VHS channels...",
	"Staging night shift scene...",
]
const MAIN_SCENE := "res://scenes/main.tscn"
const PREFLIGHT_PATHS: Array[String] = [
	"res://assets/models/characters/nora.tscn",
	"res://assets/models/kenney_car-kit/Models/OBJ format/sedan.obj",
	"res://assets/models/kenney_car-kit/Models/OBJ format/suv.obj",
	"res://assets/models/kenney_car-kit/Models/OBJ format/taxi.obj",
	"res://assets/models/kenney_nature-kit/Models/OBJ format/tree_pineTallD_detailed.obj",
	"res://assets/models/kenney_nature-kit/Models/OBJ format/tree_tall_dark.obj",
	"res://assets/models/kenney_furniture-kit/Models/OBJ format/computerScreen.obj",
]

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_button.pressed.connect(_open_game)
	_bar.max_value = 1.0
	_bar.value = 0.0
	_status.text = "SYSTEM READY"

func _process(delta: float) -> void:
	_time += delta
	_title.modulate = Color(1.0, 0.95 - sin(_time * 1.2) * 0.02, 0.93 - sin(_time * 1.2) * 0.02, 1.0)
	if _loading:
		_status.modulate = Color(0.78, 0.9, 0.94, 1.0)
		_button.disabled = true
	else:
		_status.modulate = Color(0.68, 0.75, 0.78, 1.0)
		_button.disabled = false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.keycode == KEY_ENTER:
		_toggle_fullscreen()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ENTER and not _loading:
		_open_game()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()

func _open_game() -> void:
	if _loading:
		return
	_loading = true
	_button.text = "Loading..."
	_run_loading_sequence()

func _run_loading_sequence() -> void:
	for i in range(_boot_lines.size()):
		_boot_idx = i
		_status.text = _boot_lines[i]
		_bar.value = lerpf(0.04, 0.32, float(i + 1) / float(_boot_lines.size()))
		await get_tree().create_timer(0.18).timeout
	var ok_count := 0
	for i in range(PREFLIGHT_PATHS.size()):
		var p := PREFLIGHT_PATHS[i]
		if ResourceLoader.exists(p):
			ok_count += 1
		_status.text = "Asset preflight %d/%d" % [i + 1, PREFLIGHT_PATHS.size()]
		_bar.value = lerpf(0.34, 0.62, float(i + 1) / float(PREFLIGHT_PATHS.size()))
		await get_tree().process_frame
	_status.text = "Assets online: %d/%d" % [ok_count, PREFLIGHT_PATHS.size()]
	var req := ResourceLoader.load_threaded_request(MAIN_SCENE)
	if req != OK:
		_status.text = "Load request failed (%d). Press Start again." % req
		_loading = false
		_button.text = "Start Game"
		return
	var progress := []
	while true:
		var status := ResourceLoader.load_threaded_get_status(MAIN_SCENE, progress)
		var p: float = float(progress[0]) if progress.size() > 0 else 0.0
		_bar.value = lerpf(0.64, 0.98, clampf(p, 0.0, 1.0))
		_status.text = "Loading world %.0f%%" % (p * 100.0)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_status.text = "Scene load failed. Check assets/scripts."
			_loading = false
			_button.text = "Start Game"
			return
		await get_tree().process_frame
	var packed := ResourceLoader.load_threaded_get(MAIN_SCENE)
	if packed is PackedScene:
		_bar.value = 1.0
		_status.text = "ENTERING DEAD SHIFT..."
		await get_tree().create_timer(0.12).timeout
		get_tree().change_scene_to_packed(packed)
		return
	_status.text = "Scene resource invalid. Press Start again."
	_loading = false
	_button.text = "Start Game"

func _toggle_fullscreen() -> void:
	var w := get_window()
	if w.mode == Window.MODE_FULLSCREEN:
		w.mode = Window.MODE_WINDOWED
	else:
		w.mode = Window.MODE_FULLSCREEN
