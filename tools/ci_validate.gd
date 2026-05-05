extends SceneTree
## Headless CI: fail fast if critical resources or main scene are broken.
## Run: godot --headless --path . -s res://tools/ci_validate.gd

const _CRITICAL_PATHS: Array[String] = [
	"res://scenes/boot_menu.tscn",
	"res://scenes/main.tscn",
	"res://scenes/player.tscn",
	"res://scenes/dialogue_panel.tscn",
	"res://scripts/story_intro.gd",
	"res://scripts/level_dressing.gd",
	"res://scripts/player_controller.gd",
	"res://scripts/dialogue_panel.gd",
]

func _init() -> void:
	for p in _CRITICAL_PATHS:
		if not ResourceLoader.exists(p):
			push_error("CI validate: missing resource — %s" % p)
			quit(1)
			return
	var main_res: Resource = load("res://scenes/main.tscn")
	if main_res == null:
		push_error("CI validate: load returned null for main.tscn")
		quit(1)
		return
	if not (main_res is PackedScene):
		push_error("CI validate: main.tscn is not a PackedScene")
		quit(1)
		return
	print("CI validate: OK (%d paths checked)" % _CRITICAL_PATHS.size())
	quit(0)
