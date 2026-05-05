@tool
extends EditorPlugin

func _enter_tree() -> void:
	add_tool_menu_item("DeadShift Visualizer: Toggle Hint", _on_toggle_hint)

func _exit_tree() -> void:
	remove_tool_menu_item("DeadShift Visualizer: Toggle Hint")

func _on_toggle_hint() -> void:
	push_warning("Runtime visualizer toggle is F9 while playing the game.")
